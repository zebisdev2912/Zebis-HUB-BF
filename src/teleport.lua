-- Teleport: Di chuyển thông minh (Heartbeat Adaptive Stepper, Chọn Bay / Đi Thuyền Noclip Cân Bằng, Cổng Sea 2/3, Temple/Submerged/Mirror, Bypass TP, LoD Island, Waypoints)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local lp = Players.LocalPlayer
local TP = {}
TP._moving = false
TP._activeTween = nil
TP._noclipConn = nil
TP._lodTag = nil
TP._boatTaskId = 0
TP._lastCall = 0
TP._lastTP = 0
TP._lastCF = nil
TP.bypassEnabled = false
TP.tweenSpeed = 325
TP.boatSpeed = 420
TP.moveMode = "Bay (Tween)" -- "Bay (Tween)" hoặc "Đi thuyền (Boat)"

-- Bộ điều tốc chống giật lùi (Adaptive Speed Cap)
local speedState = {
    cap = 350,
    nextRaise = 0,
}

-- Cổng dịch chuyển nhanh Sea 2 & Sea 3
local PORTALS = {
    Sea2 = {
        { name = "Swan Room", pos = Vector3.new(2284.91, 15.15, 905.48) },
        { name = "Mansion (Sea 2)", pos = Vector3.new(-288.46, 306.13, 597.99) },
        { name = "Ghost Ship", pos = Vector3.new(-6508.55, 89.03, -132.83) },
        { name = "Ghost Ship Exit", pos = Vector3.new(923.21, 126.97, 32852.83) },
    },
    Sea3 = {
        { name = "Mansion (Turtle)", pos = Vector3.new(-12471.16, 374.94, -7551.67) },
        { name = "Hydra Island", pos = Vector3.new(5661.53, 1013.35, -334.96) },
        { name = "Castle on the Sea", pos = Vector3.new(-5083.26, 314.60, -3175.67) },
        { name = "Temple of Time", pos = Vector3.new(28286.35, 14895.30, 102.62) },
    }
}

-- Bến cảng NPC Boat Dealer dự phòng theo từng Sea
local BOAT_DEALERS = {
    Sea1 = {
        Vector3.new(1041, 16, 1450),     -- Starter Pirate
        Vector3.new(-2575, 7, 2070),     -- Starter Marine
        Vector3.new(-1612, 12, 320),     -- Jungle
        Vector3.new(-1150, 5, 3860),     -- Pirate Village
        Vector3.new(-625, 8, 1550),      -- Middle Town
        Vector3.new(-4920, 20, 4290),    -- Marine Fortress
        Vector3.new(4880, 6, 760),       -- Prison
        Vector3.new(-1440, 7, -2820),    -- Colosseum
        Vector3.new(5130, 6, 4120),      -- Fountain City
    },
    Sea2 = {
        Vector3.new(-35, 18, 2930),      -- Kingdom of Rose (Bến cảng chính)
        Vector3.new(-1005, 15, 1420),    -- Kingdom of Rose (Bến phụ)
        Vector3.new(-2440, 18, -3250),   -- Green Zone
        Vector3.new(-6030, 15, -5100),   -- Hot and Cold
        Vector3.new(-3040, 18, -10100),  -- Forgotten Island
    },
    Sea3 = {
        Vector3.new(-290, 20, 5420),     -- Port Town
        Vector3.new(5230, 20, -420),     -- Hydra Island
        Vector3.new(-5075, 20, -2450),   -- Castle on the Sea
        Vector3.new(-13250, 20, -7600),  -- Floating Turtle
        Vector3.new(-9520, 20, 5820),    -- Haunted Castle
        Vector3.new(-2120, 20, -10220),  -- Sea of Treats
        Vector3.new(-16220, 15, 460),    -- Tiki Outpost
    },
}

