--====================================================
-- ROBLOX MAP TELEPORTER V1
-- Android / Delta | Client-side Luau
-- Finds map spawn points and offers local character teleport.
-- Does not bypass server checks or teleport between PlaceIds.
--====================================================

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local Player = Players.LocalPlayer
if not Player then
    warn("[Map Teleporter] LocalPlayer unavailable")
    return
end

local PlayerGui = Player:WaitForChild("PlayerGui")
local GUI_NAME = "MapTeleporterV1"

local old = PlayerGui:FindFirstChild(GUI_NAME)
if old then old:Destroy() end

local connections = {}
local buttonConnections = {}
local running = true
local entries = {}

local function connect(signal, callback)
    local c = signal:Connect(callback)
    table.insert(connections, c)
    return c
end

local function lower(value)
    return string.lower(tostring(value or ""))
end

local function isSpawnName(name)
    name = lower(name)
    return name == "spawn"
        or name == "spawnlocation"
        or name:find("spawn", 1, true) ~= nil
        or name:find("teleport", 1, true) ~= nil
        or name:find("startpoint", 1, true) ~= nil
        or name:find("playerstart", 1, true) ~= nil
end

local function getMapLabel(part)
    local node = part.Parent
    while node and node ~= Workspace do
        local n = lower(node.Name)
        if n:find("map", 1, true)
            or n:find("arena", 1, true)
            or n:find("world", 1, true)
            or n:find("zone", 1, true)
            or n:find("stage", 1, true)
            or n:find("level", 1, true) then
            return node.Name .. " / " .. part.Name
        end
        node = node.Parent
    end
    return part:GetFullName()
end

local function scanMaps()
    table.clear(entries)
    local seen = {}

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("SpawnLocation") or (obj:IsA("BasePart") and isSpawnName(obj.Name)) then
            if obj:IsDescendantOf(Workspace) then
                local key = obj:GetFullName()
                if not seen[key] then
                    seen[key] = true
                    table.insert(entries, {
                        name = getMapLabel(obj),
                        target = obj
                    })
                end
            end
        end
    end

    table.sort(entries, function(a, b)
        return lower(a.name) < lower(b.name)
    end)
    return #entries
end

local GUI = Instance.new("ScreenGui")
GUI.Name = GUI_NAME
GUI.ResetOnSpawn = false
GUI.DisplayOrder = 1000
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.fromOffset(270, 310)
Main.Position = UDim2.new(0, 12, 0.25, 0)
Main.BackgroundColor3 = Color3.fromRGB(22, 25, 34)
Main.BorderSizePixel = 0
Main.Active = true
Main.Parent = GUI
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 10)

local Header = Instance.new("TextLabel")
Header.Size = UDim2.new(1, -44, 0, 34)
Header.Position = UDim2.fromOffset(10, 4)
Header.BackgroundTransparency = 1
Header.Text = "MAP TELEPORTER V1"
Header.TextColor3 = Color3.new(1, 1, 1)
Header.TextSize = 14
Header.Font = Enum.Font.GothamBold
Header.TextXAlignment = Enum.TextXAlignment.Left
Header.Parent = Main

local Hide = Instance.new("TextButton")
Hide.Size = UDim2.fromOffset(28, 26)
Hide.Position = UDim2.new(1, -34, 0, 7)
Hide.Text = "—"
Hide.TextColor3 = Color3.new(1, 1, 1)
Hide.BackgroundColor3 = Color3.fromRGB(65, 70, 85)
Hide.Font = Enum.Font.GothamBold
Hide.TextSize = 15
Hide.Parent = Main
Instance.new("UICorner", Hide).CornerRadius = UDim.new(0, 6)

local Status = Instance.new("TextLabel")
Status.Size = UDim2.new(1, -20, 0, 24)
Status.Position = UDim2.fromOffset(10, 40)
Status.BackgroundTransparency = 1
Status.Text = "Scanning map spawn points..."
Status.TextColor3 = Color3.fromRGB(190, 200, 215)
Status.TextSize = 11
Status.Font = Enum.Font.Gotham
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.Parent = Main

local Refresh = Instance.new("TextButton")
Refresh.Size = UDim2.new(1, -20, 0, 32)
Refresh.Position = UDim2.fromOffset(10, 66)
Refresh.Text = "RESCAN MAPS"
Refresh.TextColor3 = Color3.new(1, 1, 1)
Refresh.BackgroundColor3 = Color3.fromRGB(45, 105, 165)
Refresh.Font = Enum.Font.GothamBold
Refresh.TextSize = 12
Refresh.Parent = Main
Instance.new("UICorner", Refresh).CornerRadius = UDim.new(0, 7)

