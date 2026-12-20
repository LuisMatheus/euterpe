-- Resolve notation spans independently from pagination and drawing.
local M={}
local function span_key(note, link)
    return table.concat({link.kind, link.number or "1", note.rhythm.voice or "1", note.string},":")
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
    local dash_kind={}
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
            return a.priority<b.priority
        end)
        for _,entry in ipairs(ordered) do
            local d=entry.direction
            if d then
                local palm_words=false
                for _,text in ipairs(d.words) do
                    local v=text:lower():gsub("[%s%.]","")
                    if v=="pm" or v=="palmmute" or v=="palmmuted" then muted=true; palm_words=true
                    elseif v=="ord" or v=="nat" or v=="open" then muted=false end
                end
                for _,dash in ipairs(d.dashes) do
                    if dash.type=="start" and palm_words then dash_kind[dash.number]="palm"
                    elseif dash.type=="stop" and dash_kind[dash.number]=="palm" then muted=false; dash_kind[dash.number]=nil end
                end
            else
                local note=entry.note
                note._order=mi*1000000+note.time
                if muted then note.techniques.marks.palm_mute=true end
                for _,link in ipairs(note.techniques.links) do
                    local key=span_key(note,link)
                    if link.type=="stop" then
                        local start=active[key]
                        if start then spans[#spans+1]={kind=link.kind,from=start,to=note}; active[key]=nil end
                    elseif link.type=="start" then active[key]=note end
                end
            end
        end
    end
    score.spans=spans
    return score
end
return M
