-- AURA SCRIPTS | STAFF EDITION | PREMIUM CUSTOM FRAMEWORK
local Players = game:GetService("Players")
local HttpSvc = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local Tween = game:GetService("TweenService")
local RunSvc = game:GetService("RunService")
local Stats = game:GetService("Stats")
local lp = Players.LocalPlayer
local SAVE_DIR = "AuraStaff/" .. lp.Name .. "/"
if not isfolder(SAVE_DIR) then makefolder(SAVE_DIR) end

-- ── Custom Themes ────────────────────────────────────────────────
local Themes = {
    ["Default Dark"] = {bg = Color3.fromRGB(18,18,18), panel = Color3.fromRGB(24,24,24), sidebar = Color3.fromRGB(12,12,12), accent = Color3.fromRGB(255,255,255), text = Color3.fromRGB(200,200,200), sub = Color3.fromRGB(120,120,120), red = Color3.fromRGB(220,50,50)},
    ["Midnight"] = {bg = Color3.fromRGB(15,18,25), panel = Color3.fromRGB(20,25,35), sidebar = Color3.fromRGB(10,12,18), accent = Color3.fromRGB(100,150,255), text = Color3.fromRGB(180,190,210), sub = Color3.fromRGB(100,110,130), red = Color3.fromRGB(200,50,80)},
    ["Crimson"] = {bg = Color3.fromRGB(25,15,15), panel = Color3.fromRGB(35,20,20), sidebar = Color3.fromRGB(15,10,10), accent = Color3.fromRGB(255,100,100), text = Color3.fromRGB(210,180,180), sub = Color3.fromRGB(130,100,100), red = Color3.fromRGB(255,50,50)},
    ["AMOLED"] = {bg = Color3.fromRGB(0,0,0), panel = Color3.fromRGB(10,10,10), sidebar = Color3.fromRGB(0,0,0), accent = Color3.fromRGB(0,255,150), text = Color3.fromRGB(200,200,200), sub = Color3.fromRGB(80,80,80), red = Color3.fromRGB(255,0,0)}
}
local currentTheme = Themes["Default Dark"]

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

-- ── UI Framework Setup ───────────────────────────────────────────
local GUI = Instance.new("ScreenGui")
GUI.Name="AuraStaffPro"; GUI.ResetOnSpawn=false; GUI.IgnoreGuiInset=true; GUI.DisplayOrder=2000000000; GUI.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
GUI.Parent = lp:FindFirstChildOfClass("PlayerGui") or game:GetService("CoreGui")

local mobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
local W, H = mobile and math.min(400, workspace.CurrentCamera.ViewportSize.X - 20) or 720, mobile and math.min(500, workspace.CurrentCamera.ViewportSize.Y - 40) or 480

-- Main Container
local main = Instance.new("Frame")
main.Size = UDim2.new(0,W,0,H); main.Position = UDim2.new(0.5,-W/2,0.5,-H/2)
main.BackgroundColor3 = currentTheme.bg; main.BorderSizePixel = 0; main.Parent = GUI
local mc = Instance.new("UICorner"); mc.CornerRadius = UDim.new(0,12); mc.Parent = main
local ms = Instance.new("UIStroke"); ms.Color = currentTheme.panel; ms.Thickness = 2; ms.Parent = main

-- Drop Shadow Effect
local shadow = Instance.new("ImageLabel")
shadow.Size = UDim2.new(1, 20, 1, 20); shadow.Position = UDim2.new(0, -10, 0, -10)
shadow.BackgroundTransparency = 1; shadow.Image = "rbxassetid://1316045217"; shadow.ImageColor3 = Color3.new(0,0,0); shadow.ImageTransparency = 0.7; shadow.ScaleType = Enum.ScaleType.Slice; shadow.SliceCenter = Rect.new(10,10,118,118); shadow.ZIndex = -1; shadow.Parent = main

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
sidebar.Size = UDim2.new(0, 170, 1, 0); sidebar.BackgroundColor3 = currentTheme.sidebar; sidebar.BorderSizePixel = 0; sidebar.Parent = main
local sc = Instance.new("UICorner"); sc.CornerRadius = UDim.new(0,12); sc.Parent = sidebar

