--==================================================================
--  PORTAL GUN :: FENDA DIMENSIONAL (estilo Fortnite)
--  LocalScript / Executor (Delta - Mobile) | 100% client-side
--  Cola e executa. A arma aparece na mao e um botao 🌀 na tela.
--==================================================================

local CFG = {
    ALTURA       = 22,    -- altura da fenda
    LARGURA      = 9,     -- largura da fenda
    FITAS        = 16,    -- fitas de luz que sobem
    DURACAO      = 20,    -- segundos aberta (0 = fica pra sempre)
    ALCANCE      = 250,
    COOLDOWN     = 1.2,
    MAX_FENDAS   = 2,
    TECLA_PC     = Enum.KeyCode.K,
    NUCLEO       = Color3.fromRGB(255,255,235),
    OURO         = Color3.fromRGB(255,176,26),
    LARANJA      = Color3.fromRGB(255,110,10),
    VERDE        = Color3.fromRGB(150,255,60),
}

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local FOV0 = cam.FieldOfView

-- limpa execucao anterior
if _G.__PG_LIMPAR then pcall(_G.__PG_LIMPAR) end
local conns, fendas = {}, {}
_G.__PG_LIMPAR = function()
    for _,c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    for _,f in ipairs(fendas) do pcall(function() f:Destroy() end) end
    local o = workspace:FindFirstChild("__PORTALGUN_FX"); if o then o:Destroy() end
    for _,n in ipairs({"Portal Gun"}) do
        local ch = plr.Character
        if ch and ch:FindFirstChild(n) then ch[n]:Destroy() end
        local bp = plr:FindFirstChildOfClass("Backpack")
        if bp and bp:FindFirstChild(n) then bp[n]:Destroy() end
    end
    local pg = (plr:FindFirstChild("PlayerGui") and plr.PlayerGui:FindFirstChild("PortalGunUI"))
    if pg then pg:Destroy() end
    cam.FieldOfView = FOV0
end

local FX = Instance.new("Folder"); FX.Name = "__PORTALGUN_FX"; FX.Parent = workspace

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SND_BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
local SND_PING = "rbxasset://sounds/electronicpingshort.wav"
local SND_HUM  = "rbxasset://sounds/action_falling.mp3"

