-- UI: Fixed center window (non-draggable), auto-save/load config, collapsible sidebar.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

local UI = {}
UI._pages = {}
UI._nav = {}
UI._onSelect = {}
UI._active = nil
UI._open = true
UI._Core = nil
UI._labels = {["Auto level farm"] = "Tự động cày cấp", ["Farm Nearest"] = "Farm quái gần nhất", ["Auto Next Island"] = "Tự sang đảo tiếp theo", ["Height offset"] = "Độ cao khi di chuyển", ["Bring mob"] = "Gom quái", ["Bring Distance"] = "Khoảng cách gom quái", ["Auto skills"] = "Tự dùng kỹ năng", ["Auto attack (mobs)"] = "Tự đánh quái", ["Attack range"] = "Tầm đánh", ["Farm Boss"] = "Farm Boss", ["Auto Saber"] = "Tự lấy Saber", ["Material Farm"] = "Farm nguyên liệu", ["Material"] = "Nguyên liệu", ["Amount"] = "Số lượng", ["Auto add points"] = "Tự cộng điểm", ["Auto attack players"] = "Tự đánh người chơi", ["Player range"] = "Phạm vi người chơi", ["Fast attack"] = "Đánh nhanh", ["Attack players while farming"] = "Đánh người chơi khi farm", ["Kill aura"] = "Vòng đánh tự động", ["Aura range"] = "Phạm vi vòng đánh", ["Line of sight"] = "Kiểm tra tầm nhìn", ["Aimbot"] = "Tự ngắm mục tiêu", ["Smoothness"] = "Độ mượt", ["Skill interval (ms)"] = "Thời gian giữa kỹ năng (ms)", ["Follow nearest"] = "Theo người chơi gần nhất", ["Spectate nearest"] = "Theo dõi người chơi gần nhất", ["Auto Bounty"] = "Tự săn tiền thưởng", ["Target team"] = "Đội mục tiêu", ["Farm method"] = "Cách farm", ["Don't attack friends"] = "Không đánh bạn bè", ["No stun"] = "Chống choáng", ["Chat after kill"] = "Chat sau khi hạ", ["Safe zone HP %"] = "Máu tối thiểu để rút lui (%)", ["Max time on target (s)"] = "Thời gian tối đa bám mục tiêu (giây)", ["Notify current position"] = "Xem tọa độ hiện tại", ["Set Spawn Here"] = "Đặt điểm hồi sinh tại đây", ["LIVE MAP LOCATIONS (AUTO-SCAN)"] = "ĐỊA ĐIỂM TRÊN BẢN ĐỒ", ["Bay tới địa điểm đã quét"] = "Bay tới địa điểm đã quét", ["Quét lại bản đồ (Sync Map)"] = "Quét lại bản đồ", ["Save current position"] = "Lưu vị trí hiện tại", ["Auto Second Sea"] = "Tự sang Biển 2", ["Auto Third Sea"] = "Tự sang Biển 3", ["Player ESP"] = "ESP người chơi", ["NoClip"] = "Đi xuyên vật thể", ["Walk on Water"] = "Đi trên mặt nước", ["Speed boost"] = "Tăng tốc chạy", ["Walk speed"] = "Tốc độ chạy", ["Super jump"] = "Nhảy cao", ["Jump power"] = "Lực nhảy", ["Auto Ken"] = "Tự bật Ken", ["Auto Buso"] = "Tự bật Buso", ["Anti-AFK"] = "Chống AFK", ["Fruit ESP"] = "ESP trái ác quỷ", ["Grab Fruit"] = "Nhặt trái ác quỷ", ["Fruit Store"] = "Cất trái ác quỷ", ["Fruit snipe"] = "Săn trái theo kho", ["Auto Random Fruit"] = "Tự quay trái", ["Fruit stock"] = "Kho trái hiện tại", ["Awaken all abilities"] = "Thức tỉnh toàn bộ kỹ năng", ["Chest ESP"] = "ESP rương", ["Auto collect chests"] = "Tự nhặt rương", ["Auto Buy Legendary Sword"] = "Tự mua kiếm huyền thoại", ["Auto Rengoku"] = "Tự lấy Rengoku", ["Auto Raid"] = "Tự động Raid", ["Check raid status"] = "Kiểm tra trạng thái Raid", ["Teleport to event"] = "Dịch chuyển tới sự kiện", ["Server hop"] = "Đổi máy chủ", ["Claim Elite Hunter"] = "Nhận nhiệm vụ Elite Hunter", ["Open Leviathan gate"] = "Mở cổng Leviathan", ["Check V4 progress"] = "Kiểm tra tiến trình V4", ["Upgrade / Awaken race"] = "Nâng cấp / thức tỉnh tộc", ["Reroll race"] = "Đổi tộc", ["Spawn Cake Prince"] = "Triệu hồi Cake Prince", ["Auto Cake Prince"] = "Tự farm Cake Prince", ["Talk to Indra"] = "Nói chuyện với Indra", ["Auto Rip Indra"] = "Tự farm Rip Indra"}

