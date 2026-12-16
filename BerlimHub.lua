-- Berlim Hub v2 | Steal An Egg
local Players, RS = game:GetService("Players"), game:GetService("ReplicatedStorage")
local Run, UIS, TS = game:GetService("RunService"), game:GetService("UserInputService"), game:GetService("TweenService")
local LP = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if env.BerlimHub then pcall(env.BerlimHub) end

local alive, conns, on = true, {}, {}
local cfg = { speed = 1000, fly = 300, travel = 1000 }
local logs, vertical = {}, 0
local base, wanted, busy, travelId, oldSpeed = nil, nil, false, 0, nil
local skip, collided, marks = {}, {}, {}
local say = function() end
local function bind(sig, fn) table.insert(conns, sig:Connect(fn)) end

local function char()
  local c = LP.Character
  local h = c and c:FindFirstChildOfClass("Humanoid")
  local r = c and c:FindFirstChild("HumanoidRootPart")
  if h and r and h.Health > 0 then return c, h, r end
end

-- Módulos do próprio jogo (caminhos vistos nos scripts de exemplo)
local game_, loadErr
local function mods()
  if game_ then return game_ end
  local ok, res = pcall(function()
    return {
      state = require(RS.Client.EggState),
      assets = require(RS.Data.Assets).Directory,
      remotes = require(RS.Shared.Remotes),
    }
  end)
  if ok then game_ = res else loadErr = tostring(res) end
  return game_
end

local function moduleEggs()
  local m, list = mods(), {}
  if not m then return list end
  local ok, snap = pcall(m.state.GetAreaEggSnapshot)
  if not ok or type(snap) ~= "table" then loadErr = tostring(snap); return list end
  local _, _, root = char()
  for _, rec in pairs(snap.Records or {}) do
    if (rec.State == "Slot" or rec.State == "Dropped") and rec.BottomCFrame then
      local a = m.assets[rec.AssetCategory]
      local rar = a and a.Rarity
      local pos = rec.BottomCFrame.Position
      table.insert(list, { rec = rec, pos = pos,
        name = tostring(a and a.DisplayName or rec.AssetCategory),
        rarity = tostring(rar and (rar.DisplayName or rar._id) or "?"),
        color = rar and typeof(rar.Color) == "Color3" and rar.Color or Color3.fromRGB(200, 150, 255),
        dist = root and (pos - root.Position).Magnitude or 0,
        id = rec.Uid, icon = a and type(a.Icon) == "string" and a.Icon or "" })
    end
  end
  table.sort(list, function(a, b) return a.dist < b.dist end)
  return list
end

local function promptPos(p)
  local a = p.Parent
  if a:IsA("Attachment") then return a.WorldPosition end
  if a:IsA("BasePart") then return a.Position end
  if a:IsA("Model") then return a:GetPivot().Position end
end
local function stealPrompts()
  local out = {}
  for _, d in ipairs(workspace:GetDescendants()) do
    if d:IsA("ProximityPrompt") and d.Enabled then
      local t = string.lower(d.ActionText)
      if (t:find("steal") or t:find("roubar")) and d.Parent and promptPos(d) then table.insert(out, d) end
    end
  end
  return out
end
local function eggs()
  local list = moduleEggs()
  if #list > 0 then return list end
  local _, _, root = char()
  for _, p in ipairs(stealPrompts()) do
    local pos = promptPos(p)
    table.insert(list, { pos = pos, id = p, prompt = p, name = p.ObjectText ~= "" and p.ObjectText or "Ovo",
      rarity = "?", icon = "", color = Color3.fromRGB(200, 150, 255), dist = root and (pos - root.Position).Magnitude or 0 })
  end
  table.sort(list, function(a, b) return a.dist < b.dist end)
  return list
end
local function firePrompt(pos)
  local best, bestDist
  for _, p in ipairs(stealPrompts()) do
    local d = (promptPos(p) - pos).Magnitude
    if d < (bestDist or 20) then best, bestDist = p, d end
  end
  if not best then return false end
  if fireproximityprompt then fireproximityprompt(best)
  else best:InputHoldBegin(); task.wait(best.HoldDuration + 0.1); best:InputHoldEnd() end
  task.wait(best.HoldDuration + 0.3)
  return true
end

