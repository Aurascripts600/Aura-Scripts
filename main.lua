-- AURA SCRIPTS DECOMPILER | Target: Delta/Xeno + Mobile
local Players = game:GetService("Players")
local HttpSvc = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local Tween = game:GetService("TweenService")
local lp = Players.LocalPlayer
local SAVE_DIR = "AuraScripts/" .. lp.Name .. "/"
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

-- ── Categories Logic ─────────────────────────────────────────────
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

-- ── GUI Setup ────────────────────────────────────────────────────
local GUI = Instance.new("ScreenGui")
GUI.Name="AuraScripts"; GUI.ResetOnSpawn=false; GUI.IgnoreGuiInset=true
GUI.DisplayOrder=2000000000; GUI.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
GUI.Parent = lp:FindFirstChildOfClass("PlayerGui") or game:GetService("CoreGui")

local mobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
local W = mobile and math.min(360, workspace.CurrentCamera.ViewportSize.X - 20) or 640
local H = mobile and math.min(460, workspace.CurrentCamera.ViewportSize.Y - 40) or 420

local theme = { bg = Color3.fromRGB(20,20,20), sidebar = Color3.fromRGB(18,18,18), element = Color3.fromRGB(32,32,32), stroke = Color3.fromRGB(45,45,45), text = Color3.fromRGB(180,180,180), accent = Color3.fromRGB(255,255,255) }

local main = Instance.new("Frame")
main.Size = UDim2.new(0,W,0,H); main.Position = UDim2.new(0.5,-W/2,0.5,-H/2)
main.BackgroundColor3 = theme.bg; main.BorderSizePixel = 0; main.Parent = GUI
local mc = Instance.new("UICorner"); mc.CornerRadius = UDim.new(0,10); mc.Parent = main
local ms = Instance.new("UIStroke"); ms.Color = theme.stroke; ms.Thickness = 1.5; ms.Parent = main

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
sidebar.Size = UDim2.new(0, 150, 1, 0); sidebar.BackgroundColor3 = theme.sidebar; sidebar.BorderSizePixel = 0; sidebar.Parent = main
local sc = Instance.new("UICorner"); sc.CornerRadius = UDim.new(0,10); sc.Parent = sidebar
local sep = Instance.new("Frame"); sep.Size = UDim2.new(0,1,1,0); sep.Position = UDim2.new(1,0,0,0); sep.BackgroundColor3 = theme.stroke; sep.BorderSizePixel = 0; sep.Parent = sidebar

local logo = Instance.new("ImageLabel")
logo.Size = UDim2.new(0, 32, 0, 32); logo.Position = UDim2.new(0, 12, 0, 12)
logo.BackgroundTransparency = 1; logo.Image = "rbxassetid://72941474566009"; logo.Parent = sidebar

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1,-50,0,20); title.Position = UDim2.new(0, 50, 0, 10); title.BackgroundTransparency = 1
title.Text = "AURA SCRIPTS"; title.TextColor3 = theme.accent; title.Font = Enum.Font.GothamBold; title.TextSize = 12; title.TextXAlignment = Enum.TextXAlignment.Left; title.Parent = sidebar

local sub = Instance.new("TextLabel")
sub.Size = UDim2.new(1,-50,0,15); sub.Position = UDim2.new(0, 50, 0, 26); sub.BackgroundTransparency = 1
sub.Text = "Decompiler"; sub.TextColor3 = theme.text; sub.Font = Enum.Font.Gotham; sub.TextSize = 10; sub.TextXAlignment = Enum.TextXAlignment.Left; sub.Parent = sidebar

local tabs = {"Primary Assets", "Secondary Assets", "Settings", "Themes"}
local tab_btns = {}
for i = 1, #tabs do
    local tb = Instance.new("TextButton")
    tb.Size = UDim2.new(1, -20, 0, 34); tb.Position = UDim2.new(0, 10, 0, 60 + ((i-1)*40))
    tb.BackgroundColor3 = i == 1 and theme.element or theme.sidebar; tb.AutoButtonColor = false
    tb.Text = "   " .. tabs[i]; tb.TextXAlignment = Enum.TextXAlignment.Left
    tb.TextColor3 = i == 1 and theme.accent or theme.text; tb.Font = Enum.Font.Gotham; tb.TextSize = 11; tb.Parent = sidebar
    local tc = Instance.new("UICorner"); tc.CornerRadius = UDim.new(0,4); tc.Parent = tb
    tab_btns[tabs[i]] = tb
end

