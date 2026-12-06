--[[ Zebis Hub • Blox Fruits (Bản Việt Hóa & Tối Ưu Toàn Diện) ]]
local __MODULES = {}
local __LOADED = {}
local function __REQ(name)
    if __LOADED[name] ~= nil then return __LOADED[name] end
    local fn = __MODULES[name]
    assert(fn, 'Missing module: ' .. tostring(name))
    local res = fn()
    __LOADED[name] = res
    return res
end

__MODULES["core"] = function()
-- Core: Quản lý cấu hình, log, luồng chạy và dọn dẹp triệt để khi tắt chức năng / unload
local Core = {}
Core.config = {
    prefix = "[Zebis]",
    verbose = true,
    logToFile = false,
}
Core.logs = {}
Core._conns = {}
Core._threads = {}
Core._cleanups = {}
Core.modules = {}

local LOG_CAP = 1000
local spawn = (task and task.spawn) or function(f, ...) return coroutine.wrap(f)(...) end
local cancel = task and task.cancel

function Core.configure(overrides)
    for k, v in pairs(overrides or {}) do
        Core.config[k] = v
    end
    return Core.config
end

function Core.log(level, ...)
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do
        parts[i] = tostring(select(i, ...))
    end
    local msg = table.concat(parts, " ")
    local now = (os.clock and os.clock()) or 0
    Core.logs[#Core.logs + 1] = { t = now, level = level, msg = msg }
    if #Core.logs > LOG_CAP then
        table.remove(Core.logs, 1)
    end
    if Core.config.verbose then
        print(("%s %s: %s"):format(Core.config.prefix, level, msg))
    end
    return msg
end

function Core.info(...) return Core.log("INFO", ...) end
function Core.warn(...) return Core.log("WARN", ...) end

function Core.track(conn)
    if conn then
        Core._conns[#Core._conns + 1] = conn
    end
    return conn
end

function Core.spawn(fn, ...)
    local th = spawn(fn, ...)
    Core._threads[#Core._threads + 1] = th
    return th
end

function Core.onCleanup(fn)
    Core._cleanups[#Core._cleanups + 1] = fn
end

function Core.register(name, mod)
    Core.modules[name] = mod
    return mod
end

-- Dừng khẩn cấp toàn bộ chức năng đang chạy (dùng cho nút Tắt Tất Cả hoặc khi tắt từng mục)
function Core.stopAllFeatures()
    for name, m in pairs(Core.modules) do
        if name ~= "ui" and name ~= "info" and type(m) == "table" and type(m.stop) == "function" then
            pcall(m.stop)
        end
    end
    local ui = Core.modules.ui
    if ui and ui._toggles then
        for _, api in pairs(ui._toggles) do
            if api.Get and api.Get() == true and api.SetSilent then
                api.SetSilent(false)
            end
        end
    end
    Core.info("Đã dừng toàn bộ chức năng và khôi phục trạng thái nhân vật.")
end

local HttpService = game:GetService("HttpService")
local CONFIG_FILE = "Zebis_BF_config.json"

function Core.gatherConfig()
    local t = {}
    local ui = Core.modules.ui
    if ui and ui._controls then
        for key, c in pairs(ui._controls) do
            local ok, v = pcall(c.get)
            if ok and v ~= nil then
                t[key] = v
            end
        end
    end
    return t
end

function Core.applyConfig(data)
    local ui = Core.modules.ui
    if not (ui and ui._controls) then return end
    for key, v in pairs(data or {}) do
        local c = ui._controls[key]
        if c then
            pcall(c.set, v)
        end
    end
end

function Core.saveConfig(file)
    if not writefile then return false, "Thiếu hàm writefile" end
    local ok, s = pcall(function() return HttpService:JSONEncode(Core.gatherConfig()) end)
    if not ok then return false, "Lỗi mã hóa JSON" end
    return pcall(writefile, file or CONFIG_FILE, s)
end

function Core.loadConfig(file)
    file = file or CONFIG_FILE
    if not (isfile and readfile) then return false, "Thiếu hàm readfile" end
    local ok = pcall(isfile, file)
    if not (ok and isfile(file)) then return false, "Chưa có file cấu hình" end
    local rok, data = pcall(function() return HttpService:JSONDecode(readfile(file)) end)
    if rok and type(data) == "table" then
        Core.applyConfig(data)
        return true
    end
    return false, "Lỗi đọc file JSON"
end

local LAST_FILE = "Zebis_BF_lastcfg.txt"
local function cfgFile(name) return "Zebis_BF_cfg_" .. name .. ".json" end

function Core.listConfigs()
    local names = {}
    if not listfiles then return names end
    local ok, files = pcall(listfiles, "")
    if not ok or not files then ok, files = pcall(listfiles, ".") end
    if files then
        for _, f in ipairs(files) do
            local n = tostring(f):match("Zebis_BF_cfg_(.+)%.json$")
            if n then names[#names + 1] = n end
        end
    end
    return names
end

function Core.saveNamedConfig(name)
    if not writefile or not name or name == "" then return false end
    local ok, s = pcall(function() return HttpService:JSONEncode(Core.gatherConfig()) end)
    if not ok then return false end
    local wok = pcall(writefile, cfgFile(name), s)
    if wok then pcall(writefile, LAST_FILE, name) end
    return wok
end

function Core.loadNamedConfig(name)
    if not name or name == "" or not (isfile and readfile) then return false end
    local f = cfgFile(name)
    if not (pcall(isfile, f) and isfile(f)) then return false end
    local rok, data = pcall(function() return HttpService:JSONDecode(readfile(f)) end)
    if rok and type(data) == "table" then
        Core.applyConfig(data)
        if writefile then pcall(writefile, LAST_FILE, name) end
        return true
    end
    return false
end

function Core.loadLastConfig()
    if not (isfile and readfile) then return false end
    if not (pcall(isfile, LAST_FILE) and isfile(LAST_FILE)) then return false end
    local ok, name = pcall(readfile, LAST_FILE)
    if ok and name and name ~= "" then return Core.loadNamedConfig(name) end
    return false
end

function Core.unload()
    for _, m in pairs(Core.modules) do
        if type(m) == "table" and type(m.stop) == "function" then
            pcall(m.stop)
        end
    end
    for _, fn in ipairs(Core._cleanups) do pcall(fn) end
    for _, c in ipairs(Core._conns) do pcall(function() c:Disconnect() end) end
    for _, th in ipairs(Core._threads) do if cancel then pcall(cancel, th) end end
    Core._conns, Core._threads, Core._cleanups, Core.modules = {}, {}, {}, {}
end

return Core

end

__MODULES["ui"] = function()
-- UI: Giao diện thu gọn (495x325), chữ rõ nét, ô nhập số trực tiếp thay cho thanh kéo, Việt hóa tên chức năng
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local function detectInitialSea()
    local pid = game.PlaceId
    if pid == 2753915549 or pid == 85211729168715 then
        return "Sea1"
    elseif pid == 4442272183 or pid == 79091703265657 then
        return "Sea2"
    elseif pid == 7449423635 or pid == 100117331123089 then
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

local UI = {}
UI.tabs = {}
UI._current = nil
UI._controls = {}
UI._toggles = {}
UI._searchQ = ""
UI._currentSea = detectInitialSea()
UI._seaHooks = {}

local function register(page, title, api)
    if page and title and api and api.Get and api.Set then
        UI._controls[page.Name .. "/" .. title] = { get = api.Get, set = api.Set }
    end
end

local function seaMatches(tag, sea)
    if not tag then return true end
    return tag == sea or (tag:find(sea, 1, true) ~= nil)
end

local C = {
    bg      = Color3.fromRGB(16, 18, 24),
    side    = Color3.fromRGB(20, 22, 30),
    panel   = Color3.fromRGB(34, 37, 48),
    inputBg = Color3.fromRGB(26, 29, 38),
    line    = Color3.fromRGB(54, 57, 68),
    accent  = Color3.fromRGB(220, 48, 62),
    text    = Color3.fromRGB(242, 243, 246),
    dim     = Color3.fromRGB(165, 168, 178),
}
local TOGGLE_KEY = Enum.KeyCode.RightShift

local LOGO_URLS = {
    "https://raw.githubusercontent.com/zebisdev2912/Zebis-HUB-BF/main/assets/logo.png",
    "https://raw.githubusercontent.com/zebisdev2912/Zebis-HUB-BF/main/logo.png",
}
local LOGO_LOCAL_PATH = "ZebisHUB/logo.png"

local function ensureDir(filePath)
    if not makefolder then return end
    local folder = filePath:match("^(.+)/[^/]+$")
    if folder and folder ~= "" then pcall(makefolder, folder) end
end

local function downloadLogoToWorkspace()
    if not writefile then return false end
    ensureDir(LOGO_LOCAL_PATH)
    for _, url in ipairs(LOGO_URLS) do
        local okReq, body = pcall(function() return game:HttpGet(url) end)
        if okReq and type(body) == "string" and #body > 0 and not body:match("^404:") then
            if pcall(writefile, LOGO_LOCAL_PATH, body) then return true end
        end
    end
    return false
end

local function resolveLogoAsset()
    local getAsset = getcustomasset or getsynasset
    if not getAsset then return nil end
    local exists = false
    if isfile then
        local ok, res = pcall(isfile, LOGO_LOCAL_PATH)
        exists = ok and res and true or false
    end
    if not exists then exists = downloadLogoToWorkspace() end
    if exists then
        local okAsset, assetId = pcall(getAsset, LOGO_LOCAL_PATH)
        if okAsset and assetId and assetId ~= "" then return assetId end
    end
    return nil
end

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, o) end

local function tween(obj, props, duration)
    local ok, tw = pcall(function()
        local t = TweenService:Create(obj, TweenInfo.new(duration or 0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props)
        t:Play()
        return t
    end)
    return ok and tw or nil
end

-- Chỉ Việt hóa nhãn chức năng menu, giữ nguyên danh từ riêng trong game (Fruit, Sword, Beli, Fragments, tên NPC/Đảo/Boss...)
local VI = {
    ["Info"] = "Tổng quan",
    ["Status"] = "Trạng thái Server",
    ["Farm"] = "Cày cấp Sea 1",
    ["Farm 2"] = "Cày cấp Sea 2",
    ["Farm 3"] = "Cày cấp Sea 3",
    ["PVP"] = "Chiến đấu & PVP",
    ["Teleport"] = "Dịch chuyển",
    ["Sea"] = "Chuyển Sea",
    ["Fruit"] = "Trái Ác Quỷ",
    ["Shop"] = "Cửa hàng Sea 1",
    ["Shop 2"] = "Cửa hàng Sea 2",
    ["Shop 3"] = "Cửa hàng Sea 3",
    ["Raids/Events"] = "Raid & Sự kiện",
    ["Extras"] = "Tộc V4 & Boss VIP",
    ["ESP"] = "Định vị (ESP)",
    ["Tối Ưu FPS"] = "Tối ưu FPS",
    ["Player"] = "Nhân vật & Tiện ích",
    ["Config"] = "Cấu hình",
    ["Logs"] = "Nhật ký",

    ["SCRIPT"] = "THÔNG TIN SCRIPT",
    ["PLAYER"] = "CHỈ SỐ NGƯỜI CHƠI",
    ["LOADOUT"] = "TRANG BỊ HIỆN TẠI",
    ["MOBILITY"] = "DI CHUYỂN NHÂN VẬT",
    ["HAKI"] = "TỰ ĐỘNG BẬT HAKI",
    ["UTILITY"] = "TIỆN ÍCH HỆ THỐNG",
    ["AUTO RAID"] = "TỰ ĐỘNG ĐI RAID",
    ["SEA EVENTS"] = "SỰ KIỆN BIỂN & SERVER",
    ["ELITE HUNTER"] = "THỢ SĂN ELITE",
    ["LEVIATHAN"] = "SĂN LEVIATHAN",
    ["RACE V4"] = "THỨC TỈNH TỘC V4",
    ["SPECIAL BOSSES"] = "TRIỆU HỒI & SĂN BOSS VIP",

    ["Save config"] = "Lưu cấu hình hiện tại",
    ["Load config"] = "Tải cấu hình đã lưu",
    ["Refresh"] = "Làm mới",
    ["Clear"] = "Xóa nhật ký",
    ["NoClip"] = "Đi xuyên tường (NoClip)",
    ["Walk on Water"] = "Đi trên mặt nước",
    ["Speed boost"] = "Bật tăng tốc độ chạy",
    ["Walk speed"] = "Tốc độ chạy (nhập số)",
    ["Super jump"] = "Bật nhảy cao",
    ["Jump power"] = "Lực nhảy (nhập số)",
    ["Auto Ken"] = "Tự bật Observation Haki",
    ["Auto Buso"] = "Tự bật Buso Haki",
    ["Anti-AFK"] = "Chống kick treo máy (Anti-AFK)",
    ["Anti-Staff Kick"] = "Tự thoát khi gặp Admin/Staff",
    ["Auto Raid"] = "Tự động mua chip & đi Raid",
    ["Raid element"] = "Chọn loại chip Raid",
    ["Auto attack players"] = "Tự đánh người chơi gần",
    ["Player range"] = "Tầm đánh người chơi (studs)",
    ["Fast attack"] = "Đánh siêu nhanh (Fast Attack)",
    ["Attack players while farming"] = "Đánh người chơi khi đang farm",
    ["KILL AURA"] = "HÀO QUANG TẤN CÔNG (KILL AURA)",
    ["Kill aura"] = "Bật Kill Aura (Quái & Người)",
    ["Aura range"] = "Bán kính Kill Aura (studs)",
    ["Line of sight"] = "Chỉ đánh mục tiêu nhìn thấy",
    ["AIMBOT"] = "HỖ TRỢ NGẮM BẮN",
    ["Aimbot"] = "Khóa tâm vào người chơi gần",
    ["Silent Aim (Skills & Gun)"] = "Silent Aim (Tự bẻ đạn & chiêu)",
    ["Auto Shoot Gun"] = "Tự động bắn súng",
    ["Smoothness"] = "Độ mượt khóa tâm (3 - 100)",
    ["AUTO SKILLS"] = "TỰ ĐỘNG DÙNG CHIÊU",
    ["Auto skills"] = "Tự động bấm phím kỹ năng",
    ["Check Mastery before skill"] = "Kiểm tra Mastery trước khi tung chiêu",
    ["Skill interval (ms)"] = "Độ trễ giữa các chiêu (ms)",
    ["PLAYERS"] = "THEO DÕI NGƯỜI CHƠI",
    ["Follow nearest"] = "Bay bám theo người chơi gần nhất",
    ["1v1 (attack target)"] = "Tự đánh mục tiêu đang bám",
    ["Spectate nearest"] = "Theo dõi camera người gần nhất",
    ["AUTO BOUNTY V4"] = "TỰ ĐỘNG SĂN BOUNTY",
    ["Auto Bounty"] = "Bật tự động săn Bounty",
    ["Target team"] = "Phe mục tiêu",
    ["Farm method"] = "Ưu tiên chọn mục tiêu",
    ["Don't attack friends"] = "Bỏ qua bạn bè",
    ["Don't attack Cup holders"] = "Bỏ qua người cầm Cup",
    ["No stun"] = "Chống choáng (No Stun)",
    ["Invisible from Ken"] = "Né Observation Haki (đánh sau lưng)",
    ["Chat after kill"] = "Tự chat sau khi hạ gục",
    ["Kill message (default: gg)"] = "Nội dung chat sau khi hạ gục...",
    ["Safe zone HP %"] = "Mức máu rút lui an toàn (%)",
    ["Max time on target (s)"] = "Thời gian tối đa bám mục tiêu (giây)",

    ["Notify current position"] = "Xem tọa độ hiện tại",
    ["Set Spawn Here"] = "Đặt điểm hồi sinh tại đây",
    ["WAYPOINTS"] = "ĐIỂM LƯU TỌA ĐỘ",
    ["New waypoint name..."] = "Nhập tên điểm muốn lưu...",
    ["Save current position"] = "Lưu tọa độ đang đứng",
    ["SECOND SEA"] = "DI CHUYỂN SANG SEA 2",
    ["THIRD SEA"] = "DI CHUYỂN SANG SEA 3",
    ["Go to Experienced Captain"] = "Bay tới Experienced Captain",
    ["Auto Second Sea"] = "Tự động làm nhiệm vụ sang Sea 2",
    ["Auto Third Sea"] = "Tự động sang Sea 3 (Mr. Captain)",

    ["Auto level farm"] = "Tự động farm theo cấp độ",
    ["Farm Nearest"] = "Farm quái gần nhất (không nhận Quest)",
    ["Auto Next Island"] = "Tự chuyển đảo theo cấp độ",
    ["Quest"] = "Chọn nhiệm vụ (Quest)",
    ["Height offset"] = "Độ cao đứng trên đầu quái (studs)",
    ["Bring mob"] = "Tự động gom quái (Bring Mob)",
    ["Bring Distance"] = "Khoảng cách gom quái (studs)",
    ["Auto attack (mobs)"] = "Tự đánh quái gần (độc lập)",
    ["Attack range"] = "Tầm đánh quái (studs)",
    ["Auto equip"] = "Chọn vũ khí tự trang bị",
    ["Auto equip on"] = "Bật tự động cầm vũ khí",
    ["BOSS"] = "SĂN BOSS",
    ["Boss"] = "Chọn Boss cần săn",
    ["Farm Boss"] = "Tự động bay tới & săn Boss",
    ["Auto Saber"] = "Tự động săn Saber Expert",
    ["MATERIALS"] = "FARM NGUYÊN LIỆU",
    ["Material"] = "Chọn nguyên liệu cần farm",
    ["Material Farm"] = "Bật tự động farm nguyên liệu",
    ["STATS"] = "TỰ ĐỘNG CỘNG ĐIỂM",
    ["Stat"] = "Chọn chỉ số cộng điểm",
    ["Amount"] = "Số điểm cộng mỗi lần",
    ["Auto add points"] = "Bật tự động cộng điểm",

    ["Fruit ESP"] = "Định vị Trái Ác Quỷ (hiện tên thật)",
    ["Grab Fruit"] = "Tự động nhặt Trái Ác Quỷ rơi",
    ["Fruit Store"] = "Tự động cất Trái vào kho",
    ["DEALER"] = "CỬA HÀNG & QUAY TRÁI",
    ["Fruit snipe"] = "Tự mua Trái đã chọn khi mở bán",
    ["Auto Random Fruit"] = "Tự động quay Trái ngẫu nhiên",
    ["Fruit stock"] = "Mở bảng Blox Fruit Dealer",
    ["Awaken all abilities"] = "Thức tỉnh toàn bộ chiêu hiện tại",
    ["Awaken menu"] = "Mở giao diện Awakening",
    ["CHESTS & BERRIES"] = "NHẶT RƯƠNG & BERRY",
    ["Chest ESP"] = "Định vị rương trên bản đồ",
    ["Auto collect chests"] = "Tự động bay nhặt rương",
    ["Auto collect berries"] = "Tự động thu hoạch Berry",

    ["SWORDS"] = "MUA KIẾM (SWORDS)",
    ["GUNS"] = "MUA SÚNG (GUNS)",
    ["FIGHTING STYLES"] = "MUA VÕ (FIGHTING STYLES)",
    ["HAKI & MOVEMENT"] = "MUA HAKI & KỸ NĂNG DI CHUYỂN",
    ["ACCESSORIES"] = "MUA PHỤ KIỆN",
    ["SPECIAL & RACES"] = "ĐỔI TỘC & RESET CHỈ SỐ",
    ["LEGENDARY SWORD (random dealer)"] = "KIẾM HUYỀN THOẠI (DEALER ẨN)",
    ["Legendary target"] = "Chọn kiếm huyền thoại",
    ["Buy now (if present)"] = "Mua ngay nếu Dealer đang bán",
    ["Auto Buy Legendary Sword"] = "Tự động săn mua kiếm huyền thoại",
    ["SPECIAL SWORDS"] = "KIẾM ĐẶC BIỆT",
    ["Auto Rengoku"] = "Tự mở rương lấy kiếm Rengoku",

    ["Check raid status"] = "Kiểm tra trạng thái Raid",
    ["Pull nearby levers / prompts"] = "Tự gạt cần gạt / tương tác gần",
    ["Claim Elite Hunter"] = "Nhận nhiệm vụ Elite Hunter",
    ["Elite progress"] = "Xem tiến độ Elite Hunter",
    ["Open Leviathan gate"] = "Mở cổng Leviathan",
    ["Check V4 progress"] = "Kiểm tra tiến độ Tộc V4",
    ["V4 trial teleport"] = "Dịch chuyển tới phòng Trial V4",
    ["Upgrade / Awaken race"] = "Nâng cấp Tộc V2 / V3",
    ["Reroll race"] = "Đổi ngẫu nhiên Tộc (Reroll)",
    ["Spawn Cake Prince"] = "Triệu hồi Cake Prince",
    ["Auto Cake Prince"] = "Tự triệu hồi & săn Cake Prince",
    ["Talk to Indra"] = "Kích hoạt triệu hồi rip_indra",
    ["Auto Rip Indra"] = "Tự triệu hồi & săn rip_indra",
    ["Teleport to event"] = "Dịch chuyển tới sự kiện biển",
    ["Server hop"] = "Đổi Server ngẫu nhiên",
    ["Smart Server Hop (Low Players)"] = "Đổi Server ít người (<= 6 người)",
}

local function tr(v)
    if type(v) ~= "string" then return v end
    return VI[v] or v
end

function UI.build(Core)
    local host = (gethui and gethui()) or game:GetService("CoreGui")
    local old = host:FindFirstChild("ZebisHUB")
    if old then old:Destroy() end

    -- Đảm bảo cập nhật lại Sea khi build UI
    UI._currentSea = detectInitialSea()

    local gui = new("ScreenGui", {
        Name = "ZebisHUB",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, host)
    UI.gui, UI._core = gui, Core
    Core.onCleanup(function() if gui then gui:Destroy() end end)

    local logoAsset = resolveLogoAsset()
    local WIN_W, WIN_H, HEADER_H, SIDE_W = 495, 325, 42, 128

    local root = new("Frame", {
        Name = "Root",
        Size = UDim2.fromOffset(WIN_W, WIN_H),
        Position = UDim2.fromScale(0.5, 0.5),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, gui)
    corner(root, 10)
    new("UIStroke", { Color = Color3.fromRGB(145, 40, 55), Thickness = 1.2, Transparency = 0.15 }, root)

    local header = new("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, HEADER_H),
        BackgroundColor3 = Color3.fromRGB(20, 22, 30),
        BorderSizePixel = 0,
    }, root)
    new("Frame", {
        BackgroundColor3 = C.accent,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 2),
        Position = UDim2.new(0, 0, 1, -2),
    }, header)

    local mark = new("Frame", {
        BackgroundColor3 = C.accent,
        Size = UDim2.fromOffset(28, 28),
        Position = UDim2.fromOffset(9, 7),
        BorderSizePixel = 0,
        ClipsDescendants = true,
    }, header)
    corner(mark, 7)
    if logoAsset then
        new("ImageLabel", { Image = logoAsset, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(1, 1) }, mark)
    else
        new("TextLabel", { Text = "Z", Font = Enum.Font.GothamBlack, TextSize = 17, TextColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, mark)
    end

    new("TextLabel", {
        Text = "ZEBIS HUB",
        Font = Enum.Font.GothamBlack,
        TextSize = 16,
        TextColor3 = Color3.fromRGB(255, 255, 255),
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 150, 0, 18),
        Position = UDim2.fromOffset(44, 5),
    }, header)

    new("TextLabel", {
        Text = "BLOX FRUITS • BẢN VIỆT HÓA",
        Font = Enum.Font.GothamBold,
        TextSize = 8.5,
        TextColor3 = Color3.fromRGB(235, 115, 125),
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 170, 0, 12),
        Position = UDim2.fromOffset(44, 24),
    }, header)

    local stopAllBtn = new("TextButton", {
        Text = "Dừng hết",
        Font = Enum.Font.GothamBold,
        TextSize = 10,
        TextColor3 = Color3.fromRGB(255, 210, 110),
        BackgroundColor3 = Color3.fromRGB(48, 36, 22),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(58, 22),
        Position = UDim2.new(1, -118, 0, 10),
        AutoButtonColor = false,
    }, header)
    corner(stopAllBtn, 5)
    stopAllBtn.MouseButton1Click:Connect(function()
        Core.stopAllFeatures()
        UI.notify("Đã tắt toàn bộ chức năng đang chạy!")
    end)

    local minBtn = new("TextButton", {
        Text = "−",
        Font = Enum.Font.GothamBold,
        TextSize = 16,
        TextColor3 = C.text,
        BackgroundColor3 = Color3.fromRGB(34, 37, 48),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(22, 22),
        Position = UDim2.new(1, -54, 0, 10),
        AutoButtonColor = false,
    }, header)
    corner(minBtn, 5)

    local closeBtn = new("TextButton", {
        Text = "×",
        Font = Enum.Font.GothamBold,
        TextSize = 17,
        TextColor3 = Color3.fromRGB(255, 145, 150),
        BackgroundColor3 = Color3.fromRGB(52, 25, 33),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(22, 22),
        Position = UDim2.new(1, -28, 0, 10),
        AutoButtonColor = false,
    }, header)
    corner(closeBtn, 5)

    local side = new("Frame", {
        Name = "Side",
        Size = UDim2.new(0, SIDE_W, 1, -HEADER_H),
        Position = UDim2.fromOffset(0, HEADER_H),
        BackgroundColor3 = C.side,
        BorderSizePixel = 0,
    }, root)

    local searchWrap = new("Frame", {
        BackgroundColor3 = C.inputBg,
        BorderSizePixel = 0,
        Size = UDim2.new(1, -12, 0, 24),
        Position = UDim2.fromOffset(6, 6),
    }, side)
    corner(searchWrap, 5)

    local search = new("TextBox", {
        PlaceholderText = "Tìm tab...",
        Text = "",
        ClearTextOnFocus = false,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = C.text,
        PlaceholderColor3 = C.dim,
        BackgroundTransparency = 1,
        TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, -12, 1, 0),
        Position = UDim2.fromOffset(6, 0),
    }, searchWrap)

    local tabList = new("ScrollingFrame", {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = C.accent,
        Size = UDim2.new(1, 0, 1, -36),
        Position = UDim2.fromOffset(0, 34),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, side)
    new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, tabList)
    new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 6) }, tabList)
    UI._tabList = tabList

    local content = new("Frame", {
        Name = "Content",
        Size = UDim2.new(1, -SIDE_W, 1, -HEADER_H),
        Position = UDim2.fromOffset(SIDE_W, HEADER_H),
        BackgroundTransparency = 1,
    }, root)
    UI._pages = content

    search:GetPropertyChangedSignal("Text"):Connect(function()
        UI._searchQ = search.Text:lower()
        UI.refreshTabs()
    end)

    local dragging, ds, sp
    Core.track(header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, ds, sp = true, i.Position, root.Position
        end
    end))
    Core.track(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - ds
            root.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end))
    Core.track(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    local orb = new("ImageButton", {
        Name = "ZebisLogoToggle",
        Image = logoAsset or "",
        ScaleType = Enum.ScaleType.Fit,
        BackgroundColor3 = Color3.fromRGB(22, 24, 32),
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(40, 40),
        Position = UDim2.new(0, 14, 0, 80),
        Visible = true,
        AutoButtonColor = false,
        ZIndex = 50,
    }, gui)
    corner(orb, 10)
    local orbStroke = new("UIStroke", { Color = C.accent, Thickness = 1.5, Transparency = 0.1 }, orb)
    if not logoAsset then
        orb.BackgroundColor3 = C.accent
        new("TextLabel", { Text = "Z", Font = Enum.Font.GothamBlack, TextSize = 19, TextColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 51 }, orb)
    end

    local menuOpen = true
    local function setVisible(v)
        menuOpen = v and true or false
        if menuOpen then
            root.Visible = true
            orbStroke.Color = C.accent
            tween(root, { Size = UDim2.fromOffset(WIN_W, WIN_H) }, 0.16)
        else
            root.Visible = false
            orbStroke.Color = Color3.fromRGB(113, 214, 154)
        end
    end

    minBtn.MouseButton1Click:Connect(function() setVisible(false) end)
    closeBtn.MouseButton1Click:Connect(function() Core.unload() end)
    Core.track(UIS.InputBegan:Connect(function(i, gpe)
        if not gpe and i.KeyCode == TOGGLE_KEY then setVisible(not menuOpen) end
    end))

    local odrag, moved, ods, osp = false, false, nil, nil
    orb.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            odrag, moved, ods, osp = true, false, i.Position, orb.Position
        end
    end)
    Core.track(UIS.InputChanged:Connect(function(i)
        if odrag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - ods
            if math.abs(d.X) > 4 or math.abs(d.Y) > 4 then moved = true end
            orb.Position = UDim2.new(osp.X.Scale, osp.X.Offset + d.X, osp.Y.Scale, osp.Y.Offset + d.Y)
        end
    end))
    Core.track(UIS.InputEnded:Connect(function(i)
        if odrag and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
            odrag = false
            if not moved then setVisible(not menuOpen) end
        end
    end))

    UI._setVisible = setVisible
    return UI
