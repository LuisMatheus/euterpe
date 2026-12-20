-- Musical times are expressed in quarter notes.
local M = {}
local beat_lengths={whole=4,half=2,quarter=1,eighth=.5,['16th']=.25,['32nd']=.125}

function M.tempo(direction)
    local bpm=tonumber(direction.tempo)
    if not bpm or bpm<=0 then return nil end
    local unit=beat_lengths[direction.beat_unit or 'quarter']
    if not unit then return nil end
    local dots=tonumber(direction.beat_dots) or 0
    return bpm*unit*(2-1/(2^dots))
end

-- Calculate elapsed seconds on a linear timeline with tempo changes.
-- nil means no tempo was available for some part of the range.
function M.duration(start_time,end_time,changes,initial_bpm)
    if end_time<=start_time then return 0 end
    local bpm=initial_bpm
    local sorted={}
    for _,change in ipairs(changes or {}) do sorted[#sorted+1]=change end
    table.sort(sorted,function(a,b) return a.time<b.time end)
    local position=start_time
    local seconds=0
    for _,change in ipairs(sorted) do
        local t=change.time
        if t<=start_time then bpm=change.bpm
        elseif t<end_time then
            if not bpm or bpm<=0 then return nil end
            seconds=seconds+(t-position)*60/bpm
            position=t
            bpm=change.bpm
        else break end
    end
    if not bpm or bpm<=0 then return nil end
    return seconds+(end_time-position)*60/bpm
end
-- Resolve forward/backward repeat bars and numbered endings in written order.
function M.order(measures)
    local endings,active={},nil
    for index,measure in ipairs(measures) do
        local metadata=measure.score_metadata or measure
        for _,bar in ipairs(metadata.barlines or {}) do
            if bar.ending_type=='start' then active=bar.ending end
        end
        endings[index]=active
        for _,bar in ipairs(metadata.barlines or {}) do
            if bar.ending_type=='stop' or bar.ending_type=='discontinue' then active=nil end
        end
    end
    local order,counts={},{}
    local index,repeat_start,pass=1,1,1
    local iterations=0
    while index<=#measures do
        iterations=iterations+1
        if iterations>math.max(100,#measures*16) then return nil,'Repetição musical inválida ou complexa.' end
        local bars=(measures[index].score_metadata or measures[index]).barlines or {}
        for _,bar in ipairs(bars) do
            if bar.repeat_direction=='forward' and (bar.location=='left' or not bar.location) then repeat_start=index end
        end
        local include=true
        if endings[index] then
            include=false
            for n in tostring(endings[index]):gmatch('%d+') do if tonumber(n)==pass then include=true end end
        end
        if include then order[#order+1]=index end
        local jump
        for _,bar in ipairs(bars) do
            if bar.repeat_direction=='forward' and bar.location=='right' then repeat_start=index+1 end
            if bar.repeat_direction=='backward' and include then
                local times=math.max(1,math.min(16,bar.repeat_times or 2))
                local played=(counts[index] or 0)+1
                counts[index]=played
                if played<times then pass=played+1; jump=repeat_start else pass=played end
            end
        end
        if jump then index=jump else
            index=index+1
            if not endings[index] and not endings[index-1] then
                local prevbars=(measures[index-1].score_metadata or measures[index-1]).barlines or {}
                for _,bar in ipairs(prevbars) do if bar.repeat_direction=='backward' then pass=1 end end
            end
            if endings[index-1] and not endings[index] then pass=1 end
        end
    end
    return order
end
function M.timeline(measures,fallback)
    local order,problem=M.order(measures)
    if not order then return nil,problem end
    local starts,changes={},{}
    local current=fallback
    for i,measure in ipairs(measures) do
        local local_changes={}
        local metadata=measure.score_metadata or measure
        for _,direction in ipairs(metadata.directions or {}) do
            local bpm=M.tempo(direction)
            if bpm then local_changes[#local_changes+1]={time=direction.time or 0,bpm=bpm} end
        end
        table.sort(local_changes,function(a,b) return a.time<b.time end)
        starts[i]=current
        changes[i]=local_changes
        for _,change in ipairs(local_changes) do current=change.bpm end
    end
    local timeline={}
    for _,index in ipairs(order) do
        local m=measures[index]
        local seconds=M.duration(0,m.duration or 0,changes[index],starts[index])
        if seconds==nil then return nil,'Informe o andamento para iniciar a virada automática.' end
        timeline[#timeline+1]={measure=index,seconds=seconds,bpm=starts[index],changes=changes[index]}
    end
    return timeline
end
function M.steps(measures,pages,fallback,continuous)
    local timeline,problem=M.timeline(measures,fallback)
    if not timeline then return nil,problem end
    local fragments={}
    for page_number,page in ipairs(pages) do
        for line_number,line in ipairs(page) do
            for _,fragment in ipairs(line) do
                local set=fragments[fragment.measure] or {}; fragments[fragment.measure]=set
                local start=fragment.start_time or 0
                if not set[start] or (continuous and line_number==1) then
                    set[start]={first=start,last=fragment.end_time or fragment.duration,page=page_number}
                end
            end
        end
    end
    local steps={}
    for _,entry in ipairs(timeline) do
        local set=fragments[entry.measure] or {}
        local sorted={}; for _,fragment in pairs(set) do sorted[#sorted+1]=fragment end
        table.sort(sorted,function(a,b) return a.first<b.first end)
        for _,fragment in ipairs(sorted) do
            local seconds=M.duration(fragment.first,fragment.last,entry.changes,entry.bpm)
            if seconds==nil then return nil,'Informe o andamento para iniciar a virada automática.' end
            steps[#steps+1]={measure=entry.measure,time=fragment.first,page=fragment.page,seconds=seconds,bpm=entry.bpm}
        end
    end
    return steps
end
return M
