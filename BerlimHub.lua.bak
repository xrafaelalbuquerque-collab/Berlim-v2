--[[
    BERLIM HUB | Steal An Egg
    Versao: 1.0.0
    Executor-alvo: Delta (Android)

    Loader Raw do proprio arquivo (usado tambem para retomar o Egg Finder apos teleportes):
    https://raw.githubusercontent.com/xrafaelalbuquerque-collab/Berlim-v2/refs/heads/main/BerlimHub.lua

    Funcoes implementadas com as APIs identificadas:
      - Egg ESP: EggState.ReadFieldEggs + AreaEggSlotsClient
      - Auto Steal: EggState.CarryFieldEgg (fallback RemoteFunction AskFieldEggCarry)
      - Auto Plant: EggState.WearEggTool + EggState.PlantEgg + PlotState.ResolvePlot
      - Auto Hatch: EggState.ReadOwnerEggs / IsReadyToHatch / BeginHatch / FinishHatch
      - Auto Equip Best: RemoteFunction RF/Haul/WearBest
      - Egg Finder: consulta servidores publicos e visita cada servidor sequencialmente,
        registra os ovos vistos e retorna ao servidor inicial com a lista JOIN.

    Auto Collect nao e ativado: o nome do RemoteEvent foi localizado, mas seu contrato de
    argumentos ainda nao foi confirmado. O script nao dispara remotes com argumentos chutados.

    Observacao: o Egg Finder nao consegue ler a memoria de outros servidores remotamente.
    Ele entra nos servidores um por um; exige request, queue_on_teleport, writefile/readfile.
]]--

repeat task.wait() until game:IsLoaded()

