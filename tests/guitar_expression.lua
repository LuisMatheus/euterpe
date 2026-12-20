local parser=require("musicxml")
local notation=require("notation")
local layout=require("layout")
local file=assert(io.open("KindleMusic/Estudo de expressão na guitarra.musicxml","rb"))
local score=notation.prepare(assert(parser.parse(file:read("*a"))))
file:close()

local first=score.measures[1].events
assert(score.staff_spans[1].kind=="slur" and score.staff_spans[1].from==first[1])
assert(first[1].rhythm.grace_slash and first[1].grace_index==1)
assert(first[2].grace_index==2 and first[3].time==0 and not first[3].grace_index)
assert(first[3].slides[1]=="scoop" and first[3].techniques.bends[1].alter==.5)
assert(first[4].parenthesized and first[4].tie_continuation)
assert(first[5].techniques.bends[1].release)
assert(first[6].let_ring and first[6].slides[1]=="falloff")
assert(score.measures[1].score_metadata.harmony[1].kind=="5")
assert(score.measures[2].events[1].techniques.bends[1].pre_bend)
assert(score.measures[2].events[4].tremolo==3)
assert(#score.ring_spans==1 and score.ring_spans[1].finish-score.ring_spans[1].start==3)

for _,mode in ipairs({"tab","both","score"}) do
    for _,size in ipairs({28,46,64}) do
        local pages=layout.paginate(score,1264,1680,size,false,mode)
        local group=pages[1][1][1].groups[1]
        assert(#group.graces==2 and #group.notes==1 and group.notes[1]==first[3])
        assert(group.graces[1].notes[1]==first[1] and group.graces[2].notes[1]==first[2])
    end
end

local simple=[[<score-partwise><part id="P"><measure number="1">
<direction><direction-type><words>let ring</words></direction-type><direction-type><dashes type="start"/></direction-type></direction>
<note><pitch><step>E</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type><notations><slur type="start"/></notations></note>
<note><pitch><step>G</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type><notations><slur type="stop"/></notations></note>
<direction><direction-type><dashes type="stop"/></direction-type></direction>
</measure></part></score-partwise>]]
local staff=notation.prepare(assert(parser.parse(simple)))
assert(#staff.ring_spans==1 and staff.ring_spans[1].finish==1000002)
assert(#staff.staff_spans==1 and staff.staff_spans[1].kind=="slur")
print("Apogiaturas, casas entre parênteses, slides, bends, cifras, tremolo e let ring passaram")
