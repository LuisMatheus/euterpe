-- MusicXML tablature reader. Times are measured in quarter notes.
local M = {}
local sax = require("slaxml")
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
function M.parse(xml)
    local ok, result = pcall(function()
        local doc = parse(xml)
        if doc.name ~= "score-partwise" then error("O arquivo precisa ser MusicXML score-partwise.") end
        local title = value(child(doc,"work"),"work-title") or value(doc,"movement-title") or "Sem título"
        local choices = {}
        local first_error
        for _, part in ipairs(children(doc,"part")) do
            local tabstaff, fallback, divisions = nil,nil,1
            local measures = {}
            local staff_lines = {}
            for mi, measure in ipairs(children(part,"measure")) do
                local attrs = child(measure,"attributes")
                if attrs then
                    divisions = number(attrs,"divisions",divisions)
                    for _, details in ipairs(children(attrs,"staff-details")) do
                        staff_lines[tonumber(details.attr.number) or 1] = number(details,"staff-lines",staff_lines[tonumber(details.attr.number) or 1])
                    end
                    for _, clef in ipairs(children(attrs,"clef")) do
                        if value(clef,"sign") == "TAB" then tabstaff=tonumber(clef.attr.number) or 1 end
                    end
                end
                local events, missing, cursor, previous, furthest = {},{},0,0,0,0
                for _, item in ipairs(measure.children) do
                    if item.name == "backup" then cursor=cursor-number(item,"duration",0)/divisions
                    elseif item.name == "forward" then cursor=cursor+number(item,"duration",0)/divisions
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
                        if stringno and fret and stringno>=1 and stringno<=6 and fret>=0 and stringno%1==0 and fret%1==0 then
                            fallback=fallback or staff
                            events[#events+1]={time=start, duration=dur, string=stringno, fret=fret, staff=staff}
                        elseif not child(item,"rest") and not child(item,"unpitched") then
                            missing[staff]=true
                        end
                    end
                end
                measures[#measures+1]={number=measure.attr.number or tostring(mi),events=events,missing=missing,duration=furthest}
            end
            local staff=tabstaff or fallback
            local found=false
            if staff and (not staff_lines[staff] or staff_lines[staff]==6) then
                for _,m in ipairs(measures) do
                    local filtered={}
                    for _,e in ipairs(m.events) do if e.staff==staff then filtered[#filtered+1]=e; found=true end end
                    m.events=filtered
                end
            end
            if found then
                local problem
                for _,m in ipairs(measures) do
                    if m.missing[staff] then problem="Falta corda ou casa no compasso "..m.number.."."; break end
                end
                if problem then
                    first_error = first_error or problem
                else
                    choices[#choices+1]={title=title, measures=measures, has_tab=tabstaff~=nil}
                end
            end
        end
        for _, score in ipairs(choices) do if score.has_tab then return score end end
        if choices[1] then return choices[1] end
        error(first_error or "Nenhuma tablatura de seis cordas com corda e casa foi encontrada.")
    end)
    if ok then return result end
    return nil, tostring(result):gsub("^.-:%d+: ", "")
end
M._parse = parse
return M
