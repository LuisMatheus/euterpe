-- Standard notation for the framebuffer. All horizontal positions are shared
-- with the corresponding tablature groups.
local BB=require("ffi/blitbuffer")
local symbols=require("symbols")
local M={}
M.position=require("scorexml").position
local glyph={G="",F="",C="",sharp="",flat="",natural="",
    doubleSharp="",doubleFlat="",notehead="",half="",whole="",
    restWhole="",restHalf="",restQuarter="",restEighth="",
    rest16="",rest32="",rest64="",
    staccato="",staccatissimo="",accent="",tenuto="",
    marcato="",fermata="",trill="",mordent="",
    inverted_mordent="",turn="",upbow="",downbow="",harmonic="",segno="",coda=""}
local sharp_order={"F","C","G","D","A","E","B"}
local flat_order={"B","E","A","D","G","C","F"}
function M.draw(bb, groups, boundaries, opt)
    local f,gap,top=opt.font,opt.gap,opt.top
    local left,right=opt.left,opt.right
    local line_width=math.max(1,math.floor(f*.06))
    for i=0,4 do bb:paintRect(math.floor(left),math.floor(top+i*gap),math.floor(right-left),line_width,BB.COLOR_BLACK) end
    for _,b in ipairs(boundaries) do
        bb:paintRect(math.floor(b.x),math.floor(top),line_width,math.floor(4*gap),BB.COLOR_BLACK)
        local meta=opt.measures[b.measure] and opt.measures[b.measure].score_metadata
        local measure=opt.measures[b.measure]
        if b.side=="left" and b.first and measure and (b.measure==1 or measure.time_change)
            and measure.time_signature then
            local time=measure.time_signature
            local function digits(value)
                local result=""
                for c in tostring(value or ""):gmatch("%d") do
                    result=result..({"","","","","","","","","",""})[tonumber(c)+1]
                end
                return result
            end
            local tx=b.x+f*(.55+.35*(opt.max_fifths or 0))
            opt.music(digits(time.beats),gap*2.4,tx,top+gap*2,true)
            opt.music(digits(time.beat_type),gap*2.4,tx,top+gap*4,true)
        end
        for _,bar in ipairs(meta and meta.barlines or {}) do
            if bar.location==b.side and ((b.side=="left" and b.first) or (b.side=="right" and b.last)) then
                if bar.style=="light-light" or bar.style=="light-heavy" or bar.repeat_direction then
                    local offset=b.side=="right" and -gap*.25 or gap*.25
                    local thick=(bar.style=="light-heavy" or bar.repeat_direction) and line_width*3 or line_width
                    bb:paintRect(math.floor(b.x+offset),math.floor(top),thick,math.floor(4*gap),BB.COLOR_BLACK)
                end
                if bar.repeat_direction then
                    local dx=bar.repeat_direction=="backward" and -gap*.5 or gap*.5
                    for _,dy in ipairs({1.5,2.5}) do
                        bb:paintCircle(math.floor(b.x+dx),math.floor(top+dy*gap),math.max(1,math.floor(gap*.09)),BB.COLOR_BLACK)
                    end
                end
                if bar.ending then opt.text(bar.ending..".",f*.42,b.x+f*.2,top-f*1.8) end
            end
        end
    end
    local previous_measure
    local previous_clef
    local accidental_state={}
    local note_positions, beams={},{}
    local displayed_annotations={}
    local tuplets={}
    for _,point in ipairs(groups) do
        local m=opt.measures[point.measure]
        local metadata=m.score_metadata
        local fallback={sign="G",line=2,octave=0}
        local clef=metadata and metadata.clefs[opt.staff] or fallback
        if not clef or clef.sign=="TAB" then clef=fallback end
        if point.measure~=previous_measure then
            accidental_state={}
            previous_measure=point.measure
        end
        local key=metadata and (metadata.keys[opt.staff] or metadata.keys[0])
        local fifths=key and key.fifths or 0
        local default={}
        for i=1,math.min(math.abs(fifths),7) do default[(fifths>0 and sharp_order or flat_order)[i]]=fifths>0 and 1 or -1 end
        local groupvoices={}
        local groupclef=point.group.notes[1] and point.group.notes[1].clef or clef
        if not groupclef or groupclef.sign=="TAB" then groupclef=fallback end
        local clef_id=groupclef.sign..":"..(groupclef.line or 2)..":"..(groupclef.octave or 0)
        if previous_clef and clef_id~=previous_clef then
            opt.music(glyph[groupclef.sign] or glyph.G,gap*2.2,point.x-f*1.55,top+(5-(groupclef.line or 2))*gap)
        end
        previous_clef=clef_id
        for _,note in ipairs(point.group.notes) do
            local p=note.written_pitch
            if p then
                local activeclef=note.clef or clef
                if activeclef.sign=="TAB" then activeclef=fallback end
                if note.key then
                    fifths=note.key.fifths or 0
                    default={}
                    for i=1,math.min(math.abs(fifths),7) do default[(fifths>0 and sharp_order or flat_order)[i]]=fifths>0 and 1 or -1 end
                end
                local ny=M.position(p,activeclef,top,gap)
                note_positions[note]={x=point.x,y=ny}
                local ledger=top+4*gap+gap
                while ledger<=ny+gap*.12 do symbols.line(bb,point.x-f*.42,ledger,point.x+f*.42,ledger,line_width); ledger=ledger+gap end
                ledger=top-gap
                while ledger>=ny-gap*.12 do symbols.line(bb,point.x-f*.42,ledger,point.x+f*.42,ledger,line_width); ledger=ledger-gap end
                local key_id=p.step..p.octave
                local prior=accidental_state[key_id]
                if prior==nil then prior=default[p.step] or 0 end
                local alter=p.alter or 0
                if alter~=prior or p.accidental then
                    local name=alter==2 and "doubleSharp" or alter==-2 and "doubleFlat" or alter==1 and "sharp" or alter==-1 and "flat" or alter==0 and "natural"
                    if name then opt.music(glyph[name],gap*4,point.x-f*.85,ny,true) end
                    accidental_state[key_id]=alter
                end
                local kind=symbols.kind(note)
                local head=(kind=="whole" and glyph.whole) or (kind=="half" and glyph.half) or glyph.notehead
                opt.music(head,gap*4,point.x,ny,true)
                local voice=(note.staff_rhythm or note.rhythm).voice or "1"
                local groupvoice=groupvoices[voice]
                if not groupvoice then
                    groupvoice={min=ny,max=ny,note=note,kind=kind}
                    groupvoices[voice]=groupvoice
                else
                    groupvoice.min=math.min(groupvoice.min,ny)
                    groupvoice.max=math.max(groupvoice.max,ny)
                end
                local mark_glyph={staccato=glyph.staccato,staccatissimo=glyph.staccatissimo,
                    accent=glyph.accent,["strong-accent"]=glyph.marcato,tenuto=glyph.tenuto,fermata=glyph.fermata,
                    ["trill-mark"]=glyph.trill,mordent=glyph.mordent,["inverted-mordent"]=glyph.inverted_mordent,
                    turn=glyph.turn,["up-bow"]=glyph.upbow,["down-bow"]=glyph.downbow,harmonic=glyph.harmonic}
                for i,mark in ipairs(note.staff_marks or {}) do
                    local technical=mark=="up-bow" or mark=="down-bow" or mark=="harmonic"
                    if mark_glyph[mark] and (not technical or opt.show_technical) then
                        opt.music(mark_glyph[mark],gap*2.1,point.x,ny-gap*(1.1+1.15*(i-1)),true)
                    end
                end
                for i=1,((note.staff_rhythm or note.rhythm).dots or 0) do bb:paintCircle(math.floor(point.x+f*(.5+.15*i)),math.floor(ny-gap*.2),math.max(1,math.floor(f*.05)),BB.COLOR_BLACK) end
            end
        end
        for voice,v in pairs(groupvoices) do
            local rhythm=v.note.staff_rhythm or v.note.rhythm
            if v.kind~="whole" then
                local stem=rhythm.stem
                local up=stem=="up" or (stem~="down" and (v.min+v.max)/2>top+2*gap)
                local sx=point.x+(up and f*.3 or -f*.16)
                local sy=up and v.max or v.min
                local endy=up and (v.min-f*1.4) or (v.max+f*1.4)
                symbols.line(bb,sx,sy,sx,endy,math.max(1,f*.06))
                local flags=({eighth=1,["16th"]=2,["32nd"]=3,["64th"]=4})[v.kind] or 0
                if #rhythm.beams>0 then
                    for _,beam in ipairs(rhythm.beams) do
                        local key=voice..":"..beam.number
                        local by=endy+(up and 1 or -1)*(beam.number-1)*f*.18
                        if beam.value=="begin" then beams[key]={x=sx,y=by}
                        elseif beam.value=="continue" or beam.value=="end" then
                            if beams[key] then symbols.line(bb,beams[key].x,beams[key].y,sx,by,math.max(2,f*.13)) end
                            if beam.value=="end" then beams[key]=nil else beams[key]={x=sx,y=by} end
                        elseif beam.value=="forward hook" or beam.value=="backward hook" then
                            symbols.line(bb,sx,by,sx+(beam.value=="forward hook" and f*.35 or -f*.35),by,math.max(2,f*.13))
                        end
                    end
                else
                    for i=1,flags do
                        symbols.line(bb,sx,endy+(up and 1 or -1)*(i-1)*f*.18,sx+f*.35,endy+(up and 1 or -1)*(f*.35+(i-1)*f*.18),math.max(1,f*.07))
                    end
                end
            end
        end
        if metadata then
            for _,h in ipairs(metadata.harmony) do
                if h.root and h.time>=(point.start_time or 0) and point.group.time>=h.time and not displayed_annotations[h] then
                    local accidental=({[-1]="♭",[1]="♯"})[h.alter] or ""
                    local bass=h.bass and ("/"..h.bass..(({[-1]="♭",[1]="♯"})[h.bass_alter] or "")) or ""
                    opt.text(h.root..accidental..(h.kind or "")..bass,f*.55,point.x,top-f*2.2)
                    displayed_annotations[h]=true
                end
            end
            for _,d in ipairs(metadata.directions) do
                if d.time>=(point.start_time or 0) and point.group.time>=d.time and not displayed_annotations[d] then
                    if d.tempo then opt.text("♩ = "..d.tempo,f*.5,point.x,top-f*3.1) end
                    if d.rehearsal then opt.text(d.rehearsal,f*.6,point.x,top-f*3.8) end
                    if d.words then opt.text(d.words,f*.45,point.x,top-f*2.65) end
                    if d.dynamic then opt.text(d.dynamic,f*.52,point.x,top+gap*4+f*.6) end
                    if d.symbol and glyph[d.symbol] then opt.music(glyph[d.symbol],gap*2,point.x,top-f*.9,true) end
                    displayed_annotations[d]=true
                end
            end
        end
        local tuplet_entry=point.group.notes[1] or point.group.rests[1]
        if tuplet_entry and tuplet_entry.rhythm.actual and tuplet_entry.rhythm.normal then
            local voice=tuplet_entry.rhythm.voice
            local t=tuplets[voice]
            if not t or t.actual~=tuplet_entry.rhythm.actual or t.count>=t.actual then
                t={actual=tuplet_entry.rhythm.actual,count=0}
                opt.text(tostring(t.actual),f*.45,point.x,top-f*.9)
            end
            t.count=t.count+1
            tuplets[voice]=t
        end
        for _,rest in ipairs(point.group.rests) do
            local kind=symbols.kind(rest)
            local rests={whole=glyph.restWhole,half=glyph.restHalf,quarter=glyph.restQuarter,
                eighth=glyph.restEighth,["16th"]=glyph.rest16,["32nd"]=glyph.rest32,["64th"]=glyph.rest64}
            if rests[kind] then
                opt.music(rests[kind],gap*4,point.x,top+gap*2,true)
                for i=1,(rest.rhythm.dots or 0) do
                    bb:paintCircle(math.floor(point.x+f*(.45+.15*i)),math.floor(top+gap*1.8),math.max(1,math.floor(f*.05)),BB.COLOR_BLACK)
                end
            end
        end
    end
    for _,span in ipairs(opt.spans or {}) do
        if span.kind=="tied" or span.kind=="slur" then
            local a,b=note_positions[span.from],note_positions[span.to]
            local first,last=groups[1],groups[#groups]
            if first and last and span.from._order<=last.order and span.to._order>=first.order and (a or b) then
                local sx=a and a.x+f*.2 or left
                local ex=b and b.x-f*.2 or right
                local sy=math.min(a and a.y or b.y,b and b.y or a.y)-f*.25
                if ex>sx then symbols.arc(bb,sx,ex,sy,f*.35) end
            end
        end
    end
    local first,last=groups[1],groups[#groups]
    if first and last then
        for _,span in ipairs(opt.wedge_spans or {}) do
            if span.start<=last.order and span.finish>=first.order then
                local sx,ex=left,right
                for _,point in ipairs(groups) do if point.order>=span.start then sx=point.x; break end end
                for _,point in ipairs(groups) do if point.order>=span.finish then ex=point.x; break end end
                if sx==first.x or sx==left then sx=sx+f*.85 end
                local y=top+gap*4+f*.75
                local start_width=span.kind=="crescendo" and 0 or f*.3
                local end_width=span.kind=="crescendo" and f*.3 or 0
                symbols.line(bb,sx,y-start_width,ex,y-end_width,line_width)
                symbols.line(bb,sx,y+start_width,ex,y+end_width,line_width)
            end
        end
        for _,span in ipairs(opt.octave_spans or {}) do
            if span.start<=last.order and span.finish>=first.order then
                local sx,ex=left,right
                for _,point in ipairs(groups) do
                    if point.order>=span.start then sx=math.max(left,point.x); break end
                end
                for _,point in ipairs(groups) do
                    if point.order>=span.finish then ex=point.x; break end
                end
                local y=span.kind=="down" and top-f*1.4 or top+gap*4+f*1.4
                local label=span.kind=="down" and (span.size==15 and "15ma" or "8va") or (span.size==15 and "15mb" or "8vb")
                opt.text(label,f*.42,sx,y-f*.5)
                local dash=sx+f*.9
                while dash<ex do
                    symbols.line(bb,dash,y,math.min(dash+f*.2,ex),y,line_width)
                    dash=dash+f*.4
                end
                if span.finish<=last.order then symbols.line(bb,ex,y,ex,y+f*.2,line_width) end
            end
        end
    end
    local first=groups[1]
    local clef=first and opt.measures[first.measure].score_metadata
    clef=(first and first.group.notes[1] and first.group.notes[1].clef) or (clef and clef.clefs[opt.staff]) or nil
    if not clef or clef.sign=="TAB" then clef={sign="G",line=2} end
    local clefglyph=glyph[clef.sign] or glyph.G
    local meta=first and opt.measures[first.measure].score_metadata
    local key=(first and first.group.notes[1] and first.group.notes[1].key) or (meta and (meta.keys[opt.staff] or meta.keys[0]))
    local nkey=key and math.min(math.abs(key.fifths or 0),7) or 0
    opt.music(clefglyph,gap*4,left-f*1.8,top+(5-(clef.line or 2))*gap)
    if clef.octave and clef.octave~=0 then
        opt.text(tostring(math.abs(clef.octave)*7+1),f*.35,left-f*1.5,
            clef.octave<0 and top+4.4*gap or top-gap)
    end
    if key and key.fifths~=0 then
        local order=key.fifths>0 and sharp_order or flat_order
        local sign=key.fifths>0 and glyph.sharp or glyph.flat
        local signx=left+f*.35
        for i=1,math.min(math.abs(key.fifths),7) do
            local p={step=order[i],octave=4}
            local ny=M.position(p,clef,top,gap)
            while ny>top+2.5*gap do ny=ny-3.5*gap end
            while ny<top-.5*gap do ny=ny+3.5*gap end
            opt.music(sign,gap*3,signx+(i-1)*f*.35,ny,true)
        end
    end
end
return M
