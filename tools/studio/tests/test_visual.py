import unittest
import fitz
from visualocr import scan_document

class TestVisual(unittest.TestCase):
    def fixture(self):
        doc=fitz.open(); page=doc.new_page(width=600,height=250)
        for y in range(100,201,20): page.draw_line((20,y),(580,y),color=(0,0,0),width=.6)
        page.draw_line((20,100),(20,200),color=(0,0,0),width=.6)
        page.draw_line((300,100),(300,200),color=(0,0,0),width=.6)
        page.draw_line((580,100),(580,200),color=(0,0,0),width=.6)
        for x,y,t in ((80,100,'12'),(80,140,'3'),(180,200,'0'),(380,120,'5'),(470,160,'7')):
            page.insert_text((x,y+3),t,fontsize=9,fontname='helv')
        return doc.tobytes()
    def test_bass_does_not_treat_standard_staff_as_four_strings(self):
        doc=fitz.open();page=doc.new_page(width=600,height=350)
        for y in range(30,71,10):page.draw_line((20,y),(580,y),width=.6)
        for y in range(150,211,20):page.draw_line((20,y),(580,y),width=.6)
        for x in (20,580):page.draw_line((x,150),(x,210),width=.6)
        page.insert_text((100,153),'5',fontsize=9)
        p=scan_document(doc.tobytes(),'bass.pdf',4)
        self.assertEqual(len(p['pages'][0]['systems']),1)
        self.assertTrue(any(n['fret']==5 for m in p['measures'] for e in m['events'] for n in e['notes']))

    def test_standard_staff_beams_are_not_tab(self):
        doc=fitz.open();page=doc.new_page(width=600,height=350)
        for y in range(30,71,10):page.draw_line((20,y),(580,y),width=.6)
        page.draw_line((100,80),(400,80),width=2)
        for y in range(150,251,20):page.draw_line((20,y),(580,y),width=.6)
        for x in (20,580):page.draw_line((x,150),(x,250),width=.6)
        page.insert_text((100,153),'5',fontsize=9)
        p=scan_document(doc.tobytes(),'mixed.pdf')
        self.assertEqual(len(p['pages'][0]['systems']),1)
        self.assertTrue(any(n['fret']==5 for m in p['measures'] for e in m['events'] for n in e['notes']))

    def test_tab_line_with_many_glyph_interruptions_is_kept(self):
        doc=fitz.open();page=doc.new_page(width=600,height=300)
        for y in range(100,201,20):
            if y==120:
                for left,right in ((20,120),(220,320),(380,580)):page.draw_line((left,y),(right,y),width=.6)
            else:page.draw_line((20,y),(580,y),width=.6)
        for x in (20,580):page.draw_line((x,100),(x,200),width=.6)
        page.insert_text((100,103),'5',fontsize=9)
        p=scan_document(doc.tobytes(),'broken-lines.pdf')
        self.assertEqual(len(p['pages'][0]['systems']),1)
        self.assertTrue(any(n['string']==1 and n['fret']==5 for m in p['measures'] for e in m['events'] for n in e['notes']))

    def test_raster_image(self):
        doc=fitz.open(stream=self.fixture(),filetype='pdf')
        data=doc[0].get_pixmap(matrix=fitz.Matrix(2.5,2.5)).tobytes('png')
        p=scan_document(data,'test.png')
        found={(n['string'],n['fret']) for m in p['measures'] for e in m['events'] for n in e['notes']}
        self.assertTrue({(1,12),(3,3),(6,0),(2,5),(4,7)}<=found,found)
        notes=[n for m in p['measures'] for e in m['events'] for n in e['notes']]
        self.assertTrue(all(n.get('needs_review') for n in notes))

    def test_small_staff_sparse_ocr_adds_missing_notes_without_duplicates(self):
        from types import SimpleNamespace
        from unittest.mock import patch
        import numpy as np
        from visualocr import _ocr_words
        rows=[100,120,140,160,180,200]
        binary=np.zeros((260,400),dtype='uint8')
        for row in rows:
            binary[row-3:row+4,97:103]=255
            binary[row-3:row+4,177:183]=255
        def tesseract(command,**kwargs):
            psm=command[4]
            if psm=='7':
                return SimpleNamespace(stdout='header\n1\t1\t1\t1\t1\t1\t194\t14\t12\t12\t80\t3\n')
            self.assertEqual(psm,'11')
            return SimpleNamespace(stdout='header\n1\t1\t1\t1\t1\t1\t194\t22\t12\t12\t80\t3\n1\t1\t1\t1\t1\t1\t354\t22\t12\t12\t80\t7\n')
        with patch('visualocr.subprocess.run',side_effect=tesseract):
            words=_ocr_words(binary,np.zeros_like(binary),[(rows,20)])
        self.assertEqual(len(words),12)
        self.assertEqual(sum(w[4]=='3' for w in words),6)
        self.assertEqual(sum(w[4]=='7' for w in words),6)

    def test_seven_and_eight_string_staffs(self):
        for count in (7,8):
            with self.subTest(strings=count):
                doc=fitz.open();page=doc.new_page(width=600,height=400)
                for string in range(count):page.draw_line((20,100+string*20),(580,100+string*20),width=.6)
                for x in (20,580):page.draw_line((x,100),(x,100+(count-1)*20),width=.6)
                page.insert_text((100,103+(count-1)*20),'5',fontsize=9)
                p=scan_document(doc.tobytes(),'test.pdf',count)
                self.assertTrue(any(n['string']==count and n['fret']==5 for m in p['measures'] for e in m['events'] for n in e['notes']))

    def test_beam_suggestions_need_confirmation(self):
        doc=fitz.open();page=doc.new_page(width=600,height=300)
        for y in range(100,201,20):page.draw_line((20,y),(580,y),width=.6)
        for x in (20,580):page.draw_line((x,100),(x,200),width=.6)
        for x,value in ((80,'3'),(180,'5')):
            page.insert_text((x,203),value,fontsize=9);page.draw_line((x+2,205),(x+2,225),width=1)
        page.draw_line((82,225),(182,225),width=2)
        p=scan_document(doc.tobytes(),'beam.pdf')
        events=[e for m in p['measures'] for e in m['events']]
        self.assertEqual(len(events),2)
        self.assertTrue(all(e.get('rhythm_guess',{}).get('duration')==.5 and e['duration'] is None for e in events),events)

    def test_raster_dark_background(self):
        import cv2,numpy as np
        doc=fitz.open(stream=self.fixture(),filetype='pdf')
        raster=doc[0].get_pixmap(matrix=fitz.Matrix(2.5,2.5)).tobytes('png')
        image=cv2.imdecode(np.frombuffer(raster,dtype='uint8'),cv2.IMREAD_GRAYSCALE)
        _,data=cv2.imencode('.png',255-image)
        p=scan_document(data.tobytes(),'dark.png')
        found={(n['string'],n['fret']) for m in p['measures'] for e in m['events'] for n in e['notes']}
        self.assertTrue({(1,12),(3,3),(6,0),(2,5),(4,7)}<=found,found)

    def test_pdf_vector(self):
        p=scan_document(self.fixture(),'test.pdf')
        found={(n['string'],n['fret']) for m in p['measures'] for e in m['events'] for n in e['notes']}
        self.assertTrue({(1,12),(3,3),(6,0),(2,5),(4,7)}<=found,found)
        self.assertEqual(len(p['pages']),1)
        self.assertGreaterEqual(len(p['measures']),2)

if __name__=='__main__': unittest.main()
