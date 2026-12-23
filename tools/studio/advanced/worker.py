"""Local Score Reader service; receives one page and returns candidate events."""
import base64
import io
import threading
from fastapi import FastAPI,HTTPException
from pydantic import BaseModel
from PIL import Image

app=FastAPI(docs_url=None,redoc_url=None)
lock=threading.Lock()
reader=None
class Request(BaseModel):
    image:str

@app.post('/recognize')
def recognize(req:Request):
    global reader
    try:
        data=base64.b64decode(req.image,validate=True)
        if len(data)>16*1024*1024: raise ValueError('Imagem excede 16 MiB.')
        with Image.open(io.BytesIO(data)) as image:
            if image.width*image.height>24_000_000: raise ValueError('Imagem excede 24 megapixels.')
            with lock:
                if reader is None:
                    from score_reader import Interpreter
                    reader=Interpreter()
                page=reader.interpret(image, page_index=0)
        from sheet_music_recognition.printed_tab_export import read as verified_tab_positions
        tuning,positions=verified_tab_positions(page)
        keys=('x','y','midi','durationBeats','durationFallback','startBeat','guitarEffect')
        events=[]
        for index,event in enumerate(page.get('events',[])):
            result={k:event[k] for k in keys if k in event}
            if index in positions:
                result['tabString'],result['tabFret']=positions[index]
            events.append(result)
        score=page.get('score',{})
        return {'width':page['width'],'height':page['height'],'events':events,'tabTuning':tuning,'warnings':page.get('warnings',[]),
                'measureCount':len(score.get('measures',[])),'meterChanges':score.get('meterChanges',[]),'tempoChanges':score.get('tempoChanges',[])}
    except (ValueError, OSError, RuntimeError) as exc: raise HTTPException(400,str(exc)) from exc