local function moveTo(target)
  travelId = travelId + 1
  local id = travelId
  local _, _, root = char()
  if not root then return false end
  while alive and id == travelId do
    local dt = Run.Heartbeat:Wait()
    local _, _, r = char()
    if r ~= root then return false end
    local delta, step = target - root.Position, cfg.travel * dt
    root.AssemblyLinearVelocity = Vector3.zero
    if delta.Magnitude <= step then root.CFrame = CFrame.new(target); return true end
    root.CFrame = CFrame.new(root.Position + delta.Unit * step)
  end
  return false
end

local function steal(e)
  if busy then say("Já tem um roubo em andamento"); return end
  local _, _, root = char()
  if not root then say("Personagem não encontrado"); return end
  local home = base or root.CFrame
  busy = true
  local ok, err = pcall(function()
    say("Indo até " .. e.name)
    local id = travelId + 1
    if not moveTo(e.pos + Vector3.new(0, 3, 0)) then return end
    task.wait(0.35)
    if travelId ~= id then return end
    local got, reason = false, "sem prompt perto"
    if e.rec then
      local payload = { Uid = e.rec.Uid }
      if e.rec.AreaId and e.rec.NestId then payload.FirstAreaSlotKey = e.rec.AreaId .. ":" .. e.rec.NestId end
      local sent, a, b = pcall(function() return mods().remotes.EggWorld.AskFieldEggCarry:InvokeServer(payload) end)
      if sent then got, reason = a == true, b else reason = a end
      say("Resposta do jogo: " .. tostring(got) .. " " .. tostring(reason))
    end
    if not got then
      got = firePrompt(e.pos)
      say(got and "Prompt de roubo acionado" or ("Não pegou: " .. tostring(reason)))
    end
    if travelId ~= id then return end
    if got and moveTo(home.Position) then say("Voltei com a tentativa: " .. e.name) end
  end)
  skip[e.id] = os.clock() + 10
  busy = false
  if not ok then say("Erro: " .. tostring(err)) end
end

local function nextEgg()
  for _, e in ipairs(eggs()) do
    if (not wanted or e.name == wanted) and (skip[e.id] or 0) < os.clock() then return e end
  end
end

-- Interface
local PURPLE, BG, CARD = Color3.fromRGB(150, 60, 255), Color3.fromRGB(12, 9, 18), Color3.fromRGB(28, 20, 42)
local WHITE = Color3.new(1, 1, 1)
local function make(class, props, parent)
  local o = Instance.new(class)
  for k, v in pairs(props) do o[k] = v end
  o.Parent = parent
  return o
end
local function round(o, r) make("UICorner", { CornerRadius = r or UDim.new(0, 8) }, o); return o end

local gui = make("ScreenGui", { Name = "BerlimHub", ResetOnSpawn = false, DisplayOrder = 999 })
if not pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end) then
  gui.Parent = LP:WaitForChild("PlayerGui")
end

local function button(parent, text, props, fn)
  local b = make("TextButton", { Text = text, BackgroundColor3 = CARD, TextColor3 = WHITE, BorderSizePixel = 0,
    Font = Enum.Font.GothamMedium, TextSize = 13 }, parent)
  for k, v in pairs(props) do b[k] = v end
  round(b)
  if fn then bind(b.Activated, function() task.spawn(fn, b) end) end
  return b
end

