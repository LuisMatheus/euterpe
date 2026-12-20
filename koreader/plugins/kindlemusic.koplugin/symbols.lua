-- Vector notation drawn in the KOReader framebuffer.
local BB=require("ffi/blitbuffer")
local M={}
local function rect(bb,x,y,w,h)
    bb:paintRect(math.floor(x),math.floor(y),math.max(1,math.floor(w)),math.max(1,math.floor(h)),BB.COLOR_BLACK)
end
function M.line(bb,x1,y1,x2,y2,thickness)
    local dx,dy=x2-x1,y2-y1
    local steps=math.max(1,math.ceil(math.max(math.abs(dx),math.abs(dy))))
    local t=thickness or 2
    for i=0,steps do
        local p=i/steps
        rect(bb,x1+dx*p,y1+dy*p,t,t)
    end
end
function M.arc(bb,x1,x2,y,height)
    if x2<=x1 then return end
    local lastx,lasty=x1,y
    local steps=math.max(8,math.ceil((x2-x1)/3))
    for i=1,steps do
        local p=i/steps
        local x=x1+(x2-x1)*p
        local yy=y-height*4*p*(1-p)
        M.line(bb,lastx,lasty,x,yy,2)
        lastx,lasty=x,yy
    end
end
function M.wave(bb,x1,x2,y,size)
    if x2<=x1 then return end
    local px,py=x1,y
    for x=math.floor(x1)+1,math.floor(x2) do
        local yy=y+math.sin((x-x1)*math.pi/(size*.30))*size*.12
        M.line(bb,px,py,x,yy,2)
        px,py=x,yy
    end
end
function M.dashed(bb,x1,x2,y,font)
    local step=font*.28
    for x=x1,x2,step do
        M.line(bb,x,y,math.min(x+step*.6,x2),y,math.max(1,font*.04))
    end
end

