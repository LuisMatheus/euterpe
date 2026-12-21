-- Arrange whole bars when possible. Split only between simultaneous-note groups.
local notation=require("notation")
local rhythm=require("rhythm")
local chords=require("chords")
local scorexml=require("scorexml")
local staff_position=scorexml.position
local M = {}
function M.paginate(score, width, height, font, show_rhythm, mode, measure_annotation, options)
    options=options or {}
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
    -- Reserve space above the notation for playback and A/B markers.
    local top_space=font*(options.chords==false and 3.7 or 4.8)+staff_space
    local rhythm_space=show_rhythm~=false and math.max(1,#voices)*font*1.7 or 0
    local ring_space=has_tab and #(score.ring_spans or {})>0 and font*.65 or 0
    local string_count=score.string_count or 6
    local lineheight = (has_tab and gap*(string_count-1) or 0) + top_space + rhythm_space + ring_space + font
    local pages, lines, line, used, page_height = {}, {}, {}, 0, 0
    local tempos, previous_tempo={},nil
    local beats={whole="𝅝",half="𝅗𝅥",quarter="♩",eighth="♪",["16th"]="𝅘𝅥𝅯",["32nd"]="𝅘𝅥𝅰"}
    local lengths={whole=4,half=2,quarter=1,eighth=.5,["16th"]=.25,["32nd"]=.125}
    for mi,m in ipairs(score.measures) do
        local bytime={}
        for _,metadata in ipairs({m.score_metadata or {},m.tab_metadata or {}}) do
            for _,d in ipairs(metadata.directions or {}) do
                if d.tempo and d.tempo>0 and (not bytime[d.time] or (d.beat_unit and not bytime[d.time].beat_unit)) then bytime[d.time]=d end
            end
        end
        local times={}
        for t in pairs(bytime) do times[#times+1]=t end
        table.sort(times)
        tempos[mi]={}
        for _,t in ipairs(times) do
            local d=bytime[t]
            local dots=d.beat_dots or 0
            local quarter=d.tempo*(lengths[d.beat_unit or 'quarter'] or 1)*(2-1/(2^dots))
            if previous_tempo~=quarter then
                tempos[mi][#tempos[mi]+1]={time=t,label=(beats[d.beat_unit] or "♩")..string.rep(".",dots).." = "..d.tempo}
                previous_tempo=quarter
            end
        end
    end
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
        local previous_chord={}
        for _,fragment in ipairs(line) do for _,group in ipairs(fragment.groups) do
            for _,chord in ipairs(group.chords or {}) do
                local voice=chord.voice or '1'
                chord.hidden_label=chord.unknown or (not chord.declared and previous_chord[voice]==chord.label)
                previous_chord[voice]=chord.label
            end
        end end
        line.annotations={}
        local annotation_height=0
        local seen={}
        local total_width=0
        for _,fragment in ipairs(line) do total_width=total_width+fragment.width end
        local scale=math.min(1.5,available/math.max(1,total_width))
        local offset=0
        local function add_annotation(fragment, time, label)
            if not label or label=="" or time<fragment.start_time or (time>=fragment.end_time and not (fragment.last and time==fragment.end_time)) then return end
            local key=fragment.measure..":"..time..":"..label
            if seen[key] then return end
            seen[key]=true
            local text=label
            local relative=fragment.end_time>fragment.start_time and math.max(0,math.min(1,(time-fragment.start_time)/(fragment.end_time-fragment.start_time))) or 0
            local x=math.min(math.max(0,available-font*8),offset+fragment.width*scale*relative)
            local width=available-x
            local h=measure_annotation and measure_annotation(text,width,font*.48) or font*.8*math.max(1,math.ceil(#text*font*.3/width))
            line.annotations[#line.annotations+1]={text=text,height=h,x=x,width=width}
            annotation_height=annotation_height+h+font*.12
        end
        for _,fragment in ipairs(line) do
            local m=score.measures[fragment.measure]
            for _,tempo in ipairs(tempos[fragment.measure]) do add_annotation(fragment,tempo.time,tempo.label) end
            local sources={}
            if m.score_metadata then sources[#sources+1]=m.score_metadata end
            if m.tab_metadata and m.tab_metadata~=m.score_metadata then sources[#sources+1]=m.tab_metadata end
            for _,metadata in ipairs(sources) do
            for _,d in ipairs(metadata.directions or {}) do
                add_annotation(fragment,d.time,d.rehearsal)
                for _,word in ipairs(d.words_list or {}) do
                    local lower=word:lower():gsub("[%s%.]","")
                    if lower~="pm" and lower~="palmmute" and lower~="palmmuted" and lower~="letring" and lower~="lv" and lower~="ord" and lower~="nat" and lower~="open" then
                        add_annotation(fragment,d.time,word)
                    end
                end
            end
            end
            offset=offset+fragment.width*scale
        end
        local chord_rows=0
        if options.chords~=false then
            for _,fragment in ipairs(line) do for _,group in ipairs(fragment.groups) do
                local count=0
                for _,chord in ipairs(group.chords or {}) do if not chord.hidden_label then count=count+1 end end
                chord_rows=math.max(chord_rows,count)
            end end
        end
        annotation_height=annotation_height+math.max(0,chord_rows-1)*font*.85
        local verse_set={}
        if has_tab or has_score then
            for _,fragment in ipairs(line) do for _,group in ipairs(fragment.groups) do
                for _,note in ipairs(group.notes) do for _,lyric in ipairs(note.lyrics or {}) do verse_set[lyric.verse]=true end end
                for _,lyric in ipairs(group.vocal_lyrics or {}) do verse_set[lyric.verse]=true end
            end end
        end
        line.lyric_verses={}
        for verse in pairs(verse_set) do line.lyric_verses[#line.lyric_verses+1]=verse end
        table.sort(line.lyric_verses,function(a,b)
            local na,nb=tonumber(a),tonumber(b)
            if na and nb and na~=nb then return na<nb end
            return a<b
        end)
        local lyric_height=#line.lyric_verses*font*.9
        local row_height=lineheight+upper+lower+annotation_height+lyric_height+font*((options.spacing or 100)-100)/100
        local usable=height-font*(has_score and 8.7 or 10)-(options.top or 0)-(options.bottom or 0)
        if #lines>0 and page_height+row_height>usable then
            pages[#pages+1]=lines
            lines,page_height={},0
        end
        line.y_offset=upper+lower+annotation_height
        line.row_height=row_height
        line.y=page_height+line.y_offset
        line.staff_lower=lower
        line.staff_upper=upper
        line.annotation_height=annotation_height
        lines[#lines+1]=line
        page_height=page_height+row_height
        line,used={},0
    end
    local previous_tuning
    for mi, m in ipairs(score.measures) do
        rhythm.infer(m)
        if has_tab then
            local strings={}
            for string_number=1,string_count do strings[string_number]=scorexml.string_name(m.tab_tuning,string_number) end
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
        if has_tab and options.lyrics~=false then
            for _,entry in ipairs(m.vocal_lyrics or {}) do
                local group=bytime[entry.time]
                if not group then group={time=entry.time,notes={},rests={}}; bytime[entry.time]=group; groups[#groups+1]=group end
                local exists=false
                for _,note in ipairs(group.notes) do for _,lyric in ipairs(note.lyrics or {}) do
                    if lyric.verse==entry.lyric.verse then exists=true end
                end end
                group.vocal_lyrics=group.vocal_lyrics or {}
                for _,lyric in ipairs(group.vocal_lyrics) do if lyric.verse==entry.lyric.verse then exists=true end end
                if not exists then group.vocal_lyrics[#group.vocal_lyrics+1]=entry.lyric end
            end
        end
        do
            local sources={}
            if m.tab_metadata then sources[#sources+1]=m.tab_metadata end
            if m.score_metadata and m.score_metadata~=m.tab_metadata then sources[#sources+1]=m.score_metadata end
            local seen={}
            for _,metadata in ipairs(sources) do for _,h in ipairs(metadata.harmony or {}) do
                local label=chords.label(h)
                local key=tostring(h.time)..':'..tostring(label)
                if label and not seen[key] then
                    seen[key]=true
                    local group=bytime[h.time]
                    if not group then group={time=h.time,notes={},rests={}};bytime[h.time]=group;groups[#groups+1]=group end
                    group.chords=group.chords or {}
                    group.chords[#group.chords+1]={label=label,frame=h.frame,declared=true}
                end
            end end
            if score.is_tab then
                for _,group in ipairs(groups) do
                    if not group.chords then group.chords=chords.name(group.notes,m.tab_tuning,score.string_count) end
                end
            end
        end
        table.sort(groups, function(a,b) return a.time<b.time end)
        for _,group in ipairs(groups) do
            local count=#notation.collect_bends(group.notes)
            local chord_label=(#group.notes>1 and count>0) and .4 or 0
            group.grace_width=font*1.8*#(group.graces or {})
            local extra=0
            for _,note in ipairs(group.notes) do
                if note.parenthesized or note.tie_continuation then extra=font*.45; break end
            end
            group.advance=font*((has_score and 1.65 or 2.25)+math.max(0,count-1)*.95+chord_label)+extra+group.grace_width
            if options.chords~=false then for _,chord in ipairs(group.chords or {}) do if not chord.unknown then group.advance=math.max(group.advance,font*(#chord.label*.4+1)) end end end
            if has_tab or has_score then
                for _,lyric in ipairs(group.vocal_lyrics or {}) do group.advance=math.max(group.advance,font*(.36*#lyric.text+1.1)+group.grace_width) end
                for _,note in ipairs(group.notes) do for _,lyric in ipairs(note.lyrics or {}) do
                    group.advance=math.max(group.advance,font*(.36*#lyric.text+1.1)+group.grace_width)
                end end
            end
        end
        local first=1
        repeat
            local last=first-1
            local show_tab_time=has_tab and first==1 and (mi==1 or m.time_change) and m.time_signature and m.time_signature.beats and m.time_signature.beat_type
            local meter_width=show_tab_time and font*(1.1+math.max(#m.time_signature.beats,#m.time_signature.beat_type)*.8) or 0
            local partwidth=font*(has_score and (4.1+.15*max_fifths) or 3)+meter_width
            while last<#groups and partwidth+groups[last+1].advance<=available do
                partwidth=partwidth+groups[last+1].advance
                last=last+1
            end
            if last<first and #groups>0 then last=first; partwidth=available end
            if used+partwidth>available then pushline() end
            local fragment={measure=mi, number=m.number, groups={}, width=partwidth, duration=m.duration,
                first=first==1, last=last==#groups, show_tab_time=not not show_tab_time,meter_width=meter_width,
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
    return pages, {margin=margin,gap=gap,lineheight=lineheight,top_space=top_space,voices=voices,rhythm_space=rhythm_space,ring_space=ring_space,staff_space=staff_space,has_score=has_score,has_tab=has_tab,max_fifths=max_fifths}
end
function M.continuous(pages,usable_height)
    local lines,windows={},{}
    for _,page in ipairs(pages) do for _,line in ipairs(page) do lines[#lines+1]=line end end
    for first=1,#lines do
        local window,used={},0
        for index=first,#lines do
            local original=lines[index]
            if #window>0 and used+original.row_height>usable_height then break end
            local line={}
            for key,value in pairs(original) do line[key]=value end
            line.y=used+original.y_offset
            window[#window+1]=line
            used=used+original.row_height
        end
        windows[#windows+1]=window
    end
    return windows
end
return M
