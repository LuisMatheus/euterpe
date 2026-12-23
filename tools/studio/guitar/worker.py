"""Optional isolated runner for the externally supplied Guitar Tab OMR model."""
import base64
import io
import json
import subprocess
import tempfile
import threading
from pathlib import Path
from fastapi import FastAPI,HTTPException
from PIL import Image
from pydantic import BaseModel

app=FastAPI(docs_url=None,redoc_url=None)
lock=threading.Lock()
class Clip(BaseModel):
    system:int
    image:str
class Request(BaseModel):
    clips:list[Clip]

@app.post('/recognize')
def recognize(req:Request):
    try:
        if not 1<=len(req.clips)<=20:raise ValueError('Use de um a 20 sistemas por página.')
        with tempfile.TemporaryDirectory() as temp:
            directory=Path(temp);clips=[]
            for index,clip in enumerate(req.clips):
                data=base64.b64decode(clip.image,validate=True)
                if len(data)>16*1024*1024:raise ValueError('Imagem excede 16 MiB.')
                with Image.open(io.BytesIO(data)) as image:
                    if image.width*image.height>24_000_000:raise ValueError('Imagem excede 24 megapixels.')
                    path=directory/(str(index)+'.png');image.convert('L').save(path)
                clips.append({'id':str(clip.system),'imagePath':str(path)})
            source=directory/'manifest.json';target=directory/'result.json';source.write_text(json.dumps({'clips':clips}))
            command=['python','/opt/guitar/scripts/guitar_omr_infer.py','--input-json',str(source),'--output-json',str(target),'--model-dir','/opt/guitar/model','--device','cpu','--constrained']
            with lock:run=subprocess.run(command,capture_output=True,text=True,timeout=1200)
            if run.returncode or not target.exists():raise RuntimeError('O modelo de guitarra não conseguiu analisar a página. '+(run.stderr or run.stdout)[-1000:])
            result=json.loads(target.read_text());output=[]
            for item in result.get('predictions',[]):
                output.append({'system':int(item['clipId']),'tokens':item.get('tokens',[]),'warnings':item.get('warnings',[])})
            return {'predictions':output,'warnings':result.get('warnings',[])}
    except (ValueError,KeyError,OSError,RuntimeError,subprocess.SubprocessError) as exc:raise HTTPException(400,str(exc)) from exc
