--[[
    Script Name: Berlim Hub V2 | Divine Style
    Credits: Berlim Pascoal
    Theme: Purple & Red
]]--

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return end

local TargetGui = (gethui and gethui()) or CoreGui or LocalPlayer:WaitForChild("PlayerGui")
local oldUI = TargetGui:FindFirstChild("BerlimHubV2")
if oldUI then oldUI:Destroy() end

-- ===== CONFIGURAÇÕES =====
local RAW_SCRIPT_URL = "https://raw.githubusercontent.com/xrafaelalbuquerque-collab/Berlim-v2/refs/heads/main/BerlimHub.lua"
local ORB_IMAGE = "rbxassetid://136902684546260" -- Troque pelo ID da sua foto aqui

-- Cores do Tema
local Colors = {
    Background = Color3.fromRGB(20, 15, 30),
    Sidebar = Color3.fromRGB(15, 10, 25),
    Element = Color3.fromRGB(30, 20, 45),
    Purple = Color3.fromRGB(130, 50, 255),
    Red = Color3.fromRGB(255, 50, 50),
    Text = Color3.fromRGB(255, 255, 255),
    SubText = Color3.fromRGB(150, 140, 160)
}

-- ===== VARIÁVEIS DE ESTADO =====
local PlayerState = {
    AutoSteal = false,
    IsFlying = false,
    FlySpeed = 100,
    Noclip = true,
    TargetMaxPlayers = 1,
    HopRarities = { Mythic = true, Divine = true, Celestial = true, Eternal = true, Ascended = true }
}
local IsFarming, IsHopping = false, false
local FakeChar, SafeZone = nil, nil

-- ===== SISTEMA DE UI (DIVINE STYLE) =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BerlimHubV2"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = TargetGui

-- 1. Botão Flutuante (Orb)
local OrbBtn = Instance.new("ImageButton")
OrbBtn.Name = "Orb"
OrbBtn.Size = UDim2.new(0, 50, 0, 50)
OrbBtn.Position = UDim2.new(0, 20, 0.5, -25)
OrbBtn.BackgroundColor3 = Colors.Purple
OrbBtn.Image = ORB_IMAGE
OrbBtn.Parent = ScreenGui
Instance.new("UICorner", OrbBtn).CornerRadius = UDim.new(1, 0)

local orbStroke = Instance.new("UIStroke", OrbBtn)
orbStroke.Color = Colors.Red
orbStroke.Thickness = 2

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
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        local delta = input.Position - dragStart
        OrbBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

-- 2. Janela Principal
local MainWin = Instance.new("Frame")
MainWin.Name = "MainWindow"
MainWin.Size = UDim2.new(0, 550, 0, 380)
MainWin.Position = UDim2.new(0.5, -275, 0.5, -190)
MainWin.BackgroundColor3 = Colors.Background
MainWin.BorderSizePixel = 0
MainWin.Visible = false
MainWin.Parent = ScreenGui
Instance.new("UICorner", MainWin).CornerRadius = UDim.new(0, 10)

local mainStroke = Instance.new("UIStroke", MainWin)
mainStroke.Color = Colors.Purple
mainStroke.Thickness = 1.5

-- Toggle da Janela
OrbBtn.MouseButton1Click:Connect(function()
    MainWin.Visible = not MainWin.Visible
end)

-- Header (TopBar)
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 40)
TopBar.BackgroundTransparency = 1
TopBar.Parent = MainWin

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -20, 1, 0)
Title.Position = UDim2.new(0, 20, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "BERLIM <font color='#FF3232'>HUB</font>"
Title.RichText = true
Title.TextColor3 = Colors.Text
Title.Font = Enum.Font.GothamBold
Title.TextSize = 16
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 30, 0, 30)
CloseBtn.Position = UDim2.new(1, -40, 0, 5)
CloseBtn.BackgroundTransparency = 1
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Colors.Red
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = TopBar
CloseBtn.MouseButton1Click:Connect(function() MainWin.Visible = false end)

