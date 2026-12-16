-- Berlim Hub | Steal An Egg
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LP = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if env.BerlimHub then pcall(env.BerlimHub) end

local alive, conns = true, {}
local function bind(signal, fn) local c = signal:Connect(fn); table.insert(conns, c); return c end
local on = {}
local cfg = { speed = 60, jump = 100, fly = 60, travel = 120, teleport = false }
local baseCF, selected, busy, travelId = nil, nil, false, 0
local skip = setmetatable({}, { __mode = "k" })
local holds, collided, marks = {}, {}, {}
local oldSpeed, oldJump, oldUsePower
local setStatus = function() end

local function char()
  local c = LP.Character
  local h = c and c:FindFirstChildOfClass("Humanoid")
  local r = c and c:FindFirstChild("HumanoidRootPart")
  if h and r and h.Health > 0 then return c, h, r end
end

local function promptPos(p)
  local a = p.Parent
  if not a then return nil end
  if a:IsA("Attachment") then return a.WorldPosition end
  if a:IsA("BasePart") then return a.Position end
  if a:IsA("Model") then return a:GetPivot().Position end
end

local function eggName(p)
  if p.ObjectText ~= "" then return p.ObjectText end
  local m = p:FindFirstAncestorOfClass("Model")
  return m and m.Name or p.Parent.Name
end

local function isEgg(p)
  local act = string.lower(p.ActionText)
  return act:find("steal") ~= nil or act:find("roubar") ~= nil
end

local function eggs()
  local list = {}
  local _, _, root = char()
  for _, d in ipairs(workspace:GetDescendants()) do
    if d:IsA("ProximityPrompt") and d.Enabled and isEgg(d) then
      local pos = promptPos(d)
      if pos then
        local dist = root and (pos - root.Position).Magnitude or 0
        table.insert(list, { prompt = d, name = eggName(d), pos = pos, dist = dist })
      end
    end
  end
  table.sort(list, function(a, b) return a.dist < b.dist end)
  return list
end

local function stopTravel() travelId = travelId + 1 end

local function moveTo(target)
  travelId = travelId + 1
  local id = travelId
  local _, _, root = char()
  if not root then return false end
  if cfg.teleport then root.CFrame = CFrame.new(target); return true end
  while alive and id == travelId do
    local dt = RunService.Heartbeat:Wait()
    local _, _, r = char()
    if r ~= root then return false end
    local delta = target - root.Position
    local step = cfg.travel * dt
    root.AssemblyLinearVelocity = Vector3.zero
    if delta.Magnitude <= step then root.CFrame = CFrame.new(target); return true end
    root.CFrame = CFrame.new(root.Position + delta.Unit * step)
  end
  return false
end

local function fire(p)
  if fireproximityprompt then fireproximityprompt(p); return end
  p:InputHoldBegin()
  task.wait(p.HoldDuration + 0.1)
  p:InputHoldEnd()
end

local function steal(egg)
  if busy then return end
  if not baseCF then setStatus("Primeiro fique na sua base e toque em 'Salvar base'"); return end
  busy = true
  local ok, err = pcall(function()
    setStatus("Indo até " .. egg.name)
    local id = travelId + 1
    if not moveTo(egg.pos + Vector3.new(0, 3, 0)) then return end
    task.wait(0.25)
    if travelId ~= id or not egg.prompt.Parent then return end
    fire(egg.prompt)
    task.wait(math.max(egg.prompt.HoldDuration, 0) + 0.3)
    if travelId ~= id then return end
    setStatus("Voltando para a base")
    if moveTo(baseCF.Position) then setStatus("Tentativa concluída: " .. egg.name) end
  end)
  skip[egg.prompt] = os.clock() + 10
  busy = false
  if not ok then setStatus("Erro: " .. tostring(err)) end
end

local function nextEgg()
  for _, e in ipairs(eggs()) do
    if (not selected or e.name == selected) and (skip[e.prompt] or 0) < os.clock() then return e end
  end
