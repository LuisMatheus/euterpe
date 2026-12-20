local parser=require("musicxml")
local f=assert(io.open("tests/fixtures/tutorial-tablature.musicxml","rb"))
local score,err=parser.parse(f:read("*a"))
f:close()
assert(score,err)
local notes=score.measures[1].events
assert(notes[1].techniques.links[1].kind=="hammer-on")
assert(notes[1].techniques.links[1].type=="start")
assert(notes[2].techniques.links[1].type=="stop")
assert(notes[3].techniques.links[1].kind=="pull-off")
assert(#notes[4].techniques.links==2)
assert(notes[3].rhythm.type=="eighth")
assert(score.measures[1].time_signature.beats=="4")
local fixture=[[<score-partwise><part id="P"><measure number="1"><attributes><divisions>2</divisions><clef><sign>TAB</sign></clef></attributes>
<note><rest/><duration>2</duration><type>quarter</type><voice>1</voice></note>
<note><duration>1</duration><type>eighth</type><dot/><time-modification><actual-notes>3</actual-notes><normal-notes>2</normal-notes></time-modification><beam number="1">begin</beam>
<notations><slide type="start" number="2"/><technical><string>1</string><fret>5</fret><tap>T</tap><up-bow/><bend><bend-alter>1</bend-alter><release/></bend><harmonic><natural/></harmonic><other-technical>P.M.</other-technical></technical></notations></note>
</measure></part></score-partwise>]]
local s,e=parser.parse(fixture); assert(s,e)
local m=s.measures[1]; assert(#m.rests==1 and m.rests[1].time==0)
local n=m.events[1]; assert(n.time==1 and n.techniques.marks.tap=="T")
assert(n.techniques.marks.pick=="up" and n.techniques.marks.palm_mute)
assert(n.techniques.marks.harmonic=="natural" and n.techniques.bends[1].release)
assert(n.techniques.links[1].kind=="slide" and n.techniques.links[1].number=="2")
assert(n.rhythm.type=="eighth" and n.rhythm.dots==1 and n.rhythm.actual==3 and n.rhythm.normal==2)
assert(n.rhythm.beams[1].value=="begin")
print("Técnicas, pausas, acordes rítmicos e exemplo oficial passaram")
local notation=require("notation")
notation.prepare(score)
assert(#score.spans==3)
assert(score.spans[1].kind=="hammer-on" and score.spans[1].from.fret==5 and score.spans[1].to.fret==7)
assert(score.spans[2].kind=="pull-off" and score.spans[3].kind=="pull-off")
local two=[[<score-partwise><part id="P"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes>
<direction><direction-type><words>P.M.</words><dashes number="2" type="start"/></direction-type></direction>
<note><duration>1</duration><type>quarter</type><notations><technical><string>3</string><fret>5</fret></technical><slide type="start" number="1"/></notations></note></measure>
<measure number="2"><note><duration>1</duration><type>quarter</type><notations><technical><string>3</string><fret>7</fret></technical><slide type="stop" number="1"/></notations></note><direction><direction-type><dashes number="2" type="stop"/></direction-type></direction>
<note><duration>1</duration><type>quarter</type><notations><technical><string>3</string><fret>9</fret></technical></notations></note></measure></part></score-partwise>]]
local s2,e2=parser.parse(two); assert(s2,e2); notation.prepare(s2)
assert(#s2.spans==1 and s2.spans[1].from.measure==1 and s2.spans[1].to.measure==2)
assert(s2.measures[1].events[1].techniques.marks.palm_mute)
assert(s2.measures[2].events[1].techniques.marks.palm_mute)
assert(not s2.measures[2].events[2].techniques.marks.palm_mute)
print("Ligações entre compassos e palm mute passaram")
local poly=[[<score-partwise><part id="P"><measure number="1"><attributes><divisions>4</divisions><time><beats>3</beats><beat-type>4</beat-type></time><clef><sign>TAB</sign></clef></attributes>
<note><duration>4</duration><voice>1</voice><type>quarter</type><notehead>x</notehead><notations><technical><string>6</string><down-bow/></technical></notations></note>
<backup><duration>4</duration></backup><note><rest/><duration>4</duration><voice>2</voice><type>quarter</type></note>
</measure><measure number="2"><attributes><time><beats>6</beats><beat-type>8</beat-type></time></attributes><note><duration>4</duration><voice>1</voice><type>quarter</type><notations><technical><string>1</string><fret>12</fret><harmonic><artificial/></harmonic></technical></notations></note></measure></part></score-partwise>]]
local poly_score,poly_error=parser.parse(poly); assert(poly_score,poly_error)
assert(poly_score.measures[1].events[1].muted and poly_score.measures[1].events[1].fret==nil)
assert(poly_score.measures[1].rests[1].rhythm.voice=="2")
assert(poly_score.measures[2].time_change and poly_score.measures[2].time_signature.beats=="6")
assert(poly_score.measures[2].events[1].techniques.marks.harmonic=="artificial")
local pages,metrics=require("layout").paginate(poly_score,1264,1680,46,true)
assert(#metrics.voices==2 and #pages>0)
local hidden,hidden_metrics=require("layout").paginate(poly_score,1264,1680,46,false)
assert(hidden_metrics.rhythm_space==0 and hidden_metrics.lineheight<metrics.lineheight)
print("Polifonia, nota abafada, harmônico e mudanças de compasso passaram")
local source=[[<score-partwise><part id="P"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes>
<note><duration>1</duration><voice>1</voice><notations><technical><string>1</string><fret>5</fret><hammer-on type="start" number="1">H</hammer-on></technical></notations></note>
<backup><duration>1</duration></backup>
<note><duration>1</duration><voice>2</voice><notations><technical><string>2</string><fret>4</fret><hammer-on type="start" number="1">H</hammer-on></technical></notations></note></measure>
<measure number="2">
<note><duration>1</duration><voice>1</voice><notations><technical><string>1</string><fret>7</fret><hammer-on type="stop" number="1"/></technical></notations></note>
<backup><duration>1</duration></backup>
<note><duration>1</duration><voice>2</voice><notations><technical><string>2</string><fret>6</fret><hammer-on type="stop" number="1"/></technical></notations></note></measure></part></score-partwise>]]
local overlap,overlap_err=parser.parse(source); assert(overlap,overlap_err); notation.prepare(overlap)
assert(#overlap.spans==2)
for _,span in ipairs(overlap.spans) do
    assert(span.from.string==span.to.string and span.from.rhythm.voice==span.to.rhythm.voice)
end
print("Ligações simultâneas em vozes diferentes passaram")
local bend_release=[[<score-partwise><part id="P1"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><note><duration>1</duration><type>quarter</type><notations><technical><string>2</string><fret>8</fret><bend><bend-alter>2</bend-alter></bend><bend><bend-alter>-2</bend-alter><release/></bend></technical></notations></note></measure></part></score-partwise>]]
local both,both_err=parser.parse(bend_release); assert(both,both_err)
local sequence=both.measures[1].events[1].techniques.bends
assert(#sequence==2 and not sequence[1].release and sequence[2].release)
assert(sequence[1].alter==2 and sequence[2].alter==-2)
print("Bend e release na mesma nota preservados")
local chord_notes={
 {string=1,techniques={bends={{alter=2,release=false},{alter=-2,release=true}}}},
 {string=2,techniques={bends={{alter=1,release=false}}}},
 {string=2,techniques={bends={{alter=1,release=false}}}},
}
local chord_bends=notation.collect_bends(chord_notes)
assert(#chord_bends==3 and chord_bends[1].string==1 and chord_bends[2].bend.release and chord_bends[3].string==2)
print("Bends em cordas diferentes e notas duplicadas passaram")
