-- Teleport: Di chuyển thông minh (TweenManager, Cổng Sea 2/3, Bypass TP, LoD Island, Waypoints)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local lp = Players.LocalPlayer
local TP = {}
TP._moving = false
TP._activeTween = nil
TP._noclipConn = nil
TP._lodTag = nil
TP.bypassEnabled = false
TP.tweenSpeed = 325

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

-- Dọn dẹp sạch sẽ vật lý & Tween khi dừng di chuyển
function TP.cleanPhysics()
    if TP._activeTween then
        pcall(function() TP._activeTween:Cancel() end)
        TP._activeTween = nil
    end
    if TP._noclipConn then
        pcall(function() TP._noclipConn:Disconnect() end)
        TP._noclipConn = nil
    end
    TP._moving = false
    local c = lp.Character
    if c then
        local h = c:FindFirstChild("HumanoidRootPart")
        if h then
            local bv = h:FindFirstChild("ZebisFloat")
            if bv then bv:Destroy() end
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

-- Kiểm tra cổng dịch chuyển gần mục tiêu nhất
local function tryUsePortal(targetPos)
    local h = TP.hrp()
    if not h then return false end
    local curDist = (h.Position - targetPos).Magnitude
    if curDist < 1800 then return false end

    local seaList = PORTALS[TP.sea()]
    if not seaList then return false end

    local bestPortal, bestDist = nil, curDist - 900
    for _, portal in ipairs(seaList) do
        local d = (portal.pos - targetPos).Magnitude
        if d < bestDist then
            bestDist = d
            bestPortal = portal
        end
    end

    if bestPortal then
        commF("requestEntrance", bestPortal.pos)
        task.wait(0.35)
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

    -- Không bypass khi đang cầm vật phẩm quan trọng (Chalice, Fist, Flower, Fruit...)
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

function TP.to(target, speed, onDone)
    if typeof(target) == "Vector3" then target = CFrame.new(target) end
    local h = TP.hrp()
    if not h or not target then return end

    TP.loadIslandAt(target.Position)

    -- Nếu khoảng cách cực gần (< 12 studs), đặt thẳng vị trí
    local dist = (h.Position - target.Position).Magnitude
    if dist < 12 then
        h.CFrame = target
        if onDone then onDone() end
        return
    end

    -- Thử qua cổng dịch chuyển trước
    if tryUsePortal(target.Position) then
        h = TP.hrp()
        if not h then return end
        dist = (h.Position - target.Position).Magnitude
    end

    -- Thử Bypass TP nếu người dùng bật
    if dist > 2000 and TP.bypassEnabled then
        if tryBypassTeleport(target.Position) then
            h = TP.hrp()
            if not h then return end
            dist = (h.Position - target.Position).Magnitude
        end
    end

    if TP._activeTween then
        pcall(function() TP._activeTween:Cancel() end)
        TP._activeTween = nil
    end

    TP._moving = true
    enableFlightPhysics()

    local spd = speed or TP.tweenSpeed or 325
    local duration = math.max(0.05, dist / spd)
    local tw = TweenService:Create(h, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = target })
    TP._activeTween = tw

    tw.Completed:Connect(function(state)
        if TP._activeTween == tw then
            TP._activeTween = nil
        end
        if state == Enum.PlaybackState.Completed then
            TP.cleanPhysics()
            if onDone then onDone() end
        end
    end)

    tw:Play()
    return tw
end

function TP.toIsland(name, speed)
    for _, i in ipairs(TP.ISLANDS) do
        if i.name == name then
            return TP.to(i.cf, speed)
        end
    end
end

function TP.sea()
    local id = game.PlaceId
    if id == 2753915549 then return "Sea1"
    elseif id == 4442272183 then return "Sea2"
    elseif id == 7449423635 then return "Sea3" end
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
    TP.loadWaypoints()
    local curSea = TP.sea()
    UI.setSea(curSea)

    UI.section(page, "CÀI ĐẶT DI CHUYỂN")
    UI.numberInput(page, "Tốc độ bay (Tween Speed)", "Khuyên dùng: 300 - 350 (cao quá dễ bị giật lùi)", 150, 450, 325, function(v)
        TP.tweenSpeed = v
    end)
    UI.toggle(page, "Bypass TP (Reset dịch chuyển xa)", "Tự động đặt Spawn và Reset nếu đích đến > 2000 studs", false, function(v)
        TP.bypassEnabled = v
    end)
    UI.button(page, "Dừng bay ngay lập tức", "Hủy Tween hiện tại và trả lại trọng lực bình thường", function()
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
    UI.button(page, "Bay tới đảo đã chọn", "Tự động dùng cổng dịch chuyển gần nhất + Tween", function()
        UI.notify("Đang bay tới: " .. pickedIsland)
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
    UI.button(page, "Bay tới điểm đã lưu", "Dịch chuyển tới tọa độ đã lưu", function()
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
