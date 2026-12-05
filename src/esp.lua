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
