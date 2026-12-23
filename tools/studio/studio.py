"""Core musical operations for Euterpe Studio. No network access is required."""
import copy
import json
import re
import xml.etree.ElementTree as ET
import io
import zipfile
from collections import Counter
from fractions import Fraction
from pathlib import Path

TUNINGS = {4: [43, 38, 33, 28], 5: [43, 38, 33, 28, 23], 6: [64, 59, 55, 50, 45, 40], 7: [64, 59, 55, 50, 45, 40, 35], 8: [64, 59, 55, 50, 45, 40, 35, 30]}
STEPS = [('C', 0), ('C', 1), ('D', 0), ('D', 1), ('E', 0), ('F', 0), ('F', 1), ('G', 0), ('G', 1), ('A', 0), ('A', 1), ('B', 0)]
KINDS = {'major': (0,4,7), 'minor': (0,3,7), 'power': (0,7), 'dominant': (0,4,7,10), 'major-seventh': (0,4,7,11), 'minor-seventh': (0,3,7,10), 'suspended-second': (0,2,7), 'suspended-fourth': (0,5,7), 'diminished': (0,3,6), 'augmented': (0,4,8)}

class StudioError(ValueError):
    pass

# Durations are in quarter-note units. The display notation must agree with
# MusicXML duration so the Kindle can draw dots and tuplets correctly.
def duration_notation(value):
    bases=[(Fraction(4),'whole'),(Fraction(2),'half'),(Fraction(1),'quarter'),
           (Fraction(1,2),'eighth'),(Fraction(1,4),'16th'),(Fraction(1,8),'32nd'),
           (Fraction(1,16),'64th'),(Fraction(1,32),'128th'),(Fraction(1,64),'256th')]
    for factor,dots in ((Fraction(1),0),(Fraction(3,2),1),(Fraction(7,4),2)):
        for base,name in bases:
            if value==base*factor:return name,dots,None
    for actual,normal in ((3,2),(5,4),(7,4)):
        for base,name in bases:
            if value==base*Fraction(normal,actual):return name,0,(actual,normal)
    raise StudioError('Duração sem figura rítmica única. Divida o evento em notas ligadas.')

def write_duration_notation(note,notation):
    name,dots,tuplet=notation
    ET.SubElement(note,'type').text=name
    for _ in range(dots):ET.SubElement(note,'dot')
    if tuplet:
        modification=ET.SubElement(note,'time-modification')
        ET.SubElement(modification,'actual-notes').text=str(tuplet[0])
        ET.SubElement(modification,'normal-notes').text=str(tuplet[1])

def event_duration_notation(event,value):
    explicit=event.get('rhythm_notation')
    if not explicit:return duration_notation(value)
    if not isinstance(explicit,dict):raise StudioError('Confira a figura rítmica sugerida.')
    bases={'whole':Fraction(4),'half':Fraction(2),'quarter':Fraction(1),'eighth':Fraction(1,2),
           '16th':Fraction(1,4),'32nd':Fraction(1,8),'64th':Fraction(1,16),'128th':Fraction(1,32),'256th':Fraction(1,64)}
    name=explicit.get('type');dots=explicit.get('dots',0);ratio=explicit.get('tuplet')
    if name not in bases or type(dots)!=int or not 0<=dots<=2:raise StudioError('Confira a figura rítmica sugerida.')
    actual=normal=None
    if ratio is not None:
        if not isinstance(ratio,list) or len(ratio)!=2 or any(type(v)!=int or not 1<=v<=32 for v in ratio):raise StudioError('Confira a quiáltera sugerida.')
        actual,normal=ratio
    expected=bases[name]*Fraction(2**(dots+1)-1,2**dots)
    if ratio:expected*=Fraction(normal,actual)
    if expected!=value:raise StudioError('A figura rítmica não corresponde à duração informada.')
    return name,dots,tuple(ratio) if ratio else None

