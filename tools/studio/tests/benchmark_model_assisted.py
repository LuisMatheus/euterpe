"""Synthetic chord images with an idealised pitch model, not a real accuracy estimate."""
import fitz,random,base64
from visualocr import scan_document
from guided import recover_frets
from enhance import merge_candidates
T=[64,59,55,50,45,40]
for size in (6,8):
 for font in ('helv','cour','tiro'):
  rng=random.Random(80+size);doc=fitz.open();p=doc.new_page(width=920,height=300)
  for y in range(100,201,20):p.draw_line((20,y),(900,y),width=.5)
  for x in (20,300,600,900):p.draw_line((x,100),(x,200),width=.5)
  truth=[];model=[];seed=set()
  for string in range(1,7):
   for x in (80,160,240,360,440,520,680,760,840):
    fret=rng.choice((0,2,3,5,7,9,12,14));y=100+(string-1)*20
    p.insert_text((x,y+size*.35),str(fret),fontname=font,fontsize=size)
    cx=(x+fitz.get_text_length(str(fret),fontname=font,fontsize=size)/2)*2.5
    event={'x':cx,'y':50*2.5,'midi':T[string-1]+fret}
    if fret not in seed:event.update(tabString=string,tabFret=fret);seed.add(fret)
    model.append(event);truth.append((string,fret,cx,y*2.5))
  pix=p.get_pixmap(matrix=fitz.Matrix(2.5,2.5)).tobytes('png');q=scan_document(pix,'synthetic.png')
  r={'width':p.rect.width*2.5,'height':p.rect.height*2.5,'events':model,'tabTuning':T}
  r=recover_frets(q,1,r);out,_=merge_candidates(q,1,r)
  def metric(project):
   notes=[n for m in project['measures'] for e in m['events'] for n in e['notes'] if n.get('string') and n.get('fret') is not None];used=set();hits=0
   for string,fret,x,y in truth:
    candidates=[(abs(x-(n['bbox'][0]+n['bbox'][2])/2),i) for i,n in enumerate(notes) if i not in used and n['string']==string and n['fret']==fret and abs(x-(n['bbox'][0]+n['bbox'][2])/2)<12 and abs(y-(n['bbox'][1]+n['bbox'][3])/2)<15]
    if candidates:hits+=1;used.add(min(candidates)[1])
   return hits,len(notes)
  before,hypotheses_before=metric(q);after,hypotheses_after=metric(out)
  print(f'{size} {font}: antes {before}/{len(truth)} ({hypotheses_before} candidatos); depois {after}/{len(truth)} ({hypotheses_after} candidatos)',flush=True)
