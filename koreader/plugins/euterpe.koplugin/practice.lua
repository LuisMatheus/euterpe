-- A practice range uses measure indexes and times in quarter notes.
local timing=require('timing')
local M={}

function M.compare(a,b)
    if a.measure~=b.measure then return a.measure<b.measure and -1 or 1 end
    if a.time==b.time then return 0 end
    return a.time<b.time and -1 or 1
end

function M.points(measure)
    local found={}
    for _,entries in ipairs({measure.events or {},measure.rests or {}}) do
        for _,entry in ipairs(entries) do
            if not (entry.rhythm and entry.rhythm.grace) then
                local t=entry.time or 0
                found[t]=math.max(found[t] or 0,entry.duration or 0)
            end
        end
    end
    local out={}
    for t,d in pairs(found) do out[#out+1]={time=t,duration=d} end
    table.sort(out,function(a,b) return a.time<b.time end)
    return out
end

function M.end_time(measure,point,by_measure)
    if by_measure then return measure.duration end
    local points=M.points(measure)
    for i,event in ipairs(points) do
        if event.time==point.time then
            local finish=event.time+event.duration
            return math.min(measure.duration,math.max(event.time,finish))
        end
    end
    return nil
end

-- Repeats inside the selection are intentionally ignored.
function M.steps(measures,first,last,by_measure,fallback,percent)
    if not first or not last or M.compare(first,last)>0 then return nil,'Selecione um trecho válido.' end
    if not measures[first.measure] or not measures[last.measure] then return nil,'Trecho fora da música.' end
    local finish=M.end_time(measures[last.measure],last,by_measure)
    if not finish then return nil,'Não foi possível localizar o fim do trecho.' end
    local start=by_measure and 0 or first.time
    if first.measure==last.measure and finish<=start then return nil,'O trecho precisa ter duração.' end
    local factor=(percent or 100)/100
    if factor<=0 then return nil,'Velocidade inválida.' end
    local bpm=fallback
    local out={}
    for mi,measure in ipairs(measures) do
        local metadata=measure.score_metadata or measure
        local changes={}
        for _,d in ipairs(metadata.directions or {}) do
            local value=timing.tempo(d)
            if value then changes[#changes+1]={time=d.time or 0,bpm=value} end
        end
        table.sort(changes,function(a,b) return a.time<b.time end)
        if mi>=first.measure and mi<=last.measure then
            local a=mi==first.measure and start or 0
            local b=mi==last.measure and finish or measure.duration
            local cursor=a
            local tempo=bpm
            for _,change in ipairs(changes) do if change.time<=a then tempo=change.bpm end end
            local markers={{time=a}}
            for _,event in ipairs(M.points(measure)) do
                if event.time>a and event.time<b then markers[#markers+1]={time=event.time} end
            end
            for _,change in ipairs(changes) do
                if change.time>a and change.time<b then markers[#markers+1]={time=change.time} end
            end
            table.sort(markers,function(x,y) return x.time<y.time end)
            local unique={}
            for _,marker in ipairs(markers) do if #unique==0 or unique[#unique].time~=marker.time then unique[#unique+1]=marker end end
            for i,marker in ipairs(unique) do
                for _,change in ipairs(changes) do if change.time<=marker.time then tempo=change.bpm end end
                if not tempo or tempo<=0 then return nil,'Informe o andamento para iniciar o treino.' end
                local stop=unique[i+1] and unique[i+1].time or b
                out[#out+1]={measure=mi,time=marker.time,finish=stop,bpm=tempo*factor,seconds=(stop-marker.time)*60/(tempo*factor)}
            end
        end
        for _,change in ipairs(changes) do bpm=change.bpm end
    end
    return out
end
return M