local function tw(o,t,p,es)
    local i = TweenInfo.new(t, es or Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local k = TweenService:Create(o,i,p); k:Play(); return k
end
local function rnd(a,b) return a + math.random()*(b-a) end
local function som(pai,id,vol,spd,loop)
    local s = Instance.new("Sound")
    s.SoundId = id; s.Volume = vol or 1; s.PlaybackSpeed = spd or 1
    s.Looped = loop or false; s.RollOffMaxDistance = 300; s.Parent = pai
    pcall(function() s:Play() end)
    if not s.Looped then task.delay(6, function() s:Destroy() end) end
    return s
end

--==================== A ARMA ====================
local function novaParte(nome,tam,cor,mat,pai)
    local p = Instance.new("Part")
    p.Name = nome; p.Size = tam; p.Color = cor; p.Material = mat
    p.Anchored = false; p.CanCollide = false; p.Massless = true
    p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
    p.Parent = pai
    return p
end
local function soldar(a,b)
    local w = Instance.new("Weld")
    w.Part0 = a; w.Part1 = b
    w.C0 = a.CFrame:Inverse() * b.CFrame
    w.Parent = a
end

local tool, muzzle, nucleo

local function criarTool()
    local bp = plr:WaitForChild("Backpack")
    if tool then pcall(function() tool:Destroy() end) end

    tool = Instance.new("Tool")
    tool.Name = "Portal Gun"
    tool.ToolTip = "Abre uma fenda no espaco"
    tool.RequiresHandle = true
    tool.CanBeDropped = false

    local h = novaParte("Handle", Vector3.new(0.5,1.0,0.6), Color3.fromRGB(45,45,50), Enum.Material.Metal, tool)
    h.CFrame = CFrame.new(0,0,0)
    local corpo  = novaParte("Corpo",  Vector3.new(0.9,0.9,2.2), CFG.LARANJA, Enum.Material.SmoothPlastic, tool)
    local cano   = novaParte("Cano",   Vector3.new(0.55,0.55,1.4), Color3.fromRGB(235,235,240), Enum.Material.Metal, tool)
    local anel   = novaParte("Anel",   Vector3.new(1.05,1.05,0.25), CFG.OURO, Enum.Material.Neon, tool)
    nucleo       = novaParte("Nucleo", Vector3.new(0.5,0.5,0.5), CFG.NUCLEO, Enum.Material.Neon, tool)
    muzzle       = novaParte("Muzzle", Vector3.new(0.1,0.1,0.1), CFG.OURO, Enum.Material.Neon, tool)
    muzzle.Transparency = 1
    Instance.new("SpecialMesh", nucleo).MeshType = Enum.MeshType.Sphere

    corpo.CFrame  = CFrame.new(0, 0.75, -0.6)
    cano.CFrame   = CFrame.new(0, 0.75, -2.0)
    anel.CFrame   = CFrame.new(0, 0.75, -1.35)
    nucleo.CFrame = CFrame.new(0, 1.35, -0.5)
    muzzle.CFrame = CFrame.new(0, 0.75, -2.85)
    for _,p in ipairs({corpo,cano,anel,nucleo,muzzle}) do soldar(h,p) end

    local lz = Instance.new("PointLight", nucleo)
    lz.Color = CFG.OURO; lz.Brightness = 3; lz.Range = 12

    tool.Parent = bp
    local ch = plr.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if hum then pcall(function() hum:EquipTool(tool) end) end
    return tool
end

--==================== A FENDA ====================
local function abrirFenda(pos, dirOlhar)
    -- chao
    local rpD = RaycastParams.new()
    pcall(function() rpD.FilterType = Enum.RaycastFilterType.Exclude end)
    rpD.FilterDescendantsInstances = {plr.Character, FX}
    local down = workspace:Raycast(pos + Vector3.new(0,6,0), Vector3.new(0,-40,0), rpD)
    local base = down and down.Position or pos

    local H, W = CFG.ALTURA, CFG.LARGURA
    local frente = Vector3.new(dirOlhar.X, 0, dirOlhar.Z)
    if frente.Magnitude < 0.01 then frente = Vector3.new(0,0,-1) end
    frente = frente.Unit

    local hub = Instance.new("Part")
    hub.Name = "FendaHub"; hub.Size = Vector3.new(0.2,0.2,0.2)
    hub.Anchored = true; hub.CanCollide = false; hub.Transparency = 1
    hub.CFrame = CFrame.lookAt(base, base - frente)
    hub.Parent = FX
    table.insert(fendas, hub)

    -- FLASH de impacto
    local flash = Instance.new("Part")
    flash.Shape = Enum.PartType.Ball; flash.Material = Enum.Material.Neon
    flash.Color = CFG.NUCLEO; flash.Anchored = true; flash.CanCollide = false
    flash.Size = Vector3.new(1,1,1); flash.CFrame = CFrame.new(base + Vector3.new(0,2,0))
    flash.Parent = hub
    tw(flash, 0.55, {Size = Vector3.new(30,30,30), Transparency = 1})
    som(hub, SND_BOOM, 2.5, 0.75)

    -- ONDA DE CHOQUE no chao
    local onda = Instance.new("Part")
    onda.Shape = Enum.PartType.Cylinder; onda.Material = Enum.Material.Neon
    onda.Color = CFG.OURO; onda.Anchored = true; onda.CanCollide = false
    onda.Size = Vector3.new(0.2,2,2)
    onda.CFrame = CFrame.new(base + Vector3.new(0,0.15,0)) * CFrame.Angles(0,0,math.rad(90))
    onda.Parent = hub
    tw(onda, 0.9, {Size = Vector3.new(0.2, W*5, W*5), Transparency = 1})

    -- POCA de luz no chao
    local poca = Instance.new("Part")
    poca.Shape = Enum.PartType.Cylinder; poca.Material = Enum.Material.Neon
    poca.Color = CFG.OURO; poca.Anchored = true; poca.CanCollide = false
    poca.Transparency = 1
    poca.Size = Vector3.new(0.15, W*1.6, W*1.6)
    poca.CFrame = CFrame.new(base + Vector3.new(0,0.08,0)) * CFrame.Angles(0,0,math.rad(90))
    poca.Parent = hub
    tw(poca, 1.2, {Transparency = 0.45})

    -- INTERIOR escuro (o "outro lado")
    local dentro = Instance.new("Part")
    dentro.Anchored = true; dentro.CanCollide = false
    dentro.Color = Color3.fromRGB(20,14,4); dentro.Material = Enum.Material.Glass
    dentro.Transparency = 0.25
    dentro.Size = Vector3.new(0.3, 1, 0.6)
    dentro.CFrame = hub.CFrame * CFrame.new(0, H/2, 0.15)
    Instance.new("SpecialMesh", dentro).MeshType = Enum.MeshType.Sphere
    dentro.Parent = hub

    -- NUCLEO / rasgo brilhante
    local rasgo = Instance.new("Part")
    rasgo.Anchored = true; rasgo.CanCollide = false
    rasgo.Material = Enum.Material.Neon; rasgo.Color = CFG.NUCLEO
    rasgo.Size = Vector3.new(0.6, 0.5, 0.15)
    rasgo.CFrame = hub.CFrame * CFrame.new(0, H/2, 0)
    Instance.new("SpecialMesh", rasgo).MeshType = Enum.MeshType.Sphere
    rasgo.Parent = hub

    local luz = Instance.new("PointLight", rasgo)
    luz.Color = CFG.OURO; luz.Brightness = 0; luz.Range = 55; luz.Shadows = true

    -- ABERTURA cinematografica: primeiro a linha sobe, depois abre
    tw(rasgo, 0.35, {Size = Vector3.new(0.6, H*0.95, 0.5)}, Enum.EasingStyle.Exponential)
    task.delay(0.3, function()
        tw(rasgo, 0.9, {Size = Vector3.new(0.9, H*0.95, W*0.55)}, Enum.EasingStyle.Back)
        tw(dentro, 1.0, {Size = Vector3.new(0.3, H*0.9, W*0.85)}, Enum.EasingStyle.Back)
        tw(luz, 1.0, {Brightness = 8})
    end)

    -- FITAS de luz fluindo pra cima (o visual da imagem)
    local fitas = {}
    for i = 1, CFG.FITAS do
        local t = (i - 0.5) / CFG.FITAS
        local lado = (t - 0.5) * 2
        local borda = math.abs(lado)

        local a0 = Instance.new("Attachment", hub)
        a0.Position = Vector3.new(lado * (W*0.32), 0.3, rnd(-0.4,0.4))
        local a1 = Instance.new("Attachment", hub)
        local topo = Vector3.new(lado * (W*0.75) + rnd(-1.5,1.5), H*rnd(0.85,1.25), rnd(-1,1))
        a1.Position = topo

        local b = Instance.new("Beam")
        b.Attachment0 = a0; b.Attachment1 = a1
        b.FaceCamera = true; b.LightEmission = 1; b.LightInfluence = 0
        b.Width0 = 0; b.Width1 = 0
        b.CurveSize0 = rnd(-3,3); b.CurveSize1 = rnd(-7,7)
        b.Segments = 22
        local corMeio = borda > 0.6 and CFG.LARANJA or CFG.OURO
        local corTopo = (i % 4 == 0) and CFG.VERDE or CFG.OURO
        b.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, CFG.NUCLEO),
            ColorSequenceKeypoint.new(0.35, corMeio),
            ColorSequenceKeypoint.new(1, corTopo),
        })
        b.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.1),
            NumberSequenceKeypoint.new(0.45, 0),
            NumberSequenceKeypoint.new(1, 1),
        })
        b.Parent = hub

        local w0 = rnd(0.7, 1.9) * (1 - borda*0.35)
        tw(b, 0.9, {Width0 = w0, Width1 = w0 * rnd(0.25,0.6)}, Enum.EasingStyle.Back)
        table.insert(fitas, {b=b, a1=a1, topo=topo, c0=b.CurveSize0, c1=b.CurveSize1, ph=rnd(0,10), w=w0})
    end

    -- FAISCAS e brasas
    local pe = Instance.new("ParticleEmitter", rasgo)
    pe.Texture = SPARK
    pe.Color = ColorSequence.new(CFG.OURO, CFG.VERDE)
    pe.LightEmission = 1
    pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0,0.9), NumberSequenceKeypoint.new(1,0)})
    pe.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,0), NumberSequenceKeypoint.new(1,1)})
    pe.Lifetime = NumberRange.new(1.2, 2.6)
    pe.Rate = 90; pe.Speed = NumberRange.new(3,10)
    pe.SpreadAngle = Vector2.new(60,60); pe.Acceleration = Vector3.new(0,6,0)
    pe.VelocitySpread = 40
    pe:Emit(220)

    local fumo = Instance.new("ParticleEmitter", rasgo)
    fumo.Texture = SMOKE
    fumo.Color = ColorSequence.new(CFG.OURO)
    fumo.LightEmission = 0.6
    fumo.Size = NumberSequence.new({NumberSequenceKeypoint.new(0,2), NumberSequenceKeypoint.new(1,9)})
    fumo.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,0.6), NumberSequenceKeypoint.new(1,1)})
    fumo.Lifetime = NumberRange.new(1.5,3)
    fumo.Rate = 22; fumo.Speed = NumberRange.new(2,5)
    fumo.SpreadAngle = Vector2.new(35,35); fumo.Acceleration = Vector3.new(0,5,0)

    -- pedras subindo (gravidade quebrada)
    for i = 1, 8 do
        local r = Instance.new("Part")
        r.Size = Vector3.new(rnd(0.4,1.1), rnd(0.3,0.8), rnd(0.4,1.1))
        r.Color = Color3.fromRGB(96,74,45); r.Material = Enum.Material.Slate
        r.Anchored = true; r.CanCollide = false
        r.CFrame = CFrame.new(base + Vector3.new(rnd(-W,W), 0.4, rnd(-3,3))) * CFrame.Angles(rnd(0,6),rnd(0,6),rnd(0,6))
        r.Parent = hub
        tw(r, rnd(2.5,4.5), {CFrame = r.CFrame * CFrame.new(rnd(-2,2), rnd(9,20), rnd(-2,2)) * CFrame.Angles(rnd(2,6),rnd(2,6),rnd(2,6)), Transparency = 1}, Enum.EasingStyle.Linear)
    end

    local hum = som(hub, SND_HUM, 0.9, 0.35, true)

    -- CAMERA: tremida + punch de FOV
    local dur, t0 = 1.5, os.clock()
    local shake
    shake = RunService.RenderStepped:Connect(function()
        local left = dur - (os.clock() - t0)
        if left <= 0 then shake:Disconnect(); return end
        local m = (left/dur) * 1.1
        cam.CFrame = cam.CFrame
            * CFrame.new(rnd(-m,m)*0.5, rnd(-m,m)*0.5, 0)
            * CFrame.Angles(rnd(-m,m)*0.02, rnd(-m,m)*0.02, rnd(-m,m)*0.02)
    end)
    table.insert(conns, shake)
    tw(cam, 0.18, {FieldOfView = FOV0 + 14})
    task.delay(0.25, function() tw(cam, 1.4, {FieldOfView = FOV0}) end)

    -- vida da fenda
    local vivo, clk = true, 0
    local loop
    loop = RunService.Heartbeat:Connect(function(dt)
        if not vivo or not hub.Parent then loop:Disconnect(); return end
        clk += dt
        for _,f in ipairs(fitas) do
            local t = clk*1.6 + f.ph
            f.b.CurveSize0 = f.c0 + math.sin(t)*1.4
            f.b.CurveSize1 = f.c1 + math.cos(t*0.75)*2.4
            f.b.Width0 = f.w * (0.85 + math.sin(t*2.2)*0.15)
            f.a1.Position = f.topo + Vector3.new(math.sin(t*0.7)*0.9, math.sin(t*1.15)*0.7, math.cos(t*0.6)*0.6)
        end
        luz.Brightness = 8 + math.sin(clk*7)*2.5
        rasgo.Transparency = 0.05 + math.abs(math.sin(clk*4))*0.1
        poca.CFrame = CFrame.new(base + Vector3.new(0,0.08,0)) * CFrame.Angles(0, clk*0.6, math.rad(90))
    end)
    table.insert(conns, loop)

    local function fechar()
        if not vivo then return end
        vivo = false
        pe.Rate = 0; fumo.Rate = 0
        pcall(function() hum:Destroy() end)
        som(hub, SND_PING, 1.6, 0.6)
        for _,f in ipairs(fitas) do tw(f.b, 0.7, {Width0 = 0, Width1 = 0}) end
        tw(rasgo, 0.7, {Size = Vector3.new(0.4, 0.4, 0.1), Transparency = 1})
        tw(dentro, 0.6, {Size = Vector3.new(0.2,0.2,0.2), Transparency = 1})
        tw(poca, 0.7, {Transparency = 1})
        tw(luz, 0.7, {Brightness = 0})
        task.delay(1.1, function() pcall(function() hub:Destroy() end) end)
    end

    if CFG.DURACAO > 0 then task.delay(CFG.DURACAO, fechar) end
    hub:SetAttribute("Fechar", true)
    return hub, fechar