local logo = Instance.new("TextLabel")
logo.Size = UDim2.new(0, 40, 0, 40); logo.Position = UDim2.new(0, 15, 0, 15)
logo.BackgroundColor3 = currentTheme.accent; logo.Text = "AS"; logo.TextColor3 = currentTheme.bg
logo.Font = Enum.Font.GothamBlack; logo.TextSize = 20; logo.Parent = sidebar
local lc = Instance.new("UICorner"); lc.CornerRadius = UDim.new(0,10); lc.Parent = logo

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1,-60,0,20); title.Position = UDim2.new(0, 62, 0, 16); title.BackgroundTransparency = 1
title.Text = "AURA STAFF"; title.TextColor3 = currentTheme.accent; title.Font = Enum.Font.GothamBold; title.TextSize = 15; title.TextXAlignment = Enum.TextXAlignment.Left; title.Parent = sidebar

local sub = Instance.new("TextLabel")
sub.Size = UDim2.new(1,-60,0,15); sub.Position = UDim2.new(0, 62, 0, 36); sub.BackgroundTransparency = 1
sub.Text = "PRO TOOLKIT"; sub.TextColor3 = currentTheme.sub; sub.Font = Enum.Font.GothamBold; sub.TextSize = 10; sub.TextXAlignment = Enum.TextXAlignment.Left; sub.Parent = sidebar

local tabs = {"Extraction", "Script Tools", "Player Tools", "World", "Settings"}
local tab_btns = {}
local tab_icons = {"📦", "📜", "👤", "🌍", "⚙️"}

for i = 1, #tabs do
    local tb = Instance.new("TextButton")
    tb.Size = UDim2.new(1, -30, 0, 38); tb.Position = UDim2.new(0, 15, 0, 70 + ((i-1)*44))
    tb.BackgroundColor3 = i == 1 and currentTheme.panel or currentTheme.sidebar; tb.AutoButtonColor = false
    tb.Text = "  " .. tab_icons[i] .. "   " .. tabs[i]; tb.TextXAlignment = Enum.TextXAlignment.Left
    tb.TextColor3 = i == 1 and currentTheme.accent or currentTheme.sub; tb.Font = Enum.Font.GothamBold; tb.TextSize = 12; tb.Parent = sidebar
    local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(0,8); tc.Parent = tb
    tab_btns[tabs[i]] = tb
end

local close = Instance.new("TextButton")
close.Size = UDim2.new(1, -30, 0, 38); close.Position = UDim2.new(0, 15, 1, -55)
close.BackgroundColor3 = currentTheme.red; close.Text = "   ❌   Close"
close.TextColor3 = currentTheme.accent; close.TextXAlignment = Enum.TextXAlignment.Left
close.Font = Enum.Font.GothamBold; close.TextSize = 12; close.AutoButtonColor = false; close.Parent = sidebar
local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0,8); cc.Parent = close
close.MouseButton1Click:Connect(function() GUI:Destroy() end)

-- Content Container
local content = Instance.new("Frame")
content.Size = UDim2.new(1, -170, 1, -60); content.Position = UDim2.new(0, 170, 0, 0)
content.BackgroundTransparency = 1; content.Parent = main

-- Top Bar
local top_bar = Instance.new("Frame")
top_bar.Size = UDim2.new(1, 0, 0, 60); top_bar.BackgroundTransparency = 1; top_bar.Parent = content
local top_sep = Instance.new("Frame"); top_sep.Size = UDim2.new(1,-30,0,1); top_sep.Position = UDim2.new(0,15,1,-1); top_sep.BackgroundColor3 = currentTheme.panel; top_sep.BorderSizePixel = 0; top_sep.Parent = top_bar

local tab_title = Instance.new("TextLabel")
tab_title.Size = UDim2.new(0, 200, 0, 40); tab_title.Position = UDim2.new(0, 20, 0, 10); tab_title.BackgroundTransparency = 1
tab_title.Text = "📦  Extraction"; tab_title.TextColor3 = currentTheme.accent; tab_title.Font = Enum.Font.GothamBold; tab_title.TextSize = 16; tab_title.TextXAlignment = Enum.TextXAlignment.Left; tab_title.Parent = top_bar

local search_btn = Instance.new("TextButton")
search_btn.Size = UDim2.new(0, 34, 0, 34); search_btn.Position = UDim2.new(1, -90, 0.5, -17)
search_btn.BackgroundColor3 = currentTheme.panel; search_btn.Text = "🔍"; search_btn.TextColor3 = currentTheme.text; search_btn.Font = Enum.Font.Gotham; search_btn.TextSize = 16; search_btn.AutoButtonColor = false; search_btn.Parent = top_bar
local sbc = Instance.new("UICorner"); sbc.CornerRadius = UDim.new(0,8); sbc.Parent = search_btn

