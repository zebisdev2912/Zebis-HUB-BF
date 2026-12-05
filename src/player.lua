-- Player: NoClip, Walk on Water, WalkSpeed, JumpPower, Auto Ken/Buso, Anti-AFK, Anti-Staff Kick
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    noclip = false,
    walkOnWater = false,
    speedOn = false,
    walkSpeed = 60,
    jumpOn = false,
    jumpPower = 120,
    autoKen = false,
    autoBuso = false,
    antiAfk = true,
    antiStaff = false,
}
M._waterPart = nil

local function commF(...)
    local r = RS:FindFirstChild("Remotes")
    local cf = r and r:FindFirstChild("CommF_")
    if cf then
        return pcall(function(...) return cf:InvokeServer(...) end, ...)
    end
end

local function restoreCollision()
    local c = LP.Character
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") and (p.Name == "UpperTorso" or p.Name == "LowerTorso" or p.Name == "Torso" or p.Name == "Head" or p.Name == "HumanoidRootPart") then
            p.CanCollide = true
        end
    end
end

local function destroyWaterPad()
    if M._waterPart then
        pcall(function() M._waterPart:Destroy() end)
        M._waterPart = nil
    end
end

function M.stop()
    M.config.noclip = false
    M.config.walkOnWater = false
    M.config.speedOn = false
    M.config.jumpOn = false
    M.config.autoKen = false
    M.config.autoBuso = false
    M.config.antiStaff = false
    restoreCollision()
    destroyWaterPad()
    local c = LP.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = 16
        hum.JumpPower = 50
    end
end

local function checkStaffPlayer(plr)
    if not M.config.antiStaff or not plr or plr == LP then return end
    pcall(function()
        local rank = plr:GetRankInGroup(4372130) -- Group chính thức của Blox Fruits
        if rank and rank >= 200 then
            LP:Kick("[Zebis Hub] Phát hiện Admin/Staff (" .. plr.Name .. ") vào server! Đã tự động thoát an toàn.")
        end
    end)
end

function M.init(Core, UI)
    M._core = Core

    -- Anti-AFK chống kick khi treo máy 20 phút
    Core.track(LP.Idled:Connect(function()
        if M.config.antiAfk then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
            end)
        end
    end))

    -- Anti-Staff kiểm tra khi có người mới vào server
    Core.track(Players.PlayerAdded:Connect(function(plr)
        checkStaffPlayer(plr)
    end))

    -- Stepped cho NoClip, Walk on Water, Speed & Jump
    Core.track(RunService.Stepped:Connect(function()
        local c = LP.Character
        if not c then return end
        local hum = c:FindFirstChildOfClass("Humanoid")
        local root = c:FindFirstChild("HumanoidRootPart")

        if M.config.noclip then
            for _, p in ipairs(c:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    p.CanCollide = false
                end
            end
        end

        if M.config.walkOnWater and root then
            if not M._waterPart or not M._waterPart.Parent then
                local pad = Instance.new("Part")
                pad.Name = "ZebisWaterPad"
                pad.Size = Vector3.new(28, 1, 28)
                pad.Transparency = 1
                pad.Anchored = true
                pad.CanCollide = true
                pad.Parent = Workspace
                M._waterPart = pad
            end
            -- Mặt nước Blox Fruits nằm quanh cao độ Y = 0
            local waterY = math.min(root.Position.Y - 3.1, -0.5)
            M._waterPart.CFrame = CFrame.new(root.Position.X, waterY, root.Position.Z)
        elseif M._waterPart then
            destroyWaterPad()
        end

        if hum then
            if M.config.speedOn then
                hum.WalkSpeed = M.config.walkSpeed
            end
            if M.config.jumpOn then
                hum.UseJumpPower = true
                hum.JumpPower = M.config.jumpPower
            end
        end
    end))

    -- Vòng lặp tự bật Haki Ken & Buso
    Core.spawn(function()
        while task.wait(1.2) do
            local c = LP.Character
            if not c then continue end

            if M.config.autoBuso and not c:FindFirstChild("HasBuso") then
                commF("Buso")
            end

            if M.config.autoKen then
                pcall(function()
                    local rem = RS:FindFirstChild("Remotes")
                    local commE = rem and rem:FindFirstChild("CommE")
                    if commE then
                        commE:FireServer("Ken", true)
                    end
                end)
            end
        end
    end)

    local p = UI.page("Player")
    if p then
        UI.section(p, "MOBILITY")
        UI.toggle(p, "NoClip", "Đi xuyên tường và vật cản", false, function(v)
            M.config.noclip = v
            if not v then restoreCollision() end
        end)
        UI.toggle(p, "Walk on Water", "Đi bộ trên mặt nước không bị mất máu", false, function(v)
            M.config.walkOnWater = v
            if not v then destroyWaterPad() end
        end)
        UI.toggle(p, "Speed boost", "Bật tăng tốc độ chạy", false, function(v)
            M.config.speedOn = v
            if not v then
                local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
                if hum then hum.WalkSpeed = 16 end
            end
        end)
        UI.numberInput(p, "Walk speed", "Nhập tốc độ chạy (mặc định 16)", 16, 350, 60, function(v)
            M.config.walkSpeed = v
        end)
        UI.toggle(p, "Super jump", "Bật nhảy cao", false, function(v)
            M.config.jumpOn = v
            if not v then
                local hum = LP.Character and LP.Character:FindFirstChildOfClass("Humanoid")
                if hum then hum.JumpPower = 50 end
            end
        end)
        UI.numberInput(p, "Jump power", "Nhập lực nhảy (mặc định 50)", 50, 500, 120, function(v)
            M.config.jumpPower = v
        end)

        UI.section(p, "HAKI")
        UI.toggle(p, "Auto Ken", "Tự động kích hoạt Observation Haki", false, function(v) M.config.autoKen = v end)
        UI.toggle(p, "Auto Buso", "Tự động bật Haki Vũ Trang khi hồi sinh", false, function(v) M.config.autoBuso = v end)

        UI.section(p, "UTILITY")
        UI.toggle(p, "Anti-AFK", "Chống kick khi treo máy quá 20 phút", true, function(v) M.config.antiAfk = v end)
        UI.toggle(p, "Anti-Staff Kick", "Tự thoát game nếu phát hiện Admin vào server", false, function(v)
            M.config.antiStaff = v
            if v then
                for _, plr in ipairs(Players:GetPlayers()) do checkStaffPlayer(plr) end
            end
        end)
    end

    Core.register("player", M)
    return M
end

return M
