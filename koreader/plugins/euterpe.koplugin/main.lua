local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local Menu = require("ui/widget/menu")
local TouchMenu = require("ui/widget/touchmenu")
local CenterContainer = require("ui/widget/container/centercontainer")
local InfoMessage = require("ui/widget/infomessage")
local TextWidget = require("ui/widget/textwidget")
local Font = require("ui/font")
local Device = require("device")
local Geom = require("ui/geometry")
local BB = require("ffi/blitbuffer")
local lfs = require("libs/libkoreader-lfs")
local parser = require("musicxml")
local archive = require("archive")
local layout = require("layout")
local notation = require("notation")
local symbols = require("symbols")
local staff = require("staff")
local string_name = require("scorexml").string_name
local TextViewer = require("ui/widget/textviewer")
local TextBoxWidget = require("ui/widget/textboxwidget")
local RenderText = require("ui/rendertext")
local Event = require("ui/event")
local Screensaver = require("ui/screensaver")

local Screen = Device.screen
local MUSIC_DIR = os.getenv("EUTERPE_DIR") or "/mnt/us/Euterpe"
local image_path=debug.getinfo(1,"S").source:gsub("^@",""):gsub("main.lua$","euterpe.jpg")
local session_active=false
local original_setup=Screensaver.setup
local function euterpe_setup(self,event,...)
    original_setup(self,event,...)
    if session_active and not event and lfs.attributes(image_path,"mode")=="file" then
        self.screensaver_type="random_image"
        self.image_file=image_path
        self.image=nil
        self.screensaver_background="white"
        self.show_message=false
        self.overlay_message=nil
    end
end
local function stop_session()
    session_active=false
    if Screensaver.setup==euterpe_setup then Screensaver.setup=original_setup end
end
local active_library,active_viewer
local function exit_app()
    stop_session()
    UIManager:nextTick(function()
        if active_viewer then UIManager:close(active_viewer); active_viewer=nil end
        if active_library then UIManager:close(active_library); active_library=nil end
        UIManager:broadcastEvent(Event:new("Exit"))
    end)
