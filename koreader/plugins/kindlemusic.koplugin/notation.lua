-- Resolve notation spans independently from pagination and drawing.
local M={}
local function span_key(note, link)
    local identity=link.kind~="slur" and note.string or nil
    if not identity and note.pitch and link.kind=="tied" then
        identity=table.concat({note.pitch.step,note.pitch.octave,note.pitch.alter or 0},",")
    end
    return table.concat({link.kind, link.number or "1", note.rhythm.voice or "1", tostring(identity or "score")},":")
end
-- Preserve bends on each string of a chord while suppressing duplicate notation.
function M.collect_bends(notes)
    local entries,seen={},{}
    for _,note in ipairs(notes) do
        local bends=note.techniques and note.techniques.bends or {}
        if #bends>0 then
            local components={tostring(note.string)}
            for _,bend in ipairs(bends) do
                components[#components+1]=table.concat({tostring(bend.alter),tostring(bend.release),tostring(bend.pre_bend)},",")
            end
            local key=table.concat(components,":")
            if not seen[key] then
                seen[key]=true
                for _,bend in ipairs(bends) do entries[#entries+1]={string=note.string,bend=bend} end
            end
        end
    end
    return entries
end
function M.prepare(score)
    local active, spans, muted = {}, {}, false
    local staff_active, staff_spans = {}, {}
    local dash_kind, ring_active, rings={},{},{}
    for mi, measure in ipairs(score.measures) do
        local ordered={}
        for _,d in ipairs(measure.directions or {}) do
            if d.staff==score.staff then ordered[#ordered+1]={time=d.time, direction=d, priority=0} end
        end
        for _,note in ipairs(measure.events) do
            note.measure=mi
            ordered[#ordered+1]={time=note.time,note=note,priority=1}
        end
        table.sort(ordered,function(a,b)
            if a.time~=b.time then return a.time<b.time end
            if a.priority~=b.priority then return a.priority<b.priority end
            if a.note and b.note then
                return (a.note.grace_index or math.huge)<(b.note.grace_index or math.huge)
            end
            return false
        end)
        for _,entry in ipairs(ordered) do
            local d=entry.direction
            if d then
                local palm_words, ring_words=false,false
                for _,text in ipairs(d.words_list or d.words or {}) do
                    local v=text:lower():gsub("[%s%.]","")
                    if v=="pm" or v=="palmmute" or v=="palmmuted" then muted=true; palm_words=true
                    elseif v=="letring" or v=="lv" then ring_words=true
                    elseif v=="ord" or v=="nat" or v=="open" then muted=false end
                end
                local order=mi*1000000+d.time
                if ring_words and #d.dashes==0 then rings[#rings+1]={start=order,finish=order} end
                for _,dash in ipairs(d.dashes) do
                    if dash.type=="start" and ring_words then ring_active[dash.number]=order
                    elseif dash.type=="stop" and ring_active[dash.number] then
                        rings[#rings+1]={start=ring_active[dash.number],finish=order}
                        ring_active[dash.number]=nil
                    elseif dash.type=="start" and palm_words then dash_kind[dash.number]="palm"
                    elseif dash.type=="stop" and dash_kind[dash.number]=="palm" then muted=false; dash_kind[dash.number]=nil end
                end
            else
                local note=entry.note
                note._order=mi*1000000+note.time
                if muted then note.techniques.marks.palm_mute=true end
                for _,link in ipairs(note.staff_links or {}) do
                    local key=span_key(note,link)
                    if link.type=="let-ring" then note.staff_let_ring=true
                    elseif link.type=="start" then staff_active[key]=note
                    elseif link.type=="stop" and staff_active[key] then
                        staff_spans[#staff_spans+1]={kind=link.kind,from=staff_active[key],to=note}
                        staff_active[key]=nil
                    end
                end
                for _,link in ipairs(note.techniques.links) do
                    local key=span_key(note,link)
                    if link.type=="let-ring" then note.let_ring=true
                    elseif link.type=="stop" then
                        local start=active[key]
                        if start then
                            spans[#spans+1]={kind=link.kind,from=start,to=note}
                            if link.kind=="tied" then note.tie_continuation=true end
                            active[key]=nil
                        end
                    elseif link.type=="start" then active[key]=note end
                end
            end
        end
    end
    for _,start in pairs(ring_active) do rings[#rings+1]={start=start,finish=math.huge} end
    score.ring_spans=rings
    score.spans=spans
    if not score.score_staff then
        for _,span in ipairs(spans) do staff_spans[#staff_spans+1]=span end
    end
    score.staff_spans=staff_spans
    score.octave_spans={}
    score.wedge_spans={}
    local octave_active,wedge_active={},{}
    for mi,measure in ipairs(score.measures) do
        local metadata=measure.score_metadata
        for _,d in ipairs(metadata and metadata.directions or {}) do
            local wedge=d.wedge
            if wedge and d.staff==(score.score_staff or score.staff) then
                local order=mi*1000000+d.time
                if wedge.type=="crescendo" or wedge.type=="diminuendo" then
                    wedge_active[wedge.number]={start=order,kind=wedge.type}
                elseif wedge.type=="stop" and wedge_active[wedge.number] then
                    local span=wedge_active[wedge.number]
                    span.finish=order
                    score.wedge_spans[#score.wedge_spans+1]=span
                    wedge_active[wedge.number]=nil
                end
            end
            local shift=d.octave_shift
            if shift and d.staff==(score.score_staff or score.staff) then
                local order=mi*1000000+d.time
                local id=shift.number
                if shift.type=="up" or shift.type=="down" then
                    octave_active[id]={start=order,kind=shift.type,size=shift.size}
                elseif shift.type=="stop" and octave_active[id] then
                    local active_shift=octave_active[id]
                    active_shift.finish=order
                    score.octave_spans[#score.octave_spans+1]=active_shift
                    octave_active[id]=nil
                end
            end
        end
    end
    for _,pending in pairs(octave_active) do
        pending.finish=math.huge
        score.octave_spans[#score.octave_spans+1]=pending
    end
    return score
end
return M