end

function UI.addTab(name, desc, sea)
    local isVis = seaMatches(sea, UI._currentSea)
    local btn = new("TextButton", {
        Name = name,
        Text = "",
        AutoButtonColor = false,
        BackgroundColor3 = Color3.fromRGB(25, 28, 37),
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 27),
        Visible = isVis,
    }, UI._tabList)
    corner(btn, 6)
    local activeMark = new("Frame", {
        Name = "ActiveMark",
        BackgroundColor3 = C.accent,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 3, 1, -8),
        Position = UDim2.fromOffset(0, 4),
        Visible = false,
    }, btn)
    corner(activeMark, 2)
    new("TextLabel", {
        Name = "Name",
        Text = tr(name),
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -10, 1, 0),
        Position = UDim2.fromOffset(8, 0),
    }, btn)

    local page = new("ScrollingFrame", {
        Name = name,
        Visible = false,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 1, 0),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.accent,
    }, UI._pages)
    new("UIListLayout", { Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    new("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingBottom = UDim.new(0, 8) }, page)

    btn.MouseButton1Click:Connect(function() UI.select(name) end)
    UI.tabs[name] = { button = btn, page = page, sea = sea }
    if not UI._current and isVis then UI.select(name) end
    return page
end

function UI.page(name)
    local t = UI.tabs[name]
    return t and t.page
end

function UI.refreshTabs()
    local firstVisible
    for name, t in pairs(UI.tabs) do
        local seaOk = seaMatches(t.sea, UI._currentSea)
        local sOk = UI._searchQ == "" or (name:lower():find(UI._searchQ, 1, true) ~= nil) or (tr(name):lower():find(UI._searchQ, 1, true) ~= nil)
        t.button.Visible = seaOk and sOk
        if seaOk and sOk then firstVisible = firstVisible or name end
    end
    local cur = UI.tabs[UI._current]
    if firstVisible and (not cur or not cur.button.Visible) then UI.select(firstVisible) end
end

function UI.onSea(fn)
    UI._seaHooks[#UI._seaHooks + 1] = fn
    pcall(fn, UI._currentSea)
end

function UI.setSea(sea)
    if not sea then return end
    local changed = (sea ~= UI._currentSea)
    UI._currentSea = sea
    UI.refreshTabs()
    if changed then
        for _, fn in ipairs(UI._seaHooks) do pcall(fn, sea) end
    end
end

function UI.select(name)
    for n, t in pairs(UI.tabs) do
        local on = (n == name)
        t.page.Visible = on
        t.button.BackgroundColor3 = on and Color3.fromRGB(48, 29, 38) or Color3.fromRGB(25, 28, 37)
        t.button:FindFirstChild("Name").TextColor3 = on and Color3.fromRGB(255, 130, 142) or C.text
        local mark = t.button:FindFirstChild("ActiveMark")
        if mark then mark.Visible = on end
    end
    UI._current = name
end

local function rowBase(page, h, title, desc, rightPad)
    local rowH = h or 38
    local padR = rightPad or 115
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, rowH) }, page)
    new("TextLabel", {
        Name = "Title",
        Text = tr(title or ""),
        Font = Enum.Font.GothamBold,
        TextSize = 12.5,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.new(1, -padR, 0, 15),
        Position = UDim2.fromOffset(2, desc and 4 or math.floor((rowH - 15) / 2)),
    }, f)
    if desc then
        new("TextLabel", {
            Name = "Desc",
            Text = tr(desc),
            Font = Enum.Font.Gotham,
            TextSize = 10.5,
            TextColor3 = C.dim,
            TextXAlignment = Enum.TextXAlignment.Left,
            BackgroundTransparency = 1,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Size = UDim2.new(1, -padR, 0, 13),
            Position = UDim2.fromOffset(2, 20),
        }, f)
    end
    new("Frame", {
        BackgroundColor3 = C.line,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 1),
        Position = UDim2.new(0, 0, 1, -1),
    }, f)
    return f
end

function UI.section(page, title)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22) }, page)
    new("TextLabel", {
        Text = tr(title),
        Font = Enum.Font.GothamBold,
        TextSize = 10.5,
        TextColor3 = C.accent,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Bottom,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, -2),
    }, f)
    return f
end

function UI.button(page, title, desc, cb)
    local f = rowBase(page, 38, title, desc, 30)
    new("TextLabel", {
        Text = "›",
        Font = Enum.Font.GothamBold,
        TextSize = 18,
        TextColor3 = C.dim,
        BackgroundTransparency = 1,
        Size = UDim2.fromOffset(20, 38),
        Position = UDim2.new(1, -22, 0, 0),
    }, f)
    local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ZIndex = 3 }, f)
    hit.MouseButton1Click:Connect(function() if cb then cb() end end)
    return hit
end

function UI.toggle(page, title, desc, default, cb)
    local f = rowBase(page, 38, title, desc, 48)
    local knob = new("TextButton", {
        Text = "",
        AutoButtonColor = false,
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(36, 18),
        Position = UDim2.new(1, -40, 0.5, -9),
    }, f)
    corner(knob, 9)
    local dot = new("Frame", {
        BackgroundColor3 = C.dim,
        BorderSizePixel = 0,
        Size = UDim2.fromOffset(12, 12),
        Position = UDim2.fromOffset(3, 3),
    }, knob)
    corner(dot, 6)

    local state = default and true or false
    local api = {}
    local function renderState(s)
        dot.Position = s and UDim2.new(1, -15, 0, 3) or UDim2.fromOffset(3, 3)
        dot.BackgroundColor3 = s and Color3.new(1, 1, 1) or C.dim
        knob.BackgroundColor3 = s and C.accent or C.panel
    end
    function api.SetSilent(v)
        state = v and true or false
        renderState(state)
    end
    function api.Set(v)
        state = v and true or false
        renderState(state)
        if cb then cb(state) end
    end
    function api.Get() return state end

    knob.MouseButton1Click:Connect(function() api.Set(not state) end)
    if state then api.Set(true) end
    register(page, title, api)
    UI._toggles[#UI._toggles + 1] = api
    return api
end

function UI.numberInput(page, title, desc, min, max, default, cb)
    local f = rowBase(page, 38, title, desc, 84)
    local box = new("TextBox", {
        Text = tostring(default or min),
        PlaceholderText = ("%d-%d"):format(min, max),
        ClearTextOnFocus = false,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = C.accent,
        PlaceholderColor3 = C.dim,
        BackgroundColor3 = C.inputBg,
        BorderSizePixel = 0,
        TextXAlignment = Enum.TextXAlignment.Center,
        Size = UDim2.fromOffset(74, 24),
        Position = UDim2.new(1, -76, 0.5, -12),
    }, f)
    corner(box, 5)
    new("UIStroke", { Color = C.line, Thickness = 1 }, box)

    local value = math.clamp(default or min, min, max)
    local api = {}
    function api.Set(v)
        local num = tonumber(v)
        if not num then
            box.Text = tostring(value)
            return
        end
        value = math.clamp(math.floor(num + 0.5), min, max)
        box.Text = tostring(value)
        if cb then cb(value) end
    end
    function api.Get() return value end

    box.FocusLost:Connect(function()
        api.Set(box.Text)
    end)

    api.Set(value)
    register(page, title, api)
    return api
end

UI.slider = UI.numberInput

function UI.dropdown(page, title, desc, options, cb)
    local ROW, ITEM = 38, 22
    local listH = math.min(#options, 6) * ITEM
    local f = rowBase(page, ROW, title, desc, 132)
    f.ClipsDescendants = false
    local btn = new("TextButton", {
        Text = tr(options[1] or "-") .. "  ▾",
        Font = Enum.Font.GothamBold,
        TextSize = 11.5,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Right,
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.fromOffset(126, ROW),
        Position = UDim2.new(1, -128, 0, 0),
        ZIndex = 3,
    }, f)
    local list = new("ScrollingFrame", {
        Visible = false,
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        ZIndex = 6,
        Size = UDim2.new(1, -4, 0, listH),
        Position = UDim2.new(0, 2, 0, ROW - 2),
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollBarThickness = 3,
    }, f)
    corner(list, 6)
    new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, list)

    local current = options[1]
    local api = { Get = function() return current end, frame = f }
    local function setOpen(v)
        list.Visible = v
        f.Size = UDim2.new(1, 0, 0, v and (ROW + listH) or ROW)
    end
    function api.Set(opt)
        current = opt
        btn.Text = tostring(tr(opt)) .. "  ▾"
        if cb then cb(opt) end
    end
    for _, opt in ipairs(options) do
        local o = new("TextButton", {
            Text = "  " .. tr(opt),
            Font = Enum.Font.Gotham,
            TextSize = 11.5,
            TextColor3 = C.text,
            TextXAlignment = Enum.TextXAlignment.Left,
            BackgroundColor3 = C.panel,
            BorderSizePixel = 0,
            AutoButtonColor = true,
            Size = UDim2.new(1, 0, 0, ITEM),
            ZIndex = 7,
        }, list)
        o.MouseButton1Click:Connect(function()
            api.Set(opt)
            setOpen(false)
        end)
    end
    btn.MouseButton1Click:Connect(function() setOpen(not list.Visible) end)
    register(page, title, api)
    return api
end

function UI.stat(page, label)
    local f = new("Frame", { BackgroundColor3 = C.panel, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 24) }, page)
    corner(f, 5)
    new("TextLabel", {
        Text = tr(label),
        Font = Enum.Font.Gotham,
        TextSize = 11.5,
        TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundTransparency = 1,
        Size = UDim2.new(0.46, -8, 1, 0),
        Position = UDim2.fromOffset(8, 0),
    }, f)
    local v = new("TextLabel", {
        Text = "",
        Font = Enum.Font.GothamBold,
        TextSize = 11.5,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Right,
        BackgroundTransparency = 1,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.new(0.54, -8, 1, 0),
        Position = UDim2.new(0.46, 0, 0, 0),
    }, f)
    new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 2) }, page)
    return v
end

function UI.textbox(page, placeholder, cb)
    local f = rowBase(page, 34, nil, nil, 0)
    local box = new("TextBox", {
        PlaceholderText = tr(placeholder or ""),
        Text = "",
        ClearTextOnFocus = false,
        Font = Enum.Font.Gotham,
        TextSize = 11.5,
        TextColor3 = C.text,
        PlaceholderColor3 = C.dim,
        BackgroundColor3 = C.inputBg,
        BorderSizePixel = 0,
        TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, -4, 0, 24),
        Position = UDim2.new(0, 2, 0, 5),
    }, f)
    corner(box, 5)
    new("UIPadding", { PaddingLeft = UDim.new(0, 8) }, box)
    box.FocusLost:Connect(function(enter) if cb then cb(box.Text, enter) end end)
    return box
end

function UI.output(page)
    local f = new("Frame", { Size = UDim2.new(1, 0, 0, 165), BackgroundColor3 = C.side, BorderSizePixel = 0 }, page)
    corner(f, 6)
    return new("TextLabel", {
        Text = "",
        Font = Enum.Font.Code,
        TextSize = 11,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -10, 1, -10),
        Position = UDim2.fromOffset(5, 5),
    }, f)
end

function UI.notify(text, duration)
    if not UI.gui then return end
    local holder = UI._toasts
    if not holder then
        holder = new("Frame", {
            Name = "Toasts",
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -10, 1, -10),
            Size = UDim2.fromOffset(230, 220),
        }, UI.gui)
        local l = new("UIListLayout", { Padding = UDim.new(0, 4), VerticalAlignment = Enum.VerticalAlignment.Bottom }, holder)
        l.HorizontalAlignment = Enum.HorizontalAlignment.Right
        UI._toasts = holder
    end
    local t = new("TextLabel", {
        Text = "  " .. text,
        Font = Enum.Font.GothamBold,
        TextSize = 11.5,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 26),
        TextWrapped = true,
    }, holder)
    corner(t, 6)
    task.delay(duration or 3, function() if t then t:Destroy() end end)
    return t
end

function UI.stop()
    if UI.gui then UI.gui:Destroy() end
    UI.tabs, UI._current = {}, nil
end

return UI

end

__MODULES["teleport"] = function()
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

end

__MODULES["combat"] = function()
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

end

__MODULES["farm"] = function()
-- Farm: Safe init (always OFF on script run), instant cancel on toggle OFF, anti-water dive, Lv 1-3000 + Live Spawn Sync + Full AoE Group Attack + Dynamic Skill Selector + Auto English Game UI.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local LocalizationService = game:GetService("LocalizationService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    questInterval = 5,
    attackInterval = 0.16,
    heightOffset = 14,
    hoverRange = 250,
    bring = true,
    bringDistance = 300,
    useSkillsInFarm = false,
    skills = {
        Z = true,
        X = true,
        C = true,
        V = true,
        F = false,
    },
    equip = true,
    equipType = "Melee",
    equipExactName = "Auto (Theo loại)",
    stat = "Melee",
    statAmount = 1,
}
M._mobName = nil
M._anchor, M._collecting = nil, false
M._fruitSkip = setmetatable({}, { __mode = "k" })
M._fruitTries = setmetatable({}, { __mode = "k" })
M._bringing = {}
M._bringPos = {}
M._simTick = 0
M._bv = nil
M._farmGen = 0
M._lastSkillTick = 0
M._levelToggles = {}
M._nearestToggles = {}
M._bossToggles = {}
M._matToggles = {}
M._nextIslandToggles = {}
M._skillPanels = {}
M.stats = { "Melee", "Defense", "Sword", "Gun", "Blox Fruit" }

local WEAPON_SKILL_KEYS = {
    ["Melee"] = { "Z", "X", "C" },
    ["Sword"] = { "Z", "X" },
    ["Gun"] = { "Z", "X" },
    ["Blox Fruit"] = { "Z", "X", "C", "V", "F" },
}

M.sea1 = {
    { id = "BanditQuest1",  tier = 1, level = 1,   mob = "Bandit",              label = "Bandit (Lv 1)" },
    { id = "JungleQuest",   tier = 1, level = 10,  mob = "Monkey",              label = "Monkey (Lv 10)" },
    { id = "JungleQuest",   tier = 2, level = 15,  mob = "Gorilla",             label = "Gorilla (Lv 15)" },
    { id = "BuggyQuest1",   tier = 1, level = 30,  mob = "Pirate",              label = "Pirate (Lv 30)" },
    { id = "BuggyQuest1",   tier = 2, level = 40,  mob = "Brute",               label = "Brute (Lv 40)" },
    { id = "DesertQuest",   tier = 1, level = 60,  mob = "Desert Bandit",       label = "Desert Bandit (Lv 60)" },
    { id = "DesertQuest",   tier = 2, level = 75,  mob = "Desert Officer",      label = "Desert Officer (Lv 75)" },
    { id = "SnowQuest",     tier = 1, level = 90,  mob = "Snow Bandit",         label = "Snow Bandit (Lv 90)" },
    { id = "SnowQuest",     tier = 2, level = 100, mob = "Snowman",             label = "Snowman (Lv 100)" },
    { id = "MarineQuest2",  tier = 1, level = 120, mob = "Chief Petty Officer", label = "Chief Petty Officer (Lv 120)" },
    { id = "MarineQuest2",  tier = 2, level = 130, mob = "Vice Admiral",        label = "Vice Admiral (Lv 130)" },
    { id = "SkyQuest",      tier = 1, level = 150, mob = "Sky Bandit",          label = "Sky Bandit (Lv 150)" },
    { id = "SkyQuest",      tier = 2, level = 175, mob = "Dark Master",         label = "Dark Master (Lv 175)" },
    { id = "PrisonerQuest", tier = 1, level = 190, mob = "Prisoner",            label = "Prisoner (Lv 190)" },
    { id = "PrisonerQuest", tier = 2, level = 210, mob = "Dangerous Prisoner",  label = "Dangerous Prisoner (Lv 210)" },
    { id = "ColosseumQuest",tier = 1, level = 250, mob = "Toga Warrior",        label = "Toga Warrior (Lv 250)" },
    { id = "ColosseumQuest",tier = 2, level = 275, mob = "Gladiator",           label = "Gladiator (Lv 275)" },
    { id = "MagmaQuest",    tier = 1, level = 300, mob = "Military Soldier",    label = "Military Soldier (Lv 300)" },
    { id = "MagmaQuest",    tier = 2, level = 325, mob = "Military Spy",        label = "Military Spy (Lv 325)" },
    { id = "FishmanQuest",  tier = 1, level = 375, mob = "Fishman Warrior",     label = "Fishman Warrior (Lv 375)" },
    { id = "FishmanQuest",  tier = 2, level = 400, mob = "Fishman Commando",    label = "Fishman Commando (Lv 400)" },
    { id = "SkyExp1Quest",  tier = 1, level = 450, mob = "God's Guard",         label = "God's Guard (Lv 450)" },
    { id = "SkyExp1Quest",  tier = 2, level = 475, mob = "Shanda",              label = "Shanda (Lv 475)" },
    { id = "SkyExp2Quest",  tier = 1, level = 525, mob = "Royal Squad",         label = "Royal Squad (Lv 525)" },
    { id = "SkyExp2Quest",  tier = 2, level = 550, mob = "Royal Soldier",       label = "Royal Soldier (Lv 550)" },
    { id = "FountainQuest", tier = 1, level = 625, mob = "Galley Pirate",       label = "Galley Pirate (Lv 625)" },
    { id = "FountainQuest", tier = 2, level = 650, mob = "Galley Captain",      label = "Galley Captain (Lv 650)" },
}