-- Sidebar (Menu Esquerdo)
local Sidebar = Instance.new("Frame")
Sidebar.Size = UDim2.new(0, 140, 1, -40)
Sidebar.Position = UDim2.new(0, 0, 0, 40)
Sidebar.BackgroundColor3 = Colors.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.Parent = MainWin
Instance.new("UICorner", Sidebar).CornerRadius = UDim.new(0, 10)

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding = UDim.new(0, 5)
SideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
SideLayout.Parent = Sidebar

-- Container de Páginas (Direita)
local Pages = Instance.new("Frame")
Pages.Size = UDim2.new(1, -150, 1, -50)
Pages.Position = UDim2.new(0, 145, 0, 45)
Pages.BackgroundTransparency = 1
Pages.Parent = MainWin

-- Função para criar botões na Sidebar
local function CreateTab(name, icon)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -10, 0, 35)
    btn.BackgroundColor3 = Colors.Background
    btn.Text = " " .. name
    btn.TextColor3 = Colors.SubText
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 13
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.Parent = Sidebar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    return btn
end

local TabSteal = CreateTab("Auto Steal")
local TabFly = CreateTab("Player / Fly")
local TabSettings = CreateTab("Settings")

-- Função para criar páginas
local function CreatePage(tabBtn)
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.ScrollBarThickness = 2
    page.ScrollBarImageColor3 = Colors.Purple
    page.Visible = false
    page.Parent = Pages
    
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 10)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = page
    
    tabBtn.MouseButton1Click:Connect(function()
        for _, p in ipairs(Pages:GetChildren()) do
            if p:IsA("ScrollingFrame") then p.Visible = false end
        end
        for _, b in ipairs(Sidebar:GetChildren()) do
            if b:IsA("TextButton") then b.TextColor3 = Colors.SubText b.BackgroundColor3 = Colors.Background end
        end
        page.Visible = true
        tabBtn.TextColor3 = Colors.Text
        tabBtn.BackgroundColor3 = Colors.Element
    end)
    return page
end

local PageSteal = CreatePage(TabSteal)
local PageFly = CreatePage(TabFly)
local PageSettings = CreatePage(TabSettings)

-- Elementos de UI (Toggle / Slider / Button)
local function CreateToggle(parent, text, default, callback)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 40)
    frame.BackgroundColor3 = Colors.Element
    frame.Parent = parent
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 6)
    
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -60, 1, 0)
    label.Position = UDim2.new(0, 10, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Colors.Text
    label.Font = Enum.Font.Gotham
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = frame
    
    local bg = Instance.new("TextButton")
    bg.Size = UDim2.new(0, 40, 0, 20)
    bg.Position = UDim2.new(1, -50, 0.5, -10)
    bg.BackgroundColor3 = default and Colors.Purple or Colors.Sidebar
    bg.Text = ""
    bg.Parent = frame
    Instance.new("UICorner", bg).CornerRadius = UDim.new(1, 0)
    
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = default and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
    knob.BackgroundColor3 = Colors.Text
    knob.Parent = bg
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
    
    local state = default
    bg.MouseButton1Click:Connect(function()
        state = not state
        bg.BackgroundColor3 = state and Colors.Purple or Colors.Sidebar
        TweenService:Create(knob, TweenInfo.new(0.2), {Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)}):Play()
        if callback then callback(state) end
    end)
end

local function CreateButton(parent, text, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 35)
    btn.BackgroundColor3 = Colors.Purple
    btn.Text = text
    btn.TextColor3 = Colors.Text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 13
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    btn.MouseButton1Click:Connect(callback)
end

-- ===== PÁGINA: AUTO STEAL =====
local statusText = Instance.new("TextLabel")
statusText.Size = UDim2.new(1, 0, 0, 30)
statusText.BackgroundColor3 = Colors.Element
statusText.Text = "Status: Aguardando..."
statusText.TextColor3 = Colors.SubText
statusText.Font = Enum.Font.Gotham
statusText.TextSize = 11
statusText.Parent = PageSteal
Instance.new("UICorner", statusText).CornerRadius = UDim.new(0, 6)

