-- Read compressed MusicXML without extracting files to the filesystem.
local xml = require("musicxml")
local M = {}
local LIMIT = 16 * 1024 * 1024
local function quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function entry(path, name)
    if path:find("%z") or name:find("%z") then return nil, "Nome de arquivo inválido." end
    local pipe = io.popen("unzip -p " .. quote(path) .. " " .. quote(name) .. " 2>/dev/null", "r")
    if not pipe then return nil, "Não foi possível abrir o arquivo compactado." end
    local data = pipe:read(LIMIT+1)
    pipe:close()
    if not data or #data==0 then return nil, "Arquivo compactado inválido ou incompleto." end
    if #data>LIMIT then return nil, "Arquivo MusicXML muito grande." end
    return data
end
function M.read(path)
    local container, err = entry(path, "META-INF/container.xml")
    if not container then return nil, err end
    local ok, root = pcall(xml._parse, container)
    if not ok or root.name ~= "container" then return nil, "Manifesto MXL inválido." end
    local function find(node)
        if node.name == "rootfile" then return node.attr["full-path"] end
        for _, c in ipairs(node.children) do local result=find(c); if result then return result end end
    end
    local rootpath=find(root)
    if not rootpath or rootpath=="" then return nil, "O MXL não indica o MusicXML principal." end
    return entry(path, rootpath)
end
return M
