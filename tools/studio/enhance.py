"""Match advanced OMR candidates to verified TAB positions without inventing notes."""
from copy import deepcopy
from fractions import Fraction
from math import hypot
from studio import StudioError

EFFECTS={'slide':'slide-start','hammer_on':'hammer-on-stop','pull_off':'pull-off-stop','bend':'bend','bend_release':'bend','dead':'muted','harmonic':'harmonic','tap':'tap','strum_up':'pick-up','strum_down':'pick-down'}

def merge_candidates(project,page_number,result):
    project=deepcopy(project)
    page=next((p for p in project.get('pages',[]) if p['number']==page_number),None)
    if page is None: raise StudioError('Página não encontrada.')
    width,height=result.get('width'),result.get('height')
    if not width or not height: raise StudioError('Reconhecimento avançado sem dimensões de página.')
    measures=[m for m in project.get('measures',[]) if m.get('page')==page_number]
    if result.get('measureCount')==len(measures) and measures:
        for change in result.get('meterChanges',[]):
            index=change.get('measureIndex');beats=change.get('numerator');beat_type=change.get('denominator')
            if type(index)==int and 0<=index<len(measures) and type(beats)==int and 1<=beats<=32 and beat_type in (1,2,4,8,16,32):
                measures[index]['meter_suggestion']=[beats,beat_type]
        for change in result.get('tempoChanges',[]):
            index=change.get('measureIndex'); bpm=change.get('bpm');position=change.get('positionInMeasure')
            if type(index)==int and 0<=index<len(measures) and isinstance(bpm,(int,float)) and 1<=bpm<=500 and position==0:
                measures[index]['tempo_suggestion']=round(bpm)
    targets=[]
    for m in project['measures']:
        if m.get('page')!=page_number: continue
        for event in m['events']:
            for note in event.get('notes',[]):
                bbox=note.get('bbox'); string=note.get('string'); fret=note.get('fret')
                if bbox and string and fret is not None and 1<=string<=len(project['tuning']):
                    x=(bbox[0]+bbox[2])/2;y=(bbox[1]+bbox[3])/2
                    pitch=int(project['tuning'][string-1])+int(fret)+int(project.get('capo',0))
                    system=next((s for s in page.get('systems',[]) if s['lines'][0]-20<=y<=s['lines'][-1]+20 and s.get('x0',0)<=x<=s.get('x1',page['width'])),None)
                    spacing=abs(system['lines'][1]-system['lines'][0]) if system else 15
                    targets.append({'event':event,'note':note,'x':x,'y':y,'pitch':pitch,'tolerance':max(8,spacing*.8),'system':system,'spacing':spacing})
    used=set();matched=0
    for candidate in result.get('events',[]):
        if any(candidate.get(k) is None for k in ('x','y','midi')):continue
        x=float(candidate['x'])*page['width']/width;y=float(candidate['y'])*page['height']/height
        model_tuning=result.get('tabTuning')
        verified=(model_tuning==project.get('tuning') and int(project.get('capo',0))==0 and isinstance(candidate.get('tabString'),int) and isinstance(candidate.get('tabFret'),int) and 1<=candidate['tabString']<=len(model_tuning) and 0<=candidate['tabFret']<=36)
        guided=(isinstance(candidate.get('guidedString'),int) and isinstance(candidate.get('guidedFret'),int) and 1<=candidate['guidedString']<=len(project['tuning']) and 0<=candidate['guidedFret']<=36 and project['tuning'][candidate['guidedString']-1]+candidate['guidedFret']+int(project.get('capo',0))==int(candidate['midi']))
        explicit_string=candidate['tabString'] if verified else candidate['guidedString'] if guided else None
        options=[]
        for i,t in enumerate(targets):
            if i in used or t['pitch']%12!=int(candidate['midi'])%12:continue
            if explicit_string and t['note'].get('string')!=explicit_string:continue
            dx=abs(x-t['x']);dy=abs(y-t['y'])
            system=t.get('system'); above=system and system['x0']<=x<=system['x1'] and 0<=system['lines'][0]-y<=12*t['spacing']
            if dx<=t['tolerance'] and (dy<=t['tolerance'] or above):
                options.append((dx+(0 if dy<=t['tolerance'] else 2*t['tolerance'])+dy*.01,i))
        if not options:
            system=next((s for s in page.get('systems',[]) if s['x0']<=x<=s['x1'] and s['lines'][0]-8<=y<=s['lines'][-1]+8),None)
            if not system:
                # A standard-notation note above the TAB has no known string.
                # Preserve it as an explicitly unresolved candidate for review.
                candidates=[]
                for si,s in enumerate(page.get('systems',[])):
                    gap=s['lines'][0]-y; spacing=abs(s['lines'][1]-s['lines'][0])
                    if s['x0']<=x<=s['x1'] and 0<=gap<=12*spacing:candidates.append((gap,si,s,spacing))
                if not candidates:continue
                _,si,system,spacing=min(candidates,key=lambda z:z[0])
                measure=next((m for m in project['measures'] if m.get('page')==page_number and m.get('system')==si and m.get('bbox') and m['bbox'][0]<=x<m['bbox'][2]),None)
                if measure is None:continue
                event=next((e for e in measure['events'] if abs(e.get('source_x',-1000)-x)<spacing*.55),None)
                if event and any(n.get('model_pitch_midi')==int(candidate['midi']) and (not explicit_string or not n.get('string') or n['string']==explicit_string) for n in event.get('notes',[])):continue
                string=candidate['tabString'] if verified else candidate['guidedString'] if guided else None
                fret=candidate['tabFret'] if verified else candidate['guidedFret'] if guided else None
                marker_y=system['lines'][string-1] if string else system['lines'][0]-spacing*.25
                source=('padrão visual da página' if guided and candidate.get('guidedMethod')=='padrão visual da página' else 'partitura e TAB' if verified or guided else 'partitura')
                note={'string':string,'fret':fret,'model_pitch_midi':int(candidate['midi']),'bbox':[x-5,marker_y-5,x+5,marker_y+5],'page':page_number,'needs_review':True,'source':source}
                if event:event['notes'].append(note)
                else:
                    event={'source_x':x,'notes':[note],'duration':None};measure['events'].append(event);measure['events'].sort(key=lambda e:e.get('source_x',0))
                targets.append({'event':event,'note':note,'x':x,'y':marker_y,'pitch':int(candidate['midi']),'tolerance':max(8,spacing*.8),'system':system,'spacing':spacing});idx=len(targets)-1
                # Duration and technique suggestions below remain unconfirmed.
            else:
                idx=None
            if idx is not None:
                pass
            else:
                spacing=abs(system['lines'][1]-system['lines'][0]); string=min(range(len(system['lines'])),key=lambda i:abs(system['lines'][i]-y))+1
                if abs(system['lines'][string-1]-y)>spacing*.45 or string>len(project['tuning']):continue
                fret=int(candidate['midi'])-int(project['tuning'][string-1])-int(project.get('capo',0))
                if not 0<=fret<=36:continue
                location=next((t for t in targets if t['note'].get('string')==string and abs(t['x']-x)<=t['tolerance'] and abs(t['y']-y)<=t['tolerance']),None)
                if location:
                    location['note']['fret_suggestion']=fret;location['note']['needs_review']=True
                    continue
                measure=next((m for m in project['measures'] if m.get('page')==page_number and m.get('bbox') and m['bbox'][0]<=x<m['bbox'][2] and m['bbox'][1]<=y<=m['bbox'][3]),None)
                if measure is None:continue
                event=next((e for e in measure['events'] if abs(e.get('source_x',-1000)-x)<spacing*.55 and all(n.get('string')!=string for n in e.get('notes',[]))),None)
                note={'string':string,'fret':fret,'bbox':[x-5,y-6,x+5,y+6],'page':page_number,'needs_review':True,'source':'análise avançada'}
                if event:event['notes'].append(note)
                else:
                    event={'source_x':x,'notes':[note],'duration':None};measure['events'].append(event);measure['events'].sort(key=lambda e:e.get('source_x',0))
                targets.append({'event':event,'note':note,'x':x,'y':y,'pitch':int(candidate['midi']),'tolerance':max(8,spacing*.8),'system':system,'spacing':spacing})
                idx=len(targets)-1
        else:idx=min(options)[1]
        used.add(idx);target=targets[idx];matched+=1
        duration=candidate.get('durationBeats')
        if candidate.get('durationFallback') is False and candidate.get('startBeat') is not None and isinstance(duration,(float,int)) and 0<duration<=16:
            duration=float(Fraction(duration).limit_denominator(96))
            old=target['event'].get('rhythm_guess')
            if not old or abs(old['duration']-duration)<.0001:
                target['event']['rhythm_guess']={'duration':duration,'reason':'análise musical avançada','confirmed':False}
            else:target['event']['rhythm_conflict']=[old['duration'],duration]
        effect=candidate.get('guitarEffect') or {}; kind=EFFECTS.get(effect.get('type'))
        if kind:
            suggestion={'technique':kind,'reason':'análise musical avançada'}
            if kind=='bend' and isinstance(effect.get('semitones'),(float,int)) and 0<effect['semitones']<=4:suggestion['bend_alter']=effect['semitones']
            target['note']['technique_suggestion']=suggestion
        elif effect.get('vibrato'):target['note']['technique_suggestion']={'technique':'vibrato','reason':'análise musical avançada'}
    # Help prioritise review without removing any OCR candidates. Missing or
    # transposed model pitches are possible, so this is never confirmation.
    for target in targets:
        note=target['note'];system=target.get('system');spacing=target['spacing']
        if note.get('origin')!='imagem' or not system:continue
        nearby=[]
        for c in result.get('events',[]):
            if any(not isinstance(c.get(k),(float,int)) for k in ('x','y','midi')):continue
            x=float(c['x'])*page['width']/width;y=float(c['y'])*page['height']/height
            if not (system['x0']<=x<=system['x1'] and system['lines'][0]-12*spacing<=y<=system['lines'][-1]+spacing):continue
            nearby.append((x,int(c['midi'])))
        if nearby:
            note['model_corroborated']=any(abs(x-target['x'])<=max(8,spacing*.8) and abs(pitch-target['pitch'])<=1 for x,pitch in nearby)
    return project,matched