local move_btn = Instance.new("TextButton")
move_btn.Size = UDim2.new(0, 34, 0, 34); move_btn.Position = UDim2.new(1, -50, 0.5, -17)
move_btn.BackgroundColor3 = currentTheme.panel; move_btn.Text = "✥"; move_btn.TextColor3 = currentTheme.text; move_btn.Font = Enum.Font.Gotham; move_btn.TextSize = 20; move_btn.AutoButtonColor = false; move_btn.Parent = top_bar
local mbc = Instance.new("UICorner"); mbc.CornerRadius = UDim.new(0,8); mbc.Parent = move_btn

-- Pages Setup
local pages = {}
local function create_page(name)
    local p = Instance.new("Frame")
    p.Size = UDim2.new(1, 0, 1, -60); p.Position = UDim2.new(0, 0, 0, 60)
    p.BackgroundTransparency = 1; p.Visible = (name == "Extraction"); p.Parent = content
    pages[name] = p
    return p
end

local selected = {}
local function make_row(parent, cat, yPos, side)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(0.5, -22, 0, 44); row.Position = UDim2.new(side == 1 and 0 or 0.5, side == 1 and 15 or 5, 0, yPos)
    row.BackgroundColor3 = currentTheme.panel; row.BorderSizePixel = 0; row.Parent = parent
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0,8); rc.Parent = row
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1,-60,1,0); lbl.Position = UDim2.new(0,15,0,0); lbl.BackgroundTransparency = 1
    lbl.Text = cat.name; lbl.TextColor3 = currentTheme.text; lbl.Font = Enum.Font.Gotham; lbl.TextSize = 13; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = row
    
    local cb = Instance.new("TextButton")
    cb.Size = UDim2.new(0, 38, 0, 22); cb.Position = UDim2.new(1, -52, 0.5, -11)
    cb.BackgroundColor3 = Color3.fromRGB(45,45,45); cb.Text = ""; cb.AutoButtonColor = false; cb.Parent = row
    local cbc = Instance.new("UICorner"); cbc.CornerRadius = UDim.new(1,0); cbc.Parent = cb
    
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 18, 0, 18); knob.Position = UDim2.new(0, 2, 0.5, -9)
    knob.BackgroundColor3 = currentTheme.sub; knob.Parent = cb
    local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(1,0); kc.Parent = knob
    
    cb.MouseButton1Click:Connect(function()
        if selected[cat.name] then selected[cat.name] = nil else selected[cat.name] = true end
        local on = selected[cat.name] == true
        Tween:Create(cb, TweenInfo.new(0.15), {BackgroundColor3 = on and currentTheme.accent or Color3.fromRGB(45,45,45)}):Play()
        Tween:Create(knob, TweenInfo.new(0.15), {
            Position = on and UDim2.new(0, 18, 0.5, -9) or UDim2.new(0, 2, 0.5, -9),
            BackgroundColor3 = on and currentTheme.bg or currentTheme.sub
        }):Play()
    end)
end

local function build_headers(parent, text1, text2)
    local h1 = Instance.new("Frame"); h1.Size = UDim2.new(0.5, -22, 0, 34); h1.Position = UDim2.new(0, 15, 0, 10)
    h1.BackgroundColor3 = currentTheme.panel; h1.Parent = parent
    local h1c = Instance.new("UICorner"); h1c.CornerRadius = UDim.new(0,8); h1c.Parent = h1
    local t1 = Instance.new("TextLabel"); t1.Size = UDim2.new(1,-20,1,0); t1.Position = UDim2.new(0,15,0,0)
    t1.Text = text1; t1.BackgroundTransparency = 1; t1.TextColor3 = currentTheme.accent; t1.Font = Enum.Font.GothamBold; t1.TextSize = 13; t1.TextXAlignment = Enum.TextXAlignment.Left; t1.Parent = h1

    local h2 = Instance.new("Frame"); h2.Size = UDim2.new(0.5, -22, 0, 34); h2.Position = UDim2.new(0.5, 5, 0, 10)
    h2.BackgroundColor3 = currentTheme.panel; h2.Parent = parent
    local h2c = Instance.new("UICorner"); h2c.CornerRadius = UDim.new(0,8); h2c.Parent = h2
    local t2 = Instance.new("TextLabel"); t2.Size = UDim2.new(1,-20,1,0); t2.Position = UDim2.new(0,15,0,0)
    t2.Text = text2; t2.BackgroundTransparency = 1; t2.TextColor3 = currentTheme.accent; t2.Font = Enum.Font.GothamBold; t2.TextSize = 13; t2.TextXAlignment = Enum.TextXAlignment.Left; t2.Parent = h2
