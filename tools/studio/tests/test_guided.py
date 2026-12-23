import base64,io,types,unittest
from unittest.mock import patch
from PIL import Image,ImageDraw,ImageFont
from guided import recover_frets

class TestGuided(unittest.TestCase):
    def fixture(self):
        image=Image.new('L',(400,260),255);d=ImageDraw.Draw(image)
        for y in (100,120,140,160,180,200):d.line((20,y,380,y),fill=0,width=1)
        font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',18)
        d.text((100,140),'3',font=font,anchor='mm',fill=0)
        b=io.BytesIO();image.save(b,format='PNG')
        page={'number':1,'width':400,'height':260,'image':'data:image/png;base64,'+base64.b64encode(b.getvalue()).decode(),'systems':[{'x0':20,'x1':380,'lines':[100,120,140,160,180,200]}]}
        return {'strings':6,'tuning':[64,59,55,50,45,40],'capo':0,'pages':[page],'measures':[{'page':1,'events':[]}]}
    def test_adds_only_a_unique_pitch_consistent_suggestion(self):
        model={'width':400,'height':260,'events':[{'x':100,'y':30,'midi':58}]}
        with patch('guided.subprocess.run',return_value=types.SimpleNamespace(stdout=b'3\n')):
            recovered=recover_frets(self.fixture(),1,model)
        self.assertEqual((recovered['events'][0]['guidedString'],recovered['events'][0]['guidedFret']),(3,3))
    def test_never_uses_missing_pitch_or_out_of_range_location(self):
        model={'width':400,'height':260,'events':[{'x':100,'y':30},{'x':5,'y':30,'midi':58}]}
        with patch('guided.subprocess.run') as run:
            recovered=recover_frets(self.fixture(),1,model)
        self.assertFalse(any('guidedString' in x for x in recovered['events']));run.assert_not_called()
if __name__=='__main__':unittest.main()