M.sea2 = {
    { id = "Area1Quest",        tier = 1, level = 700,  mob = "Raider",            label = "Raider (Lv 700)" },
    { id = "Area1Quest",        tier = 2, level = 725,  mob = "Mercenary",         label = "Mercenary (Lv 725)" },
    { id = "Area2Quest",        tier = 1, level = 775,  mob = "Swan Pirate",       label = "Swan Pirate (Lv 775)" },
    { id = "Area2Quest",        tier = 2, level = 800,  mob = "Factory Staff",     label = "Factory Staff (Lv 800)" },
    { id = "MarineQuest3",      tier = 1, level = 875,  mob = "Marine Lieutenant", label = "Marine Lieutenant (Lv 875)" },
    { id = "MarineQuest3",      tier = 2, level = 900,  mob = "Marine Captain",    label = "Marine Captain (Lv 900)" },
    { id = "ZombieQuest",       tier = 1, level = 950,  mob = "Zombie",            label = "Zombie (Lv 950)" },
    { id = "ZombieQuest",       tier = 2, level = 975,  mob = "Vampire",           label = "Vampire (Lv 975)" },
    { id = "SnowMountainQuest", tier = 1, level = 1000, mob = "Snow Trooper",      label = "Snow Trooper (Lv 1000)" },
    { id = "SnowMountainQuest", tier = 2, level = 1050, mob = "Winter Warrior",    label = "Winter Warrior (Lv 1050)" },
    { id = "IceSideQuest",      tier = 1, level = 1100, mob = "Lab Subordinate",   label = "Lab Subordinate (Lv 1100)" },
    { id = "IceSideQuest",      tier = 2, level = 1125, mob = "Horned Warrior",    label = "Horned Warrior (Lv 1125)" },
    { id = "FireSideQuest",     tier = 1, level = 1175, mob = "Magma Ninja",       label = "Magma Ninja (Lv 1175)" },
    { id = "FireSideQuest",     tier = 2, level = 1200, mob = "Lava Pirate",       label = "Lava Pirate (Lv 1200)" },
    { id = "ShipQuest1",        tier = 1, level = 1250, mob = "Ship Deckhand",     label = "Ship Deckhand (Lv 1250)" },
    { id = "ShipQuest1",        tier = 2, level = 1275, mob = "Ship Engineer",     label = "Ship Engineer (Lv 1275)" },
    { id = "ShipQuest2",        tier = 1, level = 1300, mob = "Ship Steward",      label = "Ship Steward (Lv 1300)" },
    { id = "ShipQuest2",        tier = 2, level = 1325, mob = "Ship Officer",      label = "Ship Officer (Lv 1325)" },
    { id = "FrostQuest",        tier = 1, level = 1350, mob = "Arctic Warrior",    label = "Arctic Warrior (Lv 1350)" },
    { id = "FrostQuest",        tier = 2, level = 1375, mob = "Snow Lurker",       label = "Snow Lurker (Lv 1375)" },
    { id = "ForgottenQuest",    tier = 1, level = 1425, mob = "Sea Soldier",       label = "Sea Soldier (Lv 1425)" },
    { id = "ForgottenQuest",    tier = 2, level = 1450, mob = "Water Fighter",     label = "Water Fighter (Lv 1450)" },
    { id = "BartiloQuest",      tier = 1, level = 775,  mob = "Swan Pirate",       kills = 50, label = "Bartilo Quest (50 Swan Pirates)" },
}

M.sea3 = {
    { id = "PiratePortQuest",     tier = 1,  level = 1500, mob = "Pirate Millionaire",    label = "Pirate Millionaire (Lv 1500)" },
    { id = "PiratePortQuest",     tier = 2,  level = 1525, mob = "Pistol Billionaire",    label = "Pistol Billionaire (Lv 1525)" },
    { id = "DragonCrewQuest",     tier = 1,  level = 1575, mob = "Dragon Crew Warrior",   label = "Dragon Crew Warrior (Lv 1575)" },
    { id = "VenomCrewQuest",      tier = 4,  level = 1700, mob = "Marine Commodore",      label = "Marine Commodore (Lv 1700)" },
    { id = "VenomCrewQuest",      tier = 5,  level = 1725, mob = "Marine Rear Admiral",   label = "Marine Rear Admiral (Lv 1725)" },
    { id = "VenomCrewQuest",      tier = 7,  level = 1775, mob = "Fishman Raider",        label = "Fishman Raider (Lv 1775)" },
    { id = "VenomCrewQuest",      tier = 8,  level = 1800, mob = "Fishman Captain",       label = "Fishman Captain (Lv 1800)" },
    { id = "VenomCrewQuest",      tier = 9,  level = 1825, mob = "Forest Pirate",         label = "Forest Pirate (Lv 1825)" },
    { id = "VenomCrewQuest",      tier = 10, level = 1850, mob = "Mythological Pirate",   label = "Mythological Pirate (Lv 1850)" },
    { id = "VenomCrewQuest",      tier = 12, level = 1900, mob = "Jungle Pirate",         label = "Jungle Pirate (Lv 1900)" },
    { id = "VenomCrewQuest",      tier = 13, level = 1925, mob = "Musketeer Pirate",      label = "Musketeer Pirate (Lv 1925)" },
    { id = "HauntedQuest1",       tier = 1,  level = 1975, mob = "Reborn Skeleton",       label = "Reborn Skeleton (Lv 1975)" },
    { id = "HauntedQuest1",       tier = 2,  level = 2000, mob = "Living Zombie",         label = "Living Zombie (Lv 2000)" },
    { id = "HauntedQuest2",       tier = 2,  level = 2050, mob = "Posessed Mummy",        label = "Posessed Mummy (Lv 2050)" },
    { id = "NutsIslandQuest",     tier = 1,  level = 2075, mob = "Peanut Scout",          label = "Peanut Scout (Lv 2075)" },
    { id = "NutsIslandQuest",     tier = 2,  level = 2100, mob = "Peanut President",      label = "Peanut President (Lv 2100)" },
    { id = "IceCreamIslandQuest", tier = 1,  level = 2125, mob = "Ice Cream Chef",        label = "Ice Cream Chef (Lv 2125)" },
    { id = "IceCreamIslandQuest", tier = 2,  level = 2150, mob = "Ice Cream Commander",   label = "Ice Cream Commander (Lv 2150)" },
    { id = "CakeQuest2",          tier = 1,  level = 2250, mob = "Baking Staff",          label = "Baking Staff (Lv 2250)" },
    { id = "CakeQuest2",          tier = 2,  level = 2275, mob = "Head Baker",            label = "Head Baker (Lv 2275)" },
    { id = "ChocQuest1",          tier = 1,  level = 2300, mob = "Cocoa Warrior",         label = "Cocoa Warrior (Lv 2300)" },
    { id = "ChocQuest1",          tier = 2,  level = 2325, mob = "Chocolate Bar Battler", label = "Chocolate Bar Battler (Lv 2325)" },
    { id = "ChocQuest2",          tier = 1,  level = 2350, mob = "Sweet Thief",           label = "Sweet Thief (Lv 2350)" },
    { id = "ChocQuest2",          tier = 2,  level = 2375, mob = "Candy Rebel",           label = "Candy Rebel (Lv 2375)" },
    { id = "CandyQuest1",         tier = 1,  level = 2400, mob = "Candy Pirate",          label = "Candy Pirate (Lv 2400)" },
    { id = "CandyQuest1",         tier = 2,  level = 2425, mob = "Snow Demon",            label = "Snow Demon (Lv 2425)" },
    { id = "TikiQuest1",          tier = 1,  level = 2450, mob = "Isle Outlaw",           label = "Isle Outlaw (Lv 2450)" },
    { id = "TikiQuest1",          tier = 2,  level = 2475, mob = "Island Boy",            label = "Island Boy (Lv 2475)" },
    { id = "TikiQuest2",          tier = 1,  level = 2500, mob = "Sun-kissed Warrior",    label = "Sun-kissed Warrior (Lv 2500)" },
    { id = "TikiQuest2",          tier = 2,  level = 2525, mob = "Isle Champion",         label = "Isle Champion (Lv 2525)" },
    { id = "TikiQuest3",          tier = 1,  level = 2550, mob = "Serpent Hunter",        label = "Serpent Hunter (Lv 2550)" },
    { id = "TikiQuest3",          tier = 2,  level = 2575, mob = "Skull Slayer",          label = "Skull Slayer (Lv 2575)" },
    { id = "SubmergedQuest1",     tier = 1,  level = 2600, mob = "Reef Bandit",           label = "Reef Bandit (Lv 2600)" },
    { id = "SubmergedQuest1",     tier = 2,  level = 2625, mob = "Coral Pirate",          label = "Coral Pirate (Lv 2625)" },
    { id = "SubmergedQuest2",     tier = 1,  level = 2650, mob = "Sea Chanter",           label = "Sea Chanter (Lv 2650)" },
    { id = "SubmergedQuest2",     tier = 2,  level = 2675, mob = "Ocean Prophet",         label = "Ocean Prophet (Lv 2675)" },
    { id = "SubmergedQuest3",     tier = 1,  level = 2700, mob = "High Disciple",         label = "High Disciple (Lv 2700)" },
    { id = "SubmergedQuest3",     tier = 2,  level = 2725, mob = "Grand Devotee",         label = "Grand Devotee (Lv 2725)" },
    { id = "SubmergedQuest4",     tier = 1,  level = 2750, mob = "Abyssal Guard",         label = "Abyssal Guard (Lv 2750)" },
    { id = "SubmergedQuest4",     tier = 2,  level = 2800, mob = "Tidal Warden",          label = "Tidal Warden (Lv 2800)" },
    { id = "SubmergedQuest5",     tier = 1,  level = 2875, mob = "Deep Sea Zealot",       label = "Deep Sea Zealot (Lv 2875)" },
    { id = "SubmergedQuest5",     tier = 2,  level = 2950, mob = "Sunken Sovereign",      label = "Sunken Sovereign (Lv 2950)" },
}

M.spawns = {
    ["Bandit"] = Vector3.new(1038.0, 20.0, 1550.0),
    ["Monkey"] = Vector3.new(-1866.3, 29.9, 21.6),
    ["Gorilla"] = Vector3.new(-1266.6, 14.5, -462.0),
    ["Pirate"] = Vector3.new(-981.0, 30.4, 3966.8),
    ["Brute"] = Vector3.new(-1085.9, 28.1, 4342.7),
    ["Desert Bandit"] = Vector3.new(999.9, 7.6, 4490.3),
    ["Desert Officer"] = Vector3.new(1523.8, 15.3, 4095.4),
    ["Snow Bandit"] = Vector3.new(1519.5, 78.0, -1510.9),
    ["Snowman"] = Vector3.new(1121.5, 98.2, -1669.0),
    ["Chief Petty Officer"] = Vector3.new(-4763.7, 13.4, 4288.8),
    ["Vice Admiral"] = Vector3.new(-4980.0, 35.0, 4360.0),
    ["Sky Bandit"] = Vector3.new(-4973.7, 280.7, -1119.4),
    ["Dark Master"] = Vector3.new(-5283.2, 505.1, -221.0),
    ["Prisoner"] = Vector3.new(5278.6, 7.1, 391.6),
    ["Dangerous Prisoner"] = Vector3.new(5058.3, 9.1, 900.9),
    ["Toga Warrior"] = Vector3.new(-1973.1, 9.0, -2744.9),
    ["Gladiator"] = Vector3.new(-1161.9, 11.6, -3097.2),
    ["Military Soldier"] = Vector3.new(-5623.8, 17.0, 8314.1),
    ["Military Spy"] = Vector3.new(-5952.5, 76.9, 8742.4),
    ["Fishman Warrior"] = Vector3.new(60736.8, 23.8, 1396.3),
    ["Fishman Commando"] = Vector3.new(61808.1, 24.6, 1328.6),
    ["God's Guard"] = Vector3.new(-4082.9, 1087.3, -414.1),
    ["Shanda"] = Vector3.new(-6040.2, 5468.0, 1734.2),
    ["Royal Squad"] = Vector3.new(-6706.9, 5551.4, 1155.4),
    ["Royal Soldier"] = Vector3.new(-7138.5, 5541.1, 1050.8),
    ["Galley Pirate"] = Vector3.new(5430.4, 78.0, 3953.6),
    ["Galley Captain"] = Vector3.new(5409.5, 77.7, 4687.0),
    ["Raider"] = Vector3.new(-612.4, 40.0, 2557.4),
    ["Mercenary"] = Vector3.new(-1135.9, 72.9, 1248.3),
    ["Swan Pirate"] = Vector3.new(1067.0, 72.8, 1080.9),
    ["Factory Staff"] = Vector3.new(386.1, 72.8, 91.8),
    ["Marine Lieutenant"] = Vector3.new(-2583.9, 71.0, -3039.6),
    ["Marine Captain"] = Vector3.new(-2103.9, 73.0, -3259.3),
    ["Zombie"] = Vector3.new(-5615.0, 49.3, -938.5),
    ["Vampire"] = Vector3.new(-6132.4, 9.0, -1466.2),
    ["Snow Trooper"] = Vector3.new(484.3, 400.8, -5472.4),
    ["Winter Warrior"] = Vector3.new(1226.3, 428.8, -5216.0),
    ["Lab Subordinate"] = Vector3.new(-5998.3, 90.0, -4386.5),
    ["Horned Warrior"] = Vector3.new(-6540.0, 29.2, -5718.0),
    ["Magma Ninja"] = Vector3.new(-5711.4, 47.4, -5658.5),
    ["Lava Pirate"] = Vector3.new(-5111.3, 32.2, -5115.9),
    ["Ship Deckhand"] = Vector3.new(1157.3, 125.6, 32930.1),
    ["Ship Engineer"] = Vector3.new(834.8, 43.7, 32720.9),
    ["Ship Steward"] = Vector3.new(801.4, 125.8, 33505.2),
    ["Ship Officer"] = Vector3.new(694.5, 179.9, 33112.6),
    ["Arctic Warrior"] = Vector3.new(6271.3, 27.6, -6151.5),
    ["Snow Lurker"] = Vector3.new(5524.2, 27.6, -6583.8),
    ["Sea Soldier"] = Vector3.new(-2550.9, 28.5, -9840.0),
    ["Water Fighter"] = Vector3.new(-3331.7, 239.1, -10553.4),
    ["Pirate Millionaire"] = Vector3.new(-232.9, 57.0, 5757.8),
    ["Pistol Billionaire"] = Vector3.new(-54.8, 83.8, 5947.8),
    ["Dragon Crew Warrior"] = Vector3.new(7217.8, 56.6, -680.8),
    ["Marine Commodore"] = Vector3.new(2577.3, 75.6, -7739.9),
    ["Marine Rear Admiral"] = Vector3.new(3920.1, 146.2, -7175.2),
    ["Fishman Raider"] = Vector3.new(-10223.1, 332.6, -8482.5),
    ["Fishman Captain"] = Vector3.new(-10736.7, 331.8, -8807.6),
    ["Forest Pirate"] = Vector3.new(-13105.5, 332.2, -7705.8),
    ["Mythological Pirate"] = Vector3.new(-13221.0, 519.1, -6689.0),
    ["Jungle Pirate"] = Vector3.new(-12321.3, 331.4, -10669.3),
    ["Musketeer Pirate"] = Vector3.new(-13556.1, 391.4, -9735.9),
    ["Reborn Skeleton"] = Vector3.new(-8710.1, 141.0, 6112.9),
    ["Living Zombie"] = Vector3.new(-10170.9, 141.2, 6159.6),
    ["Posessed Mummy"] = Vector3.new(-9399.6, 12.2, 6118.8),
    ["Peanut Scout"] = Vector3.new(-1924.0, 37.3, -10199.7),
    ["Peanut President"] = Vector3.new(-1993.4, 37.2, -10682.9),
    ["Ice Cream Chef"] = Vector3.new(-502.4, 64.6, -10873.8),
    ["Ice Cream Commander"] = Vector3.new(-366.8, 64.7, -11094.4),
    ["Baking Staff"] = Vector3.new(-1774.1, 34.7, -12850.5),
    ["Head Baker"] = Vector3.new(-2389.2, 51.0, -13018.3),
    ["Cocoa Warrior"] = Vector3.new(-128.7, 26.2, -12249.8),
    ["Chocolate Bar Battler"] = Vector3.new(598.8, 25.6, -12395.1),
    ["Sweet Thief"] = Vector3.new(-77.6, 25.6, -12765.6),
    ["Candy Rebel"] = Vector3.new(166.8, 25.6, -13035.3),
    ["Candy Pirate"] = Vector3.new(-1226.8, 36.3, -14777.6),
    ["Snow Demon"] = Vector3.new(-936.2, 14.0, -14552.5),
    ["Isle Outlaw"] = Vector3.new(-16351.8, 23.5, -282.5),
    ["Island Boy"] = Vector3.new(-16736.2, 22.2, -131.7),
    ["Sun-kissed Warrior"] = Vector3.new(-16413.5, 56.7, 1054.4),
    ["Isle Champion"] = Vector3.new(-16735.7, 23.3, 1110.6),
    ["Serpent Hunter"] = Vector3.new(-16536.0, 106.9, 1347.1),
    ["Skull Slayer"] = Vector3.new(-16829.4, 193.2, 1753.4),
    ["Reef Bandit"] = Vector3.new(10899.9, -2145.2, 9279.3),
    ["Coral Pirate"] = Vector3.new(10703.7, -2087.3, 9255.4),
    ["Sea Chanter"] = Vector3.new(10680.1, -2056.7, 9933.9),
    ["Ocean Prophet"] = Vector3.new(11129.8, -2007.8, 10051.5),
    ["High Disciple"] = Vector3.new(9820.0, -2010.0, 9650.0),
    ["Grand Devotee"] = Vector3.new(9559.2, -1994.4, 9798.7),
    ["Abyssal Guard"] = Vector3.new(10150.0, -2030.0, 9450.0),
    ["Tidal Warden"] = Vector3.new(10420.0, -2060.0, 9680.0),
    ["Deep Sea Zealot"] = Vector3.new(9710.0, -1985.0, 9920.0),
    ["Sunken Sovereign"] = Vector3.new(9480.0, -1970.0, 10080.0),
}

M.kills = {
    Bandit = 5, Monkey = 6, Gorilla = 8, Pirate = 8, Brute = 8,
    ["Desert Bandit"] = 8, ["Desert Officer"] = 6, ["Snow Bandit"] = 7, Snowman = 8,
    ["Chief Petty Officer"] = 8, ["Vice Admiral"] = 1, ["Sky Bandit"] = 7, ["Dark Master"] = 8,
    Prisoner = 8, ["Dangerous Prisoner"] = 8, ["Toga Warrior"] = 7, Gladiator = 8,
    ["Military Soldier"] = 7, ["Military Spy"] = 8, ["Fishman Warrior"] = 8, ["Fishman Commando"] = 7,
    Shanda = 9, ["Royal Squad"] = 8, ["Royal Soldier"] = 8, ["Galley Pirate"] = 8, ["Galley Captain"] = 9,
    Raider = 8, Mercenary = 8, ["Swan Pirate"] = 8, ["Factory Staff"] = 8,
    ["Marine Lieutenant"] = 8, ["Marine Captain"] = 9, Zombie = 8, Vampire = 8,
    ["Snow Trooper"] = 8, ["Winter Warrior"] = 9, ["Lab Subordinate"] = 8, ["Horned Warrior"] = 9,
    ["Magma Ninja"] = 8, ["Lava Pirate"] = 8, ["Ship Deckhand"] = 8, ["Ship Engineer"] = 8,
    ["Ship Steward"] = 8, ["Ship Officer"] = 8, ["Arctic Warrior"] = 8, ["Snow Lurker"] = 8,
    ["Sea Soldier"] = 8, ["Water Fighter"] = 8,
    ["Pirate Millionaire"] = 8, ["Pistol Billionaire"] = 8, ["Dragon Crew Warrior"] = 8,
    ["Marine Commodore"] = 8, ["Marine Rear Admiral"] = 8, ["Fishman Raider"] = 8, ["Fishman Captain"] = 8,
    ["Forest Pirate"] = 8, ["Mythological Pirate"] = 8, ["Jungle Pirate"] = 8, ["Musketeer Pirate"] = 8,
    ["Reborn Skeleton"] = 8, ["Living Zombie"] = 8, ["Posessed Mummy"] = 8, ["Peanut Scout"] = 8,
    ["Peanut President"] = 8, ["Ice Cream Chef"] = 8, ["Ice Cream Commander"] = 8, ["Baking Staff"] = 8,
    ["Head Baker"] = 8, ["Cocoa Warrior"] = 8, ["Chocolate Bar Battler"] = 8, ["Sweet Thief"] = 8,
    ["Candy Rebel"] = 8, ["Candy Pirate"] = 8, ["Snow Demon"] = 8, ["Isle Outlaw"] = 8, ["Island Boy"] = 8,
    ["Sun-kissed Warrior"] = 8, ["Isle Champion"] = 8, ["Serpent Hunter"] = 8, ["Skull Slayer"] = 8,
    ["Reef Bandit"] = 8, ["Coral Pirate"] = 8, ["Sea Chanter"] = 8, ["Ocean Prophet"] = 8,
    ["High Disciple"] = 8, ["Grand Devotee"] = 8, ["Abyssal Guard"] = 8, ["Tidal Warden"] = 8,
    ["Deep Sea Zealot"] = 8, ["Sunken Sovereign"] = 8,
}

