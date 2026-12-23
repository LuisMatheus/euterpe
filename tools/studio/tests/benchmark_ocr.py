import fitz,random
from visualocr import scan_document
random.seed(71)
for font in ('helv','cour'):
 doc=fitz.open();page=doc.new_page(width=900,height=400)
 for y in range(100,251,30):page.draw_line((20,y),(880,y),width=.6)
 for x in [20,300,580,880]:page.draw_line((x,100),(x,250),width=.6)
 truth=[]
 for string in range(1,7):
  for x in [70,150,230,350,430,510,630,710,790]:
   value=random.randrange(0,20);y=100+(string-1)*30;page.insert_text((x,y+4),str(value),fontsize=12,fontname=font);truth.append((string,value,round((x+4)*2.5)))
 img=page.get_pixmap(matrix=fitz.Matrix(2.5,2.5)).tobytes('png');p=scan_document(img,'reference.png');found=[(n['string'],n['fret'],n['x']) for m in p['measures'] for e in m['events'] for n in e['notes']]
 hits=sum(any(string==s and value==v and abs(x-px)<20 for s,v,px in found) for string,value,x in truth)
 print(font, 'matched',hits,'of',len(truth),'predictions',len(found), 'rate',round(hits/len(truth),3))
 if hits/len(truth)<.95: raise SystemExit('Precisão inferior à meta de 95% no conjunto sintético.')
