"""Analyse concurrent voices and parts in MusicXML without altering notes."""
from collections import Counter
from fractions import Fraction
import xml.etree.ElementTree as ET
from studio import KINDS, STEPS, read_xml

PC={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}

def _pitch(note,tuning,capo,transpose):
    step=note.findtext('pitch/step'); octave=note.findtext('pitch/octave')
    if step in PC and octave is not None:
        alter=float(note.findtext('pitch/alter','0'))
        if not alter.is_integer(): return None
        return (int(octave)+1)*12+PC[step]+int(alter)+transpose
    string=note.findtext('notations/technical/string'); fret=note.findtext('notations/technical/fret')
    if string and fret is not None and int(string) in tuning:
        return tuning[int(string)]+int(fret)+capo
    return None

def _collect(root):
    result=[]
    for part in root.findall('part'):
        divisions=1; capo=0; tuning={}; transpose=0; tab=False; measures=[]
        for m in part.findall('measure'):
            attr=m.find('attributes')
            if attr is not None:
                if attr.find('divisions') is not None: divisions=int(attr.findtext('divisions'))
                if attr.find('transpose/chromatic') is not None: transpose=int(attr.findtext('transpose/chromatic'))+12*int(attr.findtext('transpose/octave-change','0'))
                if any(c.findtext('sign')=='TAB' for c in attr.findall('clef')): tab=True
                for detail in attr.findall('staff-details'):
                    count=int(detail.findtext('staff-lines','6')); capo=int(detail.findtext('capo','0'))
                    for t in detail.findall('staff-tuning'):
                        step=t.findtext('tuning-step')
                        if step in PC: tuning[count+1-int(t.get('line'))]=(int(t.findtext('tuning-octave','0'))+1)*12+PC[step]+int(t.findtext('tuning-alter','0'))
            cursor=Fraction(0); last=Fraction(0); notes=[]
            for item in m:
                dur=Fraction(int(item.findtext('duration','0')),divisions)
                if item.tag=='backup': cursor-=dur
                elif item.tag=='forward': cursor+=dur
                elif item.tag=='note':
                    if item.find('chord') is None: onset=cursor; last=cursor
                    else: onset=last
                    if item.find('grace') is None and item.find('rest') is None and item.find('notations/technical/harmonic') is None:
                        pitch=_pitch(item,tuning,capo,transpose)
                        if pitch is not None and dur>0: notes.append({'onset':onset,'end':onset+dur,'pitch':pitch,'node':item,'voice':item.findtext('voice','1'),'staff':item.findtext('staff','1')})
                    if item.find('chord') is None and item.find('grace') is None: cursor+=dur
            measures.append({'xml':m,'notes':notes,'number':m.get('number'),'divisions':divisions})
        result.append({'id':part.get('id'),'tab':tab,'measures':measures})
    return result

def _candidates(active):
    pcs=Counter()
    for n in active: pcs[n['pitch']%12]+=n['weight']
    bass=min(n['pitch'] for n in active)%12
    total=sum(pcs.values()); result=[]
    for root in range(12):
        for kind,intervals in KINDS.items():
            required={(root+i)%12 for i in intervals}
            coverage=sum(w for pc,w in pcs.items() if pc in required)/total
            completeness=len(required & pcs.keys())/len(required)
            bass_support=1 if bass==root else .5 if bass in required else 0
            score=.60*coverage+.25*completeness+.15*bass_support
            result.append((score,root,kind,required))
    return sorted(result,reverse=True,key=lambda x:x[0]),set(pcs)

