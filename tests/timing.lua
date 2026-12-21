local timing=require('timing')
local function equal(a,b) assert(a and math.abs(a-b)<0.00001, tostring(a)..' ~= '..tostring(b)) end
equal(timing.duration(0,4,{},120),2)
equal(timing.duration(0,4,{{time=2,bpm=60}},120),3)
equal(timing.duration(2,5,{{time=1,bpm=60},{time=3,bpm=120}},nil),2)
assert(timing.duration(0,2,{},nil)==nil)
equal(timing.tempo({tempo=60,beat_unit='half',beat_dots=1}),180)
print('Duração musical e mudanças de andamento passaram')
local function bar(direction,location,ending,ending_type,times)
 return {repeat_direction=direction,location=location,ending=ending,ending_type=ending_type,repeat_times=times}
end
local function m(...) return {barlines={...}} end
local order=assert(timing.order({m(bar('forward','left')),m(),m(bar('backward','right','1','start',2),bar(nil,'right','1','stop')),m(bar(nil,'left','2','start'),bar(nil,'right','2','stop')),m()}))
assert(table.concat(order,',')=='1,2,3,1,2,4,5',table.concat(order,','))
local repeated=assert(timing.order({m(),m(bar('backward','right',nil,nil,3)),m()}))
assert(table.concat(repeated,',')=='1,2,1,2,1,2,3')
print('Repetições e casas alternativas passaram')
local timeline=assert(timing.timeline({{duration=4,score_metadata={directions={{time=0,tempo=120}},barlines={bar('forward','left')}}},{duration=4,score_metadata={directions={{time=2,tempo=60}},barlines={bar('backward','right')}}}},nil))
assert(#timeline==4)
equal(timeline[1].seconds,2)
equal(timeline[2].seconds,3)
equal(timeline[3].seconds,2)
assert(not timing.timeline({{duration=4}},nil))
print('Sequência de execução e mudanças de BPM passaram')
local measures={{duration=4,score_metadata={directions={{time=0,tempo=120}}}},{duration=4,score_metadata={directions={}}}}
local pages={{{{measure=1,start_time=0,end_time=4,duration=4}}},{{{measure=2,start_time=0,end_time=2,duration=4}},{{measure=2,start_time=2,end_time=4,duration=4}}}}
local steps=assert(timing.steps(measures,pages,nil,false))
assert(#steps==3 and steps[1].page==1 and steps[3].page==2)
equal(steps[1].seconds,2);equal(steps[2].seconds,1);equal(steps[3].seconds,1)
print('Virada nos trechos de página passou')
local indic_measures={
 {duration=4,events={{time=0},{time=1},{time=3}},rests={},score_metadata={directions={{time=0,tempo=120},{time=2,tempo=60}},barlines={bar('forward','left')}}},
 {duration=2,events={{time=0},{time=1}},rests={},score_metadata={directions={},barlines={bar('backward','right')}}},
}
local indic_pages={{{{measure=1,start_time=0,end_time=4,duration=4}}},{{{measure=2,start_time=0,end_time=2,duration=2}}}}
local indic=assert(timing.indicator_steps(indic_measures,indic_pages,nil,false))
assert(#indic==12 and indic[1].bpm==120 and indic[3].bpm==60 and indic[7].measure==1)
equal(indic[1].seconds,.5);equal(indic[3].seconds,1)
print('Indicador por nota, alteração de andamento e repetição passaram')