local function draggable(handle, target, tap)
  local active, start, origin, moved
  bind(handle.InputBegan, function(i)
    if i.UserInputState == Enum.UserInputState.Begin and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) then
      active, start, origin, moved = i, i.Position, target.Position, false
    end
  end)
  bind(UIS.InputChanged, function(i)
    if active and (i == active or (active.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then
      local d = i.Position - start
      moved = moved or d.Magnitude > 8
      if moved then target.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y) end
    end
  end)
  bind(UIS.InputEnded, function(i)
    if i == active then active = nil; if tap and not moved then tap() end end
  end)
end

local panel = round(make("Frame", { Size = UDim2.fromOffset(520, 340), AnchorPoint = Vector2.new(0.5, 0.5),
  Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = BG, BorderSizePixel = 0, Active = true, ClipsDescendants = true }, gui), UDim.new(0, 14))
make("UIStroke", { Color = PURPLE, Thickness = 1.5 }, panel)
local view = workspace.CurrentCamera.ViewportSize
make("UIScale", { Scale = math.min(1, view.X / 560, view.Y / 380) }, panel)
local header = make("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = Color3.fromRGB(45, 14, 80), BorderSizePixel = 0, Active = true }, panel)
local logo = make("ImageLabel", { Size = UDim2.fromOffset(72, 36), Position = UDim2.fromOffset(6, 4), BackgroundTransparency = 1 }, header)
make("TextLabel", { Text = "BERLIM HUB", Position = UDim2.fromOffset(86, 0), Size = UDim2.new(1, -180, 1, 0), BackgroundTransparency = 1,
  TextColor3 = WHITE, Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left }, header)
draggable(header, panel)
local minimized = false
button(header, "–", { Size = UDim2.fromOffset(32, 30), Position = UDim2.new(1, -74, 0, 7), TextSize = 20 }, function()
  minimized = not minimized
  TS:Create(panel, TweenInfo.new(0.2), { Size = UDim2.fromOffset(520, minimized and 44 or 340) }):Play()
end)
button(header, "×", { Size = UDim2.fromOffset(32, 30), Position = UDim2.new(1, -38, 0, 7), TextSize = 20 }, function() panel.Visible = false end)

local status = make("TextLabel", { Text = "Salve sua base para começar", Size = UDim2.new(1, -20, 0, 24), Position = UDim2.new(0, 10, 0, 312),
  BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(185, 160, 220), Font = Enum.Font.Gotham, TextSize = 12,
  TextTruncate = Enum.TextTruncate.AtEnd }, panel)
local toast = round(make("TextLabel", { Size = UDim2.fromOffset(360, 30), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6),
  BackgroundColor3 = BG, TextColor3 = WHITE, Font = Enum.Font.GothamMedium, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, Visible = false }, gui))
make("UIStroke", { Color = PURPLE }, toast)
local toastId = 0
say = function(t)
  t = tostring(t)
  status.Text, toast.Text, toast.Visible = t, t, true
  table.insert(logs, t)
  if #logs > 40 then table.remove(logs, 1) end
  toastId = toastId + 1
  local id = toastId
  task.delay(3, function() if id == toastId then toast.Visible = false end end)
end
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 130, 190)) }, panel)

local speedPanel = round(make("Frame", { Size = UDim2.fromOffset(190, 74), Position = UDim2.new(1, -200, 0, 50),
  BackgroundColor3 = BG, BorderSizePixel = 0, Active = true, Visible = false }, gui), UDim.new(0, 12))
make("UIStroke", { Color = PURPLE, Thickness = 1.5 }, speedPanel)
local speedText = make("TextLabel", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, TextColor3 = WHITE,
  Font = Enum.Font.GothamBold, TextSize = 14, Text = "VELOCIDADE " .. cfg.speed, Active = true }, speedPanel)
draggable(speedText, speedPanel)
for i, step in ipairs({ -250, 250 }) do
  button(speedPanel, step < 0 and "- 250" or "+ 250", { Size = UDim2.fromOffset(84, 36), Position = UDim2.fromOffset(8 + (i - 1) * 90, 32), BackgroundColor3 = PURPLE }, function()
    cfg.speed = math.clamp(cfg.speed + step, 250, 5000)
    speedText.Text = "VELOCIDADE " .. cfg.speed
  end)
end
button(gui, "⚡", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -250, 0, 50), TextSize = 20, BackgroundColor3 = PURPLE },
  function() speedPanel.Visible = not speedPanel.Visible end)

local flyPad = {}
for i, v in ipairs({ 1, -1 }) do
  local b = button(gui, v > 0 and "▲" or "▼", { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -130, 0.45, (i - 1) * 54), Visible = false })
  bind(b.InputBegan, function(inp) if inp.UserInputState == Enum.UserInputState.Begin then vertical = v end end)
  bind(b.InputEnded, function() vertical = 0 end)
  flyPad[i] = b
end

