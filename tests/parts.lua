local parser=require('musicxml')
local xml=[[<score-partwise><part-list><score-part id="P1"><part-name>Solo</part-name></score-part><score-part id="P2"><part-name>Base</part-name></score-part></part-list><part id="P1"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><note><duration>1</duration><notations><technical><string>1</string><fret>3</fret></technical></notations></note></measure></part><part id="P2"><measure number="1"><attributes><divisions>1</divisions><clef><sign>TAB</sign></clef></attributes><note><duration>1</duration><notations><technical><string>1</string><fret>5</fret></technical></notations></note></measure></part></score-partwise>]]
local parts=assert(parser.parts(xml))
assert(#parts==2 and parts[1].name=='Solo' and parts[2].name=='Base')
assert(assert(parser.parse(xml,'P1')).measures[1].events[1].fret==3)
assert(assert(parser.parse(xml,'P2')).measures[1].events[1].fret==5)
assert(not parser.parse(xml,'missing'))
print('Catálogo e seleção de partes passaram')
local sax=require('slaxml')
local original=sax.parser
local count=0
sax.parser=function(self,...) count=count+1; return original(self,...) end
local catalog=assert(parser.parts(xml))
sax.parser=original
assert(count==1 and #catalog==2 and catalog[1].score and catalog[2].score)
print('Todas as partes obtidas com uma única leitura XML')
