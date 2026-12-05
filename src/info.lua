-- Info & Status: Thông số người chơi + Bảng theo dõi trực tiếp Trạng thái Server (Moon, Mirage, Chalice, Elite, Cake Prince, Leviathan, Tyrant)
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local M = {}

local function commF(...)
    local r = RS:FindFirstChild("Remotes")
    local cf = r and r:FindFirstChild("CommF_")
    if cf then
        return pcall(function(...) return cf:InvokeServer(...) end, ...)
    end
end

local function formatTime(sec)
    sec = math.max(0, math.floor(sec))
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    local s = sec % 60
    return ("%02d:%02d:%02d"):format(h, m, s)
end

local function getMoonPhase()
    local sky = Lighting:FindFirstChildOfClass("Sky")
    local tex = sky and sky.MoonTextureId or ""
    if tex:find("9709149431") then return "🌕 Full Moon (100%)"
    elseif tex:find("9709149052") then return "🌔 75% (Sắp Full Moon)"
    elseif tex:find("9709143733") then return "🌓 50% (Bán nguyệt)"
    elseif tex:find("9709150401") then return "🌒 25%"
    elseif tex:find("9709135895") then return "🌑 New Moon (0%)"
    end
    return "🌙 Bình thường"
end

function M.init(Core, UI)
    M._core = Core

    local infoPage = UI.page("Info")
    local statusPage = UI.page("Status")

    local stPlayer, stLevel, stBeli, stFrag, stRace, stFruit, stPlayersCount
    if infoPage then
        UI.section(infoPage, "SCRIPT")
        local v1 = UI.stat(infoPage, "Phiên bản")
        v1.Text = "Zebis Hub v2.6 (Việt Hóa)"
        local v2 = UI.stat(infoPage, "Phím ẩn/hiện menu")
        v2.Text = "RightShift / Nút tròn nổi"

        UI.section(infoPage, "PLAYER")
        stPlayer = UI.stat(infoPage, "Tài khoản")
        stLevel  = UI.stat(infoPage, "Cấp độ (Level)")
        stBeli   = UI.stat(infoPage, "Tiền Beli")
        stFrag   = UI.stat(infoPage, "Điểm Fragments")
        stRace   = UI.stat(infoPage, "Tộc (Race)")
        stFruit  = UI.stat(infoPage, "Trái Ác Quỷ")
        stPlayersCount = UI.stat(infoPage, "Người chơi trong Server")
    end

    local svTime, svChalice, svMoon, svMirage, svPrehistoric, svFrozen, svElite, svCake, svLevi, svTyrant
    if statusPage then
        UI.section(statusPage, "THỜI GIAN & SỰ KIỆN HIẾM")
        svTime        = UI.stat(statusPage, "Thời gian Server chạy")
        svChalice     = UI.stat(statusPage, "Chalice / Fist (4h)")
        svMoon        = UI.stat(statusPage, "Chu kỳ Mặt Trăng")
        svMirage      = UI.stat(statusPage, "Đảo Bí Ẩn (Mirage)")
        svPrehistoric = UI.stat(statusPage, "Đảo Tiền Sử (Prehistoric)")
        svFrozen      = UI.stat(statusPage, "Frozen Dimension")

        UI.section(statusPage, "TRẠNG THÁI BOSS & CỔNG")
        svElite       = UI.stat(statusPage, "Elite Hunter")
        svCake        = UI.stat(statusPage, "Quái mở Cake Prince")
        svLevi        = UI.stat(statusPage, "Trạng thái Leviathan")
        svTyrant      = UI.stat(statusPage, "Mắt triệu hồi Tyrant")
    end

    Core.spawn(function()
        while task.wait(1.5) do
            -- Cập nhật tab Info
            if infoPage and infoPage.Visible then
                local d = LP:FindFirstChild("Data")
                stPlayer.Text = LP.Name
                stLevel.Text  = d and d:FindFirstChild("Level") and tostring(d.Level.Value) or "?"
                stBeli.Text   = d and d:FindFirstChild("Beli") and tostring(d.Beli.Value) or "?"
                stFrag.Text   = d and d:FindFirstChild("Fragments") and tostring(d.Fragments.Value) or "?"
                stRace.Text   = d and d:FindFirstChild("Race") and tostring(d.Race.Value) or "?"
                stFruit.Text  = d and d:FindFirstChild("DevilFruit") and tostring(d.DevilFruit.Value) or "Không có"
                stPlayersCount.Text = ("%d / %d"):format(#Players:GetPlayers(), Players.MaxPlayers)
            end

            -- Cập nhật tab Status
            if statusPage and statusPage.Visible then
                local dgt = Workspace.DistributedGameTime
                svTime.Text = formatTime(dgt)
                local rem4h = 14400 - (dgt % 14400)
                svChalice.Text = formatTime(rem4h) .. " nữa"
                svMoon.Text = getMoonPhase()

                local map = Workspace:FindFirstChild("Map")
                local loc = Workspace:FindFirstChild("_WorldOrigin") and Workspace._WorldOrigin:FindFirstChild("Locations")

                local hasMirage = (map and map:FindFirstChild("MysticIsland")) or (loc and loc:FindFirstChild("Mirage Island"))
                svMirage.Text = hasMirage and "✅ ĐANG XUẤT HIỆN" or "❌ Chưa có"
                svMirage.TextColor3 = hasMirage and Color3.fromRGB(95, 240, 145) or Color3.fromRGB(220, 100, 100)

                local hasPre = (map and map:FindFirstChild("PrehistoricIsland")) or (loc and loc:FindFirstChild("Prehistoric Island"))
                svPrehistoric.Text = hasPre and "✅ ĐANG XUẤT HIỆN" or "❌ Chưa có"
                svPrehistoric.TextColor3 = hasPre and Color3.fromRGB(95, 240, 145) or Color3.fromRGB(220, 100, 100)

                local hasFrozen = (map and map:FindFirstChild("FrozenDimension")) or (loc and loc:FindFirstChild("Frozen Dimension"))
                svFrozen.Text = hasFrozen and "✅ ĐANG XUẤT HIỆN" or "❌ Chưa có"
                svFrozen.TextColor3 = hasFrozen and Color3.fromRGB(95, 240, 145) or Color3.fromRGB(220, 100, 100)

                -- Elite Hunter
                local enemies = Workspace:FindFirstChild("Enemies")
                local eliteName = nil
                if enemies then
                    for _, name in ipairs({ "Deandre", "Diablo", "Urban" }) do
                        if enemies:FindFirstChild(name) then eliteName = name; break end
                    end
                end
                svElite.Text = eliteName and ("✅ " .. eliteName) or "❌ Chưa spawn"

                -- Cake Prince Counter
                local okCake, cakeLeft = commF("CakePrinceSpawner")
                if okCake and type(cakeLeft) == "string" then
                    local num = cakeLeft:match("%d+")
                    svCake.Text = num and ("Còn " .. num .. " quái") or "✅ Cổng đã mở!"
                else
                    svCake.Text = "Không khả dụng"
                end

                -- Leviathan
                local okLevi, leviInfo = commF("LeviathanWorker", "Check")
                svLevi.Text = okLevi and tostring(leviInfo) or "Chưa kích hoạt"

                -- Tyrant Eyes (Tiki Outpost)
                local eyesLit = 0
                pcall(function()
                    local tiki = map and map:FindFirstChild("TikiOutpost")
                    if tiki then
                        for _, obj in ipairs(tiki:GetDescendants()) do
                            if obj.Name:find("Eye") and obj:IsA("BasePart") and obj.Material == Enum.Material.Neon then
                                eyesLit = eyesLit + 1
                            end
                        end
                    end
                end)
                svTyrant.Text = ("%d / 4 Mắt sáng"):format(eyesLit)
            end
        end
    end)

    Core.register("info", M)
    return M
end

return M
