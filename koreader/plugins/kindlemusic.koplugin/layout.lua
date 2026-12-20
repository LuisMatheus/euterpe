-- Arrange whole bars when possible. Split only between simultaneous-note groups.
local M = {}
function M.paginate(score, width, height, font)
    local margin = math.floor(font * 1.4)
    local gap = math.floor(font * 1.3)
    local available = math.max(font * 6, width - 2 * margin)
    local lineheight = gap * 5 + font * 2.5
    local rows = math.max(1, math.floor((height - font * 8) / lineheight))
    local pages, lines, line, used = {}, {}, {}, 0
    local function pushline()
        if #line == 0 then return end
        lines[#lines+1] = line
        line, used = {}, 0
        if #lines >= rows then pages[#pages+1] = lines; lines = {} end
    end
    for mi, m in ipairs(score.measures) do
        local groups, bytime = {}, {}
        for _, event in ipairs(m.events) do
            local group = bytime[event.time]
            if not group then group={time=event.time, notes={}}; bytime[event.time]=group; groups[#groups+1]=group end
            group.notes[#group.notes+1]=event
        end
        table.sort(groups, function(a,b) return a.time<b.time end)
        local first=1
        repeat
            local last=first-1
            local partwidth=font*2.5
            while last<#groups and partwidth+font*1.8<=available do
                partwidth=partwidth+font*1.8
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
    return pages, {margin=margin,gap=gap,lineheight=lineheight}
end
return M
