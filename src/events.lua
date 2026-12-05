-- Events: raid automation + sea events (Sea 2 / Sea 3) + Smart Server Hop & JobId Joiner.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TPS = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

local M = {}
M.config = { element = "Flame" }
M._raidOn, M._inRaid, M._clearing = false, false, false
M._spamJobId = false
M._targetJobId = ""

M.raidLoc = {
    Sea2 = { tube = Vector3.new(-6546.1, 310.5, -4767.7), button = Vector3.new(-6530.7, 304.8, -4798.4) },
    Sea3 = { tube = Vector3.new(-5010.1, 315.0, -2816.5), button = Vector3.new(-5010.1, 315.0, -2816.5) },
}

function M.currentRaidLoc()
    local info = M._core and M._core.modules.info
    return M.raidLoc[(info and info.sea) or "Sea2"] or M.raidLoc.Sea2
end

M.elements = {
    "Flame", "Ice", "Quake", "Dark", "Light", "Sand", "Magma", "Rumble", "Buddha", "Paw",
    "Gravity", "Dough", "Shadow", "Venom", "Control", "Spirit", "Bomb", "Spike", "Blizzard", "Phoenix",
}

function M._status(_) end

local fireprompt = fireproximityprompt or function() end
local fireclick = fireclickdetector or function() end
local firetouch = firetouchinterest or function() end

local function commF()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end

local function spiritTree()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("SpiritTree")
end

local function raidsEvent()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("Raids")
end

local function hintRF()
    local mods = RS:FindFirstChild("Modules")
    local n = mods and mods:FindFirstChild("Net")
    return n and n:FindFirstChild("RF/RequestNextRaidHint")
end

local function hrp()
    local ch = LP.Character
    return ch and ch:FindFirstChild("HumanoidRootPart")
end

local function moveToPos(tp, pos)
    if not tp then return end
    if tp.go then tp.go(pos) elseif tp.to then tp.to(pos) end
end

local function stopMove(tp)
    if not tp then return end
    if tp.stop then tp.stop() elseif tp.cancel then tp.cancel() end
end

local function setCombatAura(combat, state)
    if not combat then return end
    if combat.setAura then
        combat.setAura(state)
    elseif combat.config then
        combat.config.killAura = state
    end
end

function M.raidHint()
    local rf = hintRF()
    if not rf then return end
    local ok, res = pcall(function() return rf:InvokeServer() end)
    return ok and type(res) == "table" and res or nil
end

local function isChip(t)
    return t:IsA("Tool") and (t.Name:find("Microchip") or tostring(t:GetAttribute("OriginalName") or ""):find("Microchip"))
end

local function chipTool()
    for _, pool in ipairs({ LP.Character, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if isChip(t) then return t end
            end
        end
    end
end

local function chipEquipped()
    local ch = LP.Character
    if ch then
        for _, t in ipairs(ch:GetChildren()) do
            if isChip(t) then return true end
        end
    end
    return false
end

local function equipChip()
    if chipEquipped() then return true end
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local chip = chipTool()
    if not (hum and chip) then return false end
    for _ = 1, 4 do
        pcall(function() hum:EquipTool(chip) end)
        if not chipEquipped() then pcall(function() chip.Parent = ch end) end
        task.wait(0.15)
        if chipEquipped() then return true end
    end
    return chipEquipped()
end

local function firePromptsNear(pos, radius)
    local n = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local part = d.Parent
            local pp = part and part:IsA("BasePart") and part.Position
            if pp and (pp - pos).Magnitude <= (radius or 30) then
                pcall(fireprompt, d)
                n = n + 1
            end
        end
    end
    return n
end

local function triggerAround(pos, radius)
    radius = radius or 30
    local h = hrp()
    local n = 0
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("TouchTransmitter") then
            local part = d:FindFirstAncestorWhichIsA("BasePart") or (d.Parent and d.Parent:IsA("BasePart") and d.Parent)
            if part and (part.Position - pos).Magnitude <= radius then
                if d:IsA("ProximityPrompt") then
                    pcall(fireprompt, d)
                elseif d:IsA("ClickDetector") then
                    pcall(fireclick, d)
                elseif d:IsA("TouchTransmitter") and h then
                    pcall(firetouch, part, h, 0)
                    task.wait(0.05)
                    pcall(firetouch, part, h, 1)
                end
                n = n + 1
            end
        end
    end
    return n
end

function M.raidCheck()
    local c = commF()
    if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("RaidsNpc", "Check") end)
    if M._core then M._core.info("RaidsNpc Check", "ok=" .. tostring(ok), tostring(v)) end
    return ok and v
end

function M.buyChip()
    local c = commF()
    if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("RaidsNpc", "Select", M.config.element) end)
    if M._core then M._core.info("RaidsNpc Select", M.config.element, "ok=" .. tostring(ok), tostring(v)) end
    return v
