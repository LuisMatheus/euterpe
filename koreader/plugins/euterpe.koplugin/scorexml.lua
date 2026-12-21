-- Read standard notation alongside the tablature parser.
-- The caller passes the already parsed MusicXML tree.
local M={}
local steps={C=0,D=1,E=2,F=3,G=4,A=5,B=6}
local function index(p) return p.octave*7+steps[p.step] end
local function baseline(clef)
    if clef.sign=="F" then return 3*7+3 end
    if clef.sign=="C" then return 4*7 end
    return 4*7+4
end
function M.position(p,clef,top,gap)
    clef=clef or {sign="G",line=2}
    local line=clef.line or 2
    local ref=baseline(clef)+(clef.octave or 0)*7
    local diatonic=index(p)-ref
    return top+(5-line)*gap-diatonic*gap/2
end
local function all(node,name)
    local out={}
    for _,v in ipairs(node and node.children or {}) do
        if v.name==name then out[#out+1]=v end
    end
    return out
end
local function one(node,name) return all(node,name)[1] end
local function val(node,name)
    local c=one(node,name)
    return c and (c.text or ""):match("^%s*(.-)%s*$")
end
local function num(node,name,default) return tonumber(val(node,name)) or default end
function M.read_lyrics(note)
    local result={}
    for _,lyric in ipairs(all(note,"lyric")) do
        local pieces={}
        for _,node in ipairs(lyric.children) do
            if node.name=="text" or node.name=="elision" then pieces[#pieces+1]=(node.text or "") end
        end
        local label=table.concat(pieces):match("^%s*(.-)%s*$")
        if label~="" then
            result[#result+1]={verse=lyric.attr.number or "1",text=label,syllabic=val(lyric,"syllabic") or "single"}
        end
    end
    return result
end
local function copy(t) local x={} for k,v in pairs(t) do x[k]=v end return x end
local function pitch(note)
    local p=one(note,"pitch")
    if not p then return nil end
    local step,octave=val(p,"step"),num(p,"octave")
    if not step or not step:match("^[A-G]$") or not octave or octave%1~=0 or octave<0 or octave>9 then return nil end
    return {step=step,octave=octave,alter=num(p,"alter",0),accidental=val(note,"accidental")}
end
-- Give successive grace notes separate positions at the same musical time.
-- Grace chord members share a position, as do grace voices in parallel.
function M.grace_slot(slots, staff, rhythm, time, chord)
    if not rhythm.grace then return nil end
    local key=staff..":"..rhythm.voice
    local s=slots[key]
    if not s or s.time~=time then
        s={time=time,count=0}
        slots[key]=s
    end
    if not chord or s.count==0 then s.count=s.count+1 end
    return s.count
end
M.slide_shapes={scoop=true,plop=true,doit=true,falloff=true}
local function rhythm(note)
    local beams={}
    for _,b in ipairs(all(note,"beam")) do
        beams[#beams+1]={number=tonumber(b.attr.number) or 1,value=(b.text or ""):match("^%s*(.-)%s*$")}
    end
    local tm=one(note,"time-modification")
    local grace=one(note,"grace")
    return {type=val(note,"type"),dots=#all(note,"dot"),beams=beams,
        actual=num(tm,"actual-notes"),normal=num(tm,"normal-notes"),
        voice=val(note,"voice") or "1",grace=grace~=nil,grace_slash=grace and grace.attr.slash=="yes",stem=val(note,"stem")}
end
local pitchclass={C=0,D=2,E=4,F=5,G=7,A=9,B=11}
local names={{"C",0},{"C",1},{"D",0},{"D",1},{"E",0},{"F",0},{"F",1},{"G",0},{"G",1},{"A",0},{"A",1},{"B",0}}
local function midipitch(midi)
    local spelling=names[midi%12+1]
    return {step=spelling[1],alter=spelling[2],octave=math.floor(midi/12)-1}
end
local standard_strings={"e","B","G","D","A","E"}
local tuning_accidental={[-2]="𝄫",[-1]="♭",[0]="",[1]="♯",[2]="𝄪"}

function M.string_name(tuning, string_number)
    local pitch=tuning and tuning.spellings[string_number]
    if not pitch then
        local defaults = { [4]={"G","D","A","E"}, [5]={"G","D","A","E","B"}, [6]=standard_strings }
        return (defaults[tuning and tuning.count or 6] or standard_strings)[string_number] or "?"
    end
    if string_number==1 and pitch.step=="E" and pitch.alter==0 then return "e" end
    return pitch.step..(tuning_accidental[pitch.alter] or string.format("(%+g)",pitch.alter))
end

local function tuning_data(details,prior)
    local count=num(details,"staff-lines",prior and prior.count or 6)
    local defaults={ [4]={43,38,33,28}, [5]={43,38,33,28,23}, [6]={64,59,55,50,45,40} }
    local t=copy(prior and prior.count==count and prior or defaults[count] or defaults[6])
    t.count=count; t.capo=t.capo or 0
    t.spellings=copy(t.spellings or {})
    local capo=num(details,"capo")
    if capo then t.capo=capo end
    for _,n in ipairs(all(details,"staff-tuning")) do
        local line=tonumber(n.attr.line)
        local step=val(n,"tuning-step")
        local octave=num(n,"tuning-octave")
        if line and line%1==0 and line>=1 and line<=count and pitchclass[step] and octave then
            local alter=num(n,"tuning-alter",0)
            t[count+1-line]=(octave+1)*12+pitchclass[step]+alter
            t.spellings[count+1-line]={step=step,alter=alter}
        end
    end
    return t
end
function M.read(doc)
    local parts={}
    for _,part in ipairs(all(doc,"part")) do
        local result={id=part.attr.id,measures={},staves={},order={}}
        local divisions=1
        local clefs,keys,tunings,transpose={},{},{},{}
        local current_time
        local octave_shift = {}
        local function mark(staff)
            if not result.staves[staff] then result.staves[staff]=true; result.order[#result.order+1]=staff end
        end
        for index,measure in ipairs(all(part,"measure")) do
            local m={number=measure.attr.number or tostring(index),events={},rests={},changes={},directions={},harmony={},duration=0}
            local cursor,previous=0,0
            local grace_slots={}
            m.initial_clefs, m.initial_keys=copy(clefs),copy(keys)
            for _,item in ipairs(measure.children) do
                if item.name=="attributes" then
                    divisions=num(item,"divisions",divisions)
                    if divisions<=0 then error("Divisões musicais inválidas.") end
                    local tm=one(item,"time")
                    if tm then
                        local next_time={beats=val(tm,"beats"),beat_type=val(tm,"beat-type")}
                        m.time_change=not current_time or current_time.beats~=next_time.beats or current_time.beat_type~=next_time.beat_type
                        current_time=next_time
                    end
                    for _,c in ipairs(all(item,"clef")) do
                        local staff=tonumber(c.attr.number) or 1
                        local sign=val(c,"sign")
                        clefs[staff]={sign=sign,line=num(c,"line",sign=="G" and 2 or sign=="F" and 4 or 3),octave=num(c,"clef-octave-change",0)}
                        m.changes[#m.changes+1]={time=cursor,staff=staff,clef=clefs[staff]}
                    end
                    for _,k in ipairs(all(item,"key")) do
                        local staff=tonumber(k.attr.number) or 0
                        keys[staff]={fifths=num(k,"fifths",0),mode=val(k,"mode")}
                        m.changes[#m.changes+1]={time=cursor,staff=staff,key=keys[staff]}
                    end
                    for _,d in ipairs(all(item,"staff-details")) do
                        local staff=tonumber(d.attr.number) or 1
                        tunings[staff]=tuning_data(d,tunings[staff])
                    end
                    for _,t in ipairs(all(item,"transpose")) do
                        transpose[tonumber(t.attr.number) or 0]={diatonic=num(t,"diatonic",0),chromatic=num(t,"chromatic",0),octave=num(t,"octave-change",0)}
                    end
                elseif item.name=="backup" then cursor=cursor-num(item,"duration",0)/divisions
                elseif item.name=="forward" then cursor=cursor+num(item,"duration",0)/divisions
                elseif item.name=="note" then
                    local start=one(item,"chord") and previous or cursor
                    local duration=num(item,"duration",0)/divisions
                    if not one(item,"chord") then previous=start; cursor=cursor+duration end
                    m.duration=math.max(m.duration,start+duration,cursor)
                    local staff=num(item,"staff",1)
                    local p=pitch(item)
                    local links, marks, slides, bends={}, {}, {}, {}
                    local tremolo
                    local notations=one(item,"notations")
                    for _,n in ipairs(notations and notations.children or {}) do
                        if n.name=="tied" or n.name=="slur" or n.name=="slide" or n.name=="glissando" then
                            links[#links+1]={kind=n.name,type=n.attr.type,number=n.attr.number or "1"}
                        elseif n.name=="fermata" then marks[#marks+1]="fermata"
                        elseif n.name=="articulations" or n.name=="ornaments" or n.name=="technical" then
                            for _,mark in ipairs(n.children) do
                                if mark.name=="bend" then
                                    bends[#bends+1]={alter=num(mark,"bend-alter",0),release=one(mark,"release")~=nil,
                                        pre_bend=one(mark,"pre-bend")~=nil}
                                elseif mark.name=="wavy-line" then
                                    links[#links+1]={kind="wavy-line",type=mark.attr.type,number=mark.attr.number or "1"}
                                elseif M.slide_shapes[mark.name] then slides[#slides+1]=mark.name
                                elseif mark.name=="tremolo" and (not mark.attr.type or mark.attr.type=="single") then
                                    tremolo=math.min(8,math.max(0,tonumber(mark.text) or 0))
                                elseif mark.name=="staccato" or mark.name=="staccatissimo" or mark.name=="accent" or mark.name=="strong-accent" or mark.name=="tenuto" or mark.name=="trill-mark" or mark.name=="mordent" or mark.name=="inverted-mordent" or mark.name=="turn" or mark.name=="up-bow" or mark.name=="down-bow" or mark.name=="harmonic" then
                                    marks[#marks+1]=mark.name
                                end
                            end
                        end
                    end
                    if not one(notations,"tied") then
                        for _,tie in ipairs(all(item,"tie")) do links[#links+1]={kind="tied",type=tie.attr.type} end
                    end
                    local notehead=one(item,"notehead")
                    local entry={time=start,duration=duration,staff=staff,pitch=p,rhythm=rhythm(item),lyrics=M.read_lyrics(item),
                        slides=slides,tremolo=tremolo,notehead=val(item,"notehead"),
                        parenthesized=notehead and notehead.attr.parentheses=="yes",
                        techniques={marks={},links=links,bends=bends},staff_marks=marks,clef=clefs[staff],key=keys[staff] or keys[0],transpose=transpose[staff] or transpose[0],
                        octave_shift=octave_shift[staff] or 0}
                    entry.grace_index=M.grace_slot(grace_slots,staff,entry.rhythm,start,one(item,"chord"))
                    if p then mark(staff); m.events[#m.events+1]=entry
                    elseif one(item,"rest") then
                        entry.whole_measure=one(item,"rest").attr.measure=="yes"
                        m.rests[#m.rests+1]=entry
                    end
                elseif item.name=="direction" then
                    local d={time=cursor+num(item,"offset",0)/divisions,staff=num(item,"staff",1),dashes={},words_list={}}
                    local sound=one(item,"sound")
                    d.tempo=sound and tonumber(sound.attr.tempo)
                    if sound and (sound.attr.dacapo or sound.attr.dalsegno or sound.attr.tocoda or sound.attr.fine) then m.unsupported_jump=true end
                    for _,kind in ipairs(all(item,"direction-type")) do
                        local metro=one(kind,"metronome")
                        if metro then d.beat_unit=val(metro,"beat-unit"); d.beat_dots=#all(metro,"beat-unit-dot"); d.tempo=num(metro,"per-minute",d.tempo) end
                        local shift=one(kind,"octave-shift")
                        if shift then
                            d.octave_shift={type=shift.attr.type,size=tonumber(shift.attr.size) or 8,number=shift.attr.number or "1"}
                            local octaves=math.floor((d.octave_shift.size-1)/7)
                            if d.octave_shift.type=="down" then octave_shift[d.staff]=octaves
                            elseif d.octave_shift.type=="up" then octave_shift[d.staff]=-octaves
                            elseif d.octave_shift.type=="stop" then octave_shift[d.staff]=0 end
                        end
                        local wedge=one(kind,"wedge")
                        if wedge then d.wedge={type=wedge.attr.type,number=wedge.attr.number or "1"} end
                        if one(kind,"segno") then d.symbol="segno" end
                        if one(kind,"coda") then d.symbol="coda" end
                        local dynamics=one(kind,"dynamics")
                        if dynamics and dynamics.children[1] then d.dynamic=dynamics.children[1].name end
                        local rehearsal=one(kind,"rehearsal")
                        if rehearsal then d.rehearsal=rehearsal.text end
                        for _,word in ipairs(all(kind,"words")) do
                            local label=(word.text or ""):match("^%s*(.-)%s*$")
                            d.words_list[#d.words_list+1]=label
                            d.words=label
                        end
                        for _,dash in ipairs(all(kind,"dashes")) do
                            d.dashes[#d.dashes+1]={type=dash.attr.type,number=dash.attr.number or "1"}
                        end
                    end
                    m.directions[#m.directions+1]=d
                elseif item.name=="sound" then
                    local tempo=tonumber(item.attr.tempo)
                    if item.attr.dacapo or item.attr.dalsegno or item.attr.tocoda or item.attr.fine then m.unsupported_jump=true end
                    if tempo and tempo>0 then m.directions[#m.directions+1]={time=cursor,staff=1,dashes={},words_list={},tempo=tempo} end
                elseif item.name=="barline" then
                    m.barlines=m.barlines or {}
                    local repeat_sign=one(item,"repeat")
                    m.barlines[#m.barlines+1]={location=item.attr.location or "right",
                        style=val(item,"bar-style"),repeat_direction=repeat_sign and repeat_sign.attr.direction,
                        ending=one(item,"ending") and one(item,"ending").attr.number,
                        ending_type=one(item,"ending") and one(item,"ending").attr.type,
                        repeat_times=repeat_sign and tonumber(repeat_sign.attr.times)}
                elseif item.name=="harmony" then
                    local root=one(item,"root")
                    local bass=one(item,"bass")
                    local kind=one(item,"kind")
                    local chord_kind=val(item,"kind")
                    local chord_suffixes={power="5",major="",minor="m",dominant="7",
                        ["major-seventh"]="maj7",["minor-seventh"]="m7",diminished="dim",augmented="aug",
                        ["suspended-second"]="sus2",["suspended-fourth"]="sus4"}
                    local diagram=one(item,"frame")
                    local frame
                    if diagram then
                        frame={strings=num(diagram,"frame-strings",6),frets=num(diagram,"frame-frets",4),first_fret=num(diagram,"first-fret",1),notes={}}
                        for _,n in ipairs(all(diagram,"frame-note")) do
                            local barre=one(n,"barre")
                            frame.notes[#frame.notes+1]={string=num(n,"string"),fret=num(n,"fret"),fingering=val(n,"fingering"),barre=barre and barre.attr.type}
                        end
                    end
                    m.harmony[#m.harmony+1]={time=cursor+num(item,"offset",0)/divisions,staff=num(item,"staff",1),
                        root=val(root,"root-step"),alter=num(root,"root-alter",0),
                        kind=kind and (kind.attr.text or chord_suffixes[chord_kind] or chord_kind) or "",
                        bass=val(bass,"bass-step"),bass_alter=num(bass,"bass-alter",0),frame=frame}
                end
            end
            if #m.events==0 and #m.rests==1 and m.rests[1].whole_measure and m.rests[1].time>0 then
                m.rests[1].time=0
                m.duration=m.rests[1].duration
            end
            m.clefs,m.keys,m.tunings,m.transpose=copy(clefs),copy(keys),copy(tunings),copy(transpose)
            m.time_signature=current_time
            result.measures[#result.measures+1]=m
        end
        parts[#parts+1]=result
    end
    return parts
end
-- The pitch of a TAB note is normally concert pitch. Guitar notation uses
-- treble written an octave higher unless an explicit staff says otherwise.
function M.tab_written_pitch(note, measure, staff)
    local p=note.pitch
    if not p and note.fret and note.string then
        local tune=measure.tunings[staff] or {[1]=64,[2]=59,[3]=55,[4]=50,[5]=45,[6]=40,capo=0}
        if tune[note.string] then p=midipitch(tune[note.string]+(tune.capo or 0)+note.fret) end
    end
    if not p then return nil end
    p=copy(p)
    local trans=measure.transpose[staff] or measure.transpose[0]
    p.octave=p.octave+(trans and 0 or 1)
    return p
end
local function midi(p,transpose)
    if not p then return nil end
    local t=transpose or {}
    return (p.octave+1)*12+pitchclass[p.step]+(p.alter or 0)+(t.chromatic or 0)+(t.octave or 0)*12
end

-- Pair only if every note in every measure is an unambiguous match in
-- onset, duration, voice and sounding pitch. Never guess between candidates.
function M.match_tab(tab,parts)
    local candidates, same_part={}, {}
    for _,part in ipairs(parts) do
        for _,staff in ipairs(part.order) do
            local compatible=#part.measures==#tab.measures
            local mapping={}
            if compatible then
                for mi,tm in ipairs(tab.measures) do
                    local sm=part.measures[mi]
                    local eligible={}
                    for _,note in ipairs(sm.events) do
                        if note.staff==staff and (not note.clef or note.clef.sign~="TAB") then eligible[#eligible+1]=note end
                    end
                    if #eligible~=#tm.events or sm.number~=tm.number then compatible=false; break end
                    local used={}
                    for _,tn in ipairs(tm.events) do
                        local candidates_for_note={}
                        local tp=midi(tn.pitch)
                        if not tp and tn.written_pitch then tp=midi(tn.written_pitch)-12 end
                        for i,sn in ipairs(eligible) do
                            if not used[i] and tn.time==sn.time and tn.duration==sn.duration
                                and tn.rhythm.voice==sn.rhythm.voice and tn.grace_index==sn.grace_index
                                and tp==midi(sn.pitch,sn.transpose) then
                                candidates_for_note[#candidates_for_note+1]=i
                            end
                        end
                        if #candidates_for_note~=1 then compatible=false; break end
                        local n=candidates_for_note[1]; used[n]=true
                        mapping[tn]=eligible[n]
                    end
                    if not compatible then break end
                end
            end
            if compatible and next(mapping) then
                local entry={part=part,staff=staff,mapping=mapping}
                candidates[#candidates+1]=entry
                if part.id==tab.part_id then same_part[#same_part+1]=entry end
            end
        end
    end
    if #same_part>0 then candidates=same_part end
    if #candidates~=1 then return end
    local selected=candidates[1]
    tab.score_staff=selected.staff
    for mi,m in ipairs(tab.measures) do
        m.score_metadata=selected.part.measures[mi]
        for _,note in ipairs(m.events) do
            local match=selected.mapping[note]
            if #note.lyrics==0 then note.lyrics=match.lyrics end
            note.written_pitch=copy(match.pitch)
            note.written_pitch.octave=note.written_pitch.octave-(match.octave_shift or 0)
            note.clef,note.key=match.clef,match.key
            note.staff_rhythm=match.rhythm
            note.staff_links=match.techniques.links
            note.staff_marks=match.staff_marks
            note.slides=match.slides and #match.slides>0 and match.slides or note.slides
            note.tremolo=match.tremolo or note.tremolo
            note.notehead=match.notehead or note.notehead
        end
    end
end
return M
