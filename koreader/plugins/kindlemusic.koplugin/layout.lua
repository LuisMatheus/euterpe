-- Arrange whole bars when possible. Split only between simultaneous-note groups.
local notation=require("notation")
local scorexml=require("scorexml")
local staff_position=scorexml.position
local M = {}
function M.paginate(score, width, height, font, show_rhythm, mode)
    local max_fifths=0
    if mode=="both" or mode=="score" then
        for _,m in ipairs(score.measures) do
            if m.score_metadata then
                for _,key in pairs(m.score_metadata.keys) do max_fifths=math.max(max_fifths,math.min(7,math.abs(key.fifths or 0))) end
            end
        end
    end
    local margin = math.floor(font * ((mode=="both" or mode=="score") and math.max(4.5,3+.4*max_fifths) or 1.4))
    local gap = math.floor(font * 1.3)
    local available = math.max(font * 6, width - 2 * margin)
    local voice_set, voices = {}, {}
    if show_rhythm ~= false then
        for _,m in ipairs(score.measures) do
            for _,list in ipairs({m.events, m.rests or {}}) do
                for _,e in ipairs(list) do
                    local v=e.rhythm and e.rhythm.voice or "1"
                    if not voice_set[v] then voice_set[v]=true; voices[#voices+1]=v end
                end
            end
        end
    end
    table.sort(voices)
    local has_score=mode=="both" or mode=="score"
    local has_tab=mode~="score"
    local staff_space=has_score and font*7.3 or 0
    local top_space=font*2.7+staff_space
    local rhythm_space=show_rhythm~=false and math.max(1,#voices)*font*1.7 or 0
    local ring_space=has_tab and #(score.ring_spans or {})>0 and font*.65 or 0
    local lineheight = (has_tab and gap*5 or 0) + top_space + rhythm_space + ring_space + font
    local pages, lines, line, used, page_height = {}, {}, {}, 0, 0
    local function pushline()
        if #line == 0 then return end
        local upper,lower=0,0
        if has_score then
            for _,fragment in ipairs(line) do
                for _,group in ipairs(fragment.groups) do
                    local columns={group}
                    for _,grace in ipairs(group.graces or {}) do columns[#columns+1]=grace end
                    for _,column in ipairs(columns) do
                        for _,note in ipairs(column.notes) do
                            if note.written_pitch then
                                local position=staff_position(note.written_pitch,note.clef,0,font*.7)
                                upper=math.max(upper,-position-font*2.5)
                                lower=math.max(lower,position-font*4)
                            end
                        end
                    end
                end
            end
        end
        local row_height=lineheight+upper+lower
        local usable=height-font*(has_score and 6.7 or 8)
        if #lines>0 and page_height+row_height>usable then
            pages[#pages+1]=lines
            lines,page_height={},0
        end
        line.y=page_height+upper+lower
        line.staff_lower=lower
        lines[#lines+1]=line
        page_height=page_height+row_height
        line,used={},0
    end
    local previous_tuning
    for mi, m in ipairs(score.measures) do
        if has_tab then
            local strings={}
            for string_number=1,6 do strings[string_number]=scorexml.string_name(m.tab_tuning,string_number) end
            local tuning=table.concat(strings," ")
            if previous_tuning and tuning~=previous_tuning then pushline() end
            previous_tuning=tuning
        end
        local groups, bytime = {}, {}
        for _, event in ipairs(m.events) do
            local group = bytime[event.time]
            if not group then group={time=event.time, notes={}, rests={}}; bytime[event.time]=group; groups[#groups+1]=group end
            if event.grace_index then
                group.graces=group.graces or {}
                local grace=group.graces[event.grace_index]
                if not grace then
                    grace={time=event.time,notes={},rests={},is_grace=true}
                    group.graces[event.grace_index]=grace
                end
                grace.notes[#grace.notes+1]=event
            else group.notes[#group.notes+1]=event end
        end
        for _, rest in ipairs(m.rests or {}) do
            local group=bytime[rest.time]
            if not group then group={time=rest.time, notes={}, rests={}}; bytime[rest.time]=group; groups[#groups+1]=group end
            group.rests[#group.rests+1]=rest
        end
        table.sort(groups, function(a,b) return a.time<b.time end)
        for _,group in ipairs(groups) do
            local count=#notation.collect_bends(group.notes)
            local chord_label=(#group.notes>1 and count>0) and .4 or 0
            group.grace_width=font*1.1*#(group.graces or {})
            local extra=0
            for _,note in ipairs(group.notes) do
                if note.parenthesized or note.tie_continuation then extra=font*.45; break end
            end
            group.advance=font*((has_score and 1.65 or 2.25)+math.max(0,count-1)*.95+chord_label)+extra+group.grace_width
        end
        local first=1
        repeat
            local last=first-1
            local partwidth=font*(has_score and (4.1+.15*max_fifths) or 3)
            while last<#groups and partwidth+groups[last+1].advance<=available do
                partwidth=partwidth+groups[last+1].advance
                last=last+1
            end
            if last<first and #groups>0 then last=first; partwidth=available end
            if used+partwidth>available then pushline() end
            local fragment={measure=mi, number=m.number, groups={}, width=partwidth, duration=m.duration,
                first=first==1, last=last==#groups,
                start_time=first==1 and 0 or (groups[first] and groups[first].time or 0),
                end_time=last==#groups and m.duration or groups[last+1].time}
            for i=first,last do fragment.groups[#fragment.groups+1]=groups[i] end
            line[#line+1]=fragment
            used=used+partwidth
            first=last+1
            if first<=#groups then pushline() end
        until first>#groups
    end
    pushline()
    if #lines>0 then pages[#pages+1]=lines end
    return pages, {margin=margin,gap=gap,lineheight=lineheight,top_space=top_space,voices=voices,rhythm_space=rhythm_space,staff_space=staff_space,has_score=has_score,has_tab=has_tab,max_fifths=max_fifths}
end
return M
