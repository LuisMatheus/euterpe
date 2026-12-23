"""Use score position and pitch to look for matching printed frets."""
import base64
from concurrent.futures import ThreadPoolExecutor
import subprocess
import cv2
import numpy as np
from visualocr import _image, _lines


def recover_patterns(project, page, result, clean):
    """Suggest repeated fret glyphs, using only examples on this page.

    Examples are anchored by agreement with the model's pitch, or by its
    reported TAB position in the same tuning. They are not ground truth: every
    resulting position is still explicitly marked for review by the caller.
    """
    systems=page.get('systems',[]); tuning=project.get('tuning',[])
    width,height=result.get('width'),result.get('height')
    if not systems or not width or not height or not tuning:return result
    capo=int(project.get('capo',0)); locations=[]
    for c in result.get('events',[])[:600]:
        if any(not isinstance(c.get(k),(int,float)) for k in ('x','y','midi')):continue
        x=float(c['x'])*page['width']/width; y=float(c['y'])*page['height']/height
        available=[]
        for s in systems:
            sp=abs(s['lines'][1]-s['lines'][0]); gap=s['lines'][0]-y
            if s['x0']<=x<=s['x1'] and 0<=gap<=12*sp:available.append((gap,s,sp))
        if available:
            _,system,spacing=min(available,key=lambda value:value[0])
            locations.append((c,x,system,spacing))
    templates={}
    def store(fret,roi,spacing):
        if not 0<=fret<=36 or len(templates.get(fret,[]))>=12:return
        if roi.size and 4<=roi.shape[1]<=spacing*2.2 and 5<=roi.shape[0]<=spacing*1.2 and cv2.countNonZero(roi)>=5 and np.std(roi)>10:
            templates.setdefault(fret,[]).append((roi.copy(),spacing))
    # OCR-derived examples must also agree with a separately recognised pitch.
    for measure in project.get('measures',[]):
        if measure.get('page')!=page.get('number'):continue
        for event in measure.get('events',[]):
            for note in event.get('notes',[]):
                box=note.get('bbox');string=note.get('string');fret=note.get('fret')
                if not box or len(box)!=4 or not isinstance(string,int) or not 1<=string<=len(tuning) or not isinstance(fret,int):continue
                x=(box[0]+box[2])/2;y=(box[1]+box[3])/2
                possible=[(s,abs(s['lines'][1]-s['lines'][0])) for s in systems if len(s['lines'])>=string and s['x0']<=x<=s['x1'] and s['lines'][0]-20<=y<=s['lines'][-1]+20]
                if not possible:continue
                system,spacing=min(possible,key=lambda pair:abs(pair[0]['lines'][string-1]-y))
                pitch=int(tuning[string-1])+fret+capo
                if not any(s is system and abs(x-cx)<max(7,spacing*.6) and int(c['midi'])==pitch for c,cx,s,_ in locations):continue
                x0,y0,x1,y1=map(round,box)
                roi=clean[max(0,y0-2):min(clean.shape[0],y1+2),max(0,x0-2):min(clean.shape[1],x1+2)]
                store(fret,roi,spacing)
    # Additional examples come from model TAB positions only when the declared
    # tuning and pitch agree. Their appearance remains an unverified hint.
    if result.get('tabTuning')==tuning and capo==0:
        for c,x,system,spacing in locations:
            string,fret=c.get('tabString'),c.get('tabFret')
            if not isinstance(string,int) or not isinstance(fret,int) or not 1<=string<=len(tuning) or int(tuning[string-1])+fret!=int(c['midi']):continue
            row=system['lines'][string-1]
            crop=clean[max(0,int(row-spacing*.5)):min(clean.shape[0],int(row+spacing*.5)+1),max(0,int(x-spacing*.7)):min(clean.shape[1],int(x+spacing*.7)+1)]
            if not crop.size:continue
            coords=cv2.findNonZero(crop)
            if coords is None:continue
            bx,by,bw,bh=cv2.boundingRect(coords)
            if bw<3 or bh<5 or bw>spacing*1.5 or bh>spacing:continue
            roi=crop[max(0,by-1):min(crop.shape[0],by+bh+1),max(0,bx-1):min(crop.shape[1],bx+bw+1)]
            store(fret,roi,spacing)
    for c,x,system,spacing in locations:
        if c.get('tabString') is not None or c.get('guidedString') is not None:continue
        options=[]
        for string,row in enumerate(system['lines'],1):
            if string>len(tuning):break
            fret=int(c['midi'])-int(tuning[string-1])-capo
            if fret not in templates:continue
            roi=clean[max(0,int(row-spacing*.6)):min(clean.shape[0],int(row+spacing*.6)+1),max(0,int(x-spacing)):min(clean.shape[1],int(x+spacing)+1)]
            best=0.0
            for template,source_spacing in templates[fret]:
                if abs(source_spacing-spacing)>spacing*.20 or roi.shape[0]<template.shape[0] or roi.shape[1]<template.shape[1]:continue
                score=float(cv2.matchTemplate(roi,template,cv2.TM_CCOEFF_NORMED).max())
                best=max(best,score)
            options.append((best,string,fret))
        options.sort(reverse=True)
        if options and options[0][0]>=.75 and (len(options)==1 or options[0][0]-options[1][0]>=.05):
            _,c['guidedString'],c['guidedFret']=options[0]
            c['guidedMethod']='padrão visual da página'
    return result


