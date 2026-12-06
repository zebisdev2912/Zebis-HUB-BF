local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")
local LP = game:GetService("Players").LocalPlayer

local out = {}
local function add(s) out[#out + 1] = s end

add("=== 1. LEVEL CAP & PLAYER FLAGS ===")
add("Level: " .. tostring(LP.Data.Level.Value) .. " | LevelCap: " .. tostring(LP:GetAttribute("LevelCap")))
local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
if net then
    local rfFlags = net:FindFirstChild("RF/GetManyPlayerFlags") or net:FindFirstChild("RF/GetPlayerFlag")
    if rfFlags then
        local ok, res = pcall(function() return rfFlags:InvokeServer() end)
        add("PlayerFlags => ok=" .. tostring(ok) .. " | type=" .. type(res))
        if ok and type(res) == "table" then
            for k, v in pairs(res) do
                add("  Flag[" .. tostring(k) .. "] = " .. tostring(v))
            end
        end
    end
end

add("\n=== 2. TAT CA NPC & CUA / CONG NGAM O SEA 1 ===")
local seen = {}
for _, root in ipairs({ WS:FindFirstChild("NPCs"), WS:FindFirstChild("Map") }) do
    if root then
        for _, obj in ipairs(root:GetDescendants()) do
            local low = obj.Name:lower()
            local isInteresting = (obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid"))
                or obj:IsA("ProximityPrompt")
                or obj:IsA("ClickDetector")
                or low:find("sewer") or low:find("cave") or low:find("secret")
                or low:find("puzzle") or low:find("gate") or low:find("door")
                or low:find("lever") or low:find("portal") or low:find("seal")
            if isInteresting then
                local target = (obj:IsA("ProximityPrompt") or obj:IsA("ClickDetector")) and obj.Parent or obj
                local p = target:IsA("BasePart") and target.Position or (target:IsA("Model") and target:GetPivot().Position)
                if p then
                    local key = target.Name .. "_" .. math.floor(p.X / 5)
                    if not seen[key] then
                        seen[key] = true
                        add(string.format("[%s] %s -> Vector3.new(%.1f, %.1f, %.1f) | Parent: %s",
                            target.ClassName, target.Name, p.X, p.Y, p.Z, target.Parent and target.Parent.Name or "?"))
                    end
                end
            end
        end
    end
end

add("\n=== 3. QUET LOGIC LEVELCAP / SEWER / 2805 -> 3000 TRONG CLIENT ===")
if getgc and getconstants then
    local count = 0
    for _, fn in ipairs(getgc()) do
        if type(fn) == "function" and islclosure and islclosure(fn) then
            local ok, consts = pcall(getconstants, fn)
            if ok and type(consts) == "table" then
                local hit = false
                for _, c in ipairs(consts) do
                    local cs = tostring(c)
                    if cs == "LevelCap" or cs == "2805" or cs == "3000" or cs:find("Sewer") or cs:find("FishmenCave") or cs:find("Secret") then
                        hit = true
                        break
                    end
                end
                if hit then
                    count = count + 1
                    if count <= 30 then
                        local strs = {}
                        for _, c in ipairs(consts) do
                            if type(c) == "string" and #c > 1 and #c < 65 then
                                strs[#strs + 1] = c
                            end
                        end
                        add("[Func #" .. count .. "] " .. table.concat(strs, " | "))
                    end
                end
            end
        end
    end
end

local finalStr = table.concat(out, "\n")
if writefile then pcall(writefile, "Sea1_LevelCap_Dump.txt", finalStr) end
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
    lbl.Text = ("Xong Sea1_LevelCap_Dump.txt (%d ký tự)"):format(#finalStr)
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
