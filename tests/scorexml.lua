local parser=require("musicxml")
local notation=require("notation")
local staff=require("scorexml")
local f=assert(io.open("tests/fixtures/tutorial-tablature.musicxml","rb"))
local xml=f:read("*a"); f:close()
local score=assert(parser.parse(xml))
assert(score.is_tab and score.score_staff==1 and score.measures[1].events[1].written_pitch.octave==5)
assert(score.measures[1].events[3].written_pitch.alter==-1)
local music=[[<score-partwise><movement-title>Teste</movement-title>
<part id="P1"><measure number="1"><attributes><divisions>2</divisions>
<key><fifths>-2</fifths></key><clef><sign>F</sign><line>4</line></clef></attributes>
<direction><direction-type><metronome><beat-unit>quarter</beat-unit><per-minute>84</per-minute></metronome></direction-type></direction>
<harmony><root><root-step>B</root-step><root-alter>-1</root-alter></root><kind text="m">minor</kind></harmony>
<note><pitch><step>B</step><alter>-1</alter><octave>3</octave></pitch><duration>2</duration><type>quarter</type><notations><tied type="start"/></notations></note>
<note><pitch><step>B</step><alter>-1</alter><octave>3</octave></pitch><duration>2</duration><type>quarter</type><notations><tied type="stop"/></notations></note>
</measure><measure number="2"><attributes><clef><sign>C</sign><line>3</line></clef></attributes>
<note><rest/><duration>2</duration><type>quarter</type></note>
<note><pitch><step>C</step><octave>4</octave></pitch><duration>2</duration><type>quarter</type></note>
</measure></part></score-partwise>]]
local parsed=assert(parser.parse(music))
assert(not parsed.is_tab and #parsed.measures==2)
assert(parsed.measures[1].events[1].clef.sign=="F")
assert(parsed.measures[2].events[1].clef.sign=="C")
assert(parsed.measures[1].events[1].key.fifths==-2)
assert(parsed.measures[1].score_metadata.directions[1].tempo==84)
assert(parsed.measures[1].score_metadata.harmony[1].root=="B")
assert(#notation.prepare(parsed).spans==1)
local tab=[[<score-partwise><part id="T"><measure number="1"><attributes><divisions>1</divisions>
<clef><sign>TAB</sign></clef><staff-details><staff-lines>6</staff-lines>
<staff-tuning line="1"><tuning-step>D</tuning-step><tuning-octave>2</tuning-octave></staff-tuning><capo>2</capo>
</staff-details></attributes><note><duration>1</duration><type>quarter</type>
<notations><technical><string>6</string><fret>3</fret></technical></notations></note>
</measure></part></score-partwise>]]
local ts=assert(parser.parse(tab))
local p=ts.measures[1].events[1].written_pitch
assert(p.step=="G" and p.octave==3 and p.alter==0)
local sm=staff.read(parser._parse(music))
assert(sm[1].measures[2].clefs[1].sign=="C")
print("Partitura, claves, cifra, andamento, ligadura e afinação alternativa passaram")

local labels={}
for string_number=1,6 do labels[string_number]=staff.string_name(nil,string_number) end
assert(table.concat(labels," ")=="e B G D A E")
assert(staff.string_name(ts.measures[1].tab_tuning,6)=="D")
assert(staff.string_name(ts.measures[1].tab_tuning,1)=="e")

local retuned=tab:gsub("</measure></part>", [[</measure><measure number="2">
<attributes><staff-details><staff-tuning line="1"><tuning-step>E</tuning-step><tuning-alter>-1</tuning-alter><tuning-octave>2</tuning-octave></staff-tuning></staff-details></attributes>
<note><duration>1</duration><notations><technical><string>6</string><fret>0</fret></technical></notations></note>
</measure></part>]])
local changed=assert(parser.parse(retuned))
assert(staff.string_name(changed.measures[2].tab_tuning,6)=="E♭")
local pages=require("layout").paginate(changed,1264,1680,28,false,"both")
assert(#pages[1]==2 and pages[1][2][1].measure==2)
print("Nomes das cordas, bemol e quebra ao mudar a afinação passaram")
local jump=music:gsub('</measure>','<sound dacapo="yes"/></measure>',1)
assert(parser.parse(jump).measures[1].score_metadata.unsupported_jump)
print('Salto musical complexo identificado')