local rare = button(gui, "", { Size = UDim2.fromOffset(58, 58), Position = UDim2.new(1, -66, 0.22, 0), BackgroundColor3 = Color3.fromRGB(215, 30, 50) })
make("UIStroke", { Color = WHITE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, rare)
local rareImg = make("ImageLabel", { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1 }, rare)

-- Bola com anel vermelho girando
local ball = button(gui, "🥚", { Size = UDim2.fromOffset(56, 56), Position = UDim2.new(0, 16, 0.3, 0), TextSize = 28 })
ball.UICorner.CornerRadius = UDim.new(1, 0)
local ring = round(make("Frame", { Size = UDim2.new(1, 10, 1, 10), Position = UDim2.fromOffset(-5, -5), BackgroundTransparency = 1 }, ball), UDim.new(1, 0))
local stroke = make("UIStroke", { Color = Color3.fromRGB(255, 30, 50), Thickness = 3 }, ring)
local grad = make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0),
  NumberSequenceKeypoint.new(0.6, 0.1), NumberSequenceKeypoint.new(1, 1) }) }, stroke)
bind(Run.RenderStepped, function(dt) grad.Rotation = (grad.Rotation + 220 * dt) % 360 end)
draggable(ball, ball, function() panel.Visible = not panel.Visible end)

local pages, order = {}, 0
local function page(name, i)
  local s = make("ScrollingFrame", { Position = UDim2.fromOffset(124, 52), Size = UDim2.fromOffset(388, 256), BackgroundTransparency = 1,
    BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = PURPLE, Visible = i == 1,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, panel)
  make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, s)
  local tab = button(panel, name, { Size = UDim2.fromOffset(108, 34), Position = UDim2.fromOffset(8, 52 + (i - 1) * 40),
    BackgroundColor3 = i == 1 and PURPLE or CARD })
  pages[name] = { s = s, tab = tab }
  bind(tab.Activated, function()
    for k, v in pairs(pages) do v.s.Visible = k == name; v.tab.BackgroundColor3 = k == name and PURPLE or CARD end
  end)
  return s
end
local farm, list, esp, me = page("Roubo", 1), page("Ovos", 2), page("ESP", 3), page("Jogador", 4)
local function item(parent, text, fn)
  order = order + 1
  return button(parent, text, { Size = UDim2.new(1, -8, 0, 34), LayoutOrder = order }, fn)
end
local function toggle(parent, text, key, fn)
  item(parent, text .. ": OFF", function(b)
    on[key] = not on[key]
    b.Text = text .. (on[key] and ": ON" or ": OFF")
    b.BackgroundColor3 = on[key] and PURPLE or CARD
    if fn then fn(on[key]) end
  end)
