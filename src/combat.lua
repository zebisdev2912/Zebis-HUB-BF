-- Combat: Fast Attack, Kill Aura, Silent Aim, Aimbot, Auto Skills, Follow/Spectate & Auto Bounty V4
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VIM = game:GetService("VirtualInputManager")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    range = 120,
    playerRange = 250,
    fastAttack = true,
    targetPlayers = false,
    killAura = false,
    auraRange = 180,
    lineOfSight = false,
    aimbot = false,
    silentAim = false,
    autoShoot = false,
    smoothness = 18,
    autoSkills = false,
    checkMastery = true,
    skillIntervalMs = 350,
    followNearest = false,
    duel1v1 = false,
    spectateNearest = false,
    -- Auto Bounty V4
    autoBounty = false,
    targetTeam = "All",
    farmMethod = "Nearest",
    skipFriends = true,
    skipCupHolders = true,
    noStun = true,
    invisibleKen = true,
    chatAfterKill = false,
    killMessage = "gg",
    safeZoneHp = 30,
    maxTargetTime = 45,
}

M._mobAuto = false
M._playerAuto = false
M._combo = 0
M._lastHit = 0
M._lastSkill = 0
M.lastHitId = nil
M._hooked = false
M._bountyTarget = nil
M._bountyStartTime = 0
M._bountyBlacklist = {}
M._bountyBv = nil

local SKILL_KEYS = { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F }

local function hrp()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function commF(...)
    local r = RS:FindFirstChild("Remotes")
    local cf = r and r:FindFirstChild("CommF_")
    if cf then
        return pcall(function(...) return cf:InvokeServer(...) end, ...)
    end
end

local function getNetRemotes()
    local mods = RS:FindFirstChild("Modules")
    local net = mods and mods:FindFirstChild("Net")
    if not net then return nil, nil end
    return net:FindFirstChild("RE/RegisterAttack"), net:FindFirstChild("RE/RegisterHit")
end

-- Lấy HitId từ môi trường script chiến đấu của game để đòn đánh luôn tính sát thương
function M.setupHitId()
    if M._hooked then return end
    M._hooked = true
    pcall(function()
        if getgc then
            for _, fn in ipairs(getgc(true)) do
                if type(fn) == "function" and islclosure and islclosure(fn) then
                    local upvals = getupvalues and getupvalues(fn)
                    if type(upvals) == "table" then
                        for _, v in pairs(upvals) do
                            if type(v) == "string" and #v >= 6 and #v <= 16 and v:match("^[a-fA-F0-9]+$") then
                                M.lastHitId = v
                            end
                        end
                    end
                end
            end
        end
    end)
end

function M.buso()
    local c = LP.Character
    if c and not c:FindFirstChild("HasBuso") then
        commF("Buso")
    end
end

function M.nearest(maxRange)
    local h = hrp()
    local enemies = Workspace:FindFirstChild("Enemies")
    if not (h and enemies) then return nil end
    local best, bestD = nil, maxRange or M.config.range
    for _, e in ipairs(enemies:GetChildren()) do
        local hum = e:FindFirstChildOfClass("Humanoid")
        local root = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
        if hum and hum.Health > 0 and root then
            local d = (root.Position - h.Position).Magnitude
            if d <= bestD then
                best, bestD = e, d
            end
        end
    end
    return best
end

local function hasLineOfSight(fromPos, targetChar)
    if not M.config.lineOfSight then return true end
    local root = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { LP.Character, targetChar }
    local res = Workspace:Raycast(fromPos, root.Position - fromPos, params)
    return res == nil
end

local function isValidPlayerTarget(plr)
    if not plr or plr == LP then return false end
    local c = plr.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    local root = c and c:FindFirstChild("HumanoidRootPart")
    if not (hum and root and hum.Health > 0) then return false end
    if c:FindFirstChildOfClass("ForceField") then return false end

    if M.config.targetTeam == "Pirates" and tostring(plr.Team) ~= "Pirates" then return false end
    if M.config.targetTeam == "Marines" and tostring(plr.Team) ~= "Marines" then return false end
    if M.config.targetTeam == "Enemy Team" and plr.Team == LP.Team and tostring(LP.Team) == "Marines" then return false end

    if M.config.skipFriends then
        local ok, isFr = pcall(function() return LP:IsFriendsWith(plr.UserId) end)
        if ok and isFr then return false end
    end

    if M.config.skipCupHolders then
        local bp = plr:FindFirstChild("Backpack")
        local function hasCup(box)
            if not box then return false end
            for _, t in ipairs(box:GetChildren()) do
                if t.Name:find("Cup") or t.Name:find("Chalice") or t.Name:find("Fist") or t.Name:find("Torch") then
                    return true
                end
            end
            return false
        end
        if hasCup(c) or hasCup(bp) then return false end
    end

    return true
