local parser=require("musicxml")
local f=assert(io.open("tests/fixtures/tutorial-tablature.musicxml","rb"))
local score,err=parser.parse(f:read("*a"))
f:close()
assert(score,err)
local notes=score.measures[1].events
local frets={5,7,8,7,5}
local times={0,1,2,2.5,3}
assert(#notes==5)
for i,n in ipairs(notes) do
    assert(n.string==3 and n.fret==frets[i] and n.time==times[i], "nota "..i)
end
print("Exemplo oficial MusicXML: notas e tempos corretos")