-- Cấu hình Auto-Save (không bao giờ tự bật các nút farm khi vừa khởi động)
local CONFIG_FILE = "ZebisBF_AutoConfig.json"
local NEVER_AUTO_ENABLE = {
    ["Auto level farm"] = true,
    ["Farm Nearest"] = true,
    ["Auto Next Island"] = true,
    ["Auto attack (mobs)"] = true,
    ["Auto attack (players)"] = true,
    ["Farm Boss"] = true,
    ["Auto Saber"] = true,
    ["Material Farm"] = true,
    ["Auto add points"] = true,
    ["Auto collect berries"] = true,
    ["Auto Second Sea"] = true,
    ["Auto Third Sea"] = true,
    ["Auto Collect"] = true,
    ["Auto Random Fruit"] = true,
    ["Auto Store Fruit"] = true,
    ["Auto Buy"] = true,
    ["Auto Raid"] = true,
    ["Auto Awakening"] = true,
    ["Auto Buy Microchip"] = true,
    ["Auto Random Bone"] = true,
    ["Auto Trial"] = true,
    ["Auto Race V4"] = true,
}

UI._savedData = {}
UI._saveScheduled = false

local function loadSavedConfig()
    if not (isfile and readfile) then return end
    local ok, raw = pcall(function()
        if isfile(CONFIG_FILE) then return readfile(CONFIG_FILE) end
        return nil
    end)
    if ok and raw and raw ~= "" then
        local ok2, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
        if ok2 and type(decoded) == "table" then
            UI._savedData = decoded
        end
    end
end

function UI.saveConfig(key, value)
    if not key or NEVER_AUTO_ENABLE[key] then return end
    UI._savedData[key] = value
    if UI._saveScheduled or not writefile then return end
    UI._saveScheduled = true
    task.delay(0.35, function()
        UI._saveScheduled = false
        pcall(function()
            writefile(CONFIG_FILE, HttpService:JSONEncode(UI._savedData))
        end)
    end)
end

loadSavedConfig()

local C = {
    bg = Color3.fromRGB(16, 17, 23),
    surface = Color3.fromRGB(24, 26, 35),
    surfaceHi = Color3.fromRGB(33, 36, 48),
    sidebar = Color3.fromRGB(20, 21, 29),
    border = Color3.fromRGB(48, 52, 68),
    accent = Color3.fromRGB(99, 102, 241),
    accent2 = Color3.fromRGB(139, 92, 246),
    text = Color3.fromRGB(242, 244, 250),
    muted = Color3.fromRGB(152, 160, 180),
    dim = Color3.fromRGB(100, 108, 128),
    ok = Color3.fromRGB(52, 211, 153),
    warn = Color3.fromRGB(251, 191, 36),
    danger = Color3.fromRGB(248, 113, 113),
}

local function el(class, props, parent)
    local o = Instance.new(class)
    if props then for k, v in pairs(props) do o[k] = v end end
    if parent then o.Parent = parent end
    return o
end

