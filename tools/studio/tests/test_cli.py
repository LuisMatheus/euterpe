import os,subprocess,sys,tempfile,unittest
from pathlib import Path
class TestCli(unittest.TestCase):
    def test_refuses_to_overwrite(self):
        with tempfile.TemporaryDirectory() as d:
            src=Path(d)/'tab.txt'; src.write_text('e|--0--|\nB|--0--|\nG|--0--|\nD|--2--|\nA|--2--|\nE|--0--|')
            before=src.read_bytes()
            cmd=[sys.executable,'cli.py','import',str(src),'-o',str(src)]
            result=subprocess.run(cmd,capture_output=True,text=True)
            self.assertNotEqual(result.returncode,0);self.assertEqual(src.read_bytes(),before)
            out=Path(d)/'project.json'
            self.assertEqual(subprocess.run([sys.executable,'cli.py','import',str(src),'-o',str(out)]).returncode,0)
            old=out.read_bytes();result=subprocess.run([sys.executable,'cli.py','import',str(src),'-o',str(out)],capture_output=True,text=True)
            self.assertNotEqual(result.returncode,0);self.assertEqual(out.read_bytes(),old)
if __name__=='__main__':unittest.main()