local RAW_SCRIPT_URL = "https://raw.githubusercontent.com/xrafaelalbuquerque-collab/Berlim-v2/refs/heads/main/BerlimHub.lua"
local VERSION = "1.0.0"
local SCAN_FILE = "BerlimHub_EggFinder.json"
local MAX_SCAN_SERVERS = 20
local SERVER_PAGE_LIMIT = 100
local SERVER_REQUEST_GAP = 1.9
local MAX_STEAL_DISTANCE = 1400
local MAX_EGG_MARKERS = 120

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local PathfindingService = game:GetService("PathfindingService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    warn("[BERLIM HUB] LocalPlayer nao encontrado.")
    return
end

local ENV = (type(getgenv) == "function" and getgenv()) or _G
local INSTANCE_KEY = "__BERLIM_HUB_INSTANCE"

-- Encerra a instancia anterior sem deixar loops/conexoes duplicados.
if type(ENV[INSTANCE_KEY]) == "table" and type(ENV[INSTANCE_KEY].Shutdown) == "function" then
    pcall(ENV[INSTANCE_KEY].Shutdown)
end

local State = {
    Alive = true,
    AutoSteal = false,
    AutoPlant = true,
    AutoHatch = false,
    AutoEquip = false,
    EggESP = false,
    StealThread = nil,
    HatchThread = nil,
    EquipThread = nil,
    ESPThread = nil,
    ActiveMove = false,
    LastStatus = "Iniciando...",
    Stats = {Stolen = 0, Planted = 0, Hatched = 0, Failed = 0},
    Connections = {},
    Markers = {},
    ScanState = nil,
    UI = nil,
}
ENV[INSTANCE_KEY] = State

local Colors = {
    Background = Color3.fromRGB(10, 8, 15),
    Panel = Color3.fromRGB(18, 13, 27),
    Element = Color3.fromRGB(31, 20, 46),
    ElementHover = Color3.fromRGB(48, 27, 70),
    Purple = Color3.fromRGB(153, 66, 255),
    PurpleLight = Color3.fromRGB(203, 160, 255),
    Text = Color3.fromRGB(245, 237, 255),
    Muted = Color3.fromRGB(166, 151, 184),
    Green = Color3.fromRGB(91, 218, 151),
    Red = Color3.fromRGB(245, 91, 112),
}

local function log(message)
    print("[BERLIM HUB] " .. tostring(message))
end

local function errorTrace(err)
    if type(debug) == "table" and type(debug.traceback) == "function" then
        return debug.traceback(tostring(err), 2)
    end
    return tostring(err)
end

local function setStatus(message)
    State.LastStatus = tostring(message)
    if State.UI and State.UI.Status then
        State.UI.Status.Text = State.LastStatus
    end
    log(message)
end

local function safeDisconnect(connection)
    if connection then
        pcall(function() connection:Disconnect() end)
    end
end

local function addConnection(connection)
    table.insert(State.Connections, connection)
    return connection
end

local function findDescendant(parent, name, className)
    if not parent then return nil end
    local direct = parent:FindFirstChild(name)
    if direct and (not className or direct:IsA(className)) then
        return direct
    end
    for _, obj in ipairs(parent:GetDescendants()) do
        if obj.Name == name and (not className or obj:IsA(className)) then
            return obj
        end
    end
    return nil
end

local function findModule(name)
    local directRoots = {
        ReplicatedStorage:FindFirstChild("Client"),
        ReplicatedStorage:FindFirstChild("Shared"),
        ReplicatedStorage:FindFirstChild("Data"),
        ReplicatedStorage,
    }
    for _, root in ipairs(directRoots) do
        local found = root and root:FindFirstChild(name)
        if found and found:IsA("ModuleScript") then
            return found
        end
    end
    return findDescendant(ReplicatedStorage, name, "ModuleScript")
end

local function requireModule(moduleScript)
    if not moduleScript or not moduleScript:IsA("ModuleScript") then
        return nil, "ModuleScript ausente"
    end
    local identityChanged = false
    if type(setthreadidentity) == "function" then
        identityChanged = pcall(setthreadidentity, 2)
    end
    local ok, result = pcall(require, moduleScript)
    if type(setthreadidentity) == "function" then
        pcall(setthreadidentity, 8)
    end
    if not ok then
        return nil, tostring(result)
    end
    return result
end

local ClientFolder = ReplicatedStorage:FindFirstChild("Client")
local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
local DataFolder = ReplicatedStorage:FindFirstChild("Data")

local EggStateModule = findModule("EggState")
local PlotStateModule = findModule("PlotState")
local AssetsModule = findModule("Assets")
local SlotIdentityModule = findModule("AreaEggSlotIdentity")

local EggState, EggStateError = requireModule(EggStateModule)
local PlotState = requireModule(PlotStateModule)
local AssetsData = requireModule(AssetsModule)
local SlotIdentity = requireModule(SlotIdentityModule)

local function findRemote(name, wantedClass)
    local found = findDescendant(ReplicatedStorage, name)
    if found and (not wantedClass or found:IsA(wantedClass)) then
        return found
    end
    return nil
end

local AskFieldEggCarry = findRemote("RF/EggWorld/AskFieldEggCarry", "RemoteFunction")
local WearBestRemote = findRemote("RF/Haul/WearBest", "RemoteFunction")
local AskCollectPickupRemote = findRemote("RE/SammyEvent/AskCollectPickup", "RemoteEvent")
local FetchPickupsRemote = findRemote("RF/SammyEvent/FetchPickups", "RemoteFunction")

local function hasFunction(tbl, key)
    return type(tbl) == "table" and type(tbl[key]) == "function"
end

local CanReadEggs = hasFunction(EggState, "ReadFieldEggs")
local CanCarryFieldEgg = CanReadEggs and (hasFunction(EggState, "CarryFieldEgg") or AskFieldEggCarry ~= nil)
local CanPlant = hasFunction(EggState, "PlantEgg")
    and hasFunction(EggState, "WearEggTool")
    and type(PlotState) == "table"
    and hasFunction(PlotState, "ResolvePlot")
local CanSteal = CanCarryFieldEgg and CanPlant
local CanHatch = hasFunction(EggState, "ReadOwnerEggs")
    and hasFunction(EggState, "IsReadyToHatch")
    and hasFunction(EggState, "BeginHatch")
    and hasFunction(EggState, "FinishHatch")
local CanEquip = WearBestRemote ~= nil

local function getCharacter()
    return LocalPlayer.Character
end

local function getRoot()
    local character = getCharacter()
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local character = getCharacter()
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function getAssetsEntry(category)
    if not (type(AssetsData) == "table" and type(AssetsData.Directory) == "table") then
        return nil
    end
    return AssetsData.Directory[category]
end

local function getEggInfo(category)
    local entry = getAssetsEntry(category)
    if not entry then
        return {Rarity = "?", Rank = 0, Earning = 0}
    end
    local rarity = entry.Rarity
    local rarityName = "?"
    local rank = 0
    if type(rarity) == "table" then
        rarityName = tostring(rarity.DisplayName or rarity._id or "?")
        rank = tonumber(rarity.Rank or rarity.RarityNumber) or 0
    end
    return {
        Rarity = rarityName,
        Rank = rank,
        Earning = tonumber(entry.EarningRate) or 0,
    }
end

local function readFieldEggs()
    if not CanReadEggs then
        return nil, "EggState.ReadFieldEggs indisponivel"
    end
    local ok, result = pcall(EggState.ReadFieldEggs)
    if not ok then
        return nil, tostring(result)
    end
    if type(result) == "table" and type(result.Records) == "table" then
        return result.Records
    end
    return nil, "Formato de ReadFieldEggs inesperado"
end

local function readOwnedEggs()
    if not hasFunction(EggState, "ReadOwnerEggs") then
        return {}
    end
    local ok, result = pcall(EggState.ReadOwnerEggs, LocalPlayer.UserId)
    if ok and type(result) == "table" then
        return result
    end
    return {}
end

local function isCarrying()
    if not hasFunction(EggState, "ReadCarryState") then
        return false
    end
    local ok, result = pcall(EggState.ReadCarryState)
    return ok and type(result) == "table" and result.IsCarrying == true
end

local function getFieldFolder()
    return workspace:FindFirstChild("AreaEggSlotsClient")
end

local function getEggModel(uid)
    local folder = getFieldFolder()
    if not folder then return nil end
    return folder:FindFirstChild(tostring(uid))
end

local function getEggPosition(record)
    local model = record and record.Uid and getEggModel(record.Uid)
    if model then
        local hitbox = model:FindFirstChild("Hitbox", true)
        if hitbox and hitbox:IsA("BasePart") then
            return hitbox.Position, model, hitbox
        end
        if model:IsA("BasePart") then
            return model.Position, model, model
        end
        if model:IsA("Model") then
            local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
            if part then
                return part.Position, model, part
            end
            local ok, pivot = pcall(function() return model:GetPivot() end)
            if ok then return pivot.Position, model, nil end
        end
    end
    if record and typeof(record.BoundsCFrame) == "CFrame" then
        return record.BoundsCFrame.Position, model, nil
    end
    return nil, model, nil
end

local function resolveSlotKey(record)
    if not (type(SlotIdentity) == "table" and record and record.Uid and record.NestId) then
        return nil
    end
    if not (hasFunction(SlotIdentity, "LooksLikeFirstAreaUid") and hasFunction(SlotIdentity, "SlotKey")) then
        return nil
    end
    local okFirst, isFirst = pcall(SlotIdentity.LooksLikeFirstAreaUid, record.Uid)
    if not okFirst or not isFirst then return nil end
    local okKey, key = pcall(SlotIdentity.SlotKey, record.AreaId, record.NestId)
    if okKey then return key end
    return nil
end

local function shortNumber(value)
    local number = tonumber(value) or 0
    local units = {{1e12, "T"}, {1e9, "B"}, {1e6, "M"}, {1e3, "K"}}
    for _, unit in ipairs(units) do
        if math.abs(number) >= unit[1] then
            return ("%.2f%s"):format(number / unit[1], unit[2]):gsub("%.?0+([A-Za-z]+)$", "%1")
        end
    end
    return tostring(math.floor(number))
end

--==============================================================
-- UI
--==============================================================

local function getGuiParent()
    if type(gethui) == "function" then
        local ok, result = pcall(gethui)
        if ok and result then return result end
    end
    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui")
    if playerGui then return playerGui end
    local ok, coreGui = pcall(function() return CoreGui end)
    if ok and coreGui then return coreGui end
    error("Nenhum container de interface disponivel")
end
local GuiParent = getGuiParent()
pcall(function()
    local previous = GuiParent:FindFirstChild("BerlimHub")
    if previous then previous:Destroy() end
end)

local function create(className, parent, properties)
    local object = Instance.new(className)
    if properties then
        for key, value in pairs(properties) do
            pcall(function() object[key] = value end)
        end
    end
    object.Parent = parent
    return object
end

local function addCorner(object, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius or 8)
    corner.Parent = object
    return corner
end

local function addStroke(object, color, thickness)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color or Colors.Purple
    stroke.Thickness = thickness or 1
    stroke.Parent = object
    return stroke
end

local ScreenGui = create("ScreenGui", GuiParent, {
    Name = "BerlimHub",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 999999,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
State.UI = {Screen = ScreenGui}

local camera = workspace.CurrentCamera
local viewport = camera and camera.ViewportSize or Vector2.new(360, 800)
local panelWidth = math.clamp(viewport.X - 22, 320, 390)
local panelHeight = math.clamp(viewport.Y - 100, 420, 540)

local Main = create("Frame", ScreenGui, {
    Name = "Main",
    Size = UDim2.fromOffset(panelWidth, panelHeight),
    Position = UDim2.new(0.5, -panelWidth / 2, 0.5, -panelHeight / 2),
    BackgroundColor3 = Colors.Background,
    BorderSizePixel = 0,
    Visible = false,
    ClipsDescendants = true,
})
addCorner(Main, 14)
addStroke(Main, Colors.Purple, 1.5)
State.UI.Main = Main

local TopBar = create("Frame", Main, {
    Name = "TopBar",
    Size = UDim2.new(1, 0, 0, 48),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
})

local Title = create("TextLabel", TopBar, {
    Size = UDim2.new(1, -65, 1, 0),
    Position = UDim2.fromOffset(15, 0),
    BackgroundTransparency = 1,
    Text = "BERLIM HUB",
    TextColor3 = Colors.PurpleLight,
    Font = Enum.Font.GothamBlack,
    TextSize = 18,
    TextXAlignment = Enum.TextXAlignment.Left,
})

local VersionLabel = create("TextLabel", TopBar, {
    Size = UDim2.fromOffset(55, 20),
    Position = UDim2.new(1, -100, 0, 14),
    BackgroundTransparency = 1,
    Text = "v" .. VERSION,
    TextColor3 = Colors.Muted,
    Font = Enum.Font.Gotham,
    TextSize = 10,
})

local CloseButton = create("TextButton", TopBar, {
    Size = UDim2.fromOffset(34, 30),
    Position = UDim2.new(1, -40, 0, 9),
    BackgroundColor3 = Colors.Element,
    Text = "×",
    TextColor3 = Colors.PurpleLight,
    Font = Enum.Font.GothamBold,
    TextSize = 22,
    AutoButtonColor = true,
})
addCorner(CloseButton, 8)
CloseButton.Activated:Connect(function()
    Main.Visible = false
end)

local TabBar = create("Frame", Main, {
    Name = "TabBar",
    Size = UDim2.new(1, -16, 0, 38),
    Position = UDim2.fromOffset(8, 52),
    BackgroundTransparency = 1,
})
local TabLayout = create("UIListLayout", TabBar, {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

local Status = create("TextLabel", Main, {
    Name = "Status",
    Size = UDim2.new(1, -20, 0, 24),
    Position = UDim2.new(0, 10, 1, -28),
    BackgroundTransparency = 1,
    Text = "Conectando aos modulos do jogo...",
    TextColor3 = Colors.Muted,
    Font = Enum.Font.Gotham,
    TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
})
State.UI.Status = Status

local PagesHolder = create("Frame", Main, {
    Name = "Pages",
    Size = UDim2.new(1, -16, 1, -126),
    Position = UDim2.fromOffset(8, 94),
    BackgroundTransparency = 1,
})

local Pages = {}
local ActiveTab = nil

local function addPage(name)
    local page = create("ScrollingFrame", PagesHolder, {
        Name = name,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Colors.Purple,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    })
    create("UIPadding", page, {
        PaddingTop = UDim.new(0, 5),
        PaddingBottom = UDim.new(0, 10),
        PaddingLeft = UDim.new(0, 2),
        PaddingRight = UDim.new(0, 5),
    })
    create("UIListLayout", page, {
        Padding = UDim.new(0, 7),
        SortOrder = Enum.SortOrder.LayoutOrder,
    })
    Pages[name] = page
    return page
end

local function selectTab(name)
    ActiveTab = name
    for pageName, page in pairs(Pages) do
        page.Visible = pageName == name
    end
    for _, child in ipairs(TabBar:GetChildren()) do
        if child:IsA("TextButton") then
            local selected = child.Name == name .. "Tab"
            child.BackgroundColor3 = selected and Colors.Purple or Colors.Element
            child.TextColor3 = selected and Color3.new(1, 1, 1) or Colors.Muted
        end
    end
end

local function addTab(name, label)
    local button = create("TextButton", TabBar, {
        Name = name .. "Tab",
        Size = UDim2.new(0.25, -5, 1, 0),
        BackgroundColor3 = Colors.Element,
        Text = label,
        TextColor3 = Colors.Muted,
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        AutoButtonColor = true,
    })
    addCorner(button, 7)
    button.Activated:Connect(function() selectTab(name) end)
end

local HomePage = addPage("Home")
local FarmPage = addPage("Farm")
local ESPPage = addPage("ESP")
local FinderPage = addPage("Finder")

addTab("Home", "INICIO")
addTab("Farm", "FARM")
addTab("ESP", "EGG ESP")
addTab("Finder", "FINDER")
selectTab("Home")

local function addSection(parent, text)
    return create("TextLabel", parent, {
        Size = UDim2.new(1, -4, 0, 23),
        BackgroundTransparency = 1,
        Text = string.upper(text),
        TextColor3 = Colors.PurpleLight,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
end

local function addInfo(parent, text, height)
    local label = create("TextLabel", parent, {
        Size = UDim2.new(1, -4, 0, height or 40),
        BackgroundColor3 = Colors.Panel,
        Text = text,
        TextColor3 = Colors.Muted,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    })
    addCorner(label, 7)
    create("UIPadding", label, {
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 8),
    })
    return label
end

local function addButton(parent, text, callback, color)
    local button = create("TextButton", parent, {
        Size = UDim2.new(1, -4, 0, 38),
        BackgroundColor3 = color or Colors.Element,
        Text = text,
        TextColor3 = Colors.Text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        AutoButtonColor = true,
    })
    addCorner(button, 8)
    addStroke(button, Colors.Purple, 0.7)
    button.Activated:Connect(function()
        if callback then
            local ok, err = pcall(callback)
            if not ok then
                setStatus("Erro: " .. tostring(err))
            end
        end
    end)
    return button
end

local function addToggle(parent, text, defaultValue, callback, description)
    local frame = create("Frame", parent, {
        Size = UDim2.new(1, -4, 0, description and 54 or 44),
        BackgroundColor3 = Colors.Element,
        BorderSizePixel = 0,
    })
    addCorner(frame, 8)

    local label = create("TextLabel", frame, {
        Size = UDim2.new(1, -75, 0, description and 25 or 44),
        Position = UDim2.fromOffset(10, description and 4 or 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = Colors.Text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = description and Enum.TextYAlignment.Bottom or Enum.TextYAlignment.Center,
    })

    if description then
        create("TextLabel", frame, {
            Size = UDim2.new(1, -76, 0, 20),
            Position = UDim2.fromOffset(10, 29),
            BackgroundTransparency = 1,
            Text = description,
            TextColor3 = Colors.Muted,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
    end

    local switch = create("TextButton", frame, {
        Size = UDim2.fromOffset(43, 23),
        Position = UDim2.new(1, -54, 0.5, -11),
        BackgroundColor3 = defaultValue and Colors.Purple or Color3.fromRGB(61, 52, 70),
        Text = "",
        AutoButtonColor = false,
    })
    addCorner(switch, 20)

    local knob = create("Frame", switch, {
        Size = UDim2.fromOffset(17, 17),
        Position = defaultValue and UDim2.new(1, -20, 0.5, -8) or UDim2.fromOffset(3, 3),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
    })
    addCorner(knob, 20)

    local enabled = defaultValue == true
    local function setValue(value, fireCallback)
        enabled = value == true
        switch.BackgroundColor3 = enabled and Colors.Purple or Color3.fromRGB(61, 52, 70)
        TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Position = enabled and UDim2.new(1, -20, 0.5, -8) or UDim2.fromOffset(3, 3),
        }):Play()
        if fireCallback and callback then callback(enabled) end
    end

    switch.Activated:Connect(function()
        setValue(not enabled, true)
    end)
    return {
        Get = function() return enabled end,
        Set = function(value) setValue(value, false) end,
        Frame = frame,
    }
end

-- Bola flutuante roxa (placeholder visual, substituivel por imagem no futuro).
local Orb = create("TextButton", ScreenGui, {
    Name = "BerlimOrb",
    Size = UDim2.fromOffset(56, 56),
    Position = UDim2.new(1, -76, 0.58, 0),
    BackgroundColor3 = Colors.Purple,
    Text = "B",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBlack,
    TextSize = 25,
    AutoButtonColor = false,
})
addCorner(Orb, 40)
local OrbStroke = addStroke(Orb, Colors.PurpleLight, 2)
State.UI.Orb = Orb

local function makeDraggable(object, onClick)
    local dragging = false
    local moved = false
    local startInputPosition
    local startObjectPosition
    local activeInput

    object.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            startInputPosition = input.Position
            startObjectPosition = object.Position
            activeInput = input
        end
    end)

    object.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            activeInput = input
        end
    end)

    addConnection(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input == activeInput or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - startInputPosition
            if delta.Magnitude > 5 then moved = true end
            object.Position = UDim2.new(
                startObjectPosition.X.Scale,
                startObjectPosition.X.Offset + delta.X,
                startObjectPosition.Y.Scale,
                startObjectPosition.Y.Offset + delta.Y
            )
        end
    end))

    addConnection(UserInputService.InputEnded:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            if not moved and onClick then onClick() end
        end
    end))
end

local function togglePanel()
    Main.Visible = not Main.Visible
    if Main.Visible then
        Main.BackgroundTransparency = 1
        TweenService:Create(Main, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0,
        }):Play()
    end
end
makeDraggable(Orb, togglePanel)

-- Arrastar painel pela barra superior.
local panelDragging = false
local panelDragStart
local panelStartPosition
TopBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        panelDragging = true
        panelDragStart = input.Position
        panelStartPosition = Main.Position
    end
end)
addConnection(UserInputService.InputChanged:Connect(function(input)
    if panelDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - panelDragStart
        Main.Position = UDim2.new(
            panelStartPosition.X.Scale,
            panelStartPosition.X.Offset + delta.X,
            panelStartPosition.Y.Scale,
            panelStartPosition.Y.Offset + delta.Y
        )
    end
end))
addConnection(UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        panelDragging = false
    end
end))