end

--==================== TIRO ====================
local ultimo, abertas = 0, {}

local function atirar()
    if os.clock() - ultimo < CFG.COOLDOWN then return end
    ultimo = os.clock()

    local ch = plr.Character
    if not ch then return end
    local origem = (muzzle and muzzle.Parent) and muzzle.Position or cam.CFrame.Position
    local dir = cam.CFrame.LookVector

    -- carga no cano
    if nucleo and nucleo.Parent then
        local carga = Instance.new("ParticleEmitter", nucleo)
        carga.Texture = SPARK
        carga.Color = ColorSequence.new(CFG.OURO)
        carga.LightEmission = 1
        carga.Size = NumberSequence.new({NumberSequenceKeypoint.new(0,1.2), NumberSequenceKeypoint.new(1,0)})
        carga.Lifetime = NumberRange.new(0.3,0.5)
        carga.Rate = 0; carga.Speed = NumberRange.new(0,2); carga.SpreadAngle = Vector2.new(180,180)
        carga:Emit(60)
        tw(nucleo, 0.35, {Size = Vector3.new(1.2,1.2,1.2)})
        task.delay(0.45, function()
            tw(nucleo, 0.4, {Size = Vector3.new(0.5,0.5,0.5)})
            carga:Destroy()
        end)
        som(nucleo, SND_PING, 1.2, 1.4)
    end

    task.wait(0.45)

    local rp = RaycastParams.new()
    pcall(function() rp.FilterType = Enum.RaycastFilterType.Exclude end)
    rp.FilterDescendantsInstances = {ch, FX, cam}
    local hit = workspace:Raycast(origem, dir * CFG.ALCANCE, rp)
    local alvo = hit and hit.Position or (origem + dir * 45)

    -- projetil viajando
    local orb = Instance.new("Part")
    orb.Shape = Enum.PartType.Ball; orb.Material = Enum.Material.Neon
    orb.Color = CFG.NUCLEO; orb.Size = Vector3.new(1.2,1.2,1.2)
    orb.Anchored = true; orb.CanCollide = false
    orb.CFrame = CFrame.new(origem); orb.Parent = FX
    local tr0 = Instance.new("Attachment", orb)
    local tr1 = Instance.new("Attachment", orb); tr1.Position = Vector3.new(0,0,1)
    local tr = Instance.new("Trail", orb)
    tr.Attachment0 = tr0; tr.Attachment1 = tr1
    tr.Color = ColorSequence.new(CFG.OURO, CFG.VERDE)
    tr.Lifetime = 0.5; tr.LightEmission = 1; tr.MinLength = 0
    tr.WidthScale = NumberSequence.new({NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(1,0)})
    local pl = Instance.new("PointLight", orb); pl.Color = CFG.OURO; pl.Brightness = 6; pl.Range = 22

    local viagem = math.clamp((alvo - origem).Magnitude / 320, 0.12, 0.4)
    tw(orb, viagem, {CFrame = CFrame.new(alvo)}, Enum.EasingStyle.Linear)
    task.wait(viagem)
    orb:Destroy()

    -- limite de fendas
    if #abertas >= CFG.MAX_FENDAS then
        local v = table.remove(abertas, 1)
        if v then pcall(v) end
    end
    local _, fechar = abrirFenda(alvo, dir)
    table.insert(abertas, fechar)