end

function M.nearestPlayer(maxRange, method)
    local h = hrp()
    if not h then return nil end
    local best, bestScore = nil, math.huge
    local mode = method or "Nearest"
    for _, plr in ipairs(Players:GetPlayers()) do
        if isValidPlayerTarget(plr) and not M._bountyBlacklist[plr.UserId] then
            local c = plr.Character
            local root = c:FindFirstChild("HumanoidRootPart")
            local hum = c:FindFirstChildOfClass("Humanoid")
            local d = (root.Position - h.Position).Magnitude
            if d <= (maxRange or M.config.playerRange) and hasLineOfSight(h.Position, c) then
                local score = d
                if mode == "Lowest HP" then
                    score = hum.Health
                elseif mode == "Lowest Level" then
                    local lv = plr:FindFirstChild("Data") and plr.Data:FindFirstChild("Level")
                    score = lv and lv.Value or 9999
                end
                if score < bestScore then
                    bestScore = score
                    best = plr
                end
            end
        end
    end
    return best
end

function M.attackOnce(target)
    if not target then return end
    local model = target:IsA("Player") and target.Character or target
    if not model then return end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local part = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    if not (hum and part and hum.Health > 0) then return end

    local RegisterAttack, RegisterHit = getNetRemotes()
    M._combo = (M._combo % 4) + 1

    if RegisterAttack and RegisterHit then
        pcall(function()
            RegisterAttack:FireServer(0.4, M._combo)
            RegisterHit:FireServer(part, {}, nil, M.lastHitId)
        end)
    end

    -- Đánh thường cho Trái Ác Quỷ
    local c = LP.Character
    local tool = c and c:FindFirstChildOfClass("Tool")
    local h = hrp()
    if tool and tool.ToolTip == "Blox Fruit" and h then
        local lc = tool:FindFirstChild("LeftClickRemote")
        if lc then
            pcall(function() lc:FireServer((part.Position - h.Position).Unit, M._combo) end)
        end
    end
end

function M.attackPlayersInRange(range)
    local h = hrp()
    if not h then return end
    local r = range or M.config.playerRange
    for _, plr in ipairs(Players:GetPlayers()) do
        if isValidPlayerTarget(plr) then
            local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
            if root and (root.Position - h.Position).Magnitude <= r then
                M.attackOnce(plr)
            end
        end
    end
end

function M.useSkillsSmart(targetPos)
    local now = os.clock()
    if (now - M._lastSkill) * 1000 < (M.config.skillIntervalMs or 350) then return end
    M._lastSkill = now

    local c = LP.Character
    local tool = c and c:FindFirstChildOfClass("Tool")
    if not tool then return end

    local mastery = 999
    if M.config.checkMastery then
        local lv = tool:FindFirstChild("Level")
        if lv and lv:IsA("NumberValue") then mastery = lv.Value end
    end

    local reqMastery = { 1, 50, 125, 250, 300 }
    for idx, key in ipairs(SKILL_KEYS) do
        if mastery >= (reqMastery[idx] or 1) then
            pcall(function()
                VIM:SendKeyEvent(true, key, false, game)
                task.wait(0.02)
                VIM:SendKeyEvent(false, key, false, game)
            end)
        end
    end
end

-- Khôi phục Camera & vật lý khi tắt Follow / Spectate / Auto Bounty
function M.resetCameraAndBody()
    local cam = Workspace.CurrentCamera
    local c = LP.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if cam and hum then
        cam.CameraSubject = hum
    end
    if M._bountyBv then
        pcall(function() M._bountyBv:Destroy() end)
        M._bountyBv = nil
    end
end

