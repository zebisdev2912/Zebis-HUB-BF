local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")
local LP = game:GetService("Players").LocalPlayer

local out = {}
local function add(s) out[#out + 1] = s end

add("=== 1. LEVEL CAP & SUBMERGED AREA ===")
add("Level: " .. tostring(LP.Data.Level.Value) .. " | LevelCap: " .. tostring(LP:GetAttribute("LevelCap")))
local h = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
if h then
    add(string.format("MyPos: %.1f, %.1f, %.1f", h.Position.X, h.Position.Y, h.Position.Z))
end

add("\n=== 2. TAT CA NPC & VAT THE TUONG TAC QUANH SUBMERGED ===")
local seen = {}
for _, obj in ipairs(WS:GetDescendants()) do
    if obj:IsA("Model") or obj:IsA("BasePart") then
        local hasPrompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
        local hasClick = obj:FindFirstChildWhichIsA("ClickDetector", true)
        local hasHum = obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid")
        if hasPrompt or hasClick or hasHum then
            local p = obj:GetPivot().Position
            if p.Y < -500 or (h and (p - h.Position).Magnitude < 4500) then
                local key = obj.Name .. "_" .. math.floor(p.X / 5)
                if not seen[key] then
                    seen[key] = true
                    local tag = (hasPrompt and "[Prompt]" or "") .. (hasClick and "[Click]" or "") .. (hasHum and "[NPC]" or "")
                    add(string.format("%s %s -> Vector3.new(%.1f, %.1f, %.1f) | Parent: %s", tag, obj.Name, p.X, p.Y, p.Z, obj.Parent and obj.Parent.Name or "?"))
                end
            end
        end
    end
end

add("\n=== 3. QUET REALM / SUBMARINE / SECRET REMOTE ===")
local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
if net then
    for _, name in ipairs({ "RF/GetRealmIslands", "RF/GetRealmDifficulty", "RF/RequestSecretStories" }) do
        local rf = net:FindFirstChild(name)
        if rf then
            local ok, res = pcall(function() return rf:InvokeServer() end)
            add(name .. " => ok=" .. tostring(ok) .. " | type=" .. type(res))
            if ok and type(res) == "table" then
                for k, v in pairs(res) do
                    add("   " .. tostring(k) .. " = " .. tostring(v))
                end
            end
        end
    end
end

local finalStr = table.concat(out, "\n")
if writefile then pcall(writefile, "Submerged_Dump.txt", finalStr) end
if setclipboard then pcall(setclipboard, finalStr) end

local pg = LP:FindFirstChild("PlayerGui")
if pg then
    local old = pg:FindFirstChild("ZebisDumpUI")
    if old then old:Destroy() end
    local sg = Instance.new("ScreenGui", pg)
    sg.Name = "ZebisDumpUI"
    local f = Instance.new("Frame", sg)
    f.Size = UDim2.new(0.75, 0, 0, 110)
    f.Position = UDim2.new(0.125, 0, 0.35, 0)
    f.BackgroundColor3 = Color3.fromRGB(20, 23, 30)
    local lbl = Instance.new("TextLabel", f)
    lbl.Size = UDim2.new(1, -16, 0, 44)
    lbl.Position = UDim2.new(0, 8, 0, 8)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 13
    lbl.TextColor3 = Color3.fromRGB(110, 255, 150)
    lbl.Text = ("Xong Submerged_Dump.txt (%d ký tự)"):format(#finalStr)
    local btn = Instance.new("TextButton", f)
    btn.Size = UDim2.new(0.6, -12, 0, 40)
    btn.Position = UDim2.new(0, 8, 0, 60)
    btn.BackgroundColor3 = Color3.fromRGB(46, 160, 67)
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.GothamBold
    btn.Text = "COPY LẠI"
    btn.MouseButton1Click:Connect(function() if setclipboard then setclipboard(finalStr) end end)
    local cls = Instance.new("TextButton", f)
    cls.Size = UDim2.new(0.4, -12, 0, 40)
    cls.Position = UDim2.new(0.6, 4, 0, 60)
    cls.BackgroundColor3 = Color3.fromRGB(200, 55, 55)
    cls.TextColor3 = Color3.new(1, 1, 1)
    cls.Font = Enum.Font.GothamBold
    cls.Text = "ĐÓNG"
    cls.MouseButton1Click:Connect(function() sg:Destroy() end)
end
