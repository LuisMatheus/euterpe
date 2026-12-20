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
assert(notes[1].pitch.step=="C" and notes[1].pitch.octave==4 and notes[1].pitch.alter==0)
assert(notes[3].pitch.step=="E" and notes[3].pitch.octave==4 and notes[3].pitch.alter==-1)
print("Alturas MusicXML preservam notas, oitavas e alterações")
