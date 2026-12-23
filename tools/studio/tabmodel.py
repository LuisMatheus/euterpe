"""Convert external guitar-model tokens to a reviewable Euterpe project."""
from fractions import Fraction
import re
from studio import StudioError, TUNINGS


def predictions_to_project(predictions, source, page_number):
    if source.get('strings')!=6:raise StudioError('O modelo de guitarra aceita seis cordas.')
    page=next((p for p in source.get('pages',[]) if p.get('number')==page_number),None)
    if page is None:raise StudioError('Página não encontrada.')
    if len(predictions)>20:raise StudioError('Limite de 20 sistemas por página.')
    systems=page.get('systems',[]);measures=[];warnings=set();capo_suggestion=None;seen=set()
    for prediction in predictions:
        si=prediction.get('system');tokens=prediction.get('tokens',[])
        if not isinstance(si,int) or not 0<=si<len(systems) or not isinstance(tokens,list) or len(tokens)>5000:raise StudioError('Resposta inválida do modelo de guitarra.')
        if si in seen:raise StudioError('Resposta repetida para um sistema de tablatura.')
        seen.add(si);system=systems[si];system_measures=[];measure=None;event=None;last_note=None
        meter=None;tempo=None;duration=None;dots=0;tuplet=None
        def end_event():
            nonlocal event,duration,dots,tuplet
            if event is None:return
            if event.get('rest') and event['notes']:
                event['rest_conflict']=True
                warnings.add('O modelo retornou pausa e notas no mesmo evento. Escolha uma delas.')
            if duration:
                length=Fraction(4,duration)*Fraction(2**(dots+1)-1,2**dots)
                if tuplet:length*=Fraction(tuplet[1],tuplet[0])
                if (length*6720).denominator!=1:warnings.add('Há durações que precisam ser divididas manualmente em notas ligadas.')
                else:
                    names={1:'whole',2:'half',4:'quarter',8:'eighth',16:'16th',32:'32nd',64:'64th'}
                    notation={'type':names[duration],'dots':dots}
                    if tuplet:notation['tuplet']=list(tuplet)
                    event['rhythm_guess']={'duration':float(length),'reason':'modelo de guitarra','confirmed':False,'notation':notation}
            if not event.get('rest') and not event['notes']:
                warnings.add('O modelo retornou um evento sem nota ou pausa. Revise o compasso.')
            event=None;duration=None;dots=0;tuplet=None
        def end_measure():
            nonlocal measure
            end_event()
            if measure is not None:
                if measure['events']:system_measures.append(measure)
                else:warnings.add('O modelo retornou um compasso vazio. Confira a imagem.')
            measure=None
        for token in tokens:
            if not isinstance(token,str):raise StudioError('Token inválido na resposta do modelo.')
            if token=='BAR':
                end_measure();measure={'number':'','page':page_number,'system':si,'events':[]}
                if meter:measure['meter_suggestion']=meter;meter=None
                if tempo:measure['tempo_suggestion']=tempo;tempo=None
            elif token=='END_BAR':end_measure()
            elif token=='BEAT':
                if measure is None:raise StudioError('O modelo retornou um evento fora de compasso.')
                end_event();event={'duration':None,'notes':[]};measure['events'].append(event);last_note=None
            elif (match:=re.fullmatch(r'TS_(\d+)_(\d+)',token)):
                beats,beat_type=map(int,match.groups())
                if 1<=beats<=32 and beat_type in (1,2,4,8,16,32):
                    if measure is not None:measure['meter_suggestion']=[beats,beat_type]
                    else:meter=[beats,beat_type]
                else:warnings.add('Uma fórmula de compasso precisa de revisão.')
            elif (match:=re.fullmatch(r'TEMPO_(\d+)',token)):
                value=int(match.group(1))
                if 1<=value<=500:
                    if measure is not None:measure['tempo_suggestion']=value
                    else:tempo=value
            elif (match:=re.fullmatch(r'CAPO_(\d+)',token)):
                value=int(match.group(1))
                if value<=24:capo_suggestion=value
            elif token=='REST' and event is not None:event['rest']=True
            elif (match:=re.fullmatch(r'DUR_(1|2|4|8|16|32|64)',token)) and event is not None:duration=int(match.group(1))
            elif (match:=re.fullmatch(r'DOTS_([12])',token)) and event is not None:dots=int(match.group(1))
            elif (match:=re.fullmatch(r'TUPLET_(\d+)_(\d+)',token)) and event is not None:
                a,b=map(int,match.groups())
                if 1<=a<=32 and 1<=b<=32:tuplet=(a,b)
            elif (match:=re.fullmatch(r'N_S([1-6])_F(\d+|X)',token)) and event is not None:
                string=7-int(match.group(1));value=match.group(2);fret=None if value=='X' else int(value)
                if fret is not None and fret>36: warnings.add('Uma casa sugerida está fora da faixa suportada.');fret=None
                last_note={'string':string,'fret':fret,'needs_review':True,'source':'modelo de guitarra'}
                if value=='X':last_note['muted']=True
                event['notes'].append(last_note)
            elif token.startswith('NTECH_') and last_note is not None:
                last_note.setdefault('model_techniques',[]).append(token[6:])
                if token in ('NTECH_TIE_START','NTECH_TIE_DEST'):last_note['tie_suggestion']='start' if token.endswith('START') else 'stop'
                elif token.startswith('NTECH_VIBRATO_'):last_note['technique_suggestion']={'technique':'vibrato','reason':'modelo de guitarra'}
                elif token=='NTECH_HARMONIC_NATURAL':last_note['technique_suggestion']={'technique':'harmonic','reason':'modelo de guitarra'}
            elif token not in ('<PAD>','<BOS>','<EOS>'):
                warnings.add('Há símbolos do modelo que precisam ser conferidos na imagem: '+token)
        end_measure()
        if len(system_measures)==len(system.get('cuts',[]))-1:
            cuts=system['cuts'];lines=system['lines'];spacing=abs(lines[1]-lines[0])
            for i,m in enumerate(system_measures):m['bbox']=[cuts[i],lines[0]-spacing,cuts[i+1],lines[-1]+spacing]
        measures.extend(system_measures)
        for warning in prediction.get('warnings',[]):warnings.add(str(warning))
    if len(seen)<len(systems):warnings.add('Nem todos os sistemas desta página foram retornados pelo modelo.')
    if not measures:raise StudioError('O modelo não encontrou compassos. Revise o recorte da tablatura.')
    current_meter=None
    for measure in measures:
        current_meter=measure.get('meter_suggestion') or current_meter
        guesses=[e.get('rhythm_guess') for e in measure['events']]
        if current_meter and all(guesses):
            total=sum((Fraction(str(g['duration'])).limit_denominator(960) for g in guesses),Fraction(0))
            if total>Fraction(current_meter[0]*4,current_meter[1]):
                measure['rhythm_issue']='As durações sugeridas ultrapassam a fórmula de compasso. Confira o ritmo na imagem.'
    for i,m in enumerate(measures):m['number']=str(i+1)
    title=str(source.get('title','Tablatura'));title=title if title.endswith(' — modelo de guitarra') else title+' — modelo de guitarra'
    result={'version':1,'title':title,'strings':6,
            'tuning':source.get('tuning',TUNINGS[6])[:],'tuning_confirmed':False,'capo':source.get('capo',0),
            'pages':source['pages'],'measures':measures,'model_analyzed_pages':[page_number],
            'warnings':['Confira todas as notas, cordas, casas, durações e técnicas na imagem.']+sorted(warnings)}
    if capo_suggestion is not None:result['capo_suggestion']=capo_suggestion
    return result