end

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "BerlimHub", false, 999
local parented = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not parented then gui.Parent = LP:WaitForChild("PlayerGui") end

local BG, CARD, ACCENT = Color3.fromRGB(16, 16, 22), Color3.fromRGB(30, 30, 40), Color3.fromRGB(255, 180, 40)
local function make(class, props, parent)
  local o = Instance.new(class)
  for k, v in pairs(props) do o[k] = v end
  o.Parent = parent
  return o
end
local function round(o, r) make("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function button(parent, text, props)
  local b = make("TextButton", { Text = text, BackgroundColor3 = CARD, TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamMedium, TextSize = 13, AutoButtonColor = true, BorderSizePixel = 0 }, parent)
  for k, v in pairs(props or {}) do b[k] = v end
  round(b)
  return b
end

local function draggable(handle, target, onTap)
  local start, origin, moved, active
  bind(handle.InputBegan, function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
      active, start, origin, moved = i, i.Position, target.Position, false
    end
  end)
  bind(UIS.InputChanged, function(i)
    if not active then return end
    if i == active or (active.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement) then
      local d = i.Position - start
      if d.Magnitude > 6 then moved = true end
      if moved then target.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y) end
    end
  end)
  bind(UIS.InputEnded, function(i)
    if i == active then
      active = nil
      if not moved and onTap then onTap() end
    end
  end)
end

local ball = button(gui, "🥚", { Size = UDim2.fromOffset(54, 54), Position = UDim2.new(0, 12, 0.35, 0), TextSize = 28 })
ball.UICorner.CornerRadius = UDim.new(1, 0)
make("UIStroke", { Color = ACCENT, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ball)
local pulse = TweenService:Create(ball, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 15 })
pulse:Play()

local panel = make("Frame", { Size = UDim2.fromOffset(420, 270), Position = UDim2.new(0.5, -210, 0.5, -135),
  BackgroundColor3 = BG, BorderSizePixel = 0, Active = true }, gui)
round(panel, 12)
make("UIStroke", { Color = ACCENT, Transparency = 0.4 }, panel)
local title = make("TextLabel", { Text = "  🥚 Berlim Hub", Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1,
  TextColor3 = ACCENT, Font = Enum.Font.GothamBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Active = true }, panel)
local status = make("TextLabel", { Text = "Salve sua base antes de roubar", Size = UDim2.new(1, -16, 0, 20), Position = UDim2.new(0, 8, 1, -22),
  BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(170, 170, 185), Font = Enum.Font.Gotham, TextSize = 12,
  TextTruncate = Enum.TextTruncate.AtEnd }, panel)
setStatus = function(t) status.Text = t end
draggable(title, panel)
draggable(ball, ball, function() panel.Visible = not panel.Visible end)

local pages = {}
local function page(name, index)
  local s = make("ScrollingFrame", { Size = UDim2.new(1, -112, 1, -62), Position = UDim2.new(0, 104, 0, 36),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, Visible = index == 1,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, panel)
  make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, s)
  pages[name] = s
  local tab = button(panel, name, { Size = UDim2.fromOffset(90, 30), Position = UDim2.fromOffset(8, 36 + (index - 1) * 36) })
  bind(tab.Activated, function()
    for k, v in pairs(pages) do v.Visible = k == name end
  end)
  return s
end
local farm, list, player, visual, extra = page("Farm", 1), page("Ovos", 2), page("Player", 3), page("Visual", 4), page("Extra", 5)
local wide = UDim2.new(1, -8, 0, 30)

local function action(parent, text, fn)
  local b = button(parent, text, { Size = wide })
  bind(b.Activated, function() task.spawn(fn, b) end)
  return b
end
local function toggle(parent, text, key, fn)
  action(parent, "○ " .. text, function(b)
    on[key] = not on[key]
    b.Text = (on[key] and "● " or "○ ") .. text
    b.TextColor3 = on[key] and ACCENT or Color3.new(1, 1, 1)
    if fn then fn(on[key]) end
  end)
