-- ROBLOX FPS OPTIMIZER V25
-- ANDROID / DELTA CLIENT-SIDE VISUAL OPTIMIZER
-- V25: reliable free-drag FPS OPEN control on touch and mouse; V24 optimizer retained.
-- Local visual changes only. No server manipulation, network changes, or overclocking.

local VERSION = "V25"

if _G.FPS_V25_CLEANUP then pcall(_G.FPS_V25_CLEANUP) end
if _G.FPS_V23_CLEANUP then pcall(_G.FPS_V23_CLEANUP) end

if _G.FPS_V22_CLEANUP then pcall(_G.FPS_V22_CLEANUP) end
if _G.FPS_V21_CLEANUP then pcall(_G.FPS_V21_CLEANUP) end
if _G.FPS_V19_CLEANUP then pcall(_G.FPS_V19_CLEANUP) end
if _G.FPS_V18_CLEANUP then pcall(_G.FPS_V18_CLEANUP) end
if _G.FPS_V17_CLEANUP then pcall(_G.FPS_V17_CLEANUP) end
if _G.FPS_V16_CLEANUP then pcall(_G.FPS_V16_CLEANUP) end
if _G.FPS_V15_CLEANUP then pcall(_G.FPS_V15_CLEANUP) end
if _G.FPS_V14_CLEANUP then pcall(_G.FPS_V14_CLEANUP) end
if _G.FPS_V13_CLEANUP then pcall(_G.FPS_V13_CLEANUP) end
if _G.FPS_V12_CLEANUP then pcall(_G.FPS_V12_CLEANUP) end
if _G.FPS_V11_CLEANUP then pcall(_G.FPS_V11_CLEANUP) end
-- Clean up a previous V10 session when upgrading in-place.
if _G.FPS_V10_CLEANUP then pcall(_G.FPS_V10_CLEANUP) end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local Player = Players.LocalPlayer
if not Player then warn("[FPS V14] LocalPlayer unavailable."); return end
local PlayerGui = Player:WaitForChild("PlayerGui")

local Config = {
    Enabled = true,
    Auto = true,
    LowFPS = 30,
    TargetFPS = 50,
    SampleInterval = 1,
    Cooldown = 8,
    BatchSize = 35,
    BatchBudget = 0.0025,
    PauseFrameTime = 33.3,
    Shadows = true,
    Particles = true,
    PostEffects = true,
    SimplifyMaterials = true,
    HideTextures = true,
    RemoveAllTextureMaps = true,
    ReduceMotion = true,
    DisableVisualEffects = true,
    CleanVisuals = true,
    SmartCleaner = true,
    OptimizeTerrain = true,
    RemoveVegetation = true,
    CullOffscreen = true,
    CullInterval = 0.45,
    CullBatchSize = 32,
    MaxCullDistance = 450,
    CullOccluded = false, -- raycast occlusion is disabled by default to reduce streaming hitches
    GraphicsLevel = 1
}

local Data = {
    FPS = 0, AverageFPS = 0, FrameTime = 0, AverageFrameTime = 0,
    P95FrameTime = 0, Memory = -1, Ping = -1, Mode = "EXTREME",
    Status = "STARTING", Changed = 0, Scanned = 0, Queue = 0
}

local Original = setmetatable({}, {__mode = "k"})
local Tracked = setmetatable({}, {__mode = "k"})
local Pending = setmetatable({}, {__mode = "k"})
local Animators = setmetatable({}, {__mode = "k"})
local AnimationSweepElapsed = 0
local CullParts, CullPartSet = {}, setmetatable({}, {__mode = "k"})
local CullIndex, CullElapsed = 1, 0
local Connections = {}
local Running, ScanRunning = true, false
local LastSwitch = 0
local Frames, Elapsed, GuiElapsed = 0, 0, 0
local FpsSamples, FrameSamples = {}, {}
local FpsSampleIndex, FrameSampleIndex = 0, 0
local NearQueue, MidQueue, FarQueue = {}, {}, {}
local NearHead, NearTail, MidHead, MidTail, FarHead, FarTail = 1, 0, 1, 0, 1, 0
local QueueCount, PriorityTurn = 0, 0
local StreamParentPending = setmetatable({}, {__mode = "k"})
local StreamBurstUntil, StreamWindowStart, StreamWindowCount = 0, os.clock(), 0

local function connect(signal, callback)
    local ok, connection = pcall(function() return signal:Connect(callback) end)
    if ok and connection then
        table.insert(Connections, connection)
        return connection
    end
    return nil
end

local function save(obj, property)
    local values = Original[obj]
    if not values then values = {}; Original[obj] = values end
    if values[property] == nil then
        local ok, value = pcall(function() return obj[property] end)
        if ok then values[property] = value end
    end
end

local function apply(obj, property, value)
    local ok, current = pcall(function() return obj[property] end)
    if not ok or current == value then return end
    save(obj, property)
    local success = pcall(function() obj[property] = value end)
    if success then Data.Changed += 1 end
end

