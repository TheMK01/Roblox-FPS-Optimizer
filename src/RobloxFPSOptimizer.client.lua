-- ROBLOX FPS OPTIMIZER V10
-- DELTA / ANDROID CLIENT-SIDE VISUAL OPTIMIZER
-- V10: smaller scan batches to reduce optimization-time frame spikes.
-- Local visual changes only. No server, network, or hardware overclocking.

if _G.FPS_V10_CLEANUP then
    pcall(_G.FPS_V10_CLEANUP)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local Player = Players.LocalPlayer
if not Player then
    warn("[FPS V10] LocalPlayer unavailable.")
    return
end

local PlayerGui = Player:WaitForChild("PlayerGui")

local Config = {
    Enabled = true,
    Auto = true,
    LowFPS = 30,
    TargetFPS = 50,
    SampleInterval = 1,
    Cooldown = 6,
    BatchSize = 60,
    Shadows = true,
    Particles = true,
    PostEffects = true,
    SimplifyMaterials = true,
    HideTextures = true,
    OptimizeTerrain = true,
    GraphicsLevel = 1
}

local Data = {
    FPS = 0,
    AverageFPS = 0,
    FrameTime = 0,
    Memory = -1,
    Ping = -1,
    Mode = "EXTREME",
    Status = "STARTING",
    Changed = 0,
    Scanned = 0
}

local Original = setmetatable({}, {__mode = "k"})
local Tracked = setmetatable({}, {__mode = "k"})
local Connections = {}
local Running = true
local ScanRunning = false
local LastSwitch = 0
local Frames, Elapsed, GuiElapsed = 0, 0, 0
local Samples = {}

local function connect(signal, callback)
    local ok, connection = pcall(function()
        return signal:Connect(callback)
    end)
    if ok and connection then
        table.insert(Connections, connection)
        return connection
    end
    return nil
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
    local ok, current = pcall(function()
        return obj[property]
    end)
    if not ok or current == value then return end

    save(obj, property)
    local changed = pcall(function()
        obj[property] = value
    end)
    if changed then
        Data.Changed += 1
    end
end

local function restore(obj, property)
    local values = Original[obj]
    if not values or values[property] == nil then return end
    pcall(function()
        obj[property] = values[property]
    end)
end

local function restoreAll()
    for obj, properties in pairs(Original) do
        for property, value in pairs(properties) do
            pcall(function()
                obj[property] = value
            end)
        end
    end
    Original = setmetatable({}, {__mode = "k"})
    Data.Changed = 0
end

local function optimizeObject(obj)
    if not Config.Enabled or not obj then return end
    Tracked[obj] = true
    local tier = Config.GraphicsLevel

    if obj:IsA("BasePart") then
        if Config.Shadows and tier <= 2 then
            apply(obj, "CastShadow", false)
        else
            restore(obj, "CastShadow")
        end

        if Config.SimplifyMaterials and tier == 1 then
            apply(obj, "Material", Enum.Material.Plastic)
            apply(obj, "Reflectance", 0)
        else
            restore(obj, "Material")
            restore(obj, "Reflectance")
        end
    end

    if obj:IsA("MeshPart") then
        if tier == 1 then
            pcall(function()
                apply(obj, "RenderFidelity", Enum.RenderFidelity.Performance)
            end)
        else
            restore(obj, "RenderFidelity")
        end
    end

    local effect = obj:IsA("ParticleEmitter")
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

    if obj:IsA("Decal") or obj:IsA("Texture") then
        if Config.HideTextures and tier == 1 then
            apply(obj, "Transparency", 1)
        else
            restore(obj, "Transparency")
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

    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        if Config.OptimizeTerrain and Config.GraphicsLevel == 1 then
            apply(terrain, "Decoration", false)
            apply(terrain, "WaterWaveSize", 0)
            apply(terrain, "WaterWaveSpeed", 0)
            apply(terrain, "WaterReflectance", 0)
        else
            restore(terrain, "Decoration")
            restore(terrain, "WaterWaveSize")
            restore(terrain, "WaterWaveSpeed")
            restore(terrain, "WaterReflectance")
        end
    end
end

