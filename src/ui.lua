-- UI: Dark/Red "Blox Fruits Script" window, tabs, toggles/sliders/dropdowns, config registry.
-- Tabs/sections carry a sea tag so Sea-2/Sea-3-only features stay hidden in other seas.
local UIS = game:GetService("UserInputService")

local UI = {}
UI.tabs = {}
UI._current = nil
UI._controls = {}
UI._searchQ = ""
UI._currentSea = "Sea1"
UI._seaHooks = {}

local function register(page, title, api)
    if page and title and api and api.Get and api.Set then
        UI._controls[page.Name .. "/" .. title] = { get = api.Get, set = api.Set }
    end
end

-- tag can list several seas ("Sea2,Sea3"); no tag = shown in every sea.
local function seaMatches(tag, sea)
    if not tag then return true end
    return tag == sea or (tag:find(sea, 1, true) ~= nil)
end

local C = {
    bg     = Color3.fromRGB(34, 34, 37),
    side   = Color3.fromRGB(42, 42, 46),
    panel  = Color3.fromRGB(52, 52, 57),
    line   = Color3.fromRGB(80, 80, 86),
    accent = Color3.fromRGB(214, 48, 60),
    text   = Color3.fromRGB(238, 238, 240),
    dim    = Color3.fromRGB(160, 160, 166),
}
local TOGGLE_KEY = Enum.KeyCode.RightShift

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, o) end