local function restore(obj, property)
    local values = Original[obj]
    if not values or values[property] == nil then return end
    pcall(function() obj[property] = values[property] end)
end

local function restoreAll()
    for obj, properties in pairs(Original) do
        for property, value in pairs(properties) do
            pcall(function() obj[property] = value end)
        end
    end
    Original = setmetatable({}, {__mode = "k"})
    Data.Changed = 0
end

local VegetationWords = {
    "tree", "trees", "grass", "foliage", "leaf", "leaves", "bush",
    "shrub", "plant", "flower", "fern", "weed", "palm", "pine",
    "oak", "sapling", "vegetation"
}

local function hasVegetationName(instance)
    local current = instance
    local depth = 0
    while current and current ~= Workspace and depth < 5 do
        local name = string.lower(current.Name)
        for i = 1, #VegetationWords do
            if string.find(name, VegetationWords[i], 1, true) then return true end
        end
        current = current.Parent
        depth += 1
    end
    return false
end

local function isGameplayObject(part)
    local current = part
    local depth = 0
    while current and current ~= Workspace and depth < 6 do
        if current:IsA("Tool") or current:IsA("Accessory") then return true end
        if current:IsA("Model") and current:FindFirstChildOfClass("Humanoid") then return true end
        for _, child in ipairs(current:GetChildren()) do
            if child:IsA("ProximityPrompt") or child:IsA("ClickDetector")
                or child:IsA("Seat") or child:IsA("VehicleSeat") then
                return true
            end
        end
        current = current.Parent
        depth += 1
    end
    return false
end

-- Reuse one RaycastParams object to keep the visibility test lightweight.
local OcclusionParams = RaycastParams.new()
OcclusionParams.FilterType = Enum.RaycastFilterType.Exclude
OcclusionParams.IgnoreWater = true
OcclusionParams.RespectCanCollide = false
local function refreshOcclusionFilter()
    OcclusionParams.FilterDescendantsInstances = Player.Character and {Player.Character} or {}
end
refreshOcclusionFilter()
connect(Player.CharacterAdded, function()
    task.defer(refreshOcclusionFilter)
end)

-- Center-ray occlusion is conservative: only solid, anchored geometry can
-- hide a static target. Dynamic/gameplay objects are not valid occluders.
local function isOccluded(part, camera)
    if not Config.CullOccluded then return false end
    local origin = camera.CFrame.Position
    local offset = part.Position - origin
    local distance = offset.Magnitude
    if distance <= 2 then return false end
    local ok, result = pcall(function()
        return Workspace:Raycast(origin, offset, OcclusionParams)
    end)
    if not ok or not result or result.Instance == part then return false end
    local margin = math.max(1.5, part.Size.Magnitude * 0.12)
    if result.Distance >= distance - margin then return false end

    local blocker = result.Instance
    if blocker:IsA("Terrain") then return true end
    if blocker:IsA("BasePart") and blocker.Anchored
        and blocker.Transparency < 0.95 and not isGameplayObject(blocker) then
        return true
    end
    return false
end