end

local function setClearing(on)
    if M._clearing == on then return end
    M._clearing = on
    local combat = M._core and M._core.modules.combat
    local farm = M._core and M._core.modules.farm
    setCombatAura(combat, on)
    if farm and farm.setNearestFarm then farm.setNearestFarm(on) end
end

function M.setAutoRaid(on)
    M._raidOn = on and true or false
    if not M._raidOn then
        M._raidClearInit = false
        local combat = M._core and M._core.modules.combat
        local tp = M._core and M._core.modules.teleport
        setCombatAura(combat, false)
        setClearing(false)
        stopMove(tp)
        M._status("Raid: idle")
        return
    end
    if not M._core then return end
    M._core.spawn(function()
        local tp = M._core.modules.teleport
        while M._raidOn do
            if M._inRaid then
                setClearing(false)
                local combat = M._core.modules.combat
                if not M._raidClearInit then
                    M._raidClearInit = true
                    if combat and combat.setupHitId then combat.setupHitId() end
                    setCombatAura(combat, true)
                end
                local target = combat and ((combat.nearestAny and combat.nearestAny(1e9)) or (combat.nearest and combat.nearest(1e9)))
                if target and combat then
                    local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                    local h = hrp()
                    if part and h and (part.Position - h.Position).Magnitude > 60 and tp then
                        moveToPos(tp, part.Position + Vector3.new(0, 12, 0))
                    end
                    if combat.buso then combat.buso() end
                    combat.attackOnce(target)
                    M._status("Raid: đang dọn quái...")
                else
                    M._status("Raid: đang chờ đợt quái tiếp theo")
                end
                task.wait(0.35)
            else
                setClearing(false)
                if not chipTool() then
                    M.buyChip()
                    task.wait(0.8)
                end
                if not M._raidOn then break end
                local eq = equipChip()
                if not eq then
                    M._status("Raid: thiếu Microchip — hãy mua/cầm chip")
                    if M._core then M._core.warn("auto raid: chip not equipped (found=" .. tostring(chipTool() ~= nil) .. ")") end
                    task.wait(1.5)
                else
                    local loc = M.currentRaidLoc()
                    if tp then moveToPos(tp, loc.tube + Vector3.new(0, 3, 0)) end
                    task.wait(1.6)
                    if not M._raidOn then break end
                    equipChip()
                    local n = triggerAround(loc.button, 60)
                    M._status(("Raid: đang bấm nút vào phòng... chip=%s fired=%d"):format(tostring(chipEquipped()), n))
                    if M._core then M._core.info("auto raid", "tube button", "chip=" .. tostring(chipEquipped()), "n=" .. n) end
                    task.wait(2.5)
                end
            end
        end
        stopMove(tp)
    end)
    if M._core then M._core.info("auto raid", "ON " .. M.config.element) end
end

