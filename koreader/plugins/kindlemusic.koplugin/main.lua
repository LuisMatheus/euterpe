local WidgetContainer = require("ui/widget/container/widgetcontainer")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local Menu = require("ui/widget/menu")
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

local Screen = Device.screen
local MUSIC_DIR = os.getenv("KINDLE_MUSIC_DIR") or "/mnt/us/KindleMusic"
local Viewer = InputContainer:extend{ name = "kindlemusic_viewer" }

local function face(size)
    return Font:getFace("cfont", math.max(1,math.floor(size * 100 / Screen:scaleBySize(100) + 0.5)))
end
local function text(bb, label, size, x, y, max_width)
    local widget = TextWidget:new{
        text=tostring(label), face=face(size),
        fgcolor=BB.COLOR_BLACK, padding=0, max_width=max_width,
    }
    widget:paintTo(bb, math.floor(x), math.floor(y))
    widget:free()
end
function Viewer:init()
    self.dimen=Geom:new{x=0,y=0,w=Screen:getWidth(),h=Screen:getHeight()}
    self.font=G_reader_settings:readSetting("kindlemusic_font") or Screen:scaleBySize(18)
    self.minfont=Screen:scaleBySize(13)
    self.maxfont=Screen:scaleBySize(30)
    self.font=math.max(self.minfont, math.min(self.maxfont,self.font))
    self.page=1
    self:repaginate()
    self:registerTouchZones({
        {id="km_back", ges="tap", screen_zone={ratio_x=0,ratio_y=0,ratio_w=.4,ratio_h=.1},
            handler=function() self:onClose(); return true end},
        {id="km_smaller", ges="tap", screen_zone={ratio_x=.6,ratio_y=0,ratio_w=.2,ratio_h=.1},
            handler=function() self:resize(-1); return true end},
        {id="km_larger", ges="tap", screen_zone={ratio_x=.8,ratio_y=0,ratio_w=.2,ratio_h=.1},
            handler=function() self:resize(1); return true end},
        {id="km_prev", ges="tap", screen_zone={ratio_x=0,ratio_y=.1,ratio_w=.35,ratio_h=.9},
            handler=function() self:turn(-1); return true end},
        {id="km_next", ges="tap", screen_zone={ratio_x=.35,ratio_y=.1,ratio_w=.65,ratio_h=.9},
            handler=function() self:turn(1); return true end},
    })
