--[[
    Script Name: Berlim Hub VIP
    Theme: Purple / Red / Black
]]--

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return end

local TargetGui = (gethui and gethui()) or CoreGui or LocalPlayer:WaitForChild("PlayerGui")
local oldUI = TargetGui:FindFirstChild("BerlimVIP")
if oldUI then oldUI:Destroy() end

-- >>> TROQUE PELO ID DA SUA FOTO (Instruções no final) <<<
local ORB_IMAGE = "rbxassetid://136902684546260" 
local RAW_SCRIPT_URL = "https://raw.githubusercontent.com/xrafaelalbuquerque-collab/Berlim-v2/refs/heads/main/BerlimHub.lua"

-- ===== MÓDULOS DO JOGO (OPEN SOURCE) =====
local Networking = ReplicatedStorage:WaitForChild("Packages", 10) and ReplicatedStorage.Packages:WaitForChild("Networking", 10)
local AskFieldEggCarry = Networking and Networking:WaitForChild("RF/EggWorld/AskFieldEggCarry", 5)
local AskRedeemAll = Networking and Networking:WaitForChild("RF/Codex/AskRedeemAll", 5)
local WearBest = Networking and Networking:WaitForChild("RF/Haul/WearBest", 5)
local UpgradePen = ReplicatedStorage:FindFirstChild("UpgradePen")
local UpgradeTreadmill = ReplicatedStorage:FindFirstChild("UpgradeTreadmill")

-- Coordenadas do mapa (atualizado com Titan Temple)
local AreaLocations = {
    ["Forest"] = Vector3.new(595, 71, -325),
    ["Lake"] = Vector3.new(740, 71, -413),
    ["Desert"] = Vector3.new(949, 71, -320),
    ["Jungle"] = Vector3.new(1184, 71, -413),
    ["Snow"] = Vector3.new(1490, 71, -316),
    ["Volcano"] = Vector3.new(1883, 71, -405),
    ["Abyss Ocean"] = Vector3.new(2280, 71, -329),
    ["Prehistoric"] = Vector3.new(2804, 71, -395),
    ["Cosmic"] = Vector3.new(3390, 71, -326),
    ["Cherry Blossom"] = Vector3.new(4027, 71, -398),
    ["Titan Temple"] = Vector3.new(4801, 71, -331)
}
local AreaList = {"Forest", "Lake", "Desert", "Jungle", "Snow", "Volcano", "Abyss Ocean", "Prehistoric", "Cosmic", "Cherry Blossom", "Titan Temple"}
local currentAreaIndex = 1
local selectedArea = "Forest"

-- Cores do Tema
local Colors = {
    Bg = Color3.fromRGB(12, 10, 18),
    Sidebar = Color3.fromRGB(8, 6, 12),
    Element = Color3.fromRGB(22, 18, 32),
    Purple = Color3.fromRGB(130, 50, 255),
    Red = Color3.fromRGB(255, 50, 50),
    Text = Color3.fromRGB(255, 255, 255),
    Sub = Color3.fromRGB(160, 150, 180)
}

-- Estado
local State = { AutoSteal = false, Speed = false, Bypass = false, AutoEquip = false, AutoUpgrade = false, Fly = false, Noclip = true }
local IsBusy = false
local StatusText
local FlyBV, FlyBG
local fixedSpeed = 200

-- ===== FUNÇÕES LÓGICAS =====

local function getCFrame(obj)
    if not obj then return nil end
    if obj:IsA("Model") then return obj:PrimaryPart and obj.PrimaryPart.CFrame or obj:GetPivot() end
    if obj:IsA("BasePart") then return obj.CFrame end
    return nil
end

local function getTargetBaseCFrame()
    local success, base = pcall(function() return workspace.__OBJECTS.Build.MainMap.Bases:GetChildren()[8] end)
    if success and base then return getCFrame(base) end
    return nil
end

local function setupBypass()
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    
    local oldHealth, oldMax = hum.Health, hum.MaxHealth
    hum.Archivable = true
    local clone = hum:Clone()
    for _, v in ipairs(clone:GetChildren()) do if v:IsA("Animator") then v:Destroy() end end
    
    hum.Name = "_OldHumanoid"
    clone.Name = "Humanoid"
    clone.Parent = char
    local anim = Instance.new("Animator")
    anim.Parent = clone
    
    clone.WalkSpeed = State.Speed and fixedSpeed or 16
    clone.MaxHealth = oldMax
    clone.Health = oldHealth
    
    if workspace.CurrentCamera then workspace.CurrentCamera.CameraSubject = clone end
    hum:Destroy()
