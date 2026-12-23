import base64,io,types,unittest
from unittest.mock import patch
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from guided import recover_frets,recover_patterns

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

    def test_repeated_visual_pattern_is_only_a_suggestion(self):
        project=self.fixture();page=project['pages'][0]
        image=np.zeros((260,400),dtype=np.uint8)
        glyph=np.array([[255,255,255,255,255,255],[0,0,0,0,255,0],[0,0,0,255,0,0],
                        [0,0,255,0,0,0],[0,0,255,0,0,0],[0,255,0,0,0,0],
                        [0,255,0,0,0,0],[255,0,0,0,0,0],[255,0,0,0,0,0],[255,0,0,0,0,0]],dtype=np.uint8)
        image[135:145,96:102]=glyph;image[135:145,196:202]=glyph
        project['measures'][0]['events']=[{'notes':[{'string':3,'fret':7,'bbox':[96,135,102,145]}]}]
        model={'width':400,'height':260,'events':[{'x':99,'y':30,'midi':62},{'x':199,'y':30,'midi':62}]}
        result=recover_patterns(project,page,model,image)
        self.assertEqual((result['events'][1]['guidedString'],result['events'][1]['guidedFret']),(3,7))
        self.assertEqual(result['events'][1]['guidedMethod'],'padrão visual da página')
        self.assertNotIn('needs_review',result['events'][1])
        # A contradictory pitch must not bootstrap the pattern.
        model={'width':400,'height':260,'events':[{'x':99,'y':30,'midi':61},{'x':199,'y':30,'midi':62}]}
        self.assertNotIn('guidedString',recover_patterns(project,page,model,image)['events'][1])

    def test_model_templates_require_the_same_tuning_and_pitch(self):
        project=self.fixture();page=project['pages'][0]
        image=np.zeros((260,400),dtype=np.uint8)
        image[135:145,96:102]=np.array([[255,255,255,255,255,255],[0,0,0,0,255,0],[0,0,0,255,0,0],[0,0,255,0,0,0],[0,0,255,0,0,0],[0,255,0,0,0,0],[0,255,0,0,0,0],[255,0,0,0,0,0],[255,0,0,0,0,0],[255,0,0,0,0,0]],dtype=np.uint8)
        image[135:145,196:202]=image[135:145,96:102]
        events=[{'x':99,'y':30,'midi':62,'tabString':3,'tabFret':7},{'x':199,'y':30,'midi':62}]
        model={'width':400,'height':260,'tabTuning':[64,59,55,50,45,39],'events':events}
        self.assertNotIn('guidedString',recover_patterns(project,page,model,image)['events'][1])
        model['tabTuning']=project['tuning'][:]
        self.assertEqual(recover_patterns(project,page,model,image)['events'][1]['guidedFret'],7)
if __name__=='__main__':unittest.main()
