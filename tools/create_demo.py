"""Generate an original MusicXML piece used to exercise technique rendering."""
from pathlib import Path
import xml.etree.ElementTree as E

def add(parent, tag, value=None, **attrs):
    element=E.SubElement(parent, tag, attrs)
    if value is not None: element.text=str(value)
    return element

score=E.Element("score-partwise",version="4.0")
add(add(score,"work"),"work-title","Estudo de técnicas")
part_list=add(score,"part-list")
add(add(part_list,"score-part",id="P1"),"part-name","Guitarra")
part=add(score,"part",id="P1")
pitch_open={1:64,2:59,3:55,4:50,5:45,6:40}
pitch_names=[("C",0),("C",1),("D",0),("D",1),("E",0),("F",0),("F",1),("G",0),("G",1),("A",0),("A",1),("B",0)]

def note(m,string=None,fret=None,duration=12,typ="quarter",marks=(),links=(),dots=0,beam=None,tuplet=False,muted=False,chord=False):
    n=add(m,"note")
    if chord: add(n,"chord")
    if string is None: add(n,"rest")
    else:
        p=add(n,"pitch")
        midi=pitch_open[string]+(fret or 0)
        step,alter=pitch_names[midi%12]
        add(p,"step",step)
        if alter: add(p,"alter",alter)
        add(p,"octave",midi//12-1)
    add(n,"duration",duration)
    add(n,"voice","1")
    add(n,"type",typ)
    for _ in range(dots): add(n,"dot")
    if tuplet:
        mod=add(n,"time-modification")
        add(mod,"actual-notes",3); add(mod,"normal-notes",2)
    if muted: add(n,"notehead","x")
    if beam: add(n,"beam",beam,number="1")
    if string is not None:
        nt=add(n,"notations")
        for kind,typelink in links:
            if kind in ("slide","glissando","tied"): add(nt,kind,type=typelink,number="1")
        technical=add(nt,"technical")
        add(technical,"string",string)
        add(technical,"fret",fret)
        for mark in marks:
            if mark in ("up-bow","down-bow"): add(technical,mark)
            elif mark=="tap": add(technical,"tap","T")
            elif mark in ("natural","artificial"): add(add(technical,"harmonic"),mark)
            elif mark in ("bend","release"):
                b=add(technical,"bend"); add(b,"bend-alter",2)
                if mark=="release": add(b,"release")
            else: add(technical,"other-technical",mark)
        for kind,typelink in links:
            if kind in ("hammer-on","pull-off"): add(technical,kind,kind=="hammer-on" and "H" or "P",type=typelink,number="1")
    return n

m=add(part,"measure",number="1")
attr=add(m,"attributes"); add(attr,"divisions",12)
t=add(attr,"time"); add(t,"beats",4); add(t,"beat-type",4)
c=add(attr,"clef"); add(c,"sign","TAB"); add(c,"line",5)
add(add(attr,"staff-details"),"staff-lines",6)
sequence=[
 (5,("down-bow",),(("hammer-on","start"),)),
 (7,("up-bow",),(("hammer-on","stop"),)),
 (8,("down-bow",),(("pull-off","start"),)),
 (7,("up-bow",),(("pull-off","stop"),("slide","start"))),
 (9,("down-bow",),(("slide","stop"),)),
 (12,("tap",),()),
 (9,("up-bow",),(("slide","start"),)),
 (5,("down-bow",),(("slide","stop"),)),
]
for i,(f,marks,links) in enumerate(sequence):
    note(m,1,f,6,"eighth",marks,links,beam="begin" if i%2==0 else "end")
m=add(part,"measure",number="2")
d=add(m,"direction"); dt=add(d,"direction-type"); add(dt,"words","P.M."); add(add(d,"direction-type"),"dashes",type="start",number="1")
for i in range(4): note(m,6,0,12,marks=("down-bow" if i%2==0 else "up-bow",),muted=(i==3))
d=add(m,"direction"); dt=add(d,"direction-type"); add(dt,"dashes",type="stop",number="1")
m=add(part,"measure",number="3")
note(m,None,None,24,"half")
note(m,2,8,12,marks=("bend",))
note(m,2,8,12,marks=("release",))
m=add(part,"measure",number="4")
for i in range(3): note(m,3,12+i,4,"eighth",marks=("tap",),beam=("begin" if i==0 else "end" if i==2 else "continue"),tuplet=True)
note(m,1,12,18,"quarter",marks=("natural",),dots=1)
note(m,2,7,18,"quarter",marks=("artificial","vibrato"),dots=1)
m=add(part,"measure",number="5")
note(m,3,5,12,links=(("tied","start"),))
note(m,3,5,12,links=(("tied","stop"),))
note(m,None,None,6,"eighth")
note(m,4,2,6,"eighth",beam="begin")
note(m,3,0,6,"eighth",beam="end")
note(m,2,0,6,"eighth")
E.indent(score,space="  ")
out=Path(__file__).resolve().parent.parent/"KindleMusic"/"Estudo de técnicas.musicxml"
E.ElementTree(score).write(out,encoding="utf-8",xml_declaration=True)