end

-- ── Build Extraction Page ────────────────────────────────────────
local p_page = create_page("Extraction")
build_headers(p_page, "👤  Workspace", "✨  Assets")
local p_left, p_right = 0, 0
for _, cat in ipairs(CATEGORIES) do
    if cat.group == "Primary" then make_row(p_page, cat, p_left*52 + 54, 1); p_left = p_left + 1
    else make_row(p_page, cat, p_right*52 + 54, 2); p_right = p_right + 1 end
end

-- ── Build Script Tools Page ──────────────────────────────────────
local st_page = create_page("Script Tools")
local script_header = Instance.new("TextLabel")
script_header.Size = UDim2.new(1, -30, 0, 34); script_header.Position = UDim2.new(0, 15, 0, 10)
script_header.BackgroundColor3 = currentTheme.panel; script_header.Text = "📜  Script Utilities"
script_header.TextColor3 = currentTheme.accent; script_header.Font = Enum.Font.GothamBold; script_header.TextSize = 13; script_header.TextXAlignment = Enum.TextXAlignment.Left; script_header.Parent = st_page
local shc = Instance.new("UICorner"); shc.CornerRadius = UDim.new(0,8); shc.Parent = script_header
local shp = Instance.new("UIPadding"); shp.PaddingLeft = UDim.new(0,15); shp.Parent = script_header

local function make_feature_btn(text, yPos, clickFn)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -30, 0, 44); btn.Position = UDim2.new(0, 15, 0, yPos)
    btn.BackgroundColor3 = currentTheme.panel; btn.Text = "  " .. text
    btn.TextColor3 = currentTheme.text; btn.Font = Enum.Font.Gotham; btn.TextSize = 13; btn.TextXAlignment = Enum.TextXAlignment.Left; btn.AutoButtonColor = false; btn.Parent = st_page
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0,8); bc.Parent = btn
    btn.MouseButton1Click:Connect(clickFn)
    return btn
end

local scriptViewer = make_feature_btn("🔍  View Script Source", 54, function()
    -- Placeholder for Script Viewer
end)

local bytecodeBtn = make_feature_btn("💾  Dump All Bytecode", 106, function()
    local count = 0
    for _,v in ipairs(game:GetDescendants()) do
        if v:IsA("LocalScript") or v:IsA("ModuleScript") then
            local bytecode = getscriptbytecode and getscriptbytecode(v) or "Bytecode not supported"
            writefile(SAVE_DIR .. "Bytecode_" .. safe(v.Name) .. ".txt", bytecode)
            count = count + 1
        end
    end
    print("Dumped " .. count .. " scripts")
end)

local decompileBtn = make_feature_btn("📜  Decompile All LocalScripts", 158, function()
    local count = 0
    for _,v in ipairs(game:GetDescendants()) do
        if v:IsA("LocalScript") or v:IsA("ModuleScript") then
            local src = v.Source or ""
            writefile(SAVE_DIR .. "Source_" .. safe(v.Name) .. ".lua", src)
            count = count + 1
        end
    end
    print("Decompiled " .. count .. " scripts")
end)

local stringDumpBtn = make_feature_btn("🔤  Dump String References", 210, function()
    local strings = {}
    for _,v in ipairs(game:GetDescendants()) do
        if v:IsA("StringValue") and v.Value ~= "" then
            table.insert(strings, v.Value)
        end
    end
    writefile(SAVE_DIR .. "Strings.json", HttpSvc:JSONEncode(strings))
    print("Dumped " .. #strings .. " strings")
end)

-- ── Build Player Tools Page ──────────────────────────────────────
local pt_page = create_page("Player Tools")

local function make_player_btn(text, yPos, clickFn)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0.5, -22, 0, 44); btn.Position = UDim2.new(yPos % 2 == 0 and 0 or 0.5, yPos % 2 == 0 and 15 or 5, 0, math.floor(yPos/2)*52 + 10)
    btn.BackgroundColor3 = currentTheme.panel; btn.Text = "  " .. text
    btn.TextColor3 = currentTheme.text; btn.Font = Enum.Font.Gotham; btn.TextSize = 13; btn.TextXAlignment = Enum.TextXAlignment.Left; btn.AutoButtonColor = false; btn.Parent = pt_page
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0,8); bc.Parent = btn
    btn.MouseButton1Click:Connect(clickFn)
