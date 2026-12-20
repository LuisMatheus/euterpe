local Menu=require('ui/widget/menu')
local UIManager=require('ui/uimanager')
local InputDialog=require('ui/widget/inputdialog')
local ButtonDialog=require('ui/widget/buttondialog')
local InfoMessage=require('ui/widget/infomessage')
local Screen=require('device').screen
local FS=require('libraryfs')
local M={}
local function notice(s) UIManager:show(InfoMessage:new{text=s}) end
function M.show(root,open,exit,onclose)
 local fs,err=FS.new(root)
 if not fs then notice(err); onclose(); return end
 local current=fs:inside(G_reader_settings:readSetting('euterpe_last_folder') or '') or fs.root
 local selected,selecting={},false
 local menu
 local back_match
 local function save() G_reader_settings:saveSetting('euterpe_last_folder',current) end
 local function dialog(title,buttons)
  local d
  for _,row in ipairs(buttons) do for _,b in ipairs(row) do local fn=b.callback; b.callback=function() UIManager:close(d); if fn then fn() end end end end
  d=ButtonDialog:new{title=title,buttons=buttons}; UIManager:show(d)
 end
 local refresh
 local function input(title,initial,action)
  local d
  d=InputDialog:new{title=title,input=initial or '',buttons={{{text='Cancelar',callback=function() UIManager:close(d) end},{text='Confirmar',is_enter_default=true,callback=function()
   local value=d:getInputText();local ok,e=action(value);if not ok then notice(e);return end
   UIManager:close(d);refresh()
  end}}}}
  UIManager:show(d);d:onShowKeyboard()
 end
 local function count() local n=0;for _ in pairs(selected) do n=n+1 end;return n end
 local function choose_folder(path)
  if not fs:inside(path) then notice('Pasta indisponível.');return end
  local previous=current
  if previous and previous:match('^(.*)/[^/]+$')==path then back_match=previous end
  current=path;save();refresh()
 end
 local function move_selected()
  local n=count();if n==0 then notice('Selecione músicas para mover.');return end
  local failed={};local moved=0
  for source in pairs(selected) do
   local ok,e=fs:move(source,current)
   if ok then selected[source]=nil;moved=moved+1 else failed[#failed+1]=source:match('([^/]+)$')..' — '..e end
  end
  if count()==0 then selecting=false end
  refresh();notice('Músicas movidas: '..moved..(#failed>0 and '\nNão movidas:\n'..table.concat(failed,'\n') or ''))
 end
 local function organize()
  local sha=require('ffi/sha2')
  local lfs=require('libs/libkoreader-lfs')
  local plan={}
  for _,example in ipairs(require('demo_manifest')) do
   local path=fs.root..'/'..example.name
   if lfs.symlinkattributes(path,'mode')=='file' and lfs.attributes(path,'size')<=16*1024*1024 then
    local f=io.open(path,'rb');local data=f and f:read('*a');if f then f:close() end
    if data and sha.sha256(data)==example.hash then plan[#plan+1]=example end
   end
  end
  if #plan==0 then notice('Nenhum exemplo original encontrado na pasta principal.');return end
  local lines={};for _,e in ipairs(plan) do lines[#lines+1]=e.name..' → '..e.folder end
  dialog('Organizar exemplos?\n'..table.concat(lines,'\n'),{{{text='Cancelar'},{text='Organizar',callback=function()
   local moved,fail=0,{}
   for _,e in ipairs(plan) do
    local dest=fs.root..'/'..e.folder
    if not fs:inside(dest) then local ok,problem=fs:create(fs.root,e.folder);if not ok then fail[#fail+1]=e.name..' — '..problem end end
    if fs:inside(dest) then local ok,problem=fs:move(fs.root..'/'..e.name,dest);if ok then moved=moved+1 else fail[#fail+1]=e.name..' — '..problem end end
   end
   refresh();notice('Exemplos movidos: '..moved..(#fail>0 and '\nNão movidos:\n'..table.concat(fail,'\n') or ''))
  end}}})
 end
 local function options()
  local rows={{{text='Nova pasta',callback=function() input('Nova pasta','',function(value) return fs:create(current,value) end) end}},
    {{text=selecting and ('Mover para cá ('..count()..')') or 'Selecionar músicas',callback=function() if selecting then move_selected() else selecting=true;refresh() end end}},
    {{text=selecting and 'Cancelar seleção' or 'Pasta principal',callback=function() if selecting then selected={};selecting=false;refresh() else choose_folder(fs.root) end end}},
    {{text='Organizar exemplos',callback=organize}},
    {{text='Atualizar biblioteca',callback=function() refresh() end}},{{text='Sair',callback=exit}},{{text='Fechar'}}}
  dialog('Biblioteca',rows)
 end
 refresh=function()
  current=fs:inside(current) or fs.root;save()
  local entries,e=fs:list(current);if not entries then notice(e);current=fs.root;entries=fs:list(current) or {} end
  local items={{text='☰  Opções',callback=options}}
  if current~=fs.root then items[#items+1]={text='‹  Voltar',callback=function() choose_folder(current:match('^(.*)/[^/]+$')) end} end
  if selecting then items[#items+1]={text='Mover para cá ('..count()..')',callback=move_selected} end
  for _,entry in ipairs(entries) do
   local item=entry
   items[#items+1]={path=item.path,text=(item.kind=='directory' and '▸  ' or (selected[item.path] and '☑  ' or '♫  '))..item.name,entry=item,callback=function()
    if item.kind=='directory' then choose_folder(item.path) elseif selecting then selected[item.path]=not selected[item.path] or nil;refresh() else open(item.path) end
   end}
  end
  if #entries==0 then items[#items+1]={text='Pasta vazia',select_enabled=false} end
  if menu then menu:switchItemTable(nil,items,back_match and nil or -1,back_match and {path=back_match} or nil,current:sub(#fs.root+1)=='' and 'Euterpe' or 'Euterpe'..current:sub(#fs.root+1));back_match=nil
  else menu=Menu:new{title='Euterpe — Biblioteca',show_path=true,subtitle='Euterpe',width=Screen:getWidth(),item_table=items}
   local parent=menu.onCloseWidget;menu.onCloseWidget=function(widget) onclose();parent(widget) end
   menu.onMenuHold=function(_,row)
    local entry=row.entry;if not entry then return true end
    local buttons={}
    if entry.kind=='file' then
     buttons[#buttons+1]={{text='Abrir',callback=function() open(entry.path) end}}
     buttons[#buttons+1]={{text='Mover',callback=function() selected={[entry.path]=true};selecting=true;refresh();notice('Escolha a pasta de destino e toque em Mover para cá.') end}}
     buttons[#buttons+1]={{text='Selecionar músicas',callback=function() selected[entry.path]=true;selecting=true;refresh() end}}
    end
    buttons[#buttons+1]={{text='Renomear',callback=function()
     local stem,ext=entry.name:match('^(.*)(%.[^.]+)$');if entry.kind=='directory' then stem,ext=entry.name,'' end
     input('Renomear',stem or entry.name,function(value) return fs:move(entry.path,current,value..(ext or '')) end)
    end}}
    buttons[#buttons+1]={{text='Cancelar'}};dialog(entry.name,buttons);return true
   end
   local oldclose=menu.onClose;menu.onClose=function(widget) if current~=fs.root then choose_folder(current:match('^(.*)/[^/]+$'));return true end;return oldclose(widget) end
   UIManager:show(menu);refresh()
  end
 end
 refresh()
 return menu
end
return M
