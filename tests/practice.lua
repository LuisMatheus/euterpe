local practice=require('practice')
local function measure(events,tempo,duration)
 return {events=events,rests={},duration=duration or 4,score_metadata={directions=tempo and {{time=0,tempo=tempo}} or {}}}
end
local measures={measure({{time=0,duration=1},{time=1,duration=1}},140),measure({{time=0,duration=1},{time=1,duration=2}},208)}
local a={measure=1,time=1}
local b={measure=2,time=1}
local steps=assert(practice.steps(measures,a,b,false,nil,50))
assert(#steps==3 and steps[1].bpm==70 and steps[2].bpm==104 and steps[3].finish==3)
assert(math.abs(steps[1].seconds-3*60/70)<0.0001)
assert(not practice.steps(measures,b,a,false,nil,100))
local all=assert(practice.steps(measures,{measure=1,time=0},{measure=2,time=0},true,nil,100))
assert(all[#all].finish==4)
assert(not practice.steps({measure({{time=0,duration=1}},nil)},{measure=1,time=0},{measure=1,time=0},false,nil,100))
print('Treino: limites, andamento e velocidade passaram')