end
local function cycle(parent, text, key, values)
  item(parent, text .. ": " .. cfg[key], function(b)
    local i = table.find(values, cfg[key]) or 0
    cfg[key] = values[i % #values + 1]
    b.Text = text .. ": " .. cfg[key]
  end)
end

item(farm, "1. Salvar minha base", function()
  local _, _, r = char()
  if r then base = r.CFrame; say("Base salva") end
end)
item(farm, "2. Roubar o ovo escolhido", function()
  local e = nextEgg()
  if e then steal(e) else say(loadErr or "Nenhum ovo disponível") end
end)
toggle(farm, "3. Auto Steal", "auto", function(v) if not v then travelId = travelId + 1 end end)
item(farm, "Voltar para a base", function() if base then moveTo(base.Position) end end)
item(farm, "Parar", function() travelId = travelId + 1 end)
cycle(farm, "Velocidade de ida e volta", "travel", { 250, 500, 1000, 2000 })

local rows = {}
local function refresh()
  for _, r in ipairs(rows) do r:Destroy() end
  rows = {}
  local found = eggs()
  for i = 1, math.min(#found, 60) do
    local e = found[i]
    local b = item(list, string.format("%s  •  %s  •  %d", e.name, e.rarity, e.dist), function()
      wanted = e.name; say("Alvo: " .. e.name); steal(e)
    end)
    b.TextColor3 = e.color
    table.insert(rows, b)
  end
  say(loadErr or (#found .. " ovos no mapa"))
end
item(list, "Atualizar lista", refresh)
bind(rare.Activated, function()
  panel.Visible = true
  for k, v in pairs(pages) do v.s.Visible = k == "Ovos"; v.tab.BackgroundColor3 = k == "Ovos" and PURPLE or CARD end
  task.spawn(refresh)
end)
item(list, "Alvo: qualquer ovo", function() wanted = nil; say("Alvo: qualquer ovo") end)

toggle(esp, "ESP ovos (nome e raridade)", "espEgg")
toggle(esp, "ESP jogadores", "espPlayer")

toggle(me, "Super velocidade", "speed", function(v) speedPanel.Visible = v end)
toggle(me, "Pulo infinito", "jump")
toggle(me, "Noclip", "noclip", function(v)
  if not v then
    for p in pairs(collided) do p.CanCollide = true end
    collided = {}
  end
end)
toggle(me, "Voar", "fly", function(v)
  for _, b in ipairs(flyPad) do b.Visible = v end
  local _, h = char()
  if h then h.PlatformStand = v end
  vertical = 0
end)
cycle(me, "Velocidade do voo", "fly", { 100, 300, 600, 1000 })
toggle(me, "Anti-AFK", "afk")
item(me, "Copiar registro de erros", function()
  local text = "modulos=" .. tostring(mods() ~= nil) .. " " .. tostring(loadErr) .. " ovos=" .. #eggs() ..
    " prompts=" .. #stealPrompts() .. "\n" .. table.concat(logs, "\n")
  if setclipboard then setclipboard(text); say("Registro copiado") else print(text); say("Registro no console") end
end)

local function close()
  if not alive then return end
  alive, travelId = false, travelId + 1
  for _, c in ipairs(conns) do c:Disconnect() end
  for _, m in ipairs(marks) do m:Destroy() end
  for p in pairs(collided) do p.CanCollide = true end
  local _, h = char()
  if h and on.fly then h.PlatformStand = false end
  gui:Destroy()
end
env.BerlimHub = close
item(me, "Fechar o hub", close)

bind(Run.Heartbeat, function(dt)
  local _, h, r = char()
  if not h or busy then return end
  local move = h.MoveDirection
  if on.fly then
    h.PlatformStand = true
    r.AssemblyLinearVelocity = Vector3.zero
    r.CFrame = r.CFrame + (move + Vector3.new(0, vertical, 0)) * cfg.fly * dt
  elseif on.speed then
    r.CFrame = r.CFrame + move * cfg.speed * dt
  end
end)
bind(Run.Stepped, function()
  local c = char()
  if not (on.noclip and c) then return end
  for _, p in ipairs(c:GetDescendants()) do
    if p:IsA("BasePart") and p.CanCollide then collided[p] = true; p.CanCollide = false end
  end
end)
bind(UIS.JumpRequest, function()
  local _, h = char()
  if on.jump and h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end)
bind(LP.Idled, function()
  if not on.afk then return end
  local vu = game:GetService("VirtualUser")
  vu:CaptureController()
  vu:ClickButton2(Vector2.new())
end)

-- ESP só com texto, sem caixa de fundo
local function tag(adornee, text, color)
  local bill = make("BillboardGui", { Adornee = adornee, AlwaysOnTop = true, Size = UDim2.fromOffset(200, 30),
    StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }, gui)
  make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = text, TextColor3 = color,
    TextStrokeTransparency = 0.3, Font = Enum.Font.GothamBold, TextSize = 12 }, bill)
  table.insert(marks, bill)
end
local function drawEsp()
  for _, m in ipairs(marks) do m:Destroy() end
  marks = {}
  if on.espEgg then
    for i, e in ipairs(eggs()) do
      if i > 40 then break end
      local anchor = make("Attachment", { WorldPosition = e.pos }, workspace.Terrain)
      table.insert(marks, anchor)
      tag(anchor, string.format("%s\n%s • %d", e.name, e.rarity, e.dist), e.color)
    end
  end
  if on.espPlayer then
    for _, p in ipairs(Players:GetPlayers()) do
      local head = p ~= LP and p.Character and p.Character:FindFirstChild("Head")
      if head then tag(head, p.DisplayName, Color3.fromRGB(255, 90, 110)) end
    end
  end
end
task.spawn(function()
  while alive do
    local ok, err = pcall(drawEsp)
    if not ok then say("Erro no ESP: " .. tostring(err)) end
    task.wait(1)
  end
end)
task.spawn(function()
  while alive do
    if on.auto and not busy then
      local e = nextEgg()
      if e then steal(e) else say(loadErr or "Auto Steal: esperando ovo") end
    end
    task.wait(0.5)
  end
end)

local RANK = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Cosmic = 7, Secret = 8, Eternal = 9, Divine = 10 }
task.spawn(function()
  while alive do
    pcall(function()
      local best
      for _, e in ipairs(eggs()) do
        if not b
