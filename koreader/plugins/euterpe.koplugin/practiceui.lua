local UIManager=require('ui/uimanager')
local ButtonDialog=require('ui/widget/buttondialog')
local SpinWidget=require('ui/widget/spinwidget')
local InfoMessage=require('ui/widget/infomessage')
local time=require('ui/time')
local practice=require('practice')
local timing=require('timing')
local songstate=require('songstate')
local M={}

function M.install(Viewer)
    function Viewer:practiceState()
        if not self.practice_state then
            local state=songstate.get(self.path)
            self.practice_state=(state.practice or {})[self.score.part_id] or {percent=100,selection='note',indicator='note'}
        end
        return self.practice_state
    end
    function Viewer:savePractice()
        local state=songstate.get(self.path)
        state.practice=state.practice or {}
        state.practice[self.score.part_id]=self:practiceState()
        songstate.put(self.path,state)
    end
    function Viewer:pausePractice(discard)
        if self.practice_task then UIManager:unschedule(self.practice_task); self.practice_task=nil end
        if self.practice_active and self.practice_deadline then
            self.practice_remaining=math.max(0,time.to_number(self.practice_deadline-time.now()))
        end
        self.practice_active=false
        if discard then self.practice_resume=nil; self.practice_remaining=nil; self.practice_cursor=nil; self.practice_count=nil; self.practice_reset_deadline=nil end
    end
    function Viewer:selectPractice(pos)
        if not self.practice_select then return false end
        if not pos then return true end
        local state=self:practiceState()
        local closest,dist
        for _,p in ipairs(self.practice_points or {}) do
            if pos.y>=p.y1 and pos.y<=p.y2 then
                local delta=math.abs(pos.x-p.x)
                if not dist or delta<dist then closest,dist=p,delta end
            end
        end
        if not closest then self.practice_message='Toque em uma nota ou pausa.'; UIManager:setDirty(self,'ui'); return true end
        local point={measure=closest.measure,time=state.selection=='measure' and 0 or closest.time}
        local prior=state[self.practice_select]
        state[self.practice_select]=point
        if state.a and state.b and practice.compare(state.a,state.b)>0 then
            state[self.practice_select]=prior
            self.practice_message='A deve vir antes de B. Toque novamente.'
            UIManager:setDirty(self,'ui'); return true
        end
        self.practice_message=(self.practice_select=='a' and 'A' or 'B')..' marcado no compasso '..tostring(point.measure)
        self:savePractice()
        self.practice_select=nil
        UIManager:setDirty(self,'ui')
        return true
    end
    function Viewer:practicePage(measure,position)
        local function contains(page)
            for _,line in ipairs(page) do for _,fragment in ipairs(line) do
                if fragment.measure==measure and position>=fragment.start_time and (position<fragment.end_time or (fragment.last and position==fragment.end_time)) then return true end
            end end
        end
        if self.pages[self.page] and contains(self.pages[self.page]) then return self.page end
        for index,page in ipairs(self.pages) do if contains(page) then return index end end
    end
    function Viewer:startPractice()
        self:pauseAutoturn(true)
        if self.practice_resume then
            self.practice_active=true
            local task=self.practice_resume
            self.practice_task=task
            self.practice_deadline=time.now()+time.s(self.practice_remaining or 0)
            if self.practice_reset_deadline then self.practice_reset_deadline(self.practice_deadline) end
            UIManager:schedule(self.practice_deadline,task)
            return
        end
        local state=self:practiceState()
        local steps,err=practice.steps(self.score.measures,state.a,state.b,state.selection=='measure',self.reading_options.bpm,state.percent)
        if not steps or #steps==0 then UIManager:show(InfoMessage:new{text=err or 'O trecho está vazio.'}); return end
        self.practice_active=true
        self.practice_turns=0
        local index=1
        local count=0
        local beat=0
        local deadline=time.now()
        self.practice_reset_deadline=function(value) deadline=value end
        local function schedule(delay,fn)
            deadline=deadline+time.s(delay)
            self.practice_deadline=deadline
            self.practice_resume=fn
            self.practice_task=fn
            UIManager:schedule(deadline,fn)
        end
        local advance
        local function prepare()
            if not self.practice_active then return end
            local page=self:practicePage(state.a.measure,state.a.time)
            if page then self.page=page end
            self.practice_cursor=nil
            local meter=self.score.measures[state.a.measure].time_signature or {}
            local beats=tonumber(meter.beats) or 4
            local unit=tonumber(meter.beat_type) or 4
            local bars=self.reading_options.count_in
            if bars==nil then bars=1 end
            count=math.max(0,math.floor(bars*beats))
            beat=0
            local function tick()
                if not self.practice_active then return end
                if beat>=count then self.practice_count=nil; UIManager:setDirty(self,'ui'); advance(); return end
                beat=beat+1
                self.practice_count={beat=((beat-1)%beats)+1,beats=beats,bar=math.floor((beat-1)/beats)+1,bars=bars,bpm=steps[1].bpm}
                UIManager:setDirty(self,'ui')
                schedule((4/unit)*60/steps[1].bpm,tick)
            end
            tick()
        end
        advance=function()
            if not self.practice_active then return end
            local step=steps[index]
            if not step then
                self.practice_turns=self.practice_turns+1
                index=1
                prepare()
                return
            end
            local tempo_changed=not self.practice_cursor or self.practice_cursor.bpm~=step.bpm
            self.practice_cursor={measure=step.measure,time=step.time,bpm=step.bpm}
            local page=self:practicePage(step.measure,step.time)
            local changed=page and page~=self.page
            if page then self.page=page end
            self:updatePlaybackCursor(changed or tempo_changed)
            index=index+1
            schedule(step.seconds,advance)
        end
        local page=self:practicePage(state.a.measure,state.a.time)
        if page then self.page=page end
        prepare()
    end
    function Viewer:togglePracticeBar()
        local measure,position=self:anchor()
        self.practice_bar=not self.practice_bar
        if not self.practice_bar and self.practice_original_font then
            self.font=self.practice_original_font
            self.practice_original_font=nil
        end
        self.practice_select=nil
        self:repaginate(measure,position)
        UIManager:setDirty(self,'ui')
        return true
    end
    function Viewer:practiceAction(action)
        local state=self:practiceState()
        if action=='a' or action=='b' then
            self:pausePractice(true)
            self.practice_select=action
            self.practice_message='Toque na nota ou compasso para marcar '..action:upper()
        elseif action=='clear' then
            self:pausePractice(true); state.a=nil; state.b=nil; self.practice_select=nil; self.practice_message=nil; self:savePractice()
        elseif action=='settings' then self:showPractice(); return true
        elseif action=='play' then
            if self.practice_active then self:pausePractice()
            elseif state.a and state.b then self:startPractice()
            else self.practice_message='Marque A e B para iniciar.' end
        elseif action=='stop' then self:pausePractice(true)
        elseif action=='less' or action=='more' then
            self:pausePractice(true)
            state.percent=math.max(25,math.min(200,(state.percent or 100)+(action=='less' and -5 or 5)))
            self:savePractice()
        end
        UIManager:setDirty(self,'ui'); return true
    end
    function Viewer:showPractice()
        self:pauseAutoturn()
        self:pausePractice()
        local state=self:practiceState()
        local function pos(p) return p and (tostring(p.measure)..' / '..tostring(p.time+1)) or '—' end
        local dialog
        local function close() UIManager:close(dialog) end
        local function select(which) close(); self:practiceAction(which) end
        local function speed()
            close()
            UIManager:show(SpinWidget:new{title_text='Velocidade (%)',value=state.percent or 100,value_min=25,value_max=200,value_step=5,callback=function(w)
                self:pausePractice(true); state.percent=w.value; self:savePractice(); self:showPractice()
            end})
        end
        local function bpmSpeed()
            local start=state.a
            local bpm=start and timing.at(self.score.measures,start.measure,start.time,self.reading_options.bpm)
            if not bpm then UIManager:show(InfoMessage:new{text='Marque o início e informe o BPM manual se a música não tiver andamento.'}); return end
            close()
            UIManager:show(SpinWidget:new{title_text='BPM inicial do treino',value=math.floor(bpm*(state.percent or 100)/100+.5),value_min=math.max(1,math.ceil(bpm*.25)),value_max=math.floor(bpm*2),value_step=1,callback=function(w)
                self:pausePractice(true);state.percent=math.max(25,math.min(200,math.floor(w.value/bpm*100+.5)));self:savePractice();self:showPractice()
            end})
        end
        dialog=ButtonDialog:new{title='Treino  A '..pos(state.a)..'  B '..pos(state.b)..'  ·  '..(state.percent or 100)..'%',buttons={
            {{text='Marcar A',callback=function() select('a') end},{text='Marcar B',callback=function() select('b') end}},
            {{text='Limpar',callback=function() self:pausePractice(true); state.a=nil;state.b=nil;self:savePractice();close();self:showPractice() end},
             {text=state.selection=='measure' and 'Por compasso ✓' or 'Por nota ✓',callback=function() self:pausePractice(true);state.selection=state.selection=='measure' and 'note' or 'measure';state.a=nil;state.b=nil;self:savePractice();close();self:showPractice() end}},
            {{text='Velocidade',callback=speed},{text=state.indicator=='measure' and 'Indicador: compasso' or 'Indicador: nota',callback=function() state.indicator=state.indicator=='measure' and 'note' or 'measure';self:savePractice();close();self:showPractice() end}},
            {{text='Ajustar BPM inicial',callback=bpmSpeed}},
            {{text=self.practice_active and 'Pausar' or (self.practice_resume and 'Retomar' or 'Iniciar'),callback=function() close();if self.practice_active then self:pausePractice() else self:startPractice() end;UIManager:setDirty(self,'ui') end},
             {text='Parar',callback=function() self:pausePractice(true);close();UIManager:setDirty(self,'ui') end}},
            {{text='Fechar',callback=close}},
        }}
        UIManager:show(dialog)
    end
end
return M
