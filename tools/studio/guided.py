"""Use score position and pitch to look for matching printed frets."""
import base64
from concurrent.futures import ThreadPoolExecutor
import subprocess
import cv2
import numpy as np
from visualocr import _image, _lines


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
    return result