local TweenService = game:GetService("TweenService")
local function tween(obj, props, duration)
    local ok, tw = pcall(function()
        local t = TweenService:Create(obj, TweenInfo.new(duration or 0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props)
        t:Play(); return t
    end)
    return ok and tw or nil
end

local VI = {
    ["Info"]="Tổng quan", ["Farm"]="Cày cấp", ["Farm 2"]="Cày cấp 2", ["Farm 3"]="Cày cấp 3",
    ["PVP"]="Chiến đấu", ["Teleport"]="Dịch chuyển", ["Sea"]="Di chuyển biển", ["Fruit"]="Trái ác quỷ",
    ["Shop"]="Cửa hàng", ["Shop 2"]="Cửa hàng 2", ["Shop 3"]="Cửa hàng 3", ["Raids/Events"]="Raid & Sự kiện",
    ["Extras"]="Tiện ích nâng cao", ["Player"]="Nhân vật", ["Config"]="Cấu hình", ["Logs"]="Nhật ký",
    ["Search..."]="Tìm chức năng...", ["SCRIPT"]="THÔNG TIN SCRIPT", ["PLAYER"]="NGƯỜI CHƠI", ["LOADOUT"]="TRANG BỊ",
    ["MOBILITY"]="DI CHUYỂN", ["HAKI"]="HẢI QUÂN / HAKI", ["UTILITY"]="TIỆN ÍCH", ["AUTO RAID"]="TỰ ĐỘNG RAID",
    ["SEA EVENTS"]="SỰ KIỆN BIỂN", ["ELITE HUNTER"]="THỢ SĂN TINH ANH", ["LEVIATHAN"]="LEVIATHAN",
    ["RACE V4"]="TỘC V4", ["SPECIAL BOSSES"]="BOSS ĐẶC BIỆT", ["Save config"]="Lưu cấu hình",
    ["Load config"]="Tải cấu hình", ["Refresh"]="Làm mới", ["Clear"]="Xóa nhật ký",
    ["Player ESP"]="Hiển thị người chơi", ["NoClip"]="Đi xuyên vật thể", ["Walk on Water"]="Đi trên mặt nước",
    ["Speed boost"]="Tăng tốc chạy", ["Walk speed"]="Tốc độ chạy", ["Super jump"]="Nhảy cao",
    ["Jump power"]="Lực nhảy", ["Auto Ken"]="Tự bật Haki Quan Sát", ["Auto Buso"]="Tự bật Haki Vũ Trang",
    ["Anti-AFK"]="Chống tự động thoát", ["Auto Raid"]="Tự động Raid", ["Raid element"]="Nguyên tố Raid",
    ["Auto attack players"]="Tự động tấn công người chơi", ["Player range"]="Phạm vi phát hiện người chơi", ["Fast attack"]="Tấn công nhanh", ["Attack players while farming"]="Tấn công người chơi khi cày cấp", ["KILL AURA"]="TỰ ĐỘNG TẤN CÔNG", ["Kill aura"]="Hào quang tấn công", ["Aura range"]="Phạm vi hào quang", ["Line of sight"]="Chỉ đánh mục tiêu trong tầm nhìn", ["AIMBOT"]="THEO DÕI MỤC TIÊU", ["Aimbot"]="Theo dõi mục tiêu", ["Smoothness"]="Độ mượt", ["AUTO SKILLS"]="TỰ ĐỘNG DÙNG KỸ NĂNG", ["Auto skills"]="Tự dùng kỹ năng", ["Skill interval (ms)"]="Thời gian giữa kỹ năng (ms)", ["PLAYERS"]="NGƯỜI CHƠI", ["Follow nearest"]="Theo người chơi gần nhất", ["Spectate nearest"]="Quan sát người chơi gần nhất", ["AUTO BOUNTY V4"]="TỰ ĐỘNG SĂN BOUNTY", ["Auto Bounty"]="Tự động săn Bounty", ["Target team"]="Phe mục tiêu", ["Farm method"]="Cách chọn mục tiêu", ["Don't attack friends"]="Không tấn công bạn bè", ["Don't attack Cup holders"]="Bỏ qua người đang cầm Cup", ["No stun"]="Chống choáng", ["Chat after kill"]="Nhắn tin sau khi hạ mục tiêu", ["Kill message (default: gg)"]="Tin nhắn sau trận (mặc định: gg)", ["Safe zone HP %"]="Máu tối thiểu để rút lui (%)", ["Max time on target (s)"]="Thời gian tối đa bám mục tiêu (giây)",
    ["Notify current position"]="Thông báo tọa độ hiện tại", ["Set Spawn Here"]="Đặt điểm hồi sinh tại đây", ["WAYPOINTS"]="ĐIỂM ĐÁNH DẤU", ["New waypoint name..."]="Tên điểm đánh dấu mới...", ["Save current position"]="Lưu vị trí hiện tại", ["SECOND SEA"]="BIỂN THỨ HAI", ["THIRD SEA"]="BIỂN THỨ BA", ["Go to Experienced Captain"]="Đến thuyền trưởng Experienced Captain",
    ["Auto level farm"]="Tự động làm nhiệm vụ cày cấp", ["Farm Nearest"]="Cày quái gần nhất", ["Auto Next Island"]="Tự chuyển đảo theo cấp", ["Quest"]="Nhiệm vụ", ["Height offset"]="Độ cao khi đứng trên quái", ["Bring mob"]="Gom quái về một chỗ", ["Auto attack (mobs)"]="Tự tấn công quái", ["Attack range"]="Phạm vi tấn công", ["Auto equip"]="Tự chọn trang bị", ["Auto equip on"]="Bật tự trang bị", ["BOSS"]="TRÙM", ["Boss"]="Chọn Boss", ["Farm Boss"]="Tự săn Boss", ["Auto Saber"]="Tự làm nhiệm vụ Saber", ["MATERIALS"]="NGUYÊN LIỆU", ["Material"]="Nguyên liệu", ["Material Farm"]="Tự cày nguyên liệu", ["STATS"]="CHỈ SỐ", ["Stat"]="Chỉ số cần cộng", ["Amount"]="Số điểm mỗi lần", ["Auto add points"]="Tự cộng điểm",
    ["Fruit ESP"]="Hiển thị trái trên bản đồ", ["Grab Fruit"]="Nhặt trái gần nhất", ["Fruit Store"]="Tự cất trái vào kho", ["DEALER"]="NGƯỜI BÁN TRÁI", ["Fruit snipe"]="Tự mua trái đã chọn", ["Auto Random Fruit"]="Tự quay trái ngẫu nhiên", ["Fruit stock"]="Xem trái đang bán", ["Awaken all abilities"]="Thức tỉnh toàn bộ kỹ năng", ["Awaken menu"]="Mở menu thức tỉnh", ["CHESTS"]="RƯƠNG", ["Chest ESP"]="Hiển thị rương", ["Auto collect chests"]="Tự nhặt rương",
    ["SWORDS"]="KIẾM", ["GUNS"]="SÚNG TRONG GAME", ["FIGHTING STYLES"]="PHONG CÁCH CHIẾN ĐẤU", ["HAKI & MOVEMENT"]="HAKI VÀ DI CHUYỂN", ["ACCESSORIES"]="PHỤ KIỆN", ["LEGENDARY SWORD (random dealer)"]="KIẾM HUYỀN THOẠI (NGƯỜI BÁN NGẪU NHIÊN)", ["Legendary target"]="Kiếm cần mua", ["Buy now (if present)"]="Mua ngay nếu đang bán", ["Auto Buy Legendary Sword"]="Tự mua kiếm huyền thoại", ["SPECIAL SWORDS"]="KIẾM ĐẶC BIỆT", ["Auto Rengoku"]="Tự tìm Rengoku",
    ["Raid element"]="Nguyên tố Raid", ["Check raid status"]="Kiểm tra trạng thái Raid", ["Raid: idle"]="Raid: đang chờ", ["SEA EVENTS"]="SỰ KIỆN BIỂN", ["Pull nearby levers / prompts"]="Tương tác vật thể ở gần", ["Claim Elite Hunter"]="Nhận nhiệm vụ Elite Hunter", ["Elite progress"]="Tiến độ Elite Hunter", ["Open Leviathan gate"]="Mở cổng Leviathan", ["Check V4 progress"]="Kiểm tra tiến độ V4", ["V4 trial teleport"]="Đến khu thử thách V4", ["Upgrade / Awaken race"]="Nâng cấp / thức tỉnh tộc", ["Reroll race"]="Đổi tộc", ["SPECIAL BOSSES"]="BOSS ĐẶC BIỆT", ["Spawn Cake Prince"]="Triệu hồi Cake Prince", ["Auto Cake Prince"]="Tự săn Cake Prince", ["Talk to Indra"]="Tương tác với Indra", ["Auto Rip Indra"]="Tự săn Rip Indra",
    ["SCRIPT"]="THÔNG TIN SCRIPT", ["Sea"]="Biển", ["Version"]="Phiên bản", ["Executor"]="Trình chạy", ["Uptime"]="Thời gian hoạt động", ["Level"]="Cấp độ", ["Beli"]="Beli", ["Fragments"]="Mảnh", ["Race"]="Tộc", ["Fruit"]="Trái", ["Sword"]="Kiếm", ["Gun"]="Súng", ["Melee"]="Cận chiến",
    ["Check raid status"]="Kiểm tra trạng thái Raid", ["Teleport to event"]="Dịch chuyển đến sự kiện",
    ["Pull nearby levers / prompts"]="Kích hoạt tương tác gần", ["Server hop"]="Đổi máy chủ",
    ["Claim Elite Hunter"]="Nhận nhiệm vụ Elite Hunter", ["Elite progress"]="Tiến độ Elite Hunter",
    ["Open Leviathan gate"]="Mở cổng Leviathan", ["Check V4 progress"]="Kiểm tra tiến độ V4",
    ["V4 trial teleport"]="Dịch chuyển đến thử thách V4", ["Upgrade / Awaken race"]="Nâng cấp / Thức tỉnh tộc",
    ["Reroll race"]="Đổi tộc", ["Spawn Cake Prince"]="Triệu hồi Cake Prince",
    ["Auto Cake Prince"]="Tự săn Cake Prince", ["Talk to Indra"]="Tương tác với Indra",
    ["Auto Rip Indra"]="Tự săn Rip Indra", ["Check your player and script information"]="Xem thông tin nhân vật và script",
    ["Player and script info"]="Thông tin nhân vật và script", ["Level farm and quests"]="Tự làm nhiệm vụ và cày cấp",
    ["Combat, aura, aimbot, players"]="Chiến đấu và người chơi", ["Move, islands and waypoints"]="Đảo và điểm dịch chuyển",
    ["Sea travel and transitions"]="Di chuyển giữa các biển", ["Fruit ESP, collect and dealer"]="Tìm và quản lý trái ác quỷ",
    ["Buy Sea 1 items"]="Mua vật phẩm Biển 1", ["Buy Sea 2 items"]="Mua vật phẩm Biển 2",
    ["Buy Sea 3 items"]="Mua vật phẩm Biển 3", ["Raids, sea events, leviathan"]="Raid, sự kiện biển và Leviathan",
    ["Race V4, awakening, special bosses"]="Tộc V4 và boss đặc biệt", ["Player ESP and mobility"]="Hiển thị và di chuyển",
    ["Save and restore settings"]="Lưu và khôi phục cài đặt", ["Actions and proofs"]="Lịch sử hoạt động",
}
local function tr(v)
    if type(v) ~= "string" then return v end
    return VI[v] or v
end

function UI.build(Core)
    local host = (gethui and gethui()) or game:GetService("CoreGui")
    local gui = new("ScreenGui", {Name="ZebisHUB", ResetOnSpawn=false, IgnoreGuiInset=true, ZIndexBehavior=Enum.ZIndexBehavior.Sibling}, host)
    UI.gui, UI._core = gui, Core
    Core.onCleanup(function() gui:Destroy() end)

    local root = new("Frame", {Name="Root", Size=UDim2.fromOffset(690, 456), Position=UDim2.fromScale(0.5,0.5), AnchorPoint=Vector2.new(0.5,0.5), BackgroundColor3=Color3.fromRGB(15,17,23), BorderSizePixel=0, ClipsDescendants=true}, gui)
    corner(root, 14)
    local stroke = new("UIStroke", {Color=Color3.fromRGB(120,35,48), Thickness=1.2, Transparency=0.15}, root)
    local grad = new("UIGradient", {Color=ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(22,24,33)),ColorSequenceKeypoint.new(1,Color3.fromRGB(12,14,19))}), Rotation=25}, root)
    local header = new("Frame", {Name="Header", Size=UDim2.new(1,0,0,62), BackgroundColor3=Color3.fromRGB(21,23,31), BorderSizePixel=0}, root)
    new("Frame", {BackgroundColor3=C.accent, BorderSizePixel=0, Size=UDim2.new(1,0,0,2), Position=UDim2.new(0,0,1,-2)}, header)
    local mark = new("Frame", {BackgroundColor3=C.accent, Size=UDim2.fromOffset(38,38), Position=UDim2.fromOffset(15,12), BorderSizePixel=0}, header); corner(mark,11)
    new("UIGradient", {Color=ColorSequence.new(Color3.fromRGB(255,91,105),Color3.fromRGB(132,20,39)), Rotation=45}, mark)
    new("TextLabel", {Text="Z", Font=Enum.Font.GothamBlack, TextSize=25, TextColor3=Color3.new(1,1,1), BackgroundTransparency=1, Size=UDim2.fromScale(1,1)}, mark)
    new("TextLabel", {Text="ZEBIS HUB", Font=Enum.Font.GothamBlack, TextSize=18, TextColor3=Color3.fromRGB(248,248,250), TextXAlignment=Enum.TextXAlignment.Left, BackgroundTransparency=1, Size=UDim2.new(0,260,0,23), Position=UDim2.fromOffset(63,10)}, header)
    new("TextLabel", {Text="BLOX FRUITS  •  CONTROL CENTER", Font=Enum.Font.GothamMedium, TextSize=9, TextColor3=Color3.fromRGB(145,149,162), TextXAlignment=Enum.TextXAlignment.Left, BackgroundTransparency=1, Size=UDim2.new(0,280,0,15), Position=UDim2.fromOffset(64,34)}, header)
    local status = new("TextLabel", {Text="●  ĐANG HOẠT ĐỘNG", Font=Enum.Font.GothamBold, TextSize=10, TextColor3=Color3.fromRGB(113,214,154), TextXAlignment=Enum.TextXAlignment.Right, BackgroundTransparency=1, Size=UDim2.fromOffset(150,20), Position=UDim2.new(1,-190,0,21)}, header)
    local closeBtn = new("TextButton", {Text="×", Font=Enum.Font.GothamBold, TextSize=23, TextColor3=Color3.fromRGB(255,145,150), BackgroundColor3=Color3.fromRGB(48,25,32), BorderSizePixel=0, Size=UDim2.fromOffset(30,30), Position=UDim2.new(1,-43,0,16), AutoButtonColor=false}, header); corner(closeBtn,9)

    local side = new("Frame", {Name="Side", Size=UDim2.new(0,174,1,-62), Position=UDim2.fromOffset(0,62), BackgroundColor3=Color3.fromRGB(18,20,27), BorderSizePixel=0}, root)
    local searchWrap = new("Frame", {BackgroundColor3=Color3.fromRGB(30,33,43), BorderSizePixel=0, Size=UDim2.new(1,-20,0,34), Position=UDim2.fromOffset(10,12)}, side); corner(searchWrap,8)
    new("TextLabel", {Text="⌕", Font=Enum.Font.GothamBold, TextSize=19, TextColor3=C.dim, BackgroundTransparency=1, Size=UDim2.fromOffset(24,30), Position=UDim2.fromOffset(5,1)}, searchWrap)
    local search = new("TextBox", {PlaceholderText="Tìm chức năng...", Text="", ClearTextOnFocus=false, Font=Enum.Font.Gotham, TextSize=11, TextColor3=C.text, PlaceholderColor3=C.dim, BackgroundTransparency=1, TextXAlignment=Enum.TextXAlignment.Left, Size=UDim2.new(1,-34,1,0), Position=UDim2.fromOffset(30,0)}, searchWrap)
    local tabList = new("ScrollingFrame", {BackgroundTransparency=1, BorderSizePixel=0, ScrollBarThickness=2, ScrollBarImageColor3=C.accent, Size=UDim2.new(1,0,1,-60), Position=UDim2.fromOffset(0,56), CanvasSize=UDim2.new(), AutomaticCanvasSize=Enum.AutomaticSize.Y}, side)
    new("UIListLayout", {Padding=UDim.new(0,5), SortOrder=Enum.SortOrder.LayoutOrder}, tabList)
    new("UIPadding", {PaddingLeft=UDim.new(0,9), PaddingRight=UDim.new(0,9), PaddingTop=UDim.new(0,4), PaddingBottom=UDim.new(0,8)}, tabList)
    UI._tabList = tabList

    local content = new("Frame", {Name="Content", Size=UDim2.new(1,-174,1,-62), Position=UDim2.fromOffset(174,62), BackgroundTransparency=1}, root)
    UI._pages = content
    search:GetPropertyChangedSignal("Text"):Connect(function() UI._searchQ=search.Text:lower(); UI.refreshTabs() end)

    local dragging, ds, sp
    Core.track(header.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then dragging,ds,sp=true,i.Position,root.Position end end))
    Core.track(UIS.InputChanged:Connect(function(i) if dragging and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then local d=i.Position-ds; root.Position=UDim2.new(sp.X.Scale,sp.X.Offset+d.X,sp.Y.Scale,sp.Y.Offset+d.Y) end end))
    Core.track(UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then dragging=false end end))

    -- Floating Zebis logo replaces the old collapsed horizontal bar.
    local orb = new("TextButton", {Name="ZebisToggle", Text="Z", Font=Enum.Font.GothamBlack, TextSize=24, TextColor3=Color3.new(1,1,1), BackgroundColor3=C.accent, BorderSizePixel=0, Size=UDim2.fromOffset(52,52), Position=UDim2.new(1,-74,0.5,-26), Visible=false, AutoButtonColor=false, ZIndex=30}, gui)
    corner(orb,18); new("UIStroke", {Color=Color3.fromRGB(255,130,140), Thickness=1.4, Transparency=0.15}, orb)
    new("UIGradient", {Color=ColorSequence.new(Color3.fromRGB(255,82,99),Color3.fromRGB(115,15,34)), Rotation=45}, orb)
    local minimized=false
    local function setVisible(v)
        minimized=not v
        if v then
            orb.Visible=false; root.Visible=true; root.Size=UDim2.fromOffset(660,430); root.BackgroundTransparency=0.15
            tween(root,{Size=UDim2.fromOffset(690,456),BackgroundTransparency=0},0.22)
        else
            root.Visible=false; orb.Visible=true; orb.Size=UDim2.fromOffset(8,8)
            tween(orb,{Size=UDim2.fromOffset(52,52)},0.2)
        end
    end
    orb.MouseButton1Click:Connect(function() setVisible(true) end)
    closeBtn.MouseButton1Click:Connect(function() Core.unload() end)
    Core.track(UIS.InputBegan:Connect(function(i,gpe) if not gpe and i.KeyCode==TOGGLE_KEY then if minimized then setVisible(true) else setVisible(false) end end end))
    local odrag, ods, osp
    orb.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then odrag,ods,osp=true,i.Position,orb.Position end end)
    Core.track(UIS.InputChanged:Connect(function(i) if odrag and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then local d=i.Position-ods; orb.Position=UDim2.new(osp.X.Scale,osp.X.Offset+d.X,osp.Y.Scale,osp.Y.Offset+d.Y) end end))
    Core.track(UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then odrag=false end end))
    UI._setVisible=setVisible
    tween(root,{Size=UDim2.fromOffset(690,456)},0.25)
    Core.info("Zebis HUB UI built — toggle:",TOGGLE_KEY.Name)
    return UI
