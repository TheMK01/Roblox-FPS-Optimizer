-- ULTIMATE FPS BOOSTER V8
-- ANDROID EXTREME ENGINE
-- CLIENT SIDE / DELTA

if _G.FPS_V8_CLEANUP then
    pcall(_G.FPS_V8_CLEANUP)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local Config = {
    Enabled = true,
    Auto = true,
    PowerSaver = false,
    LowFPS = 30,
    TargetFPS = 50,
    HighFPS = 55,
    SampleInterval = 1,
    Cooldown = 5,
    BatchSize = 100,
    Shadows = true,
    Particles = true,
    PostEffects = true,
    GraphicsLevel = 1
}

local Data = {
    FPS = 0,
    AverageFPS = 0,
    FrameTime = 0,
    Memory = 0,
    Ping = -1,
    Mode = "MAXIMUM",
    Status = "STARTING"
}

local Original = setmetatable({}, {__mode = "k"})
local Tracked = setmetatable({}, {__mode = "k"})
local Connections = {}

local Running = true
local LastSwitch = 0
local Frames = 0
local Elapsed = 0
local GuiElapsed = 0
local Samples = {}

local function connect(signal, callback)
    local c = signal:Connect(callback)
    table.insert(Connections, c)
    return c
end

local function save(obj, property)
    Original[obj] = Original[obj] or {}
    if Original[obj][property] == nil then
        local ok, value = pcall(function()
            return obj[property]
        end)
        if ok then
            Original[obj][property] = value
        end
    end
end

local function apply(obj, property, value)
    save(obj, property)
    pcall(function()
        obj[property] = value
    end)
end

local function restore(obj, property)
    local data = Original[obj]
    if data and data[property] ~= nil then
        pcall(function()
            obj[property] = data[property]
        end)
    end
end

local function restoreAll()
    for obj, properties in pairs(Original) do
        if obj.Parent then
            for property, value in pairs(properties) do
                pcall(function()
                    obj[property] = value
                end)
            end
        end
    end
    Original = setmetatable({}, {__mode = "k"})
end

local function optimizeObject(obj)
    if not Config.Enabled then return end
    Tracked[obj] = true
    local tier = Config.GraphicsLevel

    if obj:IsA("BasePart") then
        if Config.Shadows and tier <= 2 then
            apply(obj, "CastShadow", false)
        else
            restore(obj, "CastShadow")
        end
    end

    local effect =
        obj:IsA("ParticleEmitter")
        or obj:IsA("Trail")
        or obj:IsA("Beam")
        or obj:IsA("Smoke")
        or obj:IsA("Fire")
        or obj:IsA("Sparkles")

    if effect then
        if Config.Particles and tier == 1 then
            apply(obj, "Enabled", false)
        else
            restore(obj, "Enabled")
        end
    end

    if obj:IsA("PostEffect") then
        if Config.PostEffects and tier <= 2 then
            apply(obj, "Enabled", false)
        else
            restore(obj, "Enabled")
        end
    end
end

local function optimizeLighting()
    if not Config.Enabled then return end
    if Config.Shadows and Config.GraphicsLevel <= 2 then
        apply(Lighting, "GlobalShadows", false)
    else
        restore(Lighting, "GlobalShadows")
    end
    for _, obj in ipairs(Lighting:GetDescendants()) do
        optimizeObject(obj)
    end
end

local ScanRunning = false