TP.ISLANDS = {
    -- SEA 1
    { name = "Starter Pirate", sea = "Sea1", cf = CFrame.new(1071, 16, 1426) },
    { name = "Starter Marine", sea = "Sea1", cf = CFrame.new(-2573, 7, 2046) },
    { name = "Jungle", sea = "Sea1", cf = CFrame.new(-1612, 37, 149) },
    { name = "Pirate Village", sea = "Sea1", cf = CFrame.new(-1181, 5, 3803) },
    { name = "Desert", sea = "Sea1", cf = CFrame.new(944, 21, 4373) },
    { name = "Frozen Village", sea = "Sea1", cf = CFrame.new(1347, 104, -1319) },
    { name = "Middle Town", sea = "Sea1", cf = CFrame.new(-655, 8, 1436) },
    { name = "Marine Fortress", sea = "Sea1", cf = CFrame.new(-4914, 51, 4281) },
    { name = "Skylands (Lower)", sea = "Sea1", cf = CFrame.new(-4607, 872, -1667) },
    { name = "Skylands (Upper)", sea = "Sea1", cf = CFrame.new(-7894, 5547, -380) },
    { name = "Prison", sea = "Sea1", cf = CFrame.new(4875, 6, 734) },
    { name = "Colosseum", sea = "Sea1", cf = CFrame.new(-1427, 7, -2792) },
    { name = "Magma Village", sea = "Sea1", cf = CFrame.new(-5247, 12, 8504) },
    { name = "Underwater City", sea = "Sea1", cf = CFrame.new(61163, 11, 1819) },
    { name = "Fountain City", sea = "Sea1", cf = CFrame.new(5127, 59, 4105) },
    -- SEA 2
    { name = "Kingdom of Rose", sea = "Sea2", cf = CFrame.new(-428, 73, 1835) },
    { name = "Cafe", sea = "Sea2", cf = CFrame.new(-385, 73, 297) },
    { name = "Mansion (Sea 2)", sea = "Sea2", cf = CFrame.new(-390, 332, 673) },
    { name = "Green Zone", sea = "Sea2", cf = CFrame.new(-2448, 73, -3210) },
    { name = "Graveyard", sea = "Sea2", cf = CFrame.new(-5411, 48, -721) },
    { name = "Snow Mountain", sea = "Sea2", cf = CFrame.new(563, 401, -5376) },
    { name = "Hot and Cold", sea = "Sea2", cf = CFrame.new(-6026, 15, -5071) },
    { name = "Cursed Ship", sea = "Sea2", cf = CFrame.new(923, 125, 32885) },
    { name = "Ice Castle", sea = "Sea2", cf = CFrame.new(6148, 294, -6741) },
    { name = "Forgotten Island", sea = "Sea2", cf = CFrame.new(-3032, 317, -10075) },
    { name = "Dark Arena", sea = "Sea2", cf = CFrame.new(3780, 22, -3498) },
    -- SEA 3
    { name = "Port Town", sea = "Sea3", cf = CFrame.new(-290, 44, 5368) },
    { name = "Hydra Island", sea = "Sea3", cf = CFrame.new(5749, 611, -276) },
    { name = "Great Tree", sea = "Sea3", cf = CFrame.new(2681, 1682, -7190) },
    { name = "Floating Turtle", sea = "Sea3", cf = CFrame.new(-13274, 532, -7579) },
    { name = "Mansion (Sea 3)", sea = "Sea3", cf = CFrame.new(-12553, 332, -7621) },
    { name = "Castle on the Sea", sea = "Sea3", cf = CFrame.new(-5074, 314, -2991) },
    { name = "Haunted Castle", sea = "Sea3", cf = CFrame.new(-9515, 164, 5786) },
    { name = "Sea of Treats", sea = "Sea3", cf = CFrame.new(-2120, 38, -10194) },
    { name = "Cake Land", sea = "Sea3", cf = CFrame.new(-1884, 19, -11666) },
    { name = "Chocolate Land", sea = "Sea3", cf = CFrame.new(87, 25, -12330) },
    { name = "Tiki Outpost", sea = "Sea3", cf = CFrame.new(-16220, 9, 439) },
    { name = "Submerged Island", sea = "Sea3", cf = CFrame.new(10882, -2086, 10034) },
}

local function commF(...)
    local rem = ReplicatedStorage:FindFirstChild("Remotes")
    local cf = rem and rem:FindFirstChild("CommF_")
    if cf then
        return pcall(function(...) return cf:InvokeServer(...) end, ...)
    end
end

local function netRF(name)
    local mods = ReplicatedStorage:FindFirstChild("Modules")
    local net = mods and mods:FindFirstChild("Net")
    return net and net:FindFirstChild("RF/" .. name)
end

function TP.hrp()
    local c = lp.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

-- Ép tải đảo ở xa khi game bật StreamingEnabled (LoDPosition)
function TP.loadIslandAt(pos)
    pcall(function()
        if TP._lodTag then
            TP._lodTag:Destroy()
            TP._lodTag = nil
        end
        local part = Instance.new("Part")
        part.Name = "ZebisLoDPoint"
        part.Size = Vector3.new(1, 1, 1)
        part.Transparency = 1
        part.Anchored = true
        part.CanCollide = false
        part.CFrame = CFrame.new(pos)
        part.Parent = Workspace
        CollectionService:AddTag(part, "LoDPosition")
        TP._lodTag = part
    end)
end

function TP.clearLoD()
    if TP._lodTag then
        pcall(function() TP._lodTag:Destroy() end)
        TP._lodTag = nil
    end
end

function TP.cancelMoveOnly()
    if TP._activeTween then
        pcall(function() TP._activeTween:Cancel() end)
        TP._activeTween = nil
    end
    TP._moving = false
end

