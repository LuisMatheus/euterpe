import io,unittest,zipfile
from studio import unpack_mxl,StudioError

def archive(path, payload):
    out=io.BytesIO()
    with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
        z.writestr('META-INF/container.xml','<container><rootfiles><rootfile full-path="'+path+'"/></rootfiles></container>')
        z.writestr(path,payload)
    return out.getvalue()
class TestMxl(unittest.TestCase):
    def test_mxl_extract(self): self.assertIn('score-partwise',unpack_mxl(archive('score.xml','<score-partwise/>')))
    def test_mxl_reject_escape(self):
        with self.assertRaises(StudioError):unpack_mxl(archive('../score.xml','<score-partwise/>'))
    def test_mxl_reject_entity(self):
        with self.assertRaises(StudioError):unpack_mxl(archive('score.xml','<!DOCTYPE score-partwise [<!ENTITY x "test">]><score-partwise>&x;</score-partwise>'))
if __name__=='__main__':unittest.main()
