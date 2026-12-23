import os,tempfile,unittest
import projects
from studio import StudioError

class TestProjects(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.old=os.environ.get('EUTERPE_STUDIO_DATA');os.environ['EUTERPE_STUDIO_DATA']=self.tmp.name
    def tearDown(self):
        if self.old is None:os.environ.pop('EUTERPE_STUDIO_DATA',None)
        else:os.environ['EUTERPE_STUDIO_DATA']=self.old
        self.tmp.cleanup()
    def test_lifecycle_and_update(self):
        one={'title':'Música','measures':[]};pid=projects.save(one)
        self.assertEqual(projects.load(pid),one)
        self.assertEqual(projects.list_projects()[0]['name'],'Música')
        one['title']='Outro';self.assertEqual(projects.save(one,pid),pid)
        self.assertEqual(projects.load(pid)['title'],'Outro')
        projects.delete(pid)
        with self.assertRaises(StudioError):projects.load(pid)
    def test_bad_id(self):
        with self.assertRaises(StudioError): projects.save({'measures':[]},'../escape')
if __name__=='__main__':unittest.main()
