"""Recognise frets on staff lines. Every result remains editable in review."""
from __future__ import annotations
import base64
import io
import re
import subprocess
import tempfile
from pathlib import Path

import cv2
import fitz
import numpy as np
from PIL import Image
from studio import StudioError, TUNINGS

MAX_PIXELS = 24_000_000

def _image(data):
    image = Image.open(io.BytesIO(data))
    if image.width * image.height > MAX_PIXELS: raise StudioError('Imagem grande demais. Limite de 24 megapixels por página.')
    return cv2.cvtColor(np.asarray(image.convert('RGB')),cv2.COLOR_RGB2GRAY)

def _lines(gray):
    # Invert dark backgrounds and extract long horizontal rules.
    if np.median(gray) < 128: gray=255-gray
    binary = cv2.threshold(gray,0,255,cv2.THRESH_BINARY_INV+cv2.THRESH_OTSU)[1]
    height,width = binary.shape
    horizontal = cv2.morphologyEx(binary,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_RECT,(max(25,width//18),1)))
    counts = np.count_nonzero(horizontal,axis=1)
    rows = np.flatnonzero(counts > max(24,width*.14))
    clusters = []
    for y in rows:
        if not clusters or y > clusters[-1][-1]+2: clusters.append([int(y)])
        else: clusters[-1].append(int(y))
    return binary,horizontal,[round(sum(c)/len(c)) for c in clusters]

def _staffs(rows, count=6):
    found=[]; i=0
    while i+count<=len(rows):
        group=rows[i:i+count]; diffs=np.diff(group); spacing=float(np.median(diffs))
        tolerance=max(2,spacing*.22)
        more_before=i>0 and abs((group[0]-rows[i-1])-spacing)<=tolerance
        more_after=i+count<len(rows) and abs((rows[i+count]-group[-1])-spacing)<=tolerance
        if 5 <= spacing <= 120 and max(abs(d-spacing) for d in diffs)<=tolerance and not more_before and not more_after:
            # A subset of a larger staff is not a complete instrument.
            found.append((group,spacing)); i+=count
        else: i+=1
    return found

def _vector_words(page,scale):
    return [(round(x0*scale),round(y0*scale),round(x1*scale),round(y1*scale),text) for x0,y0,x1,y1,text,*_ in page.get_text('words') if re.fullmatch(r'\(?\d{1,2}\)?|[xX]',text)]

def _ocr_words(binary,horizontal,staffs):
    # Read each string separately so sparse isolated fret numbers are recognised.
    cleaned=cv2.subtract(binary,horizontal)
    if staffs:
        staff_height=min(spacing*(len(group)-1) for group,spacing in staffs)
        vertical=cv2.morphologyEx(binary,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_RECT,(1,max(8,int(staff_height*.75)))))
        cleaned=cv2.subtract(cleaned,vertical)
    cleaned=cv2.morphologyEx(cleaned,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_RECT,(1,3)))
    words=[]
    with tempfile.TemporaryDirectory() as d:
        for group,spacing in staffs:
            for row in group:
                # Sparse-layout OCR on a wider crop recovers small digits next to
                # bends and slides, while the centre filter prevents assigning
                # a neighbouring string's digit to this string.
                passes=[(.48,7)]
                if spacing<=24: passes.append((.70,11))
                row_words=[]
                for half,psm in passes:
                    top=max(0,int(row-spacing*half)); bottom=min(cleaned.shape[0],int(row+spacing*half)+1)
                    band=cleaned[top:bottom,:]
                    if np.count_nonzero(band)<10: continue
                    scale=max(1,min(4,int(round(48/spacing))))
                    enlarged=cv2.resize(255-band,None,fx=scale,fy=scale,interpolation=cv2.INTER_CUBIC)
                    path=str(Path(d)/'notes.png'); cv2.imwrite(path,enlarged)
                    command=['tesseract',path,'stdout','--psm',str(psm),'-c','tessedit_char_whitelist=0123456789xX','tsv']
                    result=subprocess.run(command,capture_output=True,text=True,timeout=30,check=True)
                    if psm==7 and not any(len(line.split('\t'))>=12 and line.split('\t')[11] for line in result.stdout.splitlines()[1:]):
                        command[4]='6'
                        result=subprocess.run(command,capture_output=True,text=True,timeout=30,check=True)
                    for line in result.stdout.splitlines()[1:]:
                        cols=line.split('\t')
                        if len(cols)<12 or not re.fullmatch(r'\d{1,2}|[xX]',cols[11]): continue
                        try:
                            x,y,w,h=map(int,cols[6:10]); confidence=float(cols[10])/100
                        except ValueError: continue
                        x,y,x2,y2=x/scale,y/scale+top,(x+w)/scale,(y+h)/scale+top
                        if abs((y+y2)/2-row)>spacing*.5:continue
                        xc=(x+x2)/2
                        if any(abs(xc-(old[0]+old[2])/2)<max(3,spacing*.45) for old in row_words):continue
                        row_words.append((x,y,x2,y2,cols[11],confidence,'imagem'))
                words.extend(row_words)
    return words

def _ocr_annotations(gray):
    image=255-gray if np.median(gray)<128 else gray
    with tempfile.TemporaryDirectory() as d:
        path=str(Path(d)/'page.png');cv2.imwrite(path,image)
        output=subprocess.run(['tesseract',path,'stdout','--psm','11','tsv'],capture_output=True,text=True,timeout=90,check=True).stdout
    result=[]
    for line in output.splitlines()[1:]:
        cols=line.split('\t')
        if len(cols)<12: continue
        text=cols[11].strip()
        if not text: continue
        try: x,y,w,h=map(int,cols[6:10])
        except ValueError: continue
        result.append((x,y,x+w,y+h,text))
    return result

def _barlines(binary, group, x0, x1, spacing):
    top,bottom=group[0],group[-1]
    crop=binary[max(0,top-2):min(binary.shape[0],bottom+3),x0:x1]
    if crop.size==0: return [x0,x1]
    lengths=np.count_nonzero(crop,axis=0)
    xs=np.flatnonzero(lengths>spacing*(len(group)-1)*.8)
    clusters=[]
    for x in xs:
        if not clusters or x>clusters[-1][-1]+3: clusters.append([int(x)])
        else: clusters[-1].append(int(x))
    cuts=[x0+round(sum(c)/len(c)) for c in clusters]
    cuts=[x for x in cuts if x>x0+spacing and x<x1-spacing]
    filtered=[]
    for x in cuts:
        if not filtered or x-filtered[-1]>spacing: filtered.append(x)
    return [x0]+filtered+[x1]

def _rhythm_suggestions(binary, group, spacing, events, left, right):
    """Locate beam bars below TAB, leaving every suggested duration unconfirmed."""
    if len(events)<2: return
    top=int(group[-1]+spacing*.4); bottom=min(binary.shape[0],int(group[-1]+spacing*4.2))
    if bottom<=top: return
    region=binary[top:bottom,max(0,int(left)):min(binary.shape[1],int(right))]
    if not region.size: return
    horizontal=cv2.morphologyEx(region,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_RECT,(max(8,int(spacing*1.2)),1)))
    amount,labels,stats,_=cv2.connectedComponentsWithStats(horizontal,8)
    beams=[]
    for x,y,w,h,area in stats[1:]:
        if w>=spacing*1.2 and h<=spacing*.6: beams.append((x+left,x+w+left,y+top,y+h+top))
    for event in events:
        x=event['source_x']; applicable=[b for b in beams if b[0]-spacing*.4<=x<=b[1]+spacing*.4]
        if not applicable: continue
        # At least two aligned attacks must fall under a beam.
        applicable=[b for b in applicable if sum(b[0]-spacing*.4<=e['source_x']<=b[1]+spacing*.4 for e in events)>=2]
        if not applicable: continue
        levels=[]
        for b in sorted(applicable,key=lambda value:value[2]):
            if not levels or abs(b[2]-levels[-1])>max(2,spacing*.12): levels.append(b[2])
        if len(levels)>2: continue
        event['rhythm_guess']={'duration':.25 if len(levels)==2 else .5,'reason':'duas barras rítmicas' if len(levels)==2 else 'uma barra rítmica','confirmed':False}

