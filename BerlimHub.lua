--[[
    Script Name: Berlim Hub | Auto Steal & Fly Master Engine
    Credits: Berlim Hub
    Feature: Auto Steal (ProximityPrompt), Fly + NoClip, Server Hop, Safe Zone,
             Filtro por Área e Raridade, Config persistente em JSON
]]--

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    warn("[BERLIM HUB] LocalPlayer não encontrado.")
    return
end

local TargetGui
pcall(function() TargetGui = CoreGui end)
if not TargetGui then
    TargetGui = LocalPlayer:WaitForChild("PlayerGui", 5)
end
if not TargetGui then
    warn("[BERLIM HUB] TargetGui inacessível.")
    return
end

local oldUI = TargetGui:FindFirstChild("BerlimHubUI")
if oldUI then oldUI:Destroy() end

-- ===== VARIÁVEIS =====
local SafeZoneBlock = nil
local IsFarming = false
local IsHopping = false
local CONFIG_FILE_NAME = "BerlimHub_Config.json"

local FLY_SPEED_MIN = 10
local FLY_SPEED_MAX = 1000
local FLY_SPEED_DEFAULT = 100

local FakeCharacterModel = nil

-- >>> TROQUE AQUI: coloque a URL raw do SEU repositório GitHub
local RAW_SCRIPT_URL = "https://raw.githubusercontent.com/xrafaelalbuquerque-collab/Berlim-v2/refs/heads/main/BerlimHub.lua"

local VALID_AREAS = {
    "Meadow", "CoralReef", "Winter", "Desert", "CrystalMines",
    "Jungle", "MysticIsles", "Prehistoric", "CelestialHeights", "Savannah"
}

local AREA_DISPLAY_NAMES = {
    Meadow = "🍃 Meadow", CoralReef = "🪸 Coral Reef", Winter = "❄️ Winter",
    Desert = "🌵 Desert", CrystalMines = "💎 Crystal Mines", Jungle = "🌴 Jungle",
    MysticIsles = "🎯 Mystic Isles", Prehistoric = "🦖 Prehistoric",
    CelestialHeights = "☁️ Celestial Heights", Savannah = "🦁 Savannah"
}

local AREA_PATTERNS = {
    Meadow = {"meadow"}, CoralReef = {"coral", "reef"}, Winter = {"winter", "snow", "ice"},
    Desert = {"desert", "sand"}, CrystalMines = {"crystal", "mine"}, Jungle = {"jungle"},
    MysticIsles = {"mystic", "isle"}, Prehistoric = {"prehistoric", "dino"},
    CelestialHeights = {"celestial", "sky"}, Savannah = {"savannah"}
}

local OrderedRarities = {
    "Ascended", "Eternal", "Celestial", "Divine", "Mythic",
    "Legendary", "Epic", "Rare", "Uncommon", "Common"
}

local HopRaritiesList = {
    "Ascended", "Eternal", "Celestial", "Divine", "Mythic"
}

local RarityPriority = {
    Ascended = 10, Eternal = 9, Celestial = 8, Divine = 7,
    Mythic = 6, Legendary = 5, Epic = 4, Rare = 3, Uncommon = 2, Common = 1
}

local RarityColors = {
    Common = Color3.fromRGB(203, 213, 225), Uncommon = Color3.fromRGB(34, 197, 94),
    Rare = Color3.fromRGB(59, 130, 246), Epic = Color3.fromRGB(168, 85, 247),
    Legendary = Color3.fromRGB(251, 191, 36), Mythic = Color3.fromRGB(239, 68, 68),
    Divine = Color3.fromRGB(236, 72, 153), Celestial = Color3.fromRGB(6, 182, 212),
    Eternal = Color3.fromRGB(99, 102, 241), Ascended = Color3.fromRGB(244, 63, 94)
}