M.bosses = {
    { name = "Chef", level = 55, pos = Vector3.new(-1120.5, 54.7, 4121.2) },
    { name = "Yeti", level = 110, pos = Vector3.new(1181.7, 104.0, -1616.9) },
    { name = "Mob Boss", level = 120, pos = Vector3.new(-2880.7, 6.7, 5430.9) },
    { name = "Saber Expert", level = 200, pos = Vector3.new(-1527.2, 34.1, -33.2) },
    { name = "Warden", level = 230, pos = Vector3.new(5623.2, 1.4, 733.8) },
    { name = "Magma General", level = 350, pos = Vector3.new(-5625.7, 55.4, 8623.0) },
    { name = "Fishman Lord", level = 425, pos = Vector3.new(61352.9, 67.2, 1029.1) },
    { name = "Sky Warlord", level = 500, pos = Vector3.new(-6271.6, 5472.8, 1887.8) },
    { name = "Cyborg", level = 675, pos = Vector3.new(6252.4, 9.3, 4941.4) },
    { name = "Ice Admiral", level = 700, pos = Vector3.new(1212.4, 20.4, -1429.6) },
}

M.bosses2 = {
    { name = "Diamond", level = 750, pos = Vector3.new(-1711.4, 206.0, -97.1) },
    { name = "Jeremy", level = 850, pos = Vector3.new(2338.0, 451.4, 700.1) },
    { name = "Smoke Admiral", level = 1150, pos = Vector3.new(-4857.4, 233.7, -5583.2) },
    { name = "Awakened Ice Admiral", level = 1400, pos = Vector3.new(6551.8, 325.3, -6989.9) },
    { name = "rip_indra", level = 1500, pos = Vector3.new(-26952.3, 21.5, 329.4) },
}

M.bosses3 = {
    { name = "Kilo Admiral", level = 1750, pos = Vector3.new(2998.3, 508.8, -7344.3) },
    { name = "Captain Elephant", level = 1875, pos = Vector3.new(-13365.5, 321.2, -8485.0) },
    { name = "Longma", level = 2000, pos = Vector3.new(-10156.2, 337.8, -9445.9) },
    { name = "Cake Queen", level = 2175, pos = Vector3.new(-678.5, 381.9, -11114.3) },
    { name = "Cake Prince", level = 2200, pos = Vector3.new(-2089.9, 4536.9, -14800.0) },
    { name = "Tyrant of the Skies", level = 2600, pos = Vector3.new(-16829.4, 210.0, 1753.4) },
    { name = "Abyssal Leviathan", level = 2850, pos = Vector3.new(9559.2, -1990.0, 9798.7) },
}

M.sea3materials = {
    { mat = "Fish Tail",      mob = "Fishman Raider" },
    { mat = "Mystic Droplet", mob = "Ocean Prophet" },
    { mat = "Ectoplasm",      mob = "Reborn Skeleton" },
    { mat = "Dragon Scale",   mob = "Dragon Crew Warrior" },
    { mat = "Gunpowder",      mob = "Pirate Millionaire" },
    { mat = "Abyssal Pearl",  mob = "Deep Sea Zealot" },
}

M.sea2materials = {
    { mat = "Scrap Metal",    mob = "Factory Staff" },
    { mat = "Vampire Fang",   mob = "Vampire" },
    { mat = "Magma Ore",      mob = "Magma Ninja" },
    { mat = "Conjured Cocoa", mob = "Ship Deckhand" },
    { mat = "Mystic Droplet", mob = "Water Fighter" },
}

M.selectedBoss = nil
M.selected = nil
M._statAuto, M._farmOn, M._bossOn, M._nearestOn, M._berryOn, M._warn = false, false, false, false, false, 0
M._curKey, M._target = nil, nil
M._killCount, M._killReq, M._prevAlive = 0, 8, nil

local function commF()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end

local function hrp()
    local ch = LP.Character
    return ch and ch:FindFirstChild("HumanoidRootPart")
end

local function net()
    local mods = RS:FindFirstChild("Modules")
    local n = mods and mods:FindFirstChild("Net")
    if not n then return end
    return n:FindFirstChild("RE/RegisterAttack"), n:FindFirstChild("RE/RegisterHit")
end

local function setToggleList(list, state)
    if not list then return end
    for _, tg in ipairs(list) do
        if tg and tg.Get and tg.Set and tg.Get() ~= state then
            tg.Set(state)
        end
    end
end

-- Ép giao diện hiển thị của game sang Tiếng Anh gốc (en-us) để nhận diện chuẩn tên quái, NPC, Quest
function M.forceEnglishGame()
    pcall(function()
        for _, mod in ipairs(RS:GetDescendants()) do
            if mod:IsA("ModuleScript") and (mod.Name:find("Localiz") or mod.Name:find("Lang") or mod.Name:find("Translat")) then
                local ok, t = pcall(require, mod)
                if ok and type(t) == "table" then
                    if type(t.SetLanguage) == "function" then pcall(t.SetLanguage, t, "en-us") end
                    if type(t.SetLocale) == "function" then pcall(t.SetLocale, t, "en-us") end
                end
            end
        end
    end)

    pcall(function()
        local pg = LP:FindFirstChild("PlayerGui")
        if pg then
            for _, ui in ipairs(pg:GetDescendants()) do
                if ui:IsA("GuiBase2d") or ui:IsA("BillboardGui") then
                    ui.AutoLocalize = false
                end
            end
        end
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("BillboardGui") then
                obj.AutoLocalize = false
            end
        end
    end)

    if sethiddenproperty then
        pcall(sethiddenproperty, LocalizationService, "RobloxLocaleId", "en-us")
        pcall(sethiddenproperty, LP, "LocaleId", "en-us")
    end

    if M._core then M._core.info("Game language forced to English (en-us)") end
end

local function cleanupPhysics()
    local tp = M._core and M._core.modules.teleport
    if tp then
        if tp.stop then tp.stop() elseif tp.cancel then tp.cancel() end
    end
    M._bringPos = {}
    M._bringing = {}
    if M._bv then
        pcall(function() M._bv:Destroy() end)
        M._bv = nil
    end
    local ch = LP.Character
    if ch then
        for _, v in ipairs(ch:GetDescendants()) do
            if v:IsA("BodyVelocity") and v.Name == "ZebisFarmBV" then
                pcall(function() v:Destroy() end)
            end
        end
        local hum = ch:FindFirstChildOfClass("Humanoid")
        if hum then hum.PlatformStand = false end
        for _, part in ipairs(ch:GetDescendants()) do
            if part:IsA("BasePart") and (part.Name == "UpperTorso" or part.Name == "LowerTorso" or part.Name == "Torso" or part.Name == "Head" or part.Name == "HumanoidRootPart") then
                part.CanCollide = true
            end
        end
        local root = ch:FindFirstChild("HumanoidRootPart")
        if root then
            if root.Anchored then root.Anchored = false end
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end
    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, obj in ipairs(enemies:GetDescendants()) do
            if obj.Name == "ZebisBringAP" or obj.Name == "ZebisBringAtt0" then
                pcall(function() obj:Destroy() end)
            end
        end
    end
end

local function claimSimulationRadius(rad)
    if (tick() - M._simTick) > 0 then
        M._simTick = tick() + 5
        if setsimulationradius then pcall(setsimulationradius, rad) end
        if sethiddenproperty then pcall(sethiddenproperty, LP, "SimulationRadius", rad) end
    end
end

local function attachAlignBring(mob, mobName, hum, root)
    if M._bringing[mob] then return end
    M._bringing[mob] = true

    local att0 = Instance.new("Attachment")
    att0.Name = "ZebisBringAtt0"
    att0.Parent = root

    local ap = Instance.new("AlignPosition")
    ap.Name = "ZebisBringAP"
    ap.Mode = Enum.PositionAlignmentMode.OneAttachment
    ap.Attachment0 = att0
    ap.MaxForce = math.huge
    ap.MaxVelocity = math.huge
    ap.Responsiveness = 200
    ap.Position = M._bringPos[mobName] or root.Position
    ap.Parent = root

    task.spawn(function()
        while (M._farmOn or M._nearestOn) and mob.Parent == workspace:FindFirstChild("Enemies") and hum and hum.Health > 0 and root.Parent == mob do
            local targetPos = M._bringPos[mobName]
            if not M.config.bring or not targetPos then break end
            if (targetPos - root.Position).Magnitude <= M.config.bringDistance then
                if ap.Position ~= targetPos then ap.Position = targetPos end
                for _, bp in ipairs(mob:GetDescendants()) do
                    if bp:IsA("BasePart") and bp.CanCollide then bp.CanCollide = false end
                end
                -- Ép vị trí cụm quái chồng khít tại tâm để mọi đòn đánh AoE đều trúng 100%
                if (root.Position - targetPos).Magnitude > 3 then
                    root.CFrame = CFrame.new(targetPos) * root.CFrame.Rotation
                end
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            else
                break
            end
            task.wait(0.08)
        end
        M._bringing[mob] = nil
        pcall(function() ap:Destroy(); att0:Destroy() end)
    end)
end

function M.bringMobsSmart(targetMob, anchorPos, bringAllTypes)
    if not (M._farmOn or M._nearestOn) then return end
    local root = targetMob and (targetMob:FindFirstChild("HumanoidRootPart") or targetMob.PrimaryPart)
    if not root then return end
    local keyName = bringAllTypes and "__NEAREST_ALL__" or targetMob.Name
    claimSimulationRadius(9e9)

    local dest = anchorPos or root.Position
    if not M._bringPos[keyName] or (dest - M._bringPos[keyName]).Magnitude > 25 then
        M._bringPos[keyName] = dest
    end

    local h = hrp()
    local myPos = h and h.Position or dest
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return end

    for _, e in ipairs(enemies:GetChildren()) do
        if bringAllTypes or e.Name:lower() == targetMob.Name:lower() then
            local hum = e:FindFirstChildOfClass("Humanoid")
            local ep = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if hum and hum.Health > 0 and ep and (myPos - ep.Position).Magnitude <= M.config.bringDistance then
                attachAlignBring(e, keyName, hum, ep)
            end
        end
    end
end