end

function UI.addTab(name, desc, sea)
    local btn = new("TextButton", {
        Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(25,28,37),
        BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 38),
        Visible = seaMatches(sea, UI._currentSea),
    }, UI._tabList)
    corner(btn, 8)
    new("Frame", {Name="ActiveMark", BackgroundColor3=C.accent, BorderSizePixel=0, Size=UDim2.new(0,3,1,-12), Position=UDim2.fromOffset(0,6), Visible=false}, btn); corner(btn:FindFirstChild("ActiveMark"), 2)
    new("TextLabel", {
        Name = "Name", Text = tr(name), Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(12, 0),
    }, btn)

    local page = new("ScrollingFrame", {
        Name = name, Visible = false, BackgroundTransparency = 1, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 1, 0), CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4,
    }, UI._pages)
    new("UIListLayout", { Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder }, page)
    new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, page)

    btn.MouseButton1Click:Connect(function() UI.select(name) end)
    UI.tabs[name] = { button = btn, page = page, sea = sea }
    if not UI._current then UI.select(name) end
    return page
end

function UI.page(name) local t = UI.tabs[name]; return t and t.page end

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
        t.button.BackgroundColor3 = on and Color3.fromRGB(48,29,38) or Color3.fromRGB(25,28,37)
        t.button:FindFirstChild("Name").TextColor3 = on and Color3.fromRGB(255,128,140) or C.text
        local mark=t.button:FindFirstChild("ActiveMark"); if mark then mark.Visible=on end
        if on then tween(t.button,{BackgroundColor3=Color3.fromRGB(48,29,38)},0.15) end
    end
    UI._current = name