end
function Viewer:repaginate(measure, time)
    self.pages,self.metrics=layout.paginate(self.score, self.dimen.w, self.dimen.h, self.font)
    self.page=math.max(1,math.min(self.page,#self.pages))
    if measure then
        for i,page in ipairs(self.pages) do
            for _,line in ipairs(page) do
                for _,fragment in ipairs(line) do
                    if fragment.measure==measure then
                        if time==nil or #fragment.groups==0 then self.page=i; return end
                        for _,group in ipairs(fragment.groups) do
                            if group.time==time then self.page=i; return end
                        end
                    end
                end
            end
        end
    end
end
function Viewer:resize(direction)
    local fragment=self.pages[self.page] and self.pages[self.page][1][1]
    local measure=fragment and fragment.measure
    local time=fragment and fragment.groups[1] and fragment.groups[1].time
    self.font=math.max(self.minfont,math.min(self.maxfont,self.font+direction*Screen:scaleBySize(2)))
    G_reader_settings:saveSetting("kindlemusic_font",self.font)
    self:repaginate(measure,time)
    UIManager:setDirty(self,"ui")
end
function Viewer:turn(direction)
    local page=math.max(1,math.min(#self.pages,self.page+direction))
    if page~=self.page then self.page=page; UIManager:setDirty(self,"ui") end
end
function Viewer:onClose()
    UIManager:close(self)
    UIManager:setDirty(nil,"ui")
    return true
end
function Viewer:paintTo(bb,x,y)
    local w,h=self.dimen.w,self.dimen.h
    local f,metrics=self.font,self.metrics
    bb:paintRect(x,y,w,h,BB.COLOR_WHITE)
    local header=Screen:scaleBySize(15)
    text(bb,"‹ Biblioteca",header,x+10,y+10,w*.36)
    text(bb,"A−",header,x+w*.68,y+10,w*.13)
    text(bb,"A+",header,x+w*.87,y+10,w*.12)
    text(bb,self.score.title,math.floor(f*.9),x+metrics.margin,y+f*2,w-2*metrics.margin)
    local top=y+f*5.3
    for row,line in ipairs(self.pages[self.page] or {}) do
        local ly=top+(row-1)*metrics.lineheight
        local lineleft=x+metrics.margin
        local total=0
        for _,part in ipairs(line) do total=total+part.width end
        local scale=math.min(1.5,(w-2*metrics.margin)/total)
        local linelength=total*scale
        for stringno=1,6 do
            bb:paintRect(math.floor(lineleft),math.floor(ly+(stringno-1)*metrics.gap),math.floor(linelength),2,BB.COLOR_BLACK)
        end
        local px=lineleft
        for _,part in ipairs(line) do
            local pw=part.width*scale
            bb:paintRect(math.floor(px),math.floor(ly),2,math.floor(5*metrics.gap),BB.COLOR_BLACK)
            if part.first then text(bb,part.number,math.floor(f*.55),px+4,ly-f*.9,pw-8) end
            local groups=part.groups
            local n=#groups
            if n>0 then
                local firsttime=part.start_time
                local lasttime=math.max(part.end_time or 0,groups[n].time)
                local minstep=math.min(f*1.5, (pw-f*2)/math.max(1,n-1))
                local extra=math.max(0,pw-f*2-minstep*math.max(0,n-1))
                for i,group in ipairs(groups) do
                    local fraction=lasttime>firsttime and (group.time-firsttime)/(lasttime-firsttime) or 0
                    local gx=px+f+(i-1)*minstep+extra*fraction
                    for _,note in ipairs(group.notes) do
                        local label=tostring(note.fret)
                        local tw=TextWidget:new{text=label,face=face(f),padding=0}
                        local size=tw:getSize()
                        local nx=math.floor(gx-size.w/2)
                        local ny=math.floor(ly+(note.string-1)*metrics.gap-size.h/2)
                        bb:paintRect(nx-2,ny,math.ceil(size.w+4),math.ceil(size.h),BB.COLOR_WHITE)
                        tw:paintTo(bb,nx,ny)
                        tw:free()
                    end
                end
            end
            px=px+pw
            if part.last then bb:paintRect(math.floor(px-2),math.floor(ly),2,math.floor(5*metrics.gap),BB.COLOR_BLACK) end
        end
    end
    text(bb,"‹",header,x+metrics.margin,y+h-f*1.6)
    text(bb,self.page.." / "..#self.pages,header,x+w*.46,y+h-f*1.6)
    text(bb,"›",header,x+w-metrics.margin-header,y+h-f*1.6)
end

local App = WidgetContainer:extend{ name="kindlemusic", fullname="Kindle Music" }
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
    if not score then message("Não foi possível ler a tablatura.\n"..tostring(problem)); return end
    UIManager:show(Viewer:new{score=score})
end
function App:library()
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
    if #items==0 then message("Nenhuma música encontrada. Copie arquivos MusicXML para a pasta KindleMusic."); return end
    UIManager:show(Menu:new{title="Kindle Music — Biblioteca",width=Screen:getWidth(),item_table=items})
end
function App:init()
    self.ui.menu:registerToMainMenu(self)
    if os.getenv("KINDLE_MUSIC_START")=="1" and not _G.kindlemusic_started then
        _G.kindlemusic_started=true
        UIManager:nextTick(function() self:library() end)
    end
end
function App:addToMainMenu(items)
    items.kindlemusic={text="Kindle Music",sorting_hint="more_tools",callback=function() self:library() end}
end
return App