--==============================================================
-- Egg ESP
--==============================================================

local function removeMarker(uid)
    local marker = State.Markers[uid]
    if marker then
        if marker.Gui then pcall(function() marker.Gui:Destroy() end) end
        if marker.Anchor then pcall(function() marker.Anchor:Destroy() end) end
        State.Markers[uid] = nil
    end
end

local function clearMarkers()
    for uid in pairs(State.Markers) do
        removeMarker(uid)
    end
end

local function createMarker(record)
    local uid = tostring(record.Uid)
    local position, model, part = getEggPosition(record)
    if not position then return false end

    local adornee = part
    local anchor = nil
    if not adornee then
        anchor = Instance.new("Part")
        anchor.Name = "BerlimEggMarkerAnchor"
        anchor.Size = Vector3.new(0.15, 0.15, 0.15)
        anchor.Transparency = 1
        anchor.Anchored = true
        anchor.CanCollide = false
        anchor.CanTouch = false
        anchor.CanQuery = false
        anchor.CFrame = CFrame.new(position)
        anchor.Parent = workspace
        adornee = anchor
    end

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "BerlimEggESP"
    billboard.Adornee = adornee
    billboard.Size = UDim2.fromOffset(175, 45)
    billboard.StudsOffset = Vector3.new(0, 2.8, 0)
    billboard.AlwaysOnTop = true
    billboard.MaxDistance = 450
    billboard.Parent = ScreenGui

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundColor3 = Colors.Panel
    label.BackgroundTransparency = 0.08
    label.TextColor3 = Colors.PurpleLight
    label.TextStrokeTransparency = 0.75
    label.TextSize = 11
    label.Font = Enum.Font.GothamBold
    label.TextWrapped = true
    label.Parent = billboard
    addCorner(label, 6)
    addStroke(label, Colors.Purple, 1)

    local info = getEggInfo(record.AssetCategory)
    label.Text = string.format("%s\n%s  |  $%s/s", tostring(record.AssetCategory or "Egg"), info.Rarity, shortNumber(info.Earning))

    State.Markers[uid] = {Gui = billboard, Anchor = anchor, Label = label, Model = model}
    return true