-- Lấy danh sách tất cả quái đang sống nằm trong tầm đánh AoE (bao gồm cả quái vừa gom tới)
function M.getClusterMobs(mobName, centerPos, radius)
    local folder = workspace:FindFirstChild("Enemies")
    local list = {}
    if not folder then return list end
    local h = hrp()
    local myPos = h and h.Position
    local scanRad = math.max(radius or 85, 85)
    for _, e in ipairs(folder:GetChildren()) do
        if not mobName or e.Name:lower() == mobName:lower() then
            local hum = e:FindFirstChildOfClass("Humanoid")
            local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if hum and hum.Health > 0 and part then
                local dCenter = centerPos and (part.Position - centerPos).Magnitude or math.huge
                local dMe = myPos and (part.Position - myPos).Magnitude or math.huge
                if dCenter <= scanRad or dMe <= (scanRad + 35) then
                    list[#list + 1] = e
                end
            end
        end
    end
    return list
end

-- Đánh AoE chuẩn xác toàn bộ cụm quái đã gom (hỗ trợ cả Melee/Sword và Blox Fruit)
function M.attackCluster(combat, primaryTarget, clusterList)
    if not (combat and primaryTarget) then return end
    local targets = {}
    local seen = {}
    if primaryTarget then
        targets[1] = primaryTarget
        seen[primaryTarget] = true
    end
    for _, m in ipairs(clusterList or {}) do
        if not seen[m] then
            seen[m] = true
            targets[#targets + 1] = m
        end
    end

    if #targets <= 1 then
        if combat.attackOnce then combat.attackOnce(primaryTarget) end
        return
    end

    local RegisterAttack, RegisterHit = net()
    if not (RegisterAttack and RegisterHit) then
        for _, m in ipairs(targets) do
            if combat.attackOnce then combat.attackOnce(m) end
        end
        return
    end

    combat._combo = ((combat._combo or 0) % 4) + 1
    local primaryPart = primaryTarget:FindFirstChild("HumanoidRootPart") or primaryTarget:FindFirstChild("Head") or primaryTarget.PrimaryPart
    local extraHits = {}
    for i = 2, #targets do
        local p = targets[i]:FindFirstChild("HumanoidRootPart") or targets[i]:FindFirstChild("Head") or targets[i].PrimaryPart
        if p then
            extraHits[#extraHits + 1] = { targets[i], p }
        end
    end

    -- Gửi gói tin đánh nhóm (batch AoE) + xác nhận hit từng mục tiêu phụ để đảm bảo 100% quái trong đám nhận sát thương
    RegisterAttack:FireServer(0.4, combat._combo)
    if primaryPart then
        RegisterHit:FireServer(primaryPart, extraHits, nil, combat.lastHitId)
    end
    for _, pair in ipairs(extraHits) do
        RegisterAttack:FireServer(0.4, combat._combo)
        RegisterHit:FireServer(pair[2], {}, nil, combat.lastHitId)
    end

    -- Hỗ trợ thêm đòn đánh thường cho Trái Ác Quỷ (LeftClickRemote) vào cụm quái
    local ch = LP.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
    local h = hrp()
    if tool and tool.ToolTip == "Blox Fruit" and primaryPart and h then
        local lc = tool:FindFirstChild("LeftClickRemote")
        if lc then
            pcall(function() lc:FireServer((primaryPart.Position - h.Position).Unit, combat._combo) end)
        end
    end
end

-- Lấy loại vũ khí hiện tại đang cầm hoặc đã chọn để lọc danh sách skill hợp lệ
function M.getActiveWeaponCategory()
    local ch = LP.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
    if tool then
        local tip = tostring(tool.ToolTip or "")
        if tip == "Blox Fruit" or tool:FindFirstChild("LeftClickRemote") then
            return "Blox Fruit"
        elseif tip == "Sword" then
            return "Sword"
        elseif tip == "Gun" then
            return "Gun"
        elseif tip == "Melee" then
            return "Melee"
        end
    end
    return M.config.equipType or "Melee"
end

-- Tự động tung các skill đã tick chọn theo từng loại vũ khí (Melee: Z/X/C, Sword/Gun: Z/X, Fruit: Z/X/C/V/F)
function M.castSelectedSkills(targetPos)
    if not M.config.useSkillsInFarm then return end
    if (tick() - M._lastSkillTick) < 0.35 then return end

    local ch = LP.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
    if not tool then return end

    local cat = M.getActiveWeaponCategory()
    local allowedKeys = WEAPON_SKILL_KEYS[cat] or WEAPON_SKILL_KEYS["Melee"]

    for _, keyName in ipairs(allowedKeys) do
        if M.config.skills[keyName] then
            local kc = Enum.KeyCode[keyName]
            if kc then
                M._lastSkillTick = tick()
                -- Gửi MousePos nếu vũ khí có Remote định hướng
                if targetPos then
                    local re = tool:FindFirstChild("RemoteEvent")
                    if re and re:IsA("RemoteEvent") then
                        pcall(function() re:FireServer(targetPos) end)
                    end
                end
                pcall(function()
                    VirtualInputManager:SendKeyEvent(true, kc, false, game)
                    task.wait(0.03)
                    VirtualInputManager:SendKeyEvent(false, kc, false, game)
                end)
                break
            end
        end
    end
end

-- Tự động quét toàn bộ tọa độ spawn thực tế từ server (EnemySpawns + Enemies đang hoạt động)
function M.syncLiveSpawns()
    local count = 0
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local spawns = wo and wo:FindFirstChild("EnemySpawns")
    if spawns then
        for _, sp in ipairs(spawns:GetChildren()) do
            local clean = sp.Name:gsub(" %[Lv%. %d+%]", ""):gsub(" %[Boss%]", ""):match("^%s*(.-)%s*$")
            if clean and clean ~= "" then
                M.spawns[clean] = sp.Position + Vector3.new(0, 15, 0)
                count = count + 1
            end
        end
    end
    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, e in ipairs(enemies:GetChildren()) do
            local root = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if root then
                M.spawns[e.Name] = root.Position + Vector3.new(0, 15, 0)
                count = count + 1
            end
        end
    end
    return count
end

function M.getDynamicSpawn(mobName)
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local spawns = wo and wo:FindFirstChild("EnemySpawns")
    if spawns then
        for _, sp in ipairs(spawns:GetChildren()) do
            local clean = sp.Name:gsub(" %[Lv%. %d+%]", ""):gsub(" %[Boss%]", ""):match("^%s*(.-)%s*$")
            if clean and clean:lower() == mobName:lower() then
                local pos = sp.Position + Vector3.new(0, 15, 0)
                M.spawns[mobName] = pos
                return pos
            end
        end
    end
    return M.spawns[mobName]
end

function M.playerLevel()
    local ok, lv = pcall(function() return LP.Data.Level.Value end)
    return (ok and lv) or 1
end

function M.currentList()
    local info = M._core and M._core.modules.info
    local sea = info and info.sea
    if sea == "Sea3" then return M.sea3 end
    if sea == "Sea2" then return M.sea2 end
    return M.sea1
end

function M.bestForLevel()
    local list = M.currentList()
    local lv, best = M.playerLevel(), list[1]
    for _, q in ipairs(list) do if q.level <= lv then best = q else break end end
    return best
end

function M.aliveMobs(name)
    local folder, list = workspace:FindFirstChild("Enemies"), {}
    if folder then
        for _, e in ipairs(folder:GetChildren()) do
            if e.Name:lower() == name:lower() then
                local hum = e:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then list[#list + 1] = e end
            end
        end
    end
    return list
end

function M.nearestMob(name)
    local h, folder = hrp(), workspace:FindFirstChild("Enemies")
    if not h or not folder then return end
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        if e.Name:lower() == name:lower() then
            local hum = e:FindFirstChildOfClass("Humanoid")
            local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if hum and hum.Health > 0 and part then
                local d = (part.Position - h.Position).Magnitude
                if not bestD or d < bestD then best, bestD = e, d end
            end
        end
    end
    return best
end

function M.warnEnemies(want)
    if os.clock() - M._warn < 4 then return end
    M._warn = os.clock()
    local folder, seen, list = workspace:FindFirstChild("Enemies"), {}, {}
    if folder then
        for _, e in ipairs(folder:GetChildren()) do
            if not seen[e.Name] then seen[e.Name] = true; list[#list + 1] = e.Name end
        end
    end
    if M._core then M._core.warn("no '" .. want .. "' nearby; enemies:", table.concat(list, ", ")) end
end

local function isIgnoredTool(t)
    if not t then return true end
    local tip = tostring(t.ToolTip or "")
    local name = tostring(t.Name or "")
    if tip:find("Fishing") or tip:find("Rod") or name:find("Rod") or name:find("Microchip") or name == "Cup" then
        return true
    end
    return false
end

local function isFruitTool(t)
    local tip = tostring(t.ToolTip or "")
    local orig = t:GetAttribute("OriginalName")
    return tip == "Blox Fruit"
        or (orig and tostring(orig):find("-") ~= nil)
        or (t:FindFirstChild("LeftClickRemote") ~= nil)
end

local function isKind(t, kind)
    if not t or not t:IsA("Tool") or isIgnoredTool(t) then return false end
    local tip = tostring(t.ToolTip or "")
    if kind and t.Name:lower() == tostring(kind):lower() then return true end
    if kind == "Fruit" or kind == "Blox Fruit" then return isFruitTool(t)
    elseif kind == "Melee" then return tip == "Melee"
    elseif kind == "Sword" then return tip == "Sword"
    elseif kind == "Gun" then return tip == "Gun" end
    return tip == kind
end

function M.getOwnedWeapons()
    local list = { "Auto (Theo loại)" }
    local seen = {}
    for _, pool in ipairs({ LP.Character, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if t:IsA("Tool") and not isIgnoredTool(t) and not seen[t.Name] then
                    seen[t.Name] = true
                    list[#list + 1] = t.Name
                end
            end
        end
    end
    return list
end

function M.equipWeapon(kind)
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not (ch and hum) then return false end

    local targetSpec = kind
    if not targetSpec then
        if M.config.equipExactName and M.config.equipExactName ~= "Auto (Theo loại)" then
            targetSpec = M.config.equipExactName
        else
            targetSpec = M.config.equipType or "Melee"
        end
    end

    local eq = ch:FindFirstChildOfClass("Tool")
    if eq and isKind(eq, targetSpec) then return true end

    for _, pool in ipairs({ ch, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if t:IsA("Tool") and isKind(t, targetSpec) then
                    pcall(function() hum:EquipTool(t) end)
                    return true
                end
            end
        end
    end

    if targetSpec ~= M.config.equipType and M.config.equipType then
        for _, pool in ipairs({ ch, LP:FindFirstChild("Backpack") }) do
            if pool then
                for _, t in ipairs(pool:GetChildren()) do
                    if t:IsA("Tool") and isKind(t, M.config.equipType) then
                        pcall(function() hum:EquipTool(t) end)
                        return true
                    end
                end
            end
        end
    end
    return false
end

function M.startQuest()
    if not M._farmOn then return end
    local c = commF()
    if not c then return end
    local q = M.selected or M.bestForLevel()
    pcall(function() return c:InvokeServer("StartQuest", q.id, q.tier) end)
    if M._core then M._core.info("StartQuest", q.id, q.tier, q.label) end
end

function M.addPoint(stat, amount)
    local c = commF()
    if not c then return end
    stat, amount = stat or M.config.stat, amount or M.config.statAmount
    pcall(function() return c:InvokeServer("AddPoint", stat, amount) end)
    if M._core then M._core.info("AddPoint", stat, amount) end
end

local function loop(flag, fn, interval)
    if not M._core then return end
    M._core.spawn(function() while M[flag] do fn(); task.wait(interval) end end)
end

function M.setStatAuto(on)
    M._statAuto = on
    if on then loop("_statAuto", function() M.addPoint() end, 1) end
end

function M.setBerryFarm(on)
    M._berryOn = on and true or false
    if not M._berryOn then cleanupPhysics(); return end
    local tp = M._core and M._core.modules.teleport
    if not M._core then return end
    M._core.spawn(function()
        while M._berryOn do
            local h = hrp()
            local bushes = CollectionService:GetTagged("BerryBush")
            local best, bestD = nil, math.huge
            if h then
                for _, bush in ipairs(bushes) do
                    if bush.Parent and next(bush:GetAttributes()) ~= nil then
                        local pos = bush.Parent:GetPivot().Position
                        local d = (pos - h.Position).Magnitude
                        if d < bestD then best, bestD = bush, d end
                    end
                end
            end
            if best and tp and M._berryOn then
                local pos = best.Parent:GetPivot().Position
                if tp.go then tp.go(pos + Vector3.new(0, 4, 0)) elseif tp.to then tp.to(pos + Vector3.new(0, 4, 0)) end
                if bestD < 25 then
                    for _, d in ipairs(best.Parent:GetDescendants()) do
                        if d:IsA("ProximityPrompt") and fireproximityprompt then
                            pcall(fireproximityprompt, d)
                        end
                    end
                end
                task.wait(0.4)
            else
                task.wait(1.2)
            end
        end
        if not M._berryOn then cleanupPhysics() end
    end)
end

local function moveToPos(tp, pos)
    if not tp then return end
    if tp.go then tp.go(pos) elseif tp.to then tp.to(pos) end
end

local function cancelMove(tp)
    if not tp then return end
    if tp.cancel then tp.cancel() elseif tp.cleanPhysics then tp.cleanPhysics() end
end

function M._farmStep(combat, teleport, gen)
    if not M._farmOn or M._farmGen ~= gen then return end
    local q = M.selected or M.bestForLevel()
    M._mobName = q.mob
    local key = q.id .. "#" .. q.tier

    local fr = M._core.modules.fruits
    local ffruit, fpart = nil, nil
    if fr and fr._collect and fr.nearestGroundFruit then ffruit, fpart = fr.nearestGroundFruit(M._fruitSkip) end
    if ffruit and fpart and teleport then
        if not M._farmOn or M._farmGen ~= gen then return end
        M._collecting = true
        moveToPos(teleport, fpart.Position)
        M._fruitTries[ffruit] = (M._fruitTries[ffruit] or 0) + 1
        if M._fruitTries[ffruit] > 5 then M._fruitSkip[ffruit] = true end
        task.wait(0.5)
        return
    end
    M._collecting = false

    if not M._farmOn or M._farmGen ~= gen then return end
    if M.config.equip then M.equipWeapon() end

    local list = M.aliveMobs(q.mob)
    local curr = {}
    for _, e in ipairs(list) do curr[e] = true end
    if M._prevAlive then
        for e in pairs(M._prevAlive) do if not curr[e] then M._killCount = M._killCount + 1 end end
    end
    M._prevAlive = curr
    if key ~= M._curKey then
        M._curKey, M._target, M._anchor = key, nil, nil
        M._killCount, M._killReq, M._prevAlive = 0, (q.kills or M.kills[q.mob] or 8), nil
        M.startQuest()
    elseif M._killCount >= M._killReq then
        M._killCount = 0
        M.startQuest()
    end

    if not M._farmOn or M._farmGen ~= gen then return end
    local target = M.nearestMob(q.mob)
    if target and teleport and combat then
        if target ~= M._target then M._target = target end
        local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
        local h = hrp()
        if part and h then
            if (part.Position - h.Position).Magnitude > M.config.hoverRange then
                moveToPos(teleport, part.Position + Vector3.new(0, M.config.heightOffset, 0))
            else
                cancelMove(teleport)
            end
            if M.config.bring then
                M.bringMobsSmart(target, part.Position, false)
            end
        end
        if not M._farmOn or M._farmGen ~= gen then return end
        if M.config.equip then M.equipWeapon() end

        local center = (M.config.bring and M._bringPos[q.mob]) or (part and part.Position)
        local cluster = M.getClusterMobs(q.mob, center, 85)
        M.attackCluster(combat, target, cluster)

        if M.config.useSkillsInFarm and center then
            M.castSelectedSkills(center)
        end
        if combat.config and combat.config.targetPlayers and combat.attackPlayersInRange then
            combat.attackPlayersInRange(combat.config.playerRange)
        end
        task.wait(M.config.attackInterval)
    else
        M._target = nil
        local sp, h = M.getDynamicSpawn(q.mob), hrp()
        if sp and teleport and h then
            local dist = (h.Position - sp).Magnitude
            if dist > 150 then
                if not M._farmOn or M._farmGen ~= gen then return end
                moveToPos(teleport, sp + Vector3.new(0, M.config.heightOffset, 0))
                local spd = (teleport.config and teleport.config.speed) or teleport.tweenSpeed or 250
                local waitTime = math.clamp(dist / spd, 0.25, 30)
                local elapsed = 0
                while M._farmOn and M._farmGen == gen and elapsed < waitTime do
                    M._lastTick = os.clock()
                    if M.nearestMob(q.mob) then break end
                    if sp.Y < -500 and h.Position.Y > -500 then
                        moveToPos(teleport, sp)
                    end
                    task.wait(0.25)
                    elapsed = elapsed + 0.25
                end
            else
                task.wait(0.5)
            end
        else
            M.warnEnemies(q.mob)
            task.wait(M.config.attackInterval)
        end
    end
end

function M._runFarmLoop()
    local gen = M._farmGen
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then
            combat.setupHitId()
            task.delay(0.7, function()
                if M._farmOn and M._farmGen == gen and M.config.equip then M.equipWeapon() end
            end)
        end
        while M._farmOn and M._farmGen == gen do
            M._lastTick = os.clock()
            local ok, err = pcall(M._farmStep, combat, teleport, gen)
            if not ok and M._core then M._core.warn("farm step:", tostring(err)); task.wait(0.3) end
        end
        if not M._farmOn then
            cleanupPhysics()
        end
    end)
end

function M.startWatchdog()
    if M._watchdogOn then return end
    M._watchdogOn = true
    M._core.spawn(function()
        while M._farmOn do
            if M._lastTick and (os.clock() - M._lastTick) > 6 then
                if not M._farmOn then break end
                if M._core then M._core.warn("farm watchdog: restarting loop") end
                M._farmGen = (M._farmGen or 0) + 1
                M._lastTick = os.clock()
                M._runFarmLoop()
            end
            task.wait(2)
        end
        M._watchdogOn = false
    end)
end

function M.setFarm(on)
    local state = on and true or false
    M._farmOn = state
    M._farmGen = (M._farmGen or 0) + 1
    setToggleList(M._levelToggles, state)

    if state then
        M._bossOn, M._nearestOn = false, false
        setToggleList(M._bossToggles, false)
        setToggleList(M._nearestToggles, false)
        M.forceEnglishGame()
        M.syncLiveSpawns()
    else
        M._target, M._collecting, M._curKey = nil, false, nil
        setToggleList(M._matToggles, false)
        setToggleList(M._nextIslandToggles, false)
        cleanupPhysics()
        if M._core then M._core.info("level farm OFF") end
        return
    end
    if not M._core then return end
    M._curKey, M._target, M._collecting, M._anchor = nil, nil, false, nil
    M._killCount, M._killReq, M._prevAlive = 0, 8, nil
    M._bringPos = {}
    M._fruitSkip = setmetatable({}, { __mode = "k" })
    M._fruitTries = setmetatable({}, { __mode = "k" })
    if not M.selected and M._ui then M._ui.notify("Auto quest: " .. M.bestForLevel().label) end
    if M.config.equip then M.equipWeapon() end
    M._lastTick = os.clock()
    M._runFarmLoop()
    M.startWatchdog()
    M._core.info("level farm ON")
end

function M.setNearestFarm(on)
    local state = on and true or false
    M._nearestOn = state
    M._farmGen = (M._farmGen or 0) + 1
    local gen = M._farmGen
    setToggleList(M._nearestToggles, state)

    if state then
        M._farmOn, M._bossOn = false, false
        setToggleList(M._levelToggles, false)
        setToggleList(M._bossToggles, false)
        M.forceEnglishGame()
    else
        M._target = nil
        cleanupPhysics()
        if M._core then M._core.info("nearest farm OFF") end
        return
    end
    if not M._core then return end
    M._mobName, M._anchor, M._target = nil, nil, nil
    M._bringPos = {}
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then
            combat.setupHitId()
            task.delay(0.7, function()
                if M._nearestOn and M._farmGen == gen and M.config.equip then M.equipWeapon() end
            end)
        end
        while M._nearestOn and M._farmGen == gen do
            if M.config.equip then M.equipWeapon() end
            local target = combat and combat.nearest and combat.nearest(1e9)
            if target and teleport and combat and M._nearestOn and M._farmGen == gen then
                M._target = target
                M._mobName = "__NEAREST_ALL__"
                local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                local h = hrp()
                if part and h then
                    if (part.Position - h.Position).Magnitude > M.config.hoverRange then
                        moveToPos(teleport, part.Position + Vector3.new(0, M.config.heightOffset, 0))
                    else
                        cancelMove(teleport)
                    end
                    if M.config.bring then M.bringMobsSmart(target, part.Position, true) end
                end
                local center = (M.config.bring and M._bringPos["__NEAREST_ALL__"]) or (part and part.Position)
                local cluster = M.getClusterMobs(nil, center, 85)
                M.attackCluster(combat, target, cluster)

                if M.config.useSkillsInFarm and center then
                    M.castSelectedSkills(center)
                end
                if combat.config and combat.config.targetPlayers and combat.attackPlayersInRange then
                    combat.attackPlayersInRange(combat.config.playerRange)
                end
            else
                M._target = nil
            end
            task.wait(M.config.attackInterval)
        end
        if not M._nearestOn then cleanupPhysics() end
    end)
    M._core.info("nearest farm ON")
end

function M.setBossFarm(on)
    local state = on and true or false
    M._bossOn = state
    M._farmGen = (M._farmGen or 0) + 1
    local gen = M._farmGen
    setToggleList(M._bossToggles, state)

    if state then
        M._farmOn, M._nearestOn = false, false
        setToggleList(M._levelToggles, false)
        setToggleList(M._nearestToggles, false)
        M.forceEnglishGame()
    else
        M._target = nil
        cleanupPhysics()
        if M._core then M._core.info("boss farm OFF") end
        return
    end
    if not M._core then return end
    M._target = nil
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then
            combat.setupHitId()
            task.delay(0.7, function()
                if M._bossOn and M._farmGen == gen and M.config.equip then M.equipWeapon() end
            end)
        end
        while M._bossOn and M._farmGen == gen do
            if M.config.equip then M.equipWeapon() end
            local b = M.selectedBoss
            if not b then
                task.wait(1)
            else
                local target = M.nearestMob(b.name)
                if target and M._bossOn and M._farmGen == gen then
                    M._target = target
                    local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                    local h = hrp()
                    if part and h and teleport then
                        if (part.Position - h.Position).Magnitude > M.config.hoverRange then
                            moveToPos(teleport, part.Position + Vector3.new(0, M.config.heightOffset, 0))
                        else
                            cancelMove(teleport)
                        end
                    end
                    if combat then
                        if combat.attackOnce then combat.attackOnce(target) end
                        if M.config.useSkillsInFarm and part then
                            M.castSelectedSkills(part.Position)
                        end
                        if combat.config and combat.config.targetPlayers and combat.attackPlayersInRange then
                            combat.attackPlayersInRange(combat.config.playerRange)
                        end
                    end
                    task.wait(M.config.attackInterval)
                else
                    M._target = nil
                    local tp = M._core and M._core.modules.teleport
                    local spPos = M.getDynamicSpawn(b.name) or b.pos
                    if tp and spPos and M._bossOn and M._farmGen == gen then
                        moveToPos(tp, spPos + Vector3.new(0, M.config.heightOffset, 0))
                    end
                    task.wait(1.5)
                end
            end
        end
        if not M._bossOn then cleanupPhysics() end
    end)
    M._core.info("boss farm ON")
end

local function entryByMob(list, mob)
    for _, q in ipairs(list) do if q.mob == mob then return q end end
end

function M.setMaterialFarm(on)
    setToggleList(M._matToggles, on and true or false)
    if on then
        local list = M.currentList()
        local src = M._matMob or (list[1] and list[1].mob)
        local q = src and entryByMob(list, src)
        if not q then
            if M._ui then M._ui.notify("Vui lòng chọn nguyên liệu trước!") end
            setToggleList(M._matToggles, false)
            return
        end
        M.selected, M._curKey = q, nil
        if M._ui then M._ui.notify("Material farm: " .. src) end
    end
    M.setFarm(on)
end

function M.setAutoNextIsland(on)
    setToggleList(M._nextIslandToggles, on and true or false)
    if on then M.selected, M._curKey = nil, nil end
    M.setFarm(on)
end

function M.stop()
    M._statAuto, M._farmOn, M._bossOn, M._nearestOn, M._berryOn = false, false, false, false, false
    M._farmGen = (M._farmGen or 0) + 1
    M._target, M._collecting, M._curKey = nil, false, nil
    setToggleList(M._levelToggles, false)
    setToggleList(M._nearestToggles, false)
    setToggleList(M._bossToggles, false)
    setToggleList(M._matToggles, false)
    setToggleList(M._nextIslandToggles, false)
    cleanupPhysics()
    local h = hrp()
    if h and h.Anchored then h.Anchored = false end
end

-- Cập nhật hiển thị bảng chọn skill theo loại vũ khí (Melee: 3, Sword/Gun: 2, Blox Fruit: 5)
function M.refreshSkillPanels()
    local cat = M.getActiveWeaponCategory()
    local allowed = {}
    for _, k in ipairs(WEAPON_SKILL_KEYS[cat] or WEAPON_SKILL_KEYS["Melee"]) do
        allowed[k] = true
    end

    for _, panel in ipairs(M._skillPanels) do
        if panel.frame then
            panel.frame.Visible = M.config.useSkillsInFarm
        end
        if panel.header then
            panel.header.Text = ("Chọn chiêu (%s):"):format(cat)
        end
        for keyName, btnObj in pairs(panel.buttons or {}) do
            local show = allowed[keyName] == true
            if btnObj.btn then
                btnObj.btn.Visible = show
            end
            if btnObj.sync then
                btnObj.sync()
            end
        end
    end
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    M.stop()
    M.syncLiveSpawns()

    Core.track(RunService.Stepped:Connect(function()
        local farming = M._farmOn or M._bossOn or M._nearestOn
        local ch = LP.Character
        if not ch then return end

        if farming then
            for _, part in ipairs(ch:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
            end
            local torso = ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("HumanoidRootPart")
            if torso then
                if not M._bv or not M._bv.Parent then
                    M._bv = Instance.new("BodyVelocity")
                    M._bv.Name = "ZebisFarmBV"
                    M._bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                    M._bv.Velocity = Vector3.zero
                    M._bv.Parent = torso
                end
                M._bv.Velocity = Vector3.zero
            end
        elseif M._bv then
            pcall(function() M._bv:Destroy() end)
            M._bv = nil
        end
    end))

    Core.track(RunService.RenderStepped:Connect(function()
        if not (M._farmOn or M._bossOn or M._nearestOn) then return end
        local h = hrp()
        if not h or M._collecting then return end
        if h.Anchored then h.Anchored = false end
        h.AssemblyLinearVelocity = Vector3.zero

        local t = M._target
        local part = t and (t:FindFirstChild("HumanoidRootPart") or t.PrimaryPart)
        if part and (part.Position - h.Position).Magnitude < M.config.hoverRange then
            local focusPos = (M.config.bring and M._mobName and M._bringPos[M._mobName]) or part.Position
            h.CFrame = CFrame.new(focusPos + Vector3.new(0, M.config.heightOffset, 0))
            h.AssemblyLinearVelocity = Vector3.zero
        end
    end))

    local combat = Core.modules.combat
    local equipToggles = {}
    local autoSkillToggles = {}

    local function syncEquipToggleUI(state)
        M.config.equip = state
        for _, tg in ipairs(equipToggles) do
            if tg and tg.Get() ~= state then
                tg.Set(state)
            end
        end
    end

    local function syncAutoSkillToggleUI(state)
        M.config.useSkillsInFarm = state
        for _, tg in ipairs(autoSkillToggles) do
            if tg and tg.Get and tg.Get() ~= state then
                tg.Set(state)
            end
        end
        M.refreshSkillPanels()
    end

    local function buildSkillSelectorPanel(parentPage)
        local holder = Instance.new("Frame")
        holder.Name = "SkillSelectorPanel"
        holder.Size = UDim2.new(1, 0, 0, 58)
        holder.BackgroundColor3 = Color3.fromRGB(24, 27, 36)
        holder.BorderSizePixel = 0
        holder.Visible = M.config.useSkillsInFarm
        holder.Parent = parentPage

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = holder

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(52, 58, 76)
        stroke.Thickness = 1
        stroke.Parent = holder

        local header = Instance.new("TextLabel")
        header.Size = UDim2.new(1, -16, 0, 20)
        header.Position = UDim2.new(0, 10, 0, 4)
        header.BackgroundTransparency = 1
        header.Font = Enum.Font.GothamSemibold
        header.TextSize = 12
        header.TextColor3 = Color3.fromRGB(200, 210, 230)
        header.TextXAlignment = Enum.TextXAlignment.Left
        header.Text = "Chọn chiêu (Melee):"
        header.Parent = holder

        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -16, 0, 26)
        row.Position = UDim2.new(0, 8, 0, 26)
        row.BackgroundTransparency = 1
        row.Parent = holder

        local layout = Instance.new("UIListLayout")
        layout.FillDirection = Enum.FillDirection.Horizontal
        layout.Padding = UDim.new(0, 6)
        layout.VerticalAlignment = Enum.VerticalAlignment.Center
        layout.Parent = row

        local buttons = {}
        for _, keyName in ipairs({ "Z", "X", "C", "V", "F" }) do
            local btn = Instance.new("TextButton")
            btn.Name = "Skill_" .. keyName
            btn.Size = UDim2.new(0, 44, 0, 24)
            btn.Font = Enum.Font.GothamBold
            btn.TextSize = 12
            btn.AutoButtonColor = false
            btn.Parent = row

            local bCorner = Instance.new("UICorner")
            bCorner.CornerRadius = UDim.new(0, 6)
            bCorner.Parent = btn

            local function syncBtn()
                local active = M.config.skills[keyName] == true
                btn.BackgroundColor3 = active and Color3.fromRGB(58, 134, 255) or Color3.fromRGB(38, 42, 54)
                btn.TextColor3 = active and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(160, 170, 190)
                btn.Text = (active and "✓ " or "") .. keyName
            end

            btn.MouseButton1Click:Connect(function()
                M.config.skills[keyName] = not M.config.skills[keyName]
                M.refreshSkillPanels()
            end)

            syncBtn()
            buttons[keyName] = { btn = btn, sync = syncBtn }
        end

        M._skillPanels[#M._skillPanels + 1] = {
            frame = holder,
            header = header,
            buttons = buttons,
        }
    end

    local function buildFarm(page, mobs, bosses, saber, materials)
        if not page then return end
        local lvTg = UI.toggle(page, "Auto level farm", "Tự nhận nhiệm vụ & bay đánh quái theo cấp độ", false, function(s) M.setFarm(s) end)
        M._levelToggles[#M._levelToggles + 1] = lvTg

        local nrTg = UI.toggle(page, "Farm Nearest", "Đánh quái gần nhất mà không nhận nhiệm vụ", false, function(s) M.setNearestFarm(s) end)
        M._nearestToggles[#M._nearestToggles + 1] = nrTg

        if materials then
            local niTg = UI.toggle(page, "Auto Next Island", "Tự động chuyển đảo & quái phù hợp với cấp hiện tại", false, function(s) M.setAutoNextIsland(s) end)
            M._nextIslandToggles[#M._nextIslandToggles + 1] = niTg
        end

        local labels = { "Auto (by level)" }
        for _, q in ipairs(mobs) do labels[#labels + 1] = q.label end
        UI.dropdown(page, "Quest", "Chọn quái mục tiêu (Auto = tự chọn theo cấp)", labels, function(sel)
            if sel == "Auto (by level)" then
                M.selected = nil
            else
                for _, q in ipairs(mobs) do if q.label == sel then M.selected = q; break end end
            end
            M._curKey = nil
        end)

        UI.button(page, "Đồng bộ tọa độ quái mới (Auto-Sync)", "Quét trực tiếp tọa độ spawn từ server hiện tại", function()
            local n = M.syncLiveSpawns()
            UI.notify(("Đã cập nhật %d điểm spawn quái từ server!"):format(n))
        end)

        UI.numberInput(page, "Height offset", "Độ cao đứng trên đầu quái (studs)", 0, 40, M.config.heightOffset, function(v)
            M.config.heightOffset = v
        end)
        UI.toggle(page, "Bring mob", "Gom quái mượt mà bằng vật lý AlignPosition", M.config.bring, function(s)
            M.config.bring = s
        end)
        UI.numberInput(page, "Bring Distance", "Bán kính tối đa gom quái lại một điểm (studs)", 50, 500, M.config.bringDistance, function(v)
            M.config.bringDistance = v
        end)

        local skTg = UI.toggle(page, "Auto skills", "Tự động dùng chiêu vũ khí khi đang farm", M.config.useSkillsInFarm, function(s)
            syncAutoSkillToggleUI(s)
        end)
        autoSkillToggles[#autoSkillToggles + 1] = skTg
        buildSkillSelectorPanel(page)

        UI.toggle(page, "Auto attack (mobs)", "Tự đánh quái gần nhất (chạy độc lập)", false, function(s)
            if s and M.config.equip then M.equipWeapon() end
            if combat and combat.setMobAuto then combat.setMobAuto(s) end
        end)
        UI.numberInput(page, "Attack range", "Tầm phát hiện & đánh quái (studs)", 1, 300, (combat and combat.config and combat.config.range) or 120, function(v)
            if combat and combat.config then combat.config.range = v end
        end)

        UI.section(page, "CHỌN VŨ KHÍ FARM")
        UI.dropdown(page, "Loại vũ khí", "Chọn nhóm: Melee, Sword, Gun hoặc Blox Fruit", { "Melee", "Sword", "Gun", "Blox Fruit" }, function(s)
            M.config.equipType = s
            M.config.equipExactName = "Auto (Theo loại)"
            syncEquipToggleUI(true)
            M.equipWeapon(s)
            M.refreshSkillPanels()
        end)

        UI.dropdown(page, "Vũ khí trong túi", "Chọn nhanh vũ khí hiện có trong hành trang", M.getOwnedWeapons(), function(sel)
            M.config.equipExactName = sel
            syncEquipToggleUI(true)
            if sel == "Auto (Theo loại)" then
                M.equipWeapon(M.config.equipType)
            else
                M.equipWeapon(sel)
            end
            M.refreshSkillPanels()
        end)

        local weaponBox = UI.textbox(page, "Hoặc nhập tên vũ khí cụ thể (VD: Sharkman Karate)...")
        UI.button(page, "Áp dụng tên vũ khí", "Cầm đúng vũ khí vừa nhập", function()
            local txt = weaponBox.Text:match("^%s*(.-)%s*$")
            if txt == "" then
                M.config.equipExactName = "Auto (Theo loại)"
                UI.notify("Đang dùng chế độ tự động theo loại: " .. M.config.equipType)
            else
                M.config.equipExactName = txt
                syncEquipToggleUI(true)
                local ok = M.equipWeapon(txt)
                UI.notify(ok and ("Đã trang bị: " .. txt) or ("Không tìm thấy '" .. txt .. "' trong túi!"))
            end
            M.refreshSkillPanels()
        end)

        local eqToggle = UI.toggle(page, "Tự động cầm vũ khí", "Luôn giữ vũ khí đã chọn khi đang farm", M.config.equip, function(s)
            M.config.equip = s
            if s then M.equipWeapon() end
        end)
        equipToggles[#equipToggles + 1] = eqToggle

        UI.section(page, "BOSS")
        local bl = {}
        for _, b in ipairs(bosses) do bl[#bl + 1] = ("%s (Lv %d)"):format(b.name, b.level) end
        M.selectedBoss = bosses[1]
        UI.dropdown(page, "Boss", "Chọn Boss muốn săn", bl, function(sel)
            for _, b in ipairs(bosses) do if ("%s (Lv %d)"):format(b.name, b.level) == sel then M.selectedBoss = b; break end end
        end)
        local bossTg = UI.toggle(page, "Farm Boss", "Tự động bay tới & săn Boss khi hồi sinh", false, function(s) M.setBossFarm(s) end)
        M._bossToggles[#M._bossToggles + 1] = bossTg

        if saber then
            UI.toggle(page, "Auto Saber", "Tự động săn Saber Expert để mở khóa kiếm Saber", false, function(s)
                if s then for _, b in ipairs(bosses) do if b.name == "Saber Expert" then M.selectedBoss = b; break end end end
                M.setBossFarm(s)
            end)
        end

        if materials then
            UI.section(page, "MATERIALS")
            local mlabels = {}
            for _, m in ipairs(materials) do mlabels[#mlabels + 1] = m.mat .. "  (" .. m.mob .. ")" end
            M._matMob = materials[1] and materials[1].mob
            UI.dropdown(page, "Material", "Chọn nguyên liệu cần cày", mlabels, function(sel)
                for _, m in ipairs(materials) do if (m.mat .. "  (" .. m.mob .. ")") == sel then M._matMob = m.mob; break end end
            end)
            local matTg = UI.toggle(page, "Material Farm", "Tự động farm quái rơi nguyên liệu đã chọn", false, function(s) M.setMaterialFarm(s) end)
            M._matToggles[#M._matToggles + 1] = matTg
        end

        UI.section(page, "STATS")
        UI.dropdown(page, "Stat", "Chỉ số tự động cộng điểm", M.stats, function(s) M.config.stat = s end)
        UI.numberInput(page, "Amount", "Số điểm cộng mỗi lần", 1, 100, M.config.statAmount, function(v) M.config.statAmount = v end)
        UI.toggle(page, "Auto add points", "Tự động cộng điểm liên tục khi có điểm dư", false, function(s) M.setStatAuto(s) end)
    end

    buildFarm(UI.page("Farm"), M.sea1, M.bosses, true, nil)
    buildFarm(UI.page("Farm 2"), M.sea2, M.bosses2, false, M.sea2materials)
    buildFarm(UI.page("Farm 3"), M.sea3, M.bosses3, false, M.sea3materials)
    M.refreshSkillPanels()

    local mp = UI.page("Farm")
    if mp then
        UI.section(mp, "CHESTS & BERRIES")
        UI.toggle(mp, "Auto collect berries", "Tự động thu hoạch bụi Berry gần đó", false, function(s) M.setBerryFarm(s) end)
    end

    Core.register("farm", M)
    return M
end

return M

end

__MODULES["player"] = function()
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

end

__MODULES["esp"] = function()
-- ESP: Định vị Người chơi, Trái Ác Quỷ, Rương, Boss & Đảo sự kiện (Highlight + Billboard 3 dòng + Thanh máu mượt)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer

local M = {}

M.config = {
    players = false,
    fruits = false,
    chests = false,
    bosses = false,
    islands = false,
    showHp = true,
    showDist = true,
    maxDist = 6000,
    refreshRate = 0.2,
}

M._entries = {}
M._running = false
M._lastScan = 0

local EVENT_ISLAND_KEYWORDS = {
    "Mirage", "Kitsune", "Prehistoric", "Frozen Dimension", "Leviathan",
    "Tiki", "Mansion", "Castle", "Port Town", "Haunted", "Hydra",
    "Great Tree", "Cake", "Hot and Cold", "Cursed Ship", "Dark Arena",
}

local function hrp(char)
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function myHrp()
    return LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
end

local function getPlayerLevel(player)
    local ok, lv = pcall(function()
        local data = player:FindFirstChild("Data")
        local levelObj = data and data:FindFirstChild("Level")
        return levelObj and levelObj.Value
    end)
    if ok and lv ~= nil then
        return tostring(lv)
    end
    local ls = player:FindFirstChild("leaderstats")
    local lsLv = ls and (ls:FindFirstChild("Level") or ls:FindFirstChild("Lv"))
    if lsLv and lsLv.Value ~= nil then
        return tostring(lsLv.Value)
    end
    return "?"
end

local function hpColor(pct)
    pct = math.clamp(pct, 0, 1)
    if pct > 0.55 then
        return Color3.fromRGB(75, 235, 135)
    elseif pct > 0.25 then
        return Color3.fromRGB(255, 195, 65)
    end
    return Color3.fromRGB(255, 75, 85)
end

local function destroyEntry(inst)
    local e = M._entries[inst]
    if not e then return end
    pcall(function()
        if e.highlight then e.highlight:Destroy() end
        if e.billboard then e.billboard:Destroy() end
    end)
    M._entries[inst] = nil
end

local function clearByKind(kind)
    for inst, e in pairs(M._entries) do
        if not kind or e.kind == kind then
            destroyEntry(inst)
        end
    end
end

local function purgeAllWorldTags()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "ZebisESP_BB" or obj.Name == "ZebisESP_HL" then
            pcall(function() obj:Destroy() end)
        end
    end
end

local function createVisual(adorneePart, highlightModel, color, hasHpBar, isPlayer)
    if not adorneePart or not adorneePart.Parent then return nil end

    -- Xóa trùng nếu part đã có ESP cũ
    for _, child in ipairs(adorneePart:GetChildren()) do
        if child.Name == "ZebisESP_BB" or child.Name == "ZebisESP_HL" then
            child:Destroy()
        end
    end

    local hl = Instance.new("Highlight")
    hl.Name = "ZebisESP_HL"
    hl.FillColor = color
    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
    hl.FillTransparency = isPlayer and 0.75 or 0.65
    hl.OutlineTransparency = 0.25
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee = highlightModel or adorneePart
    hl.Parent = adorneePart

    local bb = Instance.new("BillboardGui")
    bb.Name = "ZebisESP_BB"
    bb.Size = UDim2.fromOffset(220, isPlayer and 46 or (hasHpBar and 34 or 22))
    bb.StudsOffset = Vector3.new(0, isPlayer and 3.6 or (hasHpBar and 3.2 or 2.4), 0)
    bb.AlwaysOnTop = true
    bb.MaxDistance = 15000
    bb.Adornee = adorneePart
    bb.Parent = adorneePart

    -- Dùng UIListLayout để xếp dọc 3 thành phần thẳng hàng, không bao giờ lệch
    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Vertical
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 2)
    layout.Parent = bb

    -- Dòng 1: Tên - Level
    local lbl = Instance.new("TextLabel")
    lbl.Name = "TitleLabel"
    lbl.LayoutOrder = 1
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.new(1, 0, 0, 15)
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12
    lbl.TextColor3 = isPlayer and Color3.fromRGB(255, 255, 255) or color
    lbl.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
    lbl.TextStrokeTransparency = 0.1
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Parent = bb

    -- Dòng 2: [ Khoảng cách ] (Chỉ dùng riêng cho Player)
    local distLabel
    if isPlayer then
        distLabel = Instance.new("TextLabel")
        distLabel.Name = "DistLabel"
        distLabel.LayoutOrder = 2
        distLabel.BackgroundTransparency = 1
        distLabel.Size = UDim2.new(1, 0, 0, 13)
        distLabel.Font = Enum.Font.GothamSemibold
        distLabel.TextSize = 10.5
        distLabel.TextColor3 = Color3.fromRGB(150, 215, 255)
        distLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
        distLabel.TextStrokeTransparency = 0.15
        distLabel.Parent = bb
    end

    -- Dòng 3: Thanh máu mini gọn đẹp (không chữ, không %)
    local hpBg, hpFill
    if hasHpBar then
        hpBg = Instance.new("Frame")
        hpBg.Name = "HpBarBg"
        hpBg.LayoutOrder = 3
        hpBg.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
        hpBg.BackgroundTransparency = 0.1
        hpBg.BorderSizePixel = 0
        hpBg.Size = isPlayer and UDim2.fromOffset(64, 5) or UDim2.fromOffset(84, 5)
        hpBg.Parent = bb

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(0, 0, 0)
        stroke.Thickness = 1
        stroke.Transparency = 0.2
        stroke.Parent = hpBg

        local cBg = Instance.new("UICorner")
        cBg.CornerRadius = UDim.new(1, 0)
        cBg.Parent = hpBg

        hpFill = Instance.new("Frame")
        hpFill.Name = "HpBarFill"
        hpFill.BackgroundColor3 = Color3.fromRGB(75, 235, 135)
        hpFill.BorderSizePixel = 0
        hpFill.Size = UDim2.new(1, 0, 1, 0)
        hpFill.Parent = hpBg

        local cFl = Instance.new("UICorner")
        cFl.CornerRadius = UDim.new(1, 0)
        cFl.Parent = hpFill
    end

    return {
        highlight = hl,
        billboard = bb,
        label = lbl,
        distLabel = distLabel,
        hpBg = hpBg,
        hpFill = hpFill,
    }
end

local function ensureEntry(inst, kind, part, model, color, hasHpBar, isPlayer)
    local e = M._entries[inst]
    if e and e.billboard and e.billboard.Parent and e.billboard.Adornee == part then
        return e
    end
    destroyEntry(inst)
    local vis = createVisual(part, model, color, hasHpBar, isPlayer)
    if not vis then return nil end
    vis.kind = kind
    M._entries[inst] = vis
    return vis
end

local function updateEntryText(e, title, distStuds, hum)
    if e.kind == "player" then
        e.label.Text = title

        if e.distLabel then
            if M.config.showDist and distStuds then
                e.distLabel.Visible = true
                e.distLabel.Text = ("[ %dm ]"):format(math.floor(distStuds))
            else
                e.distLabel.Visible = false
            end
        end

        if e.hpBg and e.hpFill then
            if M.config.showHp and hum and hum.MaxHealth > 0 then
                local pct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
                e.hpBg.Visible = true
                e.hpFill.Size = UDim2.new(pct, 0, 1, 0)
                e.hpFill.BackgroundColor3 = hpColor(pct)
            else
                e.hpBg.Visible = false
            end
        end
        return
    end

    -- Định dạng cho Fruit / Chest / Boss / Island
    local parts = { title }
    if M.config.showDist and distStuds then
        parts[#parts + 1] = ("[%dm]"):format(math.floor(distStuds))
    end
    e.label.Text = table.concat(parts, " ")

    if e.hpBg and e.hpFill then
        if M.config.showHp and hum and hum.MaxHealth > 0 then
            local pct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
            e.hpBg.Visible = true
            e.hpFill.Size = UDim2.new(pct, 0, 1, 0)
            e.hpFill.BackgroundColor3 = hpColor(pct)
        else
            e.hpBg.Visible = false
        end
    end
end

local function isBossModel(model)
    if not model or not model:IsA("Model") then return false end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    if Players:GetPlayerFromCharacter(model) then return false end
    if hum.MaxHealth >= 25000 then return true end
    local n = model.Name:lower()
    for _, kw in ipairs({ "boss", "admiral", "king", "queen", "prince", "lord", "indra", "dough", "leviathan", "terror", "shark" }) do
        if n:find(kw, 1, true) then return true end
    end
    return false
end

local function fruitHandle(tool)
    if not (tool and tool:IsA("Tool")) then return nil end
    local orig = tool:GetAttribute("OriginalName")
    if orig or tostring(tool.Name):find("-", 1, true) then
        return tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart")
    end
    return nil
end

local function scanAndUpdate()
    local mh = myHrp()
    local myPos = mh and mh.Position
    local active = {}

    -- 1. Player ESP: Tên - Level / [ Khoảng cách ] / Thanh Máu
    if M.config.players then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                local ch = p.Character
                local root = hrp(ch)
                local hum = ch:FindFirstChildOfClass("Humanoid")
                if root and hum and hum.Health > 0 then
                    local dist = myPos and (root.Position - myPos).Magnitude or 0
                    if dist <= M.config.maxDist then
                        active[ch] = true
                        local e = ensureEntry(ch, "player", root, ch, Color3.fromRGB(255, 95, 105), true, true)
                        if e then
                            local lv = getPlayerLevel(p)
                            local header = ("%s - Lv.%s"):format(p.Name, lv)
                            updateEntryText(e, header, dist, hum)
                        end
                    end
                end
            end
        end
    end

    -- 2. Fruit ESP
    if M.config.fruits then
        for _, obj in ipairs(workspace:GetChildren()) do
            local part = fruitHandle(obj)
            if part then
                local dist = myPos and (part.Position - myPos).Magnitude or 0
                if dist <= M.config.maxDist then
                    active[obj] = true
                    local realName = obj:GetAttribute("OriginalName") or obj.Name
                    local e = ensureEntry(obj, "fruit", part, obj, Color3.fromRGB(115, 225, 255), false, false)
                    if e then
                        updateEntryText(e, "🍎 " .. tostring(realName), dist, nil)
                    end
                end
            end
        end
    end

    -- 3. Chest ESP
    if M.config.chests then
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("Model") and (d.Name:match("^Chest%d*$") or d.Name == "SilverChest") then
                local part = d.PrimaryPart or d:FindFirstChildWhichIsA("BasePart")
                if part then
                    local dist = myPos and (part.Position - myPos).Magnitude or 0
                    if dist <= M.config.maxDist then
                        active[d] = true
                        local isSilver = (d.Name == "SilverChest")
                        local col = isSilver and Color3.fromRGB(215, 225, 245) or Color3.fromRGB(255, 205, 65)
                        local e = ensureEntry(d, "chest", part, d, col, false, false)
                        if e then
                            updateEntryText(e, (isSilver and "◇ " or "□ ") .. d.Name, dist, nil)
                        end
                    end
                end
            end
        end
    end

    -- 4. Boss ESP
    if M.config.bosses then
        local enemies = workspace:FindFirstChild("Enemies")
        local pool = enemies and enemies:GetChildren() or {}
        for _, m in ipairs(pool) do
            if isBossModel(m) then
                local root = hrp(m) or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart")
                local hum = m:FindFirstChildOfClass("Humanoid")
                if root and hum then
                    local dist = myPos and (root.Position - myPos).Magnitude or 0
                    if dist <= M.config.maxDist then
                        active[m] = true
                        local e = ensureEntry(m, "boss", root, m, Color3.fromRGB(255, 115, 220), true, false)
                        if e then
                            updateEntryText(e, "☠ " .. m.Name, dist, hum)
                        end
                    end
                end
            end
        end
    end

    -- 5. Event / Special Island ESP
    if M.config.islands then
        local mapFolder = workspace:FindFirstChild("Map")
        local roots = mapFolder and mapFolder:GetChildren() or workspace:GetChildren()
        for _, item in ipairs(roots) do
            if item:IsA("Model") or item:IsA("Folder") then
                local nameLower = item.Name:lower()
                local matched = false
                for _, kw in ipairs(EVENT_ISLAND_KEYWORDS) do
                    if nameLower:find(kw:lower(), 1, true) then
                        matched = true
                        break
                    end
                end
                if matched then
                    local ok, piv = pcall(function()
                        return item:IsA("Model") and item:GetPivot().Position or nil
                    end)
                    local anchorPart = item:FindFirstChildWhichIsA("BasePart", true)
                    local pos = (ok and piv) or (anchorPart and anchorPart.Position)
                    if pos and anchorPart then
                        local dist = myPos and (pos - myPos).Magnitude or 0
                        if dist <= M.config.maxDist then
                            active[item] = true
                            local e = ensureEntry(item, "island", anchorPart, item:IsA("Model") and item or nil, Color3.fromRGB(130, 250, 185), false, false)
                            if e then
                                updateEntryText(e, "◆ " .. item.Name, dist, nil)
                            end
                        end
                    end
                end
            end
        end
    end

    for inst in pairs(M._entries) do
        if not active[inst] then
            destroyEntry(inst)
        end
    end
end

function M.start()
    if M._running then return end
    M._running = true
    scanAndUpdate()
end

function M.stop()
    M._running = false
    M.config.players = false
    M.config.fruits = false
    M.config.chests = false
    M.config.bosses = false
    M.config.islands = false
    clearByKind(nil)
    purgeAllWorldTags()
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    purgeAllWorldTags()

    local page = UI.page("ESP") or UI.page("Player")
    if not page then return M end

    UI.section(page, "ESP MỞ RỘNG")
    UI.toggle(page, "ESP Người chơi", "Hiện tên, level, thanh máu và khoảng cách", M.config.players, function(v)
        M.config.players = v
        if not v then clearByKind("player") end
    end)
    UI.toggle(page, "ESP Trái ác quỷ", "Đánh dấu trái ác quỷ rơi trên bản đồ", M.config.fruits, function(v)
        M.config.fruits = v
        if not v then clearByKind("fruit") end
    end)
    UI.toggle(page, "ESP Rương", "Đánh dấu rương và khoảng cách", M.config.chests, function(v)
        M.config.chests = v
        if not v then clearByKind("chest") end
    end)
    UI.toggle(page, "ESP Boss", "Đánh dấu Boss sống, thanh máu và khoảng cách", M.config.bosses, function(v)
        M.config.bosses = v
        if not v then clearByKind("boss") end
    end)
    UI.toggle(page, "ESP Đảo sự kiện", "Đánh dấu đảo/khu vực sự kiện và khoảng cách", M.config.islands, function(v)
        M.config.islands = v
        if not v then clearByKind("island") end
    end)
    UI.toggle(page, "Hiện thanh máu", "Hiển thị thanh máu dưới tên người chơi / Boss", M.config.showHp, function(v)
        M.config.showHp = v
    end)
    UI.toggle(page, "Hiện khoảng cách", "Hiển thị khoảng cách tính theo mét", M.config.showDist, function(v)
        M.config.showDist = v
    end)
    UI.numberInput(page, "Tầm quét ESP", "Khoảng cách tối đa hiển thị ESP (mét)", 200, 20000, M.config.maxDist, function(v)
        M.config.maxDist = v
    end)

    M.start()

    Core.track(RunService.Heartbeat:Connect(function()
        if not M._running then return end
        local now = os.clock()
        if now - M._lastScan >= M.config.refreshRate then
            M._lastScan = now
            pcall(scanAndUpdate)
        end
    end))

    Core.register("esp", M)
    return M
end

return M

end

__MODULES["fps"] = function()
-- FPS: Tối ưu đồ họa siêu mượt, Giới hạn FPS (ô nhập số) & Màn hình đen (Black Screen) treo máy giảm lag
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local M = {}
M._boosted = false
M._blackScreenOn = false
M._blackGui = nil
M._fpsCap = 60

function M.applyBoost(level)
    M._boosted = true
    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)

    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        Lighting.Brightness = 1
        for _, v in ipairs(Lighting:GetChildren()) do
            if v:IsA("PostEffect") or v:IsA("BloomEffect") or v:IsA("BlurEffect") or v:IsA("DepthOfFieldEffect") or v:IsA("SunRaysEffect") or v:IsA("ColorCorrectionEffect") then
                v.Enabled = false
            end
        end
    end)

    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        pcall(function()
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 0
            terrain.Decoration = false
        end)
    end

    for _, obj in ipairs(Workspace:GetDescendants()) do
        pcall(function()
            if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
                obj.Enabled = false
            elseif obj:IsA("Decal") or obj:IsA("Texture") then
                if level == "ultra" then
                    obj.Transparency = 1
                end
            elseif obj:IsA("BasePart") and not obj:IsA("MeshPart") then
                obj.Material = Enum.Material.SmoothPlastic
                obj.Reflectance = 0
                obj.CastShadow = false
            elseif obj:IsA("MeshPart") then
                obj.Material = Enum.Material.SmoothPlastic
                obj.Reflectance = 0
                obj.CastShadow = false
                if level == "ultra" then
                    obj.TextureID = ""
                end
            end
        end)
    end
end

function M.setFpsCap(cap)
    M._fpsCap = cap
    if setfpscap then
        pcall(setfpscap, cap)
    end
end

-- Màn hình đen giảm tải GPU tuyệt đối khi treo máy farm đêm
function M.setBlackScreen(on)
    M._blackScreenOn = on and true or false
    pcall(function()
        RunService:Set3dRenderingEnabled(not M._blackScreenOn)
    end)

    if not M._blackScreenOn then
        if M._blackGui then
            pcall(function() M._blackGui:Destroy() end)
            M._blackGui = nil
        end
        return
    end

    if M._blackGui and M._blackGui.Parent then return end
    local host = (gethui and gethui()) or game:GetService("CoreGui")
    local sg = Instance.new("ScreenGui")
    sg.Name = "ZebisBlackScreen"
    sg.IgnoreGuiInset = true
    sg.DisplayOrder = 1
    sg.Parent = host

    local bg = Instance.new("Frame")
    bg.Size = UDim2.fromScale(1, 1)
    bg.BackgroundColor3 = Color3.fromRGB(8, 9, 12)
    bg.BorderSizePixel = 0
    bg.Parent = sg

    local infoLbl = Instance.new("TextLabel")
    infoLbl.Name = "Stats"
    infoLbl.Size = UDim2.new(1, -40, 0, 120)
    infoLbl.Position = UDim2.new(0, 20, 0.5, -80)
    infoLbl.BackgroundTransparency = 1
    infoLbl.Font = Enum.Font.GothamBold
    infoLbl.TextSize = 15
    infoLbl.TextColor3 = Color3.fromRGB(235, 238, 245)
    infoLbl.Text = "ZEBIS HUB • CHẾ ĐỘ TREO MÁY TIẾT KIỆM GPU"
    infoLbl.Parent = bg

    local offBtn = Instance.new("TextButton")
    offBtn.Size = UDim2.fromOffset(190, 34)
    offBtn.Position = UDim2.new(0.5, -95, 0.5, 45)
    offBtn.BackgroundColor3 = Color3.fromRGB(220, 48, 62)
    offBtn.BorderSizePixel = 0
    offBtn.Font = Enum.Font.GothamBold
    offBtn.TextSize = 13
    offBtn.TextColor3 = Color3.new(1, 1, 1)
    offBtn.Text = "Tắt Màn Hình Đen"
    offBtn.Parent = bg
    local c = Instance.new("UICorner", offBtn)
    c.CornerRadius = UDim.new(0, 8)
    offBtn.MouseButton1Click:Connect(function()
        M.setBlackScreen(false)
    end)

    M._blackGui = sg
end

function M.stop()
    M.setBlackScreen(false)
end

function M.init(Core, UI)
    M._core = Core

    -- Cập nhật thông số nhân vật trên màn hình đen mỗi giây
    Core.spawn(function()
        while task.wait(1) do
            if M._blackScreenOn and M._blackGui then
                local lbl = M._blackGui:FindFirstChild("Stats", true)
                if lbl then
                    local d = LP:FindFirstChild("Data")
                    local lv = d and d:FindFirstChild("Level") and d.Level.Value or 0
                    local beli = d and d:FindFirstChild("Beli") and d.Beli.Value or 0
                    local frag = d and d:FindFirstChild("Fragments") and d.Fragments.Value or 0
                    lbl.Text = ("ZEBIS HUB • TREO MÁY GIẢM LAG\n\nLevel: %s   |   Beli: %s   |   Fragments: %s\n(Bấm nút bên dưới để khôi phục hình ảnh 3D)"):format(
                        tostring(lv), tostring(beli), tostring(frag)
                    )
                end
            end
        end
    end)

    local p = UI.page("Tối Ưu FPS")
    if p then
        UI.section(p, "GIẢM LAG & ĐỒ HỌA")
        UI.button(p, "Tối ưu FPS (Cân bằng)", "Tắt bóng đổ, hạt hiệu ứng & chuyển vật liệu nhẹ", function()
            M.applyBoost("normal")
            UI.notify("Đã áp dụng tối ưu FPS (Cân bằng)!")
        end)
        UI.button(p, "Siêu giảm lag (Potato Mode)", "Xóa toàn bộ Texture & chi tiết thừa để đạt FPS tối đa", function()
            M.applyBoost("ultra")
            UI.notify("Đã bật chế độ Siêu giảm lag!")
        end)
        UI.toggle(p, "Màn hình đen treo máy (Black Screen)", "Tắt render 3D giảm 90% tải GPU khi cắm farm", false, function(v)
            M.setBlackScreen(v)
        end)

        UI.section(p, "GIỚI HẠN FPS")
        UI.numberInput(p, "Giới hạn FPS tối đa", "Nhập số FPS mong muốn (15 - 240)", 15, 240, 60, function(v)
            M.setFpsCap(v)
        end)
    end

    Core.register("fps", M)
    return M
end

return M

end

__MODULES["shop"] = function()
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

end

__MODULES["fruits"] = function()
-- Fruits: devil-fruit finder/teleport + gacha rolls + chest farm + awakening.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local M = {}
M.config = { chestCooldown = 3.5, randomCooldown = 90, storePoll = 3, storeHandPoll = 2 }
function M._setStatus(_) end
M.FRUITS = {
    "Barrier", "Blade", "Blizzard", "Bomb", "Buddha", "Chop", "Control", "Creation", "Dark",
    "Diamond", "Door", "Dough", "Dragon", "Eagle", "Falcon", "Flame", "Gas", "Ghost", "Gravity",
    "Ice", "Kilo", "Kitsune", "Leopard", "Light", "Lightning", "Love", "Magma", "Mammoth",
    "Mochi", "Pain", "Paw", "Phoenix", "Portal", "Quake", "Revive", "Rocket", "Rubber", "Rumble",
    "Sand", "Shadow", "Smoke", "Sound", "Spider", "Spike", "Spin", "Spirit", "Spring", "String",
    "T-Rex", "Venom", "Yeti",
}
M.selectedFruit = nil
M._fruitEsp, M._collect, M._snipe, M._store, M._random = false, false, false, false, false
M._chestOn, M._chestEspOn, M._chestEsp, M._collected, M._fruitEspMap = false, false, {}, {}, {}

local fireprompt = fireproximityprompt or function() end

local function hrp()
    local ch = LP.Character
    return ch and ch:FindFirstChild("HumanoidRootPart")
end

local function teleport()
    return M._core and M._core.modules.teleport
end

local function commF()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end

local function moveToPos(tp, pos)
    if not tp then return end
    if tp.go then tp.go(pos) elseif tp.to then tp.to(pos) end
end

local function stopMove(tp)
    if not tp then return end
    if tp.stop then tp.stop() elseif tp.cancel then tp.cancel() end
end

function M.getStock(mirage)
    local c = commF()
    if not c then return {} end
    local ok, map = pcall(function() return c:InvokeServer("GetFruits", mirage and true or false) end)
    return (ok and type(map) == "table") and map or {}
end

function M.fruitNames()
    local names = table.clone(M.FRUITS)
    table.sort(names)
    return names
end

function M.buy(name, mirage)
    local c = commF()
    if not (c and name) then return end
    local ok, res = pcall(function() return c:InvokeServer("PurchaseRawFruit", name, mirage and true or false) end)
    if M._core then M._core.info("PurchaseRawFruit", name, "ok=" .. tostring(ok), "res=" .. tostring(res)) end
    return res
end

function M.setSnipe(on)
    M._snipe = on and true or false
    if not (M._snipe and M._core) then return end
    M._core.spawn(function()
        while M._snipe do
            if M.selectedFruit then
                for _, isMirage in ipairs({ false, true }) do
                    for _, v in pairs(M.getStock(isMirage)) do
                        if type(v) == "table" and v.OnSale and v.ColorName == M.selectedFruit then
                            M.buy(v.ColorName, isMirage)
                            if M._ui then M._ui.notify("Sniped: " .. v.ColorName) end
                        end
                    end
                end
            end
            task.wait(M.config.storePoll)
        end
    end)
end

function M.storeHeld()
    local c = commF()
    if not c then return end
    local pools = {}
    if LP.Character then pools[#pools + 1] = LP.Character end
    local bp = LP:FindFirstChild("Backpack")
    if bp then pools[#pools + 1] = bp end
    for _, pool in ipairs(pools) do
        for _, t in ipairs(pool:GetChildren()) do
            if t:IsA("Tool") then
                local orig = t:GetAttribute("OriginalName")
                if orig and tostring(orig):find("-") then
                    pcall(function() c:InvokeServer("StoreFruit", orig, t) end)
                    if M._core then M._core.info("StoreFruit", orig) end
                end
            end
        end
    end
end

function M.setStore(on)
    M._store = on and true or false
    if not (M._store and M._core) then return end
    M._core.spawn(function()
        while M._store do
            M.storeHeld()
            task.wait(M.config.storeHandPoll)
        end
    end)
end

local function dealerName()
    local info = M._core and M._core.modules.info
    return (info and info.sea == "Sea2") and "AdvancedFruitDealer" or "FruitDealer"
end

function M.openDealer(mirage)
    local targetDealer = mirage and "AdvancedFruitDealer" or dealerName()
    local ok, err = pcall(function()
        local ctrl = RS:FindFirstChild("Controllers")
        local uiFolder = ctrl and ctrl:FindFirstChild("UI")
        local shopMod = uiFolder and uiFolder:FindFirstChild("FruitShop")
        local req = getfenv().require
        if shopMod and req then
            req(shopMod):Open(targetDealer)
        else
            error("FruitShop module not found")
        end
    end)
    if not ok then
        local c = commF()
        if c then pcall(function() c:InvokeServer("GetFruits", mirage and true or false) end) end
        pcall(function()
            local main = LP.PlayerGui:FindFirstChild("Main")
            local fs = main and main:FindFirstChild("FruitShop")
            if fs then fs.Visible = not fs.Visible end
        end)
    end
    if not ok and M._core then M._core.warn("openDealer fallback:", tostring(err)) end
end

function M.awakenAll()
    local c = commF()
    if not c then return end
    local bought = 0
    for _ = 1, 30 do
        local ok, v = pcall(function() return c:InvokeServer("Awakener", "Awaken") end)
        if ok and v == 1 then bought = bought + 1 else break end
        task.wait(0.25)
    end
    if M._ui then
        M._ui.notify(bought > 0 and ("Đã thức tỉnh " .. bought .. " kỹ năng!") or "Không có kỹ năng nào cần thức tỉnh (thiếu Fragments / chưa trang bị trái)")
    end
    if M._core then M._core.info("Awaken all", "count=" .. bought) end
end

function M.openAwakening()
    local c = commF()
    if c then pcall(function() c:InvokeServer("AwakeningChanger", "Check") end) end
    local ok = pcall(function()
        local ctrl = RS:FindFirstChild("Controllers")
        local uiFolder = ctrl and ctrl:FindFirstChild("UI")
        local awkMod = uiFolder and uiFolder:FindFirstChild("Awakening")
        local req = getfenv().require
        if awkMod and req then
            req(awkMod):Open()
        else
            error("Awakening module not found")
        end
    end)
    if not ok then
        pcall(function()
            local main = LP.PlayerGui:FindFirstChild("Main")
            local awk = main and main:FindFirstChild("AwakeningToggler")
            if awk then awk.Visible = not awk.Visible end
        end)
    end
    if M._ui then M._ui.notify(ok and "Đã mở menu Awakening" or "Cần hoàn thành Raid để mở khóa Awakening") end
    if M._core then M._core.info("Awakening", "open ok=" .. tostring(ok)) end
end

local function gachaRF()
    local mods = RS:FindFirstChild("Modules")
    local n = mods and mods:FindFirstChild("Net")
    return n and n:FindFirstChild("RF/GachaNetworkRF")
end

function M.rollGacha()
    local rf = gachaRF()
    if not rf then
        local c = commF()
        if c then pcall(function() c:InvokeServer("Cousin", "Buy") end) end
        if M._core then M._core.warn("GachaNetworkRF not found, used Cousin fallback") end
        return
    end
    local p = table.pack(pcall(function() return rf:InvokeServer({ Context = "Purchase", BoxName = "ZiolesGacha" }) end))
    if M._core then
        local parts = {}
        for i = 2, p.n do parts[#parts + 1] = tostring(p[i]) end
        M._core.info("Gacha result:", table.concat(parts, " | "))
    end
    return p
end

function M.setRandom(on)
    M._random = on and true or false
    if not (M._random and M._core) then
        M._setStatus("Gacha: off")
        return
    end
    M._core.spawn(function()
        while M._random do
            local ok, p = pcall(M.rollGacha)
            if M._ui then M._ui.notify("Đã quay Trái Ác Quỷ (Gacha)") end
            local cd = M.config.randomCooldown
            if ok and p then
                for i = 2, p.n do
                    if type(p[i]) == "number" and p[i] > 3 then
                        cd = math.clamp(math.floor(p[i]), 30, 300)
                        break
                    end
                end
            end
            while M._random and cd > 0 do
                M._setStatus(("Gacha: lần quay tiếp sau %ds"):format(cd))
                task.wait(1)
                cd = cd - 1
            end
        end
        M._setStatus("Gacha: off")
    end)
end

local function fruitPart(f)
    return f:FindFirstChild("Handle") or f:FindFirstChildWhichIsA("BasePart")
end

function M.groundFruits()
    local t = {}
    for _, c in ipairs(workspace:GetChildren()) do
        if c:IsA("Tool") and (c:GetAttribute("OriginalName") or c.Name:find("-")) and fruitPart(c) then
            t[#t + 1] = c
        end
    end
    return t
end

function M.setFruitESP(on)
    M._fruitEsp = on and true or false
    if not M._fruitEsp then
        for _, e in pairs(M._fruitEspMap) do
            pcall(function() e.hl:Destroy(); e.bb:Destroy() end)
        end
        M._fruitEspMap = {}
        return
    end
    if not M._core then return end
    M._core.spawn(function()
        while M._fruitEsp do
            local live, h = {}, hrp()
            for _, f in ipairs(M.groundFruits()) do
                local part = fruitPart(f)
                if part then
                    live[f] = true
                    local e = M._fruitEspMap[f]
                    if not e then
                        local hl = Instance.new("Highlight")
                        hl.FillColor = Color3.fromRGB(120, 220, 255)
                        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                        hl.Adornee = part
                        hl.Parent = part

                        local bb = Instance.new("BillboardGui")
                        bb.Size = UDim2.fromOffset(170, 22)
                        bb.StudsOffset = Vector3.new(0, 2.5, 0)
                        bb.AlwaysOnTop = true
                        bb.Adornee = part
                        bb.Parent = part

                        local lbl = Instance.new("TextLabel")
                        lbl.BackgroundTransparency = 1
                        lbl.Size = UDim2.fromScale(1, 1)
                        lbl.Font = Enum.Font.GothamBold
                        lbl.TextSize = 13
                        lbl.TextColor3 = Color3.fromRGB(120, 220, 255)
                        lbl.TextStrokeTransparency = 0.35
                        lbl.Parent = bb

                        e = { hl = hl, bb = bb, lbl = lbl, part = part }
                        M._fruitEspMap[f] = e
                    end
                    local d = h and math.floor((part.Position - h.Position).Magnitude) or 0
                    local realName = f:GetAttribute("OriginalName") or f.Name
                    e.lbl.Text = ("🍎 %s  [%dm]"):format(tostring(realName), d)
                end
            end
            for f, e in pairs(M._fruitEspMap) do
                if not live[f] then
                    pcall(function() e.hl:Destroy(); e.bb:Destroy() end)
                    M._fruitEspMap[f] = nil
                end
            end
            task.wait(0.5)
        end
    end)
end

function M.nearestGroundFruit(skip)
    local h = hrp()
    local best, bestPart, bestD
    for _, f in ipairs(M.groundFruits()) do
        local p = fruitPart(f)
        if p and not (skip and skip[f]) then
            local d = h and (p.Position - h.Position).Magnitude or 0
            if not bestD or d < bestD then best, bestPart, bestD = f, p, d end
        end
    end
    return best, bestPart
end

function M.collectNearestOnce()
    local tp = teleport()
    local f, part = M.nearestGroundFruit()
    if tp and part then
        moveToPos(tp, part.Position)
        if M._core then M._core.info("fruit collect", f.Name) end
        return true
    end
    return false
end

function M.setCollect(on)
    M._collect = on and true or false
    if not M._collect then
        stopMove(teleport())
        return
    end
    if not M._core then return end
    M._core.spawn(function()
        while M._collect do
            local farm = M._core.modules.farm
            if farm and (farm._farmOn or farm._nearestOn or farm._bossOn) then
                task.wait(0.5)
            elseif M.collectNearestOnce() then
                task.wait(0.5)
            else
                task.wait(0.8)
            end
        end
        stopMove(teleport())
    end)
end

function M.chests()
    local t = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and (d.Name:match("^Chest%d*$") or d.Name == "SilverChest") then
            local ok, piv = pcall(function() return d:GetPivot().Position end)
            if ok then t[#t + 1] = { model = d, pos = piv } end
        end
    end
    return t
end

function M.setChestFarm(on)
    M._chestOn, M._collected = on and true or false, {}
    if not M._chestOn then
        stopMove(teleport())
        return
    end
    if not M._core then return end
    M._core.spawn(function()
        while M._chestOn do
            local tp, h = teleport(), hrp()
            if not (tp and h) then
                task.wait(1)
            else
                local pending = {}
                for _, ch in ipairs(M.chests()) do
                    if not M._collected[ch.model] then pending[#pending + 1] = ch end
                end
                if #pending == 0 then
                    if M._ui then M._ui.notify("Không còn rương nào gần đây") end
                    M._collected = {}
                    task.wait(3)
                else
                    table.sort(pending, function(a, b) return (a.pos - h.Position).Magnitude < (b.pos - h.Position).Magnitude end)
                    local ch = pending[1]
                    local dist = (ch.pos - h.Position).Magnitude
                    moveToPos(tp, ch.pos + Vector3.new(0, 3, 0))
                    task.wait(math.clamp(dist / 100, 0.2, 8) + 0.3)
                    if not M._chestOn then break end
                    M._collected[ch.model] = true
                    if M._core then M._core.info("chest ->", ch.model.Name) end
                    task.wait(M.config.chestCooldown)
                end
            end
        end
        stopMove(teleport())
    end)
end

function M.setChestESP(on)
    M._chestEspOn = on and true or false
    if not M._chestEspOn then
        for _, hl in pairs(M._chestEsp) do pcall(function() hl:Destroy() end) end
        M._chestEsp = {}
        return
    end
    if not M._core then return end
    M._core.spawn(function()
        local first = true
        while M._chestEspOn do
            local list = M.chests()
            if first and M._ui then
                M._ui.notify("Tìm thấy " .. #list .. " rương trên bản đồ")
                first = false
            end
            for _, ch in ipairs(list) do
                if not M._chestEsp[ch.model] then
                    local hl = Instance.new("Highlight")
                    hl.FillColor = Color3.fromRGB(255, 210, 60)
                    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                    hl.Adornee = ch.model
                    hl.Parent = ch.model
                    M._chestEsp[ch.model] = hl
                end
            end
            task.wait(2)
        end
    end)
end

function M.stop()
    M._fruitEsp, M._collect, M._snipe, M._store, M._random, M._chestOn = false, false, false, false, false, false
    M.setFruitESP(false)
    M.setChestESP(false)
    stopMove(teleport())
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI

    local fp = UI.page("Fruit")
    if fp then
        UI.section(fp, "TRÁI ÁC QUỶ TRÊN BẢN ĐỒ")
        UI.toggle(fp, "Fruit ESP", "Đánh dấu trái ác quỷ rơi trên mặt đất", false, function(s) M.setFruitESP(s) end)
        UI.toggle(fp, "Grab Fruit", "Tự động bay đi nhặt trái ác quỷ gần nhất", false, function(s) M.setCollect(s) end)
        UI.toggle(fp, "Fruit Store", "Tự động cất trái ác quỷ đang cầm vào kho", false, function(s) M.setStore(s) end)

        UI.section(fp, "DEALER & GACHA")
        local names = M.fruitNames()
        if #names == 0 then names = { "(open dealer / retry)" } end
        M.selectedFruit = names[1]
        UI.dropdown(fp, "Fruit", "Chọn trái mục tiêu để tự động săn mua", names, function(sel) M.selectedFruit = sel end)
        UI.toggle(fp, "Fruit snipe", "Tự động mua trái đã chọn khi mở bán trong Stock", false, function(s) M.setSnipe(s) end)
        UI.toggle(fp, "Auto Random Fruit", "Tự động quay trái ngẫu nhiên (Zioles) khi hết hồi chiêu", false, function(s) M.setRandom(s) end)
        UI.button(fp, "Fruit stock", "Mở cửa hàng Blox Fruit Dealer (tự nhận diện Sea)", function() M.openDealer(false) end)
        UI.button(fp, "Mở Mirage Stock", "Mở cửa hàng Advanced Fruit Dealer (Đảo Bí Ẩn)", function() M.openDealer(true) end)
        UI.button(fp, "Awaken all abilities", "Mua toàn bộ kỹ năng thức tỉnh của trái đang dùng (tốn Fragments)", function() M.awakenAll() end)
        UI.button(fp, "Awaken menu", "Mở giao diện Awakening (cần hoàn thành Raid)", function() M.openAwakening() end)
        local gStat = UI.section(fp, "Gacha: off")
        local gLbl = gStat and gStat:FindFirstChildWhichIsA("TextLabel")
        function M._setStatus(t) if gLbl then gLbl.Text = t end end
    end

    local mp = UI.page("Farm")
    if mp then
        UI.section(mp, "CHESTS")
        UI.toggle(mp, "Chest ESP", "Đánh dấu toàn bộ rương trên bản đồ", false, function(s) M.setChestESP(s) end)
        UI.toggle(mp, "Auto collect chests", "Tự động bay nhặt rương từ gần đến xa", false, function(s) M.setChestFarm(s) end)
    end

    Core.register("fruits", M)
    return M
end

return M

end

__MODULES["events"] = function()
-- Events: Auto Raid (Auto Buy Chip, Boat Castle / CircleIsland Button, Island 1-5 Progression, Bring Mob) + Sea Events + Smart Server Hop & JobId Joiner
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")
local TPS = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    element = "Flame",
    bringMob = true,
    autoLoadFruit = false,
}
M._raidOn = false
M._inRaid = false
M._clearing = false
M._spamJobId = false
M._targetJobId = ""
M._lastButtonTick = 0
M._waitGoRaid = false
M._canBuyChip = true
M._bringAnchor = nil
M._bringTarget = nil
M._lastBringTick = 0

M.raidLoc = {
    Sea2 = { approach = Vector3.new(-6546.1, 310.5, -4767.7) },
    Sea3 = { approach = Vector3.new(-5500.0, 314.0, -2855.0) },
}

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

local function getSea()
    local tp = M._core and M._core.modules and M._core.modules.teleport
    if tp and tp.sea then
        return tp.sea()
    end
    local info = M._core and M._core.modules and M._core.modules.info
    return (info and info.sea) or "Sea2"
end

local function moveToCF(tp, cf)
    if not tp or not cf then return end
    if tp.flyTo then
        tp.flyTo(cf)
    elseif tp.go then
        tp.go(cf)
    elseif tp.to then
        tp.to(cf)
    end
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

-- =========================================================================
-- KIỂM TRA CHIP, TRÁI ÁC QUỶ & NÚT BẤM VÀO PHÒNG RAID
-- =========================================================================

local function isChip(t)
    return t:IsA("Tool") and (t.Name:find("Microchip") or tostring(t:GetAttribute("OriginalName") or ""):find("Microchip"))
end

local function hasMicrochip()
    for _, pool in ipairs({ LP.Character, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if isChip(t) then return t end
            end
        end
    end
    return nil
end

local function equipChip()
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local chip = hasMicrochip()
    if not (hum and chip) then return false end
    if chip.Parent == ch then return true end
    pcall(function() hum:EquipTool(chip) end)
    if chip.Parent ~= ch then pcall(function() chip.Parent = ch end) end
    return chip.Parent == ch
end

local function hasFruitInHandOrBag()
    for _, pool in ipairs({ LP.Character, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if t:IsA("Tool") and (t.Name:find("Fruit") or tostring(t:GetAttribute("OriginalName") or ""):find("Fruit")) then
                    return t
                end
            end
        end
    end
    return nil
end

local function loadCheapFruitFromInventory()
    local c = commF()
    if not c then return false end
    local ok, inv = pcall(function() return c:InvokeServer("getInventory") end)
    if not (ok and type(inv) == "table") then return false end

    local bestName, bestPrice = nil, math.huge
    for _, item in ipairs(inv) do
        if type(item) == "table" and item.Type == "Blox Fruit" and item.Name then
            local val = tonumber(item.Value) or 0
            -- Chỉ lấy trái rẻ (< 1.000.000 Beli) để tránh mất trái xịn
            if val > 0 and val < 1000000 and val < bestPrice then
                bestPrice = val
                bestName = item.Name
            end
        end
    end

    if bestName then
        pcall(function() c:InvokeServer("LoadFruit", bestName) end)
        task.wait(0.4)
        return hasFruitInHandOrBag() ~= nil
    end
    return false
end

local function getRaidButtonMain()
    local map = WS:FindFirstChild("Map")
    if not map then return nil end
    local sea = getSea()
    if sea == "Sea3" then
        local bc = map:FindFirstChild("Boat Castle")
        local rs2 = bc and bc:FindFirstChild("RaidSummon2")
        local btn = rs2 and rs2:FindFirstChild("Button")
        return btn and btn:FindFirstChild("Main")
    else
        local ci = map:FindFirstChild("CircleIsland")
        local rs2 = ci and ci:FindFirstChild("RaidSummon2")
        local btn = rs2 and rs2:FindFirstChild("Button")
        return btn and btn:FindFirstChild("Main")
    end
end

-- =========================================================================
-- NHẬN DIỆN TRẠNG THÁI TRONG RAID, ĐẢO 1-5 & GOM QUÁI RAID
-- =========================================================================

local function isRaidTimerVisible()
    local pg = LP:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local hud = main and main:FindFirstChild("TopHUDList")
    local timer = hud and hud:FindFirstChild("RaidTimer")
    return timer and timer.Visible or false
end

local function isInRaidArea()
    local wo = WS:FindFirstChild("_WorldOrigin")
    local locs = wo and wo:FindFirstChild("Locations")
    local h = hrp()
    if not (locs and h) then return false end
    for _, loc in ipairs(locs:GetChildren()) do
        if loc.Name:find("Island ") and (loc.Position - h.Position).Magnitude < 3000 then
            return true
        end
    end
    return false
end

local function getLastRaidIsland()
    local wo = WS:FindFirstChild("_WorldOrigin")
    local locs = wo and wo:FindFirstChild("Locations")
    local h = hrp()
    if not (locs and h) then return nil end

    local bestIdx, bestPart = 0, nil
    for _, loc in ipairs(locs:GetChildren()) do
        if loc.Name:find("Island ") and (loc.Position - h.Position).Magnitude < 3000 then
            local idx = tonumber((loc.Name:gsub("Island ", ""))) or 0
            if idx > bestIdx then
                bestIdx = idx
                bestPart = loc
            end
        end
    end
    return bestPart
end

local function isMobAlive(m)
    if not m or not m.Parent then return false end
    local hum = m:FindFirstChildOfClass("Humanoid")
    local root = m:FindFirstChild("HumanoidRootPart")
    return hum and root and hum.Health > 0
end

local function detectMobRaid()
    local enemies = WS:FindFirstChild("Enemies")
    local h = hrp()
    if not (enemies and h) then return nil end

    local bestMob, bestDist = nil, 450
    for _, mob in ipairs(enemies:GetChildren()) do
        if isMobAlive(mob) then
            local d = (mob.HumanoidRootPart.Position - h.Position).Magnitude
            if d <= bestDist then
                bestDist = d
                bestMob = mob
            end
        end
    end
    return bestMob
end

local function canNetworkOwn(part)
    if not part then return false end
    if isnetworkowner then
        local ok, res = pcall(isnetworkowner, part)
        if ok then return res end
    end
    return true
end

local function bringMobRaid(targetMob)
    if not M.config.bringMob or not isMobAlive(targetMob) then return end
    local h = hrp()
    if not h then return end

    if M._bringTarget ~= targetMob then
        M._bringTarget = targetMob
        M._bringAnchor = targetMob.HumanoidRootPart.CFrame
    end

    if tick() - M._lastBringTick < 0.12 then return end
    if not M._bringAnchor or (h.Position - targetMob.HumanoidRootPart.Position).Magnitude > 65 then return end
    if not canNetworkOwn(h) then return end

    local enemies = WS:FindFirstChild("Enemies")
    if not enemies then return end

    M._lastBringTick = tick()
    for _, mob in ipairs(enemies:GetChildren()) do
        if mob ~= targetMob and mob.Name == targetMob.Name and not mob:FindFirstChild("Ignored") and isMobAlive(mob) then
            local mRoot = mob.HumanoidRootPart
            if (mRoot.Position - M._bringAnchor.Position).Magnitude <= 220 and canNetworkOwn(mRoot) then
                mRoot.Size = Vector3.new(35, 35, 35)
                mRoot.Transparency = 1
                mRoot.CanCollide = false
                mRoot.CFrame = M._bringAnchor * CFrame.new(0, math.random(0, 2), math.random(0, 2))

                if not mob:FindFirstChild("ZebisAntiStuck") then
                    local tag = Instance.new("BoolValue")
                    tag.Name = "ZebisAntiStuck"
                    tag.Parent = mob
                    task.spawn(function()
                        local oldHp = mob.Humanoid.Health
                        task.wait(3.5)
                        if isMobAlive(mob) and mob.Humanoid.Health == oldHp and not mob:FindFirstChild("Ignored") then
                            mob.HumanoidRootPart.CFrame = mob.WorldPivot
                            local ig = Instance.new("IntValue")
                            ig.Name = "Ignored"
                            ig.Parent = mob
                        end
                    end)
                end
            end
        end
    end
end

-- =========================================================================
-- REMOTE & VÒNG LẶP AUTO RAID CHÍNH
-- =========================================================================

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
    pcall(function() c:InvokeServer("RaidsNpc", "Check") end)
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
        M._canBuyChip = true
        M._waitGoRaid = false
        local combat = M._core and M._core.modules.combat
        local tp = M._core and M._core.modules.teleport
        setCombatAura(combat, false)
        setClearing(false)
        stopMove(tp)
        M._status("Raid: idle")
        return
    end

    if not M._core then return end
    M._canBuyChip = true

    M._core.spawn(function()
        local tp = M._core.modules.teleport
        local combat = M._core.modules.combat

        while M._raidOn do
            local ok, err = pcall(function()
                local inRaid = isRaidTimerVisible() and isInRaidArea()
                M._inRaid = inRaid

                -- 1. ĐANG Ở TRONG PHÒNG RAID -> DỌN QUÁI & QUA ĐẢO 1 -> 5
                if inRaid then
                    M._waitGoRaid = true
                    M._canBuyChip = true

                    if not M._raidClearInit then
                        M._raidClearInit = true
                        if combat and combat.setupHitId then combat.setupHitId() end
                        setCombatAura(combat, true)
                    end

                    local mob = detectMobRaid()
                    if mob then
                        M._status("Raid: đang đánh " .. mob.Name)
                        if combat and combat.buso then combat.buso() end
                        bringMobRaid(mob)

                        local mobRoot = mob:FindFirstChild("HumanoidRootPart")
                        if mobRoot then
                            moveToCF(tp, mobRoot.CFrame * CFrame.new(0, 22, 0))
                        end

                        if combat and combat.attackOnce then
                            combat.attackOnce(mob)
                        end
                    else
                        -- Hết quái quanh đây -> Bay tới đảo tiếp theo (Island 1 -> Island 5)
                        local nextIsland = getLastRaidIsland()
                        if nextIsland then
                            M._status("Raid: di chuyển tới " .. nextIsland.Name)
                            if nextIsland.Name == "Island 2" and M.config.element == "Phoenix" then
                                moveToCF(tp, nextIsland.CFrame * CFrame.new(300, 60, 0))
                            else
                                moveToCF(tp, nextIsland.CFrame * CFrame.new(0, 60, 0))
                            end
                        else
                            M._status("Raid: đang chờ đảo/quái spawn...")
                        end
                    end
                    task.wait(0.12)
                    return
                end

                -- 2. CHƯA VÀO PHÒNG RAID
                M._raidClearInit = false
                setCombatAura(combat, false)

                if tick() - M._lastButtonTick < 5 then
                    M._status("Raid: đang chờ dịch chuyển vào phòng...")
                    task.wait(0.25)
                    return
                end

                local btnMain = getRaidButtonMain()
                if not btnMain then
                    local sea = getSea()
                    local approachPos = (M.raidLoc[sea] or M.raidLoc.Sea2).approach
                    M._status("Raid: đang bay tới khu vực Raid (" .. sea .. ")...")
                    moveToCF(tp, CFrame.new(approachPos))
                    task.wait(0.5)
                    return
                end

                -- 3. ĐÃ CÓ MICROCHIP -> BAY TỚI NÚT VÀ BẤM VÀO PHÒNG
                local chip = hasMicrochip()
                if chip then
                    if M._waitGoRaid then
                        M._status("Raid: chuẩn bị vào lượt mới (5s)...")
                        task.wait(5)
                        M._waitGoRaid = false
                    end

                    M._canBuyChip = false
                    equipChip()

                    local h = hrp()
                    if h and (btnMain.Position - h.Position).Magnitude > 25 then
                        M._status("Raid: đang bay tới nút khởi động...")
                        moveToCF(tp, btnMain.CFrame * CFrame.new(0, 5, 0))
                        task.wait(0.4)
                        return
                    end

                    stopMove(tp)
                    local cd = btnMain:FindFirstChildOfClass("ClickDetector")
                    if cd then
                        pcall(fireclick, cd)
                    end
                    M._lastButtonTick = tick()
                    M._status("Raid: đã bấm nút vào phòng!")
                    task.wait(0.8)
                    return
                end

                -- 4. CHƯA CÓ CHIP -> TỰ MUA CHIP (Lv >= 1100)
                if M._canBuyChip and LP.Data.Level.Value >= 1100 then
                    if M.config.autoLoadFruit and not hasFruitInHandOrBag() then
                        M._status("Raid: đang lấy trái rẻ từ kho để đổi chip...")
                        loadCheapFruitFromInventory()
                    end

                    M._status("Raid: đang mua chip " .. M.config.element .. "...")
                    M.buyChip()
                    task.wait(1.0)
                else
                    M._status("Raid: cần Lv.1100+ hoặc thiếu điều kiện mua chip")
                    task.wait(1.5)
                end
            end)

            if not ok and M._core then
                M._core.warn("AutoRaid error:", tostring(err))
                task.wait(0.5)
            end
        end

        stopMove(tp)
    end)

    if M._core then M._core.info("auto raid", "ON " .. M.config.element) end
end

-- =========================================================================
-- SEA EVENTS, SERVER HOP & JOBID JOINER
-- =========================================================================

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

local function firePromptsNear(pos, radius)
    local n = 0
    for _, d in ipairs(WS:GetDescendants()) do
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

function M.pullLevers()
    local h = hrp()
    if not h then return end
    local n = firePromptsNear(h.Position, 60)
    if M._ui then M._ui.notify("Đã kích hoạt " .. n .. " nút/cần gạt xung quanh!") end
end

function M.stop()
    M._raidOn = false
    M._raidClearInit = false
    M._spamJobId = false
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
                M._inRaid = false
                M._raidClearInit = false
                M._canBuyChip = true
                M._waitGoRaid = true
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
    UI.toggle(page, "Bring Mob Raid", "Tự gom quái Raid lại một điểm để đánh nhanh", true, function(s) M.config.bringMob = s end)
    UI.toggle(page, "Auto Load Fruit (Đổi Chip)", "Tự lấy trái rẻ (< 1M) từ kho khi chưa có trái để mua chip", false, function(s) M.config.autoLoadFruit = s end)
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

end

__MODULES["extras"] = function()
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

end

__MODULES["info"] = function()
-- Info & Status: Thông số người chơi + Nhận diện Sea + Bảng theo dõi trực tiếp Trạng thái Server (Moon, Mirage, Chalice, Elite, Cake Prince, Leviathan, Tyrant)
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local function detectSea()
    local pid = game.PlaceId
    if pid == 2753915549 or pid == 85211729168715 then
        return "Sea1", "Sea 1 (Old World)"
    elseif pid == 4442272183 or pid == 79091703265657 then
        return "Sea2", "Sea 2 (New World)"
    elseif pid == 7449423635 or pid == 100117331123089 then
        return "Sea3", "Sea 3 (Third Sea)"
    end

    -- Fallback dự phòng theo tên Map nếu PlaceId thay đổi
    local map = Workspace:FindFirstChild("Map")
    if map then
        if map:FindFirstChild("TikiOutpost") or map:FindFirstChild("Turtle") or map:FindFirstChild("PortTown") then
            return "Sea3", "Sea 3 (Third Sea)"
        elseif map:FindFirstChild("Dressrosa") or map:FindFirstChild("GreenZone") or map:FindFirstChild("Cafe") then
            return "Sea2", "Sea 2 (New World)"
        end
    end

    return "Sea1", "Sea 1 (Old World)"
end

local initSea, initSeaLabel = detectSea()

local M = {
    sea = initSea,
    seaLabel = initSeaLabel,
    World1 = (initSea == "Sea1"),
    World2 = (initSea == "Sea2"),
    World3 = (initSea == "Sea3"),
}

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

    -- Cập nhật và đồng bộ lại Sea cho toàn bộ Hub & UI
    local sea, seaLabel = detectSea()
    M.sea = sea
    M.seaLabel = seaLabel
    M.World1 = (sea == "Sea1")
    M.World2 = (sea == "Sea2")
    M.World3 = (sea == "Sea3")

    if UI and UI.setSea then
        UI.setSea(sea)
    end

    local infoPage = UI.page("Info")
    local statusPage = UI.page("Status")

    local stPlayer, stSea, stLevel, stBeli, stFrag, stRace, stFruit, stPlayersCount
    if infoPage then
        UI.section(infoPage, "SCRIPT")
        local v1 = UI.stat(infoPage, "Phiên bản")
        v1.Text = "Zebis Hub v2.6 (Việt Hóa)"
        local v2 = UI.stat(infoPage, "Phím ẩn/hiện menu")
        v2.Text = "RightShift / Nút tròn nổi"
        stSea = UI.stat(infoPage, "Vùng biển hiện tại")
        stSea.Text = seaLabel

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

end

-- === MAIN ENTRY ===
-- Entry point: wires Core + modules, builds the UI, restores the last saved config (excluding farm toggles).
local genv = (getgenv and getgenv()) or _G

if genv.BF then pcall(genv.BF.unload) end

local Core = genv.__BF_CORE or __REQ("core")
genv.BF = Core

Core.configure({ verbose = true })
Core.info("core loaded")

local UI = genv.__BF_UI or __REQ("ui")
Core.register("ui", UI)
UI.build(Core)

local TABS = {
    { "Info",         "Thông tin nhân vật và script" },
    { "Status",       "Trạng thái Server, Moon, Mirage & Boss" },
    { "Farm",         "Tự làm nhiệm vụ và cày cấp", "Sea1" },
    { "Farm 2",       "Tự làm nhiệm vụ và cày cấp", "Sea2" },
    { "Farm 3",       "Tự làm nhiệm vụ và cày cấp", "Sea3" },
    { "PVP",          "Chiến đấu và người chơi" },
    { "Teleport",     "Đảo và điểm dịch chuyển" },
    { "Sea",          "Di chuyển giữa các biển", "Sea1,Sea2" },
    { "Fruit",        "Tìm và quản lý trái ác quỷ" },
    { "Shop",         "Mua vật phẩm Biển 1", "Sea1" },
    { "Shop 2",       "Mua vật phẩm Biển 2", "Sea2" },
    { "Shop 3",       "Mua vật phẩm Biển 3", "Sea3" },
    { "Raids/Events", "Raid, sự kiện biển và Leviathan", "Sea2,Sea3" },
    { "Extras",       "Tộc V4 và boss đặc biệt", "Sea3" },
    { "ESP",          "Định vị Người chơi, Boss, Trái & Rương" },
    { "Tối Ưu FPS",   "Giảm lag & Màn hình đen treo máy" },
    { "Player",       "Hiển thị và di chuyển" },
    { "Config",       "Lưu và khôi phục cài đặt" },
    { "Logs",         "Lịch sử hoạt động" },
}
for _, t in ipairs(TABS) do UI.addTab(t[1], t[2], t[3]) end

-- Khởi tạo Info đầu tiên để nhận diện Sea (info.sea) & đồng bộ UI trước khi load Farm/Events/Fruits
local Info = genv.__BF_INFO or __REQ("info")
Info.init(Core, UI)

local Teleport = genv.__BF_TELEPORT or __REQ("teleport")
Core.register("teleport", Teleport)
if Teleport.build then
    Teleport.build(Core, UI, UI.page("Teleport"), UI.page("Sea"))
elseif Teleport.init then
    Teleport.init(Core, UI)
end

local Combat = genv.__BF_COMBAT or __REQ("combat")
Combat.init(Core, UI)
local Farm = genv.__BF_FARM or __REQ("farm")
Farm.init(Core, UI)
local Player = genv.__BF_PLAYER or __REQ("player")
Player.init(Core, UI)
local ESP = genv.__BF_ESP or __REQ("esp")
if ESP and ESP.init then ESP.init(Core, UI) end
local FPS = genv.__BF_FPS or __REQ("fps")
if FPS and FPS.init then FPS.init(Core, UI) end
local Fruits = genv.__BF_FRUITS or __REQ("fruits")
Fruits.init(Core, UI)
local Shop = genv.__BF_SHOP or __REQ("shop")
Shop.init(Core, UI)
local Events = genv.__BF_EVENTS or __REQ("events")
Events.init(Core, UI)
local Extras = genv.__BF_EXTRAS or __REQ("extras")
Extras.init(Core, UI)

-- Hàm ép tắt toàn bộ chế độ tự động đánh/farm sau khi khôi phục config
local function forceStopAllFarms()
    if Farm and Farm.stop then pcall(Farm.stop) end
    if Combat and Combat.stop then pcall(Combat.stop) end
    if Teleport and Teleport.stop then pcall(Teleport.stop) end
    if Fruits and Fruits.stop then pcall(Fruits.stop) end
    if Events and Events.stop then pcall(Events.stop) end
    if Extras and Extras.stop then pcall(Extras.stop) end
    if Player and Player.stop then pcall(Player.stop) end
    if FPS and FPS.stop then pcall(FPS.stop) end

    -- Đặt lại các toggle farm/auto trên giao diện về false để đồng bộ hiển thị
    local farmKeys = {
        "Auto level farm", "Farm Nearest", "Auto Next Island",
        "Auto attack (mobs)", "Auto attack (players)", "Auto attack players",
        "Attack players while farming", "Kill aura", "Aimbot",
        "Silent Aim (Skills & Gun)", "Auto Shoot Gun",
        "Follow nearest", "1v1 (attack target)", "Spectate nearest", "Auto Bounty",
        "Farm Boss", "Auto Saber", "Material Farm",
        "Auto add points", "Auto collect berries",
        "Auto Second Sea", "Auto Third Sea",
        "Grab Fruit", "Fruit Store", "Fruit snipe", "Auto Random Fruit",
        "Auto collect chests", "Auto Collect", "Auto Store Fruit",
        "Auto Buy", "Auto Buy Legendary Sword", "Auto Rengoku",
        "Auto Raid", "Spam Join JobId", "Auto Awakening",
        "Auto Buy Microchip", "Auto Random Bone",
        "Auto Trial", "Auto Race V4", "Auto Cake Prince", "Auto Rip Indra",
        "Màn hình đen treo máy (Black Screen)",
    }
    if UI._controls then
        for _, k in ipairs(farmKeys) do
            local ctrl = UI._controls[k]
            if ctrl and ctrl.Set then
                pcall(function() ctrl.Set(false, true) end)
            end
        end
    end
end

do
    local page = UI.page("Config")
    local nameBox = UI.textbox(page, "Tên cấu hình...")
    UI.button(page, "Lưu cấu hình", "Save current settings under this name", function()
        local n = (nameBox.Text ~= "" and nameBox.Text) or "default"
        UI.notify(Core.saveNamedConfig(n) and ("Saved: " .. n) or "Save failed (executor?)")
    end)
    UI.section(page, "TẢI CẤU HÌNH ĐÃ LƯU")
    local saved = Core.listConfigs()
    if #saved == 0 then saved = { "(type name above)" } end
    local dd = UI.dropdown(page, "Đã lưu", "Cấu hình có sẵn khi khởi chạy", saved, function(_) end)
    UI.button(page, "Tải cấu hình", "Load the name in the box, else the dropdown", function()
        local n = (nameBox.Text ~= "" and nameBox.Text) or dd.Get()
        local ok = Core.loadNamedConfig(n)
        if ok then forceStopAllFarms() end
        UI.notify(ok and ("Loaded: " .. n) or "Not found: " .. tostring(n))
    end)
    UI.button(page, "Dừng toàn bộ chức năng", "Tắt ngay lập tức mọi vòng lặp đang chạy", function()
        forceStopAllFarms()
        UI.notify("Đã tắt toàn bộ chức năng tự động!")
    end)
    UI.section(page, "Cấu hình gần nhất tự tải khi mở script")
end

do
    local page = UI.page("Logs")
    local out
    UI.button(page, "Làm mới", "Tải lại nhật ký hoạt động", function() out.Text = Core.dumpLogs() end)
    UI.button(page, "Xóa nhật ký", "Xóa toàn bộ nhật ký", function() Core.logs = {}; out.Text = "" end)
    out = UI.output(page)
    out.Text = Core.dumpLogs()
end

-- Khôi phục cấu hình cũ nhưng luôn tắt các nút Auto Farm để không tự chạy
if Core.loadLastConfig() then
    forceStopAllFarms()
    Core.info("last config restored (farm toggles kept OFF)")
else
    forceStopAllFarms()
end

-- Tự động lưu cấu hình định kỳ mỗi khi có thay đổi
Core.spawn(function()
    local lastHash = ""
    while Core.alive do
        task.wait(2)
        if Core.saveLastConfig and UI._controls then
            local parts = {}
            for k, ctrl in pairs(UI._controls) do
                if ctrl.Get then
                    parts[#parts + 1] = tostring(k) .. "=" .. tostring(ctrl.Get())
                end
            end
            table.sort(parts)
            local h = table.concat(parts, "|")
            if h ~= lastHash then
                lastHash = h
                pcall(Core.saveLastConfig)
            end
        end
    end
end)

Core.info("all modules loaded")
return Core
