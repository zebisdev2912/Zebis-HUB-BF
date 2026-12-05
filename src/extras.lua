-- Extras: Thức tỉnh Tộc V4 (Temple of Time / Trial / Cần gạt) & Triệu hồi/Săn Boss VIP
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local M = {}
M._autoCakePrince = false
M._autoRipIndra = false

local function commF(...)
    local r = RS:FindFirstChild("Remotes")
    local cf = r and r:FindFirstChild("CommF_")
    if cf then
        return pcall(function(...) return cf:InvokeServer(...) end, ...)
    end
end

function M.stop()
    M._autoCakePrince = false
    M._autoRipIndra = false
    local tp = M._core and M._core.modules.teleport
    if tp and tp.stop then tp.stop() end
end

function M.init(Core, UI)
    M._core = Core

    Core.spawn(function()
        local tp = Core.modules.teleport
        local combat = Core.modules.combat
        while task.wait(0.25) do
            -- 1. Auto Cake Prince / Dough King
            if M._autoCakePrince then
                commF("CakePrinceSpawner", true)
                local enemies = Workspace:FindFirstChild("Enemies")
                local boss = enemies and (enemies:FindFirstChild("Dough King") or enemies:FindFirstChild("Cake Prince"))
                if boss then
                    local bRoot = boss:FindFirstChild("HumanoidRootPart")
                    if bRoot and tp then
                        tp.to(bRoot.CFrame * CFrame.new(0, 18, 0))
                        if combat then
                            combat.buso()
                            combat.attackOnce(boss)
                        end
                    end
                elseif tp then
                    tp.to(CFrame.new(-2151, 149, -12404))
                end
            end

            -- 2. Auto Rip Indra
            if M._autoRipIndra then
                local enemies = Workspace:FindFirstChild("Enemies")
                local boss = enemies and (enemies:FindFirstChild("rip_indra True Form") or enemies:FindFirstChild("rip_indra"))
                if boss then
                    local bRoot = boss:FindFirstChild("HumanoidRootPart")
                    if bRoot and tp then
                        tp.to(bRoot.CFrame * CFrame.new(0, 18, 0))
                        if combat then
                            combat.buso()
                            combat.attackOnce(boss)
                        end
                    end
                elseif tp then
                    tp.to(CFrame.new(-5556, 314, -2988))
                end
            end
        end
    end)

    local p = UI.page("Extras")
    if p then
        UI.section(p, "RACE V4")
        UI.button(p, "Check V4 progress", "Kiểm tra tiến độ thức tỉnh Tộc V4 (Ancient One)", function()
            local ok, res = commF("UpgradeRace", "Check")
            UI.notify("Trạng thái V4: " .. tostring(res))
        end)
        UI.button(p, "V4 trial teleport", "Dịch chuyển lên đỉnh Great Tree / Temple of Time", function()
            commF("requestEntrance", Vector3.new(28286.35, 14895.30, 102.62))
            UI.notify("Đã dịch chuyển tới Temple of Time!")
        end)
        UI.button(p, "Upgrade / Awaken race", "Nâng cấp bậc Tộc V4 với Ancient One", function()
            commF("UpgradeRace", "Buy")
            UI.notify("Đã gửi yêu cầu nâng cấp Tộc!")
        end)
        UI.button(p, "Reroll race", "Đổi ngẫu nhiên sang Tộc khác (3,000 Fragments)", function()
            commF("BlackbeardReward", "Reroll", "2")
        end)

        UI.section(p, "SPECIAL BOSSES")
        UI.button(p, "Spawn Cake Prince", "Mở cổng triệu hồi Cake Prince (cần đủ 500 quái)", function()
            commF("CakePrinceSpawner", true)
            UI.notify("Đã kích hoạt cổng Cake Prince!")
        end)
        UI.toggle(p, "Auto Cake Prince", "Tự mở cổng & hạ gục Cake Prince / Dough King", false, function(v)
            M._autoCakePrince = v
            if not v then M.stop() end
        end)
        UI.button(p, "Talk to Indra", "Bay tới bệ triệu hồi rip_indra (Castle on the Sea)", function()
            local tp = Core.modules.teleport
            if tp then tp.to(CFrame.new(-5556, 314, -2988)) end
        end)
        UI.toggle(p, "Auto Rip Indra", "Tự động bay tới & tiêu diệt rip_indra True Form", false, function(v)
            M._autoRipIndra = v
            if not v then M.stop() end
        end)
    end

    Core.register("extras", M)
    return M
end

return M