end

local function rowBase(page, h, title, desc)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, h or 50) }, page)
    new("TextLabel", {
        Name = "Title", Text = tr(title or ""), Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(1, -150, 0, 18), Position = UDim2.fromOffset(2, desc and 8 or 16),
    }, f)
    if desc then
        new("TextLabel", {
            Name = "Desc", Text = tr(desc), Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = C.dim,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1, TextTruncate = Enum.TextTruncate.AtEnd,
            Size = UDim2.new(1, -150, 0, 15), Position = UDim2.fromOffset(2, 27),
        }, f)
    end
    new("Frame", { BackgroundColor3 = C.line, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1) }, f)
    return f
end

function UI.section(page, title)
    local f = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 28) }, page)
    new("TextLabel", {
        Text = tr(title), Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Bottom,
        BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, -4),
    }, f)
    return f
end

function UI.button(page, title, desc, cb)
    local f = rowBase(page, 50, title, desc)
    new("TextLabel", {
        Text = "›", Font = Enum.Font.GothamBold, TextSize = 22, TextColor3 = C.dim,
        BackgroundTransparency = 1, Size = UDim2.fromOffset(24, 50), Position = UDim2.new(1, -26, 0, 0),
    }, f)
    local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 0), ZIndex = 3 }, f)
    hit.MouseButton1Click:Connect(function() if cb then cb() end end)
    return hit