function M.teleportEvent()
    local st = spiritTree()
    if not st then
        if M._ui then M._ui.notify("Event remote missing") end
        return
    end
    local ok = pcall(function() return st:InvokeServer("TeleportToEvent") end)
    if M._ui then M._ui.notify(ok and "Đang dịch chuyển tới sự kiện..." or "Không có sự kiện hoạt động") end
end

function M.eliteHunter()
    local c = commF()
    if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("EliteHunter") end)
    if M._core then M._core.info("EliteHunter", "ok=" .. tostring(ok), tostring(v)) end
    if M._ui then M._ui.notify(ok and "Đã nhận nhiệm vụ Elite Hunter!" or "Lỗi Elite Hunter") end
end

function M.eliteProgress()
    local c = commF()
    if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("EliteHunter", "Progress") end)
    if M._ui then M._ui.notify(ok and ("Tiến độ Elite Hunter: " .. tostring(v)) or "Lỗi Elite Hunter") end
end

function M.leviathanGate()
    local c = commF()
    if not c then return end
    local ok, v = pcall(function() return c:InvokeServer("OpenLeviathanGate") end)
    if M._core then M._core.info("OpenLeviathanGate", "ok=" .. tostring(ok), tostring(v)) end
    if M._ui then M._ui.notify(ok and v and "Đã mở cổng Leviathan!" or "Leviathan chưa sẵn sàng") end
end

function M.serverHop()
    if M._ui then M._ui.notify("Đang chuyển server...") end
    pcall(function() TPS:Teleport(game.PlaceId, LP) end)
end

function M.smartServerHop(maxPlayers)
    maxPlayers = maxPlayers or 6
    if M._ui then M._ui.notify("Đang tìm server ít người (<= " .. maxPlayers .. " người)...") end
    task.spawn(function()
        local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)
        local ok, raw = pcall(function() return game:HttpGet(url) end)
        if not ok or not raw then
            if M._ui then M._ui.notify("Không lấy được danh sách server từ API!") end
            return
        end
        local dok, data = pcall(function() return HttpService:JSONDecode(raw) end)
        if not (dok and data and data.data) then return end

        for _, srv in ipairs(data.data) do
            if srv.id ~= game.JobId and srv.playing and srv.playing <= maxPlayers and srv.playing < (srv.maxPlayers or 12) then
                if M._ui then M._ui.notify(("Đang vào server (%d/%d người)..."):format(srv.playing, srv.maxPlayers or 12)) end
                TPS:TeleportToPlaceInstance(game.PlaceId, srv.id, LP)
                return
            end
        end
        if M._ui then M._ui.notify("Không có server vắng hơn, chuyển server ngẫu nhiên...") end
        TPS:Teleport(game.PlaceId, LP)
    end)
end

local function decodeJobId(raw)
    if not raw or raw == "" then return "" end
    local clean = raw:gsub("`", ""):match("^%s*(.-)%s*$")
    if clean:sub(1, 10) == "BananaCat-" then
        local b64 = clean:sub(11)
        local ok, dec = pcall(function()
            if syn and syn.crypt and syn.crypt.base64 then return syn.crypt.base64.decode(b64) end
            if crypt and crypt.base64decode then return crypt.base64decode(b64) end
            return b64
        end)
        if ok and dec and #dec >= 30 then return dec end
    end
    return clean
end

function M.pullLevers()
    local h = hrp()
    if not h then return end
    local n = firePromptsNear(h.Position, 60)
    if M._ui then M._ui.notify("Đã kích hoạt " .. n .. " nút/cần gạt xung quanh!") end
end