local PlayerState = {
    FlyUIVisible = false,
    IsFlying = false,
    FlySpeed = FLY_SPEED_DEFAULT,
    AutoSteal = true,
    StealPriority = true,
    TargetMaxPlayers = 1,
    AutoHopAfterRarity = false,
    KeepAutoHopAfterServerHop = false,
    HopRarities = {
        Mythic = false, Divine = false, Celestial = false, Eternal = false, Ascended = false
    },
    SelectedAreas = {
        Meadow = true, CoralReef = true, Winter = true, Desert = true, CrystalMines = true,
        Jungle = true, MysticIsles = true, Prehistoric = true, CelestialHeights = true, Savannah = true
    },
    SelectedRarities = {
        Common = true, Uncommon = true, Rare = true, Epic = true, Legendary = true,
        Mythic = true, Divine = true, Celestial = true, Eternal = true, Ascended = true
    }
}

-- ===== CONFIG =====
local function SaveConfig()
    if not writefile then return end
    local data = {
        FlyUIVisible = PlayerState.FlyUIVisible,
        FlySpeed = math.clamp(PlayerState.FlySpeed, FLY_SPEED_MIN, FLY_SPEED_MAX),
        AutoSteal = PlayerState.AutoSteal,
        StealPriority = PlayerState.StealPriority,
        TargetMaxPlayers = PlayerState.TargetMaxPlayers,
        AutoHopAfterRarity = PlayerState.AutoHopAfterRarity,
        KeepAutoHopAfterServerHop = PlayerState.KeepAutoHopAfterServerHop,
        HopRarities = PlayerState.HopRarities,
        SelectedAreas = PlayerState.SelectedAreas,
        SelectedRarities = PlayerState.SelectedRarities
    }
    pcall(function() writefile(CONFIG_FILE_NAME, HttpService:JSONEncode(data)) end)
end

local function LoadConfig()
    if not (readfile and isfile and isfile(CONFIG_FILE_NAME)) then return end
    local ok, result = pcall(function() return HttpService:JSONDecode(readfile(CONFIG_FILE_NAME)) end)
    if ok and type(result) == "table" then
        if result.FlyUIVisible ~= nil then PlayerState.FlyUIVisible = result.FlyUIVisible end
        if result.FlySpeed ~= nil then PlayerState.FlySpeed = math.clamp(result.FlySpeed, FLY_SPEED_MIN, FLY_SPEED_MAX) end
        if result.AutoSteal ~= nil then PlayerState.AutoSteal = result.AutoSteal end
        if result.StealPriority ~= nil then PlayerState.StealPriority = result.StealPriority end
        if result.TargetMaxPlayers ~= nil then PlayerState.TargetMaxPlayers = math.clamp(result.TargetMaxPlayers, 1, 6) end
        if result.AutoHopAfterRarity ~= nil then PlayerState.AutoHopAfterRarity = result.AutoHopAfterRarity end
        if result.KeepAutoHopAfterServerHop ~= nil then PlayerState.KeepAutoHopAfterServerHop = result.KeepAutoHopAfterServerHop end
        if type(result.HopRarities) == "table" then for k, v in pairs(result.HopRarities) do PlayerState.HopRarities[k] = v end end
        if type(result.SelectedAreas) == "table" then for k, v in pairs(result.SelectedAreas) do PlayerState.SelectedAreas[k] = v end end
        if type(result.SelectedRarities) == "table" then for k, v in pairs(result.SelectedRarities) do PlayerState.SelectedRarities[k] = v end end
    end
    PlayerState.IsFlying = false
end

LoadConfig()

local flyBodyVelocity, flyBodyGyro
local CustomToggleImageAsset = "rbxthumb://type=Asset&id=136902684546260&w=150&h=150"