end

function UI.toggle(page, title, desc, default, cb)
    local f = rowBase(page, 50, title, desc)
    local knob = new("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = C.panel, BorderSizePixel = 0,
        Size = UDim2.fromOffset(42, 22), Position = UDim2.new(1, -50, 0.5, -11),
    }, f)
    corner(knob, 11)
    local dot = new("Frame", { BackgroundColor3 = C.dim, BorderSizePixel = 0, Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(3, 3) }, knob)
    corner(dot, 8)
    local state = default and true or false
    local api = {}
    function api.Set(v)
        state = v and true or false
        dot.Position = state and UDim2.new(1, -19, 0, 3) or UDim2.fromOffset(3, 3)
        dot.BackgroundColor3 = state and Color3.new(1, 1, 1) or C.dim
        knob.BackgroundColor3 = state and C.accent or C.panel
        if cb then cb(state) end
    end
    function api.Get() return state end
    knob.MouseButton1Click:Connect(function() api.Set(not state) end)
    if state then api.Set(true) end
    register(page, title, api)
    return api
end

function UI.slider(page, title, desc, min, max, default, cb)
    local f = rowBase(page, 62, title, desc)
    local val = new("TextLabel", {
        Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.accent,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(60, 18), Position = UDim2.new(1, -62, 0, 8),
    }, f)
    local track = new("Frame", {
        BackgroundColor3 = C.panel, BorderSizePixel = 0,
        Size = UDim2.new(1, -4, 0, 6), Position = UDim2.new(0, 2, 1, -14),
    }, f)
    corner(track, 3)
    local fill = new("Frame", { BackgroundColor3 = C.accent, BorderSizePixel = 0, Size = UDim2.new(0, 0, 1, 0) }, track)
    corner(fill, 3)
    local value = math.clamp(default or min, min, max)
    local api = {}
    function api.Set(v)
        value = math.clamp(math.floor(v + 0.5), min, max)
        local a = (max > min) and (value - min) / (max - min) or 0
        fill.Size = UDim2.new(a, 0, 1, 0)
        val.Text = tostring(value)
        if cb then cb(value) end
    end
    function api.Get() return value end
    local dragging = false
    local function setFromX(x)
        local a = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        api.Set(min + a * (max - min))
    end
    track.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; setFromX(i.Position.X)
        end
    end)
    UI._core.track(UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then setFromX(i.Position.X) end
    end))
    UI._core.track(UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end))
    api.Set(value)
    register(page, title, api)
    return api