-- Dọn dẹp sạch sẽ vật lý & vòng lặp bay khi dừng di chuyển
function TP.cleanPhysics()
    TP.cancelMoveOnly()
    if TP._noclipConn then
        pcall(function() TP._noclipConn:Disconnect() end)
        TP._noclipConn = nil
    end
    local c = lp.Character
    if c then
        local h = c:FindFirstChild("HumanoidRootPart")
        if h then
            local bv = h:FindFirstChild("ZebisFloat")
            if bv then bv:Destroy() end
            local ff = h:FindFirstChild("FloatForce")
            if ff then ff:Destroy() end
            h.AssemblyLinearVelocity = Vector3.zero
            h.AssemblyAngularVelocity = Vector3.zero
        end
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hum then hum.PlatformStand = false end
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") and (p.Name == "UpperTorso" or p.Name == "LowerTorso" or p.Name == "Torso" or p.Name == "Head" or p.Name == "HumanoidRootPart") then
                p.CanCollide = true
            end
        end
    end
end

function TP.stop()
    TP._boatTaskId = TP._boatTaskId + 1
    TP.cleanPhysics()
    TP.clearLoD()
end

local function enableFlightPhysics()
    local c = lp.Character
    local h = c and c:FindFirstChild("HumanoidRootPart")
    if not h then return end

    if not h:FindFirstChild("ZebisFloat") then
        local bv = Instance.new("BodyVelocity")
        bv.Name = "ZebisFloat"
        bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        bv.Velocity = Vector3.zero
        bv.Parent = h
    end

    if not TP._noclipConn then
        TP._noclipConn = RunService.Stepped:Connect(function()
            local ch = lp.Character
            if not ch or not TP._moving then return end
            for _, p in ipairs(ch:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    p.CanCollide = false
                end
            end
            local root = ch:FindFirstChild("HumanoidRootPart")
            if root then
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end)
    end
end

-- Thoát ghế ngồi chuẩn xác khi đang ngồi thuyền/ghế
local function standUpIfSitting()
    local c = lp.Character
    local h = c and c:FindFirstChild("HumanoidRootPart")
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if not (h and hum and hum.Sit) then return false end

    TP.cancelMoveOnly()
    task.wait(0.08)
    pcall(function()
        UserInputService:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
        task.wait()
        UserInputService:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
    end)
    task.wait(0.08)
    local eff = h:FindFirstChild("EffectsSY")
    if eff then eff:Destroy() end
    hum.Jump = true
    task.wait(0.08)
    h.CFrame = h.CFrame * CFrame.new(0, 10, 0)
    return true
end

-- Bộ di chuyển Heartbeat mượt + tự giảm tốc khi bị giật lùi (từ logic B())
local function runSmoothStepper(targetPart, goalCF, speed, stopRadius, onDone, isBoat, boatModel)
    if not targetPart or typeof(goalCF) ~= "CFrame" then return end
    local char = lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not char or not hum or hum.Health <= 0 then return end
    if not isBoat and targetPart.Parent ~= char then return end

    if tick() - TP._lastTP < 0.35 and TP._lastCF == goalCF and TP._moving then
        return TP._activeTween
    end

    TP.cancelMoveOnly()
    TP._lastTP = tick()
    TP._lastCF = goalCF

    local baseSpeed = math.max(tonumber(speed) or TP.tweenSpeed or 325, 1)
    local arriveDist = tonumber(stopRadius) or 2.5
    speedState.cap = math.max(speedState.cap, baseSpeed)

    local cancelled = false
    local handle = {}
    function handle:Cancel()
        cancelled = true
        if TP._activeTween == handle then
            TP._activeTween = nil
        end
    end

    TP._activeTween = handle
    TP._moving = true
    if not isBoat then
        enableFlightPhysics()
    end

    task.spawn(function()
        local curPos = targetPart.Position
        local targetPos = goalCF.Position
        local remDist = (targetPos - curPos).Magnitude
        local bestDist = math.huge
        local lastProgressTime = tick()
        local trackAntiLag = true
        local prevStepPos, prevActualDist = nil, nil
        local minSafeSpeed = 160
        local maxStepClamp = isBoat and 70 or 45

        -- Tính góc hướng phẳng cho thuyền để đầu thuyền luôn nhìn thẳng tới đích (không méo ngang/chúi mũi)
        local function computeBoatCFrame(pos)
            local flatGoal = Vector3.new(targetPos.X, pos.Y, targetPos.Z)
            if (flatGoal - pos).Magnitude > 1 then
                return CFrame.lookAt(pos, flatGoal)
            end
            return CFrame.new(pos) * goalCF.Rotation
        end

        while not cancelled do
            local ch = lp.Character
            local hObj = ch and ch:FindFirstChildOfClass("Humanoid")
            if ch ~= char or not hObj or hObj.Health <= 0 or not targetPart.Parent or targetPart.Anchored or remDist <= arriveDist then
                break
            end
            if not isBoat and targetPart.Parent ~= ch then
                break
            end

            local dt = RunService.Heartbeat:Wait()
            if cancelled then break end

            local actualPos = targetPart.Position
            local actualDist = (targetPos - actualPos).Magnitude

            if actualDist < bestDist - 5 then
                bestDist = actualDist
                lastProgressTime = tick()
            elseif tick() - lastProgressTime > 2.5 then
                trackAntiLag = false
            end

            local maxStep = math.min(math.min(baseSpeed, speedState.cap) * dt, maxStepClamp)

            if trackAntiLag and prevStepPos and prevActualDist and actualDist > prevActualDist + maxStep then
                speedState.cap = math.max(speedState.cap * 0.7, minSafeSpeed)
                speedState.nextRaise = tick() + 3
                curPos = actualPos
            elseif trackAntiLag and prevStepPos and (actualPos - prevStepPos).Magnitude > maxStep then
                curPos = actualPos
            end

            local deltaVec = targetPos - curPos
            local stepDist = deltaVec.Magnitude
            local moveLen = math.min(math.min(baseSpeed, speedState.cap) * dt, maxStepClamp)

            if stepDist > moveLen and tick() >= speedState.nextRaise then
                speedState.cap = math.min(speedState.cap * 1.08, baseSpeed)
                speedState.nextRaise = tick() + 1.5
            end

            if stepDist <= moveLen or stepDist <= 0.05 then
                curPos = targetPos
            else
                curPos = curPos + (deltaVec / stepDist) * moveLen
            end

            remDist = (targetPos - curPos).Magnitude

            if isBoat then
                local nextCF = computeBoatCFrame(curPos)
                if boatModel and boatModel.Parent then
                    -- Dịch chuyển cả khối thuyền đồng bộ bằng PivotTo + CFrame ghế lái để không bị méo đầu/giật khung
                    local seatOffset = boatModel:GetPivot():ToObjectSpace(targetPart.CFrame)
                    boatModel:PivotTo(nextCF * seatOffset:Inverse())
                end
                targetPart.CFrame = nextCF
                targetPart.AssemblyLinearVelocity = Vector3.zero
                targetPart.AssemblyAngularVelocity = Vector3.zero
            else
                enableFlightPhysics()
                targetPart.CFrame = CFrame.new(curPos) * goalCF.Rotation
                targetPart.AssemblyLinearVelocity = Vector3.zero
                targetPart.AssemblyAngularVelocity = Vector3.zero
            end

            prevStepPos = curPos
            prevActualDist = actualDist
        end

        if not cancelled and targetPart.Parent and (targetPos - targetPart.Position).Magnitude <= arriveDist then
            if isBoat then
                local finalCF = computeBoatCFrame(targetPos)
                if boatModel and boatModel.Parent then
                    local seatOffset = boatModel:GetPivot():ToObjectSpace(targetPart.CFrame)
                    boatModel:PivotTo(finalCF * seatOffset:Inverse())
                end
                targetPart.CFrame = finalCF
            else
                targetPart.CFrame = goalCF
            end
            targetPart.AssemblyLinearVelocity = Vector3.zero
            targetPart.AssemblyAngularVelocity = Vector3.zero
        end

        if TP._activeTween == handle then
            TP._activeTween = nil
            if not isBoat then
                TP.cleanPhysics()
            else
                TP._moving = false
            end
            if not cancelled and onDone then
                onDone()
            end
        end
    end)

    return handle
end

-- Xử lý các tuyến đường đặc biệt ở Sea 3 (Temple of Time, Submerged Island, CakeLoaf Mirror)
local function handleSpecialSea3Routes(h, targetPos, speed)
    if TP.sea() ~= "Sea3" then return false end

    -- 1. Thoát khỏi Temple of Time khi mục tiêu ở bên ngoài
    local templePos = Vector3.new(28609.39, 14896.53, 106.42)
    if (targetPos - templePos).Magnitude > 3000 and (templePos - h.Position).Magnitude <= 3000 then
        runSmoothStepper(h, CFrame.new(templePos), 400, 8)
        if (templePos - h.Position).Magnitude < 10 then
            commF("RaceV4Progress", "Check")
            commF("RaceV4Progress", "TeleportBack")
            TP.stop()
        end
        return true
    end

    -- 2. Di chuyển vào / ra Submerged Island bằng tàu ngầm
    local subCenter = Vector3.new(11538.60, -2154.70, 9827.31)
    if (targetPos - subCenter).Magnitude <= 3000 and (subCenter - h.Position).Magnitude > 3000 then
        local dockCF = CFrame.new(-16269.41, 23.98, 1371.66)
        runSmoothStepper(h, dockCF, 350, 8)
        if (dockCF.Position - h.Position).Magnitude < 10 then
            local rfSpeak = netRF("SubmarineWorkerSpeak")
            if rfSpeak then pcall(function() rfSpeak:InvokeServer("TravelToSubmergedIsland") end) end
            commF("SetLastSpawnPoint", "SubmergedIsland")
            TP.stop()
        end
        return true
    end
    if (targetPos - subCenter).Magnitude > 3000 and (subCenter - h.Position).Magnitude <= 3000 then
        local exitDockCF = CFrame.new(11427.92, -2156.36, 9726.24)
        runSmoothStepper(h, exitDockCF, 350, 8)
        if (exitDockCF.Position - h.Position).Magnitude < 10 then
            local rfSub = netRF("SubmarineTransportation")
            if rfSub then
                pcall(function() rfSub:InvokeServer("GetAvailableLocations") end)
                pcall(function() rfSub:InvokeServer("InitiateTeleport", "Tiki Outpost") end)
            end
            TP.stop()
        end
        return true
    end

    -- 3. Bay qua gương BigMirror trong CakeLoaf (Mirror Dimension)
    local mirrorGoal = Vector3.new(-1990.67, 4532.97, -14973.67)
    if (mirrorGoal - targetPos).Magnitude <= 1000 and (mirrorGoal - h.Position).Magnitude > 1000 then
        local map = Workspace:FindFirstChild("Map")
        local cakeLoaf = map and map:FindFirstChild("CakeLoaf")
        local bigMirror = cakeLoaf and cakeLoaf:FindFirstChild("BigMirror")
        local mainPart = bigMirror and bigMirror:FindFirstChild("Main")
        if mainPart then
            runSmoothStepper(h, mainPart.CFrame, 400, 8)
            return true
        end
    end

    return false
end

-- Kiểm tra cổng dịch chuyển gần mục tiêu nhất
local function tryUsePortal(targetPos)
    local h = TP.hrp()
    if not h then return false end
    local curDist = (h.Position - targetPos).Magnitude
    if curDist < 3000 then return false end

    local curSea = TP.sea()
    local seaList = PORTALS[curSea]
    if not seaList then return false end

    local bestPortal, bestDist = nil, 3000
    for _, portal in ipairs(seaList) do
        local skip = (curSea == "Sea3" and portal.name ~= "Temple of Time")
        if not skip then
            local d = (portal.pos - targetPos).Magnitude
            if d <= 3000 and d < bestDist then
                bestDist = d
                bestPortal = portal
            end
        end
    end

    if bestPortal then
        commF("requestEntrance", bestPortal.pos)
        task.wait(0.2)
        return true
    end
    return false
end

-- Bypass TP bằng SetLastSpawnPoint + Reset nhân vật nếu khoảng cách cực xa
local function tryBypassTeleport(targetPos)
    if not TP.bypassEnabled then return false end
    local c = lp.Character
    local h = c and c:FindFirstChild("HumanoidRootPart")
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if not (h and hum and hum.Health > 0) then return false end

    local curDist = (h.Position - targetPos).Magnitude
    if curDist < 1500 then return false end

    local bp = lp:FindFirstChild("Backpack")
    local function hasSpecialItem(container)
        if not container then return false end
        for _, item in ipairs(container:GetChildren()) do
            local n = item.Name
            if n:find("Chalice") or n:find("Fist") or n:find("Flower") or n:find("Fruit") or n:find("Torch") or n:find("Cup") then
                return true
            end
        end
        return false
    end
    if hasSpecialItem(bp) or hasSpecialItem(c) then return false end

    TP.loadIslandAt(targetPos)
    task.wait(0.15)
    commF("SetLastSpawnPoint", targetPos)
    task.wait(0.15)
    hum.Health = 0
    local newChar = lp.CharacterAdded:Wait()
    newChar:WaitForChild("HumanoidRootPart", 5)
    task.wait(0.35)
    return true
end

-- Hàm bay mượt trực tiếp bằng Heartbeat Stepper (không mua thuyền)
function TP.flyTo(target, speed, onDone, exactClose)
    if typeof(target) == "Vector3" then target = CFrame.new(target) end
    local h = TP.hrp()
    if not h or not target then return end

    TP._lastCall = tick()

    if standUpIfSitting() then
        h = TP.hrp()
        if not h then return end
    end

    TP.loadIslandAt(target.Position)

    local dist = (h.Position - target.Position).Magnitude
    local snapRange = exactClose and 8 or 12
    if dist < snapRange then
        TP.cancelMoveOnly()
        enableFlightPhysics()
        h.CFrame = target
        TP.cleanPhysics()
        if onDone then onDone() end
        return
    end

    if handleSpecialSea3Routes(h, target.Position, speed) then
        return
    end

    if tryUsePortal(target.Position) then
        h = TP.hrp()
        if not h then return end
        dist = (h.Position - target.Position).Magnitude
    end

    if dist > 2000 and TP.bypassEnabled then
        if tryBypassTeleport(target.Position) then
            h = TP.hrp()
            if not h then return end
            dist = (h.Position - target.Position).Magnitude
        end
    end

    -- Nhấc nhẹ độ cao nếu đang ở sát đáy biển (-100 < Y < -60)
    if h.Position.Y < -60 and h.Position.Y > -100 then
        h.CFrame = h.CFrame * CFrame.new(0, 20, 0)
    end

    return runSmoothStepper(h, target, speed or TP.tweenSpeed or 325, 2.5, onDone, false, nil)
end

-- =========================================================================
-- HỆ THỐNG TỰ ĐỘNG MUA THUYỀN & LÁI THUYỀN BAY XUYÊN VẬT THỂ (BOAT FLY)
-- =========================================================================

local function findNearestBoatDealerPos()
    local h = TP.hrp()
    if not h then return nil end

    local bestPos, bestDist = nil, math.huge

    local npcs = Workspace:FindFirstChild("NPCs")
    if npcs then
        for _, npc in ipairs(npcs:GetChildren()) do
            if npc.Name:find("Boat Dealer") then
                local root = npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChildWhichIsA("BasePart")
                if root then
                    local d = (root.Position - h.Position).Magnitude
                    if d < bestDist then
                        bestDist = d
                        bestPos = root.Position
                    end
                end
            end
        end
    end

    local list = BOAT_DEALERS[TP.sea()] or {}
    for _, pos in ipairs(list) do
        local d = (pos - h.Position).Magnitude
        if d < bestDist then
            bestDist = d
            bestPos = pos
        end
    end

    return bestPos
end

local function findMyBoat()
    local boatsFolder = Workspace:FindFirstChild("Boats")
    if not boatsFolder then return nil, nil end

    for _, boat in ipairs(boatsFolder:GetChildren()) do
        if boat:IsA("Model") then
            local seat = boat:FindFirstChildWhichIsA("VehicleSeat", true)
            if seat then
                local ownerVal = boat:FindFirstChild("Owner")
                local isMine = false
                if ownerVal and ownerVal:IsA("ObjectValue") and ownerVal.Value == lp then
                    isMine = true
                elseif ownerVal and ownerVal:IsA("StringValue") and ownerVal.Value == lp.Name then
                    isMine = true
                elseif boat:GetAttribute("Owner") == lp.Name then
                    isMine = true
                elseif seat.Occupant and seat.Occupant.Parent == lp.Character then
                    isMine = true
                end

                if isMine then
                    return boat, seat
                end
            end
        end
    end
    return nil, nil
end

local function buyBoatAtDealer()
    local boatChoices = { "Brigade", "PirateBrigade", "Sloop", "Dinghy" }
    for _, boatName in ipairs(boatChoices) do
        local ok, res = commF("BuyBoat", boatName)
        if ok and res ~= false then
            task.wait(0.45)
            local boat, seat = findMyBoat()
            if boat and seat then
                return boat, seat
            end
        end
    end
    return findMyBoat()
end

local function waitFlyTo(cf, speed, taskId)
    local done = false
    TP.flyTo(cf, speed, function()
        done = true
    end)
    while not done and TP._boatTaskId == taskId do
        task.wait(0.05)
    end
    return TP._boatTaskId == taskId
end

function TP.boatTo(target, speed, onDone)
    if typeof(target) == "Vector3" then target = CFrame.new(target) end
    local h = TP.hrp()
    if not h or not target then return end

    if (h.Position - target.Position).Magnitude < 450 then
        return TP.flyTo(target, speed, onDone)
    end

    TP.stop()
    TP._boatTaskId = TP._boatTaskId + 1
    local taskId = TP._boatTaskId

    task.spawn(function()
        local boat, seat = findMyBoat()

        if not (boat and seat) or (seat.Position - h.Position).Magnitude > 600 then
            local dealerPos = findNearestBoatDealerPos()
            if not dealerPos then
                TP.flyTo(target, speed, onDone)
                return
            end

            if not waitFlyTo(CFrame.new(dealerPos + Vector3.new(0, 3, 4)), TP.tweenSpeed, taskId) then
                return
            end
            task.wait(0.2)
            if TP._boatTaskId ~= taskId then return end

            boat, seat = buyBoatAtDealer()
        end

        if not (boat and seat) or TP._boatTaskId ~= taskId then
            if TP._boatTaskId == taskId then
                TP.flyTo(target, speed, onDone)
            end
            return
        end

        if not waitFlyTo(seat.CFrame * CFrame.new(0, 2, 0), TP.tweenSpeed, taskId) then
            return
        end

        local char = lp.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and seat then
            pcall(function() seat:Sit(hum) end)
            task.wait(0.25)
        end

        if TP._boatTaskId ~= taskId or not (seat and seat.Parent) then
            TP.cleanPhysics()
            return
        end

        -- Khóa trọng lực & giữ cân bằng ngang tuyệt đối cho thuyền (không chúi mũi / không méo đầu)
        local boatBV = Instance.new("BodyVelocity")
        boatBV.Name = "ZebisBoatFloat"
        boatBV.MaxForce = Vector3.new(1e7, 1e7, 1e7)
        boatBV.Velocity = Vector3.zero
        boatBV.Parent = seat

        local boatBG = Instance.new("BodyGyro")
        boatBG.Name = "ZebisBoatGyro"
        boatBG.MaxTorque = Vector3.new(1e7, 1e7, 1e7)
        boatBG.P = 50000
        boatBG.D = 1000
        boatBG.CFrame = seat.CFrame
        boatBG.Parent = seat

        -- Noclip toàn bộ CẢ THUYỀN LẪN NHÂN VẬT để xuyên qua mọi đảo, cây cối, đá ngầm mượt mà
        local boatNoclip = RunService.Stepped:Connect(function()
            if TP._boatTaskId ~= taskId then return end
            if boat and boat.Parent then
                for _, part in ipairs(boat:GetDescendants()) do
                    if part:IsA("BasePart") then
                        if part.CanCollide then part.CanCollide = false end
                        part.AssemblyLinearVelocity = Vector3.zero
                        part.AssemblyAngularVelocity = Vector3.zero
                    end
                end
            end
            local chNow = lp.Character
            if chNow then
                for _, part in ipairs(chNow:GetDescendants()) do
                    if part:IsA("BasePart") then
                        if part.CanCollide then part.CanCollide = false end
                        part.AssemblyLinearVelocity = Vector3.zero
                        part.AssemblyAngularVelocity = Vector3.zero
                    end
                end
            end
            if boatBG and boatBG.Parent and seat then
                boatBG.CFrame = seat.CFrame
            end
        end)

        -- Bay thuyền ở độ cao Y >= 120 (cao hơn mặt biển và các mỏm đá thấp)
        local cruiseY = math.max(120, target.Position.Y + 25)
        local cruiseGoal = CFrame.new(target.Position.X, cruiseY, target.Position.Z)
        local bSpeed = speed or TP.boatSpeed or 420

        TP.loadIslandAt(target.Position)

        local finished = false
        runSmoothStepper(seat, cruiseGoal, bSpeed, 8, function()
            finished = true
        end, true, boat)

        while not finished and TP._boatTaskId == taskId and seat and seat.Parent do
            task.wait(0.05)
        end

        if boatNoclip then pcall(function() boatNoclip:Disconnect() end) end
        if boatBV and boatBV.Parent then pcall(function() boatBV:Destroy() end) end
        if boatBG and boatBG.Parent then pcall(function() boatBG:Destroy() end) end
        TP.cleanPhysics()

        if TP._boatTaskId ~= taskId then return end

        local ch2 = lp.Character
        local hum2 = ch2 and ch2:FindFirstChildOfClass("Humanoid")
        if hum2 and hum2.Sit then
            hum2.Jump = true
            task.wait(0.15)
        end

        TP.flyTo(target, TP.tweenSpeed, onDone)
    end)
end

-- Hàm điều phối chính: tự động chọn Bay hoặc Đi thuyền theo cài đặt trên Menu
function TP.to(target, speed, onDone, exactClose)
    if TP.moveMode == "Đi thuyền (Boat)" then
        return TP.boatTo(target, speed or TP.boatSpeed, onDone)
    else
        return TP.flyTo(target, speed or TP.tweenSpeed, onDone, exactClose)
    end
end

TP.go = TP.to

function TP.toIsland(name, speed)
    for _, i in ipairs(TP.ISLANDS) do
        if i.name == name then
            return TP.to(i.cf, speed)
        end
    end
end

function TP.sea()
    local info = TP._core and TP._core.modules and TP._core.modules.info
    if info and info.sea then
        return info.sea
    end

    local id = game.PlaceId
    if id == 2753915549 or id == 85211729168715 then
        return "Sea1"
    elseif id == 4442272183 or id == 79091703265657 then
        return "Sea2"
    elseif id == 7449423635 or id == 100117331123089 then
        return "Sea3"
    end

    local map = Workspace:FindFirstChild("Map")
    if map then
        if map:FindFirstChild("TikiOutpost") or map:FindFirstChild("Turtle") or map:FindFirstChild("PortTown") then
            return "Sea3"
        elseif map:FindFirstChild("Dressrosa") or map:FindFirstChild("GreenZone") or map:FindFirstChild("Cafe") then
            return "Sea2"
        end
    end

    return "Sea1"
end

function TP.setSpawn()
    commF("SetSpawnPoint")
end

-- Lưu trữ Waypoints ra file JSON
local WP_FILE = "Zebis_BF_waypoints.json"
TP.waypoints = {}

function TP.loadWaypoints()
    if not (isfile and readfile) then return end
    if pcall(isfile, WP_FILE) and isfile(WP_FILE) then
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(WP_FILE)) end)
        if ok and type(data) == "table" then
            TP.waypoints = data
        end
    end
