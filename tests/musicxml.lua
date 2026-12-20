local parser=dofile("koreader/plugins/euterpe.koplugin/musicxml.lua")
local xml=[[<?xml version="1.0"?>
<score-partwise><movement-title>Teste</movement-title><part id="P1"><measure number="1">
<attributes><divisions>2</divisions><clef><sign>TAB</sign></clef></attributes>
<note><duration>2</duration><notations><technical><string>3</string><fret>5</fret></technical></notations></note>
<note><chord/><duration>2</duration><notations><technical><string>2</string><fret>12</fret></technical></notations></note>
<backup><duration>2</duration></backup>
<note><duration>2</duration><notations><technical><string>6</string><fret>0</fret></technical></notations></note>
</measure></part></score-partwise>]]
local score, err=parser.parse(xml)
assert(score,err)
assert(score.title=="Teste")
assert(#score.measures[1].events==3)
for _,event in ipairs(score.measures[1].events) do assert(event.time==0) end
assert(score.measures[1].events[2].fret==12)
assert(not parser.parse("<score-partwise><part></score-partwise>"))
assert(not parser.parse("<score-partwise/>"))
print("MusicXML: acordes, múltiplas vozes e erros básicos passaram")
local double_staff=[[<score-partwise><movement-title>Do &#x266F; menor</movement-title><part id="P1"><measure number="1"><attributes><divisions>2</divisions><clef number="1"><sign>G</sign></clef><clef number="2"><sign>TAB</sign></clef><staff-details number="2"><staff-lines>6</staff-lines></staff-details></attributes>
<note><pitch><step>G</step><octave>4</octave></pitch><duration>2</duration><staff>1</staff></note>
<backup><duration>2</duration></backup>
<note><pitch><step>G</step><octave>4</octave></pitch><duration>2</duration><staff>2</staff><notations><technical><string>1</string><fret>3</fret></technical></notations></note>
</measure></part></score-partwise>]]
local doubled,problem=parser.parse(double_staff)
assert(doubled,problem)
assert(doubled.title=="Do ♯ menor")
assert(#doubled.measures[1].events==1 and doubled.measures[1].events[1].fret==3)
local missing=double_staff:gsub("<fret>3</fret>","")
local failed,why=parser.parse(missing)
assert(not failed and why)
print("MusicXML: pauta dupla, entidades e indicação ausente passaram")
local complete_part=[[<part id="P2"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><note><duration>1</duration><notations><technical><string>2</string><fret>8</fret></technical></notations></note></measure></part>]]
local incomplete_part=[[<part id="P1"><measure number="1"><attributes><divisions>1</divisions></attributes><note><duration>1</duration><notations><technical><string>2</string><fret>5</fret></technical></notations></note><note><duration>1</duration></note></measure></part>]]
local multiple,issue=parser.parse("<score-partwise>"..incomplete_part..complete_part.."</score-partwise>")
assert(multiple,issue)
assert(multiple.measures[1].events[1].fret==8)
print("MusicXML: seleção da pauta TAB válida passou")
-- MusicXML permite atributos repetidos depois de notas ou backup, inclusive TAB numa segunda pauta.
local inline_attrs=[[<score-partwise><part id="P1"><measure number="1">
<attributes><divisions>1</divisions><clef number="1"><sign>G</sign></clef></attributes>
<note><duration>1</duration><staff>1</staff></note><backup><duration>1</duration></backup>
<attributes><divisions>2</divisions><clef number="2"><sign>TAB</sign></clef><staff-details number="2"><staff-lines>6</staff-lines></staff-details></attributes>
<note><duration>2</duration><staff>2</staff><notations><technical><string>1</string><fret>5</fret></technical></notations></note>
<attributes><divisions>4</divisions></attributes>
<note><duration>2</duration><staff>2</staff><notations><technical><string>1</string><fret>7</fret></technical></notations></note>
</measure></part></score-partwise>]]
local inline, inline_error=parser.parse(inline_attrs)
assert(inline,inline_error)
assert(inline.has_tab and inline.staff==2)
assert(#inline.measures[1].events==2)
assert(inline.measures[1].events[1].time==0 and inline.measures[1].events[1].duration==1)
assert(inline.measures[1].events[2].time==1 and inline.measures[1].events[2].duration==.5)
local bass=inline_attrs:gsub("<staff%-lines>6</staff%-lines>","<staff-lines>4</staff-lines>")
local parsed_bass,why=parser.parse(bass)
assert(parsed_bass,why)
assert(parsed_bass.string_count==4)
print("Atributos no meio do compasso, divisões e instrumentos de quatro cordas passaram")
local twotabs=[[<score-partwise><part id="P"><measure number="1"><attributes><divisions>1</divisions>
<clef number="1"><sign>TAB</sign></clef><clef number="2"><sign>TAB</sign></clef>
<staff-details number="1"><staff-lines>6</staff-lines></staff-details>
<staff-details number="2"><staff-lines>6</staff-lines></staff-details></attributes>
<note><duration>1</duration><staff>1</staff><notations><technical><string>2</string><fret>3</fret></technical></notations></note>
<backup><duration>1</duration></backup>
<note><duration>1</duration><staff>2</staff><notations><technical><string>1</string><fret>9</fret></technical></notations></note>
</measure></part></score-partwise>]]
local first,first_err=parser.parse(twotabs); assert(first,first_err)
assert(first.staff==1 and first.measures[1].events[1].fret==3)
local first_bass=twotabs:gsub('<staff%-details number="1"><staff%-lines>6</staff%-lines>','<staff-details number="1"><staff-lines>4</staff-lines>')
local second,second_err=parser.parse(first_bass); assert(second,second_err)
assert(second.staff==1 and second.string_count==4 and second.measures[1].events[1].fret==3)
local first_incomplete=twotabs:gsub('<fret>3</fret>','')
local third,third_err=parser.parse(first_incomplete); assert(third,third_err)
assert(third.staff==2 and third.measures[1].events[1].fret==9)
print("Seleção da primeira pauta TAB compatível na mesma parte passou")
