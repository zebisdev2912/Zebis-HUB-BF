-- UI: Giao diện thu gọn (495x325), chữ rõ nét, ô nhập số trực tiếp thay cho thanh kéo, Việt hóa tên chức năng
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local UI = {}
UI.tabs = {}
UI._current = nil
UI._controls = {}
UI._toggles = {}
UI._searchQ = ""
UI._currentSea = "Sea1"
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

    local gui = new("ScreenGui", {
        Name = "ZebisHUB",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    }, host)
    UI.gui, UI._core = gui, Core
    Core.onCleanup(function() if gui then gui:Destroy() end end)

    local logoAsset = resolveLogoAsset()
    -- Thu nhỏ kích thước tổng thể cho gọn màn hình nhưng giữ padding & font dễ đọc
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

    -- Nút dừng khẩn cấp toàn bộ chức năng ngay trên thanh tiêu đề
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

    -- Kéo thả cửa sổ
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

    -- Nút tròn thu gọn nổi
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
    local btn = new("TextButton", {
        Name = name,
        Text = "",
        AutoButtonColor = false,
        BackgroundColor3 = Color3.fromRGB(25, 28, 37),
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 27),
        Visible = seaMatches(sea, UI._currentSea),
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
    if not UI._current then UI.select(name) end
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
    if sea and sea ~= UI._currentSea then
        UI._currentSea = sea
        UI.refreshTabs()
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

-- Ô nhập số trực tiếp (thay thế hoàn toàn thanh kéo slider để nhập chuẩn xác như FPS, Speed, Tầm đánh...)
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

-- Giữ alias UI.slider trỏ thẳng sang UI.numberInput để tương thích toàn bộ các module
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