local function registerCullPart(part)
    if not CullPartSet[part] then
        CullPartSet[part] = true
        CullParts[#CullParts + 1] = part
    end
end

local function updateVegetation(part)
    if not part:IsA("BasePart") then return end
    if Config.CleanVisuals and Config.RemoveVegetation and hasVegetationName(part) then
        apply(part, "LocalTransparencyModifier", 1)
    else
        restore(part, "LocalTransparencyModifier")
    end
end

local function cullOffscreenPart(part, camera)
    if not part or not part.Parent or not part:IsA("BasePart") then return end
    if isGameplayObject(part) or not part.Anchored then
        restore(part, "LocalTransparencyModifier")
        return
    end
    if hasVegetationName(part) then
        if Config.Enabled and Config.CleanVisuals and Config.RemoveVegetation then
            apply(part, "LocalTransparencyModifier", 1)
        else
            restore(part, "LocalTransparencyModifier")
        end
        return
    end
    if not Config.Enabled or not Config.CleanVisuals or not Config.CullOffscreen then
        restore(part, "LocalTransparencyModifier")
        return
    end

    local viewport = camera.ViewportSize
    local relative = camera.CFrame:PointToObjectSpace(part.Position)
    local depth = -relative.Z
    local radius = part.Size.Magnitude * 0.5
    local shouldHide = depth < -radius or depth > Config.MaxCullDistance

    if not shouldHide and depth > 0 then
        local point, onScreen = camera:WorldToViewportPoint(part.Position)
        local focal = viewport.Y / (2 * math.tan(math.rad(camera.FieldOfView) * 0.5))
        local projectedRadius = radius * focal / math.max(depth, 1)
        local marginX = projectedRadius + 8
        local marginY = projectedRadius + 8
        shouldHide = point.X + marginX < 0 or point.X - marginX > viewport.X
            or point.Y + marginY < 0 or point.Y - marginY > viewport.Y
        if onScreen then shouldHide = false end
    end

    -- Only raycast targets whose center is on-screen and within range.
    if not shouldHide and depth > 0 and depth <= Config.MaxCullDistance then
        local point, onScreen = camera:WorldToViewportPoint(part.Position)
        if onScreen then
            shouldHide = isOccluded(part, camera)
        end
    end

    if shouldHide then
        apply(part, "LocalTransparencyModifier", 1)
    else
        restore(part, "LocalTransparencyModifier")
    end
end

local function optimizeObject(obj)
    if not Config.Enabled or not obj or not obj.Parent then return end
    local tier = Config.GraphicsLevel

    if obj:IsA("BasePart") then
        registerCullPart(obj)
        updateVegetation(obj)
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
            apply(obj, "RenderFidelity", Enum.RenderFidelity.Performance)
        else
            restore(obj, "RenderFidelity")
        end
    end

    -- V18: suppress textures used by effects and image-based UI as well.
    if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
        if Config.CleanVisuals then apply(obj, "ImageTransparency", 1) else restore(obj, "ImageTransparency") end
    end
    if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
        if Config.CleanVisuals then apply(obj, "Texture", "") else restore(obj, "Texture") end
    end

    -- Stop currently playing skeletal animations. The periodic sweep below
    -- catches tracks that game scripts restart after the first scan.
    if obj:IsA("Animator") then
        Animators[obj] = true
        if Config.CleanVisuals then
            pcall(function()
                for _, track in ipairs(obj:GetPlayingAnimationTracks()) do track:Stop(0) end
            end)
        end
    end

    -- Maximum reversible visual-effect removal. Disable render-only effects,
    -- but never destroy instances or disable scripts/gameplay systems.
    local effect = obj:IsA("ParticleEmitter") or obj:IsA("Trail")
        or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire")
        or obj:IsA("Sparkles") or obj:IsA("PostEffect")
        or obj:IsA("Highlight")
    if effect then
        if Config.DisableVisualEffects and Config.CleanVisuals then
            apply(obj, "Enabled", false)
        else
            restore(obj, "Enabled")
        end
    end

    -- Keep light sources active so lighting can still communicate gameplay state.
    if obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
        if Config.SmartCleaner and Config.CleanVisuals then
            apply(obj, "Shadows", false)
        else
            restore(obj, "Shadows")
        end
    end

    -- Hide decal/texture instances without deleting them.
    if obj:IsA("Decal") or obj:IsA("Texture") then
        if Config.HideTextures and Config.CleanVisuals then
            apply(obj, "Transparency", 1)
        else
            restore(obj, "Transparency")
        end
    end

    -- Remove texture maps from surface appearances and mesh objects locally.
    if obj:IsA("SurfaceAppearance") and Config.RemoveAllTextureMaps then
        local maps = {"ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap"}
        for i = 1, #maps do
            local property = maps[i]
            if Config.CleanVisuals then apply(obj, property, "") else restore(obj, property) end
        end
    end
    if obj:IsA("MeshPart") and Config.RemoveAllTextureMaps then
        if Config.CleanVisuals then apply(obj, "TextureID", "") else restore(obj, "TextureID") end
    end
    if obj:IsA("SpecialMesh") and Config.RemoveAllTextureMaps then
        if Config.CleanVisuals then apply(obj, "TextureId", "") else restore(obj, "TextureId") end
    end

    -- Skybox images are texture assets too; blank each face reversibly.
    if obj:IsA("Sky") and Config.RemoveAllTextureMaps then
        local skyMaps = {"SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId"}
        for i = 1, #skyMaps do
            local property = skyMaps[i]
            if Config.CleanVisuals then apply(obj, property, "") else restore(obj, property) end
        end
    end

    if obj:IsA("Clouds") then
        if Config.CleanVisuals and Config.ReduceMotion then apply(obj, "Enabled", false) else restore(obj, "Enabled") end
    end

    if obj:IsA("Atmosphere") then
        if Config.CleanVisuals then
            apply(obj, "Density", 0); apply(obj, "Haze", 0); apply(obj, "Glare", 0)
        else
            restore(obj, "Density"); restore(obj, "Haze"); restore(obj, "Glare")
        end
    end

    -- Stop decorative video playback; this does not affect game scripts or audio.
    if obj:IsA("VideoFrame") then
        if Config.ReduceMotion and Config.CleanVisuals then
            apply(obj, "Playing", false)
        else
            restore(obj, "Playing")
        end
    end
end

local function optimizeGlobalSettings()
    if not Config.Enabled then return end
    if Config.Shadows and Config.GraphicsLevel <= 2 then
        apply(Lighting, "GlobalShadows", false)
    else
        restore(Lighting, "GlobalShadows")
    end

    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        if Config.OptimizeTerrain and Config.CleanVisuals then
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
        local clouds = terrain:FindFirstChildOfClass("Clouds")
        if clouds then
            if Config.CleanVisuals and Config.ReduceMotion then apply(clouds, "Enabled", false)
            else restore(clouds, "Enabled") end
        end
    end

    -- Flatten atmospheric post-processing while preserving the Atmosphere instance.
    local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
    if atmosphere then
        if Config.CleanVisuals then
            apply(atmosphere, "Density", 0)
            apply(atmosphere, "Haze", 0)
            apply(atmosphere, "Glare", 0)
        else
            restore(atmosphere, "Density")
            restore(atmosphere, "Haze")
            restore(atmosphere, "Glare")
        end
    end
end

-- Three FIFO lanes avoid sorting the full world queue on every update.
-- Nearby work is preferred, while weighted turns prevent distant starvation.
local function objectWorldPosition(obj)
    local ok, position = pcall(function()
        if obj:IsA("BasePart") then return obj.Position end
        if obj:IsA("Attachment") then return obj.WorldPosition end
        if obj:IsA("Model") then return obj:GetPivot().Position end
        return nil
    end)
    if ok and typeof(position) == "Vector3" then return position end
    return nil
end

local function classifyPriority(obj, cameraPosition)
    local position = objectWorldPosition(obj)
    if not position or not cameraPosition then return "mid" end
    local distance = (position - cameraPosition).Magnitude
    if distance <= 110 then return "near" end
    if distance <= 350 then return "mid" end
    return "far"
end

local function pushPriority(record, lane)
    if lane == "near" then
        NearTail += 1; NearQueue[NearTail] = record
    elseif lane == "far" then
        FarTail += 1; FarQueue[FarTail] = record
    else
        MidTail += 1; MidQueue[MidTail] = record
    end
    QueueCount += 1
end

local function enqueue(obj, force)
    if not obj or Pending[obj] then return end
    if not force and Tracked[obj] then return end
    Pending[obj] = true
    local camera = Workspace.CurrentCamera
    local cameraPosition = camera and camera.CFrame.Position or nil
    pushPriority({Object = obj, CameraPosition = cameraPosition},
        classifyPriority(obj, cameraPosition))
end

local function enqueueTracked()
    for obj in pairs(Tracked) do
        if obj and obj.Parent then enqueue(obj, true) end
    end
end

local function popLane(lane)
    if lane == "near" and NearHead <= NearTail then
        local item = NearQueue[NearHead]; NearQueue[NearHead] = nil; NearHead += 1
        return item
    elseif lane == "mid" and MidHead <= MidTail then
        local item = MidQueue[MidHead]; MidQueue[MidHead] = nil; MidHead += 1
        return item
    elseif lane == "far" and FarHead <= FarTail then
        local item = FarQueue[FarHead]; FarQueue[FarHead] = nil; FarHead += 1
        return item
    end
    return nil
end

local function popPriority()
    if QueueCount <= 0 then return nil end
    -- Six near turns, three mid turns, one far turn per ten-item cycle.
    local slot = PriorityTurn % 10 + 1
    PriorityTurn += 1
    local preferred = slot <= 6 and "near" or (slot <= 9 and "mid" or "far")
    local record = popLane(preferred)
    if not record then record = popLane("near") end
    if not record then record = popLane("mid") end
    if not record then record = popLane("far") end
    if record then QueueCount -= 1 end
    return record
end

local function compactLane(queue, head, tail)
    if head > 500 and head > tail / 2 then
        local fresh = {}
        for i = head, tail do
            if queue[i] then fresh[#fresh + 1] = queue[i] end
        end
        return fresh, 1, #fresh
    elseif head > tail then
        return {}, 1, 0
    end
    return queue, head, tail
end

local function compactQueues()
    NearQueue, NearHead, NearTail = compactLane(NearQueue, NearHead, NearTail)
    MidQueue, MidHead, MidTail = compactLane(MidQueue, MidHead, MidTail)
    FarQueue, FarHead, FarTail = compactLane(FarQueue, FarHead, FarTail)
end

local function startWorker()
    if ScanRunning or not Running then return end
    ScanRunning = true
    task.spawn(function()
        while Running and QueueCount > 0 do
            if not Config.Enabled then
                task.wait(0.1)
            else
                -- Back off when the client is already missing frames. This keeps
                -- background scanning from competing aggressively with rendering.
                if Data.FrameTime >= Config.PauseFrameTime then
                    task.wait(0.12)
                end
                local now = os.clock()
                local frameMs = Data.FrameTime
                local batchSize = Config.BatchSize
                local batchBudget = Config.BatchBudget
                -- A newly streamed region can add hundreds of instances at once.
                -- Back off aggressively during that burst so rendering gets CPU time.
                if now < StreamBurstUntil then
                    batchSize, batchBudget = 3, 0.00035
                    task.wait(0.06)
                elseif frameMs >= 33 then
                    batchSize, batchBudget = 2, 0.00025
                    task.wait(0.10)
                elseif frameMs >= 25 then
                    batchSize, batchBudget = 5, 0.00055
                elseif frameMs >= 18 then
                    batchSize, batchBudget = 10, 0.0010
                end
                local started = os.clock()
                local processed = 0
                while QueueCount > 0
                    and processed < batchSize
                    and (os.clock() - started) < batchBudget do
                    local record = popPriority()
                    local obj = record and record.Object or nil
                    if obj and obj.Parent then
                        local camera = Workspace.CurrentCamera
                        local cameraPosition = camera and camera.CFrame.Position or nil
                        -- Refresh stale priorities after substantial player movement.
                        if cameraPosition and record.CameraPosition
                            and (cameraPosition - record.CameraPosition).Magnitude >= 96 then
                            record.CameraPosition = cameraPosition
                            pushPriority(record, classifyPriority(obj, cameraPosition))
                        else
                            Pending[obj] = nil
                            pcall(function()
                                optimizeObject(obj)
                                Tracked[obj] = true
                                local children = obj:GetChildren()
                                for i = 1, #children do enqueue(children[i], false) end
                            end)
                            Data.Scanned += 1
                        end
                    elseif obj then
                        Pending[obj] = nil
                    end
                    processed += 1
                end
                Data.Queue = QueueCount
                compactQueues()
                if processed == 0 then task.wait(0.05) else task.wait() end
            end
        end
        ScanRunning = false
        Data.Queue = 0
    end)
end

-- Fast-start pass: optimize the local scene around the camera before the
-- background world traversal begins. The bounded overlap query avoids a full
-- Workspace:GetDescendants() freeze on large maps.
local ImmediateOverlap = OverlapParams.new()
ImmediateOverlap.FilterType = Enum.RaycastFilterType.Exclude
ImmediateOverlap.RespectCanCollide = false
ImmediateOverlap.MaxParts = 240

local function runImmediatePass()
    local camera = Workspace.CurrentCamera
    if not camera then return end
    ImmediateOverlap.FilterDescendantsInstances = Player.Character and {Player.Character} or {}
    optimizeGlobalSettings()

    local ok, nearby = pcall(function()
        return Workspace:GetPartBoundsInRadius(camera.CFrame.Position, 180, ImmediateOverlap)
    end)
    if not ok or not nearby then return end

    -- Avoid spending startup time on dozens of raycasts; first apply the
    -- visual cleanup and cheap frustum/distance checks, then enable occlusion.
    local previousOcclusion = Config.CullOccluded
    Config.CullOccluded = false
    local processed = 0
    for _, part in ipairs(nearby) do
        if processed >= ImmediateOverlap.MaxParts then break end
        if part and part.Parent and part:IsA("BasePart") then
            local success = pcall(function()
                optimizeObject(part)
                Tracked[part] = true
                cullOffscreenPart(part, camera)
                processed += 1

                -- Do not call GetDescendants() here: it allocates a full subtree
                -- snapshot and can hitch on dense streamed structures. The
                -- incremental worker below will visit children in small batches.
            end)
        end
    end
    Config.CullOccluded = previousOcclusion
    Data.Scanned += processed
    Data.Status = "FAST START"
end

local function beginScan()
    if not Running or not Config.Enabled then return end
    -- Apply nearby optimizations synchronously, then queue the rest of the map.
    runImmediatePass()
    -- Workspace and Lighting are service roots with no Parent. Queue their
    -- children directly; tracked nearby objects are skipped during traversal.
    for _, obj in ipairs(Workspace:GetChildren()) do enqueue(obj, false) end
    for _, obj in ipairs(Lighting:GetChildren()) do enqueue(obj, false) end
    optimizeGlobalSettings()
    startWorker()
end

-- DescendantAdded can fire once for every object in a streamed subtree.
-- Defer one direct-child snapshot per parent per scheduler turn instead of
-- enqueueing every event independently. Already tracked children are ignored
-- by enqueue(), while a pending ancestor will discover its children itself.
local function onDescendantStreamed(obj)
    if not Config.Enabled or not obj then return end
    local now = os.clock()
    if now - StreamWindowStart > 0.75 then
        StreamWindowStart, StreamWindowCount = now, 0
    end
    StreamWindowCount += 1
    if StreamWindowCount >= 18 then
        StreamBurstUntil = math.max(StreamBurstUntil, now + 2.0)
        Data.Status = "STREAM LOAD - THROTTLED"
    end

    local parent = obj.Parent
    if not parent or StreamParentPending[parent] then return end
    StreamParentPending[parent] = true
    task.defer(function()
        StreamParentPending[parent] = nil
        if not Running or not Config.Enabled then return end
        if parent ~= Workspace and parent ~= Lighting and not parent.Parent then return end

        -- If a queued ancestor has not been traversed yet, it will collect
        -- these descendants when the worker reaches it.
        local ancestor = parent
        local depth = 0
        while ancestor and ancestor ~= Workspace and ancestor ~= Lighting and depth < 8 do
            if Pending[ancestor] then return end
            ancestor = ancestor.Parent
            depth += 1
        end

        local ok, children = pcall(function() return parent:GetChildren() end)
        if ok and children then
            for i = 1, #children do
                enqueue(children[i], false)
            end
        else
            enqueue(obj, false)
        end
        startWorker()
    end)
end
connect(Workspace.DescendantAdded, onDescendantStreamed)
connect(Lighting.DescendantAdded, onDescendantStreamed)

local QualityService, OriginalQuality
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
    tier = math.clamp(math.floor(tier), 1, 3)
    Config.GraphicsLevel = tier
    Data.Mode = ({[1] = "EXTREME", [2] = "BALANCED", [3] = "QUALITY"})[tier]
    setQuality(tier)
    optimizeGlobalSettings()
    enqueueTracked()
    startWorker()
end

local function getMemory()
    local ok, value = pcall(function() return Stats:GetTotalMemoryUsageMb() end)
    if ok and type(value) == "number" then return value end
    return -1
end

local function getPing()
    local ok, value = pcall(function()
        return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and type(value) == "number" then return value end
    return -1
end

local function average(values)
    if #values == 0 then return 0 end
    local sum = 0
    for i = 1, #values do sum += values[i] end
    return sum / #values
end

local function percentile95(values)
    if #values == 0 then return 0 end
    local sorted = table.clone(values)
    table.sort(sorted)
    return sorted[math.max(1, math.ceil(#sorted * 0.95))]
end

connect(RunService.Heartbeat, function(dt)
    if not Running then return end
    CullElapsed += dt
    if CullElapsed >= Config.CullInterval then
        CullElapsed = 0
        local now = os.clock()
        local camera = Workspace.CurrentCamera
        local cullBudget = 12
        if now < StreamBurstUntil or Data.FrameTime >= 25 then
            cullBudget = 0
        elseif Data.FrameTime >= 18 then
            cullBudget = 4
        end
        if camera and #CullParts > 0 then
            local processed = 0
            while processed < math.min(Config.CullBatchSize, cullBudget) and #CullParts > 0 do
                if CullIndex > #CullParts then
                    local compacted = {}
                    for _, existing in ipairs(CullParts) do
                        if existing and existing.Parent then
                            compacted[#compacted + 1] = existing
                        elseif existing then
                            CullPartSet[existing] = nil
                        end
                    end
                    CullParts = compacted
                    CullIndex = 1
                    if #CullParts == 0 then break end
                end
                local part = CullParts[CullIndex]
                CullIndex += 1
                if part and part.Parent then
                    pcall(function() cullOffscreenPart(part, camera) end)
                end
                processed += 1
                if processed >= #CullParts then break end
            end
        end
    end
    if not Config.Enabled or not Config.CleanVisuals then return end
    AnimationSweepElapsed += dt
    if AnimationSweepElapsed < 0.75 then return end
    AnimationSweepElapsed = 0
    for animator in pairs(Animators) do
        if animator and animator.Parent then
            pcall(function()
                for _, track in ipairs(animator:GetPlayingAnimationTracks()) do track:Stop(0) end
            end)
        else
            Animators[animator] = nil
        end
    end
end)

connect(RunService.RenderStepped, function(dt)
    if not Running then return end
    Frames += 1
    Elapsed += dt
    Data.FrameTime = dt * 1000
    FrameSampleIndex = FrameSampleIndex % 60 + 1
    FrameSamples[FrameSampleIndex] = Data.FrameTime

    if Elapsed >= Config.SampleInterval then
        Data.FPS = math.floor(Frames / Elapsed + 0.5)
        FpsSampleIndex = FpsSampleIndex % 10 + 1
        FpsSamples[FpsSampleIndex] = Data.FPS
        Data.AverageFPS = math.floor(average(FpsSamples) + 0.5)
        Data.AverageFrameTime = average(FrameSamples)
        Data.P95FrameTime = percentile95(FrameSamples)
        Frames, Elapsed = 0, 0
        Data.Memory, Data.Ping = getMemory(), getPing()

        if Config.Enabled and Config.Auto then
            local now = os.clock()
            if now - LastSwitch >= Config.Cooldown then
                if Data.AverageFPS < Config.LowFPS and Config.GraphicsLevel ~= 1 then
                    setTier(1); LastSwitch = now
                elseif Data.AverageFPS < Config.TargetFPS and Config.GraphicsLevel == 3 then
                    setTier(2); LastSwitch = now
                end
            end
        end

        if Data.AverageFPS < 25 or Data.P95FrameTime > 50 then
            Data.Status = "HIGH FRAME DROPS"
        elseif Data.AverageFPS < 45 then
            Data.Status = "MODERATE"
        else
            Data.Status = "STABLE"
        end
    end
end)

local oldGui = PlayerGui:FindFirstChild("FPS_V25_GUI")
if oldGui then oldGui:Destroy() end
local GUI = Instance.new("ScreenGui")
GUI.Name = "FPS_V25_GUI"
GUI.ResetOnSpawn = false
GUI.DisplayOrder = 999
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Name = "Main"
Main.Size = UDim2.fromOffset(286, 348)
Main.Position = UDim2.new(0, 12, 0.2, 0)
Main.BackgroundColor3 = Color3.fromRGB(20, 23, 31)
Main.BorderSizePixel = 0
Main.Active = true
Main.Parent = GUI
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 12)

local UIScale = Instance.new("UIScale")
UIScale.Parent = Main
local function updateScale()
    local camera = Workspace.CurrentCamera
    if not camera then return end
    local width = camera.ViewportSize.X
    UIScale.Scale = math.clamp(width / 390, 0.78, 1)
end
updateScale()
if Workspace.CurrentCamera then
    connect(Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), updateScale)
end

local function makeLabel(text, y, height, size)
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -20, 0, height or 22)
    label.Position = UDim2.fromOffset(10, y)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.new(1, 1, 1)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Font = Enum.Font.GothamBold
    label.TextSize = size or 12
    label.Text = text
    label.Parent = Main
    return label
end

local Header = makeLabel("FPS OPTIMIZER V24  [DRAG]", 6, 26, 13)
local FPSLabel = makeLabel("FPS: -- | AVG: --", 36, 20, 11)
local FrameLabel = makeLabel("FRAME: -- | AVG: -- | P95: --", 57, 20, 10)
local ResourceLabel = makeLabel("MEM: -- | PING: --", 78, 20, 11)
local ModeLabel = makeLabel("MODE: EXTREME | STATUS: STARTING", 99, 20, 10)
local ChangesLabel = makeLabel("CHANGES: 0 | SCANNED: 0 | QUEUE: 0", 120, 20, 10)

local function makeButton(text, y, color)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -20, 0, 34)
    button.Position = UDim2.fromOffset(10, y)
    button.BackgroundColor3 = color
    button.TextColor3 = Color3.new(1, 1, 1)
    button.Font = Enum.Font.GothamBold
    button.TextSize = 13
    button.Text = text
    button.AutoButtonColor = true
    button.Parent = Main
    Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
    return button
end

local BoostButton = makeButton("BOOST: ON", 153, Color3.fromRGB(25, 145, 85))
local AutoButton = makeButton("AUTO: ON", 190, Color3.fromRGB(45, 95, 165))
local ModeButton = makeButton("GRAPHICS MODE", 227, Color3.fromRGB(95, 80, 160))
local CleanButton = makeButton("CLEAN VISUALS: ON", 264, Color3.fromRGB(35, 125, 125))
local RestoreButton = makeButton("RESTORE SETTINGS", 301, Color3.fromRGB(125, 75, 55))

-- Hide the full panel without stopping optimization. A small reopen control stays visible.
local HideButton = Instance.new("TextButton")
HideButton.Name = "HidePanel"
HideButton.Size = UDim2.fromOffset(28, 24)
HideButton.Position = UDim2.new(1, -36, 0, 7)
HideButton.BackgroundColor3 = Color3.fromRGB(65, 70, 85)
HideButton.TextColor3 = Color3.new(1, 1, 1)
HideButton.Font = Enum.Font.GothamBold
HideButton.TextSize = 16
HideButton.Text = "—"
HideButton.Parent = Main
Instance.new("UICorner", HideButton).CornerRadius = UDim.new(0, 6)

local ShowButton = Instance.new("TextButton")
ShowButton.Name = "ShowPanel"
ShowButton.Size = UDim2.fromOffset(46, 42)
ShowButton.Position = UDim2.new(0, 12, 0.2, 0)
ShowButton.BackgroundColor3 = Color3.fromRGB(25, 145, 85)
ShowButton.TextColor3 = Color3.new(1, 1, 1)
ShowButton.Font = Enum.Font.GothamBold
ShowButton.TextSize = 12
ShowButton.Text = "FPS\nOPEN"
ShowButton.Visible = false
ShowButton.Active = true
ShowButton.Parent = GUI
Instance.new("UICorner", ShowButton).CornerRadius = UDim.new(0, 9)

connect(HideButton.Activated, function()
    Main.Visible = false
    ShowButton.Visible = true
end)

-- V25: freely draggable FPS OPEN button (Android touch + mouse).
-- The button remains on-screen, follows the active pointer, and a drag never
-- triggers the reopen action. The optimizer itself is unchanged.
local showDragging = false
local showDragInput = nil
local showDragStart = nil
local showStartPosition = nil
local showMoved = false
local suppressShowClick = false

local function moveShowButton(pointerPosition)
    if not showDragging or not showDragStart or not showStartPosition then return end
    local delta = pointerPosition - showDragStart
    if math.abs(delta.X) + math.abs(delta.Y) > 6 then showMoved = true end

    local camera = Workspace.CurrentCamera
    local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
    local buttonSize = ShowButton.AbsoluteSize
    local maxX = math.max(0, viewport.X - buttonSize.X)
    local maxY = math.max(0, viewport.Y - buttonSize.Y)
    local x = math.clamp(showStartPosition.X.Offset + delta.X, 0, maxX)
    local y = math.clamp(showStartPosition.Y.Offset + delta.Y, 0, maxY)
    ShowButton.Position = UDim2.fromOffset(x, y)
end

connect(ShowButton.InputBegan, function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch
        and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
    showDragging = true
    showMoved = false
    suppressShowClick = false
    showDragInput = input
    showDragStart = input.Position
    showStartPosition = ShowButton.Position
end)

connect(UserInputService.InputChanged, function(input)
    if not showDragging then return end
    if input == showDragInput
        or (showDragInput and showDragInput.UserInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseMovement) then
        moveShowButton(input.Position)
    end
end)

connect(UserInputService.InputEnded, function(input)
    if not showDragging or not showDragInput then return end
    local isTouchRelease = showDragInput.UserInputType == Enum.UserInputType.Touch
        and input == showDragInput
    local isMouseRelease = showDragInput.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1
    if isTouchRelease or isMouseRelease then
        showDragging = false
        suppressShowClick = showMoved
        showDragInput = nil
        showDragStart = nil
        showStartPosition = nil
    end
end)

connect(ShowButton.Activated, function()
    if suppressShowClick then
        suppressShowClick = false
        return
    end
    Main.Visible = true
    ShowButton.Visible = false
end)

connect(BoostButton.Activated, function()
    Config.Enabled = not Config.Enabled
    if Config.Enabled then
        BoostButton.Text = "BOOST: ON"
        BoostButton.BackgroundColor3 = Color3.fromRGB(25, 145, 85)
        Data.Status = "OPTIMIZING"
        beginScan()
    else
        restoreAll()
        if QualityService and OriginalQuality then
            pcall(function() QualityService.SavedQualityLevel = OriginalQuality end)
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
        and Color3.fromRGB(45, 95, 165) or Color3.fromRGB(90, 90, 90)
end)

connect(ModeButton.Activated, function()
    Config.Auto = false
    AutoButton.Text = "AUTO: OFF"
    AutoButton.BackgroundColor3 = Color3.fromRGB(90, 90, 90)
    if Config.Enabled then setTier(Config.GraphicsLevel % 3 + 1) end
end)

connect(CleanButton.Activated, function()
    Config.CleanVisuals = not Config.CleanVisuals
    CleanButton.Text = Config.CleanVisuals and "CLEAN VISUALS: ON" or "CLEAN VISUALS: OFF"
    CleanButton.BackgroundColor3 = Config.CleanVisuals
        and Color3.fromRGB(35, 125, 125) or Color3.fromRGB(90, 90, 90)
    if Config.Enabled then
        optimizeGlobalSettings()
        enqueueTracked()
        startWorker()
    end
end)

connect(RestoreButton.Activated, function()
    restoreAll()
    if QualityService and OriginalQuality then
        pcall(function() QualityService.SavedQualityLevel = OriginalQuality end)
    end
    Config.Enabled = false
    BoostButton.Text = "BOOST: OFF"
    BoostButton.BackgroundColor3 = Color3.fromRGB(165, 50, 50)
    Data.Status = "RESTORED"
end)

connect(RunService.Heartbeat, function(dt)
    GuiElapsed += dt
    if GuiElapsed < 0.35 then return end
    GuiElapsed = 0
    if not GUI.Parent then return end
    FPSLabel.Text = string.format("FPS: %d | AVG: %d", Data.FPS, Data.AverageFPS)
    FrameLabel.Text = string.format("FRAME: %.1f | AVG: %.1f | P95: %.1f ms",
        Data.FrameTime, Data.AverageFrameTime, Data.P95FrameTime)
    ResourceLabel.Text = (Data.Memory >= 0 and string.format("MEM: %.0f MB", Data.Memory) or "MEM: N/A")
        .. " | " .. (Data.Ping >= 0 and string.format("PING: %.0f ms", Data.Ping) or "PING: N/A")
    ModeLabel.Text = "MODE: " .. Data.Mode .. " | " .. Data.Status
    ChangesLabel.Text = string.format("CHANGES: %d | SCANNED: %d | QUEUE: %d",
        Data.Changed, Data.Scanned, Data.Queue)
end)

-- Drag from the title area only so touch input on buttons remains reliable.
local dragging, dragStart, startPosition = false, nil, nil
connect(Header.InputBegan, function(input)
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
        Main.Position = UDim2.new(startPosition.X.Scale,
            startPosition.X.Offset + delta.X, startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y)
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
        pcall(function() QualityService.SavedQualityLevel = OriginalQuality end)
    end
    for _, connection in ipairs(Connections) do
        pcall(function() connection:Disconnect() end)
    end
    Connections = {}
    if GUI and GUI.Parent then GUI:Destroy() end
    if _G.FPS_V25_CLEANUP == cleanup then _G.FPS_V25_CLEANUP = nil end
end

_G.FPS_V25_CLEANUP = cleanup
connect(GUI.Destroying, cleanup)
setQuality(1)
Data.Mode = "EXTREME"
Data.Status = "OPTIMIZING"
beginScan()

print("================================")
print(" ROBLOX FPS OPTIMIZER V25")
print(" ANDROID / DELTA CLIENT")
print(" STREAM EVENT COALESCING / ADAPTIVE QUEUE")
print(" INCREMENTAL MAP OPTIMIZER")
print(" REVERSIBLE VISUAL CLEANUP")
print(" INITIALIZED")
print("================================")
