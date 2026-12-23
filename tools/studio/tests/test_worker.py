import base64
import importlib.util
import io
import sys
import types
import unittest
from pathlib import Path
from unittest.mock import patch
from PIL import Image

spec=importlib.util.spec_from_file_location('euterpe_advanced_worker',Path(__file__).resolve().parent.parent/'advanced/worker.py')
worker=importlib.util.module_from_spec(spec);spec.loader.exec_module(worker)
class TestWorker(unittest.TestCase):
    def test_preserves_page_index_and_verified_positions(self):
        calls=[]
        class Reader:
            def interpret(self,image,**kwargs):
                calls.append((image.mode,kwargs))
                return {'width':10,'height':10,'events':[{'x':1,'y':2,'midi':58}],'score':{}}
        reader=types.ModuleType('score_reader');reader.Interpreter=Reader
        sheet=types.ModuleType('sheet_music_recognition');sheet.__path__=[]
        tab=types.ModuleType('sheet_music_recognition.printed_tab_export');tab.read=lambda page:((64,59,55,50,45,40),{0:(3,3)})
        image=Image.new('L',(10,10),255);buffer=io.BytesIO();image.save(buffer,format='PNG')
        worker.reader=None
        with patch.dict(sys.modules,{'score_reader':reader,'sheet_music_recognition':sheet,'sheet_music_recognition.printed_tab_export':tab}):
            result=worker.recognize(worker.Request(image=base64.b64encode(buffer.getvalue()).decode()))
        self.assertEqual(calls,[('L',{'page_index':0})])
        self.assertEqual((result['events'][0]['tabString'],result['events'][0]['tabFret']),(3,3))
        worker.reader=None
if __name__=='__main__':unittest.main()
