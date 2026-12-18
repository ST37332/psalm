-- Standalone Lua 5.1 rendering checks; first argument is absolute repo path.
local root = assert(arg[1], 'expected absolute repository path'):gsub('\\', '/')
local function noop() end
local function translate(source)
    local out, i = {}, 1
    while i <= #source do
        local ch, pair = source:sub(i,i), source:sub(i,i+1)
        local start = pair == '--' and i + 2 or i
        local equals = source:sub(start):match('^%[(=*)%[')
        if equals then
            local closing = ']' .. equals .. ']'
            local last = assert(source:find(closing,start+#equals+2,true))+#closing-1
            out[#out+1],i = source:sub(i,last),last+1
        elseif pair == '--' or pair == '//' then
            local last = source:find('\n',i,true) or #source
            out[#out+1],i = '--' .. source:sub(i+2,last),last+1
        elseif ch == '"' or ch == "'" then
            local last = i+1
            while last <= #source do
                local current = source:sub(last,last)
                if current == '\\' then last = last+2
                elseif current == ch then break
                else last = last+1 end
            end
            out[#out+1],i = source:sub(i,last),last+1
        elseif pair == '!=' or pair == '&&' or pair == '||' then
            out[#out+1] = ({['!=']='~=', ['&&']=' and ', ['||']=' or '})[pair]
            i = i+2
        elseif ch == '!' then out[#out+1],i = ' not ',i+1
        else out[#out+1],i = ch,i+1 end
    end
    return table.concat(out)
end
local function loadSource(path,env)
    local file = assert(io.open(root .. '/' .. path,'rb'))
    local source = file:read('*a'); file:close()
    local chunk = assert(loadstring(translate(source),'@' .. path))
    setfenv(chunk,env); chunk()
end
local passed = 0
local function test(name,fn)
    fn(); passed = passed+1; print('PASS ' .. name)
end
local function environment(windows)
    local env = setmetatable({}, {__index=_G})
    local state = {alive=true, salary=25, job='Citizen', height=1080, colors=0, sizes=0, health=100, draws={}, grades={}, platform=0}
    env.Color = function(r,g,b,a) state.colors=state.colors+1; return {r=r,g=g,b=b,a=a or 255} end
    env.Psalm = {fonts={generation=1}, Fonts={DIN_Pro_32_Shadow='shadow'}, Color={whitesmoke=env.Color(245,245,245),dimgray=env.Color(105,105,105)}, Util={GetMaterial=function(_,name) return name end,DrawText=noop}}
    env.GM = {}
    env.hook = {callbacks={}, Add=function(event,id,fn) env.hook.callbacks[event .. ':' .. id]=fn end,Run=noop}
    env.surface = {SetFont=noop, SetTextPos=noop, SetTextColor=noop, DrawOutlinedRect=noop, DrawText=noop, SetMaterial=noop, DrawTexturedRect=noop, CreateFont=noop}
    env.surface.GetTextSize = function(text) state.sizes=state.sizes+1; return #text*state.height/1080*env.Psalm.fonts.generation,14*state.height/1080 end
    env.surface.DrawRect = function(x,y,w,h) state.draws[#state.draws+1]={x,y,w,h} end
    env.surface.SetDrawColor = function(r,g,b,a)
        if type(r)=='table' then g,b,a,r=r.g,r.b,r.a,r.r end
        state.lastColor={r=r,g=g,b=b,a=a or 255}
    end
    env.ScrW=function() return 1920 end; env.ScrH=function() return state.height end
    env.math=setmetatable({Clamp=function(v,lo,hi) return math.max(lo,math.min(hi,v)) end},{__index=math})
    env.system={IsWindows=function() state.platform=state.platform+1; return windows end}
    env.DrawColorModify=function(t)
        state.grades[#state.grades+1]=t
        assert(t['$pp_colour_colour']==0.77)
        assert(t['$pp_colour_brightness']==(windows and -0.02 or 0))
        assert(t['$pp_colour_contrast']==(windows and 1.2 or 1))
    end
    env.render={UpdateScreenEffectTexture=noop,SetMaterial=noop,DrawScreenQuad=noop}
    local player={Alive=function() return state.alive end,Health=function() return state.health end,GetMaxHealth=function() return 100 end,GetJobSalary=function() return state.salary end,GetJobName=function() return state.job end}
    env.LocalPlayer=function() return player end
    env.Material=function(name) return name end
    env.draw={SimpleText=noop}; env.vgui={Register=function(_,panel) env.panel=panel end}
    return env,state
end
test('HUD cache is bounded and salary/job updates invalidate independently',function()
    local env,s=environment(true); loadSource('gamemode/schema/addons/base/gui/cl_hud.lua',env)
    local paint=env.hook.callbacks['HUDPaint:PaintOurHud']
    for i=1,100 do paint() end
    assert(s.sizes==2,'unchanged HUD should measure exactly two labels')
    s.salary=100; paint(); assert(s.sizes==3)
    s.job='Overwatch'; paint(); assert(s.sizes==4)
    s.alive=false; s.salary=200; paint(); assert(s.sizes==4)
    s.alive=true; paint(); assert(s.sizes==5)
    paint(); assert(s.sizes==5)
end)
test('HUD measurement cache invalidates on resolution and font generation',function()
    local env,s=environment(true); loadSource('gamemode/schema/addons/base/gui/cl_hud.lua',env)
    local paint=env.hook.callbacks['HUDPaint:PaintOurHud']
    paint(); local before=s.draws[#s.draws][3]
    s.height=720
    env.hook.callbacks['OnScreenSizeChanged:Psalm.Hud.ResetTextSize']()
    paint(); assert(s.sizes==4)
    assert(s.draws[#s.draws][3]<before,'resized text background did not shrink')
    env.Psalm.fonts.generation=env.Psalm.fonts.generation+1
    paint(); assert(s.sizes==6)
    assert(s.draws[#s.draws][3]>before,'font refresh did not update measured background')
    paint(); assert(s.sizes==6)
end)
test('colorModify retains identity and values without per-frame platform calls',function()
    for _,windows in ipairs({true,false}) do
        local env,s=environment(windows); loadSource('gamemode/schema/addons/base/gui/cl_hud.lua',env)
        local platformAtLoad=s.platform
        for i=1,100 do env.GM:RenderScreenspaceEffects() end
        for i=2,#s.grades do assert(s.grades[i]==s.grades[1],'grading table allocated again') end
        assert(s.platform==platformAtLoad,'platform queried in render hot path')
    end
end)
test('psImage preserves caller colors and paints without Color allocations',function()
    local env,s=environment(true); loadSource('gamemode/framework/ui/controls/cl_image.lua',env)
    local function same(c,r,g,b,a) assert(c.r==r and c.g==g and c.b==b and c.a==a,'caller Color mutated') end
    for _,active in ipairs({true,false}) do for _,down in ipairs({true,false}) do for _,hovered in ipairs({true,false}) do for _,custom in ipairs({true,false}) do
        local color={r=20,g=30,b=40,a=1}; local activeColor={r=111,g=112,b=113,a=12}; local glow={r=50,g=60,b=70,a=2}
        local panel=setmetatable({active=active,drawColor=custom and color,activeColor=custom and activeColor,glowColor=glow,image='icon',IsDown=function() return down end,IsHovered=function() return hovered end},{__index=env.panel})
        local allocations=s.colors
        panel:Paint(80,90)
        assert(s.colors==allocations,'psImage allocated Color in Paint')
        local expected=active and (custom and activeColor or {r=235,g=235,b=235}) or (custom and color or env.Psalm.Color.whitesmoke)
        assert(s.lastColor.r==expected.r and s.lastColor.g==expected.g and s.lastColor.b==expected.b)
        assert(s.lastColor.a==(active and 255 or down and 255 or hovered and 200 or 100))
        same(color,20,30,40,1); same(activeColor,111,112,113,12); same(glow,50,60,70,2)
        same(env.Psalm.Color.whitesmoke,245,245,245,255); same(env.Psalm.Color.dimgray,105,105,105,255)
    end end end end
end)
print('PASS ' .. passed .. ' rendering regression checks')