function M.stop()
    M._mobAuto = false
    M._playerAuto = false
    M.config.killAura = false
    M.config.aimbot = false
    M.config.silentAim = false
    M.config.autoShoot = false
    M.config.autoSkills = false
    M.config.followNearest = false
    M.config.spectateNearest = false
    M.config.autoBounty = false
    M._bountyTarget = nil
    M.resetCameraAndBody()
    local tp = M._core and M._core.modules.teleport
    if tp and tp.stop then tp.stop() end
end

function M.setMobAuto(on)
    M._mobAuto = on and true or false
end

function M.setPlayerAuto(on)
    M._playerAuto = on and true or false
end

function M.init(Core, UI)
    M._core = Core
    M.setupHitId()

    -- Hook Silent Aim (hỗ trợ executor có hookmetamethod)
    pcall(function()
        if hookmetamethod and not M._silentHooked then
            M._silentHooked = true
            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                local method = getnamecallmethod()
                local args = { ... }
                if M.config.silentAim and not checkcaller() and (method == "FireServer" or method == "InvokeServer") then
                    local target = M._bountyTarget or M.nearestPlayer(450)
                    local tRoot = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
                    if tRoot then
                        for i, v in ipairs(args) do
                            if typeof(v) == "Vector3" then
                                args[i] = tRoot.Position
                            elseif typeof(v) == "CFrame" then
                                args[i] = tRoot.CFrame
                            end
                        end
                        return oldNamecall(self, unpack(args))
                    end
                end
                return oldNamecall(self, ...)
            end)
        end
    end)

    -- Vòng lặp Fast Attack / Kill Aura / Auto Skills / Auto Shoot
    Core.spawn(function()
        while task.wait(0.08) do
            local c = LP.Character
            local h = c and c:FindFirstChild("HumanoidRootPart")
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            if not (h and hum and hum.Health > 0) then continue end

            -- Chống choáng (No Stun)
            if M.config.noStun and M.config.autoBounty then
                if c:FindFirstChild("Stun") then c.Stun:Destroy() end
                if c:FindFirstChild("Busy") and c.Busy:IsA("BoolValue") then c.Busy.Value = false end
                hum.PlatformStand = false
            end

            -- Đánh quái độc lập
            if M._mobAuto then
                local mob = M.nearest(M.config.range)
                if mob then
                    M.buso()
                    M.attackOnce(mob)
                end
            end

            -- Tự đánh người chơi gần
            if M._playerAuto then
                M.buso()
                M.attackPlayersInRange(M.config.playerRange)
            end

            -- Kill Aura (Quái + Người trong bán kính)
            if M.config.killAura then
                M.buso()
                local mob = M.nearest(M.config.auraRange)
                if mob then M.attackOnce(mob) end
                M.attackPlayersInRange(M.config.auraRange)
            end

            -- Auto Skills độc lập
            if M.config.autoSkills then
                local target = M._bountyTarget or M.nearestPlayer(300) or M.nearest(200)
                if target then
                    local model = target:IsA("Player") and target.Character or target
                    local root = model and model:FindFirstChild("HumanoidRootPart")
                    if root then M.useSkillsSmart(root.Position) end
                end
            end

            -- Auto Shoot Gun
            if M.config.autoShoot then
                local tool = c:FindFirstChildOfClass("Tool")
                if tool and tool.ToolTip == "Gun" then
                    local target = M._bountyTarget or M.nearestPlayer(450)
                    local tRoot = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
                    if tRoot then
                        pcall(function()
                            local rem = tool:FindFirstChild("RemoteFunction") or tool:FindFirstChild("RemoteEvent")
                            if rem and rem:IsA("RemoteEvent") then
                                rem:FireServer(tRoot.Position)
                            elseif VIM then
                                VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
                                task.wait(0.02)
                                VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
                            end
                        end)
                    end
                end
            end
        end
    end)

    -- RenderStepped cho Aimbot khóa tâm & Spectate
    Core.track(RunService.RenderStepped:Connect(function()
        local cam = Workspace.CurrentCamera
        if not cam then return end

        if M.config.aimbot then
            local target = M._bountyTarget or M.nearestPlayer(500)
            local tRoot = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
            if tRoot then
                local desired = CFrame.lookAt(cam.CFrame.Position, tRoot.Position)
                local alpha = math.clamp(1 / math.max(1, (M.config.smoothness or 18) * 0.25), 0.05, 1)
                cam.CFrame = cam.CFrame:Lerp(desired, alpha)
            end
        end

        if M.config.spectateNearest then
            local target = M.nearestPlayer(5000)
            local tHum = target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
            if tHum then
                cam.CameraSubject = tHum
            end
        end
    end))

    -- Vòng lặp Follow Nearest & Auto Bounty V4
    Core.spawn(function()
        local tp = Core.modules.teleport
        while task.wait(0.12) do
            local c = LP.Character
            local h = c and c:FindFirstChild("HumanoidRootPart")
            local hum = c and c:FindFirstChildOfClass("Humanoid")
            if not (h and hum and hum.Health > 0) then continue end

            -- Follow Nearest Player
            if M.config.followNearest and not M.config.autoBounty then
                local plr = M.nearestPlayer(8000)
                local tRoot = plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
                if tRoot then
                    local behind = tRoot.CFrame * CFrame.new(0, 4, 6)
                    if (h.Position - behind.Position).Magnitude > 30 and tp then
                        tp.to(behind, 330)
                    else
                        h.CFrame = behind
                    end
                    if M.config.duel1v1 then
                        M.buso()
                        M.attackOnce(plr)
                        M.useSkillsSmart(tRoot.Position)
                    end
                end
            end

            -- Auto Bounty V4
            if M.config.autoBounty then
                local hpPct = (hum.Health / math.max(1, hum.MaxHealth)) * 100
                -- Rút lui lên cao khi máu thấp dưới ngưỡng an toàn
                if hpPct <= M.config.safeZoneHp then
                    local safeCF = CFrame.new(h.Position.X, math.max(h.Position.Y + 450, 950), h.Position.Z)
                    if tp then tp.to(safeCF, 350) else h.CFrame = safeCF end
                    continue
                end

                -- Kiểm tra mục tiêu hiện tại còn hợp lệ hay quá thời gian
                if M._bountyTarget then
                    local valid = isValidPlayerTarget(M._bountyTarget)
                    local timedOut = (os.clock() - M._bountyStartTime) > M.config.maxTargetTime
                    if not valid or timedOut then
                        if timedOut and M._bountyTarget then
                            M._bountyBlacklist[M._bountyTarget.UserId] = true
                        else
                            -- Vừa hạ gục mục tiêu thành công
                            if M.config.chatAfterKill then
                                pcall(function()
                                    local chatEvents = RS:FindFirstChild("DefaultChatSystemChatEvents")
                                    local say = chatEvents and chatEvents:FindFirstChild("SayMessageRequest")
                                    if say then say:FireServer(M.config.killMessage or "gg", "All") end
                                end)
                            end
                        end
                        M._bountyTarget = nil
                    end
                end

                if not M._bountyTarget then
                    M._bountyTarget = M.nearestPlayer(15000, M.config.farmMethod)
                    M._bountyStartTime = os.clock()
                end

                local target = M._bountyTarget
                local tRoot = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
                if tRoot then
                    local offset = M.config.invisibleKen and CFrame.new(0, 3, 5.5) or CFrame.new(0, 8, 0)
                    local dest = tRoot.CFrame * offset
                    if (h.Position - dest.Position).Magnitude > 35 and tp then
                        tp.to(dest, 335)
                    else
                        if tp and tp.cleanPhysics then tp.cleanPhysics() end
                        h.CFrame = dest
                        h.AssemblyLinearVelocity = Vector3.zero
                        M.buso()
                        M.attackOnce(target)
                        M.useSkillsSmart(tRoot.Position)
                    end
                end
            end
        end
    end)

    -- Dựng giao diện tab PVP
    local p = UI.page("PVP")
    if p then
        UI.section(p, "TẤN CÔNG CƠ BẢN")
        UI.toggle(p, "Fast attack", "Đánh siêu tốc không độ trễ", true, function(v) M.config.fastAttack = v end)
        UI.toggle(p, "Auto attack players", "Tự đánh người chơi trong tầm", false, function(v) M.setPlayerAuto(v) end)
        UI.numberInput(p, "Player range", "Tầm đánh người chơi (studs)", 20, 600, 250, function(v) M.config.playerRange = v end)
        UI.toggle(p, "Attack players while farming", "Tự đánh người chơi lại gần khi đang farm", false, function(v) M.config.targetPlayers = v end)

        UI.section(p, "KILL AURA")
        UI.toggle(p, "Kill aura", "Tự động tấn công toàn bộ quái & người xung quanh", false, function(v) M.config.killAura = v end)
        UI.numberInput(p, "Aura range", "Bán kính hào quang tấn công (studs)", 20, 400, 180, function(v) M.config.auraRange = v end)
        UI.toggle(p, "Line of sight", "Chỉ đánh mục tiêu không bị tường che khuất", false, function(v) M.config.lineOfSight = v end)

        UI.section(p, "AIMBOT")
        UI.toggle(p, "Aimbot", "Khóa camera mượt theo người chơi gần nhất", false, function(v) M.config.aimbot = v end)
        UI.toggle(p, "Silent Aim (Skills & Gun)", "Tự động bẻ hướng kỹ năng & đạn súng trúng mục tiêu", false, function(v) M.config.silentAim = v end)
        UI.toggle(p, "Auto Shoot Gun", "Tự động bóp cò khi đang cầm súng", false, function(v) M.config.autoShoot = v end)
        UI.numberInput(p, "Smoothness", "Độ mượt khóa tâm camera (3 - 100)", 3, 100, 18, function(v) M.config.smoothness = v end)

        UI.section(p, "AUTO SKILLS")
        UI.toggle(p, "Auto skills", "Tự động tung chiêu Z, X, C, V, F", false, function(v) M.config.autoSkills = v end)
        UI.toggle(p, "Check Mastery before skill", "Chỉ dùng chiêu đã đủ cấp Mastery", true, function(v) M.config.checkMastery = v end)
        UI.numberInput(p, "Skill interval (ms)", "Độ trễ giữa mỗi lần tung chiêu (ms)", 100, 2000, 350, function(v) M.config.skillIntervalMs = v end)

        UI.section(p, "PLAYERS")
        UI.toggle(p, "Follow nearest", "Tự động bay bám sát người chơi gần nhất", false, function(v)
            M.config.followNearest = v
            if not v then M.resetCameraAndBody() end
        end)
        UI.toggle(p, "1v1 (attack target)", "Tự đánh & dùng chiêu vào mục tiêu đang bám", false, function(v) M.config.duel1v1 = v end)
        UI.toggle(p, "Spectate nearest", "Chuyển camera theo dõi người chơi gần nhất", false, function(v)
            M.config.spectateNearest = v
            if not v then M.resetCameraAndBody() end
        end)

        UI.section(p, "AUTO BOUNTY V4")
        UI.toggle(p, "Auto Bounty", "Tự động săn người chơi trên toàn server", false, function(v)
            M.config.autoBounty = v
            M._bountyTarget = nil
            if not v then M.resetCameraAndBody() end
        end)
        UI.dropdown(p, "Target team", "Chọn phe mục tiêu săn", { "All", "Pirates", "Marines", "Enemy Team" }, function(v) M.config.targetTeam = v end)
        UI.dropdown(p, "Farm method", "Thứ tự ưu tiên mục tiêu", { "Nearest", "Lowest HP", "Lowest Level" }, function(v) M.config.farmMethod = v end)
        UI.toggle(p, "Don't attack friends", "Bỏ qua người chơi trong danh sách bạn bè", true, function(v) M.config.skipFriends = v end)
        UI.toggle(p, "Don't attack Cup holders", "Bỏ qua người đang cầm Cup / Chalice / Fist", true, function(v) M.config.skipCupHolders = v end)
        UI.toggle(p, "No stun", "Chống choáng & đứng yên khi dính hiệu ứng", true, function(v) M.config.noStun = v end)
        UI.toggle(p, "Invisible from Ken", "Đứng lệch sau lưng để né Observation Haki", true, function(v) M.config.invisibleKen = v end)
        UI.toggle(p, "Chat after kill", "Tự động gửi tin nhắn sau khi hạ gục", false, function(v) M.config.chatAfterKill = v end)
        UI.textbox(p, "Kill message (default: gg)", function(v)
            if v and v ~= "" then M.config.killMessage = v end
        end)
        UI.numberInput(p, "Safe zone HP %", "Bay lên trời hồi máu khi HP thấp dưới (%)", 10, 80, 30, function(v) M.config.safeZoneHp = v end)
        UI.numberInput(p, "Max time on target (s)", "Đổi mục tiêu khác nếu săn quá số giây", 15, 180, 45, function(v) M.config.maxTargetTime = v end)
    end

    Core.register("combat", M)
    return M
end

return M