end

local function startFly()
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return end
    local hrp = char.HumanoidRootPart
    FlyBV = Instance.new("BodyVelocity")
    FlyBV.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    FlyBV.Parent = hrp
    FlyBG = Instance.new("BodyGyro")
    FlyBG.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    FlyBG.P = 9e4
    FlyBG.Parent = hrp
    char.Humanoid.PlatformStand = true
end

local function stopFly()
    if FlyBV then FlyBV:Destroy() FlyBV = nil end
    if FlyBG then FlyBG:Destroy() FlyBG = nil end
    if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid") then
        LocalPlayer.Character.Humanoid.PlatformStand = false
    end
end

-- ===== LOOPS DE AUTOMAÇÃO =====

-- Auto Steal (ValueHat Engine + Plant)
task.spawn(function()
    while task.wait(0.1) do
        if State.AutoSteal and not IsBusy then
            IsBusy = true
            local char = LocalPlayer.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            
            if hrp and AskFieldEggCarry then
                StatusText.Text = "Status: Viajando para " .. selectedArea
                local areaPos = AreaLocations[selectedArea]
                hrp.CFrame = CFrame.new(areaPos)
                task.wait(0.5)
                
                StatusText.Text = "Status: Procurando ovos..."
                local eggSlots = workspace:FindFirstChild("AreaEggSlotsClient")
                local bestEgg = nil
                local minDist = math.huge
                
                if eggSlots then
                    for _, egg in ipairs(eggSlots:GetChildren()) do
                        if egg:IsA("Model") then
                            local cf = getCFrame(egg)
                            if cf then
                                local dist = (cf.Position - areaPos).Magnitude
                                if dist < 200 and dist < minDist then
                                    minDist = dist
                                    bestEgg = { cf = cf, uid = egg.Name }
                                end
                            end
                        end
                    end
                end
                
                if bestEgg then
                    StatusText.Text = "Status: Roubando " .. bestEgg.uid
                    hrp.CFrame = bestEgg.cf + Vector3.new(0, 1, 0)
                    task.wait(0.2)
                    pcall(function() AskFieldEggCarry:InvokeServer({ Uid = bestEgg.uid }) end)
                    task.wait(0.4)
                    
                    StatusText.Text = "Status: Voltando para a base..."
                    local baseCF = getTargetBaseCFrame()
                    if baseCF then hrp.CFrame = baseCF + Vector3.new(0, 3, 0) end
                    task.wait(0.5)
                else
                    StatusText.Text = "Status: Nenhum ovo na área."
                end
            end
            IsBusy = false
        end
    end
end)

-- Speed & Bypass Loop
RunService.Heartbeat:Connect(function()
    if State.Speed and LocalPlayer.Character then
        local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = fixedSpeed end
    end
end)

-- Auto Equip & Upgrades
task.spawn(function()
    while task.wait(1) do
        if State.AutoEquip then
            pcall(function()
                ReplicatedStorage.Remotes.Reliable:FireServer({ E = 3986368133, P = {}, R = "20" })
                if WearBest then WearBest:InvokeServer() end
            end)
        end
        if State.AutoUpgrade then
            if UpgradePen then pcall(function() UpgradePen:FireServer() end) end
            if UpgradeTreadmill then pcall(function() UpgradeTreadmill:FireServer() end) end
        end
    end
end)

-- Fly & Noclip Loop
RunService.RenderStepped:Connect(function()
    if State.Fly and LocalPlayer.Character then
        local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        local cam = workspace.CurrentCamera
        if hrp and hum and FlyBV and FlyBG then
            hrp.Velocity = Vector3.zero
            FlyBG.CFrame = cam.CFrame
            local move = hum.MoveDirection
            if move.Magnitude > 0 then
                FlyBV.Velocity = (cam.CFrame.LookVector * -move.Z + cam.CFrame.RightVector * move.X).Unit * 100
            else
                FlyBV.Velocity = Vector3.zero
            end
        end
    end
end)