end

make_player_btn("👁  Spectate Player", 0, function() print("Spectating...") end)
make_player_btn("📸  Grab Avatar", 1, function() print("Grabbing avatar...") end)
make_player_btn("🛡️  Kick Player", 2, function() print("Kicking...") end)
make_player_btn("🔨  Ban Player", 3, function() print("Banning...") end)
make_player_btn("🎒  View Inventory", 4, function() print("Viewing inventory...") end)
make_player_btn("📊  Player Stats", 5, function() print("Loading stats...") end)

-- ── Build World Page ─────────────────────────────────────────────
local w_page = create_page("World")

local function make_world_btn(text, yPos, clickFn)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -30, 0, 44); btn.Position = UDim2.new(0, 15, 0, yPos)
    btn.BackgroundColor3 = currentTheme.panel; btn.Text = "  " .. text
    btn.TextColor3 = currentTheme.text; btn.Font = Enum.Font.Gotham; btn.TextSize = 13; btn.TextXAlignment = Enum.TextXAlignment.Left; btn.AutoButtonColor = false; btn.Parent = w_page
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0,8); bc.Parent = btn
    btn.MouseButton1Click:Connect(clickFn)
end

make_world_btn("☀️  Change Time of Day", 10, function() 
    game:GetService("Lighting").TimeOfDay = "14:00:00"
end)
make_world_btn("🌫️  Remove Fog", 64, function() 
    game:GetService("Lighting").FogEnd = 100000
end)
make_world_btn("🌙  Set Night Mode", 118, function() 
    game:GetService("Lighting").TimeOfDay = "00:00:00"
end)
make_world_btn("💥  Break All Parts", 172, function() 
    for _,v in ipairs(workspace:GetDescendants()) do
        if v:IsA("BasePart") then v.Anchored = false end
    end
end)
make_world_btn("🧱  Anchor All Parts", 226, function() 
    for _,v in ipairs(workspace:GetDescendants()) do
        if v:IsA("BasePart") then v.Anchored = true end
    end
end)

-- ── Build Settings Page ──────────────────────────────────────────
local set_page = create_page("Settings")

-- Save Mode
local modeRow = Instance.new("Frame")
modeRow.Size = UDim2.new(1, -30, 0, 44); modeRow.Position = UDim2.new(0, 15, 0, 10)
modeRow.BackgroundColor3 = currentTheme.panel; modeRow.Parent = set_page
local mrc = Instance.new("UICorner"); mrc.CornerRadius = UDim.new(0,8); mrc.Parent = modeRow
local mlbl = Instance.new("TextLabel"); mlbl.Size = UDim2.new(1,-150,1,0); mlbl.Position = UDim2.new(0,15,0,0); mlbl.BackgroundTransparency = 1
mlbl.Text = "Export Format"; mlbl.TextColor3 = currentTheme.text; mlbl.Font = Enum.Font.Gotham; mlbl.TextSize = 13; mlbl.TextXAlignment = Enum.TextXAlignment.Left; mlbl.Parent = modeRow

local modeBtn = Instance.new("TextButton")
modeBtn.Size = UDim2.new(0, 120, 0, 28); modeBtn.Position = UDim2.new(1, -135, 0.5, -14)
modeBtn.BackgroundColor3 = currentTheme.panel; modeBtn.Text = "Separated"
modeBtn.TextColor3 = currentTheme.accent; modeBtn.Font = Enum.Font.GothamBold; modeBtn.TextSize = 12; modeBtn.AutoButtonColor = false; modeBtn.Parent = modeRow
local mbc2 = Instance.new("UICorner"); mbc2.CornerRadius = UDim.new(0,6); mbc2.Parent = modeBtn