end

function UI.dropdown(page, title, desc, options, cb)
    local ROW, ITEM = 50, 26
    local listH = math.min(#options, 6) * ITEM
    local f = rowBase(page, ROW, title, desc)
    f.ClipsDescendants = false
    local btn = new("TextButton", {
        Text = tr(options[1] or "-") .. "  ▾", Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1, AutoButtonColor = false,
        Size = UDim2.fromOffset(150, ROW), Position = UDim2.new(1, -152, 0, 0), ZIndex = 3,
    }, f)
    local list = new("ScrollingFrame", {
        Visible = false, BackgroundColor3 = C.panel, BorderSizePixel = 0, ZIndex = 6,
        Size = UDim2.new(1, -4, 0, listH), Position = UDim2.new(0, 2, 0, ROW - 4),
        CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4,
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
            Text = "  " .. tr(opt), Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = C.text,
            TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = C.panel, BorderSizePixel = 0,
            AutoButtonColor = true, Size = UDim2.new(1, 0, 0, ITEM), ZIndex = 7,
        }, list)
        o.MouseButton1Click:Connect(function() api.Set(opt); setOpen(false) end)
    end
    btn.MouseButton1Click:Connect(function() setOpen(not list.Visible) end)
    register(page, title, api)
    return api
end

function UI.stat(page, label)
    local f = new("Frame", { BackgroundColor3 = C.panel, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 30) }, page)
    corner(f, 6)
    new("TextLabel", {
        Text = tr(label), Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = C.dim,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1,
        Size = UDim2.new(0.45, -12, 1, 0), Position = UDim2.fromOffset(12, 0),
    }, f)
    local v = new("TextLabel", {
        Text = "", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Right, BackgroundTransparency = 1, TextTruncate = Enum.TextTruncate.AtEnd,
        Size = UDim2.new(0.55, -12, 1, 0), Position = UDim2.new(0.45, 0, 0, 0),
    }, f)
    new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 4) }, page)
    return v