end

local function updateMarker(record)
    local uid = tostring(record.Uid)
    local marker = State.Markers[uid]
    if not marker then
        createMarker(record)
        return
    end

    local position, model, part = getEggPosition(record)
    if marker.Anchor and position then
        marker.Anchor.CFrame = CFrame.new(position)
    elseif part and marker.Gui.Adornee ~= part then
        marker.Gui.Adornee = part
    end

    local info = getEggInfo(record.AssetCategory)
    marker.Label.Text = string.format("%s\n%s  |  $%s/s", tostring(record.AssetCategory or "Egg"), info.Rarity, shortNumber(info.Earning))
end

local function startESP()
    if State.ESPThread or not CanReadEggs then return end
    State.EggESP = true
    State.ESPThread = task.spawn(function()
        while State.Alive and State.EggESP do
            local records, readError = readFieldEggs()
            if records then
                local seen = {}
                local created = 0
                for _, record in ipairs(records) do
                    if type(record) == "table" and record.Uid and record.State == "Slot" then
                        local uid = tostring(record.Uid)
                        seen[uid] = true
                        if State.Markers[uid] then
                            updateMarker(record)
                        elseif created < MAX_EGG_MARKERS then
                            if createMarker(record) then created = created + 1 end
                        end
                    end
                end
                for uid in pairs(State.Markers) do
                    if not seen[uid] then removeMarker(uid) end
                end
            else
                setStatus("EGG ESP: " .. tostring(readError))
            end
            task.wait(1)
        end
        State.ESPThread = nil
    end)
end

local function stopESP()
    State.EggESP = false
    clearMarkers()
end

--==============================================================
-- Movement / Auto Steal / Auto Plant
--==============================================================

local function waitForMove(humanoid, root, destination, timeout, stillEnabled)
    local reached = false
    local finished = false
    local connection = humanoid.MoveToFinished:Connect(function(success)
        reached = success
        finished = true
    end)

    humanoid:MoveTo(destination)
    local started = os.clock()
    while State.Alive and (not stillEnabled or stillEnabled()) and not finished do
        if not root.Parent then break end
        if (root.Position - destination).Magnitude <= 4 then
            reached = true
            break
        end
        if os.clock() - started >= (timeout or 8) then break end
        task.wait(0.1)
    end
    safeDisconnect(connection)
    return reached or (root.Parent and (root.Position - destination).Magnitude <= 5)
end

local function walkTo(destination, timeout, stillEnabled)
    local humanoid = getHumanoid()
    local root = getRoot()
    if not humanoid or not root or humanoid.Health <= 0 then
        return false, "personagem indisponivel"
    end
    if (root.Position - destination).Magnitude <= 7 then
        return true
    end

    State.ActiveMove = true
    local started = os.clock()
    local maxTime = timeout or 80
    local path = PathfindingService:CreatePath({
        AgentRadius = 2,
        AgentHeight = 5,
        AgentCanJump = true,
        WaypointSpacing = 7,
    })

    local computed = pcall(function()
        path:ComputeAsync(root.Position, destination)
    end)

    local waypoints = nil
    if computed and path.Status == Enum.PathStatus.Success then
        waypoints = path:GetWaypoints()
    end

    if waypoints and #waypoints > 0 then
        for _, waypoint in ipairs(waypoints) do
            if not State.Alive or (stillEnabled and not stillEnabled()) then
                State.ActiveMove = false
                humanoid:MoveTo(root.Position)
                return false, "cancelado"
            end
            root = getRoot()
            humanoid = getHumanoid()
            if not root or not humanoid then
                State.ActiveMove = false
                return false, "personagem mudou"
            end
            if waypoint.Action == Enum.PathWaypointAction.Jump then
                humanoid.Jump = true
            end
            local remaining = maxTime - (os.clock() - started)
            if remaining <= 0 then break end
            local ok = waitForMove(humanoid, root, waypoint.Position, math.min(remaining, 8), stillEnabled)
            if not ok and (root.Position - destination).Magnitude > 10 then
                State.ActiveMove = false
                return false, "caminho interrompido"
            end
        end
    else
        -- Sem caminho calculavel: tenta movimento normal, sem teleportar o personagem.
        local remaining = maxTime - (os.clock() - started)
        if remaining > 0 then
            waitForMove(humanoid, root, destination, math.min(remaining, 18), stillEnabled)
        end
    end

    State.ActiveMove = false
    root = getRoot()
    if root and (root.Position - destination).Magnitude <= 12 then
        return true
    end
    return false, "nao foi possivel chegar ao alvo"
end

local function chooseBestFieldEgg()
    local records = readFieldEggs()
    if not records then return nil end
    local root = getRoot()
    local origin = root and root.Position or Vector3.zero
    local best = nil
    local bestScore = -math.huge

    for _, record in ipairs(records) do
        if type(record) == "table" and record.State == "Slot" and type(record.Uid) == "string" then
            local position = getEggPosition(record)
            if position then
                local distance = (position - origin).Magnitude
                if distance <= MAX_STEAL_DISTANCE then
                    local info = getEggInfo(record.AssetCategory)
                    local score = (info.Rank * 1000000) + info.Earning - distance
                    if score > bestScore then
                        bestScore = score
                        best = {
                            Uid = record.Uid,
                            Category = record.AssetCategory,
                            Area = record.AreaId,
                            Position = position,
                            Distance = distance,
                            Info = info,
                            Record = record,
                        }
                    end
                end
            end
        end
    end
    return best
end

local function carryEgg(target)
    local currentRecords = readFieldEggs()
    if not currentRecords then return false, "nao foi possivel atualizar os ovos" end

    local currentRecord = nil
    for _, record in ipairs(currentRecords) do
        if tostring(record.Uid) == tostring(target.Uid) then
            currentRecord = record
            break
        end
    end

    if not currentRecord or currentRecord.State ~= "Slot" then
        return false, "ovo ja foi coletado"
    end

    local slotKey = resolveSlotKey(currentRecord)
    local lastReason = "coleta recusada"

    -- Aproximacao final e pequena pausa para sincronizar a posicao com o servidor.
    for attempt = 1, 4 do
        local root = getRoot()
        if not root then return false, "personagem indisponivel" end
        if (root.Position - target.Position).Magnitude > 8 then
            local arrived = walkTo(target.Position, 18, function()
                return State.Alive and State.AutoSteal
            end)
            if not arrived then
                lastReason = "nao foi possivel aproximar do ovo"
            end
        end
        task.wait(0.2)

        if hasFunction(EggState, "CarryFieldEgg") then
            local ok, result, reason = pcall(EggState.CarryFieldEgg, currentRecord.Uid, slotKey)
            if ok and result == true then return true end
            lastReason = tostring(reason or result or "CarryFieldEgg recusou")
        elseif AskFieldEggCarry then
            local ok, result = pcall(function()
                return AskFieldEggCarry:InvokeServer({Uid = currentRecord.Uid})
            end)
            if ok and (result == true or result == "Success") then return true end
            lastReason = tostring(result or "AskFieldEggCarry recusou")
        else
            return false, "metodo de coleta indisponivel"
        end

        local lowered = string.lower(lastReason)
        if not lowered:find("closer", 1, true) and not lowered:find("area", 1, true) then
            break
        end
        task.wait(0.35)
    end

    return false, lastReason
end