def recover_frets(project, page_number, result):
    """Add tentative string/fret positions to model events when OCR agrees.

    The source page and inferred pitch must both agree. Candidates are never
    accepted automatically and remain marked for review by the caller.
    """
    page=next((p for p in project.get('pages',[]) if p.get('number')==page_number),None)
    if not page or not page.get('image','').startswith('data:image/png;base64,'):
        return result
    raw=base64.b64decode(page['image'].split(',',1)[1],validate=True)
    gray=_image(raw); binary,horizontal,_=_lines(gray)
    systems=page.get('systems',[])
    if not systems:return result
    spacing=min(abs(s['lines'][1]-s['lines'][0]) for s in systems)
    count=project.get('strings',6)
    vertical=cv2.morphologyEx(binary,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_RECT,(1,max(8,int(spacing*(count-1)*.75)))))
    clean=cv2.subtract(cv2.subtract(binary,horizontal),vertical)
    clean=cv2.morphologyEx(clean,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_RECT,(1,3)))
    width,height=result.get('width'),result.get('height')
    if not width or not height:return result
    tuning=project.get('tuning',[]);capo=int(project.get('capo',0)); jobs=[]; truncated=False
    for index,candidate in enumerate(result.get('events',[])):
        if len(jobs)>=600:
            truncated=True;break
        if candidate.get('tabString') is not None or any(candidate.get(k) is None for k in ('x','y','midi')):continue
        x=float(candidate['x'])*page['width']/width;y=float(candidate['y'])*page['height']/height
        possible=[]
        for system in systems:
            distance=system['lines'][0]-y; sp=abs(system['lines'][1]-system['lines'][0])
            if system['x0']<=x<=system['x1'] and -sp*count<=distance<=12*sp:
                possible.append((abs(distance),system,sp))
        if not possible:continue
        _,system,sp=min(possible,key=lambda item:item[0])
        # Avoid doing another OCR pass for notes already recognized in the TAB.
        matched=False
        for measure in project.get('measures',[]):
            if measure.get('page')!=page_number:continue
            for event in measure.get('events',[]):
                for note in event.get('notes',[]):
                    box=note.get('bbox');string=note.get('string');fret=note.get('fret')
                    if not box or not isinstance(string,int) or not 1<=string<=len(tuning) or fret is None:continue
                    nx=(box[0]+box[2])/2;ny=(box[1]+box[3])/2
                    if abs(nx-x)<=max(8,sp*.8) and system['lines'][0]-sp<=ny<=system['lines'][-1]+sp and (tuning[string-1]+int(fret)+capo-int(candidate['midi']))%12==0:
                        matched=True;break
                if matched:break
            if matched:break
        if matched:continue
        for s,row in enumerate(system['lines'],1):
            if s>len(tuning):break
            fret=int(candidate['midi'])-int(tuning[s-1])-capo
            if not 0<=fret<=36:continue
            hw=max(6,int(round(sp*.88)));hh=max(5,int(round(sp*.58)))
            left=max(0,int(x)-hw);right=min(clean.shape[1],int(x)+hw+1)
            top=max(0,int(row)-hh);bottom=min(clean.shape[0],int(row)+hh+1)
            roi=clean[top:bottom,left:right]
            if roi.size==0 or np.count_nonzero(roi)<5:continue
            if len(jobs)>=600:
                truncated=True;break
            jobs.append((index,s,fret,roi.copy()))
    def recognize(job):
        index,string,fret,roi=job
        enlarged=cv2.resize(255-roi,None,fx=4,fy=4,interpolation=cv2.INTER_CUBIC)
        enlarged=cv2.copyMakeBorder(enlarged,12,12,12,12,cv2.BORDER_CONSTANT,value=255)
        success,encoded=cv2.imencode('.png',enlarged)
        if not success:return None
        try:
            done=subprocess.run(['tesseract','stdin','stdout','--psm','10','-c','tessedit_char_whitelist=0123456789'],input=encoded.tobytes(),capture_output=True,timeout=8,check=True)
        except (subprocess.SubprocessError,OSError):return None
        output=done.stdout.decode('utf-8',errors='replace').strip()
        return (index,string,fret) if output==str(fret) else None
    matches={}
    with ThreadPoolExecutor(max_workers=2) as pool:
        for item in pool.map(recognize,jobs):
            if item:matches.setdefault(item[0],set()).add((item[1],item[2]))
    if truncated:
        result.setdefault('warnings',[]).append('A leitura localizada atingiu o limite de 600 recortes nesta página.')
    for index,positions in matches.items():
        if len(positions)==1:
            string,fret=next(iter(positions))
            result['events'][index]['guidedString']=string
            result['events'][index]['guidedFret']=fret
    return recover_patterns(project,page,result,clean)