end
local function number(parent, text, key, step, min, max)
  local row = make("Frame", { Size = wide, BackgroundTransparency = 1 }, parent)
  local label = button(row, text .. ": " .. cfg[key], { Size = UDim2.new(1, -80, 1, 0), AutoButtonColor = false })
  for i, sign in ipairs({ -1, 1 }) do
    local b = button(row, sign < 0 and "-" or "+", { Size = UDim2.new(0, 36, 1, 0), Position = UDim2.new(1, -76 + (i - 1) * 40, 0, 0) })
    bind(b.Activated, function()
      cfg[key] = math.clamp(cfg[key] + sign * step, min, max)
      label.Text = text .. ": " .. cfg[key]
    end)
  end
end

-- Farm
action(farm, "📍 Salvar base (fique no seu cercado)", function()
  local _, _, r = char()
  if r then baseCF = r.CFrame; setStatus("Base salva") end
end)
action(farm, "🏠 Ir para a base", function() if baseCF then moveTo(baseCF.Position) end end)
action(farm, "🥚 Roubar 1 ovo", function()
  local e = nextEgg()
  if e then steal(e) else setStatus("Nenhum ovo com prompt de roubo encontrado") end
end)
toggle(farm, "Auto Steal", "auto", function(v) if not v then stopTravel() end end)
action(farm, "⏹ Parar movimento", function() stopTravel() end)
toggle(farm, "Teleporte direto (senão desliza)", "tp", function(v) cfg.teleport = v end)
number(farm, "Velocidade do deslize", "travel", 20, 20, 500)

