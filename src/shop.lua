-- Shop: Cửa hàng 3 Sea, Mua Võ (tự bay tới NPC), Kiếm, Súng, Haki, Redeem 37 Code, Titles, Haki Colors & Show Item
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local M = {}
M._legAuto = false
M._rengokuAuto = false
M._legTarget = "Shisui"

local REDEEM_CODES = {
    "LIGHTNINGABUSE", "KITT_RESET", "SUB2OFFICIALNOOBIE", "AXIORE", "BIGNEWS",
    "BLUXXY", "CHANDLER", "ENYU_IS_PRO", "FUDD10", "FUDD10_V2",
    "JCWK", "KITTGAMING", "MAGICBUS", "STARCODEHEO", "STRAWHATMAINE",
    "SUB2CAPTAINMAUI", "SUB2DAIGROCK", "SUB2FER999", "SUB2GAMERROBOT_EXP1",
    "SUB2GAMERROBOT_RESET1", "SUB2NOOBMASTER123", "SUB2UNCLEKIZARU",
    "TANTAIGAMING", "THEGREATACE", "ADMIN_TROLL", "SECRET_ADMIN",
    "EARN_FRUITS", "FIGHT4FRUIT", "NOEXPLOITER", "NOOB2ADMIN",
    "CODESLIDE", "ADMINHACKED", "ADMINDARE", "FRUITCONCEPTS",
    "KRAZYDARES", "TRIPLEABUSE", "SEATROLLING", "24NOADMIN", "REWARDFUN"
}

local FIGHTING_STYLES = {
    { name = "Dark Step",        cmd = "BuyBlackLeg",       pos = CFrame.new(-985, 14, 3989) },
    { name = "Electro",          cmd = "BuyElectro",        pos = CFrame.new(-5383, 14, -2150) },
    { name = "Water Kung Fu",    cmd = "BuyFishmanKarate",  pos = CFrame.new(61576, 18, 989) },
    { name = "Dragon Breath",    cmd = "BlackbeardReward",  arg2 = "DragonClaw", arg3 = "2", pos = CFrame.new(708, 185, 646) },
    { name = "Superhuman",       cmd = "BuySuperhuman",     pos = CFrame.new(1375, 247, -5187) },
    { name = "Death Step",       cmd = "BuyDeathStep",      pos = CFrame.new(6348, 297, -6764) },
    { name = "Sharkman Karate",  cmd = "BuySharkmanKarate", pos = CFrame.new(-2604, 239, -10315) },
    { name = "Electric Claw",    cmd = "BuyElectricClaw",   pos = CFrame.new(-10371, 331, -10131) },
    { name = "Dragon Talon",     cmd = "BuyDragonTalon",    pos = CFrame.new(5661, 1211, 864) },
    { name = "Godhuman",         cmd = "BuyGodhuman",       pos = CFrame.new(-13776, 334, -9876) },
    { name = "Sanguine Art",     cmd = "BuySanguineArt",    pos = CFrame.new(-16514, 23, -191) },
}

local SWORDS_BY_SEA = {
    Sea1 = {
        { name = "Cutlass",        cmd = "BuyItem", arg = "Cutlass" },
        { name = "Katana",         cmd = "BuyItem", arg = "Katana" },
        { name = "Iron Mace",      cmd = "BuyItem", arg = "Iron Mace" },
        { name = "Dual Katana",    cmd = "BuyItem", arg = "Dual Katana" },
        { name = "Triple Katana",  cmd = "BuyItem", arg = "Triple Katana" },
        { name = "Pipe",           cmd = "BuyItem", arg = "Pipe" },
        { name = "Dual-Headed Blade", cmd = "BuyItem", arg = "Dual-Headed Blade" },
        { name = "Bisento",        cmd = "BuyItem", arg = "Bisento" },
        { name = "Soul Cane",      cmd = "BuyItem", arg = "Soul Cane" },
    },
    Sea2 = {
        { name = "Midnight Blade", cmd = "Ectoplasm", arg = "BuyCheck", arg3 = 3 },
        { name = "Pole (1st Form)",cmd = "BuyItem", arg = "Pole" },
    },
    Sea3 = {
        { name = "Soul Guitar",    cmd = "soulGuitarBuy", arg = true },
    }
}

local GUNS_BY_SEA = {
    Sea1 = {
        { name = "Slingshot",      cmd = "BuyItem", arg = "Slingshot" },
        { name = "Musket",         cmd = "BuyItem", arg = "Musket" },
        { name = "Flintlock",      cmd = "BuyItem", arg = "Flintlock" },
        { name = "Refined Slingshot", cmd = "BuyItem", arg = "Refined Slingshot" },
        { name = "Refined Flintlock", cmd = "BuyItem", arg = "Refined Flintlock" },
        { name = "Cannon",         cmd = "BuyItem", arg = "Cannon" },
    },
    Sea2 = {
        { name = "Kabucha",        cmd = "BlackbeardReward", arg = "Slingshot", arg3 = "2" },
        { name = "Bizarre Rifle",  cmd = "Ectoplasm", arg = "BuyCheck", arg3 = 1 },
    },
    Sea3 = {
        { name = "Serpent Bow",    cmd = "BuyItem", arg = "Serpent Bow" },
    }
}