local function getCarriedUid()
    local records = readFieldEggs()
    if records then
        for _, record in ipairs(records) do
            if record.State == "Carried" and tostring(record.CarrierUserId) == tostring(LocalPlayer.UserId) then
                return record.Uid
            end
        end
    end

    local character = getCharacter()
    if character then
        for _, child in ipairs(character:GetDescendants()) do
            if type(child.Name) == "string" and child.Name:find("^FirstAreaEgg_") then
                return child.Name
            end
        end
    end
    return nil
end

local function getMyPlot()
    if not (type(PlotState) == "table" and hasFunction(PlotState, "ResolvePlot")) then
        return nil
    end
    local ok, plot = pcall(PlotState.ResolvePlot)
    if ok and type(plot) == "table" then return plot end
    return nil
end

local function findPlantCells()
    local plot = getMyPlot()
    if not plot or not plot.PetArea or not plot.CenterPoint then
        return {}, "lote nao encontrado"
    end

    local petArea = plot.PetArea
    local center = plot.CenterPoint
    local occupied = {}

    for _, record in pairs(readOwnedEggs()) do
        local localCFrame = record and record.Placement and record.Placement.LocalCFrame
        if typeof(localCFrame) == "CFrame" then
            local ok, worldPosition = pcall(function()
                return (center.CFrame * localCFrame).Position
            end)
            if ok then table.insert(occupied, worldPosition) end
        end
    end

    local root = getRoot()
    local origin = root and root.Position or petArea.Position
    local halfX = math.max(0, petArea.Size.X / 2 - 2)
    local halfZ = math.max(0, petArea.Size.Z / 2 - 2)
    local cells = {}

    for x = -halfX, halfX, 4.2 do
        for z = -halfZ, halfZ, 4.2 do
            local worldPosition = petArea.CFrame:PointToWorldSpace(Vector3.new(x, petArea.Size.Y / 2 + 0.35, z))
            local free = true
            for _, usedPosition in ipairs(occupied) do
                if (Vector3.new(worldPosition.X, 0, worldPosition.Z) - Vector3.new(usedPosition.X, 0, usedPosition.Z)).Magnitude < 3.5 then
                    free = false
                    break
                end
            end
            if free then
                local localCFrame = center.CFrame:ToObjectSpace(CFrame.new(worldPosition))
                table.insert(cells, {
                    LocalCFrame = localCFrame,
                    WorldPosition = worldPosition,
                    Distance = (worldPosition - origin).Magnitude,
                })
            end
        end
    end

    table.sort(cells, function(a, b) return a.Distance < b.Distance end)
    return cells
end