end

function TP.saveWaypoints()
    if writefile then
        pcall(function() writefile(WP_FILE, HttpService:JSONEncode(TP.waypoints)) end)
    end
end

function TP.addWaypoint(name)
    local h = TP.hrp()
    if not h or not name or name == "" then return false end
    local p = h.Position
    TP.waypoints[name] = { p.X, p.Y, p.Z }
    TP.saveWaypoints()
    return true
end

function TP.removeWaypoint(name)
    TP.waypoints[name] = nil
    TP.saveWaypoints()
end

function TP.toWaypoint(name, speed)
    local v = TP.waypoints[name]
    if v then return TP.to(CFrame.new(v[1], v[2], v[3]), speed) end
end

function TP.waypointNames()
    local t = {}
    for k in pairs(TP.waypoints) do t[#t + 1] = k end
    table.sort(t)
    return t
end

-- Dịch chuyển chuyển Sea
function TP.toSecondSea()
    commF("TravelDressrosa")
end

function TP.toThirdSea()
    commF("TravelZou")
end

function TP.build(Core, UI, page, seaPage)
    TP._core = Core
    TP.loadWaypoints()
    local curSea = TP.sea()
    UI.setSea(curSea)

    UI.section(page, "CÀI ĐẶT DI CHUYỂN")
    UI.dropdown(page, "Kiểu di chuyển", "Chọn Bay trực tiếp hoặc Tự mua thuyền bay đi", { "Bay (Tween)", "Đi thuyền (Boat)" }, function(v)
        TP.moveMode = v
        UI.notify("Chế độ di chuyển: " .. v)
    end)
    UI.numberInput(page, "Tốc độ bay (Tween Speed)", "Khuyên dùng: 300 - 350 (tự điều tốc chống giật lùi)", 150, 450, 325, function(v)
        TP.tweenSpeed = v
        speedState.cap = math.max(speedState.cap, v)
    end)
    UI.numberInput(page, "Tốc độ thuyền (Boat Speed)", "Dùng khi chọn kiểu Đi thuyền (150 - 650)", 150, 650, 420, function(v)
        TP.boatSpeed = v
    end)
    UI.toggle(page, "Bypass TP (Reset dịch chuyển xa)", "Tự động đặt Spawn và Reset nếu đích đến > 2000 studs", false, function(v)
        TP.bypassEnabled = v
    end)
    UI.button(page, "Dừng di chuyển ngay lập tức", "Hủy bay / lái thuyền và trả lại trọng lực bình thường", function()
        TP.stop()
        UI.notify("Đã dừng di chuyển!")
    end)
    UI.button(page, "Set Spawn Here", "Đặt điểm hồi sinh tại đảo đang đứng", function()
        TP.setSpawn()
        UI.notify("Đã đặt điểm hồi sinh!")
    end)
    UI.button(page, "Notify current position", "Hiển thị tọa độ X, Y, Z hiện tại", function()
        local h = TP.hrp()
        if h then
            local p = h.Position
            UI.notify(("Tọa độ: %.0f, %.0f, %.0f"):format(p.X, p.Y, p.Z), 4)
        end
    end)

    UI.section(page, "ĐIỂM ĐẾN THEO SEA")
    local seaIslands = {}
    for _, i in ipairs(TP.ISLANDS) do
        if i.sea == curSea then
            seaIslands[#seaIslands + 1] = i.name
        end
    end
    local pickedIsland = seaIslands[1] or "Starter Pirate"
    UI.dropdown(page, "Chọn đảo (" .. curSea .. ")", "Danh sách đảo trong Sea hiện tại", seaIslands, function(v)
        pickedIsland = v
    end)
    UI.button(page, "Đi tới đảo đã chọn", "Tự động dùng chế độ di chuyển đã chọn ở trên", function()
        UI.notify(("Đang tới %s (%s)"):format(pickedIsland, TP.moveMode))
        TP.toIsland(pickedIsland)
    end)

    UI.section(page, "WAYPOINTS")
    local wpName = ""
    UI.textbox(page, "New waypoint name...", function(v) wpName = v end)
    UI.button(page, "Save current position", "Lưu tọa độ đang đứng thành điểm riêng", function()
        if TP.addWaypoint(wpName) then
            UI.notify("Đã lưu điểm: " .. wpName)
        else
            UI.notify("Vui lòng nhập tên điểm trước!")
        end
    end)
    local wpPick = TP.waypointNames()[1] or "-"
    local wpOpts = TP.waypointNames()
    if #wpOpts == 0 then wpOpts = { "-" } end
    UI.dropdown(page, "Điểm đã lưu", "Chọn điểm để dịch chuyển tới", wpOpts, function(v) wpPick = v end)
    UI.button(page, "Đi tới điểm đã lưu", "Di chuyển tới tọa độ đã lưu", function()
        if wpPick and wpPick ~= "-" then
            TP.toWaypoint(wpPick)
            UI.notify("Đang tới: " .. wpPick)
        end
    end)

    if seaPage then
        UI.section(seaPage, "SECOND SEA")
        UI.button(seaPage, "Go to Experienced Captain", "Bay tới NPC Experienced Captain (Middle Town)", function()
            TP.to(CFrame.new(-713.5, 8.2, 1528.8))
        end)
        UI.button(seaPage, "Dịch chuyển thẳng sang Sea 2", "Yêu cầu Lv.700+ và đã hoàn thành Quest Ice Admiral", function()
            TP.toSecondSea()
        end)

        UI.section(seaPage, "THIRD SEA")
        UI.button(seaPage, "Go to Mr. Captain", "Bay tới NPC Mr. Captain (Green Zone)", function()
            TP.to(CFrame.new(-1926.5, 73.1, -3044.5))
        end)
        UI.button(seaPage, "Dịch chuyển thẳng sang Sea 3", "Yêu cầu Lv.1500+ và đã đánh bại rip_indra", function()
            TP.toThirdSea()
        end)
    end
end

return TP
