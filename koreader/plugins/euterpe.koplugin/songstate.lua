-- Per-song state follows files moved from the Euterpe library.
local M={}
local key='euterpe_song_state'
function M.get(path)
    local all=G_reader_settings:readSetting(key) or {}
    return all[path] or {}
end
function M.put(path,state)
    local all=G_reader_settings:readSetting(key) or {}
    all[path]=state
    G_reader_settings:saveSetting(key,all)
end
function M.move(source,target)
    if not G_reader_settings then return end
    local all=G_reader_settings:readSetting(key) or {}
    local moves={}
    for path,state in pairs(all) do
        if path==source or path:sub(1,#source+1)==source..'/' then
            moves[#moves+1]={old=path,new=target..path:sub(#source+1),state=state}
        end
    end
    for _,move in ipairs(moves) do all[move.old]=nil end
    for _,move in ipairs(moves) do all[move.new]=move.state end
    if #moves>0 then G_reader_settings:saveSetting(key,all) end
end
return M