end

function UI.textbox(page, placeholder, cb)
    local f = rowBase(page, 44)
    local box = new("TextBox", {
        PlaceholderText = tr(placeholder or ""), Text = "", ClearTextOnFocus = false,
        Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = C.text, PlaceholderColor3 = C.dim,
        BackgroundColor3 = C.panel, BorderSizePixel = 0, TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.new(1, -4, 0, 30), Position = UDim2.new(0, 2, 0, 7),
    }, f)
    corner(box, 6)
    new("UIPadding", { PaddingLeft = UDim.new(0, 8) }, box)
    box.FocusLost:Connect(function(enter) if cb then cb(box.Text, enter) end end)
    return box
end

function UI.output(page)
    local f = new("Frame", { Size = UDim2.new(1, 0, 0, 220), BackgroundColor3 = C.side, BorderSizePixel = 0 }, page)
    corner(f, 6)
    return new("TextLabel", {
        Text = "", Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true, BackgroundTransparency = 1,
        Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6),
    }, f)
end

function UI.notify(text, duration)
    if not UI.gui then return end
    local holder = UI._toasts
    if not holder then
        holder = new("Frame", {
            Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -12, 1, -12), Size = UDim2.fromOffset(260, 300),
        }, UI.gui)
        local l = new("UIListLayout", { Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Bottom }, holder)
        l.HorizontalAlignment = Enum.HorizontalAlignment.Right
        UI._toasts = holder
    end
    local t = new("TextLabel", {
        Text = "  " .. text, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = C.panel, BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 32), TextWrapped = true,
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