local function commF(...)
    local r = RS:FindFirstChild("Remotes")
    local cf = r and r:FindFirstChild("CommF_")
    if cf then
        return pcall(function(...) return cf:InvokeServer(...) end, ...)
    end
end

function M.redeemAllCodes(UI)
    local r = RS:FindFirstChild("Remotes")
    local redeem = r and r:FindFirstChild("Redeem")
    if not redeem then
        if UI then UI.notify("Không tìm thấy Remote Redeem!") end
        return
    end
    task.spawn(function()
        if UI then UI.notify("Đang nhập toàn bộ " .. #REDEEM_CODES .. " mã code...") end
        for _, code in ipairs(REDEEM_CODES) do
            pcall(function() redeem:InvokeServer(code) end)
            task.wait(0.15)
        end
        if UI then UI.notify("Đã hoàn tất nhập toàn bộ mã code!") end
    end)
end

function M.buyFightingStyle(style, UI)
    if style.arg2 then
        commF(style.cmd, style.arg2, style.arg3)
    else
        commF(style.cmd)
    end
    local tp = M._core and M._core.modules.teleport
    if tp and style.pos then
        tp.to(style.pos)
        if UI then UI.notify("Đã gửi lệnh mua & bay tới NPC " .. style.name) end
    end
end

function M.openGameMenu(menuName)
    pcall(function()
        local pg = LP:FindFirstChild("PlayerGui")
        local main = pg and pg:FindFirstChild("Main")
        if not main then return end
        if menuName == "Titles" then
            commF("getTitles")
            local t = main:FindFirstChild("Titles")
            if t then t.Visible = not t.Visible end
        elseif menuName == "Colors" then
            local c = main:FindFirstChild("Colors")
            if c then c.Visible = not c.Visible end
        elseif menuName == "FruitShop" then
            commF("GetFruits")
            local fs = main:FindFirstChild("FruitShop")
            if fs then fs.Visible = not fs.Visible end
        elseif menuName == "MirageShop" then
            commF("GetFruits", true)
            local fs = main:FindFirstChild("FruitShop")
            if fs then fs.Visible = not fs.Visible end
        end
    end)
end

-- Chế độ Show Item (Khoe toàn bộ vật phẩm trong kho)
function M.showAllInventoryItems(UI)
    pcall(function()
        local ok, inv = commF("getInventory")
        if ok and type(inv) == "table" then
            for _, item in ipairs(inv) do
                if type(item) == "table" and item.Name then
                    commF("LoadItem", item.Name)
                end
            end
            if UI then UI.notify("Đã tải toàn bộ vật phẩm kho lên hành trang!") end
        end
    end)
end

function M.stop()
    M._legAuto = false
    M._rengokuAuto = false
end

function M.init(Core, UI)
    M._core = Core

    -- Vòng lặp săn kiếm huyền thoại (Shisui, Saddi, Wando) & Auto Rengoku
    Core.spawn(function()
        while task.wait(2) do
            if M._legAuto then
                commF("LegendarySwordDealer", "1")
                commF("LegendarySwordDealer", "2")
                commF("LegendarySwordDealer", "3")
            end
            if M._rengokuAuto then
                local bp = LP:FindFirstChild("Backpack")
                local c = LP.Character
                local hasKey = (bp and bp:FindFirstChild("Hidden Key")) or (c and c:FindFirstChild("Hidden Key"))
                if hasKey then
                    local tp = Core.modules.teleport
                    if tp then tp.to(CFrame.new(6571, 299, -6967)) end
                end
            end
        end
    end)

    local seaList = {
        { sea = "Sea1", page = UI.page("Shop") },
        { sea = "Sea2", page = UI.page("Shop 2") },
        { sea = "Sea3", page = UI.page("Shop 3") },
    }

    for _, entry in ipairs(seaList) do
        local p = entry.page
        local sea = entry.sea
        if p then
            UI.section(p, "TIỆN ÍCH NHANH & CODE")
            UI.button(p, "Nhập toàn bộ 37 Redeem Code", "Tự động kích hoạt tất cả mã x2 EXP & Reset Stats", function()
                M.redeemAllCodes(UI)
            end)
            UI.button(p, "Mở bảng Danh hiệu (Titles)", "Mở giao diện đổi danh hiệu nhân vật", function()
                M.openGameMenu("Titles")
            end)
            UI.button(p, "Mở bảng Màu Haki (Colors)", "Mở giao diện đổi màu Aura/Haki", function()
                M.openGameMenu("Colors")
            end)
            UI.button(p, "Show Item (Tải toàn bộ kho đồ)", "Hiển thị toàn bộ vũ khí/vật phẩm sở hữu lên túi", function()
                M.showAllInventoryItems(UI)
            end)

            UI.section(p, "FIGHTING STYLES")
            local fsNames = {}
            for _, f in ipairs(FIGHTING_STYLES) do fsNames[#fsNames + 1] = f.name end
            local pickedFS = fsNames[1]
            UI.dropdown(p, "Chọn môn võ", "Chọn Fighting Style muốn mua / học lại", fsNames, function(v)
                pickedFS = v
            end)
            UI.button(p, "Mua / Học Fighting Style đã chọn", "Gửi lệnh mua & tự bay tới NPC nếu cần", function()
                for _, f in ipairs(FIGHTING_STYLES) do
                    if f.name == pickedFS then M.buyFightingStyle(f, UI); break end
                end
            end)

            UI.section(p, "HAKI & MOVEMENT")
            UI.button(p, "Mua Geppo (Air Jump)", "Học kỹ năng nhảy trên không ($10,000)", function() commF("BuyHaki", "Geppo") end)
            UI.button(p, "Mua Buso Haki (Aura)", "Học Haki Vũ Trang ($25,000)", function() commF("BuyHaki", "Buso") end)
            UI.button(p, "Mua Soru (Flash Step)", "Học kỹ năng dịch chuyển tức thời ($100,000)", function() commF("BuyHaki", "Soru") end)
            UI.button(p, "Mua Ken Haki (Observation)", "Học Haki Quan Sát ($750,000)", function()
                local tp = Core.modules.teleport
                if tp then tp.to(CFrame.new(-4607, 872, -1667)) end
                commF("KenTalk", "Buy")
            end)

            UI.section(p, "SWORDS")
            local swList = SWORDS_BY_SEA[sea] or {}
            if #swList > 0 then
                local swNames = {}
                for _, s in ipairs(swList) do swNames[#swNames + 1] = s.name end
                local pickedSw = swNames[1]
                UI.dropdown(p, "Chọn kiếm (" .. sea .. ")", "Danh sách kiếm bán tại Sea này", swNames, function(v) pickedSw = v end)
                UI.button(p, "Mua kiếm đã chọn", "Thanh toán bằng Beli / Fragments", function()
                    for _, s in ipairs(swList) do
                        if s.name == pickedSw then
                            if s.arg3 then commF(s.cmd, s.arg, s.arg3) else commF(s.cmd, s.arg) end
                            UI.notify("Đã gửi lệnh mua: " .. s.name)
                            break
                        end
                    end
                end)
            end

            UI.section(p, "GUNS")
            local gnList = GUNS_BY_SEA[sea] or {}
            if #gnList > 0 then
                local gnNames = {}
                for _, g in ipairs(gnList) do gnNames[#gnNames + 1] = g.name end
                local pickedGn = gnNames[1]
                UI.dropdown(p, "Chọn súng (" .. sea .. ")", "Danh sách súng bán tại Sea này", gnNames, function(v) pickedGn = v end)
                UI.button(p, "Mua súng đã chọn", "Thanh toán bằng Beli / Fragments", function()
                    for _, g in ipairs(gnList) do
                        if g.name == pickedGn then
                            if g.arg3 then commF(g.cmd, g.arg, g.arg3) else commF(g.cmd, g.arg) end
                            UI.notify("Đã gửi lệnh mua: " .. g.name)
                            break
                        end
                    end
                end)
            end

            if sea == "Sea2" then
                UI.section(p, "LEGENDARY SWORD (random dealer)")
                UI.dropdown(p, "Legendary target", "Chọn kiếm huyền thoại", { "Shisui", "Saddi", "Wando" }, function(v) M._legTarget = v end)
                UI.button(p, "Buy now (if present)", "Mua ngay nếu Dealer đang xuất hiện", function()
                    commF("LegendarySwordDealer", "1")
                    commF("LegendarySwordDealer", "2")
                    commF("LegendarySwordDealer", "3")
                end)
                UI.toggle(p, "Auto Buy Legendary Sword", "Tự động kiểm tra và mua kiếm huyền thoại", false, function(v) M._legAuto = v end)

                UI.section(p, "SPECIAL SWORDS")
                UI.toggle(p, "Auto Rengoku", "Tự mở rương khi nhặt được Hidden Key ở Ice Castle", false, function(v) M._rengokuAuto = v end)
            end

            UI.section(p, "SPECIAL & RACES")
            UI.button(p, "Đổi sang phe Pirates", "Gia nhập băng Hải Tặc", function() commF("SetTeam", "Pirates") end)
            UI.button(p, "Đổi sang phe Marines", "Gia nhập Hải Quân", function() commF("SetTeam", "Marines") end)
            UI.button(p, "Reroll Race (3,000 Fragments)", "Quay ngẫu nhiên tộc khác", function() commF("BlackbeardReward", "Reroll", "2") end)
            UI.button(p, "Reset Stats (2,500 Fragments)", "Hoàn trả toàn bộ điểm tiềm năng", function() commF("BlackbeardReward", "Refund", "2") end)
            UI.button(p, "Đổi tộc Ghoul (100 Ectoplasm)", "Yêu cầu đủ 100 Ectoplasm + Hellfire Torch", function() commF("Ectoplasm", "Change", 4) end)
            UI.button(p, "Đổi tộc Cyborg (2,500 Fragments)", "Yêu cầu đã mở khóa phòng bí mật", function() commF("CyborgTrainer", "Buy") end)
        end
    end

    Core.register("shop", M)
    return M
end

return M
