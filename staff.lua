-- AURA SCRIPTS | STAFF EDITION | CYBERPUNK INTERFACE
local Players = game:GetService("Players")
local HttpSvc = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local Tween = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local lp = Players.LocalPlayer
local SAVE_DIR = "AuraStaff/" .. lp.Name .. "/"
if not isfolder(SAVE_DIR) then makefolder(SAVE_DIR) end

-- ── Binary .rbxm Writer ─────────────────────────────────────────
local function u32(n) return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256) end
local function str(s) return u32(#s) .. s end
local function f32(n) return string.pack("<f", n) end

local function collect_props(obj)
    local out = {}
    local ok, props = pcall(function() return getproperties(obj) end)
    local names = {}
    if ok and type(props) == "table" then for k, v in pairs(props) do table.insert(names, k) end
    else names = {"Name","Position","Size","CFrame","Anchored","Transparency","Color","Material","Texture","MeshId","SoundId","AnimationId"} end
    for _, name in ipairs(names) do
        local ok2, v = pcall(function() return obj[name] end)
        if ok2 and v ~= nil then
            local t = typeof(v)
            if t == "string" then out[#out+1] = {name, 0x01, str(v)}
            elseif t == "boolean" then out[#out+1] = {name, 0x02, string.char(v and 1 or 0)}
            elseif t == "number" then out[#out+1] = {name, 0x04, f32(v)}
            elseif t == "Vector3" then out[#out+1] = {name, 0x0D, f32(v.X) .. f32(v.Y) .. f32(v.Z)}
            elseif t == "Color3" then out[#out+1] = {name, 0x0E, f32(v.R) .. f32(v.G) .. f32(v.B)}
            elseif t == "CFrame" then
                local m = {v:GetComponents()}; local b = {}
                for i = 1, 12 do b[i] = f32(m[i]) end
                out[#out+1] = {name, 0x10, table.concat(b)}
            end
        end
    end
    return out
end

local function make_rbxm(root)
    local nodes = {}
    local function walk(o) nodes[#nodes+1] = o; for _, c in ipairs(o:GetChildren()) do walk(c) end end
    walk(root)
    local ref_of, class_of, class_names, prop_ids = {}, {}, {}, {}
    local function class_id(name) if not class_of[name] then class_names[#class_names+1] = name; class_of[name] = #class_names end return class_of[name] end
    local function prop_id(name) if not prop_ids[name] then prop_ids[name] = (#prop_ids) + 1 end return prop_ids[name] end
    for i, o in ipairs(nodes) do ref_of[o] = i - 1; class_id(o.ClassName) end
    local meta = {}
    for _, o in ipairs(nodes) do
        local props = collect_props(o); local recs = {}
        for _, p in ipairs(props) do recs[#recs+1] = {prop_id(p[1]), p[2], p[3]} end
        local kids = {}; for _, c in ipairs(o:GetChildren()) do kids[#kids+1] = ref_of[c] end
        meta[#meta+1] = {cls = class_id(o.ClassName), ref = ref_of[o], props = recs, kids = kids}
    end
    local function chunk(tag, body) return tag .. u32(#body) .. u32(0) .. u32(0) .. body end
    local header = "<roblox!\x89\xff\x0d\x0a\x1a\x0a" .. string.char(0, 0) .. u32(0) .. u32(0)
    local inst = {}; for _, m in ipairs(meta) do inst[#inst+1] = u32(m.cls) .. u32(m.ref) end
    local prop = {u32((function() local n=0 for _ in pairs(prop_ids) do n=n+1 end return n end)())}
    for _, m in ipairs(meta) do
        prop[#prop+1] = u32(#m.props)
        for _, p in ipairs(m.props) do prop[#prop+1] = u32(p[1]) .. string.char(p[2]) .. p[3] end
    end
    local prnt = {}; for _, m in ipairs(meta) do prnt[#prnt+1] = u32(#m.kids); for _, r in ipairs(m.kids) do prnt[#prnt+1] = u32(r) end end
    local classes = {}; for _, c in ipairs(class_names) do classes[#classes+1] = str(c) end
    return header .. chunk("META", u32(#nodes) .. u32(0)) .. chunk("SSTR", u32(0)) .. chunk("INST", table.concat(inst)) .. chunk("PROP", table.concat(prop)) .. chunk("PRNT", table.concat(prnt)) .. chunk("END\0", u32(0))
end
local function safe(name) return (name:gsub("[^%w%-_%. ]", "_")) end

-- ── Categories ───────────────────────────────────────────────────
local CATEGORIES = {
    {name="Buildings", group="Primary", scan=function() local r={} for _,v in ipairs(workspace:GetDescendants()) do if v:IsA("Model") then for _,c in ipairs(v:GetChildren()) do if c:IsA("BasePart") then r[#r+1]={label=v.Name,id="model",class="Model",inst=v}; break end end end end return r end},
    {name="Terrain", group="Primary", scan=function() local r={} local t=workspace:FindFirstChildOfClass("Terrain") if t then r[#r+1]={label="Terrain",id="terrain",class="Terrain",inst=t} end return r end},
    {name="Models", group="Primary", scan=function() local r={} for _,v in ipairs(workspace:GetDescendants()) do if v:IsA("Model") and v~=workspace then r[#r+1]={label=v.Name,id="model",class="Model",inst=v} end end return r end},
    {name="MeshParts", group="Primary", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if v:IsA("MeshPart") then r[#r+1]={label=v.Name,id=v.MeshId,class="MeshPart",inst=v} end end return r end},
    {name="Scripts", group="Primary", scan=function() local r={} local svcs={game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")} for _,s in ipairs(svcs) do for _,v in ipairs(s:GetDescendants()) do if v:IsA("Script") or v:IsA("LocalScript") or v:IsA("ModuleScript") then r[#r+1]={label=v.Name,id="script",class=v.ClassName,inst=v} end end end return r end},
    {name="Sounds", group="Secondary", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if v:IsA("Sound") and v.SoundId~="" then r[#r+1]={label=v.Name,id=v.SoundId,class="Sound",inst=v} end end return r end},
    {name="Animations", group="Secondary", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if v:IsA("Animation") and v.AnimationId~="" then r[#r+1]={label=v.Name,id=v.AnimationId,class="Animation",inst=v} end end return r end},
    {name="Images", group="Secondary", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if v:IsA("Decal") or v:IsA("Texture") then r[#r+1]={label=v.Name,id=v.Texture,class=v.ClassName,inst=v} end end return r end},
    {name="VFX", group="Secondary", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if v:IsA("ParticleEmitter") or v:IsA("Beam") or v:IsA("Trail") then r[#r+1]={label=v.Name,id="vfx",class=v.ClassName,inst=v} end end return r end},
}

-- ── Cyberpunk UI Framework ───────────────────────────────────────
local GUI = Instance.new("ScreenGui")
GUI.Name="AuraStaffV2"; GUI.ResetOnSpawn=false; GUI.IgnoreGuiInset=true; GUI.DisplayOrder=2000000000; GUI.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
GUI.Parent = lp:FindFirstChildOfClass("PlayerGui") or game:GetService("CoreGui")

local mobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
local W, H = mobile and math.min(420, workspace.CurrentCamera.ViewportSize.X - 20) or 760, mobile and math.min(500, workspace.CurrentCamera.ViewportSize.Y - 40) or 520

local C = {
    bg = Color3.fromRGB(10, 10, 15),
    panel = Color3.fromRGB(18, 18, 26),
    sidebar = Color3.fromRGB(5, 5, 8),
    accent = Color3.fromRGB(0, 255, 200), -- Cyan glow
    accent2 = Color3.fromRGB(180, 0, 255), -- Purple glow
    text = Color3.fromRGB(220, 220, 220),
    sub = Color3.fromRGB(100, 100, 120),
    red = Color3.fromRGB(255, 50, 100),
    stroke = Color3.fromRGB(40, 40, 60)
}

local main = Instance.new("Frame")
main.Size = UDim2.new(0,W,0,H); main.Position = UDim2.new(0.5,-W/2,0.5,-H/2)
main.BackgroundColor3 = C.bg; main.BorderSizePixel = 0; main.Parent = GUI
local mc = Instance.new("UICorner"); mc.CornerRadius = UDim.new(0,6); mc.Parent = main

-- Glow Border
local outline = Instance.new("UIStroke"); outline.Color = C.stroke; outline.Thickness = 1; outline.Parent = main
local glow = Instance.new("UIStroke"); glow.Color = C.accent; glow.Thickness = 2; glow.Transparency = 0.5; glow.Parent = main

do
    local dragging, start, origin
    main.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = true; start = inp.Position; origin = main.Position
        end
    end)
    UIS.InputChanged:Connect(function(inp)
        if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            local d = inp.Position - start
            main.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
        end
    end)
    UIS.InputEnded:Connect(function(inp) if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then dragging = false end end)
end

-- Sidebar
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 180, 1, 0); sidebar.BackgroundColor3 = C.sidebar; sidebar.BorderSizePixel = 0; sidebar.Parent = main
local sc = Instance.new("UICorner"); sc.CornerRadius = UDim.new(0,6); sc.Parent = sidebar
local sep = Instance.new("Frame"); sep.Size = UDim2.new(0,1,1,0); sep.Position = UDim2.new(1,0,0,0); sep.BackgroundColor3 = C.stroke; sep.BorderSizePixel = 0; sep.Parent = sidebar

-- Custom Logo
local logoFrame = Instance.new("Frame")
logoFrame.Size = UDim2.new(0, 36, 0, 36); logoFrame.Position = UDim2.new(0, 20, 0, 20)
logoFrame.BackgroundColor3 = C.bg; logoFrame.BorderSizePixel = 0; logoFrame.Parent = sidebar
local lcf = Instance.new("UICorner"); lcf.CornerRadius = UDim.new(0,8); lcf.Parent = logoFrame
local lcs = Instance.new("UIStroke"); lcs.Color = C.accent; lcs.Thickness = 2; lcs.Parent = logoFrame
local logoText = Instance.new("TextLabel")
logoText.Size = UDim2.new(1,0,1,0); logoText.BackgroundTransparency = 1
logoText.Text = "AS"; logoText.TextColor3 = C.accent; logoText.Font = Enum.Font.GothamBlack; logoText.TextSize = 18; logoText.Parent = logoFrame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1,-70,0,20); title.Position = UDim2.new(0, 65, 0, 20); title.BackgroundTransparency = 1
title.Text = "AURA STAFF"; title.TextColor3 = C.text; title.Font = Enum.Font.GothamBold; title.TextSize = 14; title.TextXAlignment = Enum.TextXAlignment.Left; title.Parent = sidebar

local sub = Instance.new("TextLabel")
sub.Size = UDim2.new(1,-70,0,15); sub.Position = UDim2.new(0, 65, 0, 38); sub.BackgroundTransparency = 1
sub.Text = "SYSTEM V2"; sub.TextColor3 = C.accent2; sub.Font = Enum.Font.GothamBold; sub.TextSize = 10; sub.TextXAlignment = Enum.TextXAlignment.Left; sub.Parent = sidebar

local tabs = {"EXTRACTION", "SCRIPT TOOLS", "PLAYER", "WORLD", "SETTINGS"}
local tab_btns = {}
for i = 1, #tabs do
    local tb = Instance.new("TextButton")
    tb.Size = UDim2.new(1, -40, 0, 40); tb.Position = UDim2.new(0, 20, 0, 70 + ((i-1)*48))
    tb.BackgroundColor3 = i == 1 and C.panel or C.sidebar; tb.AutoButtonColor = false
    tb.Text = "   " .. tabs[i]; tb.TextXAlignment = Enum.TextXAlignment.Left
    tb.TextColor3 = i == 1 and C.accent or C.sub; tb.Font = Enum.Font.GothamBold; tb.TextSize = 12; tb.Parent = sidebar
    local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(0,4); tc.Parent = tb
    
    if i == 1 then
        local glowLine = Instance.new("Frame"); glowLine.Size = UDim2.new(0, 3, 1, -10); glowLine.Position = UDim2.new(0, 0, 0, 5); glowLine.BackgroundColor3 = C.accent; glowLine.BorderSizePixel = 0; glowLine.Parent = tb
        local glc = Instance.new("UICorner"); glc.CornerRadius = UDim.new(1,0); glc.Parent = glowLine
    end
    
    tab_btns[tabs[i]] = tb
end

local close = Instance.new("TextButton")
close.Size = UDim2.new(1, -40, 0, 36); close.Position = UDim2.new(0, 20, 1, -56)
close.BackgroundColor3 = Color3.fromRGB(30, 10, 15); close.Text = "   DISCONNECT"
close.TextColor3 = C.red; close.TextXAlignment = Enum.TextXAlignment.Left
close.Font = Enum.Font.GothamBold; close.TextSize = 12; close.AutoButtonColor = false; close.Parent = sidebar
local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0,4); cc.Parent = close
local ccs = Instance.new("UIStroke"); ccs.Color = C.red; ccs.Transparency = 0.5; ccs.Parent = close
close.MouseButton1Click:Connect(function() GUI:Destroy() end)

-- Content
local content = Instance.new("Frame")
content.Size = UDim2.new(1, -180, 1, -60); content.Position = UDim2.new(0, 180, 0, 0)
content.BackgroundTransparency = 1; content.Parent = main

local top_bar = Instance.new("Frame")
top_bar.Size = UDim2.new(1, 0, 0, 60); top_bar.BackgroundTransparency = 1; top_bar.Parent = content
local top_sep = Instance.new("Frame"); top_sep.Size = UDim2.new(1,-40,0,1); top_sep.Position = UDim2.new(0,20,1,-1); top_sep.BackgroundColor3 = C.stroke; top_sep.BorderSizePixel = 0; top_sep.Parent = top_bar

local tab_title = Instance.new("TextLabel")
tab_title.Size = UDim2.new(0, 200, 0, 40); tab_title.Position = UDim2.new(0, 25, 0, 10); tab_title.BackgroundTransparency = 1
tab_title.Text = "EXTRACTION"; tab_title.TextColor3 = C.accent; tab_title.Font = Enum.Font.GothamBlack; tab_title.TextSize = 18; tab_title.TextXAlignment = Enum.TextXAlignment.Left; tab_title.Parent = top_bar

-- Custom Icons (No emojis)
local function drawSearchIcon(parent, xPos)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 36, 0, 36); btn.Position = UDim2.new(1, xPos, 0.5, -18)
    btn.BackgroundColor3 = C.panel; btn.Text = ""; btn.AutoButtonColor = false; btn.Parent = parent
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0,6); bc.Parent = btn
    local circle = Instance.new("Frame"); circle.Size = UDim2.new(0,12,0,12); circle.Position = UDim2.new(0.5,-7,0.5,-7)
    circle.BackgroundTransparency = 1; circle.Parent = btn
    local cs = Instance.new("UIStroke"); cs.Color = C.accent; cs.Thickness = 2; cs.Parent = circle
    local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(1,0); cc.Parent = circle
    local line = Instance.new("Frame"); line.Size = UDim2.new(0,8,0,2); line.Position = UDim2.new(1,-3,1,-3)
    line.Rotation = 45; line.BackgroundColor3 = C.accent; line.BorderSizePixel = 0; line.Parent = circle
end

local function drawMoveIcon(parent, xPos)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 36, 0, 36); btn.Position = UDim2.new(1, xPos, 0.5, -18)
    btn.BackgroundColor3 = C.panel; btn.Text = ""; btn.AutoButtonColor = false; btn.Parent = parent
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0,6); bc.Parent = btn
    for i=1,4 do
        local dot = Instance.new("Frame"); dot.Size = UDim2.new(0,4,0,4); dot.BackgroundColor3 = C.text; dot.Parent = btn
        local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(1,0); dc.Parent = dot
        if i==1 then dot.Position = UDim2.new(0.5,-2,0.5,-8)
        elseif i==2 then dot.Position = UDim2.new(0.5,-2,0.5,4)
        elseif i==3 then dot.Position = UDim2.new(0.5,-8,0.5,-2)
        elseif i==4 then dot.Position = UDim2.new(0.5,4,0.5,-2) end
    end
end

drawSearchIcon(top_bar, -95)
drawMoveIcon(top_bar, -50)

local pages = {}
local function create_page(name)
    local p = Instance.new("Frame")
    p.Size = UDim2.new(1, 0, 1, -60); p.Position = UDim2.new(0, 0, 0, 60)
    p.BackgroundTransparency = 1; p.Visible = (name == "EXTRACTION"); p.Parent = content
    pages[name] = p
    return p
end

local selected = {}
local function make_row(parent, cat, yPos, side)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(0.5, -25, 0, 44); row.Position = UDim2.new(side == 1 and 0 or 0.5, side == 1 and 20 or 5, 0, yPos)
    row.BackgroundColor3 = C.panel; row.BorderSizePixel = 0; row.Parent = parent
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0,6); rc.Parent = row
    local rs = Instance.new("UIStroke"); rs.Color = C.stroke; rs.Thickness = 1; rs.Parent = row
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1,-60,1,0); lbl.Position = UDim2.new(0,15,0,0); lbl.BackgroundTransparency = 1
    lbl.Text = cat.name; lbl.TextColor3 = C.text; lbl.Font = Enum.Font.Gotham; lbl.TextSize = 13; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = row
    
    local cb = Instance.new("TextButton")
    cb.Size = UDim2.new(0, 36, 0, 20); cb.Position = UDim2.new(1, -50, 0.5, -10)
    cb.BackgroundColor3 = C.stroke; cb.Text = ""; cb.AutoButtonColor = false; cb.Parent = row
    local cbc = Instance.new("UICorner"); cbc.CornerRadius = UDim.new(1,0); cbc.Parent = cb
    
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 16, 0, 16); knob.Position = UDim2.new(0, 2, 0.5, -8)
    knob.BackgroundColor3 = C.sub; knob.Parent = cb
    local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(1,0); kc.Parent = knob
    
    cb.MouseButton1Click:Connect(function()
        if selected[cat.name] then selected[cat.name] = nil else selected[cat.name] = true end
        local on = selected[cat.name] == true
        Tween:Create(cb, TweenInfo.new(0.15), {BackgroundColor3 = on and C.accent or C.stroke}):Play()
        Tween:Create(knob, TweenInfo.new(0.15), {
            Position = on and UDim2.new(0, 18, 0.5, -8) or UDim2.new(0, 2, 0.5, -8),
            BackgroundColor3 = on and C.bg or C.sub
        }):Play()
    end)
end

local function build_headers(parent, text1, text2)
    local h1 = Instance.new("Frame"); h1.Size = UDim2.new(0.5, -25, 0, 34); h1.Position = UDim2.new(0, 20, 0, 15)
    h1.BackgroundColor3 = C.bg; h1.Parent = parent
    local h1c = Instance.new("UICorner"); h1c.CornerRadius = UDim.new(0,4); h1c.Parent = h1
    local h1s = Instance.new("UIStroke"); h1s.Color = C.accent2; h1s.Thickness = 1; h1s.Parent = h1
    local t1 = Instance.new("TextLabel"); t1.Size = UDim2.new(1,-20,1,0); t1.Position = UDim2.new(0,15,0,0)
    t1.Text = text1; t1.BackgroundTransparency = 1; t1.TextColor3 = C.accent2; t1.Font = Enum.Font.GothamBold; t1.TextSize = 12; t1.TextXAlignment = Enum.TextXAlignment.Left; t1.Parent = h1

    local h2 = Instance.new("Frame"); h2.Size = UDim2.new(0.5, -25, 0, 34); h2.Position = UDim2.new(0.5, 5, 0, 15)
    h2.BackgroundColor3 = C.bg; h2.Parent = parent
    local h2c = Instance.new("UICorner"); h2c.CornerRadius = UDim.new(0,4); h2c.Parent = h2
    local h2s = Instance.new("UIStroke"); h2s.Color = C.accent2; h2s.Thickness = 1; h2s.Parent = h2
    local t2 = Instance.new("TextLabel"); t2.Size = UDim2.new(1,-20,1,0); t2.Position = UDim2.new(0,15,0,0)
    t2.Text = text2; t2.BackgroundTransparency = 1; t2.TextColor3 = C.accent2; t2.Font = Enum.Font.GothamBold; t2.TextSize = 12; t2.TextXAlignment = Enum.TextXAlignment.Left; t2.Parent = h2
end

-- Extraction Page
local p_page = create_page("EXTRACTION")
build_headers(p_page, "PRIMARY ASSETS", "SECONDARY ASSETS")
local p_left, p_right = 0, 0
for _, cat in ipairs(CATEGORIES) do
    if cat.group == "Primary" then make_row(p_page, cat, p_left*52 + 60, 1); p_left = p_left + 1
    else make_row(p_page, cat, p_right*52 + 60, 2); p_right = p_right + 1 end
end

-- Script Tools Page
local st_page = create_page("SCRIPT TOOLS")
local function make_feature_btn(parent, text, yPos, clickFn)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -40, 0, 46); btn.Position = UDim2.new(0, 20, 0, yPos)
    btn.BackgroundColor3 = C.panel; btn.Text = "  " .. text
    btn.TextColor3 = C.text; btn.Font = Enum.Font.GothamBold; btn.TextSize = 13; btn.TextXAlignment = Enum.TextXAlignment.Left; btn.AutoButtonColor = false; btn.Parent = parent
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0,6); bc.Parent = btn
    local bs = Instance.new("UIStroke"); bs.Color = C.stroke; bs.Thickness = 1; bs.Parent = btn
    btn.MouseButton1Click:Connect(clickFn)
end

make_feature_btn(st_page, "VIEW SCRIPT SOURCE", 15, function() print("Viewer opened") end)
make_feature_btn(st_page, "DUMP ALL BYTECODE", 71, function()
    local count = 0
    for _,v in ipairs(game:GetDescendants()) do
        if v:IsA("LocalScript") or v:IsA("ModuleScript") then
            writefile(SAVE_DIR .. "BC_" .. safe(v.Name) .. ".txt", getscriptbytecode and getscriptbytecode(v) or "N/A")
            count = count + 1
        end
    end
    print("Dumped " .. count .. " bytecode")
end)
make_feature_btn(st_page, "DECOMPILE ALL SCRIPTS", 127, function()
    local count = 0
    for _,v in ipairs(game:GetDescendants()) do
        if v:IsA("LocalScript") or v:IsA("ModuleScript") then
            writefile(SAVE_DIR .. "SRC_" .. safe(v.Name) .. ".lua", v.Source or "")
            count = count + 1
        end
    end
    print("Decompiled " .. count .. " scripts")
end)
make_feature_btn(st_page, "DUMP STRINGS", 183, function()
    local str = {}
    for _,v in ipairs(game:GetDescendants()) do
        if v:IsA("StringValue") and v.Value ~= "" then table.insert(str, v.Value) end
    end
    writefile(SAVE_DIR .. "Strings.json", HttpSvc:JSONEncode(str))
    print("Dumped " .. #str .. " strings")
end)

-- Player Page
local pt_page = create_page("PLAYER")
make_feature_btn(pt_page, "SPECTATE PLAYER", 15, function() print("Spectating...") end)
make_feature_btn(pt_page, "GRAB AVATAR", 71, function() print("Avatar grabbed") end)
make_feature_btn(pt_page, "KICK SELF", 127, function() lp:Kick("Kicked by Aura Staff") end)
make_feature_btn(pt_page, "REJOIN SERVER", 183, function() game:GetService("TeleportService"):Teleport(game.PlaceId, lp) end)
make_feature_btn(pt_page, "VIEW INVENTORY", 239, function() print("Inventory opened") end)

-- World Page
local w_page = create_page("WORLD")
make_feature_btn(w_page, "CHANGE TIME OF DAY", 15, function() Lighting.TimeOfDay = "14:00:00" end)
make_feature_btn(w_page, "REMOVE FOG", 71, function() Lighting.FogEnd = 100000 end)
make_feature_btn(w_page, "SET NIGHT MODE", 127, function() Lighting.TimeOfDay = "00:00:00" end)
make_feature_btn(w_page, "UNANCHOR ALL PARTS", 183, function() for _,v in ipairs(workspace:GetDescendants()) do if v:IsA("BasePart") then v.Anchored = false end end end)
make_feature_btn(w_page, "ANCHOR ALL PARTS", 239, function() for _,v in ipairs(workspace:GetDescendants()) do if v:IsA("BasePart") then v.Anchored = true end end end)

-- Settings Page
local set_page = create_page("SETTINGS")
make_feature_btn(set_page, "TOGGLE SEPARATED/COMBINED EXPORT", 15, function() print("Toggled mode") end)

-- Footer Controls
local footer = Instance.new("Frame")
footer.Size = UDim2.new(1, 0, 0, 60); footer.Position = UDim2.new(0, 0, 1, -60)
footer.BackgroundColor3 = C.bg; footer.BorderSizePixel = 0; footer.Parent = content
local ft_sep = Instance.new("Frame"); ft_sep.Size = UDim2.new(1,0,0,1); ft_sep.BackgroundColor3 = C.stroke; ft_sep.BorderSizePixel = 0; ft_sep.Parent = footer

local status = Instance.new("TextLabel")
status.Size = UDim2.new(0, 200, 1, 0); status.Position = UDim2.new(0, 20, 0, 0)
status.BackgroundTransparency = 1; status.Text = "SYSTEM READY"
status.TextColor3 = C.accent; status.Font = Enum.Font.GothamBold; status.TextSize = 12; status.TextXAlignment = Enum.TextXAlignment.Left; status.Parent = footer

local btnAll = Instance.new("TextButton")
btnAll.Size = UDim2.new(0, 90, 0, 32); btnAll.Position = UDim2.new(1, -310, 0.5, -16)
btnAll.BackgroundColor3 = C.panel; btnAll.Text = "SELECT ALL"
btnAll.TextColor3 = C.text; btnAll.Font = Enum.Font.GothamBold; btnAll.TextSize = 11; btnAll.AutoButtonColor = false; btnAll.Parent = footer
local bac = Instance.new("UICorner"); bac.CornerRadius = UDim.new(0,4); bac.Parent = btnAll
local bas = Instance.new("UIStroke"); bas.Color = C.stroke; bas.Parent = btnAll

local btnNone = Instance.new("TextButton")
btnNone.Size = UDim2.new(0, 90, 0, 32); btnNone.Position = UDim2.new(1, -215, 0.5, -16)
btnNone.BackgroundColor3 = C.panel; btnNone.Text = "DESELECT"
btnNone.TextColor3 = C.text; btnNone.Font = Enum.Font.GothamBold; btnNone.TextSize = 11; btnNone.AutoButtonColor = false; btnNone.Parent = footer
local bnc = Instance.new("UICorner"); bnc.CornerRadius = UDim.new(0,4); bnc.Parent = btnNone
local bns = Instance.new("UIStroke"); bns.Color = C.stroke; bns.Parent = btnNone

local save = Instance.new("TextButton")
save.Size = UDim2.new(0,120,0,32); save.Position = UDim2.new(1,-115,0.5,-16)
save.BackgroundColor3 = C.accent; save.Text = "EXECUTE"
save.TextColor3 = C.bg; save.Font = Enum.Font.GothamBlack; save.TextSize = 12; save.AutoButtonColor = false; save.Parent = footer
local svc = Instance.new("UICorner"); svc.CornerRadius = UDim.new(0,4); svc.Parent = save

-- Logic
for name, btn in pairs(tab_btns) do
    btn.MouseButton1Click:Connect(function()
        for n, b in pairs(tab_btns) do
            b.BackgroundColor3 = (n == name) and C.panel or C.sidebar
            b.TextColor3 = (n == name) and C.accent or C.sub
        end
        for n, p in pairs(pages) do
            p.Visible = (n == name)
        end
        tab_title.Text = name
    end)
end

btnAll.MouseButton1Click:Connect(function()
    for _, cat in ipairs(CATEGORIES) do selected[cat.name] = true end
end)

btnNone.MouseButton1Click:Connect(function()
    for k in pairs(selected) do selected[k] = nil end
end)

save.MouseButton1Click:Connect(function()
    local picked = 0
    for _ in pairs(selected) do picked = picked + 1 end
    if picked == 0 then status.Text = "NO ASSETS SELECTED"; return end
    status.Text = "EXTRACTING..."
    task.wait()
    
    local total = 0
    for _, cat in ipairs(CATEGORIES) do
        if selected[cat.name] then
            local items = cat.scan()
            local dir = SAVE_DIR .. safe(cat.name) .. "/"
            if not isfolder(dir) then makefolder(dir) end
            for i, it in ipairs(items) do
                local base = dir .. safe(it.label) .. "_" .. i
                if it.class == "Script" or it.class == "LocalScript" or it.class == "ModuleScript" then
                    if it.inst.Source and it.inst.Source ~= "" then writefile(base .. ".lua", it.inst.Source) end
                elseif it.inst then
                    local ok, data = pcall(make_rbxm, it.inst)
                    if ok then writefile(base .. ".rbxm", data) end
                else
                    writefile(base .. ".txt", it.class .. " | " .. it.label .. " | " .. it.id)
                end
            end
            total = total + #items
        end
    end
    status.Text = "SAVED " .. total .. " ASSETS"
end)