RunService.Stepped:Connect(function()
    if State.Noclip and LocalPlayer.Character then
        for _, v in pairs(LocalPlayer.Character:GetDescendants()) do
            if v:IsA("BasePart") and v.CanCollide then v.CanCollide = false end
        end
    end
end)

-- ===== SISTEMA DE UI =====

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BerlimVIP"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = TargetGui

-- Botão Flutuante (Sua Imagem)
local OrbBtn = Instance.new("ImageButton")
OrbBtn.Size = UDim2.new(0, 60, 0, 60)
OrbBtn.Position = UDim2.new(0, 20, 0.5, -30)
OrbBtn.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
OrbBtn.BackgroundTransparency = 0.2
OrbBtn.Image = ORB_IMAGE
OrbBtn.Parent = ScreenGui
Instance.new("UICorner", OrbBtn).CornerRadius = UDim.new(1, 0)
local orbStroke = Instance.new("UIStroke", OrbBtn)
orbStroke.Color = Colors.Purple
orbStroke.Thickness = 2.5
orbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

-- Arrastar Orb
local dragging, dragInput, dragStart, startPos
OrbBtn.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = OrbBtn.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
OrbBtn.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then dragInput = input end
end)
UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - dragStart
        OrbBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

-- Janela Principal
local MainWin = Instance.new("Frame")
MainWin.Size = UDim2.new(0, 580, 0, 400)
MainWin.Position = UDim2.new(0.5, -290, 0.5, -200)
MainWin.BackgroundColor3 = Colors.Bg
MainWin.BorderSizePixel = 0
MainWin.Visible = false
MainWin.Parent = ScreenGui
Instance.new("UICorner", MainWin).CornerRadius = UDim.new(0, 12)
local mainStroke = Instance.new("UIStroke", MainWin)
mainStroke.Color = Colors.Purple
mainStroke.Thickness = 1.5

OrbBtn.MouseButton1Click:Connect(function() MainWin.Visible = not MainWin.Visible end)

-- Header
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 50)
TopBar.BackgroundTransparency = 1
TopBar.Parent = MainWin

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -20, 1, 0)
Title.Position = UDim2.new(0, 20, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "BERLIM <font color='#FF3232'>VIP</font>"
Title.RichText = true
Title.TextColor3 = Colors.Text
Title.Font = Enum.Font.GothamBlack
Title.TextSize = 20
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 30, 0, 30)
CloseBtn.Position = UDim2.new(1, -40, 0, 10)
CloseBtn.BackgroundTransparency = 1
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Colors.Red
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 15
CloseBtn.Parent = TopBar
CloseBtn.MouseButton1Click:Connect(function() MainWin.Visible = false end)

-- Sidebar
local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0, 150, 1, -60)
Sidebar.Position = UDim2.new(0, 10, 0, 50)
Sidebar.BackgroundColor3 = Colors.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.Parent = MainWin
Instance.new("UICorner", Sidebar).CornerRadius = UDim.new(0, 10)

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding = UDim.new(0, 8)
SideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
SideLayout.Parent = Sidebar

local Pages = Instance.new("Frame")
Pages.Size = UDim2.new(1, -170, 1, -60)
Pages.Position = UDim2.new(0, 160, 0, 50)
Pages.BackgroundTransparency = 1
Pages.Parent = MainWin

local function CreateTab(name)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -10, 0, 38)
    btn.BackgroundColor3 = Colors.Bg
    btn.Text = " " .. name
    btn.TextColor3 = Colors.Sub
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 13
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.Parent = Sidebar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
    return btn
end

local function CreatePage()
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.ScrollBarThickness = 2
    page.ScrollBarImageColor3 = Colors.Purple
    page.Visible = false
    page.Parent = Pages
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = page
    return page
end

local TabFarm = CreateTab("Auto Farm")
local TabPlayer = CreateTab("Player")
local TabConfig = CreateTab("Config")

local PageFarm = CreatePage()
local PagePlayer = CreatePage()
local PageConfig = CreatePage()

local function SelectTab(btn, page)
    for _, p in ipairs(Pages:GetChildren()) do if p:IsA("ScrollingFrame") then p.Visible = false end end
    for _, b in ipairs(Sidebar:GetChildren()) do if b:IsA("TextButton") then b.TextColor3 = Colors.Sub b.BackgroundColor3 = Colors.Bg end end
    page.Visible = true
    btn.TextColor3 = Colors.Text
    btn.BackgroundColor3 = Colors.Element
end

