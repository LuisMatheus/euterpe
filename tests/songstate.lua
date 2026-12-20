local data={}
G_reader_settings={readSetting=function(_,key) return data[key] end,saveSetting=function(_,key,value) data[key]=value end}
local state=require('songstate')
state.put('/music/a/test.xml',{instrument='P2',bookmarks={{measure=5,time=1,name='Solo'}}})
state.put('/music/ab/test.xml',{instrument='P1'})
state.move('/music/a','/music/b')
assert(state.get('/music/b/test.xml').bookmarks[1].measure==5)
assert(state.get('/music/b/test.xml').instrument=='P2')
assert(state.get('/music/ab/test.xml').instrument=='P1')
assert(not state.get('/music/a/test.xml').instrument)
print('Marcadores e instrumento acompanham movimentos de pastas')
