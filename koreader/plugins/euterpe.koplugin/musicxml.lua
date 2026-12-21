-- MusicXML tablature reader. Times are measured in quarter notes.
local M = {}
local sax = require("slaxml")
local scorexml = require("scorexml")
local function parse(xml)
    -- MusicXML commonly includes an external DTD. Do not access the network.
    if xml:find("<!DOCTYPE[^>]*%[") then error("DTD interna não suportada.") end
    xml = xml:gsub("<!DOCTYPE[^>]*>", "")
    local root, stack = {children={}}, {}
    local current = root
    local parser = sax:parser({
        startElement = function(name)
            local node = {name=name, attr={}, children={}}
            current.children[#current.children+1] = node
            stack[#stack+1] = current
            current = node
        end,
        attribute = function(name, val) current.attr[name] = val end,
        text = function(text) current.text = (current.text or "") .. text end,
        closeElement = function(name)
            if current.name ~= name or #stack == 0 then error("XML malformado") end
            current = table.remove(stack)
        end,
    })
    parser:parse(xml)
    if #stack ~= 0 or #root.children ~= 1 then error("XML malformado") end
    return root.children[1]
end
local function children(node, name)
    local out = {}
    for _, child in ipairs((node and node.children) or {}) do if child.name == name then out[#out+1]=child end end
    return out
end
local function child(node,name) return children(node,name)[1] end
local function value(node,name)
    local n = node and child(node,name)
    return n and (n.text or ""):match("^%s*(.-)%s*$")
end
local function number(node,name,default) return tonumber(value(node,name)) or default end
local function technique_data(note)
    local result={links={}, marks={}, bends={}, slides={}}
    local notations=child(note,"notations")
    local technical=notations and child(notations,"technical")
    local function span(node,kind)
        result.links[#result.links+1]={kind=kind, type=node.attr.type, number=node.attr.number or "1", text=(node.text or ""):match("^%s*(.-)%s*$")}
    end
    local has_tied=false
    for _, node in ipairs(notations and notations.children or {}) do
        if node.name=="slide" or node.name=="glissando" or node.name=="tied" then
            span(node,node.name)
            if node.name=="tied" then has_tied=true end
        end
        if node.name=="articulations" then
            for _,mark in ipairs(node.children) do
                if scorexml.slide_shapes[mark.name] then result.slides[#result.slides+1]=mark.name end
            end
        end
        if node.name=="ornaments" then
            for _, ornament in ipairs(node.children) do
                if ornament.name=="wavy-line" and not child(node,"trill-mark") then span(ornament,"wavy-line") end
            end
        end
    end
    if not has_tied then for _,tie in ipairs(children(note,"tie")) do span(tie,"tied") end end
    for _, node in ipairs(technical and technical.children or {}) do
        if node.name=="hammer-on" or node.name=="pull-off" then span(node,node.name)
        elseif node.name=="tap" then result.marks.tap=(node.text or ""):match("^%s*(.-)%s*$")
        elseif node.name=="up-bow" then result.marks.pick="up"
        elseif node.name=="down-bow" then result.marks.pick="down"
        elseif node.name=="harmonic" then result.marks.harmonic=child(node,"artificial") and "artificial" or "natural"
        elseif node.name=="bend" then
            result.bends[#result.bends+1]={alter=number(node,"bend-alter",0), release=child(node,"release")~=nil, pre_bend=child(node,"pre-bend")~=nil}
        elseif node.name=="other-technical" then
            local label=(node.text or ""):match("^%s*(.-)%s*$")
            local lower=label:lower()
            if lower=="p.m." or lower=="p.m" or lower=="palm mute" then result.marks.palm_mute=true
            elseif lower=="vibrato" then result.marks.vibrato=true end
        end
    end
    return result
end
local function pitch_data(note)
    local pitch=child(note,"pitch")
    if not pitch then return nil end
    local step=value(pitch,"step")
    local octave=tonumber(value(pitch,"octave"))
    if not step or not step:match("^[A-G]$") or not octave then return nil end
    return {step=step,octave=octave,alter=number(pitch,"alter",0),
        accidental=value(note,"accidental")}
end
local function rhythm_data(note)
    local beams={}
    for _, b in ipairs(children(note,"beam")) do
        beams[#beams+1]={number=tonumber(b.attr.number) or 1, value=(b.text or ""):match("^%s*(.-)%s*$")}
    end
    local tm=child(note,"time-modification")
    local grace=child(note,"grace")
    return {type=value(note,"type"), dots=#children(note,"dot"), beams=beams,
        actual=number(tm,"actual-notes"), normal=number(tm,"normal-notes"),
        voice=value(note,"voice") or "1", grace=grace~=nil,grace_slash=grace and grace.attr.slash=="yes"}
end
function M.parse(xml, selected_part, document)
    local ok, result = pcall(function()
        local doc = document or parse(xml)
        if doc.name ~= "score-partwise" then error("O arquivo precisa ser MusicXML score-partwise.") end
        local title = value(child(doc,"work"),"work-title") or value(doc,"movement-title") or "Sem título"
        local choices = {}
        local part_names={}
        for _,p in ipairs(children(child(doc,"part-list"),"score-part")) do
            if p.attr.id then part_names[p.attr.id]=value(p,"part-name") end
        end
        local standard = scorexml.read(doc)
        local part_index = 0
        local saw_tab = false
        local first_error
        for _, part in ipairs(children(doc,"part")) do
            part_index = part_index + 1
            local tabstaves, tabseen, fallbacks, fallbackseen, divisions = {},{},{},{},1
            local measures = {}
            local staff_lines = {}
            local current_time
            for mi, measure in ipairs(children(part,"measure")) do
                local measure_time=current_time
                local time_change=false
                local grace_slots={}
                local events, rests, directions, missing, cursor, previous, furthest = {},{},{},{},0,0,0
                for _, item in ipairs(measure.children) do
                    if item.name=="attributes" then
                        divisions = number(item,"divisions",divisions)
                        if divisions<=0 then error("Divisões musicais inválidas.") end
                        local time=child(item,"time")
                        if time then
                            local next_time={beats=value(time,"beats"),beat_type=value(time,"beat-type")}
                            time_change=not current_time or current_time.beats~=next_time.beats or current_time.beat_type~=next_time.beat_type
                            current_time=next_time
                            if cursor==0 then measure_time=current_time end
                        end
                        for _, details in ipairs(children(item,"staff-details")) do
                            local staffno=tonumber(details.attr.number) or 1
                            staff_lines[staffno]=number(details,"staff-lines",staff_lines[staffno])
                        end
                        for _, clef in ipairs(children(item,"clef")) do
                            if value(clef,"sign")=="TAB" then
                                saw_tab = true
                                local staffno=tonumber(clef.attr.number) or 1
                                if not tabseen[staffno] then tabseen[staffno]=true; tabstaves[#tabstaves+1]=staffno end
                            end
                        end
                    elseif item.name == "backup" then cursor=cursor-number(item,"duration",0)/divisions
                    elseif item.name == "forward" then cursor=cursor+number(item,"duration",0)/divisions
                    elseif item.name == "direction" then
                        local d={time=cursor+number(item,"offset",0)/divisions,staff=number(item,"staff",1), words={}, dashes={}}
                        for _,dtype in ipairs(children(item,"direction-type")) do
                            for _,word in ipairs(children(dtype,"words")) do d.words[#d.words+1]=(word.text or ""):match("^%s*(.-)%s*$") end
                            for _,dash in ipairs(children(dtype,"dashes")) do d.dashes[#d.dashes+1]={type=dash.attr.type,number=dash.attr.number or "1"} end
                        end
                        directions[#directions+1]=d
                    elseif item.name == "note" then
                        local start=child(item,"chord") and previous or cursor
                        local dur=number(item,"duration",0)/divisions
                        if not child(item,"chord") then previous=start; cursor=cursor+dur end
                        furthest=math.max(furthest,start+dur,cursor)
                        local notations=child(item,"notations")
                        local technical=notations and child(notations,"technical")
                        local stringno=technical and tonumber(value(technical,"string"))
                        local fret=technical and tonumber(value(technical,"fret"))
                        local staff=number(item,"staff",1)
                        local notehead=child(item,"notehead")
                        local muted=value(item,"notehead")=="x"
                        local rhythm=rhythm_data(item)
                        local grace_index=scorexml.grace_slot(grace_slots,staff,rhythm,start,child(item,"chord"))
                        if stringno and (fret or muted) and stringno>=1 and stringno<=6 and (not fret or fret>=0) and stringno%1==0 and (not fret or fret%1==0) then
                            if not fallbackseen[staff] then fallbackseen[staff]=true; fallbacks[#fallbacks+1]=staff end
                            local techniques=technique_data(item)
                            events[#events+1]={time=start, duration=dur, string=stringno, fret=fret, staff=staff, fingering=technical and value(technical,"fingering"),
                                rhythm=rhythm, lyrics=scorexml.read_lyrics(item), techniques=techniques,grace_index=grace_index,slides=techniques.slides,
                                muted=muted,pitch=pitch_data(item),notehead=value(item,"notehead"),
                                parenthesized=notehead and notehead.attr.parentheses=="yes"}
                        elseif child(item,"rest") then
                            rests[#rests+1]={time=start,duration=dur,staff=staff,rhythm=rhythm_data(item),whole_measure=child(item,"rest").attr.measure=="yes"}
                        elseif not child(item,"unpitched") then
                            missing[staff]=true
                        end
                    end
                end
                if #events==0 and #rests==1 and rests[1].whole_measure and rests[1].time>0 then
                    rests[1].time=0
                    furthest=rests[1].duration
                end
                measures[#measures+1]={number=measure.attr.number or tostring(mi),events=events,rests=rests,directions=directions,missing=missing,duration=furthest,time_signature=measure_time,time_change=time_change}
            end
            local staves={}
            for _,staff in ipairs(tabstaves) do staves[#staves+1]=staff end
            for _,staff in ipairs(fallbacks) do if not tabseen[staff] then staves[#staves+1]=staff end end
            for _,staff in ipairs(staves) do
                if not staff_lines[staff] or (staff_lines[staff]>=4 and staff_lines[staff]<=6) then
                    local selected,found,problem={},false,nil
                    for _,m in ipairs(measures) do
                        local copy={}
                        for k,v in pairs(m) do copy[k]=v end
                        copy.events,copy.rests={},{}
                        for _,e in ipairs(m.events) do
                            if e.staff==staff then
                                if e.string > (staff_lines[staff] or 6) then problem="Corda fora da tablatura no compasso "..m.number.."." end
                                copy.events[#copy.events+1]=e; found=true
                            end
                        end
                        for _,rest in ipairs(m.rests) do
                            if rest.staff==staff then copy.rests[#copy.rests+1]=rest end
                        end
                        if m.missing[staff] and not problem then problem="Falta corda ou casa no compasso "..m.number.."." end
                        selected[#selected+1]=copy
                    end
                    if found then
                        if problem then first_error=first_error or problem
                        else
                            for i,m in ipairs(selected) do
                                local sm=standard[part_index].measures[i]
                                m.score_metadata=sm
                                m.tab_metadata=sm
                                m.tab_tuning=sm.tunings[staff]
                                for _,event in ipairs(m.events) do
                                    event.written_pitch=scorexml.tab_written_pitch(event,sm,staff)
                                    for _,source in ipairs(sm.events) do
                                        if source.staff==staff and source.time==event.time and source.pitch and event.pitch
                                            and source.pitch.step==event.pitch.step and source.pitch.octave==event.pitch.octave
                                            and source.pitch.alter==event.pitch.alter then
                                            if source.grace_index==event.grace_index then
                                                event.staff_marks=source.staff_marks
                                                event.staff_links={}
                                                for _,link in ipairs(source.techniques.links) do
                                                    if link.kind=="slur" then event.staff_links[#event.staff_links+1]=link end
                                                end
                                                event.slides,event.tremolo=source.slides,source.tremolo
                                                if event.written_pitch then
                                                    event.written_pitch.octave=event.written_pitch.octave-(source.octave_shift or 0)
                                                end
                                                break
                                            end
                                        end
                                    end
                                end
                            end
                            choices[#choices+1]={title=title,measures=selected,has_tab=not not tabseen[staff],is_tab=true,staff=staff,part_id=part.attr.id,part_name=part_names[part.attr.id],string_count=staff_lines[staff] or 6}
                        end
                    end
                end
            end
        end
        if selected_part then
            local filtered = {}
            for _, score in ipairs(choices) do if score.part_id == selected_part then filtered[#filtered+1] = score end end
            choices = filtered
            saw_tab = false
        end
        local function attach_vocal(score)
            -- Tempo indications may be present only in the first part of a score.
            for mi,measure in ipairs(score.measures) do
                local metadata=measure.score_metadata
                if metadata then
                    local times={}
                    for _,direction in ipairs(metadata.directions or {}) do if direction.tempo then times[direction.time]=true end end
                    for _,part in ipairs(standard) do
                        local source=part.measures[mi]
                        if source and source.number==measure.number then
                            for _,direction in ipairs(source.directions or {}) do
                                if direction.tempo and not times[direction.time] then
                                    local copy={}
                                    for key,value in pairs(direction) do copy[key]=value end
                                    metadata.directions[#metadata.directions+1]=copy
                                    times[direction.time]=true
                                end
                            end
                        end
                    end
                end
            end
            for _,part in ipairs(standard) do
                if part.id~=score.part_id then
                    local found=false
                    for _,m in ipairs(part.measures) do
                        for _,event in ipairs(m.events) do if #event.lyrics>0 then found=true; break end end
                        if found then break end
                    end
                    if found then
                        for mi,m in ipairs(score.measures) do
                            local source=part.measures[mi]
                            if source and source.number==m.number then
                                m.vocal_lyrics={}
                                for _,event in ipairs(source.events) do
                                    for _,lyric in ipairs(event.lyrics) do
                                        m.vocal_lyrics[#m.vocal_lyrics+1]={time=event.time,lyric=lyric}
                                    end
                                end
                            end
                        end
                        break
                    end
                end
            end
            return score
        end
        if selected_part==false then
            local result={}
            for _,part in ipairs(standard) do
                local chosen
                for _,score in ipairs(choices) do
                    if score.part_id==part.id and (not chosen or score.has_tab and not chosen.has_tab) then chosen=score end
                end
                if chosen then
                    scorexml.match_tab(chosen,standard)
                elseif #part.order>0 then
                    local staff=part.order[1]
                    local selected={}
                    for _,m in ipairs(part.measures) do
                        local events,rests={},{}
                        for _,e in ipairs(m.events) do if e.staff==staff then
                            e.written_pitch={}
                            for k,v in pairs(e.pitch) do e.written_pitch[k]=v end
                            e.written_pitch.octave=e.written_pitch.octave-(e.octave_shift or 0)
                            events[#events+1]=e
                        end end
                        for _,e in ipairs(m.rests) do if e.staff==staff then rests[#rests+1]=e end end
                        selected[#selected+1]={number=m.number,events=events,rests=rests,directions=m.directions,
                            duration=m.duration,time_signature=m.time_signature,time_change=m.time_change,score_metadata=m}
                    end
                    chosen={title=title,measures=selected,staff=staff,is_tab=false,part_id=part.id,part_name=part_names[part.id]}
                end
                if chosen and part.id then result[#result+1]={id=part.id,name=part_names[part.id] or part.id,score=attach_vocal(chosen)} end
            end
            return result
        end
        for _, score in ipairs(choices) do
            if score.has_tab then scorexml.match_tab(score,standard); return attach_vocal(score) end
        end
        if choices[1] then scorexml.match_tab(choices[1],standard); return attach_vocal(choices[1]) end
        if not saw_tab then
            for _,part in ipairs(standard) do
                if not selected_part or part.id == selected_part then
                for _,staff in ipairs(part.order) do
                    local selected={}
                    for _,m in ipairs(part.measures) do
                        local events,rests={},{}
                        for _,e in ipairs(m.events) do
                            if e.staff==staff then
                                e.written_pitch={}
                                for k,v in pairs(e.pitch) do e.written_pitch[k]=v end
                                e.written_pitch.octave=e.written_pitch.octave-(e.octave_shift or 0)
                                events[#events+1]=e
                            end
                        end
                        for _,e in ipairs(m.rests) do if e.staff==staff then rests[#rests+1]=e end end
                        selected[#selected+1]={number=m.number,events=events,rests=rests,
                            directions=m.directions,duration=m.duration,time_signature=m.time_signature,time_change=m.time_change,score_metadata=m}
                    end
                    if #selected>0 then return attach_vocal({title=title,measures=selected,staff=staff,is_tab=false,part_id=part.id,part_name=part_names[part.id]}) end
                end
                end
            end
        end
        error(first_error or "Nenhuma tablatura de seis cordas com corda e casa foi encontrada.")
    end)
    if ok then return result end
    return nil, tostring(result):gsub("^.-:%d+: ", "")
end
function M.parts(xml)
    return M.parse(xml,false)
end
M._parse = parse
return M