TabFarm.MouseButton1Click:Connect(function() SelectTab(TabFarm, PageFarm) end)
TabPlayer.MouseButton1Click:Connect(function() SelectTab(TabPlayer, PagePlayer) end)
TabConfig.MouseButton1Click:Connect(function() SelectTab(TabConfig, PageConfig) end)

-- Componentes UI
local function CreateToggle(parent, text, default, callback)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 42)
    frame.BackgroundColor3 = Colors.Element
    frame.Parent = parent
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
    
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -60, 1, 0)
    label.Position = UDim2.new(0, 12, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Colors.Text
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 13
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = frame
    
    local bg = Instance.new("TextButton")
    bg.Size = UDim2.new(0, 42, 0, 22)
    bg.Position = UDim2.new(1, -54, 0.5, -11)
    bg.BackgroundColor3 = default and Colors.Purple or Colors.Sidebar
    bg.Text = ""
    bg.Parent = frame
    Instance.new("UICorner", bg).CornerRadius = UDim.new(1, 0)
    
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 18, 0, 18)
    knob.Position = default and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)
    knob.BackgroundColor3 = Colors.Text
    knob.Parent = bg
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
    
    local state = default
    bg.MouseButton1Click:Connect(function()
        state = not state
        bg.BackgroundColor3 = state and Colors.Purple or Colors.Sidebar
        TweenService:Create(knob, TweenInfo.new(0.2), {Position = state and UDim2.new(1, -20, 0.5, -9) or UDim2.new(0, 2, 0.5, -9)}):Play()
        if callback then callback(state) end
    end)
end

local function CreateButton(parent, text, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 38)
    btn.BackgroundColor3 = Colors.Purple
    btn.Text = text
    btn.TextColor3 = Colors.Text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 13
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
    btn.MouseButton1Click:Connect(callback)
end

-- Preencher Aba Farm
StatusText = Instance.new("TextLabel")
StatusText.Size = UDim2.new(1, 0, 0, 32)
StatusText.BackgroundColor3 = Colors.Element
StatusText.Text = "Status: Aguardando..."
StatusText.TextColor3 = Colors.Purple
StatusText.Font = Enum.Font.GothamBold
StatusText.TextSize = 12
StatusText.Parent = PageFarm
Instance.new("UICorner", StatusText).CornerRadius = UDim.new(0, 8)

local AreaBtn = Instance.new("TextButton")
AreaBtn.Size = UDim2.new(1, 0, 0, 38)
AreaBtn.BackgroundColor3 = Colors.Element
AreaBtn.Text = "Bioma: " .. selectedArea
AreaBtn.TextColor3 = Colors.Text
AreaBtn.Font = Enum.Font.GothamBold
AreaBtn.TextSize = 13
AreaBtn.Parent = PageFarm
Instance.new("UICorner", AreaBtn).CornerRadius = UDim.new(0, 8)
AreaBtn.MouseButton1Click:Connect(function()
    currentAreaIndex = currentAreaIndex + 1
    if currentAreaIndex > #AreaList then currentAreaIndex = 1 end
    selectedArea = AreaList[currentAreaIndex]
    AreaBtn.Text = "Bioma: " .. selectedArea
end)

CreateToggle(PageFarm, "Ativar Auto Steal", false, function(v) State.AutoSteal = v end)
CreateToggle(PageFarm, "Auto Equipar Melhor Pet", false, function(v) State.AutoEquip = v end)
CreateToggle(PageFarm, "Auto Melhorar Base/Treadmill", false, function(v) State.AutoUpgrade = v end)

-- Preencher Aba Player
CreateToggle(PagePlayer, "Ativar Fly", false, function(v)
    State.Fly = v
    if v then startFly() else stopFly() end
end)
CreateToggle(PagePlayer, "Noclip", true, function(v) State.Noclip = v end)
CreateToggle(PagePlayer, "Speed Hack (Bypass)", false, function(v)
    State.Speed = v
    State.Bypass = v
    if v then setupBypass() end
end)

-- Preencher Aba Config
CreateButton(PageConfig, "Reiniciar Hub", function()
    if TargetGui:FindFirstChild("BerlimVIP") then TargetGui.BerlimVIP:Destroy() end
end)

-- Iniciar
SelectTab(TabFarm, PageFarm)
print("[BERLIM VIP] Carregado com sucesso!")