local function scanWorld()
    if ScanRunning or not Config.Enabled or not Running then return end
    ScanRunning = true

    task.spawn(function()
        local ok, err = pcall(function()
            local objects = Workspace:GetDescendants()
            local index = 1
            while index <= #objects and Config.Enabled and Running do
                local finish = math.min(index + Config.BatchSize - 1, #objects)
                for i = index, finish do
                    optimizeObject(objects[i])
                    Data.Scanned += 1
                end
                index = finish + 1
                task.wait(0.03)
            end
            if Config.Enabled and Running then
                optimizeLighting()
            end
        end)

        if not ok then
            warn("[FPS V10] Scan warning: " .. tostring(err))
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
            Enum.SavedQualitySetting["QualityLevel" .. tostring(level)]
    end)
end

local function setTier(tier)
    if not Config.Enabled then return end
    tier = math.clamp(tier, 1, 3)
    Config.GraphicsLevel = tier

    local names = {[1] = "EXTREME", [2] = "BALANCED", [3] = "QUALITY"}
    Data.Mode = names[tier]
    setQuality(tier)

    for obj in pairs(Tracked) do
        if obj and obj.Parent then
            optimizeObject(obj)
        end
    end
    optimizeLighting()
    scanWorld()
end

local function getMemory()
    local ok, result = pcall(function()
        return Stats:GetTotalMemoryUsageMb()
    end)
    if ok and type(result) == "number" then return result end
    return -1
end

local function getPing()
    local ok, result = pcall(function()
        return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and type(result) == "number" then return result end
    return -1
end

connect(RunService.RenderStepped, function(dt)
    if not Running then return end
    Frames += 1
    Elapsed += dt
    Data.FrameTime = dt * 1000

    if Elapsed >= Config.SampleInterval then
        Data.FPS = math.floor(Frames / Elapsed)
        table.insert(Samples, Data.FPS)
        if #Samples > 5 then table.remove(Samples, 1) end

        local total = 0
        for _, value in ipairs(Samples) do total += value end
        Data.AverageFPS = math.floor(total / #Samples)
        Frames, Elapsed = 0, 0
        Data.Memory = getMemory()
        Data.Ping = getPing()

        -- Auto mode only lowers visual load when FPS is poor.
        -- It does not automatically raise quality and cause FPS oscillation.
        if Config.Enabled and Config.Auto then
            local now = os.clock()
            if now - LastSwitch >= Config.Cooldown then
                if Data.AverageFPS < Config.LowFPS and Config.GraphicsLevel ~= 1 then
                    setTier(1)
                    LastSwitch = now
                elseif Data.AverageFPS < Config.TargetFPS and Config.GraphicsLevel == 3 then
                    setTier(2)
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

local old = PlayerGui:FindFirstChild("FPS_V10_GUI")
if old then old:Destroy() end

local GUI = Instance.new("ScreenGui")
GUI.Name = "FPS_V10_GUI"
GUI.ResetOnSpawn = false
GUI.DisplayOrder = 999
GUI.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.fromOffset(286, 390)
Main.Position = UDim2.new(0, 12, 0.25, 0)
Main.BackgroundColor3 = Color3.fromRGB(20, 23, 31)
Main.BorderSizePixel = 0
Main.Active = true
Main.Parent = GUI
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 12)

local function makeLabel(text, y, height)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -20, 0, height or 24)
    label.Position = UDim2.fromOffset(10, y)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Font = Enum.Font.GothamBold
    label.TextSize = 12
    label.Text = text
    label.Parent = Main
    return label
end

makeLabel("ROBLOX FPS OPTIMIZER V10", 8, 28)
local FPSLabel = makeLabel("FPS: --", 40)
local AverageLabel = makeLabel("AVG FPS: --", 64)
local FrameLabel = makeLabel("FRAME TIME: --", 88)
local MemoryLabel = makeLabel("MEMORY: --", 112)
local PingLabel = makeLabel("PING: --", 136)
local ModeLabel = makeLabel("MODE: EXTREME", 160)
local StatusLabel = makeLabel("STATUS: STARTING", 184)
local ChangesLabel = makeLabel("APPLIED CHANGES: 0", 208)
local ScanLabel = makeLabel("SCANNED OBJECTS: 0", 232)

local function makeButton(text, y, color)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -20, 0, 31)
    button.Position = UDim2.fromOffset(10, y)
    button.BackgroundColor3 = color
    button.TextColor3 = Color3.new(1, 1, 1)
    button.Font = Enum.Font.GothamBold
    button.TextSize = 12
    button.Text = text
    button.Parent = Main
    Instance.new("UICorner", button).CornerRadius = UDim.new(0, 7)
    return button
end

local BoostButton = makeButton("BOOST: ON", 263, Color3.fromRGB(25, 145, 85))
local AutoButton = makeButton("AUTO: ON", 300, Color3.fromRGB(45, 95, 165))
local ModeButton = makeButton("CHANGE GRAPHICS MODE", 337, Color3.fromRGB(95, 80, 160))

connect(BoostButton.Activated, function()
    Config.Enabled = not Config.Enabled
    if Config.Enabled then
        BoostButton.Text = "BOOST: ON"
        BoostButton.BackgroundColor3 = Color3.fromRGB(25, 145, 85)
        Data.Status = "OPTIMIZING"
        scanWorld()
    else
        restoreAll()
        if QualityService and OriginalQuality then
            pcall(function()
                QualityService.SavedQualityLevel = OriginalQuality
            end)
        end
        BoostButton.Text = "BOOST: OFF"
        BoostButton.BackgroundColor3 = Color3.fromRGB(165, 50, 50)
        Data.Status = "RESTORED"
    end
end)

connect(AutoButton.Activated, function()
    Config.Auto = not Config.Auto
    AutoButton.Text = Config.Auto and "AUTO: ON" or "AUTO: OFF"
    AutoButton.BackgroundColor3 = Config.Auto
        and Color3.fromRGB(45, 95, 165)
        or Color3.fromRGB(90, 90, 90)
end)

connect(ModeButton.Activated, function()
    Config.Auto = false
    AutoButton.Text = "AUTO: OFF"
    AutoButton.BackgroundColor3 = Color3.fromRGB(90, 90, 90)
    if Config.Enabled then
        setTier(Config.GraphicsLevel % 3 + 1)
    end
end)

connect(RunService.Heartbeat, function(dt)
    GuiElapsed += dt
    if GuiElapsed < 0.5 then return end
    GuiElapsed = 0
    if not GUI.Parent then return end

    FPSLabel.Text = "FPS: " .. tostring(Data.FPS)
    AverageLabel.Text = "AVG FPS: " .. tostring(Data.AverageFPS)
    FrameLabel.Text = string.format("FRAME TIME: %.1f ms", Data.FrameTime)
    MemoryLabel.Text = Data.Memory >= 0
        and string.format("MEMORY: %.1f MB", Data.Memory)
        or "MEMORY: N/A"
    PingLabel.Text = Data.Ping >= 0
        and string.format("PING: %.0f ms", Data.Ping)
        or "PING: N/A"
    ModeLabel.Text = "MODE: " .. Data.Mode
    StatusLabel.Text = "STATUS: " .. Data.Status
    ChangesLabel.Text = "APPLIED CHANGES: " .. tostring(Data.Changed)
    ScanLabel.Text = "SCANNED OBJECTS: " .. tostring(Data.Scanned)
end)

local dragging = false
local dragStart, startPosition
connect(Main.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPosition = Main.Position
    end
end)

connect(UserInputService.InputChanged, function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(
            startPosition.X.Scale, startPosition.X.Offset + delta.X,
            startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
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

    for _, connection in ipairs(Connections) do
        pcall(function() connection:Disconnect() end)
    end
    Connections = {}

    if GUI and GUI.Parent then
        GUI:Destroy()
    end
    if _G.FPS_V10_CLEANUP == cleanup then
        _G.FPS_V10_CLEANUP = nil
    end
end

_G.FPS_V10_CLEANUP = cleanup
connect(GUI.Destroying, cleanup)

Data.Status = "OPTIMIZING"
scanWorld()

print("================================")
print(" ROBLOX FPS OPTIMIZER V10")
print(" DELTA / ANDROID CLIENT")
print(" LOCAL VISUAL OPTIMIZATION")
print(" INITIALIZED")
print("================================")