local function scanWorld()
    if ScanRunning or not Config.Enabled then return end
    ScanRunning = true
    task.spawn(function()
        local objects = Workspace:GetDescendants()
        local index = 1
        while index <= #objects and Config.Enabled and Running do
            local finish = math.min(index + Config.BatchSize - 1, #objects)
            for i = index, finish do
                optimizeObject(objects[i])
            end
            index = finish + 1
            task.wait()
        end
        if Config.Enabled and Running then
            optimizeLighting()
        end
        ScanRunning = false
    end)
end

connect(Workspace.DescendantAdded, function(obj)
    optimizeObject(obj)
end)

connect(Lighting.DescendantAdded, function(obj)
    optimizeObject(obj)
end)

local QualityService
local OriginalQuality

pcall(function()
    QualityService = UserSettings():GetService("UserGameSettings")
    OriginalQuality = QualityService.SavedQualityLevel
end)

local function setQuality(level)
    if not QualityService then return end
    pcall(function()
        QualityService.SavedQualityLevel =
            Enum.SavedQualitySetting["QualityLevel" .. level]
    end)
end

local function setTier(tier)
    if not Config.Enabled or Config.GraphicsLevel == tier then return end
    Config.GraphicsLevel = tier
    local names = {
        [1] = "EXTREME",
        [2] = "BALANCED",
        [3] = "QUALITY"
    }
    Data.Mode = names[tier]
    setQuality(tier)
    for obj in pairs(Tracked) do
        if obj.Parent then
            optimizeObject(obj)
        end
    end
    optimizeLighting()
end

local function getMemory()
    local ok, result = pcall(function()
        return Stats:GetTotalMemoryUsageMb()
    end)
    if ok then return result end
    return -1
end

local function getPing()
    local ok, result = pcall(function()
        local item = Stats.Network.ServerStatsItem["Data Ping"]
        return item:GetValue()
    end)
    if ok and type(result) == "number" then return result end
    return -1
end

connect(RunService.RenderStepped, function(dt)
    Frames += 1
    Elapsed += dt
    Data.FrameTime = dt * 1000

    if Elapsed >= Config.SampleInterval then
        Data.FPS = math.floor(Frames / Elapsed)
        table.insert(Samples, Data.FPS)
        if #Samples > 5 then table.remove(Samples, 1) end

        local total = 0
        for _, value in ipairs(Samples) do
            total += value
        end
        Data.AverageFPS = math.floor(total / #Samples)
        Frames = 0
        Elapsed = 0
        Data.Memory = getMemory()
        Data.Ping = getPing()

        if Config.Enabled and Config.Auto then
            local now = os.clock()
            if now - LastSwitch >= Config.Cooldown then
                if Data.AverageFPS < Config.LowFPS then
                    setTier(1)
                    LastSwitch = now
                elseif Data.AverageFPS < Config.TargetFPS then
                    setTier(2)
                    LastSwitch = now
                elseif Data.AverageFPS >= Config.HighFPS then
                    setTier(3)
                    LastSwitch = now
                end
            end
        end

        if Data.AverageFPS < 25 then
            Data.Status = "LOW FPS"
        elseif Data.AverageFPS < 45 then
            Data.Status = "MODERATE"
        else
            Data.Status = "STABLE"
        end
    end
end)

local old = PlayerGui:FindFirstChild("FPS_V8_GUI")
if old then old:Destroy() end

local GUI = Instance.new("ScreenGui")
GUI.Name = "FPS_V8_GUI"
GUI.ResetOnSpawn = false
GUI.DisplayOrder = 999
GUI.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Size = UDim2.fromOffset(280, 330)
Main.Position = UDim2.new(0, 12, 0.3, 0)
Main.BackgroundColor3 = Color3.fromRGB(20, 23, 31)
Main.BorderSizePixel = 0
Main.Active = true
Main.Parent = GUI

Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 12)

local function makeLabel(text, y, height)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -20, 0, height or 26)
    label.Position = UDim2.fromOffset(10, y)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Font = Enum.Font.GothamBold
    label.TextSize = 13
    label.Text = text
    label.Parent = Main
    return label
end

makeLabel("ULTIMATE FPS BOOSTER V8", 8, 30)
local FPSLabel = makeLabel("FPS: --", 43)
local AverageLabel = makeLabel("AVERAGE FPS: --", 70)
local FrameLabel = makeLabel("FRAME TIME: --", 97)
local MemoryLabel = makeLabel("MEMORY: --", 124)
local PingLabel = makeLabel("PING: --", 151)
local ModeLabel = makeLabel("MODE: EXTREME", 178)
local StatusLabel = makeLabel("STATUS: STARTING", 205)