def parse_tab(text):
    """Read ASCII TAB and retain horizontal onset columns. Rhythm requires review."""
    lines = []
    for line in text.splitlines():
        match = re.match(r'^\s*([A-Ga-g](?:#|b)?\d?)?\s*\|(.+)$', line)
        if match and re.search(r'[-0-9xX]', match.group(2)):
            lines.append((match.group(1), match.group(2)))
        else:
            if lines:
                yield lines
                lines = []
    if lines:
        yield lines

def import_ascii(text, title='Tablatura importada'):
    systems = list(parse_tab(text))
    if not systems:
        raise StudioError('Nenhuma tablatura ASCII reconhecida. Confira as linhas e o caractere |.')
    count = len(systems[0])
    if count not in TUNINGS or any(len(s) != count for s in systems):
        raise StudioError('Cada sistema deve ter a mesma quantidade de cordas, entre 4 e 8.')
    measures = []
    for system in systems:
        rows = [row.split('|') for _, row in system]
        for column in range(max(map(len, rows))):
            events = {}
            for string, segments in enumerate(rows, 1):
                if column >= len(segments):
                    continue
                for match in re.finditer(r'\d+|[xX]', segments[column]):
                    token = match.group()
                    events.setdefault(match.start(), []).append({'string': string, 'fret': int(token) if token.isdigit() else None, 'muted': not token.isdigit()})
            if events:
                measures.append({'number': str(len(measures)+1), 'events': [{'notes': notes, 'duration': None, 'source_column': pos} for pos, notes in sorted(events.items())]})
    if not measures:
        raise StudioError('Não foram encontradas casas na tablatura.')
    return {'version': 1, 'title': title, 'strings': count, 'tuning': TUNINGS[count][:], 'tuning_confirmed': False, 'capo': 0, 'measures': measures, 'warnings': ['Confirme a afinação e as durações antes de exportar.', 'Técnicas e pausas precisam de revisão manual.']}