end

local function dispararSeguro()
    task.spawn(function() pcall(atirar) end)
end

--==================== UI MOBILE ====================
local parentGui = plr:WaitForChild("PlayerGui")
pcall(function() if gethui then parentGui = gethui() end end)

local gui = Instance.new("ScreenGui")
gui.Name = "PortalGunUI"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
gui.DisplayOrder = 999; gui.Parent = parentGui

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0,110,0,110)
btn.Position = UDim2.new(1,-130,1,-300)
btn.BackgroundColor3 = Color3.fromRGB(28,20,6)
btn.Text = "🌀\nFENDA"
btn.TextColor3 = CFG.OURO
btn.Font = Enum.Font.GothamBold
btn.TextSize = 18
btn.AutoButtonColor = true
btn.Parent = gui
Instance.new("UICorner", btn).CornerRadius = UDim.new(1,0)
local st = Instance.new("UIStroke", btn); st.Color = CFG.OURO; st.Thickness = 2.5
btn.MouseButton1Click:Connect(dispararSeguro)

local aviso = Instance.new("TextLabel")
aviso.Size = UDim2.new(0,340,0,34)
aviso.Position = UDim2.new(0.5,-170,0,60)
aviso.BackgroundColor3 = Color3.fromRGB(15,12,5)
aviso.BackgroundTransparency = 0.25
aviso.Text = "PORTAL GUN equipada - toque no botao 🌀"
aviso.TextColor3 = CFG.OURO
aviso.Font = Enum.Font.GothamBold; aviso.TextSize = 15
aviso.Parent = gui
Instance.new("UICorner", aviso).CornerRadius = UDim.new(0,10)
task.delay(5, function() tw(aviso, 1, {BackgroundTransparency = 1, TextTransparency = 1}); task.wait(1.1); aviso:Destroy() end)

--==================== LIGA TUDO ====================
criarTool()
table.insert(conns, tool.Activated:Connect(dispararSeguro))
table.insert(conns, plr.CharacterAdded:Connect(function(c)
    task.wait(1)
    criarTool()
    table.insert(conns, tool.Activated:Connect(dispararSeguro))
end))
table.insert(conns, UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == CFG.TECLA_PC then dispararSeguro() end
end))

print("[PORTAL GUN] pronto - toque no botao 🌀 ou use a tool na hotbar")