function M.stop()
    M._raidOn, M._raidClearInit, M._spamJobId = false, false, false
    local combat = M._core and M._core.modules.combat
    local tp = M._core and M._core.modules.teleport
    setCombatAura(combat, false)
    setClearing(false)
    stopMove(tp)
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    local ev = raidsEvent()
    if ev then
        Core.track(ev.OnClientEvent:Connect(function(kind)
            if kind == "StartTimer" then
                M._inRaid = true
                M._raidClearInit = false
                Core.info("raid started")
            elseif kind == "Finished" then
                M._inRaid, M._raidClearInit = false, false
                local combat = M._core and M._core.modules.combat
                setCombatAura(combat, false)
                setClearing(false)
                Core.info("raid finished")
            end
        end))
    end

    -- Vòng lặp Spam Join JobId
    Core.spawn(function()
        while task.wait(0.8) do
            if M._spamJobId and M._targetJobId ~= "" then
                local jid = decodeJobId(M._targetJobId)
                if #jid >= 30 then
                    pcall(function() TPS:TeleportToPlaceInstance(game.PlaceId, jid, LP) end)
                end
            end
        end
    end)

    local page = UI.page("Raids/Events")
    if not page then return M end

    UI.section(page, "AUTO RAID")
    UI.dropdown(page, "Raid element", "Chọn loại chip Raid muốn đi", M.elements, function(s) M.config.element = s end)
    UI.toggle(page, "Auto Raid", "Tự mua chip, bấm nút vào phòng & dọn sạch 5 đảo", false, function(s) M.setAutoRaid(s) end)
    UI.button(page, "Check raid status", "Kiểm tra trạng thái NPC Raid", function()
        local v = M.raidCheck()
        if M._ui then M._ui.notify("Raid check: " .. tostring(v)) end
    end)
    local statFrame = UI.section(page, "Raid: idle")
    M._statusLbl = statFrame and statFrame:FindFirstChildWhichIsA("TextLabel")
    function M._status(t) if M._statusLbl then M._statusLbl.Text = t end end

    UI.section(page, "SEA EVENTS & SERVER HOP")
    UI.button(page, "Teleport to event", "Dịch chuyển tới sự kiện biển đang hoạt động", function() M.teleportEvent() end)
    UI.button(page, "Pull nearby levers / prompts", "Kích hoạt toàn bộ ProximityPrompt trong bán kính 60 studs", function() M.pullLevers() end)
    UI.button(page, "Smart Server Hop (Ít người)", "Tìm & chuyển sang server vắng (<= 6 người)", function() M.smartServerHop(6) end)
    UI.button(page, "Server hop", "Chuyển sang server công khai ngẫu nhiên", function() M.serverHop() end)
    UI.button(page, "Copy JobId hiện tại", "Sao chép JobId server này vào Clipboard", function()
        if setclipboard then
            setclipboard(game.JobId)
            if M._ui then M._ui.notify("Đã copy JobId: " .. game.JobId) end
        end
    end)
    UI.textbox(page, "Dán JobId hoặc mã BananaCat-... vào đây", function(v)
        M._targetJobId = v
    end)
    UI.button(page, "Join theo JobId đã nhập", "Vào thẳng server theo mã JobId", function()
        local jid = decodeJobId(M._targetJobId)
        if #jid >= 30 then
            TPS:TeleportToPlaceInstance(game.PlaceId, jid, LP)
        elseif M._ui then
            M._ui.notify("JobId không hợp lệ!")
        end
    end)
    UI.toggle(page, "Spam Join JobId", "Liên tục thử vào server cho đến khi trống chỗ", false, function(v)
        M._spamJobId = v
    end)

    UI.section(page, "ELITE HUNTER")
    UI.button(page, "Claim Elite Hunter", "Nhận nhiệm vụ săn Elite Hunter", function() M.eliteHunter() end)
    UI.button(page, "Elite progress", "Xem tổng số Elite Hunter đã hạ gục", function() M.eliteProgress() end)

    UI.section(page, "LEVIATHAN")
    UI.button(page, "Open Leviathan gate", "Mở cổng Leviathan (nếu đã đủ điều kiện)", function() M.leviathanGate() end)

    Core.register("events", M)
    return M
end

return M