local function makeButton(text, y, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -20, 0, 32)
    b.Position = UDim2.fromOffset(10, y)
    b.BackgroundColor3 = color
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.Text = text
    b.Parent = Main
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
    return b
end

local BoostButton = makeButton("BOOST: ON", 239, Color3.fromRGB(25, 145, 85))
local AutoButton = makeButton("AUTO: ON", 277, Color3.fromRGB(45, 95, 165))

BoostButton.Activated:Connect(function()
    Config.Enabled = not Config.Enabled
    if Config.Enabled then
        BoostButton.Text = "BOOST: ON"
        BoostButton.BackgroundColor3 = Color3.fromRGB(25, 145, 85)
        scanWorld()
    else
        restoreAll()
        if OriginalQuality then
            pcall(function()
                QualityService.SavedQualityLevel = OriginalQuality
            end)
        end
        BoostButton.Text = "BOOST: OFF"
        BoostButton.BackgroundColor3 = Color3.fromRGB(165, 50, 50)
    end
end)

AutoButton.Activated:Connect(function()
    Config.Auto = not Config.Auto
    AutoButton.Text = Config.Auto and "AUTO: ON" or "AUTO: OFF"
    AutoButton.BackgroundColor3 = Config.Auto
        and Color3.fromRGB(45, 95, 165)
        or Color3.fromRGB(90, 90, 90)
end)

local ModeButton = makeButton(
    "CHANGE GRAPHICS MODE",
    315,
    Color3.fromRGB(95, 80, 160)
)

ModeButton.Activated:Connect(function()
    Config.Auto = false
    AutoButton.Text = "AUTO: OFF"
    if Config.Enabled then
        setTier(Config.GraphicsLevel % 3 + 1)
    end
end)

connect(RunService.Heartbeat, function(dt)
    GuiElapsed += dt
    if GuiElapsed < 0.5 then return end
    GuiElapsed = 0
    if not GUI.Parent then return end

    FPSLabel.Text = "FPS: " .. Data.FPS
    AverageLabel.Text = "AVERAGE FPS: " .. Data.AverageFPS
    FrameLabel.Text = string.format("FRAME TIME: %.1f ms", Data.FrameTime)
    MemoryLabel.Text = Data.Memory >= 0
        and string.format("MEMORY: %.1f MB", Data.Memory)
        or "MEMORY: UNAVAILABLE"
    PingLabel.Text = Data.Ping >= 0
        and string.format("PING: %.0f ms", Data.Ping)
        or "PING: UNAVAILABLE"
    ModeLabel.Text = "MODE: " .. Data.Mode
    StatusLabel.Text = "STATUS: " .. Data.Status
end)

local dragging = false
local dragStart
local startPosition

Main.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPosition = Main.Position
    end
end)

connect(UserInputService.InputChanged, function(input)
    if dragging and (
        input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseMovement
    ) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

connect(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

local function cleanup()
    if not Running then return end
    Running = false
    Config.Enabled = false
    restoreAll()

    if QualityService and OriginalQuality then
        pcall(function()
            QualityService.SavedQualityLevel = OriginalQuality
        end)
    end

    for _, c in ipairs(Connections) do
        pcall(function()
            c:Disconnect()
        end)
    end
    Connections = {}

    if _G.FPS_V8_CLEANUP == cleanup then
        _G.FPS_V8_CLEANUP = nil
    end
end

_G.FPS_V8_CLEANUP = cleanup
connect(GUI.Destroying, cleanup)
scanWorld()

print("================================")
print(" ULTIMATE FPS BOOSTER V8")
print(" ANDROID EXTREME ENGINE")
print(" FPS / MEMORY / NETWORK")
print(" INITIALIZED")
print("================================")