local function plantCarriedEgg()
    if not isCarrying() then return false, "nenhum ovo sendo carregado" end
    local uid = getCarriedUid()
    if not uid then return false, "UID do ovo carregado nao identificado" end

    local plot = getMyPlot()
    if not plot or not plot.CenterPoint then
        return false, "lote nao encontrado"
    end

    setStatus("Levando ovo para o lote...")
    local reached = walkTo(plot.CenterPoint.Position + Vector3.new(0, 2, 0), 70, function()
        return State.Alive and State.AutoSteal and State.AutoPlant
    end)
    if not reached then return false, "nao chegou ao lote" end

    local cells, cellError = findPlantCells()
    if #cells == 0 then
        return false, cellError or "lote sem espaco"
    end

    local okWear, wearResult = pcall(EggState.WearEggTool, uid)
    if not okWear or wearResult == false then
        return false, "WearEggTool falhou: " .. tostring(wearResult)
    end
    task.wait(0.3)
    State.PlantRejections = State.PlantRejections or 0

    for index = 1, math.min(#cells, 24) do
        if not State.Alive or not State.AutoSteal or not State.AutoPlant then
            return false, "plantio pausado"
        end
        local okPlant, planted, reason = pcall(EggState.PlantEgg, uid, cells[index].LocalCFrame, State.PlantRejections or 0)
        if okPlant and planted == true then
            State.Stats.Planted = State.Stats.Planted + 1
            State.PlantRejections = 0
            return true
        end
        State.PlantRejections = (State.PlantRejections or 0) + 1
        task.wait(0.12)
    end
    return false, "servidor recusou as posicoes de plantio"
end

local function runAutoSteal()
    if not CanSteal then
        setStatus("Auto Steal indisponivel: coleta ou plantio nao confirmado.")
        return
    end
    if State.StealThread then return end

    State.AutoSteal = true
    State.StealThread = task.spawn(function()
        while State.Alive and State.AutoSteal do
            local ok, err = xpcall(function()
                if isCarrying() then
                    if State.AutoPlant then
                        local planted, plantError = plantCarriedEgg()
                        if planted then
                            setStatus("Ovo plantado com sucesso.")
                        else
                            setStatus("Aguardando plantio: " .. tostring(plantError))
                            task.wait(1)
                        end
                    else
                        setStatus("Ovo carregado; Auto Plant esta desligado.")
                        task.wait(0.8)
                    end
                    return
                end

                local target = chooseBestFieldEgg()
                if not target then
                    setStatus("Procurando ovos disponiveis na area...")
                    task.wait(1.2)
                    return
                end

                setStatus(string.format("Indo buscar %s (%s)", tostring(target.Category), target.Info.Rarity))
                local arrived, movementError = walkTo(target.Position, 90, function()
                    return State.Alive and State.AutoSteal
                end)
                if not arrived then
                    State.Stats.Failed = State.Stats.Failed + 1
                    setStatus("Movimento falhou: " .. tostring(movementError))
                    task.wait(1)
                    return
                end

                local root = getRoot()
                if not root or (root.Position - target.Position).Magnitude > 12 then
                    State.Stats.Failed = State.Stats.Failed + 1
                    setStatus("Chegue mais perto do ovo para coletar.")
                    task.wait(0.8)
                    return
                end

                local carried, carryError = carryEgg(target)
                if carried then
                    State.Stats.Stolen = State.Stats.Stolen + 1
                    setStatus("Ovo carregado: " .. tostring(target.Category))
                else
                    State.Stats.Failed = State.Stats.Failed + 1
                    setStatus("Coleta recusada: " .. tostring(carryError))
                    task.wait(1)
                end
            end, errorTrace)

            if not ok then
                State.Stats.Failed = State.Stats.Failed + 1
                setStatus("Erro Auto Steal: " .. tostring(err):sub(1, 110))
                task.wait(1)
            end
            task.wait(0.25)
        end
        State.StealThread = nil
        State.ActiveMove = false
        setStatus("Auto Steal desligado.")
    end)
end

local function stopAutoSteal()
    State.AutoSteal = false
    local humanoid = getHumanoid()
    local root = getRoot()
    if humanoid and root then
        pcall(function() humanoid:MoveTo(root.Position) end)
    end
    setStatus("Auto Steal desligado.")
end

--==============================================================
-- Auto Hatch / Equip Best
--==============================================================

local function hatchEgg(uid, record)
    if not CanHatch then return false, "API de hatch indisponivel" end

    local plot = getMyPlot()
    local localCFrame = record and record.Placement and record.Placement.LocalCFrame
    if plot and plot.CenterPoint and typeof(localCFrame) == "CFrame" then
        local okPosition, worldPosition = pcall(function()
            return (plot.CenterPoint.CFrame * localCFrame).Position
        end)
        if okPosition and worldPosition then
            local reached = walkTo(worldPosition, 40, function()
                return State.Alive and State.AutoHatch
            end)
            if not reached then return false, "nao chegou ao ovo para chocar" end
        end
    end

    local okBegin, started, beginReason = pcall(EggState.BeginHatch, uid)
    if not okBegin or started ~= true then
        return false, tostring(beginReason or started or "BeginHatch recusou")
    end

    local startedAt = os.clock()
    while State.Alive and State.AutoHatch and (os.clock() - startedAt) < 10 do
        task.wait(0.25)
        local okFinish, finished, finishReason = pcall(EggState.FinishHatch, uid)
        if okFinish and finished == true then
            State.Stats.Hatched = State.Stats.Hatched + 1
            return true
        end
        if finishReason then
            State.LastHatchError = tostring(finishReason)
        end
    end
    return false, "tempo esgotado ou Auto Hatch pausado"
end

local function runAutoHatch()
    if not CanHatch then
        setStatus("Auto Hatch indisponivel: metodos do EggState ausentes.")
        return
    end
    if State.HatchThread then return end
    State.AutoHatch = true
    State.HatchThread = task.spawn(function()
        while State.Alive and State.AutoHatch do
            local owned = readOwnedEggs()
            local targetUid = nil
            local targetRecord = nil
            local targetRank = -1
            for uid, record in pairs(owned) do
                if type(record) == "table" and record.Placement ~= nil then
                    local okReady, ready = pcall(EggState.IsReadyToHatch, uid)
                    if okReady and ready == true then
                        local info = getEggInfo(record.AssetCategory)
                        if info.Rank > targetRank then
                            targetRank = info.Rank
                            targetUid = uid
                            targetRecord = record
                        end
                    end
                end
            end

            if targetUid then
                setStatus("Chocando ovo pronto...")
                local ok, result = hatchEgg(targetUid, targetRecord)
                if ok then
                    setStatus("Ovo chocado.")
                else
                    setStatus("Hatch: " .. tostring(result))
                    task.wait(1)
                end
            else
                task.wait(1)
            end
            task.wait(0.3)
        end
        State.HatchThread = nil
    end)
end

local function stopAutoHatch()
    State.AutoHatch = false
    setStatus("Auto Hatch desligado.")
end

local function runAutoEquip()
    if not CanEquip then
        setStatus("Auto Equip indisponivel: RF/Haul/WearBest nao encontrado.")
        return
    end
    if State.EquipThread then return end
    State.AutoEquip = true
    State.EquipThread = task.spawn(function()
        while State.Alive and State.AutoEquip do
            local ok, result = pcall(function()
                return WearBestRemote:InvokeServer()
            end)
            if ok and result == true then
                setStatus("Melhores pets/equipamentos equipados.")
            elseif not ok then
                setStatus("WearBest: " .. tostring(result):sub(1, 100))
            end
            task.wait(25)
        end
        State.EquipThread = nil
    end)
end

local function stopAutoEquip()
    State.AutoEquip = false
    setStatus("Auto Equip desligado.")
end

--==============================================================
-- Egg Finder: public servers visited sequentially
--==============================================================

local RequestFunction = nil
if type(request) == "function" then
    RequestFunction = request
elseif type(http_request) == "function" then
    RequestFunction = http_request
elseif type(syn) == "table" and type(syn.request) == "function" then
    RequestFunction = syn.request
elseif type(http) == "table" and type(http.request) == "function" then
    RequestFunction = http.request
end

local QueueTeleport = nil
if type(queue_on_teleport) == "function" then
    QueueTeleport = queue_on_teleport
elseif type(queueonteleport) == "function" then
    QueueTeleport = queueonteleport
elseif type(syn) == "table" and type(syn.queue_on_teleport) == "function" then
    QueueTeleport = syn.queue_on_teleport
end

local CanUseFiles = type(writefile) == "function" and type(readfile) == "function"
local CanEggFinder = RequestFunction ~= nil and QueueTeleport ~= nil and CanUseFiles

local function saveScanState(scanState)
    if not CanUseFiles then return false, "writefile/readfile indisponiveis" end
    local okEncode, encoded = pcall(HttpService.JSONEncode, HttpService, scanState)
    if not okEncode then return false, tostring(encoded) end
    local okWrite, writeError = pcall(writefile, SCAN_FILE, encoded)
    if not okWrite then return false, tostring(writeError) end
    return true
end

local function loadScanState()
    if not CanUseFiles then return nil end
    local okRead, content = pcall(readfile, SCAN_FILE)
    if not okRead or type(content) ~= "string" or content == "" then return nil end
    local okDecode, decoded = pcall(HttpService.JSONDecode, HttpService, content)
    if okDecode and type(decoded) == "table" then return decoded end
    return nil
end

State.ScanState = loadScanState()

local function queueThisScript()
    if not QueueTeleport then return false, "queue_on_teleport indisponivel" end
    local source = string.format([[task.wait(4); local url = %q .. "?t=" .. os.time(); local ok, err = pcall(function() loadstring(game:HttpGet(url))() end); if not ok then warn("[BERLIM HUB] Retomada falhou: " .. tostring(err)) end]], RAW_SCRIPT_URL)
    local ok, err = pcall(QueueTeleport, source)
    if not ok then return false, tostring(err) end
    return true
end

local function fetchPublicServers(placeId, needed)
    if not RequestFunction then return nil, "request/http_request indisponivel" end
    local results = {}
    local seen = {}
    local cursor = nil
    local requests = 0

    while #results < needed and requests < 5 do
        local url = string.format(
            "https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=%d",
            tostring(placeId), SERVER_PAGE_LIMIT
        )
        if cursor and cursor ~= "" then
            url = url .. "&cursor=" .. HttpService:UrlEncode(cursor)
        end

        if requests > 0 then task.wait(SERVER_REQUEST_GAP) end
        requests = requests + 1

        local okRequest, response = pcall(function()
            return RequestFunction({Url = url, Method = "GET", Headers = {Accept = "application/json"}})
        end)
        if not okRequest or type(response) ~= "table" then
            return nil, "falha HTTP ao consultar servidores"
        end

        local statusCode = tonumber(response.StatusCode or response.Status or response.status_code) or 0
        if statusCode == 429 then
            task.wait(math.min(4 * requests, 18))
        elseif statusCode ~= 200 then
            return nil, "API de servidores retornou HTTP " .. tostring(statusCode)
        else
            local body = response.Body or response.body
            if type(body) ~= "string" then
                return nil, "resposta HTTP sem corpo"
            end
            local okDecode, data = pcall(HttpService.JSONDecode, HttpService, body)
            if not okDecode or type(data) ~= "table" then
                return nil, "JSON da lista de servidores invalido"
            end

            for _, server in ipairs(data.data or {}) do
                local id = server.id
                local playing = tonumber(server.playing) or 999
                local maxPlayers = tonumber(server.maxPlayers) or 0
                if id and id ~= game.JobId and not seen[id] and maxPlayers > 0 and playing < maxPlayers then
                    seen[id] = true
                    table.insert(results, {
                        Id = tostring(id),
                        Playing = playing,
                        MaxPlayers = maxPlayers,
                    })
                end
            end
            cursor = data.nextPageCursor
            if not cursor or cursor == "" then break end
        end
    end

    table.sort(results, function(a, b)
        if a.Playing ~= b.Playing then return a.Playing < b.Playing end
        return a.Id < b.Id
    end)

    while #results > needed do
        table.remove(results)
    end
    return results
end

local function buildServerSnapshot(jobId, playing)
    local snapshot = {
        JobId = tostring(jobId or game.JobId),
        Playing = tonumber(playing) or #Players:GetPlayers(),
        ScannedAt = os.time(),
        Eggs = {},
    }

    local records = readFieldEggs()
    if records then
        for _, record in ipairs(records) do
            if type(record) == "table" and record.Uid and record.State == "Slot" then
                local info = getEggInfo(record.AssetCategory)
                table.insert(snapshot.Eggs, {
                    Uid = tostring(record.Uid),
                    Category = tostring(record.AssetCategory or "Unknown"),
                    Rarity = tostring(info.Rarity),
                    Rank = tonumber(info.Rank) or 0,
                    Earning = tonumber(info.Earning) or 0,
                    Area = tostring(record.AreaId or "?"),
                })
            end
        end
    end

    table.sort(snapshot.Eggs, function(a, b)
        if a.Rank ~= b.Rank then return a.Rank > b.Rank end
        return a.Earning > b.Earning
    end)
    return snapshot
end

local function teleportToServer(jobId, placeId)
    local queued, queueError = queueThisScript()
    if not queued then return false, queueError end
    local ok, err = pcall(function()
        TeleportService:TeleportToPlaceInstance(placeId or game.PlaceId, jobId, LocalPlayer)
    end)
    if not ok then return false, tostring(err) end
    return true
end

local function processScanContinuation()
    local scanState = State.ScanState
    if not (type(scanState) == "table" and scanState.Active == true) then
        return false
    end

    task.spawn(function()
        task.wait(6)
        if not State.Alive then return end

        if tonumber(scanState.PlaceId) ~= tonumber(game.PlaceId) then
            scanState.Error = "O teleporte abriu outro PlaceId. Varredura cancelada."
            scanState.Active = false
            scanState.Done = true
            saveScanState(scanState)
            if scanState.OriginalJobId and scanState.OriginalJobId ~= game.JobId then
                teleportToServer(scanState.OriginalJobId, scanState.PlaceId)
            end
            return
        end

        local expected = scanState.Candidates and scanState.Candidates[scanState.Index]
        if expected and expected.Id ~= game.JobId then
            scanState.LastMismatch = "Esperado " .. tostring(expected.Id) .. " / atual " .. tostring(game.JobId)
        end

        local alreadySeen = false
        scanState.Seen = scanState.Seen or {}
        if scanState.Seen[game.JobId] then alreadySeen = true end
        if not alreadySeen then
            table.insert(scanState.Results, buildServerSnapshot(game.JobId, #Players:GetPlayers()))
            scanState.Seen[game.JobId] = true
        end

        scanState.Index = (tonumber(scanState.Index) or 1) + 1
        local saved = saveScanState(scanState)
        if not saved then
            scanState.Error = "Nao foi possivel salvar o progresso da varredura."
            scanState.Active = false
            scanState.Done = true
            saveScanState(scanState)
        end

        local candidates = scanState.Candidates or {}
        if scanState.Active and scanState.Index <= #candidates then
            local nextServer = candidates[scanState.Index]
            local okHop, hopError = teleportToServer(nextServer.Id, scanState.PlaceId)
            if not okHop then
                scanState.Error = "Falha ao entrar no proximo servidor: " .. tostring(hopError)
                scanState.Active = false
                scanState.Done = true
                saveScanState(scanState)
            else
                setStatus("Egg Finder: entrando no servidor " .. tostring(scanState.Index) .. "/" .. tostring(#candidates))
                return
            end
        end

        scanState.Active = false
        scanState.Done = true
        scanState.FinishedAt = os.time()
        saveScanState(scanState)

        local originalJobId = scanState.OriginalJobId
        if originalJobId and originalJobId ~= "" and originalJobId ~= game.JobId then
            local okReturn, returnError = teleportToServer(originalJobId, scanState.PlaceId)
            if not okReturn then
                scanState.Error = (scanState.Error and (scanState.Error .. " | ") or "") .. "Nao retornou ao servidor inicial: " .. tostring(returnError)
                saveScanState(scanState)
                task.wait(1)
                pcall(function() loadstring(game:HttpGet(RAW_SCRIPT_URL))() end)
            end
        end
    end)

    return true
end

local renderFinderResults

local function startEggFinder()
    if not CanEggFinder then
        setStatus("Egg Finder exige request + queue_on_teleport + readfile/writefile.")
        return
    end
    if State.ScanState and State.ScanState.Active == true then
        setStatus("Uma varredura ja esta em andamento.")
        return
    end

    setStatus("Consultando lista de servidores publicos...")
    task.spawn(function()
        local candidates, fetchError = fetchPublicServers(game.PlaceId, MAX_SCAN_SERVERS)
        if not candidates then
            setStatus("Egg Finder: " .. tostring(fetchError))
            return
        end

        local initialSnapshot = buildServerSnapshot(game.JobId, #Players:GetPlayers())
        local scanState = {
            Version = 1,
            Active = #candidates > 0,
            Done = #candidates == 0,
            PlaceId = game.PlaceId,
            OriginalJobId = game.JobId,
            Candidates = candidates,
            Index = 1,
            Results = {initialSnapshot},
            Seen = {[game.JobId] = true},
            StartedAt = os.time(),
            Error = nil,
        }
        State.ScanState = scanState
        local okSave, saveError = saveScanState(scanState)
        if not okSave then
            setStatus("Egg Finder nao conseguiu salvar dados: " .. tostring(saveError))
            return
        end

        if #candidates == 0 then
            setStatus("Nenhum outro servidor publico disponivel na lista.")
            renderFinderResults()
            return
        end

        setStatus("Encontrados " .. tostring(#candidates) .. " servidores. Iniciando visita...")
        local okHop, hopError = teleportToServer(candidates[1].Id, game.PlaceId)
        if not okHop then
            scanState.Active = false
            scanState.Done = true
            scanState.Error = tostring(hopError)
            saveScanState(scanState)
            setStatus("Egg Finder: falha no primeiro teleporte: " .. tostring(hopError))
            renderFinderResults()
        end
    end)
end

-- A retomada deve ocorrer antes de montar a interface para nao criar GUI em cada servidor visitado.
if State.ScanState and State.ScanState.Active == true then
    processScanContinuation()
    return
end

--==============================================================
-- Construir conteudo das paginas
--==============================================================

addSection(HomePage, "Diagnostico do jogo")
local gameInfo = addInfo(HomePage, "PlaceId: " .. tostring(game.PlaceId) .. "\nServidor: " .. tostring(game.JobId):sub(1, 18) .. "...", 47)
local moduleInfo = addInfo(HomePage, "EggState: " .. (CanReadEggs and "OK" or "indisponivel") .. "\nPlotState: " .. (type(PlotState) == "table" and "OK" or "indisponivel") .. " | Assets: " .. (type(AssetsData) == "table" and "OK" or "indisponivel"), 48)
local featureInfo = addInfo(HomePage,
    "Auto Steal: " .. (CanSteal and "OK" or "indisponivel") .. " | Auto Plant: " .. (CanPlant and "OK" or "indisponivel") .. "\nAuto Hatch: " .. (CanHatch and "OK" or "indisponivel") .. " | Auto Equip: " .. (CanEquip and "OK" or "indisponivel"),
    48
)
local statsInfo = addInfo(HomePage, "Coletados: 0 | Plantados: 0 | Chocados: 0 | Falhas: 0", 39)
addInfo(HomePage, "Auto Collect sem botao: AskCollectPickup " .. (AskCollectPickupRemote and "encontrado" or "ausente") .. " | FetchPickups " .. (FetchPickupsRemote and "encontrado" or "ausente") .. ". O contrato dos argumentos ainda nao foi confirmado; nenhuma chamada no escuro sera feita.", 60)

addSection(FarmPage, "Automacao de ovos")
local autoPlantToggle
if CanSteal then
    addToggle(FarmPage, "AUTO STEAL", false, function(enabled)
        if enabled then runAutoSteal() else stopAutoSteal() end
    end, "Procura ovos de campo e tenta carrega-los pela API do jogo.")
else
    addInfo(FarmPage, "AUTO STEAL indisponivel: precisa da API de coleta e tambem dos metodos de plantio para concluir a entrega.", 48)
end

if CanPlant then
    autoPlantToggle = addToggle(FarmPage, "AUTO PLANT", true, function(enabled)
        State.AutoPlant = enabled
        setStatus(enabled and "Auto Plant ativado." or "Auto Plant pausado.")
    end, "Planta o ovo carregado em uma celula livre do seu lote.")
else
    State.AutoPlant = false
    addInfo(FarmPage, "AUTO PLANT indisponivel: metodos de plantio ou PlotState ausentes.", 44)
end

if CanHatch then
    addToggle(FarmPage, "AUTO HATCH", false, function(enabled)
        if enabled then runAutoHatch() else stopAutoHatch() end
    end, "Choca ovos proprios quando o jogo informa que estao prontos.")
else
    addInfo(FarmPage, "AUTO HATCH indisponivel: metodos do EggState ausentes.", 44)
end

if CanEquip then
    addToggle(FarmPage, "AUTO EQUIP BEST", false, function(enabled)
        if enabled then runAutoEquip() else stopAutoEquip() end
    end, "Executa RF/Haul/WearBest a cada 25 segundos.")
else
    addInfo(FarmPage, "AUTO EQUIP BEST indisponivel: RF/Haul/WearBest nao encontrado.", 44)
end

addSection(ESPPage, "Visualizacao local")
if CanReadEggs then
    addToggle(ESPPage, "EGG ESP", false, function(enabled)
        if enabled then
            startESP()
            setStatus("Egg ESP ativado.")
        else
            stopESP()
            setStatus("Egg ESP desligado.")
        end
    end, "Mostra categoria, raridade e rendimento dos ovos visiveis neste servidor.")
else
    addInfo(ESPPage, "EGG ESP indisponivel: EggState.ReadFieldEggs nao encontrado.", 44)
end
addInfo(ESPPage, "O ESP depende dos registros replicados pelo servidor e dos modelos em AreaEggSlotsClient. Ovos que nao foram replicados para este cliente nao podem ser marcados.", 55)

addSection(FinderPage, "Egg Finder | outros servidores")
local finderInfo = addInfo(FinderPage,
    CanEggFinder and ("Pronto para visitar ate " .. tostring(MAX_SCAN_SERVERS) .. " servidores publicos, coletar os ovos replicados e voltar ao servidor inicial.")
        or "Indisponivel: este executor precisa oferecer request, queue_on_teleport, writefile e readfile.",
    60
)

local finderResultsHolder = create("Frame", FinderPage, {
    Size = UDim2.new(1, -4, 0, 10),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
})
create("UIListLayout", finderResultsHolder, {
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

renderFinderResults = function()
    for _, child in ipairs(finderResultsHolder:GetChildren()) do
        if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
    end
    local scanState = State.ScanState or loadScanState()
    if not scanState then
        addInfo(finderResultsHolder, "Nenhuma varredura salva ainda.", 35)
        return
    end

    if scanState.Active then
        addInfo(finderResultsHolder, "Varredura em andamento. O script esta visitando os servidores em sequencia.", 42)
        return
    end

    local results = scanState.Results or {}
    if scanState.Error then
        addInfo(finderResultsHolder, "Aviso: " .. tostring(scanState.Error), 46)
    end
    addInfo(finderResultsHolder, "Servidores visitados: " .. tostring(#results) .. " | atualizado: " .. os.date("%H:%M:%S", tonumber(scanState.FinishedAt or scanState.StartedAt) or os.time()), 34)

    table.sort(results, function(a, b)
        local aEggs = a.Eggs or {}
        local bEggs = b.Eggs or {}
        local aTop = aEggs[1] and (aEggs[1].Rank * 1000000 + aEggs[1].Earning) or -1
        local bTop = bEggs[1] and (bEggs[1].Rank * 1000000 + bEggs[1].Earning) or -1
        if aTop ~= bTop then return aTop > bTop end
        return #(aEggs) > #(bEggs)
    end)

    for _, server in ipairs(results) do
        local eggs = server.Eggs or {}
        local lines = {}
        local showCount = math.min(4, #eggs)
        for index = 1, showCount do
            local egg = eggs[index]
            table.insert(lines, string.format("%s [%s] $%s/s · %s", egg.Category, egg.Rarity, shortNumber(egg.Earning), egg.Area))
        end
        if #eggs > showCount then
            table.insert(lines, "+ " .. tostring(#eggs - showCount) .. " outros ovos")
        end
        if #eggs == 0 then table.insert(lines, "Nenhum ovo de campo replicado") end

        local card = create("Frame", finderResultsHolder, {
            Size = UDim2.new(1, -2, 0, 96),
            BackgroundColor3 = Colors.Panel,
            BorderSizePixel = 0,
        })
        addCorner(card, 8)
        addStroke(card, Colors.Purple, 0.6)

        create("TextLabel", card, {
            Size = UDim2.new(1, -88, 0, 20),
            Position = UDim2.fromOffset(9, 5),
            BackgroundTransparency = 1,
            Text = string.format("%d jogadores | %d ovos", tonumber(server.Playing) or 0, #eggs),
            TextColor3 = Colors.PurpleLight,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
        })
        create("TextLabel", card, {
            Size = UDim2.new(1, -95, 0, 64),
            Position = UDim2.fromOffset(9, 26),
            BackgroundTransparency = 1,
            Text = table.concat(lines, "\n"),
            TextColor3 = Colors.Text,
            Font = Enum.Font.Gotham,
            TextSize = 9,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
        })
        local join = create("TextButton", card, {
            Size = UDim2.fromOffset(68, 28),
            Position = UDim2.new(1, -77, 0.5, -14),
            BackgroundColor3 = Colors.Purple,
            Text = "JOIN",
            TextColor3 = Color3.new(1, 1, 1),
            Font = Enum.Font.GothamBlack,
            TextSize = 10,
        })
        addCorner(join, 7)
        join.Activated:Connect(function()
            local okQueue, queueError = queueThisScript()
            if not okQueue then
                setStatus("Nao foi possivel preparar retorno: " .. tostring(queueError))
                return
            end
            local okTeleport, teleportError = pcall(function()
                TeleportService:TeleportToPlaceInstance(game.PlaceId, server.JobId, LocalPlayer)
            end)
            if not okTeleport then setStatus("JOIN falhou: " .. tostring(teleportError)) end
        end)
    end
end

if CanEggFinder then
    addButton(FinderPage, "SCAN PUBLIC SERVERS", startEggFinder, Colors.Purple)
else
    addInfo(FinderPage, "Scan ocultado porque uma ou mais funcoes necessarias do executor nao estao disponiveis.", 42)
end

if CanUseFiles then
    addButton(FinderPage, "ATUALIZAR RESULTADOS", function()
        State.ScanState = loadScanState()
        renderFinderResults()
        setStatus("Resultados do Egg Finder atualizados.")
    end)
    addButton(FinderPage, "LIMPAR RESULTADOS", function()
        if type(delfile) == "function" then
            pcall(delfile, SCAN_FILE)
        else
            pcall(writefile, SCAN_FILE, "")
        end
        State.ScanState = nil
        renderFinderResults()
        setStatus("Resultados locais apagados.")
    end)
end

-- Inicializa uma pequena notificacao de capacidades na aba Inicio.
addSection(HomePage, "Sessao")
local sessionInfo = addInfo(HomePage, "Jogador: " .. LocalPlayer.Name .. "\nPlaceId: " .. tostring(game.PlaceId), 42)

local function updateDashboard()
    if not ScreenGui.Parent then return end
    gameInfo.Text = "PlaceId: " .. tostring(game.PlaceId) .. "\nServidor: " .. tostring(game.JobId):sub(1, 18) .. "..."
    moduleInfo.Text = "EggState: " .. (CanReadEggs and "OK" or "indisponivel") .. "\nPlotState: " .. (type(PlotState) == "table" and "OK" or "indisponivel") .. " | Assets: " .. (type(AssetsData) == "table" and "OK" or "indisponivel")
    statsInfo.Text = string.format("Coletados: %d | Plantados: %d | Chocados: %d | Falhas: %d", State.Stats.Stolen, State.Stats.Planted, State.Stats.Hatched, State.Stats.Failed)
    sessionInfo.Text = "Jogador: " .. LocalPlayer.Name .. "\nAuto Collect: nao habilitado sem contrato confirmado"
end

renderFinderResults()
updateDashboard()

addConnection(RunService.Heartbeat:Connect(function()
    local now = os.clock()
    if now - (State.LastDashboardUpdate or 0) >= 1 then
        State.LastDashboardUpdate = now
        pcall(updateDashboard)
    end
end))

-- Pulso discreto no contorno da bola roxa.
task.spawn(function()
    while State.Alive and Orb.Parent do
        TweenService:Create(OrbStroke, TweenInfo.new(1.0, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
            Transparency = 0.45,
            Thickness = 3,
        }):Play()
        task.wait(1)
        if not State.Alive then break end
        TweenService:Create(OrbStroke, TweenInfo.new(1.0, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
            Transparency = 0,
            Thickness = 2,
        }):Play()
        task.wait(1)
    end
end)

-- Limpeza geral.
function State.Shutdown()
    if not State.Alive then return end
    State.Alive = false
    State.AutoSteal = false
    State.AutoHatch = false
    State.AutoEquip = false
    State.EggESP = false

    local humanoid = getHumanoid()
    local root = getRoot()
    if humanoid and root then
        pcall(function() humanoid:MoveTo(root.Position) end)
    end

    clearMarkers()
    for _, connection in ipairs(State.Connections) do
        safeDisconnect(connection)
    end
    State.Connections = {}
    if ScreenGui then pcall(function() ScreenGui:Destroy() end) end
end

selectTab("Home")
setStatus(CanReadEggs and "BERLIM HUB carregado. Modulos do jogo conectados." or ("EggState nao carregou: " .. tostring(EggStateError)))
log("Carregado | v" .. VERSION .. " | PlaceId " .. tostring(game.PlaceId))