def analyse(data, threshold=.90, insert=False):
    root=read_xml(data); parts=_collect(root); report=[]
    targets=[p for p in parts if p['tab']]
    if not targets: targets=parts
    for target in targets:
        previous_label=None
        for midx,measure in enumerate(target['measures']):
            if measure['xml'].find('harmony') is not None: previous_label=None; continue
            onsets=sorted({n['onset'] for n in measure['notes']})
            for onset in onsets:
                simultaneous=[]
                for part in parts:
                    if midx>=len(part['measures']): continue
                    other=part['measures'][midx]
                    # Different measure numbers can indicate unaligned material, so avoid mixing it.
                    if other['number']!=measure['number']: continue
                    for note in other['notes']:
                        if note['onset']<=onset<note['end']:
                            simultaneous.append({**note,'part':part['id'],'weight':float(min(note['end']-onset,Fraction(2)))})
                arpeggio=False
                if len(simultaneous)<2:
                    # Look ahead within the same measure. Sparse melodies remain suggestions
                    # unless the pitch classes repeat, avoiding arbitrary reharmonisation.
                    window=[]
                    for other_part in parts:
                        if midx>=len(other_part['measures']): continue
                        other=other_part['measures'][midx]
                        if other['number']!=measure['number']: continue
                        for note in other['notes']:
                            if onset<=note['onset']<onset+2:
                                window.append({**note,'part':other_part['id'],'weight':float(min(note['end']-note['onset'],Fraction(2)))})
                    if len(window)<2: continue
                    simultaneous=window; arpeggio=True
                ranked,pcs=_candidates(simultaneous); score,pc,kind,required=ranked[0]
                valid_competitors=[c for c in ranked[1:] if c[3].issubset(pcs)]
                gap=score-(valid_competitors[0][0] if valid_competitors else 0); label=(pc,kind)
                # Power chords require a simultaneous attack, not two unrelated sustained notes.
                attack_count=sum(n['onset']==onset for n in simultaneous)
                complete=required.issubset(pcs)
                counts=Counter(n['pitch']%12 for n in simultaneous)
                repeated=arpeggio and len(pcs)>=3 and all(counts[p]>=2 for p in required)
                eligible=score>=threshold and gap>=.10 and complete and (attack_count>=2 or repeated)
                if kind=='power' and min(n['pitch'] for n in simultaneous)%12!=pc: eligible=False
                if score<.70: continue
                if label==previous_label: continue
                entry={'part':target['id'],'measure':measure['number'],'measure_index':midx,'onset':float(onset),'onset_q':str(onset),'root':STEPS[pc][0],'alter':STEPS[pc][1],'kind':kind,'score':round(score,3),'gap':round(gap,3),'parts':sorted({n['part'] for n in simultaneous}),'evidence':'arpejo' if arpeggio else 'notas simultâneas','inserted':bool(insert and eligible)}
                report.append(entry)
                if insert and eligible:
                    h=ET.Element('harmony',placement='above'); r=ET.SubElement(h,'root'); ET.SubElement(r,'root-step').text=STEPS[pc][0]
                    if STEPS[pc][1]: ET.SubElement(r,'root-alter').text=str(STEPS[pc][1])
                    ET.SubElement(h,'kind').text=kind
                    target_note=next(n['node'] for n in measure['notes'] if n['onset']==onset)
                    m=measure['xml']; m.insert(list(m).index(target_note),h)
                    previous_label=label
    return ET.tostring(root,encoding='unicode',xml_declaration=True),report


def accept(data, candidate):
    """Apply a user-approved suggestion without replacing an existing chord."""
    from studio import StudioError
    root=read_xml(data); parts=_collect(root)
    part=next((p for p in parts if p['id']==candidate.get('part')),None)
    index=candidate.get('measure_index')
    if part is None or type(index)!=int or not 0<=index<len(part['measures']):
        raise StudioError('Parte ou compasso da sugestão não encontrado.')
    measure=part['measures'][index];step=candidate.get('root');alter=candidate.get('alter',0);kind=candidate.get('kind')
    if step not in PC or alter not in (-1,0,1) or kind not in KINDS:raise StudioError('Cifra sugerida inválida.')
    try: onset=Fraction(str(candidate.get('onset_q',candidate.get('onset'))))
    except (ValueError,TypeError,ZeroDivisionError) as exc: raise StudioError('Posição musical inválida.') from exc
    target=next((n['node'] for n in measure['notes'] if n['onset']==onset),None)
    if target is None:raise StudioError('Não há nota no início da sugestão.')
    cursor=Fraction(0);divisions=measure['divisions'];m=measure['xml']
    for item in m:
        duration=Fraction(int(item.findtext('duration','0')),divisions)
        if item.tag=='backup':cursor-=duration
        elif item.tag=='forward':cursor+=duration
        elif item.tag=='harmony':
            at=cursor+Fraction(item.findtext('offset','0'))/divisions
            if at==onset:raise StudioError('Já existe uma cifra nessa posição.')
        elif item.tag=='note' and item.find('chord') is None and item.find('grace') is None:cursor+=duration
    harmony=ET.Element('harmony',placement='above');node=ET.SubElement(harmony,'root');ET.SubElement(node,'root-step').text=step
    if alter:ET.SubElement(node,'root-alter').text=str(alter)
    ET.SubElement(harmony,'kind').text=kind
    m.insert(list(m).index(target),harmony)
    return ET.tostring(root,encoding='unicode',xml_declaration=True)