local List = Instance.new("ScrollingFrame")
List.Name = "MapList"
List.Size = UDim2.new(1, -20, 1, -112)
List.Position = UDim2.fromOffset(10, 106)
List.BackgroundColor3 = Color3.fromRGB(15, 18, 25)
List.BorderSizePixel = 0
List.ScrollBarThickness = 5
List.CanvasSize = UDim2.new()
List.AutomaticCanvasSize = Enum.AutomaticSize.Y
List.Parent = Main
Instance.new("UICorner", List).CornerRadius = UDim.new(0, 7)

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 5)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = List

local Padding = Instance.new("UIPadding")
Padding.PaddingTop = UDim.new(0, 6)
Padding.PaddingBottom = UDim.new(0, 6)
Padding.PaddingLeft = UDim.new(0, 6)
Padding.PaddingRight = UDim.new(0, 6)
Padding.Parent = List

local function clearButtons()
    for _, c in ipairs(buttonConnections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(buttonConnections)
    for _, child in ipairs(List:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
end

local function teleportTo(target)
    if not target or not target.Parent then
        Status.Text = "Spawn point no longer exists. Rescan."
        return
    end

    local character = Player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")

    if not root or not humanoid or humanoid.Health <= 0 then
        Status.Text = "Character unavailable or dead."
        return
    end

    local ok = pcall(function()
        pcall(function()
            Player:RequestStreamAroundAsync(target.Position)
        end)
        root.CFrame = target.CFrame + Vector3.new(0, 4, 0)
    end)

    Status.Text = ok and "Teleport requested (client-side)." or "Teleport failed."
end

local function refreshList()
    local count = scanMaps()
    clearButtons()

    for index, entry in ipairs(entries) do
        local button = Instance.new("TextButton")
        button.Name = "Map_" .. index
        button.Size = UDim2.new(1, -4, 0, 34)
        button.BackgroundColor3 = Color3.fromRGB(43, 49, 64)
        button.TextColor3 = Color3.new(1, 1, 1)
        button.Font = Enum.Font.Gotham
        button.TextSize = 11
        button.TextWrapped = true
        button.Text = entry.name
        button.LayoutOrder = index
        button.Parent = List
        Instance.new("UICorner", button).CornerRadius = UDim.new(0, 6)

        table.insert(buttonConnections, button.Activated:Connect(function()
            teleportTo(entry.target)
        end))
    end

    Status.Text = count > 0
        and (tostring(count) .. " spawn point(s) found. Tap a destination.")
        or "No recognizable spawn points found."
end

connect(Refresh.Activated, refreshList)

local Open = Instance.new("TextButton")
Open.Name = "MAP_OPEN"
Open.Size = UDim2.fromOffset(54, 42)
Open.Position = UDim2.new(0, 12, 0.25, 0)
Open.BackgroundColor3 = Color3.fromRGB(35, 125, 95)
Open.TextColor3 = Color3.new(1, 1, 1)
Open.Text = "MAP\nOPEN"
Open.TextSize = 11
Open.Font = Enum.Font.GothamBold
Open.Visible = false
Open.Active = true
Open.Parent = GUI
Instance.new("UICorner", Open).CornerRadius = UDim.new(0, 8)

connect(Hide.Activated, function()
    Main.Visible = false
    Open.Visible = true
end)

connect(Open.Activated, function()
    Main.Visible = true
    Open.Visible = false
end)

-- Drag the panel by its title area (touch or mouse).
local dragging = false
local dragInput, dragStart, startPosition

connect(Header.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragInput = input
        dragStart = input.Position
        startPosition = Main.Position
    end
end)

connect(UserInputService.InputChanged, function(input)
    if dragging and (input == dragInput
        or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(
            startPosition.X.Scale, startPosition.X.Offset + delta.X,
            startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
        )
    end
end)

connect(UserInputService.InputEnded, function(input)
    if input == dragInput
        or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
        dragInput = nil
    end
end)

local function cleanup()
    if not running then return end
    running = false
    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    for _, c in ipairs(buttonConnections) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(connections)
    table.clear(buttonConnections)
    if GUI and GUI.Parent then GUI:Destroy() end
    if _G.MAP_TELEPORTER_V1_CLEANUP == cleanup then
        _G.MAP_TELEPORTER_V1_CLEANUP = nil
    end
end

if _G.MAP_TELEPORTER_V1_CLEANUP then
    pcall(_G.MAP_TELEPORTER_V1_CLEANUP)
end
_G.MAP_TELEPORTER_V1_CLEANUP = cleanup
connect(GUI.Destroying, cleanup)

refreshList()
print("[Map Teleporter V1] Loaded. Spawn-point scan only; client-side movement.")