-- Ovos
local rows = {}
local function refresh()
  for _, r in ipairs(rows) do r:Destroy() end
  rows = {}
  local found = eggs()
  for i = 1, math.min(#found, 60) do
    local e = found[i]
    table.insert(rows, action(list, string.format("%s  [%d studs]", e.name, e.dist), function()
      selected = e.name
      steal(e)
    end))
  end
  setStatus(#found .. " ovos encontrados")
end
action(list, "🔄 Atualizar lista", refresh)
action(list, "Auto Steal: qualquer ovo", function() selected = nil; setStatus("Alvo: qualquer ovo") end)

-- Player
toggle(player, "Velocidade", "speed", function(v)
  local _, h = char()
  if h then if v then oldSpeed = h.WalkSpeed elseif oldSpeed then h.WalkSpeed = oldSpeed end end
end)
number(player, "WalkSpeed", "speed", 10, 16, 300)
toggle(player, "Super pulo", "jump", function(v)
  local _, h = char()
  if not h then return end
  if v then oldJump, oldUsePower = h.JumpPower, h.UseJumpPower
  elseif oldJump then h.JumpPower, h.UseJumpPower = oldJump, oldUsePower end
end)
number(player, "JumpPower", "jump", 10, 50, 300)
toggle(player, "Pulo infinito", "infjump")
toggle(player, "Noclip", "noclip", function(v)
  if not v then
    for part in pairs(collided) do if part.Parent then part.CanCollide = true end end
    collided = {}
  end
end)
toggle(player, "Voar (olhe para cima/baixo)", "fly")
number(player, "Velocidade do voo", "fly", 10, 20, 300)

-- Visual
local function clearMarks()
  for _, m in ipairs(marks) do m:Destroy() end
  marks = {}
end
toggle(visual, "ESP ovos", "espEgg")
toggle(visual, "ESP jogadores", "espPlayer")

-- Extra
local function instant(p)
  if p:IsA("ProximityPrompt") and p.HoldDuration > 0 then
    holds[p] = holds[p] or p.HoldDuration
    p.HoldDuration = 0
  end
end
toggle(extra, "Prompt instantâneo", "instant", function(v)
  if v then
    for _, d in ipairs(workspace:GetDescendants()) do instant(d) end
  else
    for p, t in pairs(holds) do if p.Parent then p.HoldDuration = t end end
    holds = {}
  end
end)
toggle(extra, "Anti-AFK", "afk")
action(extra, "📋 Copiar diagnóstico do mapa", function()
  local out = { "PlaceId " .. game.PlaceId }
  for _, d in ipairs(game:GetDescendants()) do
    local ok, line = pcall(function()
      if d:IsA("ProximityPrompt") then
        return "PROMPT " .. d:GetFullName() .. " | " .. d.ActionText .. " | " .. d.ObjectText
      elseif d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
        return d.ClassName .. " " .. d:GetFullName()
      end
    end)
    if ok and line and #out < 400 then table.insert(out, line) end
  end
  if setclipboard then setclipboard(table.concat(out, "\n")); setStatus((#out - 1) .. " linhas copiadas")
  else setStatus("Este executor não tem setclipboard") end
end)

local function shutdown()
  if not alive then return end
  alive = false
  stopTravel()
  for _, c in ipairs(conns) do c:Disconnect() end
  clearMarks()
  for part in pairs(collided) do if part.Parent then part.CanCollide = true end end
  for p, t in pairs(holds) do if p.Parent then p.HoldDuration = t end end
  local _, h = char()
  if h then
    if on.speed and oldSpeed then h.WalkSpeed = oldSpeed end
    if on.jump and oldJump then h.JumpPower, h.UseJumpPower = oldJump, oldUsePower end
  end
  gui:Destroy()
end
env.BerlimHub = shutdown
action(extra, "❌ Fechar o hub", shutdown)

bind(RunService.Heartbeat, function()
  local _, h, r = char()
  if not h then return end
  if on.speed then h.WalkSpeed = cfg.speed end
  if on.jump then h.UseJumpPower, h.JumpPower = true, cfg.jump end
  if on.fly and not busy then
    local look = workspace.CurrentCamera.CFrame.LookVector
    local move = h.MoveDirection
    local flat = Vector3.new(look.X, 0, look.Z)
    local forward = flat.Magnitude > 0.01 and move:Dot(flat.Unit) or 0
    r.AssemblyLinearVelocity = move * cfg.fly + Vector3.new(0, look.Y * forward * cfg.fly, 0)
  end
end)
bind(RunService.Stepped, function()
  local c = char()
  if not (on.noclip and c) then return end
  for _, p in ipairs(c:GetDescendants()) do
    if p:IsA("BasePart") and p.CanCollide then collided[p] = true; p.CanCollide = false end
  end
end)
bind(UIS.JumpRequest, function()
  local _, h = char()
  if on.infjump and h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end)
bind(workspace.DescendantAdded, function(d)
  if on.instant then task.defer(instant, d) end
end)
bind(LP.Idled, function()
  if not on.afk then return end
  local vu = game:GetService("VirtualUser")
  vu:CaptureController()
  vu:ClickButton2(Vector2.new())
end)

task.spawn(function()
  while alive do
    if on.auto and not busy then
      local e = nextEgg()
      if e then steal(e) else setStatus("Auto Steal: esperando ovos") end
    end
    task.wait(0.5)
  end
end)

task.spawn(function()
  while alive do
    clearMarks()
    if on.espEgg then
      for i, e in ipairs(eggs()) do
        if i > 40 then break end
        local bill = make("BillboardGui", { Adornee = e.prompt.Parent, AlwaysOnTop = true, Size = UDim2.fromOffset(160, 20) }, gui)
        make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextColor3 = ACCENT, TextStrokeTransparency = 0,
          TextSize = 12, Font = Enum.Font.GothamBold, Text = string.format("%s [%d]", e.name, e.dist) }, bill)
        table.insert(marks, bill)
      end
    end
    if on.espPlayer then
      for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
          table.insert(marks, make("Highlight", { Adornee = p.Character, FillColor = Color3.fromRGB(255, 60, 60), FillTransparency = 0.6 }, gui))
        end
      end
    end
    task.wait(1)
  end
end)