modeBtn.MouseButton1Click:Connect(function()
    if saveMode == "Separated" then
        saveMode = "Combined"
        modeBtn.Text = "Single File"
    else
        saveMode = "Separated"
        modeBtn.Text = "Separated"
    end
end)

-- ── Footer Controls ──────────────────────────────────────────────
local footer = Instance.new("Frame")
footer.Size = UDim2.new(1, 0, 0, 60); footer.Position = UDim2.new(0, 0, 1, -60)
footer.BackgroundColor3 = currentTheme.bg; footer.BorderSizePixel = 0; footer.Parent = content
local ft_sep = Instance.new("Frame"); ft_sep.Size = UDim2.new(1,0,0,1); ft_sep.BackgroundColor3 = currentTheme.panel; ft_sep.BorderSizePixel = 0; ft_sep.Parent = footer

local status = Instance.new("TextLabel")
status.Size = UDim2.new(0, 200, 1, 0); status.Position = UDim2.new(0, 20, 0, 0)
status.BackgroundTransparency = 1; status.Text = "Ready"
status.TextColor3 = currentTheme.text; status.Font = Enum.Font.GothamBold; status.TextSize = 12; status.TextXAlignment = Enum.TextXAlignment.Left; status.Parent = footer

local btnAll = Instance.new("TextButton")
btnAll.Size = UDim2.new(0, 85, 0, 30); btnAll.Position = UDim2.new(1, -290, 0.5, -15)
btnAll.BackgroundColor3 = currentTheme.panel; btnAll.Text = "Select All"
btnAll.TextColor3 = currentTheme.accent; btnAll.Font = Enum.Font.GothamBold; btnAll.TextSize = 12; btnAll.AutoButtonColor = false; btnAll.Parent = footer
local bac = Instance.new("UICorner"); bac.CornerRadius = UDim.new(0,6); bac.Parent = btnAll

local btnNone = Instance.new("TextButton")
btnNone.Size = UDim2.new(0, 85, 0, 30); btnNone.Position = UDim2.new(1, -200, 0.5, -15)
btnNone.BackgroundColor3 = currentTheme.panel; btnNone.Text = "Deselect"
btnNone.TextColor3 = currentTheme.text; btnNone.Font = Enum.Font.GothamBold; btnNone.TextSize = 12; btnNone.AutoButtonColor = false; btnNone.Parent = footer
local bnc = Instance.new("UICorner"); bnc.CornerRadius = UDim.new(0,6); bnc.Parent = btnNone

local save = Instance.new("TextButton")
save.Size = UDim2.new(0,110,0,30); save.Position = UDim2.new(1,-110,0.5,-15)
save.BackgroundColor3 = currentTheme.accent; save.Text = "Extract"
save.TextColor3 = currentTheme.bg; save.Font = Enum.Font.GothamBold; save.TextSize = 12; save.AutoButtonColor = false; save.Parent = footer
local svc = Instance.new("UICorner"); svc.CornerRadius = UDim.new(0,6); svc.Parent = save

-- ── Logic ────────────────────────────────────────────────────────
for name, btn in pairs(tab_btns) do
    btn.MouseButton1Click:Connect(function()
        for n, b in pairs(tab_btns) do
            b.BackgroundColor3 = (n == name) and currentTheme.panel or currentTheme.sidebar
            b.TextColor3 = (n == name) and currentTheme.accent or currentTheme.sub
        end
        for n, p in pairs(pages) do
            p.Visible = (n == name)
        end
        tab_title.Text = "  " .. name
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
    if picked == 0 then status.Text = "Please select assets"; return end
    status.Text = "Extracting..."
    task.wait()
    
    local total = 0
    if saveMode == "Separated" then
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
    else
        local master = Instance.new("Model")
        master.Name = "AuraExport"
        for _, cat in ipairs(CATEGORIES) do
            if selected[cat.name] then
                local catMod = Instance.new("Model")
                catMod.Name = cat.name
                catMod.Parent = master
                local items = cat.scan()
                for _, it in ipairs(items) do
                    if it.inst then
                        local clone = it.inst:Clone()
                        clone.Parent = catMod
                        total = total + 1
                    end
                end
            end
        end
        local ok, data = pcall(make_rbxm, master)
        if ok then writefile(SAVE_DIR .. "AuraExport_Master.rbxm", data) end
        master:Destroy()
    end
    status.Text = "Saved " .. total .. " assets"
end)