local close = Instance.new("TextButton")
close.Size = UDim2.new(1, -20, 0, 34); close.Position = UDim2.new(0, 10, 1, -44)
close.BackgroundColor3 = Color3.fromRGB(50, 30, 30); close.Text = "   ❌   Close Panel"
close.TextColor3 = Color3.fromRGB(255, 100, 100); close.TextXAlignment = Enum.TextXAlignment.Left
close.Font = Enum.Font.GothamBold; close.TextSize = 11; close.AutoButtonColor = false; close.Parent = sidebar
local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0,4); cc.Parent = close
close.MouseButton1Click:Connect(function() GUI:Destroy() end)

-- Content Container
local content = Instance.new("Frame")
content.Size = UDim2.new(1, -150, 1, -40); content.Position = UDim2.new(0, 150, 0, 0)
content.BackgroundTransparency = 1; content.Parent = main

local top_bar = Instance.new("Frame")
top_bar.Size = UDim2.new(1, 0, 0, 45); top_bar.BackgroundTransparency = 1; top_bar.Parent = content
local top_sep = Instance.new("Frame"); top_sep.Size = UDim2.new(1,-20,0,1); top_sep.Position = UDim2.new(0,10,1,-1); top_sep.BackgroundColor3 = theme.stroke; top_sep.BorderSizePixel = 0; top_sep.Parent = top_bar

local tab_title = Instance.new("TextLabel")
tab_title.Size = UDim2.new(0, 150, 0, 40); tab_title.Position = UDim2.new(0, 15, 0, 3); tab_title.BackgroundTransparency = 1
tab_title.Text = "👁  Primary Assets"; tab_title.TextColor3 = theme.accent; tab_title.Font = Enum.Font.GothamBold; tab_title.TextSize = 13; tab_title.TextXAlignment = Enum.TextXAlignment.Left; tab_title.Parent = top_bar

local search_btn = Instance.new("TextButton")
search_btn.Size = UDim2.new(0, 28, 0, 28); search_btn.Position = UDim2.new(1, -75, 0.5, -14)
search_btn.BackgroundColor3 = theme.element; search_btn.Text = "🔍"; search_btn.TextColor3 = theme.text; search_btn.Font = Enum.Font.Gotham; search_btn.TextSize = 14; search_btn.AutoButtonColor = false; search_btn.Parent = top_bar
local sbc = Instance.new("UICorner"); sbc.CornerRadius = UDim.new(0,4); sbc.Parent = search_btn

local move_btn = Instance.new("TextButton")
move_btn.Size = UDim2.new(0, 28, 0, 28); move_btn.Position = UDim2.new(1, -40, 0.5, -14)
move_btn.BackgroundColor3 = theme.element; move_btn.Text = "✥"; move_btn.TextColor3 = theme.text; move_btn.Font = Enum.Font.Gotham; move_btn.TextSize = 16; move_btn.AutoButtonColor = false; move_btn.Parent = top_bar
local mbc = Instance.new("UICorner"); mbc.CornerRadius = UDim.new(0,4); mbc.Parent = move_btn

local pages = {}
local function create_page(name)
    local p = Instance.new("Frame")
    p.Size = UDim2.new(1, 0, 1, -45); p.Position = UDim2.new(0, 0, 0, 45)
    p.BackgroundTransparency = 1; p.Visible = (name == "Primary Assets"); p.Parent = content
    pages[name] = p
    return p
end

local selected = {}; local MAX = 4
local function make_row(parent, cat, yPos)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -20, 0, 38); row.Position = UDim2.new(0, 10, 0, yPos)
    row.BackgroundColor3 = theme.element; row.BorderSizePixel = 0; row.Parent = parent
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0,6); rc.Parent = row
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1,-60,1,0); lbl.Position = UDim2.new(0,12,0,0); lbl.BackgroundTransparency = 1
    lbl.Text = cat.name; lbl.TextColor3 = theme.text; lbl.Font = Enum.Font.Gotham; lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = row
    
    local cb = Instance.new("TextButton")
    cb.Size = UDim2.new(0, 32, 0, 18); cb.Position = UDim2.new(1, -44, 0.5, -9)
    cb.BackgroundColor3 = Color3.fromRGB(45,45,45); cb.Text = ""; cb.AutoButtonColor = false; cb.Parent = row
    local cbc = Instance.new("UICorner"); cbc.CornerRadius = UDim.new(1,0); cbc.Parent = cb
    
    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 14, 0, 14); knob.Position = UDim2.new(0, 2, 0.5, -7)
    knob.BackgroundColor3 = Color3.fromRGB(150,150,150); knob.Parent = cb
    local kc = Instance.new("UICorner"); kc.CornerRadius = UDim.new(1,0); kc.Parent = knob
    
    cb.MouseButton1Click:Connect(function()
        if selected[cat.name] then selected[cat.name] = nil
        else
            local n = 0; for _ in pairs(selected) do n = n + 1 end
            if n >= MAX then return end
            selected[cat.name] = true
        end
        local on = selected[cat.name] == true
        Tween:Create(cb, TweenInfo.new(0.15), {BackgroundColor3 = on and theme.accent or Color3.fromRGB(45,45,45)}):Play()
        Tween:Create(knob, TweenInfo.new(0.15), {
            Position = on and UDim2.new(0, 16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7),
            BackgroundColor3 = on and theme.bg or Color3.fromRGB(150,150,150)
        }):Play()
    end)