def scan_page(gray, vector_words=None, count=6, page_number=1, enable_ocr=True, annotations=None):
    binary,horizontal,lines=_lines(gray)
    staffs=_staffs(lines,count)
    # Beam bars in the standard staff can masquerade as a sixth TAB line.
    # Real TAB rules span approximately the same width across every string.
    def same_width(group):
        lengths=[int(np.count_nonzero(horizontal[max(0,y-1):y+2,:].any(axis=0))) for y in group]
        # Glyphs and techniques can interrupt a substantial part of a real line.
        return min(lengths)>=.70*float(np.median(lengths))
    staffs=[(group,spacing) for group,spacing in staffs if same_width(group)]
    if len(staffs)>1:
        typical=float(np.median([spacing for _,spacing in staffs]))
        staffs=[(group,spacing) for group,spacing in staffs if spacing>=typical*.75]
    if not staffs: return [], []
    words=[]
    if vector_words:
        words=[(*w, .98, 'vetor') for w in vector_words]
    # Vector text carries much better geometry and avoids reading glyphs twice.
    missing=[(group,spacing) for group,spacing in staffs if not any(group[0]-spacing*.55 <= (w[1]+w[3])/2 <= group[-1]+spacing*.55 for w in words)]
    if missing and enable_ocr: words.extend(_ocr_words(binary,horizontal,missing))
    systems=[]; measures=[]
    for system_index,(group,spacing) in enumerate(staffs):
        # Estimate endpoints from the union of horizontal line pixels.
        lefts=[]; rights=[]
        for y in group:
            cols=np.flatnonzero(horizontal[max(0,y-1):y+2,:].any(axis=0))
            if len(cols): lefts.append(int(cols[0])); rights.append(int(cols[-1]))
        if len(lefts)<count: continue
        x0=max(0,int(np.median(lefts))); x1=min(gray.shape[1],int(np.median(rights))+1)
        if x1-x0<spacing*8: continue
        cuts=_barlines(binary,group,x0,x1,spacing)
        system={'page':page_number,'lines':group,'x0':x0,'x1':x1,'cuts':cuts}
        systems.append(system)
        buckets=[[] for _ in range(len(cuts)-1)]
        for x,y,x2,y2,raw,confidence,origin in words:
            xc=(x+x2)/2; yc=(y+y2)/2
            if not (x0<=xc<x1 and group[0]-spacing*.55<=yc<=group[-1]+spacing*.55): continue
            string=int(round((yc-group[0])/spacing))+1
            if not 1<=string<=count or abs(yc-group[string-1])>spacing*.55: continue
            token=raw.strip('()'); fret=int(token) if token.isdigit() else None
            if fret is not None and fret>36: continue
            bar=next((i for i in range(len(cuts)-1) if cuts[i]<=xc<cuts[i+1]),None)
            if bar is not None:
                buckets[bar].append({'x':xc,'string':string,'fret':fret,'muted':fret is None,'parenthesized':raw.startswith('(') and raw.endswith(')'),'confidence':round(confidence,2),'needs_review':origin!='vetor' or confidence<.90,'origin':origin,'bbox':[x,y,x2,y2],'page':page_number,'raw':raw})
        for i,notes in enumerate(buckets):
            # Preserve empty measures for later review. Notes at the same x form one attack.
            notes.sort(key=lambda n:n['x']); events=[]
            for n in notes:
                if events and abs(n['x']-events[-1]['source_x'])<=max(3,spacing*.55) and all(old['string']!=n['string'] for old in events[-1]['notes']):
                    events[-1]['notes'].append(n)
                else: events.append({'source_x':n['x'],'notes':[n],'duration':None})
            _rhythm_suggestions(binary,group,spacing,events,cuts[i],cuts[i+1])
            hints=[]; comment_words=[]
            for ax,ay,ax2,ay2,label in annotations or []:
                if not cuts[i]<=(ax+ax2)/2<cuts[i+1]: continue
                if group[0]-spacing*7 <= ay2 < group[0]-spacing*.7 and re.fullmatch(r'[A-G][#b]?(?:m|5|7|maj7|m7|sus2|sus4|dim|aug)?',label):
                    hints.append({'kind':'harmony','text':label,'bbox':[ax,ay,ax2,ay2]})
                elif group[-1]<=ay<group[-1]+spacing*2.2 and label in ('H','P','sl.','P.M.','P.M'):
                    hints.append({'kind':'technique','text':label,'bbox':[ax,ay,ax2,ay2]})
                elif group[0]-spacing*4<=ay2<group[0] and (label.lower() in ('full','vibrato','bend') or re.fullmatch(r'[0-9]+/[0-9]+',label)):
                    hints.append({'kind':'technique','text':label,'bbox':[ax,ay,ax2,ay2]})
                elif group[0]-spacing*7<=ay2<group[0]-spacing*.7 and re.search(r'[A-Za-zÀ-ÿ]{3}',label):
                    comment_words.append((ax,ay,label))
            if comment_words:
                comment_words.sort(key=lambda w:(round(w[1]/max(spacing*.75,1)),w[0]))
                text=' '.join(w[2] for w in comment_words)
                if len(text)<=200: hints.append({'kind':'comment','text':text})
            measures.append({'number':str(len(measures)+1),'page':page_number,'system':system_index,'bbox':[cuts[i],group[0]-spacing,cuts[i+1],group[-1]+spacing],'events':events,'candidates':hints})
    return systems,measures