function M.interval(groups,span,left,right)
    local first,last=groups[1],groups[#groups]
    if not first or span.start>last.order or span.finish<first.order then return end
    local sx,ex=left,right
    for _,point in ipairs(groups) do
        if point.order>=span.start then sx=point.x; break end
    end
    for _,point in ipairs(groups) do
        if point.order>=span.finish then ex=point.x; break end
    end
    return sx,ex
end

function M.parentheses(bb,x,y,size)
    for _,side in ipairs({-1,1}) do
        local px,py=x+side*size*.58,y-size*.58
        for i=1,10 do
            local t=i/10
            local nx=x+side*size*(.58+.17*4*t*(1-t))
            local ny=y+(t-.5)*size*1.16
            M.line(bb,px,py,nx,ny,math.max(1,size*.04))
            px,py=nx,ny
        end
    end
end

function M.single_slide(bb,x,y,font,shape)
    local incoming=shape=="scoop" or shape=="plop"
    local below=shape=="scoop" or shape=="falloff"
    local near=x+(incoming and -.48 or .48)*font
    local far=x+(incoming and -1.03 or 1.03)*font
    M.line(bb,near,y,far,y+(below and .35 or -.35)*font,math.max(1,font*.045))
end

function M.pick(bb,x,y,size,direction)
    local r=size*.28
    if direction=="down" then
        M.line(bb,x-r,y,x+r,y,2)
        M.line(bb,x-r,y,x-r,y+size*.45,2)
        M.line(bb,x+r,y,x+r,y+size*.45,2)
    else
        M.line(bb,x-r,y,x,y+size*.48,2)
        M.line(bb,x,y+size*.48,x+r,y,2)
    end
end
function M.bend(bb,x,y,size,release,pre_bend)
    if pre_bend then
        local tip=y-size*.18
        M.line(bb,x,y+size*.6,x,tip,2)
        M.line(bb,x,tip,x-size*.13,tip+size*.18,2)
        M.line(bb,x,tip,x+size*.13,tip+size*.18,2)
        return
    end
    local lastx,lasty=x,y+(release and 0 or size*.6)
    for i=1,16 do
        local t=i/16
        local px=x+size*.35*(1-(1-t)*(1-t))
        local py=y+size*.6*(release and t or 1-t)
        M.line(bb,lastx,lasty,px,py,2)
        lastx,lasty=px,py
    end
    local d=release and -1 or 1
    M.line(bb,lastx,lasty,lastx-size*.13,lasty+d*size*.18,2)
    M.line(bb,lastx,lasty,lastx+size*.13,lasty+d*size*.18,2)
end
local flags={eighth=1,["16th"]=2,["32nd"]=3,["64th"]=4}
local lengths={whole=4,half=2,quarter=1,eighth=.5,["16th"]=.25,["32nd"]=.125,["64th"]=.0625}
local function kind(e)
    if e.rhythm and e.rhythm.type then return e.rhythm.type end
    if e.rhythm and e.rhythm.actual then return nil end
    local duration=e.duration
    for name,d in pairs(lengths) do if duration==d then return name end end
end
M.kind=kind
-- Rhythm sits in a dedicated lane below the six strings.
function M.bend_label(bend)
    local tones=math.abs(bend.alter or 0)/2
    if tones==1 then return "Full" end
    local whole=math.floor(tones)
    local fraction=({[.25]="¼",[.5]="½",[.75]="¾"})[tones-whole]
    if fraction then return (whole>0 and tostring(whole) or "")..fraction end
    return tones~=0 and tostring(tones) or ""
end

function M.rhythm(bb,e,x,y,size,drawtext,show_tuplet)
    local rhythm=e.rhythm or {}
    local name=kind(e)
    if not name then drawtext("?",size*.5,x-size*.2,y); return end
    local stem=size*.70
    if e.is_rest then
        if name=="whole" or name=="half" then
            local line_y=y+size*.35
            M.line(bb,x-size*.35,line_y,x+size*.35,line_y,2)
            local rest_y=name=="whole" and line_y or line_y-size*.13
            rect(bb,x-size*.25,rest_y,size*.50,size*.13)
        elseif name=="quarter" then
            M.line(bb,x-size*.12,y,x+size*.13,y+size*.23,2)
            M.line(bb,x+size*.13,y+size*.23,x-size*.12,y+size*.48,2)
            M.line(bb,x-size*.12,y+size*.48,x+size*.14,y+size*.70,2)
        else
            M.line(bb,x+size*.15,y,x-size*.12,y+size*.75,2)
            for i=1,(flags[name] or 1) do
                local yy=y+(i-1)*size*.15
                M.line(bb,x+size*.13,yy+size*.1,x-size*.1,yy,2)
                bb:paintCircle(math.floor(x-size*.12),math.floor(yy),math.max(2,math.floor(size*.065)),BB.COLOR_BLACK)
            end
        end
    elseif name=="whole" then
        bb:paintCircle(math.floor(x),math.floor(y+stem*.55),math.max(2,math.floor(size*.13)),BB.COLOR_BLACK,2)
    else
        M.line(bb,x,y,x,y+stem,2)
        if name=="half" then
            bb:paintCircle(math.floor(x),math.floor(y+stem),math.max(2,math.floor(size*.10)),BB.COLOR_BLACK,2)
        end
        local count=(#(rhythm.inferred_beams or rhythm.beams or {})>0) and 0 or (flags[name] or 0)
        for i=1,count do
            M.line(bb,x,y+stem-(i-1)*size*.12,x+size*.30,y+stem-size*.13-(i-1)*size*.12,2)
        end
    end
    for i=1,(rhythm.dots or 0) do rect(bb,x+size*(.38+.12*i),y+size*.45,math.max(2,size*.08),math.max(2,size*.08)) end
    if rhythm.actual and rhythm.normal and show_tuplet ~= false then drawtext(tostring(rhythm.actual),size*.43,x-size*.12,y+size*.75) end
end
return M
