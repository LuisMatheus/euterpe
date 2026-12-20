local lfs=require('libs/libkoreader-lfs')
local util=require('ffi/util')
local sort=require('sort')
local M={}
local function safe_name(name)
    return type(name)=='string' and name~='' and name~='.' and name~='..' and not name:find('[%z\1-\31/\\:*?"<>|]') and not name:match('[%. ]$')
end
function M.new(root)
    local resolved=util.realpath(root)
    if not resolved or lfs.attributes(resolved,'mode')~='directory' then return nil,'Pasta Euterpe indisponível.' end
    return setmetatable({root=resolved},{__index=M})
end
function M:inside(path)
    local actual=util.realpath(path)
    return actual and (actual==self.root or actual:sub(1,#self.root+1)==self.root..'/') and actual or nil
end
function M:list(path)
    path=self:inside(path)
    if not path or lfs.attributes(path,'mode')~='directory' then return nil,'Pasta indisponível.' end
    local ok,iter,obj=pcall(lfs.dir,path)
    if not ok then return nil,'Não foi possível ler a pasta.' end
    local dirs,files={},{}
    for name in iter,obj do
        if name~='.' and name~='..' and name:sub(1,1)~='.' then
            local full=path..'/'..name
            local kind=lfs.symlinkattributes(full,'mode')
            if kind=='directory' then dirs[#dirs+1]={name=name,path=full,kind=kind}
            elseif kind=='file' and (name:lower():match('%.musicxml$') or name:lower():match('%.xml$') or name:lower():match('%.mxl$')) then files[#files+1]={name=name,path=full,kind=kind} end
        end
    end
    local cmp=sort.natsort_cmp()
    local function compare(a,b) return cmp(a.name,b.name) end
    table.sort(dirs,compare);table.sort(files,compare)
    for _,item in ipairs(files) do dirs[#dirs+1]=item end
    return dirs
end
function M:create(dir,name)
    dir=self:inside(dir)
    if not dir or not safe_name(name) then return nil,'Nome ou pasta inválida.' end
    local path=dir..'/'..name
    if lfs.symlinkattributes(path) then return nil,'Já existe um arquivo ou pasta com esse nome.' end
    local ok,err=lfs.mkdir(path)
    if not ok then return nil,'Não foi possível criar a pasta: '..tostring(err) end
    return path
end
function M:move(source,dir,name)
    local resolved=self:inside(source)
    dir=self:inside(dir)
    if not resolved or not dir or resolved==self.root or lfs.symlinkattributes(source,'mode')=='link' or lfs.attributes(dir,'mode')~='directory' then return nil,'Arquivo ou pasta indisponível.' end
    name=name or source:match('([^/]+)$')
    if not safe_name(name) then return nil,'Nome inválido.' end
    local target=dir..'/'..name
    if target==resolved then return nil,'O arquivo já está nessa pasta.' end
    if lfs.symlinkattributes(target) then return nil,'Já existe um arquivo ou pasta com esse nome.' end
    if lfs.attributes(resolved,'mode')=='directory' and (dir==resolved or dir:sub(1,#resolved+1)==resolved..'/') then return nil,'Não é possível mover uma pasta para dentro dela mesma.' end
    local ok,err=os.rename(resolved,target)
    if not ok then return nil,'Não foi possível mover: '..tostring(err) end
    require('songstate').move(resolved,target)
    return target
end
M.safe_name=safe_name
return M