-- ===== SERVER HOP =====
local HopStatusText = nil
local function PerformServerHop(overrideTargetPlayers)
    if IsHopping then return end
    IsHopping = true
    if not PlayerState.KeepAutoHopAfterServerHop then
        PlayerState.AutoHopAfterRarity = false
    end
    SaveConfig()

    local targetPlayers = overrideTargetPlayers or PlayerState.TargetMaxPlayers
    local placeId, currentJobId = game.PlaceId, game.JobId
    if not placeId or not currentJobId then IsHopping = false return end

    if HopStatusText then
        HopStatusText.Text = string.format("⏳ Buscando (%d Player)...", targetPlayers)
        HopStatusText.TextColor3 = Color3.fromRGB(251, 191, 36)
    end

    local queueFunc = (syn and syn.queue_on_teleport) or queue_on_teleport or (fluxus and fluxus.queue_on_teleport)
    if typeof(queueFunc) == "function" then
        pcall(function()
            queueFunc(string.format([[
                repeat task.wait(1) until game:IsLoaded()
                task.wait(2)
                loadstring(game:HttpGet("%s"))()
            ]], RAW_SCRIPT_URL))
        end)
    end

    for _ = 1, 3 do
        local ok, response = pcall(function()
            return game:HttpGet("https://games.roblox.com/v1/games/" .. placeId .. "/servers/0?sortOrder=Asc&limit=100")
        end)
        if ok and response then
            local ok2, result = pcall(function() return HttpService:JSONDecode(response) end)
            if ok2 and result and result.data then
                local valid = {}
                for _, server in ipairs(result.data) do
                    if server.id and server.id ~= currentJobId and server.playing then
                        if server.playing <= targetPlayers and server.playing < server.maxPlayers then
                            table.insert(valid, server.id)
                        end
                    end
                end
                if #valid > 0 then
                    if HopStatusText then
                        HopStatusText.Text = "✅ Teleportando..."
                        HopStatusText.TextColor3 = Color3.fromRGB(34, 197, 94)
                    end
                    task.wait(0.5)
                    TeleportService:TeleportToPlaceInstance(placeId, valid[math.random(1, #valid)], LocalPlayer)
                    return
                end
            end
        end
        task.wait(1)
    end

    if HopStatusText then
        HopStatusText.Text = "❌ Servidor não encontrado"
        HopStatusText.TextColor3 = Color3.fromRGB(239, 68, 68)
    end
    IsHopping = false
end

-- ===== SAFE ZONE =====
local FIXED_SAFEZONE_POS = Vector3.new(-0.2, -2.3, -29.7)

local function CreateSafeZoneAtCurrentPos()
    if SafeZoneBlock and SafeZoneBlock.Parent then SafeZoneBlock:Destroy() end
    SafeZoneBlock = Instance.new("Part")
    SafeZoneBlock.Name = "BerlimHub_SafeZone"
    SafeZoneBlock.Size = Vector3.new(12, 1, 12)
    SafeZoneBlock.CFrame = CFrame.new(FIXED_SAFEZONE_POS)
    SafeZoneBlock.Anchored = true
    SafeZoneBlock.CanCollide = true
    SafeZoneBlock.Transparency = 0
    SafeZoneBlock.Parent = workspace
    local LogoDecal = Instance.new("Decal", SafeZoneBlock)
    LogoDecal.Name = "BerlimLogo"
    LogoDecal.Texture = "rbxassetid://1000874809"
    LogoDecal.Face = Enum.NormalId.Top
end

task.spawn(CreateSafeZoneAtCurrentPos)
LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    CreateSafeZoneAtCurrentPos()
end)

local function DropHeldItems()
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then pcall(function() hum:UnequipTools() end) end
    for _, item in ipairs(char:GetChildren()) do
        if item:IsA("Tool") then
            pcall(function() item.CanBeDropped = true item.Parent = workspace end)
        end
    end
end

local function TeleportToSafeZone()
    if not SafeZoneBlock or not SafeZoneBlock.Parent then CreateSafeZoneAtCurrentPos() end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hrp and hum and hum.Health > 0 and SafeZoneBlock then
        pcall(function()
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.CFrame = SafeZoneBlock.CFrame + Vector3.new(0, 3.5, 0)
        end)
        DropHeldItems()
    end
end

-- ===== VISUAL LOCK =====
local function SetCharacterVisibility(char, visible)
    if not char then return end
    for _, child in ipairs(char:GetDescendants()) do
        if child:IsA("BasePart") or child:IsA("Decal") then
            if child.Name ~= "HumanoidRootPart" then
                child.Transparency = visible and 0 or 1
            end
        end
    end
end

local function EnableVisualLock()
    local char = LocalPlayer.Character
    if not char or FakeCharacterModel then return end
    char.Archivable = true
    FakeCharacterModel = char:Clone()
    FakeCharacterModel.Name = "BerlimHub_FakeChar"
    for _, child in ipairs(FakeCharacterModel:GetDescendants()) do
        if child:IsA("Script") or child:IsA("LocalScript") then
            child:Destroy()
        elseif child:IsA("BasePart") then
            child.Anchored = true
            child.CanCollide = false
        end
    end
    if SafeZoneBlock then
        FakeCharacterModel:SetPrimaryPartCFrame(SafeZoneBlock.CFrame + Vector3.new(0, 3.5, 0))
    else
        FakeCharacterModel:SetPrimaryPartCFrame(char:GetPrimaryPartCFrame())
    end
    FakeCharacterModel.Parent = workspace
    SetCharacterVisibility(char, false)
    local cam = workspace.CurrentCamera
    local fakeHum = FakeCharacterModel:FindFirstChildOfClass("Humanoid")
    if cam and fakeHum then
        cam.CameraType = Enum.CameraType.Custom
        cam.CameraSubject = fakeHum
    end
end

local function DisableVisualLock()
    local char = LocalPlayer.Character
    if FakeCharacterModel then
        FakeCharacterModel:Destroy()
        FakeCharacterModel = nil
    end
    if char then
        SetCharacterVisibility(char, true)
        local cam = workspace.CurrentCamera
        local hum = char:FindFirstChildOfClass("Humanoid")
        if cam and hum then
            cam.CameraType = Enum.CameraType.Custom
            cam.CameraSubject = hum
        end
    end
end

-- ===== AREA DETECTION =====
local function DetectEggZone(eggModel)
    if not eggModel then return nil end
    local function MatchPattern(str)
        if not str then return nil end
        local lower = string.lower(str)
        for areaKey, patterns in pairs(AREA_PATTERNS) do
            for _, pattern in ipairs(patterns) do
                if string.find(lower, pattern) then return areaKey end
            end
        end
        return nil
    end

    local zoneAttr = eggModel:GetAttribute("Zone") or eggModel:GetAttribute("Area") or eggModel:GetAttribute("Location")
    local matched = MatchPattern(zoneAttr)
    if matched then return matched end

    local parent = eggModel.Parent
    while parent and parent ~= workspace do
        matched = MatchPattern(parent.Name)
        if matched then return matched end
        parent = parent.Parent
    end
    return MatchPattern(eggModel.Name)
end

-- ===== AUTO STEAL =====
local function GetValidEggTargets()
    local valid = {}
    for _, obj in ipairs(workspace:GetDescendants()) do
        if not obj:IsA("ProximityPrompt") or not obj.Enabled then continue end
        local eggModel = obj.Parent
        while eggModel and eggModel ~= workspace and not eggModel:IsA("Model") do eggModel = eggModel.Parent end
        if not eggModel or not eggModel.Parent then continue end

        local zone = DetectEggZone(eggModel)
        if not zone or PlayerState.SelectedAreas[zone] ~= true then continue end

        local rarity = eggModel:GetAttribute("Rarity") or "Common"
        local modelName = string.lower(eggModel.Name)
        for rName, _ in pairs(PlayerState.SelectedRarities) do
            if string.find(modelName, string.lower(rName)) then rarity = rName end
        end
        if PlayerState.SelectedRarities[rarity] ~= true then continue end

        local part = obj.Parent:IsA("BasePart") and obj.Parent or eggModel:FindFirstChildWhichIsA("BasePart")
        if part and part.Parent then
            table.insert(valid, {
                Prompt = obj, Model = eggModel, Rarity = rarity, Zone = zone,
                Priority = RarityPriority[rarity] or 1, Part = part
            })
        end
    end
    if PlayerState.StealPriority then
        table.sort(valid, function(a, b) return a.Priority > b.Priority end)
    end
    return valid
end

local isInitialTeleportDone = false

local function ProcessAutoSteal()
    if IsFarming or IsHopping or not PlayerState.AutoSteal then return end
    local targets = GetValidEggTargets()
    if #targets == 0 then
        if isInitialTeleportDone then
            isInitialTeleportDone = false
            DisableVisualLock()
        end
        return
    end

    if not isInitialTeleportDone then
        TeleportToSafeZone()
        task.wait(0.3)
        EnableVisualLock()
        isInitialTeleportDone = true
    end

    local target = targets[1]
    if not target or not target.Part or not target.Prompt or not target.Prompt.Enabled then return end

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return end

    IsFarming = true
    local stolenSuccessfully = false
    local stolenRarity = target.Rarity

    pcall(function()
        DropHeldItems()
        local UNDERGROUND_OFFSET = Vector3.new(0, -3.5, 0)
        local targetCFrame = target.Part.CFrame + UNDERGROUND_OFFSET
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = false end
        end
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
        hrp.CFrame = targetCFrame

        local arrived = false
        local timeout = 0
        repeat
            task.wait(0.05)
            timeout += 0.05
            if not PlayerState.AutoSteal then break end
            if char and char:FindFirstChild("HumanoidRootPart") then
                local dist = (char.HumanoidRootPart.Position - targetCFrame.Position).Magnitude
                if dist <= 12 then arrived = true break
                else
                    char.HumanoidRootPart.AssemblyLinearVelocity = Vector3.zero
                    char.HumanoidRootPart.AssemblyAngularVelocity = Vector3.zero
                    char.HumanoidRootPart.CFrame = targetCFrame
                end
            end
        until timeout >= 1.5

        if arrived and PlayerState.AutoSteal then
            task.wait(0.2)
            if PlayerState.AutoSteal and target.Prompt and target.Prompt.Parent and target.Prompt.Enabled then
                local prompt = target.Prompt
                prompt.HoldDuration = 0
                prompt.RequiresLineOfSight = false
                if prompt.MaxActivationDistance < 15 then prompt.MaxActivationDistance = 15 end
                if fireproximityprompt then fireproximityprompt(prompt)
                else prompt:InputHoldBegin() prompt:InputHoldEnd() end
                task.wait(0.15)
                stolenSuccessfully = true
            end
        end
        TeleportToSafeZone()
    end)

    if stolenSuccessfully and PlayerState.AutoSteal and PlayerState.AutoHopAfterRarity then
        local hasSelected = false
        for _, sel in pairs(PlayerState.HopRarities) do
            if sel == true then hasSelected = true break end
        end
        if hasSelected and PlayerState.HopRarities[stolenRarity] == true then
            DisableVisualLock()
            task.wait(0.5)
            IsFarming = false
            PerformServerHop(1)
            return
        end
    end

    task.wait(0.05)
    IsFarming = false
end

task.spawn(function()
    while task.wait(0.05) do
        if PlayerState.AutoSteal then
            if not IsFarming and not IsHopping then pcall(ProcessAutoSteal) end
        else
            if isInitialTeleportDone then
                isInitialTeleportDone = false
                DisableVisualLock()
            end
        end
    end
end)

-- ===== FLY =====
local function StartFlyEngine()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum then return end
    pcall(function()
        hum.PlatformStand = true
        if not flyBodyVelocity or not flyBodyVelocity.Parent then
            flyBodyVelocity = Instance.new("BodyVelocity")
            flyBodyVelocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
            flyBodyVelocity.Velocity = Vector3.zero
            flyBodyVelocity.Parent = hrp
        end
        if not flyBodyGyro or not flyBodyGyro.Parent then
            flyBodyGyro = Instance.new("BodyGyro")
            flyBodyGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
            flyBodyGyro.P = 9e4
            flyBodyGyro.CFrame = hrp.CFrame
            flyBodyGyro.Parent = hrp
        end
    end)
end

local function StopFlyEngine()
    pcall(function()
        if flyBodyVelocity then flyBodyVelocity:Destroy() flyBodyVelocity = nil end
        if flyBodyGyro then flyBodyGyro:Destroy() flyBodyGyro = nil end
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.PlatformStand = false end
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = true end
            end
        end
    end)
end

-- ===== UI =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BerlimHubUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = TargetGui

local ToggleBtn = Instance.new("ImageButton", ScreenGui)
ToggleBtn.Name = "ToggleImageBtn"
ToggleBtn.Size = UDim2.new(0, 42, 0, 42)
ToggleBtn.Position = UDim2.new(0.02, 0, 0.15, 0)
ToggleBtn.BackgroundTransparency = 1
ToggleBtn.Image = CustomToggleImageAsset
ToggleBtn.Active = true
ToggleBtn.Draggable = true
ToggleBtn.Visible = false
Instance.new("UICorner", ToggleBtn).CornerRadius = UDim.new(0, 8)

local MainWindow = Instance.new("Frame", ScreenGui)
MainWindow.Name = "MainWindow"
MainWindow.Size = UDim2.new(0, 520, 0, 410)
MainWindow.Position = UDim2.new(0.5, -260, 0.5, -205)
MainWindow.BackgroundColor3 = Color3.fromRGB(11, 18, 30)
MainWindow.BorderSizePixel = 0
MainWindow.Active = true
MainWindow.Draggable = true
Instance.new("UICorner", MainWindow).CornerRadius = UDim.new(0, 16)
local WindowStroke = Instance.new("UIStroke", MainWindow)
WindowStroke.Color = Color3.fromRGB(30, 41, 59)
WindowStroke.Thickness = 1

local Header = Instance.new("Frame", MainWindow)
Header.Size = UDim2.new(1, -32, 0, 40)
Header.Position = UDim2.new(0, 16, 0, 12)
Header.BackgroundTransparency = 1

local IconBox = Instance.new("Frame", Header)
IconBox.Size = UDim2.new(0, 28, 0, 28)
IconBox.Position = UDim2.new(0, 0, 0.5, -14)
IconBox.BackgroundColor3 = Color3.fromRGB(37, 99, 235)
Instance.new("UICorner", IconBox).CornerRadius = UDim.new(0, 8)
local IconLabel = Instance.new("TextLabel", IconBox)
IconLabel.Size = UDim2.new(1, 0, 1, 0)
IconLabel.BackgroundTransparency = 1
IconLabel.Text = "🧊"
IconLabel.TextSize = 14

local TitleLabel = Instance.new("TextLabel", Header)
TitleLabel.Size = UDim2.new(1, -80, 1, 0)
TitleLabel.Position = UDim2.new(0, 36, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "BERLIM HUB <font color=\"#3B82F6\">— AUTO STEAL MASTER</font>"
TitleLabel.RichText = true
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 13
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left

local CloseBtn = Instance.new("TextButton", Header)
CloseBtn.Size = UDim2.new(0, 26, 0, 26)
CloseBtn.Position = UDim2.new(1, -26, 0.5, -13)
CloseBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
CloseBtn.Text = "—"
CloseBtn.TextColor3 = Color3.fromRGB(148, 163, 184)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 12
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 6)

local ContentGrid = Instance.new("Frame", MainWindow)
ContentGrid.Size = UDim2.new(1, -32, 1, -68)
ContentGrid.Position = UDim2.new(0, 16, 0, 56)
ContentGrid.BackgroundTransparency = 1

local LeftCol = Instance.new("ScrollingFrame", ContentGrid)
LeftCol.Size = UDim2.new(0.485, 0, 1, 0)
LeftCol.BackgroundTransparency = 1
LeftCol.BorderSizePixel = 0
LeftCol.ScrollBarThickness = 2
LeftCol.ScrollBarImageColor3 = Color3.fromRGB(51, 65, 85)
local LeftLayout = Instance.new("UIListLayout", LeftCol)
LeftLayout.SortOrder = Enum.SortOrder.LayoutOrder
LeftLayout.Padding = UDim.new(0, 10)

local RightCol = Instance.new("ScrollingFrame", ContentGrid)
RightCol.Size = UDim2.new(0.485, 0, 1, 0)
RightCol.Position = UDim2.new(0.515, 0, 0, 0)
RightCol.BackgroundTransparency = 1
RightCol.BorderSizePixel = 0
RightCol.ScrollBarThickness = 2
RightCol.ScrollBarImageColor3 = Color3.fromRGB(51, 65, 85)
local RightLayout = Instance.new("UIListLayout", RightCol)
RightLayout.SortOrder = Enum.SortOrder.LayoutOrder
RightLayout.Padding = UDim.new(0, 10)

local function CreateCardBox(parent, height)
    local box = Instance.new("Frame", parent)
    box.Size = UDim2.new(1, -6, 0, height or 80)
    box.BackgroundColor3 = Color3.fromRGB(17, 25, 39)
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 12)
    local stroke = Instance.new("UIStroke", box)
    stroke.Color = Color3.fromRGB(30, 41, 59)
    stroke.Thickness = 1
    return box
end

local function CreateSwitchToggle(parent, initialState, callback)
    local switchBg = Instance.new("TextButton", parent)
    switchBg.Size = UDim2.new(0, 40, 0, 20)
    switchBg.BackgroundColor3 = initialState and Color3.fromRGB(37, 99, 235) or Color3.fromRGB(51, 65, 85)
    switchBg.Text = ""
    Instance.new("UICorner", switchBg).CornerRadius = UDim.new(1, 0)
    local knob = Instance.new("Frame", switchBg)
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = initialState and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
    knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
    local state = initialState
    local function SetState(newState)
        state = newState
        switchBg.BackgroundColor3 = state and Color3.fromRGB(37, 99, 235) or Color3.fromRGB(51, 65, 85)
        TweenService:Create(knob, TweenInfo.new(0.15), {
            Position = state and UDim2.new(1, -18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8)
        }):Play()
    end
    switchBg.MouseButton1Click:Connect(function()
        SetState(not state)
        if callback then callback(state) end
    end)
    return switchBg, SetState
end

-- ===== FLY MINI =====
local FlyMiniUI = Instance.new("Frame", ScreenGui)
FlyMiniUI.Name = "FlyMiniController"
FlyMiniUI.Size = UDim2.new(0, 210, 0, 65)
FlyMiniUI.Position = UDim2.new(0.05, 0, 0.25, 0)
FlyMiniUI.BackgroundColor3 = Color3.fromRGB(17, 25, 39)
FlyMiniUI.Active = true
FlyMiniUI.Draggable = true
FlyMiniUI.Visible = PlayerState.FlyUIVisible
Instance.new("UICorner", FlyMiniUI).CornerRadius = UDim.new(0, 10)
local MiniStroke = Instance.new("UIStroke", FlyMiniUI)
MiniStroke.Color = Color3.fromRGB(37, 99, 235)
MiniStroke.Thickness = 1.5

local MiniTitle = Instance.new("TextLabel", FlyMiniUI)
MiniTitle.Size = UDim2.new(1, -12, 0, 16)
MiniTitle.Position = UDim2.new(0, 8, 0, 4)
MiniTitle.BackgroundTransparency = 1
MiniTitle.Text = "🕊️ Fly Controller"
MiniTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
MiniTitle.Font = Enum.Font.GothamBold
MiniTitle.TextSize = 9.5
MiniTitle.TextXAlignment = Enum.TextXAlignment.Left

local MiniActiveBtn = Instance.new("TextButton", FlyMiniUI)
MiniActiveBtn.Size = UDim2.new(0, 95, 0, 26)
MiniActiveBtn.Position = UDim2.new(0, 8, 0, 26)
MiniActiveBtn.BackgroundColor3 = PlayerState.IsFlying and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(225, 29, 72)
MiniActiveBtn.Text = PlayerState.IsFlying and "FLYING : ON" or "FLYING : OFF"
MiniActiveBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MiniActiveBtn.Font = Enum.Font.GothamBold
MiniActiveBtn.TextSize = 8.5
Instance.new("UICorner", MiniActiveBtn).CornerRadius = UDim.new(0, 6)

local MiniSpeedBox = Instance.new("TextBox", FlyMiniUI)
MiniSpeedBox.Size = UDim2.new(0, 85, 0, 26)
MiniSpeedBox.Position = UDim2.new(0, 110, 0, 26)
MiniSpeedBox.BackgroundColor3 = Color3.fromRGB(11, 18, 30)
MiniSpeedBox.Text = tostring(PlayerState.FlySpeed)
MiniSpeedBox.TextColor3 = Color3.fromRGB(59, 130, 246)
MiniSpeedBox.Font = Enum.Font.GothamBold
MiniSpeedBox.TextSize = 9.5
Instance.new("UICorner", MiniSpeedBox).CornerRadius = UDim.new(0, 6)
local MiniSpeedStroke = Instance.new("UIStroke", MiniSpeedBox)
MiniSpeedStroke.Color = Color3.fromRGB(30, 41, 59)

local function SyncFlyStateUI()
    Mini