local function corner(p, r) return el("UICorner", { CornerRadius = UDim.new(0, r or 8) }, p) end
local function stroke(p, c, t) return el("UIStroke", { Color = c or C.border, Thickness = t or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p) end
local function pad(p, t, r, b, l)
    return el("UIPadding", {
        PaddingTop = UDim.new(0, t or 0), PaddingRight = UDim.new(0, r or t or 0),
        PaddingBottom = UDim.new(0, b or t or 0), PaddingLeft = UDim.new(0, l or r or t or 0),
    }, p)
end
local function tween(o, props, d)
    TweenService:Create(o, TweenInfo.new(d or 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function guiParent()
    local ok, h = pcall(function() return gethui and gethui() end)
    if ok and h then return h end
    local cg = game:GetService("CoreGui")
    if pcall(function() local _ = cg.Name end) then return cg end
    return LP:WaitForChild("PlayerGui")
end

function UI.init(Core)
    UI._Core = Core
    local parent = guiParent()
    local old = parent:FindFirstChild("ZebisBF")
    if old then old:Destroy() end

    local gui = el("ScreenGui", { Name = "ZebisBF", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true }, parent)
    UI.gui = gui

    local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
    local W, H = isTouch and 400 or 500, isTouch and 310 or 370
    local SIDE_W = isTouch and 100 or 118
    local TOP_H = 38
    local mini = false

    -- Cố định chính giữa màn hình và KHÔNG thể di chuyển
    local win = el("Frame", {
        Name = "Window",
        Size = UDim2.new(0, W, 0, H),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        BackgroundColor3 = C.bg,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Active = true,
    }, gui)
    corner(win, 12); stroke(win, C.border, 1)
    UI.win = win

    local titleBar = el("Frame", { Name = "Title", Size = UDim2.new(1, 0, 0, TOP_H), BackgroundColor3 = C.sidebar, BorderSizePixel = 0 }, win)
    el("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = C.border, BorderSizePixel = 0 }, titleBar)
    local dot = el("Frame", { Size = UDim2.new(0, 9, 0, 9), Position = UDim2.new(0, 14, 0.5, -4), BackgroundColor3 = C.accent, BorderSizePixel = 0 }, titleBar)
    corner(dot, 5)
    el("TextLabel", {
        Size = UDim2.new(1, -210, 1, 0), Position = UDim2.new(0, 30, 0, 0), BackgroundTransparency = 1,
        Text = "BLOX FRUITS  |  AUTO SAVE", TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, titleBar)

    local function topBtn(text, xOff, bg, fg, fn)
        local b = el("TextButton", {
            Size = UDim2.new(0, 26, 0, 22), Position = UDim2.new(1, xOff, 0.5, -11), BackgroundColor3 = bg,
            Text = text, TextColor3 = fg, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = false,
        }, titleBar)
        corner(b, 6); b.MouseButton1Click:Connect(fn); return b
    end

    local body = el("Frame", { Size = UDim2.new(1, 0, 1, -TOP_H), Position = UDim2.new(0, 0, 0, TOP_H), BackgroundTransparency = 1 }, win)

    local seaDrop
    local seaBtn = el("TextButton", {
        Size = UDim2.new(0, 74, 0, 22), Position = UDim2.new(1, -140, 0.5, -11), BackgroundColor3 = C.surfaceHi,
        Text = "Sea 1  v", TextColor3 = C.accent2, Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = false,
    }, titleBar)
    corner(seaBtn, 6); stroke(seaBtn, C.border, 1)

    local seaList = el("Frame", {
        Size = UDim2.new(0, 96, 0, 86), Position = UDim2.new(1, -140, 0, TOP_H + 2),
        BackgroundColor3 = C.surfaceHi, BorderSizePixel = 0, Visible = false, ZIndex = 30,
    }, win)
    corner(seaList, 8); stroke(seaList, C.border, 1); pad(seaList, 4, 4)
    el("UIListLayout", { Padding = UDim.new(0, 2) }, seaList)
    UI._seaListeners = {}
    function UI.onSea(fn)
        UI._seaListeners[#UI._seaListeners + 1] = fn
        if UI._sea then fn(UI._sea) end
    end
    function UI.setSea(sea)
        UI._sea = sea
        UI.saveConfig("__SelectedSea", sea)
        local label = (sea == "Sea3" and "Sea 3") or (sea == "Sea2" and "Sea 2") or "Sea 1"
        seaBtn.Text = label .. "  v"
        local info = UI._Core and UI._Core.modules.info
        if info then info.sea = sea end
        for _, fn in ipairs(UI._seaListeners) do pcall(fn, sea) end
    end
    for _, entry in ipairs({ { "Sea 1", "Sea1" }, { "Sea 2", "Sea2" }, { "Sea 3", "Sea3" } }) do
        local opt = el("TextButton", {
            Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Text = entry[1],
            TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 11, AutoButtonColor = false, ZIndex = 31,
        }, seaList)
        corner(opt, 5)
        opt.MouseEnter:Connect(function() opt.BackgroundTransparency = 0; opt.BackgroundColor3 = C.accent end)
        opt.MouseLeave:Connect(function() opt.BackgroundTransparency = 1 end)
        opt.MouseButton1Click:Connect(function()
            seaList.Visible = false
            UI.setSea(entry[2])
        end)
    end
    seaBtn.MouseButton1Click:Connect(function() seaList.Visible = not seaList.Visible end)
    seaDrop = seaList

    local miniBtn
    miniBtn = topBtn("-", -62, C.surfaceHi, C.muted, function()
        mini = not mini
        body.Visible = not mini
        if seaDrop then seaDrop.Visible = false end
        miniBtn.Text = mini and "+" or "-"
        tween(win, { Size = UDim2.new(0, W, 0, mini and TOP_H or H) }, 0.16)
    end)
    topBtn("x", -32, Color3.fromRGB(60, 28, 34), C.danger, function()
        if UI._Core then UI._Core.stop() end
        gui:Destroy()
    end)

    -- Đã xóa bỏ hoàn toàn code kéo thả (dragging) để menu đứng yên cố định giữa màn hình

    local sidebar = el("ScrollingFrame", {
        Name = "Sidebar", Size = UDim2.new(0, SIDE_W, 1, 0), BackgroundColor3 = C.sidebar,
        BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = C.border,
        CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, body)
    el("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BackgroundColor3 = C.border, BorderSizePixel = 0 }, sidebar)
    pad(sidebar, 8, 8); el("UIListLayout", { Padding = UDim.new(0, 4) }, sidebar)

    local content = el("Frame", { Size = UDim2.new(1, -SIDE_W, 1, 0), Position = UDim2.new(0, SIDE_W, 0, 0), BackgroundTransparency = 1 }, body)

    local sideCollapsed = false
    local edgeBtn
    edgeBtn = el("TextButton", {
        Name = "SideToggle", Size = UDim2.new(0, 16, 0, 44), Position = UDim2.new(0, SIDE_W - 8, 0.5, -22),
        BackgroundColor3 = C.surfaceHi, Text = "<", TextColor3 = C.muted, Font = Enum.Font.GothamBold, TextSize = 11,
        AutoButtonColor = false, ZIndex = 10,
    }, body)
    corner(edgeBtn, 6); stroke(edgeBtn, C.border, 1)
    edgeBtn.MouseEnter:Connect(function() edgeBtn.TextColor3 = C.text; edgeBtn.BackgroundColor3 = C.accent end)
    edgeBtn.MouseLeave:Connect(function() edgeBtn.TextColor3 = C.muted; edgeBtn.BackgroundColor3 = C.surfaceHi end)
    edgeBtn.MouseButton1Click:Connect(function()
        sideCollapsed = not sideCollapsed
        local w = sideCollapsed and 0 or SIDE_W
        edgeBtn.Text = sideCollapsed and ">" or "<"
        tween(sidebar, { Size = UDim2.new(0, w, 1, 0) }, 0.16)
        tween(content, { Size = UDim2.new(1, -w, 1, 0), Position = UDim2.new(0, w, 0, 0) }, 0.16)
        tween(edgeBtn, { Position = UDim2.new(0, sideCollapsed and 4 or (SIDE_W - 8), 0.5, -22) }, 0.16)
    end)

    local toast = el("TextLabel", {
        Size = UDim2.new(0, 320, 0, 30), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18),
        BackgroundColor3 = C.surfaceHi, TextColor3 = C.text, Font = Enum.Font.GothamMedium, TextSize = 12,
        Text = "", Visible = false, ZIndex = 50,
    }, gui)
    corner(toast, 8); stroke(toast, C.accent, 1)

    local toastGen = 0
    function UI.notify(msg, dur)
        toastGen = toastGen + 1; local g = toastGen
        toast.Text = "  " .. tostring(msg) .. "  "; toast.Visible = true
        task.delay(dur or 2.6, function() if toastGen == g then toast.Visible = false end end)
    end

    UI._sidebar, UI._content = sidebar, content

    Core.track(UserInputService.InputBegan:Connect(function(i, gpe)
        if not gpe and i.KeyCode == Enum.KeyCode.RightShift then
            UI._open = not UI._open; win.Visible = UI._open
        end
    end))

    if UI._savedData["__SelectedSea"] then
        UI.setSea(UI._savedData["__SelectedSea"])
    end

    return UI
end

function UI.select(name)
    UI._active = name
    for k, p in pairs(UI._pages) do p.Visible = (k == name) end
    for k, b in pairs(UI._nav) do
        local on = (k == name)
        tween(b, { BackgroundColor3 = on and C.accent or C.sidebar, TextColor3 = on and C.text or C.muted }, 0.14)
    end
    for _, fn in ipairs(UI._onSelect) do pcall(fn, name) end
end

function UI.page(name)
    if UI._pages[name] then return UI._pages[name] end
    local btn = el("TextButton", {
        Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C.sidebar, Text = "  " .. (UI._labels[name] or name),
        TextColor3 = C.muted, Font = Enum.Font.GothamMedium, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false,
    }, UI._sidebar)
    corner(btn, 7)
    btn.MouseButton1Click:Connect(function() UI.select(name) end)
    UI._nav[name] = btn

    local sc = el("ScrollingFrame", {
        Name = name, Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = C.border,
        CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
    }, UI._content)
    pad(sc, 10, 12); el("UIListLayout", { Padding = UDim.new(0, 7) }, sc)
    UI._pages[name] = sc
    if not UI._active then UI.select(name) end
    return sc
end

local function card(parent, h)
    local f = el("Frame", { Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = C.surface, BorderSizePixel = 0 }, parent)
    corner(f, 8); stroke(f, C.border, 1); return f
end

function UI.section(parent, title)
    return el("TextLabel", {
        Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Text = string.upper(UI._labels[title] or title),
        TextColor3 = C.accent2, Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
    }, parent)
end

function UI.label(parent, text)
    local f = card(parent, 28)
    local l = el("TextLabel", {
        Size = UDim2.new(1, -16, 1, 0), Position = UDim2.new(0, 10, 0, 0), BackgroundTransparency = 1,
        Text = text, TextColor3 = C.muted, Font = Enum.Font.Gotham, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, f)
    return { Set = function(_, t) l.Text = t end }
end

function UI.button(parent, label, desc, fn)
    local f = card(parent, desc and 44 or 32)
    local b = el("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, f)
    el("TextLabel", {
        Size = UDim2.new(1, -20, 0, 18), Position = UDim2.new(0, 10, 0, desc and 6 or 7),
        BackgroundTransparency = 1, Text = (UI._labels[label] or label), TextColor3 = C.text, Font = Enum.Font.GothamSemibold,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
    }, f)
    if desc then
        el("TextLabel", {
            Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 10, 0, 24),
            BackgroundTransparency = 1, Text = desc, TextColor3 = C.dim, Font = Enum.Font.Gotham,
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        }, f)
    end
    b.MouseEnter:Connect(function() tween(f, { BackgroundColor3 = C.surfaceHi }, 0.12) end)
    b.MouseLeave:Connect(function() tween(f, { BackgroundColor3 = C.surface }, 0.12) end)
    b.MouseButton1Click:Connect(function() if fn then task.spawn(fn) end end)
    return b
end

function UI.toggle(parent, label, desc, default, onChange)
    local state = default and true or false
    -- Khôi phục trạng thái đã lưu (chỉ áp dụng cho các cài đặt không thuộc nhóm Auto Farm)
    if not NEVER_AUTO_ENABLE[label] and UI._savedData[label] ~= nil then
        state = UI._savedData[label] and true or false
    end

    local f = card(parent, desc and 46 or 34)
    el("TextLabel", {
        Size = UDim2.new(1, -66, 0, 18), Position = UDim2.new(0, 10, 0, desc and 6 or 8),
        BackgroundTransparency = 1, Text = (UI._labels[label] or label), TextColor3 = C.text, Font = Enum.Font.GothamSemibold,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
    }, f)
    if desc then
        el("TextLabel", {
            Size = UDim2.new(1, -66, 0, 14), Position = UDim2.new(0, 10, 0, 25),
            BackgroundTransparency = 1, Text = desc, TextColor3 = C.dim, Font = Enum.Font.Gotham,
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        }, f)
    end
    local track = el("Frame", {
        Size = UDim2.new(0, 38, 0, 20), Position = UDim2.new(1, -48, 0.5, -10),
        BackgroundColor3 = state and C.accent or C.surfaceHi, BorderSizePixel = 0,
    }, f)
    corner(track, 10); stroke(track, C.border, 1)
    local knob = el("Frame", {
        Size = UDim2.new(0, 14, 0, 14),
        Position = state and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7),
        BackgroundColor3 = C.text, BorderSizePixel = 0,
    }, track)
    corner(knob, 7)
    local function set(v, silent)
        state = v and true or false
        UI.saveConfig(label, state)
        tween(track, { BackgroundColor3 = state and C.accent or C.surfaceHi }, 0.14)
        tween(knob, { Position = state and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7) }, 0.14)
        if not silent and onChange then task.spawn(onChange, state) end
    end
    local hit = el("TextButton", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "" }, f)
    hit.MouseButton1Click:Connect(function() set(not state) end)
    -- Đồng bộ giá trị cài đặt đã lưu vào module nếu state == true
    if state and onChange then task.defer(onChange, true) end
    return { Set = set, Get = function() return state end }
end

function UI.slider(parent, label, desc, min, max, default, onChange)
    -- Numeric entry replaces the old drag slider: easier to enter exact values on touch devices.
    local val = tonumber(default) or min
    if UI._savedData[label] ~= nil and type(UI._savedData[label]) == "number" then
        val = math.clamp(UI._savedData[label], min, max)
    end
    val = math.floor(val + 0.5)

    local f = card(parent, desc and 58 or 44)
    el("TextLabel", {
        Size = UDim2.new(1, -104, 0, 18), Position = UDim2.new(0, 10, 0, 7),
        BackgroundTransparency = 1, Text = (UI._labels[label] or label), TextColor3 = C.text,
        Font = Enum.Font.GothamSemibold, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, f)
    if desc then
        el("TextLabel", {
            Size = UDim2.new(1, -20, 0, 13), Position = UDim2.new(0, 10, 0, 29),
            BackgroundTransparency = 1, Text = desc, TextColor3 = C.dim,
            Font = Enum.Font.Gotham, TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
        }, f)
    end
    local box = el("TextBox", {
        Size = UDim2.new(0, 82, 0, 27), Position = UDim2.new(1, -92, 0, 6),
        BackgroundColor3 = C.surfaceHi, Text = tostring(val), PlaceholderText = tostring(min) .. "-" .. tostring(max),
        TextColor3 = C.accent2, PlaceholderColor3 = C.dim,
        Font = Enum.Font.GothamBold, TextSize = 12, ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Center, BorderSizePixel = 0,
    }, f)
    corner(box, 6); stroke(box, C.border, 1)

    local function apply(v, silent)
        v = tonumber(v)
        if not v then box.Text = tostring(val); return false end
        v = math.floor(math.clamp(v, min, max) + 0.5)
        val = v
        box.Text = tostring(val)
        UI.saveConfig(label, val)
        if not silent and onChange then task.spawn(onChange, val) end
        return true
    end
    box.FocusLost:Connect(function()
        apply(box.Text, false)
    end)
    if val ~= default and onChange then task.defer(onChange, val) end
    return {
        Get = function() return val end,
        Set = function(v, silent) apply(v, silent ~= false) end,
    }
end

function UI.dropdown(parent, label, desc, items, onChange)
    local open, cur = false, items[1] or "-"
    local savedVal = UI._savedData[label]
    if savedVal and type(savedVal) == "string" then
        for _, it in ipairs(items) do
            if it == savedVal then cur = savedVal; break end
        end
    end

    local h0 = desc and 46 or 34
    local f = card(parent, h0); f.ClipsDescendants = true
    el("TextLabel", {
        Size = UDim2.new(0.5, -10, 0, 18), Position = UDim2.new(0, 10, 0, desc and 6 or 8),
        BackgroundTransparency = 1, Text = (UI._labels[label] or label), TextColor3 = C.text, Font = Enum.Font.GothamSemibold,
        TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
    }, f)
    if desc then
        el("TextLabel", {
            Size = UDim2.new(0.55, -10, 0, 14), Position = UDim2.new(0, 10, 0, 25),
            BackgroundTransparency = 1, Text = desc, TextColor3 = C.dim, Font = Enum.Font.Gotham,
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        }, f)
    end
    local pick = el("TextButton", {
        Size = UDim2.new(0.45, -14, 0, 24), Position = UDim2.new(0.55, 4, 0, desc and 11 or 5),
        BackgroundColor3 = C.surfaceHi, Text = cur .. "  v", TextColor3 = C.text,
        Font = Enum.Font.GothamMedium, TextSize = 11, AutoButtonColor = false,
    }, f)
    corner(pick, 6); stroke(pick, C.border, 1)
    local list = el("Frame", { Size = UDim2.new(1, -20, 0, #items * 26), Position = UDim2.new(0, 10, 0, h0 + 4), BackgroundTransparency = 1 }, f)
    el("UIListLayout", { Padding = UDim.new(0, 2) }, list)
    local function setOpen(v)
        open = v; tween(f, { Size = UDim2.new(1, 0, 0, open and (h0 + 10 + #items * 26) or h0) }, 0.14)
    end
    local function rebuild(newItems)
        for _, ch in ipairs(list:GetChildren()) do if ch:IsA("TextButton") then ch:Destroy() end end
        items = newItems
        list.Size = UDim2.new(1, -20, 0, #items * 26)
        for _, it in ipairs(items) do
            local b = el("TextButton", {
                Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = C.surfaceHi, Text = "  " .. it,
                TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false,
            }, list)
            corner(b, 5)
            b.MouseButton1Click:Connect(function()
                cur = it; pick.Text = cur .. "  v"; setOpen(false)
                UI.saveConfig(label, cur)
                if onChange then onChange(cur) end
            end)
        end
    end
    rebuild(items)
    pick.MouseButton1Click:Connect(function() setOpen(not open) end)
    if cur ~= (items[1] or "-") and onChange then task.defer(onChange, cur) end
    return {
        Get = function() return cur end,
        Set = function(v) cur = v; pick.Text = cur .. "  v"; UI.saveConfig(label, cur) end,
        SetItems = rebuild,
        frame = f,
    }
end

function UI.textbox(parent, placeholder)
    local f = card(parent, 34)
    local box = el("TextBox", {
        Size = UDim2.new(1, -20, 1, -8), Position = UDim2.new(0, 10, 0, 4), BackgroundTransparency = 1,
        Text = UI._savedData[placeholder] or "", PlaceholderText = placeholder or "", PlaceholderColor3 = C.dim,
        TextColor3 = C.text, Font = Enum.Font.Gotham, TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
    }, f)
    box.FocusLost:Connect(function()
        UI.saveConfig(placeholder, box.Text)
    end)
    return box
end

return UI