def export_project(project):
    try:
        count = int(project['strings']); tuning = [int(x) for x in project['tuning']]; capo = int(project.get('capo', 0))
        if count not in TUNINGS or len(tuning) != count or not project.get('tuning_confirmed') or any(not 0<=x<=127 for x in tuning) or not 0<=capo<=24:
            raise StudioError('Confirme uma afinação válida para todas as cordas e o capotraste.')
        meter=project.get('meter')
        if meter and (not all(isinstance(x,int) and x>0 for x in meter) or meter[1] not in (1,2,4,8,16,32)):
            raise StudioError('Confira a fórmula de compasso.')
        root = ET.Element('score-partwise', version='4.0')
        ET.SubElement(root, 'movement-title').text = str(project.get('title', 'Tablatura'))
        pl = ET.SubElement(root, 'part-list'); sp = ET.SubElement(pl, 'score-part', id='P1'); ET.SubElement(sp, 'part-name').text = 'Guitarra'
        part = ET.SubElement(root, 'part', id='P1'); divisions = 6720
        if not project['measures']: raise StudioError('O projeto precisa de pelo menos um compasso.')
        active_meter=meter
        for index, measure in enumerate(project['measures']):
            if not measure['events']: raise StudioError('Compasso '+str(measure.get('number',index+1))+' vazio. Acrescente uma pausa ou remova o compasso.')
            m = ET.SubElement(part, 'measure', number=str(measure.get('number', index+1)))
            local_meter=measure.get('meter')
            if local_meter and (len(local_meter)!=2 or not all(isinstance(x,int) and x>0 for x in local_meter) or local_meter[1] not in (1,2,4,8,16,32)):
                raise StudioError('Confira a fórmula de compasso no compasso '+str(measure.get('number',index+1))+'.')
            if local_meter:active_meter=local_meter
            if project.get('model_analyzed_pages'):
                if measure.get('meter_suggestion') and not local_meter:
                    raise StudioError('Confirme ou informe a fórmula de compasso no compasso '+str(measure.get('number',index+1))+'.')
                if active_meter:
                    total=sum((Fraction(str(e.get('duration') or 0)).limit_denominator(960) for e in measure['events']),Fraction(0))
                    if total>Fraction(active_meter[0]*4,active_meter[1]):raise StudioError('A duração ultrapassa a fórmula de compasso no compasso '+str(measure.get('number',index+1))+'. Confira o ritmo.')
            if index == 0:
                attr = ET.SubElement(m, 'attributes'); ET.SubElement(attr, 'divisions').text = str(divisions)
                first_meter=local_meter or meter
                if first_meter:
                    time = ET.SubElement(attr, 'time'); ET.SubElement(time, 'beats').text = str(first_meter[0]); ET.SubElement(time, 'beat-type').text = str(first_meter[1])
                clef = ET.SubElement(attr, 'clef'); ET.SubElement(clef, 'sign').text = 'TAB'; ET.SubElement(clef, 'line').text = '5'
                details = ET.SubElement(attr, 'staff-details'); ET.SubElement(details, 'staff-lines').text = str(count)
                for string, midi in enumerate(tuning, 1):
                    step, alter = STEPS[midi%12]; st = ET.SubElement(details, 'staff-tuning', line=str(count+1-string)); ET.SubElement(st, 'tuning-step').text = step
                    if alter: ET.SubElement(st, 'tuning-alter').text = str(alter)
                    ET.SubElement(st, 'tuning-octave').text = str(midi//12-1)
                if capo: ET.SubElement(details, 'capo').text = str(capo)
            elif local_meter:
                attr=ET.SubElement(m,'attributes');time=ET.SubElement(attr,'time');ET.SubElement(time,'beats').text=str(local_meter[0]);ET.SubElement(time,'beat-type').text=str(local_meter[1])
            tempo_value=measure.get('tempo') or (project.get('tempo') if index==0 else None)
            if tempo_value:
                tempo = int(tempo_value)
                if not 1<=tempo<=500: raise StudioError('Confira o andamento em BPM.')
                direction=ET.SubElement(m,'direction',placement='above'); dtype=ET.SubElement(direction,'direction-type'); metro=ET.SubElement(dtype,'metronome'); ET.SubElement(metro,'beat-unit').text='quarter'; ET.SubElement(metro,'per-minute').text=str(tempo); ET.SubElement(direction,'sound',tempo=str(tempo))
            if measure.get('comment'):
                direction=ET.SubElement(m,'direction',placement='above'); dtype=ET.SubElement(direction,'direction-type'); ET.SubElement(dtype,'words').text=str(measure['comment'])
            if measure.get('harmony'):
                match=re.fullmatch(r'([A-G])([#b]?)(maj7|m7|sus2|sus4|dim|aug|m|7|5)?(?:/([A-G])([#b]?))?',measure['harmony'].strip())
                if not match: raise StudioError('Cifra inválida no compasso '+str(measure.get('number',index+1)))
                step,acc,suffix,bass,bacc=match.groups(); h=ET.SubElement(m,'harmony'); r=ET.SubElement(h,'root'); ET.SubElement(r,'root-step').text=step
                if acc: ET.SubElement(r,'root-alter').text='1' if acc=='#' else '-1'
                kinds={'':'major','m':'minor','5':'power','7':'dominant','maj7':'major-seventh','m7':'minor-seventh','sus2':'suspended-second','sus4':'suspended-fourth','dim':'diminished','aug':'augmented'}
                ET.SubElement(h,'kind').text=kinds[suffix or '']
                if bass:
                    b=ET.SubElement(h,'bass');ET.SubElement(b,'bass-step').text=bass
                    if bacc: ET.SubElement(b,'bass-alter').text='1' if bacc=='#' else '-1'
            for event in measure['events']:
                if event.get('rest_conflict'):raise StudioError('Escolha entre pausa e notas no evento sinalizado antes de exportar.')
                raw_duration=Fraction(str(event.get('duration') or 0)); rounded=raw_duration.limit_denominator(960)
                if abs(float(raw_duration-rounded))>1e-7: raise StudioError('Confirme uma duração válida para cada evento.')
                duration = rounded*divisions
                if duration <= 0 or duration.denominator != 1: raise StudioError('Confirme uma duração válida para cada evento.')
                notation=event_duration_notation(event,rounded)
                if event.get('rest'):
                    note=ET.SubElement(m,'note'); ET.SubElement(note,'rest'); ET.SubElement(note,'duration').text=str(int(duration)); ET.SubElement(note,'voice').text='1';write_duration_notation(note,notation); continue
                notes = event.get('notes', [])
                if not notes: raise StudioError('Evento sem notas. Remova-o ou acrescente notas.')
                used=set()
                for nindex, n in enumerate(notes):
                    if n.get('needs_review'): raise StudioError('Confirme as notas sinalizadas para revisão antes de exportar.')
                    string, fret = int(n['string']), n.get('fret')
                    if not 1 <= string <= count or fret is None or not 0 <= int(fret) <= 36 or string in used:
                        raise StudioError('Confirme corda e casa de cada nota. Não repita cordas no mesmo evento.')
                    used.add(string)
                    note = ET.SubElement(m, 'note')
                    if nindex: ET.SubElement(note, 'chord')
                    pitch = ET.SubElement(note, 'pitch'); midi = tuning[string-1]+int(fret)+capo
                    if midi>127: raise StudioError('Altura da nota fora da faixa MIDI.')
                    step, alter = STEPS[midi%12]; ET.SubElement(pitch, 'step').text = step
                    if alter: ET.SubElement(pitch, 'alter').text = str(alter)
                    ET.SubElement(pitch, 'octave').text = str(midi//12-1); ET.SubElement(note, 'duration').text = str(int(duration))
                    tie=n.get('tie','')
                    if tie not in ('','start','stop','continue'): raise StudioError('Confira a ligadura de duração da nota.')
                    tie_types=('stop','start') if tie=='continue' else ((tie,) if tie else ())
                    for tie_type in tie_types: ET.SubElement(note,'tie',type=tie_type)
                    ET.SubElement(note, 'voice').text = '1'
                    write_duration_notation(note,notation)
                    if n.get('muted') or n.get('parenthesized'):
                        head=ET.SubElement(note, 'notehead',**({'parentheses':'yes'} if n.get('parenthesized') else {}));head.text='x' if n.get('muted') else 'normal'
                    notations = ET.SubElement(note, 'notations'); technique=n.get('technique','')
                    for tie_type in tie_types: ET.SubElement(notations,'tied',type=tie_type)
                    if technique.startswith('slide-'): ET.SubElement(notations,'slide',type=technique.split('-',1)[1],number='1')
                    tech = ET.SubElement(notations, 'technical'); ET.SubElement(tech, 'string').text = str(string); ET.SubElement(tech, 'fret').text = str(int(fret))
                    if technique.startswith('hammer-on-'): ET.SubElement(tech,'hammer-on',type=technique.rsplit('-',1)[1],number='1').text='H'
                    elif technique.startswith('pull-off-'): ET.SubElement(tech,'pull-off',type=technique.rsplit('-',1)[1],number='1').text='P'
                    elif technique in ('vibrato','palm-mute'): ET.SubElement(tech,'other-technical').text={'vibrato':'vibrato','palm-mute':'P.M.'}[technique]
                    elif technique=='tap': ET.SubElement(tech,'tap').text='T'
                    elif technique in ('pick-up','pick-down'): ET.SubElement(tech,{'pick-up':'up-bow','pick-down':'down-bow'}[technique])
                    elif technique=='harmonic': ET.SubElement(ET.SubElement(tech,'harmonic'),'natural')
                    elif technique=='bend':
                        amount=n.get('bend_alter')
                        if amount is None or not 0<float(amount)<=4: raise StudioError('Informe o intervalo do bend em semitons.')
                        b=ET.SubElement(tech,'bend');ET.SubElement(b,'bend-alter').text=str(amount)
        ET.indent(root, space='  ')
        return ET.tostring(root, encoding='unicode', xml_declaration=True)
    except (KeyError, TypeError, ValueError) as exc:
        if isinstance(exc, StudioError): raise
        raise StudioError('Projeto inválido: '+str(exc)) from exc

def unpack_mxl(data):
    """Read the declared root MusicXML from an MXL without extracting files."""
    if len(data)>16*1024*1024: raise StudioError('Arquivo MXL excede 16 MiB.')
    try:
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            infos=archive.infolist()
            if len(infos)>1000 or sum(i.file_size for i in infos)>32*1024*1024: raise StudioError('Arquivo MXL excede os limites de descompactação.')
            container=archive.read('META-INF/container.xml')
            if len(container)>128*1024 or b'<!DOCTYPE' in container.upper() or b'<!ENTITY' in container.upper(): raise StudioError('Contêiner MXL inválido.')
            root=ET.fromstring(container)
            candidates=[x.get('full-path') for x in root.iter() if x.tag.split('}')[-1]=='rootfile']
            if not candidates or not candidates[0]: raise StudioError('MXL sem arquivo principal.')
            name=candidates[0]
            if name.startswith('/') or '..' in name.split('/') or '\\' in name: raise StudioError('Caminho inválido no MXL.')
            item=archive.getinfo(name)
            if item.file_size>16*1024*1024: raise StudioError('MusicXML excede 16 MiB.')
            raw=archive.read(item)
            if b'<!ENTITY' in raw.upper() or re.search(br'<!DOCTYPE[^>]*\[',raw,re.I): raise StudioError('Entidades e DTD interna não são aceitas.')
            # XML declarations can specify other encodings.
            doc=ET.fromstring(raw)
            return ET.tostring(doc,encoding='unicode',xml_declaration=True)
    except (zipfile.BadZipFile,KeyError,ET.ParseError,UnicodeDecodeError,RuntimeError) as exc:
        raise StudioError('MXL inválido: '+str(exc)) from exc

def read_score(path):
    path=Path(path)
    return unpack_mxl(path.read_bytes()) if path.suffix.lower()=='.mxl' else path.read_text(encoding='utf8')

def read_xml(data):
    if len(data) > 16*1024*1024: raise StudioError('MusicXML excede 16 MiB.')
    if '<!ENTITY' in data.upper() or re.search(r'<!DOCTYPE[^>]*\[',data,re.I): raise StudioError('Entidades e DTD interna não são aceitas.')
    data=re.sub(r'<!DOCTYPE[^>]*>','',data,flags=re.I)
    try: root = ET.fromstring(data)
    except ET.ParseError as exc: raise StudioError('MusicXML inválido: '+str(exc)) from exc
    if root.tag != 'score-partwise': raise StudioError('Use MusicXML score-partwise.')
    return root

def normalize_oemer(data):
    """Correct Oemer 0.1.8's part-level default tempo and note element order."""
    root=read_xml(data)
    for part in root.findall('part'):
        first=part.find('measure')
        for sound in part.findall('sound'):
            part.remove(sound)
            # This value is hardcoded by Oemer, not read from the source.
            if sound.attrib != {'tempo':'90'} and first is not None:first.insert(0,sound)
        for note in part.findall('.//note'):
            voices=note.findall('voice')
            for voice in voices:
                note.remove(voice)
                following=('type','dot','accidental','time-modification','stem','notehead','notehead-text','staff','beam','notations','lyric','play','listen')
                index=next((i for i,child in enumerate(note) if child.tag in following),len(note))
                note.insert(index,voice)
    return ET.tostring(root,encoding='unicode',xml_declaration=True)

def notes_at_measure(measure, tuning):
    result = []
    for n in measure.findall('note'):
        if n.find('grace') is not None or n.find('rest') is not None: continue
        step = n.findtext('pitch/step'); octave = n.findtext('pitch/octave')
        if step in ('A', 'B', 'C', 'D', 'E', 'F', 'G') and octave is not None:
            pc = {'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}[step]
            midi = (int(octave)+1)*12+pc+int(n.findtext('pitch/alter','0'))
        else:
            string, fret = n.findtext('notations/technical/string'), n.findtext('notations/technical/fret')
            if not string or fret is None or int(string) not in tuning: continue
            midi = tuning[int(string)]+int(fret)
        result.append((midi, float(n.findtext('duration','1'))))
    return result

def analyse_chords(data, threshold=.90, insert=False):
    from harmony import analyse
    return analyse(data, threshold, insert)

def validate(data):
    root=read_xml(data); issues=[]
    try:
        from lxml import etree
        schema=etree.XMLSchema(etree.parse(str(Path(__file__).parent/'schema/musicxml.xsd')))
        doc=etree.fromstring(ET.tostring(root),etree.XMLParser(resolve_entities=False,no_network=True))
        if not schema.validate(doc):
            issues.extend({'part':None,'measure':None,'message':'MusicXML: '+error.message} for error in schema.error_log)
    except ImportError as exc: raise StudioError('Instale lxml para validar o esquema MusicXML.') from exc
    for part in root.findall('part'):
        strings=6; divisions=None; meter=None; tunings={}; capo=0; tab_staffs=set(); links={}
        for m in part.findall('measure'):
            a=m.find('attributes')
            if a is not None:
                strings=int(a.findtext('staff-details/staff-lines',str(strings)))
                for clef in a.findall('clef'):
                    if clef.findtext('sign')=='TAB': tab_staffs.add(clef.get('number','1'))
                for detail in a.findall('staff-details'):
                    cnt=int(detail.findtext('staff-lines',str(strings))); cp=int(detail.findtext('capo','0')); capo=cp
                    for t in detail.findall('staff-tuning'):
                        step=t.findtext('tuning-step'); octave=t.findtext('tuning-octave')
                        if step in ('A','B','C','D','E','F','G') and octave is not None:
                            pc={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}[step];tunings[cnt+1-int(t.get('line'))]=(int(octave)+1)*12+pc+int(t.findtext('tuning-alter','0'))
                divisions=int(a.findtext('divisions',str(divisions))) if a.find('divisions') is not None else divisions
                if a.find('time') is not None:
                    try: meter=(int(a.findtext('time/beats')),int(a.findtext('time/beat-type')))
                    except (TypeError,ValueError): meter=None
            pos=0; maximum=0
            def issue(message): issues.append({'part':part.get('id'),'measure':m.get('number'),'message':message})
            for item in m:
                if item.tag in ('backup','forward'):
                    dur=int(item.findtext('duration','0')); pos+=dur if item.tag=='forward' else -dur
                    if pos<0: issue('A voz retrocede antes do início do compasso.')
                if item.tag!='note': continue
                duration=int(item.findtext('duration','0'))
                if item.find('grace') is None and duration<=0: issue('Nota ou pausa sem duração positiva.')
                string=item.findtext('notations/technical/string'); fret=item.findtext('notations/technical/fret')
                if ((string is None)!=(fret is None) or (item.find('rest') is None and item.findtext('staff','1') in tab_staffs and (string is None or fret is None))): issue('Corda ou casa ausente.')
                if string and (not string.isdigit() or not 1<=int(string)<=strings): issue('Corda fora da faixa do instrumento.')
                if fret and (not fret.isdigit() or int(fret)>36): issue('Casa fora da faixa esperada.')
                if string and fret and string.isdigit() and fret.isdigit() and int(string) in tunings:
                    pitch=item.find('pitch'); step=pitch.findtext('step') if pitch is not None else None
                    if step in ('A','B','C','D','E','F','G'):
                        actual=({'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}[step]+int(pitch.findtext('alter','0')))%12
                        expected=(tunings[int(string)]+int(fret)+capo)%12
                        if actual!=expected: issue('Altura declarada não corresponde à corda, casa e afinação.')
                for link in item.findall('notations/slide')+item.findall('notations/glissando')+item.findall('notations/technical/hammer-on')+item.findall('notations/technical/pull-off'):
                    key=(link.tag,link.get('number','1'),item.findtext('voice','1'),string)
                    if link.get('type')=='start': links[key]=m.get('number')
                    elif link.get('type')=='stop':
                        if key not in links: issue('Técnica '+link.tag+' termina sem início correspondente.')
                        else: del links[key]
                if item.find('chord') is None: pos+=duration
                maximum=max(maximum,pos)
            if meter and divisions and maximum>meter[0]*4*divisions/meter[1]+.0001: issue('Duração ultrapassa a fórmula de compasso.')
        for key,measure in links.items(): issues.append({'part':part.get('id'),'measure':measure,'message':'Técnica '+key[0]+' iniciada sem término correspondente.'})
    return issues

def compare(left,right):
    """Compare musical content instead of indentation and graphical placement."""
    ignored={'default-x','default-y','relative-x','relative-y','font-size','font-family','font-style','font-weight','color','print-object','print-spacing','width','new-system','new-page'}
    def norm(node):
        return (node.tag,tuple(sorted((k,v) for k,v in node.attrib.items() if k not in ignored)),(node.text or '').strip(),tuple(norm(c) for c in node if c.tag not in ('print','stem','beam')))
    def collect(data):
        root=read_xml(data); out={}
        for part in root.findall('part'):
            divisions=1
            for i,m in enumerate(part.findall('measure')):
                attr=m.find('attributes')
                if attr is not None and attr.find('divisions') is not None: divisions=int(attr.findtext('divisions'))
                key=(part.get('id',''),m.get('number',str(i+1))); cursor=Fraction(0); last=Fraction(0)
                category={'notas':[],'ritmo':[],'técnicas':[],'cifras':[],'andamento':[],'afinação e compasso':[],'outras indicações':[],'letra':[]}
                for item in m:
                    dur=Fraction(int(item.findtext('duration','0')),divisions)
                    if item.tag=='backup': cursor-=dur; continue
                    if item.tag=='forward': cursor+=dur; continue
                    if item.tag=='note':
                        onset=last if item.find('chord') is not None else cursor
                        if item.find('chord') is None: last=cursor
                        location=(str(onset),item.findtext('voice','1'),item.findtext('staff','1'))
                        pitch=norm(item.find('pitch')) if item.find('pitch') is not None else ('pausa' if item.find('rest') is not None else 'sem altura')
                        technical=item.find('notations/technical')
                        string=technical.findtext('string') if technical is not None else None
                        fret=technical.findtext('fret') if technical is not None else None
                        category['notas'].append((location,pitch,string,fret))
                        category['ritmo'].append((location,str(dur),item.find('chord') is not None,item.find('grace') is not None))
                        for lyric in item.findall('lyric'): category['letra'].append((location,norm(lyric)))
                        notation=item.find('notations')
                        if notation is not None:
                            techniques=tuple(norm(x) for x in notation if x.tag!='technical')
                            if technical is not None: techniques+=tuple(norm(x) for x in technical if x.tag not in ('string','fret','fingering'))
                            if techniques: category['técnicas'].append((location,techniques))
                        if item.find('chord') is None and item.find('grace') is None: cursor+=dur
                    elif item.tag=='harmony': category['cifras'].append((str(cursor),norm(item)))
                    elif item.tag=='attributes':
                        for child in item:
                            if child.tag in ('staff-details','time','key','clef','transpose'): category['afinação e compasso'].append((str(cursor),norm(child)))
                    elif item.tag in ('sound','direction'):
                        target='andamento' if item.find('.//metronome') is not None or item.get('tempo') or item.find('.//sound[@tempo]') is not None else 'outras indicações'
                        category[target].append((str(cursor),norm(item)))
                    elif item.tag=='barline': category['outras indicações'].append((str(cursor),norm(item)))
                out[key]={k:sorted(v,key=repr) for k,v in category.items()}
        return out
    a,b=collect(left),collect(right); result=[]
    for p,m in sorted(a.keys()|b.keys()):
        key=(p,m)
        if key not in a or key not in b: result.append({'part':p,'measure':m,'change':'adicionado' if key not in a else 'removido'}); continue
        changed=[name for name in a[key] if a[key][name]!=b[key][name]]
        if changed:
            details={}
            for name in changed:
                before=Counter(a[key][name]); after=Counter(b[key][name])
                details[name]={'removed':list((before-after).elements()),'added':list((after-before).elements())}
            result.append({'part':p,'measure':m,'change':'alterado','categories':changed,'details':details})
    return result
