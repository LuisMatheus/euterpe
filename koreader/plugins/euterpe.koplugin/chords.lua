-- Chord names are emitted only for an unambiguous complete pitch-class set.
local M={}
local sharp={'C','C♯','D','D♯','E','F','F♯','G','G♯','A','A♯','B'}
local defaults={[4]={43,38,33,28},[5]={43,38,33,28,23},[6]={64,59,55,50,45,40}}
local forms={
 {suffix='5',intervals={0,7}}, {suffix='',intervals={0,4,7}}, {suffix='m',intervals={0,3,7}},
 {suffix='7',intervals={0,4,7,10}}, {suffix='maj7',intervals={0,4,7,11}}, {suffix='m7',intervals={0,3,7,10}},
 {suffix='sus2',intervals={0,2,7}}, {suffix='sus4',intervals={0,5,7}},
}
function M.name(notes,tuning,count)
 local voices={}
 for _,note in ipairs(notes or {}) do
  if not (note.rhythm and note.rhythm.grace) then
   local voice=note.rhythm and note.rhythm.voice or '1'
   voices[voice]=voices[voice] or {};voices[voice][#voices[voice]+1]=note
  end
 end
 local result={}
 for voice,items in pairs(voices) do
  local pcs={};local positions={};local bass
  for _,note in ipairs(items) do
   if note.string and note.fret and not note.muted then
    local open=tuning and tuning[note.string] or (defaults[count or 6] or defaults[6])[note.string]
    local midi=open and open+note.fret+(tuning and tuning.capo or 0)
    if midi then pcs[midi%12]=true;bass=not bass and midi or math.min(bass,midi);positions[note.string]={fret=note.fret,fingering=note.fingering} end
   end
  end
  local n=0;for _ in pairs(pcs) do n=n+1 end
  local matches={}
  for root=0,11 do for _,form in ipairs(forms) do
   if n==#form.intervals then
    local valid=true;for _,interval in ipairs(form.intervals) do if not pcs[(root+interval)%12] then valid=false;break end end
    if valid then matches[#matches+1]={root=root,suffix=form.suffix} end
   end
  end end
  if #matches==1 then
   local match=matches[1];local label=sharp[match.root+1]..match.suffix
   if bass and bass%12~=match.root then label=label..'/'..sharp[bass%12+1] end
   result[#result+1]={label=label,voice=voice,positions=positions,string_count=count or 6}
  elseif #matches>1 and #matches<=4 then
   local labels={}
   for _,match in ipairs(matches) do labels[#labels+1]=sharp[match.root+1]..match.suffix end
   result[#result+1]={label=table.concat(labels,' ou '),voice=voice,positions=positions,string_count=count or 6,ambiguous=true}
  elseif n>=2 then
   result[#result+1]={label='Acorde não identificado',voice=voice,positions=positions,string_count=count or 6,unknown=true}
  end
 end
 table.sort(result,function(a,b) return a.voice<b.voice end)
 return result
end
function M.label(h)
 if not h.root then return nil end
 local accidental=({[-2]='𝄫',[-1]='♭',[0]='',[1]='♯',[2]='𝄪'})[h.alter or 0] or ''
 local bass=h.bass and ('/'..h.bass..(({[-1]='♭',[0]='',[1]='♯'})[h.bass_alter or 0] or '')) or ''
 return h.root..accidental..(h.kind or '')..bass
end
function M.frame_shape(frame)
 local out={positions={},string_count=frame.strings or 6,first_fret=frame.first_fret,frets=frame.frets,barres={}}
 local active={}
 for _,note in ipairs(frame.notes or {}) do
  if note.string then
   out.positions[note.string]={fret=note.fret,fingering=note.fingering}
   if note.barre=='start' then active[note.fret]=note.string
   elseif note.barre=='stop' and active[note.fret] then
    out.barres[#out.barres+1]={first=active[note.fret],last=note.string,fret=note.fret}
    active[note.fret]=nil
   end
  end
 end
 return out
end
function M.shape(notes,voice,count)
 local positions={}
 for _,note in ipairs(notes or {}) do
  if note.string and (not voice or (note.rhythm and note.rhythm.voice or '1')==voice) then
   positions[note.string]={fret=note.fret,muted=note.muted,fingering=note.fingering}
  end
 end
 return {positions=positions,string_count=count or 6}
end
return M