CreateToggle(PageSteal, "Ativar Auto Steal", false, function(v) PlayerState.AutoSteal = v end)
CreateToggle(PageSteal, "Priorizar Raridade", true, function(v) end)
CreateToggle(PageSteal, "Anti Guard (Safe Zone)", true, function(v) end)
CreateToggle(PageSteal, "Auto Server Hop", false, function(v) end)
CreateButton(PageSteal, "Procurar Servidor Vazio", function() PerformServerHop() end)

-- ===== PÁGINA: FLY =====
CreateToggle(PageFly, "Ativar Fly", false, function(v)
    PlayerState.IsFlying = v
    if v then StartFly() else StopFly() end
end)
CreateToggle(PageFly, "Noclip (Atravessar Paredes)", true, function(v) PlayerState.Noclip = v end)
CreateButton(PageFly, "Ir para Safe Zone", function() TeleportToSafeZone() end)

-- ===== PÁGINA: SETTINGS =====
CreateButton(PageSettings, "Reiniciar Script", function()
    MainWin:Destroy()
    OrbBtn:Destroy()
end)

-- Ativa primeira aba
TabSteal.MouseButton1Click:Fire()

-- ===== OVERLAY IN-GAME (Botão acima do ovo) =====
local OverlayBtn = Instance.new("TextButton")
OverlayBtn.Size = UDim2.new(0, 100, 0, 30)
OverlayBtn.Position = UDim2.new(0.5, -50, 0.8, 0) -- Posição aproximada
OverlayBtn.BackgroundColor3 = Colors.Purple
OverlayBtn.Text = "AUTO STEAL: OFF"
OverlayBtn.TextColor3 = Colors.Text
OverlayBtn.Font = Enum.Font.GothamBold
OverlayBtn.TextSize = 10
OverlayBtn.Parent = ScreenGui
Instance.new("UICorner", OverlayBtn).CornerRadius = UDim.new(0, 6)

OverlayBtn.MouseButton1Click:Connect(function()
    PlayerState.AutoSteal = not PlayerState.AutoSteal
    OverlayBtn.Text = "AUTO STEAL: " .. (PlayerState.AutoSteal and "ON" or "OFF")
    OverlayBtn.BackgroundColor3 = PlayerState.AutoSteal and Colors.Purple or Colors.Red
end)

-- ===== LÓGICA DO JOGO =====
local FlyBV, FlyBG

function StartFly()
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return end
    local hrp = char.HumanoidRootPart
    
    FlyBV = Instance.new("BodyVelocity")
    FlyBV.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    FlyBV.Velocity = Vector3.zero
    FlyBV.Parent = hrp
    
    FlyBG = Instance.new("BodyGyro")
    FlyBG.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    FlyBG.P = 9e4
    FlyBG.CFrame = hrp.CFrame
    FlyBG.Parent = hrp
    
    char.Humanoid.PlatformStand = true
end

function StopFly()
    if FlyBV then FlyBV:Destroy() end
    if FlyBG then FlyBG:Destroy() end
    local char = LocalPlayer.Character
    if char and char:FindFirstChild("Humanoid") then
        char.Humanoid.PlatformStand = false
    end
end

RunService.RenderStepped:Connect(function()
    if PlayerState.IsFlying and LocalPlayer.Character then
        local hrp = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        local hum = LocalPlayer.Character:FindFirstChild("Humanoid")
        local cam = workspace.CurrentCamera
        if hrp and hum and FlyBV and FlyBG then
            hrp.Velocity = Vector3.zero
            FlyBG.CFrame = cam.CFrame
            local move = hum.MoveDirection
            if move.Magnitude > 0 then
                FlyBV.Velocity = (cam.CFrame.LookVector * -move.Z + cam.CFrame.RightVector * move.X).Unit * PlayerState.FlySpeed
            else
                FlyBV.Velocity = Vector3.zero
            end
        end
    end
end)