end

-- Build Pages
local p_page = create_page("Primary Assets")
local s_page = create_page("Secondary Assets")
local p_count, s_count = 0, 0

local hdr1 = Instance.new("Frame"); hdr1.Size = UDim2.new(0.5, -15, 0, 30); hdr1.Position = UDim2.new(0, 10, 0, 10)
hdr1.BackgroundColor3 = Color3.fromRGB(35,35,35); hdr1.Parent = p_page
local h1c = Instance.new("UICorner"); h1c.CornerRadius = UDim.new(0,6); h1c.Parent = hdr1
local h1t = Instance.new("TextLabel"); h1t.Size = UDim2.new(1,-20,1,0); h1t.Position = UDim2.new(0,10,0,0)
h1t.Text = "👤  Workspace & Models"; h1t.BackgroundTransparency = 1; h1t.TextColor3 = theme.accent; h1t.Font = Enum.Font.GothamBold; h1t.TextSize = 12; h1t.TextXAlignment = Enum.TextXAlignment.Left; h1t.Parent = hdr1

local hdr2 = Instance.new("Frame"); hdr2.Size = UDim2.new(0.5, -15, 0, 30); hdr2.Position = UDim2.new(0.5, 5, 0, 10)
hdr2.BackgroundColor3 = Color3.fromRGB(35,35,35); hdr2.Parent = p_page
local h2c = Instance.new("UICorner"); h2c.CornerRadius = UDim.new(0,6); h2c.Parent = hdr2
local h2t = Instance.new("TextLabel"); h2t.Size = UDim2.new(1,-20,1,0); h2t.Position = UDim2.new(0,10,0,0)
h2t.Text = "📜  Scripts & Logic"; h2t.BackgroundTransparency = 1; h2t.TextColor3 = theme.accent; h2t.Font = Enum.Font.GothamBold; h2t.TextSize = 12; h2t.TextXAlignment = Enum.TextXAlignment.Left; h2t.Parent = hdr2

