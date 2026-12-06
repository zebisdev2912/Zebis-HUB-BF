local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")
local LP = game:GetService("Players").LocalPlayer

local out = {}
local function add(str) out[#out+1] = str end

add("=== 1. DATA & ATTRIBUTES ===")
if LP:FindFirstChild("Data") then
    for _, v in ipairs(LP.Data:GetDescendants()) do
        if v:IsA("ValueBase") then
            add(string.format("Data.%s = %s", v.Name, tostring(v.Value)))
        end
    end
end
for k, v in pairs(LP:GetAttributes()) do
    add(string.format("Attr.%s = %s", k, tostring(v)))
end

add("\n=== 2. NPCs TRONG MAP ===")
local seenNPC = {}
for _, root in ipairs({WS:FindFirstChild("NPCs"), WS:FindFirstChild("Map"), WS}) do
    if root then
        for _, obj in ipairs(root:GetDescendants()) do
            if obj:IsA("Model") and (obj:FindFirstChildOfClass("Humanoid") or obj:FindFirstChildWhichIsA("Dialog", true) or obj:FindFirstChildWhichIsA("ProximityPrompt", true)) then
                local p = obj:GetPivot().Position
                local key = obj.Name .. math.floor(p.X)
                if not seenNPC[key] then
                    seenNPC[key] = true
                    add(string.format("[NPC] %s -> Vector3.new(%.1f, %.1f, %.1f) | %s", obj.Name, p.X, p.Y, p.Z, obj.Parent and obj.Parent.Name or "?"))
                end
            end
        end
    end
end

add("\n=== 3. WORLD ORIGIN SPAWNS ===")
local wo = WS:FindFirstChild("_WorldOrigin")
if wo then
    for _, folder in ipairs(wo:GetChildren()) do
        add("-- " .. folder.Name)
        for _, item in ipairs(folder:GetChildren()) do
            local p = item:IsA("BasePart") and item.Position or (item:IsA("Model") and item:GetPivot().Position)
            if p then
                add(string.format("  %s -> Vector3.new(%.1f, %.1f, %.1f)", item.Name, p.X, p.Y, p.Z))
            end
        end
    end
end

add("\n=== 4. REMOTES (NET & REMOTES) ===")
for _, folder in ipairs({RS:FindFirstChild("Remotes"), RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")}) do
    if folder then
        for _, r in ipairs(folder:GetDescendants()) do
            if r:IsA("RemoteEvent") or r:IsA("RemoteFunction") then
                add(string.format("[%s] %s", r.ClassName, r.Name))
            end
        end
    end
end

add("\n=== 5. MODULE SCRIPTS LIEN QUAN ===")
local keywords = {"quest", "level", "cap", "submerg", "abyss", "trial", "secret", "unlock", "3000", "2800"}
local function checkModules(list)
    for _, m in ipairs(list) do
        if typeof(m) == "Instance" and m:IsA("ModuleScript") then
            local low = m.Name:lower()
            for _, kw in ipairs(keywords) do
                if low:find(kw) then
                    add("[Module] " .. m:GetFullName())
                    local ok, data = pcall(require, m)
                    if ok and type(data) == "table" then
                        local count = 0
                        for k, v in pairs(data) do
                            count = count + 1
                            if count <= 35 then
                                add(string.format("   %s = %s", tostring(k), tostring(v)))
                            end
                        end
                    end
                    break
                end
            end
        end
    end
end
checkModules(RS:GetDescendants())
if getnilinstances then
    add("-- Nil Modules --")
    checkModules(getnilinstances())
end

local finalStr = table.concat(out, "\n")
if setclipboard then pcall(setclipboard, finalStr) end

-- Tạo bảng hiển thị trực tiếp trên màn hình Delta X để bấm Copy dễ dàng
local old = LP.PlayerGui:FindFirstChild("ZebisDumpUI")
if old then old:Destroy() end

local sg = Instance.new("ScreenGui")
sg.Name = "ZebisDumpUI"
sg.ResetOnSpawn = false
sg.Parent = LP.PlayerGui

local frame = Instance.new("Frame", sg)
frame.Size = UDim2.new(0.85, 0, 0.7, 0)
frame.Position = UDim2.new(0.075, 0, 0.15, 0)
frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)

local copyBtn = Instance.new("TextButton", frame)
copyBtn.Size = UDim2.new(0.5, -6, 0, 36)
copyBtn.Position = UDim2.new(0, 4, 0, 4)
copyBtn.BackgroundColor3 = Color3.fromRGB(46, 160, 67)
copyBtn.TextColor3 = Color3.new(1, 1, 1)
copyBtn.Font = Enum.Font.GothamBold
copyBtn.TextSize = 14
copyBtn.Text = "COPY ALL (" .. #finalStr .. " ky tu)"

local closeBtn = Instance.new("TextButton", frame)
closeBtn.Size = UDim2.new(0.5, -6, 0, 36)
closeBtn.Position = UDim2.new(0.5, 2, 0, 4)
closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 14
closeBtn.Text = "DONG"

local scroll = Instance.new("ScrollingFrame", frame)
scroll.Size = UDim2.new(1, -8, 1, -46)
scroll.Position = UDim2.new(0, 4, 0, 42)
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.BackgroundColor3 = Color3.fromRGB(14, 15, 20)

local box = Instance.new("TextBox", scroll)
box.Size = UDim2.new(1, -12, 0, 0)
box.AutomaticSize = Enum.AutomaticSize.Y
box.BackgroundTransparency = 1
box.TextColor3 = Color3.fromRGB(220, 230, 240)
box.Font = Enum.Font.Code
box.TextSize = 11
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Top
box.MultiLine = true
box.ClearTextOnFocus = false
box.Text = finalStr

copyBtn.MouseButton1Click:Connect(function()
    if setclipboard then setclipboard(finalStr) end
    copyBtn.Text = "DA COPY! HAY DAN VAO CHAT"
end)
closeBtn.MouseButton1Click:Connect(function()
    sg:Destroy()
end)