def scan_document(data, filename, count=6):
    if count not in TUNINGS: raise StudioError('Use de quatro a oito cordas.')
    if len(data)>16*1024*1024: raise StudioError('Arquivo excede 16 MiB.')
    ext=Path(filename).suffix.lower(); pages=[]; measures=[]; tempo_candidates=[]
    if ext=='.pdf':
        doc=fitz.open(stream=data,filetype='pdf')
        if doc.needs_pass: raise StudioError('PDF protegido por senha não é suportado.')
        if doc.page_count>40: raise StudioError('Limite de 40 páginas por documento.')
        total_pixels=0
        for i,page in enumerate(doc):
            scale=2.5
            pixels=int(page.rect.width*scale)*int(page.rect.height*scale)
            total_pixels+=pixels
            if pixels>MAX_PIXELS or total_pixels>240_000_000: raise StudioError('PDF excede o limite de tamanho de páginas.')
            pix=page.get_pixmap(matrix=fitz.Matrix(scale,scale),alpha=False)
            gray=_image(pix.tobytes('png')); annotations=[(round(w[0]*scale),round(w[1]*scale),round(w[2]*scale),round(w[3]*scale),w[4]) for w in page.get_text('words')]; annotations=annotations or _ocr_annotations(gray); tempo_candidates.extend({'page':i+1,'value':int(v)} for v in re.findall(r'(?:\bBPM\s*[:=]?\s*|=\s*)([0-9]{2,3})\b',' '.join(w[4] for w in annotations),flags=re.I) if 30<=int(v)<=300); systems,found=scan_page(gray,_vector_words(page,scale),count,i+1,annotations=annotations)
            ok,encoded=cv2.imencode('.png',gray)
            pages.append({'number':i+1,'width':gray.shape[1],'height':gray.shape[0],'image':'data:image/png;base64,'+base64.b64encode(encoded).decode(),'systems':systems})
            measures+=found
    elif ext in ('.png','.jpg','.jpeg'):
        gray=_image(data); annotations=_ocr_annotations(gray); tempo_candidates.extend({'page':1,'value':int(v)} for v in re.findall(r'(?:\bBPM\s*[:=]?\s*|=\s*)([0-9]{2,3})\b',' '.join(w[4] for w in annotations),flags=re.I) if 30<=int(v)<=300); systems,measures=scan_page(gray,count=count,annotations=annotations)
        ok,encoded=cv2.imencode('.png',gray)
        pages=[{'number':1,'width':gray.shape[1],'height':gray.shape[0],'image':'data:image/png;base64,'+base64.b64encode(encoded).decode(),'systems':systems}]
    else: raise StudioError('Use PDF, PNG ou JPEG.')
    for i,m in enumerate(measures): m['number']=str(i+1)
    if not measures: raise StudioError('Nenhum sistema de tablatura foi encontrado. Use uma imagem mais nítida ou recorte a tablatura.')
    return {'version':1,'title':Path(filename).stem,'strings':count,'tuning':TUNINGS[count][:],'tuning_confirmed':False,'capo':0,'measures':measures,'pages':pages,'tempo_candidates':tempo_candidates,'warnings':['Confira linhas, compassos e notas. Confirme afinação e durações antes de exportar.','Símbolos de técnica e ritmo exigem revisão.']}