for _, cat in ipairs(CATEGORIES) do
    if cat.group == "Primary" then
        if cat.name == "Buildings" or cat.name == "Terrain" or cat.name == "Models" or cat.name == "MeshParts" then
            make_row(p_page, cat, p_count*46 + 50); p_count = p_count + 1
            local row = p_page:GetChildren()[#p_page:GetChildren()]; row.Size = UDim2.new(0.5, -15, 0, 38); row.Position = UDim2.new(0, 10, 0, p_count*46 + 50)
        elseif cat.name == "Scripts" then
            make_row(p_page, cat, s_count*46 + 50); s_count = s_count + 1
            local row = p_page:GetChildren()[#p_page:GetChildren()]; row.Size = UDim2.new(0.5, -15, 0, 38); row.Position = UDim2.new(0.5, 5, 0, s_count*46 + 50)
        end
    end
end

local s_page_hdr = Instance.new("Frame"); s_page_hdr.Size = UDim2.new(1, -20, 0, 30); s_page_hdr.Position = UDim2.new(0, 10, 0, 10)
s_page_hdr.BackgroundColor3 = Color3.fromRGB(35,35,35); s_page_hdr.Parent = s_page
local shc = Instance.new("UICorner"); shc.CornerRadius = UDim.new(0,6); shc.Parent = s_page_hdr
local sht = Instance.new("TextLabel"); sht.Size = UDim2.new(1,-20,1,0); sht.Position = UDim2.new(0,10,0,0)
sht.Text = "📦  Media & Effects"; sht.BackgroundTransparency = 1; sht.TextColor3 = theme.accent; sht.Font = Enum.Font.GothamBold; sht.TextSize = 12; sht.TextXAlignment = Enum.TextXAlignment.Left; sht.Parent = s_page_hdr

local s_idx = 0
for _, cat in ipairs(CATEGORIES) do
    if cat.group == "Secondary" then
        make_row(s_page, cat, s_idx*46 + 50); s_idx = s_idx + 1
        local row = s_page:GetChildren()[#s_page:GetChildren()]; row.Size = UDim2.new(0.5, -15, 0, 38)
        row.Position = UDim2.new(s_idx % 2 == 0 and 0 or 0.5, s_idx % 2 == 0 and 10 or 5, 0, math.floor((s_idx-1)/2)*46 + 50)
    end
end

local set_page = create_page("Settings")
local function make_setting(text, yPos)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -20, 0, 38); row.Position = UDim2.new(0, 10, 0, yPos)
    row.BackgroundColor3 = theme.element; row.Parent = set_page
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0,6); rc.Parent = row
    local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.new(1,-40,1,0); lbl.Position = UDim2.new(0,12,0,0); lbl.BackgroundTransparency = 1
    lbl.Text = text; lbl.TextColor3 = theme.text; lbl.Font = Enum.Font.Gotham; lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = row
end
make_setting("Auto Save", 10)
make_setting("Remember Last Session", 56)
make_setting("Confirm Before Closing", 102)

local th_page = create_page("Themes")
local colors = {
    {name="Default (Dark)", c=Color3.fromRGB(20,20,20)},
    {name="Midnight (Blue)", c=Color3.fromRGB(15,20,35)},
    {name="Crimson (Red)", c=Color3.fromRGB(35,15,15)},
    {name="Forest (Green)", c=Color3.fromRGB(15,30,20)}
}
for i = 1, #colors do
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -20, 0, 38); btn.Position = UDim2.new(0, 10, 0, (i-1)*46 + 10)
    btn.BackgroundColor3 = theme.element; btn.Text = "   " .. colors[i].name
    btn.TextColor3 = theme.text; btn.Font = Enum.Font.Gotham; btn.TextSize = 12
    btn.TextXAlignment = Enum.TextXAlignment.Left; btn.AutoButtonColor = false; btn.Parent = th_page
    local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0,6); rc.Parent = btn
    local swatch = Instance.new("Frame"); swatch.Size = UDim2.new(0, 16, 0, 16); swatch.Position = UDim2.new(1, -28, 0.5, -8); swatch.BackgroundColor3 = colors[i].c; swatch.Parent = btn
    local swc = Instance.new("UICorner"); swc.CornerRadius = UDim.new(0,4); swc.Parent = swatch
    btn.MouseButton1Click:Connect(function()
        main.BackgroundColor3 = colors[i].c
    end)
end

local footer = Instance.new("Frame")
footer.Size = UDim2.new(1, 0, 0, 40); footer.Position = UDim2.new(0, 0, 1, -40)
footer.BackgroundColor3 = theme.bg; footer.BorderSizePixel = 0; footer.Parent = content
local ft_sep = Instance.new("Frame"); ft_sep.Size = UDim2.new(1,0,0,1); ft_sep.BackgroundColor3 = theme.stroke; ft_sep.BorderSizePixel = 0; ft_sep.Parent = footer

local status = Instance.new("TextLabel")
status.Size = UDim2.new(0, 200, 1, 0); status.Position = UDim2.new(0, 15, 0, 0)
status.BackgroundTransparency = 1; status.Text = "Ready"
status.TextColor3 = theme.text; status.Font = Enum.Font.Gotham; status.TextSize = 11; status.TextXAlignment = Enum.TextXAlignment.Left; status.Parent = footer

local save = Instance.new("TextButton")
save.Size = UDim2.new(0,100,0,26); save.Position = UDim2.new(1,-115,0.5,-13)
save.BackgroundColor3 = theme.accent; save.Text = "Decompile"
save.TextColor3 = theme.bg; save.Font = Enum.Font.GothamBold; save.TextSize = 11; save.AutoButtonColor = false; save.Parent = footer
local svc = Instance.new("UICorner"); svc.CornerRadius = UDim.new(0,4); svc.Parent = save

for name, btn in pairs(tab_btns) do
    btn.MouseButton1Click:Connect(function()
        for n, b in pairs(tab_btns) do
            b.BackgroundColor3 = (n == name) and theme.element or theme.sidebar
            b.TextColor3 = (n == name) and theme.accent or theme.text
        end
        for n, p in pairs(pages) do
            p.Visible = (n == name)
        end
        tab_title.Text = "👁  " .. name
    end)
end

save.MouseButton1Click:Connect(function()
    local picked = {}
    for n in pairs(selected) do picked[#picked+1] = n end
    if #picked == 0 then status.Text = "Please select a category"; return end
    status.Text = "Extracting..."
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
    status.Text = "Saved " .. total .. " assets"
end)
