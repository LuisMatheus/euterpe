-- Infer beams only where an exporter omitted them entirely for a voice.
local M={}
local levels={eighth=1,["16th"]=2,["32nd"]=3,["64th"]=4}
function M.infer(measure)
    local voices={}
    local rests={}
    for _,rest in ipairs(measure.rests or {}) do rests[rest]=true end
    for _,list in ipairs({measure.events or {},measure.rests or {}}) do
        for _,entry in ipairs(list) do
            local r=entry.rhythm
            if r and not r.grace then
                local voice=r.voice or "1"
                voices[voice]=voices[voice] or {}
                voices[voice][#voices[voice]+1]=entry
                r.inferred_beams=nil
            end
        end
    end
    local signature=measure.time_signature or {}
    local numerator=tonumber(signature.beats)
    local denominator=tonumber(signature.beat_type)
    if not numerator or not denominator or denominator<=0 then return end
    local beat=4/denominator
    if denominator==8 and numerator>3 and numerator%3==0 then beat=beat*3 end
    for _,entries in pairs(voices) do
        table.sort(entries,function(a,b) return a.time<b.time end)
        local explicit=false
        for _,e in ipairs(entries) do if #(e.rhythm.beams or {})>0 then explicit=true end end
        if not explicit then
            local columns={}
            for _,e in ipairs(entries) do
                local last=columns[#columns]
                if last and last.time==e.time then
                    last.entries[#last.entries+1]=e
                    last.level=math.min(last.level,rests[e] and 0 or (levels[e.rhythm.type] or 0))
                else
                    columns[#columns+1]={time=e.time,duration=e.duration,level=rests[e] and 0 or (levels[e.rhythm.type] or 0),entries={e}}
                end
            end
            local function connected(a,b,level)
                return a and b and a.level>=level and b.level>=level and
                    math.abs(a.time+a.duration-b.time)<0.00001 and
                    math.floor((a.time+0.00001)/beat)==math.floor((b.time+0.00001)/beat)
            end
            for i,c in ipairs(columns) do
                local beams={}
                for level=1,c.level do
                    local left=connected(columns[i-1],c,level)
                    local right=connected(c,columns[i+1],level)
                    local value=left and right and "continue" or left and "end" or right and "begin"
                    if not value and level>1 then
                        if connected(c,columns[i+1],1) then value="forward hook"
                        elseif connected(columns[i-1],c,1) then value="backward hook" end
                    end
                    if value then beams[#beams+1]={number=level,value=value} end
                end
                if #beams>0 then for _,e in ipairs(c.entries) do e.rhythm.inferred_beams=beams end end
            end
        end
    end
end
return M