RunService.Stepped:Connect(function()
    if PlayerState.Noclip and LocalPlayer.Character then
        for _, v in pairs(LocalPlayer.Character:GetDescendants()) do
            if v:IsA("BasePart") and v.CanCollide then v.CanCollide = false end
        end
    end
end)

-- Safe Zone
local SAFE_POS = Vector3.new(-0.2, -2.3, -29.7)
function CreateSafeZone()
    if SafeZone then SafeZone:Destroy() end
    SafeZone = Instance.new("Part")
    SafeZone.Size = Vector3.new(12, 1, 12)
    SafeZone.CFrame = CFrame.new(SAFE_POS)
    SafeZone.Anchored = true
    SafeZone.Transparency = 0.5
    SafeZone.Color = Colors.Purple
    SafeZone.Parent = workspace
end
CreateSafeZone()

function TeleportToSafeZone()
    local char = LocalPlayer.Character
    if char and char:FindFirstChild("HumanoidRootPart") then
        char.HumanoidRootPart.CFrame = CFrame.new(SAFE_POS + Vector3.new(0, 3, 0))
    end
end

-- Auto Steal Engine (ProximityPrompt)
task.spawn(function()
    while task.wait(0.1) do
        if PlayerState.AutoSteal and not IsFarming and not IsHopping then
            IsFarming = true
            statusText.Text = "Status: Procurando ovos..."
            
            -- Procura ProximityPrompts
            local bestEgg = nil
            for _, obj in pairs(workspace:GetDescendants()) do
                if obj:IsA("ProximityPrompt") and obj.Enabled then
                    local model = obj.Parent
                    if model:IsA("Model") or model:IsA("BasePart") then
                        local part = model:IsA("BasePart") and model or model:FindFirstChildWhichIsA("BasePart")
                        if part then
                            if string.find(string.lower(model.Name), "egg") or string.find(string.lower(obj.Parent.Name), "egg") then
                                bestEgg = {prompt = obj, part = part}
                                break
                            end
                        end
                    end
                end
            end
            
            if bestEgg then
                statusText.Text = "Status: Roubando ovo..."
                local char = LocalPlayer.Character
                if char and char:FindFirstChild("HumanoidRootPart") then
                    char.HumanoidRootPart.CFrame = bestEgg.part.CFrame + Vector3.new(0, -3.5, 0)
                    task.wait(0.2)
                    if fireproximityprompt then
                        fireproximityprompt(bestEgg.prompt)
                    else
                        bestEgg.prompt:InputHoldBegin()
                        bestEgg.prompt:InputHoldEnd()
                    end
                    task.wait(0.3)
                    TeleportToSafeZone()
                end
            else
                statusText.Text = "Status: Nenhum ovo encontrado."
            end
            IsFarming = false
        end
    end
end)

-- Server Hop
function PerformServerHop()
    if IsHopping then return end
    IsHopping = true
    statusText.Text = "Status: Procurando servidor..."
    
    local placeId = game.PlaceId
    local success, response = pcall(function()
        return game:HttpGet("https://games.roblox.com/v1/games/" .. placeId .. "/servers/0?sortOrder=Asc&limit=100")
    end)
    
    if success and response then
        local data = HttpService:JSONDecode(response)
        local validServers = {}
        for _, server in pairs(data.data) do
            if server.playing < server.maxPlayers then
                table.insert(validServers, server.id)
            end
        end
        
        if #validServers > 0 then
            local queueFunc = (syn and syn.queue_on_teleport) or queue_on_teleport
            if queueFunc then
                queueFunc(string.format([[
                    repeat task.wait(1) until game:IsLoaded()
                    task.wait(2)
                    loadstring(game:HttpGet("%s"))()
                ]], RAW_SCRIPT_URL))
            end
            TeleportService:TeleportToPlaceInstance(placeId, validServers[math.random(1, #validServers)], LocalPlayer)
        else
            statusText.Text = "Status: Nenhum servidor vazio."
            IsHopping = false
        end
    else
        statusText.Text = "Status: Falha ao buscar."
        IsHopping = false
    end
end

print("[BERLIM HUB] Carregado com sucesso (Divine Style).")