end
local Viewer = InputContainer:extend{ name = "euterpe_viewer" }
local font_path=debug.getinfo(1,"S").source:gsub("^@",""):gsub("main.lua$","Bravura.otf")
local font_list=require("fontlist"):getFontList()
local found_music_font=false
for _,path in ipairs(font_list) do if path==font_path then found_music_font=true end end
if not found_music_font then font_list[#font_list+1]=font_path end
local function music_text(bb,label,size,x,baseline,center)
    local size_unscaled=math.max(1,math.floor(size*100/Screen:scaleBySize(100)+0.5))
    local music_face=Font:getFace("Bravura.otf",size_unscaled)
    if not music_face then return end
    if center then
        local dimensions=RenderText:sizeUtf8Text(0,1000,music_face,label)
        x=x-dimensions.x/2
    end
    RenderText:renderUtf8Text(bb,math.floor(x),math.floor(baseline),music_face,label,true,false,BB.COLOR_BLACK)
end

local function face(size)
    return Font:getFace("cfont", math.max(1,math.floor(size * 100 / Screen:scaleBySize(100) + 0.5)))
end
local function text(bb, label, size, x, y, max_width, color)
    local widget = TextWidget:new{
        text=tostring(label), face=face(size),
        fgcolor=color or BB.COLOR_BLACK, padding=0, max_width=max_width,
    }
    widget:paintTo(bb, math.floor(x), math.floor(y))
    widget:free()
end
function Viewer:init()
    self.dimen=Geom:new{x=0,y=0,w=Screen:getWidth(),h=Screen:getHeight()}
    for _, key in ipairs({"font", "rhythm", "mode"}) do
        if G_reader_settings:readSetting("euterpe_"..key) == nil then
            local old=G_reader_settings:readSetting("kindlemusic_"..key)
            if old ~= nil then G_reader_settings:saveSetting("euterpe_"..key,old) end
        end
    end
    self.font=G_reader_settings:readSetting("euterpe_font") or Screen:scaleBySize(18)
    self.minfont=Screen:scaleBySize(13)
    self.maxfont=Screen:scaleBySize(30)
    self.font=math.max(self.minfont, math.min(self.maxfont,self.font))
    self.show_rhythm=G_reader_settings:nilOrTrue("euterpe_rhythm")
    self.mode=G_reader_settings:readSetting("euterpe_mode") or (self.show_rhythm and "tab_rhythm" or "tab")
    if not self.score.is_tab then self.mode="score" end
    self.show_rhythm=self.mode=="tab_rhythm"
    self.page=1
    self:repaginate()
    self:registerTouchZones({
        {id="euterpe_menu_tap", ges="tap", screen_zone={ratio_x=0,ratio_y=0,ratio_w=1,ratio_h=.09},
            handler=function() return self:showMenu() end},
        {id="euterpe_menu_swipe", ges="swipe", screen_zone={ratio_x=0,ratio_y=0,ratio_w=1,ratio_h=.09},
            handler=function(ges) if ges.direction=="south" then return self:showMenu() end end},
        {id="euterpe_menu_pan", ges="pan", screen_zone={ratio_x=0,ratio_y=0,ratio_w=1,ratio_h=.09},
            handler=function(ges) if ges.direction=="south" then return self:showMenu() end end},
        {id="euterpe_smaller", ges="tap", screen_zone={ratio_x=.2,ratio_y=.92,ratio_w=.2,ratio_h=.08}, handler=function() self:resize(-1); return true end},
        {id="euterpe_larger", ges="tap", screen_zone={ratio_x=.6,ratio_y=.92,ratio_w=.2,ratio_h=.08}, handler=function() self:resize(1); return true end},
        {id="km_prev_footer", ges="tap", screen_zone={ratio_x=0,ratio_y=.92,ratio_w=.2,ratio_h=.08}, handler=function() self:turn(-1); return true end},
        {id="km_next_footer", ges="tap", screen_zone={ratio_x=.8,ratio_y=.92,ratio_w=.2,ratio_h=.08}, handler=function() self:turn(1); return true end},
        {id="euterpe_footer_center", ges="tap", screen_zone={ratio_x=.4,ratio_y=.92,ratio_w=.2,ratio_h=.08}, handler=function() return true end},
        {id="km_prev", ges="tap", screen_zone={ratio_x=0,ratio_y=.09,ratio_w=.35,ratio_h=.83},
            handler=function() self:turn(-1); return true end},
        {id="km_next", ges="tap", screen_zone={ratio_x=.35,ratio_y=.09,ratio_w=.65,ratio_h=.83},
            handler=function() self:turn(1); return true end},
    })
end
function Viewer:showMenu()
    if self.menu_container then return true end
    local container=CenterContainer:new{covers_header=true,ignore="height",dimen=Screen:getSize()}
    local function close()
        if self.menu_container then
            UIManager:close(self.menu_container)
            self.menu_container=nil
            UIManager:setDirty(self,"ui")
        end
    end
    local entries={icon="appbar.menu",
        {text="Biblioteca",callback=function() self:onClose() end},
        {text="Legenda",callback=function() self:legend() end},
        {text="Exibição",callback=function() self:chooseMode() end},
        {text="Sair",callback=exit_app},
    }
    local menu=TouchMenu:new{width=Screen:getWidth(),tab_item_table={entries},show_parent=container,close_callback=close}
    container[1]=menu
    self.menu_container=container
    UIManager:show(container)
    return true
end
function Viewer:repaginate(measure, time)
    local function measure_annotation(label,width,size)
        local box=TextBoxWidget:new{text=label,face=face(size),width=math.floor(width)}
        local height=box:getSize().h
        box:free()
        return height
    end
    self.pages,self.metrics=layout.paginate(self.score, self.dimen.w, self.dimen.h, self.font, self.show_rhythm, self.mode, measure_annotation)
    self.page=math.max(1,math.min(self.page,#self.pages))
    if measure then
        for i,page in ipairs(self.pages) do
            for _,line in ipairs(page) do
                for _,fragment in ipairs(line) do
                    if fragment.measure==measure then
                        if time==nil or #fragment.groups==0 or (time>=fragment.start_time and time<fragment.end_time) then self.page=i; return end
                        for _,group in ipairs(fragment.groups) do
                            if group.time==time then self.page=i; return end
                        end
                    end
                end
            end
        end
    end
end
function Viewer:anchor()
    local fragment=self.pages[self.page] and self.pages[self.page][1][1]
    return fragment and fragment.measure, fragment and fragment.groups[1] and fragment.groups[1].time
end
function Viewer:resize(direction)
    local measure,time=self:anchor()
    self.font=math.max(self.minfont,math.min(self.maxfont,self.font+direction*Screen:scaleBySize(2)))
    G_reader_settings:saveSetting("euterpe_font",self.font)
    self:repaginate(measure,time)
    UIManager:setDirty(self,"ui")
end
function Viewer:toggleRhythm()
    local measure,time=self:anchor()
    self.show_rhythm=not self.show_rhythm
    G_reader_settings:saveSetting("euterpe_rhythm",self.show_rhythm)
    self:repaginate(measure,time)
    UIManager:setDirty(self,"ui")
end
function Viewer:setMode(mode)
    local measure,time=self:anchor()
    self.mode=mode
    self.show_rhythm=mode=="tab_rhythm"
    if self.score.is_tab then G_reader_settings:saveSetting("euterpe_mode",mode) end
    self:repaginate(measure,time)
    UIManager:setDirty(self,"ui")
end
function Viewer:chooseMode()
    local viewer=self
    local entries={}
    local modes={{"Partitura + TAB","both"},{"Somente partitura","score"},{"TAB + ritmo","tab_rhythm"},{"Somente TAB","tab"}}
    local dialog
    for _,item in ipairs(modes) do
        if viewer.score.is_tab or item[2]=="score" then
            local mode=item[2]
            entries[#entries+1]={text=item[1]..(viewer.mode==mode and " ✓" or ""),callback=function()
                UIManager:close(dialog); viewer:setMode(mode)
            end}
        end
    end
    dialog=Menu:new{title="Exibição",width=Screen:getWidth(),item_table=entries}
    UIManager:show(dialog)
end
function Viewer:legend()
    UIManager:show(TextViewer:new{
        title="Legenda — Euterpe",
        text="Π  Palhetada para baixo\nV  Palhetada para cima\nT ou +  Tapping\n\n5 / 7  Slide ascendente\n7 \\ 5  Slide descendente\nH  Hammer-on\nP  Pull-off\nArco  Ligadura de duração\n\n↑  Bend; ½ equivale a um semitom\n↓  Release\nEm acordes, o número pequeno ao lado da seta indica a corda.\n~  Vibrato\n〈12〉  Harmônico natural\nA.H.  Harmônico artificial\nX  Nota abafada\nP.M. — Palm mute\n\nRitmo abaixo das cordas mostra hastes, barras, pausas, pontos e tercinas. Toque em Exibição para escolher o modo.",
    })
end
function Viewer:turn(direction)
    local page=math.max(1,math.min(#self.pages,self.page+direction))
    if page~=self.page then self.page=page; UIManager:setDirty(self,"ui") end
end
function Viewer:onClose()
    if active_viewer==self then active_viewer=nil end
    UIManager:close(self)
    UIManager:setDirty(nil,"ui")
    return true
end
function Viewer:paintTo(bb,x,y)
    local w,h=self.dimen.w,self.dimen.h
    local f,metrics=self.font,self.metrics
    bb:paintRect(x,y,w,h,BB.COLOR_WHITE)
    local header=Screen:scaleBySize(11)
    text(bb,"☰ Menu",header,x+10,y+10,w*.3)
    text(bb,self.score.title,math.floor(f*.9),x+metrics.margin,y+f*2,w-2*metrics.margin)
    local top=y+f*4.8+metrics.top_space
    for _,line in ipairs(self.pages[self.page] or {}) do
        local ly=top+line.y
        local lineleft=x+metrics.margin
        local annotation_y=metrics.has_score and metrics.has_tab and (ly-f*2.7-(line.annotation_height or 0)) or (ly-metrics.top_space-(line.staff_lower or 0)-(line.staff_upper or 0)-(line.annotation_height or 0))
        for _,annotation in ipairs(line.annotations or {}) do
            local box=TextBoxWidget:new{text=annotation.text,face=face(f*.48),width=math.floor(annotation.width)}
            box:paintTo(bb,math.floor(lineleft+annotation.x),math.floor(annotation_y))
            box:free()
            annotation_y=annotation_y+annotation.height+f*.12
        end
        local total=0
        for _,part in ipairs(line) do total=total+part.width end
        local scale=math.min(1.5,(w-2*metrics.margin)/total)
        local linelength=total*scale
        local lineright=lineleft+linelength
        if metrics.has_tab then
            local tuning=self.score.measures[line[1].measure].tab_tuning
            for string_number=1,6 do
                local string_y=ly+(string_number-1)*metrics.gap
                bb:paintRect(math.floor(lineleft),math.floor(string_y),math.floor(linelength),2,BB.COLOR_BLACK)
                local label=TextWidget:new{
                    text=string_name(tuning,string_number),
                    face=face(f*.66),fgcolor=BB.COLOR_BLACK,padding=0,
                    max_width=math.floor(f*1.1),
                }
                local size=label:getSize()
                label:paintTo(bb,math.floor(lineleft-f*.24-size.w),math.floor(string_y-size.h/2))
                label:free()
            end
        end
        local px=lineleft
        local positions, groups, boundaries={}, {}, {}
        for _,part in ipairs(line) do
            local pw=part.width*scale
            boundaries[#boundaries+1]={x=px,measure=part.measure,side="left",first=part.first}
            if metrics.has_tab then bb:paintRect(math.floor(px),math.floor(ly),2,math.floor(5*metrics.gap),BB.COLOR_BLACK) end
            if part.first then
                text(bb,part.number,math.floor(f*.5),px+4,metrics.has_score and (ly-f*7.3-line.staff_lower-(metrics.has_tab and line.annotation_height or 0)) or (ly-f*2.65),pw-8)
                local m=self.score.measures[part.measure]
                if part.show_tab_time then
                    for i,digit in ipairs({m.time_signature.beats,m.time_signature.beat_type}) do
                        local widget=TextWidget:new{text=tostring(digit),face=face(f*1.9),padding=0,fgcolor=BB.COLOR_BLACK}
                        local size=widget:getSize()
                        local tx=math.floor(px+part.meter_width/2-size.w/2)
                        local ty=math.floor(ly+(i==1 and 1.25 or 3.75)*metrics.gap-size.h/2)
                        bb:paintRect(tx-2,ty,math.ceil(size.w+4),math.ceil(size.h),BB.COLOR_WHITE)
                        widget:paintTo(bb,tx,ty)
                        widget:free()
                    end
                end
            end
            local n=#part.groups
            for i,group in ipairs(part.groups) do
                local firsttime=part.start_time
                local lasttime=math.max(part.end_time or 0,part.groups[n].time)
                local used,total_advance=0,0
                for j=1,n-1 do
                    local previous=part.groups[j]
                    local following=part.groups[j+1]
                    local distance=((previous.advance or f*2.25)-(previous.grace_width or 0)
                        +(following.advance or f*2.25)+(following.grace_width or 0))*scale/2
                    total_advance=total_advance+distance
                    if j<i then used=used+distance end
                end
                local left_pad=f+(part.meter_width or 0)+(part.groups[1].grace_width or 0)+(metrics.has_score and f*(1.4+.22*metrics.max_fifths) or 0)+math.max(0,(part.groups[1].advance or f*2.25)-f*2.25)*scale/2
                local right_pad=f+math.max(0,(part.groups[n].advance or f*2.25)-f*2.25)*scale/2
                local room=math.max(0,pw-left_pad-right_pad)
                local minstep=math.min(1,room/math.max(1,total_advance))
                local extra=math.max(0,room-total_advance*minstep)
                local fraction=lasttime>firsttime and (group.time-firsttime)/(lasttime-firsttime) or 0
                local gx=px+left_pad+used*minstep+extra*fraction
                local function add_point(column, column_x)
                    groups[#groups+1]={group=column,x=column_x,measure=part.measure,start_time=part.start_time,
                        order=part.measure*1000000+column.time}
                    for _,note in ipairs(column.notes) do
                        positions[note]={x=column_x,y=ly+((note.string or 1)-1)*metrics.gap}
                    end
                end
                for k,grace in ipairs(group.graces or {}) do
                    add_point(grace,gx-f*1.8*(#group.graces-k+1))
                end
                add_point(group,gx)
            end
            px=px+pw
            if part.last then
                boundaries[#boundaries+1]={x=px-2,measure=part.measure,side="right",last=part.last}
                if metrics.has_tab then bb:paintRect(math.floor(px-2),math.floor(ly),2,math.floor(5*metrics.gap),BB.COLOR_BLACK) end
            end
        end
        if metrics.has_score then
            staff.draw(bb,groups,boundaries,{font=f,gap=f*.7,top=ly-f*5.8-line.staff_lower-(metrics.has_tab and line.annotation_height or 0),left=lineleft,right=lineright,
                measures=self.score.measures,staff=self.score.score_staff or self.score.staff,external_annotations=true,show_technical=not metrics.has_tab,max_fifths=metrics.max_fifths,spans=self.score.staff_spans,octave_spans=self.score.octave_spans,wedge_spans=self.score.wedge_spans,
                ring_spans=not metrics.has_tab and self.score.ring_spans or nil,
                music=function(label,size,tx,ty,center) music_text(bb,label,size,tx,ty,center) end,
                text=function(label,size,tx,ty) text(bb,label,size,tx,ty) end})
        end
        if metrics.has_tab then
        local firstorder=groups[1] and groups[1].order
        local lastorder=groups[#groups] and groups[#groups].order
        for _,span in ipairs(self.score.spans or {}) do
            local start,finish=positions[span.from],positions[span.to]
            if firstorder and span.from._order<=lastorder and span.to._order>=firstorder then
                local sx=start and start.x+f*.4 or lineleft
                local ex=finish and finish.x-f*.4 or lineright
                if ex>sx then
                    if span.kind=="slide" or span.kind=="glissando" then
                        local sy=ly+(span.from.string-1)*metrics.gap
                        local slope=span.to.fret and span.from.fret and span.to.fret<span.from.fret and 1 or -1
                        symbols.line(bb,sx,sy-slope*f*.22,ex,sy+slope*f*.22,2)
                    elseif span.kind=="wavy-line" then
                        symbols.wave(bb,sx,ex,ly-f*.5,f)
                    else
                        symbols.arc(bb,sx,ex,ly-f*.20,f*.35)
                        if span.kind=="hammer-on" or span.kind=="pull-off" then
                            text(bb,span.kind=="hammer-on" and "H" or "P",f*.48,(sx+ex)/2-f*.15,ly-f*.95)
                        end
                    end
                end
            end
        end
        for _,ring in ipairs(self.score.ring_spans or {}) do
            local sx,ex=symbols.interval(groups,ring,lineleft,lineright)
            if sx then
                local baseline=ly+5*metrics.gap+metrics.rhythm_space+f*.5
                text(bb,"let ring",f*.4,sx,baseline-f*.35)
                symbols.dashed(bb,sx+f*1.5,ex,baseline,f)
            end
        end
        local beam_lanes, tuplets = {}, {}
        local previous_palm
        for _,point in ipairs(groups) do
            local gx,group=point.x,point.group
            local pick,markers,palm=nil,{},false
            local bendmarks=notation.collect_bends(group.notes)
            for _,note in ipairs(group.notes) do
                local marks=note.techniques.marks
                if not pick and marks.pick then pick=marks.pick end
                if marks.tap then markers.T=(marks.tap~="" and marks.tap or "T") end
                if marks.harmonic=="artificial" then markers.A="A.H." end
                if marks.vibrato then markers.v="~" end
                if marks.palm_mute then palm=true end
                local label=note.muted and "X" or tostring(note.fret)
                if marks.harmonic=="natural" then label="〈"..label.."〉" end
                if note.parenthesized or note.tie_continuation then label="("..label..")" end
                local note_font=f
                local tw=TextWidget:new{text=label,face=face(note_font),padding=0}
                local size=tw:getSize()
                local nx=math.floor(gx-size.w/2)
                local ny=math.floor(ly+(note.string-1)*metrics.gap-size.h/2)
                bb:paintRect(nx-2,ny,math.ceil(size.w+4),math.ceil(size.h),BB.COLOR_WHITE)
                tw:paintTo(bb,nx,ny); tw:free()
                local string_y=ly+(note.string-1)*metrics.gap
                for _,shape in ipairs(note.slides or {}) do
                    symbols.single_slide(bb,gx,string_y,note_font,shape)
                end
                if note.let_ring or note.staff_let_ring then symbols.arc(bb,gx+note_font*.42,gx+note_font*1.25,string_y-note_font*.1,note_font*.25) end
            end
            if pick then symbols.pick(bb,gx,ly-f*1.6,f*.7,pick) end
            if #bendmarks>0 then
                local startx=gx-((#bendmarks-1)*f*.475)
                for i,entry in ipairs(bendmarks) do
                    local bx=startx+(i-1)*f*.95
                    if #group.notes>1 then text(bb,tostring(entry.string),f*.32,bx-f*.19,ly-f*1.95,f*.35) end
                    symbols.bend(bb,bx+f*.12,ly-f*1.7,f*.9,entry.bend.release,entry.bend.pre_bend)
                    text(bb,symbols.bend_label(entry.bend),f*.42,bx+f*.5,ly-f*1.8,f*.85)
                end
            end
            if markers.v then symbols.wave(bb,gx-f*.25,gx+f*.35,ly-f*.7,f*.65); markers.v=nil end
            local labels={}
            for _,key in ipairs({"T","A","b","v"}) do if markers[key] then labels[#labels+1]=markers[key] end end
            if #labels>0 then text(bb,table.concat(labels," "),f*.45,gx-f*.4,ly-f*.95,f*2.1) end
            if palm then
                if previous_palm then
                    local dash=previous_palm+f*.20
                    while dash<gx-f*.15 do
                        symbols.line(bb,dash,ly-f*1.95,math.min(dash+f*.16,gx-f*.15),ly-f*1.95,2)
                        dash=dash+f*.27
                    end
                else
                    text(bb,"P.M.",f*.38,gx-f*.4,ly-f*2.3,f*1.8)
                end
                previous_palm=gx
            else previous_palm=nil end
            if self.show_rhythm and not group.is_grace then
                local byvoice={}
                for _,note in ipairs(group.notes) do byvoice[note.rhythm.voice]=byvoice[note.rhythm.voice] or note end
                for _,rest in ipairs(group.rests) do rest.is_rest=true; byvoice[rest.rhythm.voice]=byvoice[rest.rhythm.voice] or rest end
                for vi,voice in ipairs(metrics.voices) do
                    local entry=byvoice[voice]
                    if entry then
                        local ry=ly+5*metrics.gap+f*.30+(vi-1)*f*1.7
                        if #metrics.voices>1 then text(bb,voice,f*.32,gx-f*.55,ry,f*.45) end
                        local tm=entry.rhythm
                        local show_tuplet=true
                        if tm.actual and tm.normal then
                            local prior=tuplets[voice]
                            if not prior or prior.actual~=tm.actual or prior.normal~=tm.normal or prior.count>=tm.actual then
                                prior={actual=tm.actual,normal=tm.normal,count=0}
                            else show_tuplet=false end
                            prior.count=prior.count+1
                            tuplets[voice]=prior
                        else tuplets[voice]=nil end
                        symbols.rhythm(bb,entry,gx,ry,f,function(label,size,tx,ty) text(bb,label,size,tx,ty) end,show_tuplet)
                        for _,beam in ipairs(entry.rhythm.inferred_beams or entry.rhythm.beams or {}) do
                            local key=voice..":"..beam.number
                            local previous=beam_lanes[key]
                            if beam.value=="continue" or beam.value=="end" then
                                local by=ry+f*.70-(beam.number-1)*f*.12
                                if previous then
                                    symbols.line(bb,previous.x,previous.y+f*.70-(beam.number-1)*f*.12,gx,by,math.max(2,f*.08))
                                else
                                    symbols.line(bb,math.max(lineleft,gx-f*.4),by,gx,by,math.max(2,f*.08))
                                end
                            end
                            if beam.value=="end" then beam_lanes[key]=nil
                            elseif beam.value=="begin" or beam.value=="continue" then beam_lanes[key]={x=gx,y=ry}
                            elseif beam.value=="forward hook" or beam.value=="backward hook" then
                                local by=ry+f*.70-(beam.number-1)*f*.12
                                symbols.line(bb,gx,by,gx+(beam.value=="forward hook" and f*.35 or -f*.35),by,math.max(2,f*.08))
                            end
                        end
                    end
                end
            end
        end
        for key,beam in pairs(beam_lanes) do
            local level=tonumber(key:match(":(%d+)$")) or 1
            local by=beam.y+f*.70-(level-1)*f*.12
            symbols.line(bb,beam.x,by,math.min(lineright,beam.x+f*.4),by,math.max(2,f*.08))
        end
        local verse_rows={}
        for i,verse in ipairs(line.lyric_verses or {}) do verse_rows[verse]=i end
        for _,point in ipairs(groups) do
            local drawn={}
            if not point.group.is_grace then
                for _,note in ipairs(point.group.notes) do
                    for _,lyric in ipairs(note.lyrics or {}) do
                        local row=verse_rows[lyric.verse]
                        if row and not drawn[lyric.verse] then
                            local label=lyric.text..((lyric.syllabic=="begin" or lyric.syllabic=="middle") and "-" or "")
                            local widget=TextWidget:new{text=label,face=face(f*.55),padding=0,fgcolor=BB.COLOR_BLACK}
                            local size=widget:getSize()
                            local lx=math.max(lineleft,math.min(lineright-size.w,point.x-size.w/2))
                            local baseline=ly+5*metrics.gap+metrics.rhythm_space+metrics.ring_space+f*.3+(row-1)*f*.9
                            widget:paintTo(bb,math.floor(lx),math.floor(baseline))
                            widget:free()
                            drawn[lyric.verse]=true
                        end
                    end
                end
            end
        end
        end -- tablature
    end
    text(bb,"‹",header,x+metrics.margin,y+h-f*1.4)
    text(bb,"A−",header,x+w*.25,y+h-f*1.4,nil,self.font<=self.minfont and BB.COLOR_DARK_GRAY or BB.COLOR_BLACK)
    text(bb,"A+",header,x+w*.68,y+h-f*1.4,nil,self.font>=self.maxfont and BB.COLOR_DARK_GRAY or BB.COLOR_BLACK)
    text(bb,self.page.." / "..#self.pages,header,x+w*.46,y+h-f*1.4)
    text(bb,"›",header,x+w-metrics.margin-header,y+h-f*1.4)
end

local App = WidgetContainer:extend{ name="euterpe", fullname="Euterpe" }
local function message(s) UIManager:show(InfoMessage:new{text=s}) end
local function readfile(path)
    if path:lower():match("%.mxl$") then return archive.read(path) end
    local file,err=io.open(path,"rb")
    if not file then return nil,err end
    local data=file:read(16*1024*1024+1)
    file:close()
    if not data or #data==0 then return nil,"Arquivo vazio." end
    if #data>16*1024*1024 then return nil,"Arquivo MusicXML muito grande." end
    return data
end
function App:open(path)
    local data,err=readfile(path)
    if not data then message("Não foi possível abrir o arquivo.\n"..tostring(err)); return end
    local score,problem=parser.parse(data)
    if not score then message("Não foi possível ler a música.\n"..tostring(problem)); return end
    local viewer=Viewer:new{score=notation.prepare(score)}
    active_viewer=viewer
    UIManager:show(viewer,"ui",viewer.dimen)
end
function App:library()
    session_active=true
    if Screensaver.setup~=euterpe_setup then original_setup=Screensaver.setup; Screensaver.setup=euterpe_setup end
    local items={}
    local ok, iter, dir=pcall(lfs.dir,MUSIC_DIR)
    if ok and iter then
        for name in iter,dir do
            local lower=name:lower()
            if lower:match("%.musicxml$") or lower:match("%.xml$") or lower:match("%.mxl$") then
                local path=MUSIC_DIR.."/"..name
                if lfs.attributes(path,"mode")=="file" then
                    items[#items+1]={text=name,callback=function() self:open(path) end}
                end
            end
        end
    end
    table.sort(items,function(a,b) return a.text:lower()<b.text:lower() end)
    if #items==0 then stop_session(); message("Nenhuma música encontrada. Copie arquivos MusicXML para a pasta Euterpe."); return end
    items[#items+1]={text="Sair",callback=exit_app}
    local library=Menu:new{title="Euterpe — Biblioteca",width=Screen:getWidth(),item_table=items}
    local parent_on_close=library.onCloseWidget
    library.onCloseWidget=function(widget) if active_library==widget then active_library=nil end; stop_session(); parent_on_close(widget) end
    active_library=library
    UIManager:show(library)
end
function App:init()
    self.ui.menu:registerToMainMenu(self)
    if os.getenv("EUTERPE_START")=="1" and not _G.euterpe_started then
        _G.euterpe_started=true
        UIManager:nextTick(function() self:library() end)
    end
end
function App:addToMainMenu(items)
    items.euterpe={text="Euterpe",sorting_hint="more_tools",callback=function() self:library() end}
end
return App
