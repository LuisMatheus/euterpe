local parser=require("musicxml")
local xml=[[<score-partwise><part id="P"><measure number="1">
<attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time>
<clef><sign>G</sign><line>2</line></clef></attributes>
<direction><direction-type><dynamics><ff/></dynamics></direction-type></direction>
<direction><direction-type><words>dolce</words><segno/></direction-type></direction>
<direction><direction-type><wedge type="crescendo" number="1"/></direction-type></direction>
<note><pitch><step>C</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type>
<notations><articulations><staccato/><accent/></articulations><ornaments><trill-mark/></ornaments><fermata/></notations></note>
<note><rest/><duration>1</duration><type>eighth</type><dot/></note>
<direction><direction-type><wedge type="stop" number="1"/></direction-type></direction>
<barline location="right"><bar-style>light-heavy</bar-style><repeat direction="backward"/></barline>
</measure></part></score-partwise>]]
local score=require("notation").prepare(assert(parser.parse(xml)))
local measure=score.measures[1]
local note=measure.events[1]
assert(table.concat(note.staff_marks,",")=="staccato,accent,trill-mark,fermata")
assert(measure.score_metadata.directions[1].dynamic=="ff")
assert(measure.score_metadata.directions[2].words=="dolce" and measure.score_metadata.directions[2].symbol=="segno")
assert(#score.wedge_spans==1 and score.wedge_spans[1].kind=="crescendo")
assert(measure.score_metadata.barlines[1].repeat_direction=="backward")
package.preload["ffi/blitbuffer"]=function() return {COLOR_BLACK=0} end
local staff=require("staff")
local drawn,labels={},{}
local bb={paintRect=function() end,paintCircle=function() end}
local groups={{measure=1,order=1000000,x=100,group={time=0,notes={note},rests={}}},
    {measure=1,order=1000001,x=160,group={time=1,notes={},rests={measure.rests[1]}}}}
staff.draw(bb,groups,{{x=40,measure=1,side="left",first=true},{x=220,measure=1,side="right",last=true}},
    {font=30,gap=21,top=100,left=40,right=220,staff=1,measures=score.measures,show_technical=true,wedge_spans=score.wedge_spans,
    music=function(g) drawn[g]=(drawn[g] or 0)+1 end,
    text=function(label) labels[label]=true end})
assert(drawn[""] and drawn[""] and drawn[""] and drawn[""])
assert(drawn[""],"pausa de colcheia deve usar glifo musical")
assert(drawn[""] and drawn[""] and labels.ff and labels.dolce)
print("Articulações, ornamento, fermata, pausas, dinâmica, compasso e repetição passaram")
