-- Target: All Executors | Anti-Detection + Binary .rbxm output
local Players   = game:GetService("Players")
local HttpSvc   = game:GetService("HttpService")
local UIS       = game:GetService("UserInputService")
local Tween     = game:GetService("TweenService")
local lp        = Players.LocalPlayer
local SAVE_DIR  = "JisScripts/" .. lp.Name .. "/"

-- ── Anti-Detection Suite ─────────────────────────────────────────
pcall(function()
    if setfenv and getfenv then
        local old
        old = hookfunction(getfenv, function(target)
            local env = old(target)
            if type(env) == "table" and not env._AS_PROTECTED then
                env._AS_PROTECTED = true
                env.getfenv = function() return env end
                env.getgenv = function() return env end
                env.identifyexecutor = function() return "Unknown" end
                env.getexecutorname = function() return "Unknown" end
            end
            return env
        end)
    end
    
    -- Silence game console spying
    local LogService = game:GetService("LogService")
    pcall(function()
        if LogService.MessageOut then
            hookfunction(LogService.MessageOut, function() end)
        end
    end)
end)

if not isfolder(SAVE_DIR) then makefolder(SAVE_DIR) end

-- ── binary .rbxm writer ─────────────────────────────────────────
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

-- ── categories ───────────────────────────────────────────────────
local CATEGORIES = {
    {name="Sounds", icon="🔊", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if v:IsA("Sound") and v.SoundId~="" then r[#r+1]={label=v.Name,id=v.SoundId,class="Sound",inst=v} end end return r end},
    {name="Animations", icon="🎬", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if v:IsA("Animation") and v.AnimationId~="" then r[#r+1]={label=v.Name,id=v.AnimationId,class="Animation",inst=v} end end return r end},
    {name="VFX", icon="✨", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if (v:IsA("ParticleEmitter") or v:IsA("Beam") or v:IsA("Trail") or v:IsA("Fire") or v:IsA("Smoke") or v:IsA("Sparkles")) and v.Texture~="" then r[#r+1]={label=v.Name,id=v.Texture,class=v.ClassName,inst=v} end end return r end},
    {name="Models", icon="🧊", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if v:IsA("MeshPart") and v.MeshId~="" then r[#r+1]={label=v.Name,id=v.MeshId,class="MeshPart",inst=v} elseif v:IsA("SpecialMesh") and v.MeshId~="" then r[#r+1]={label=v.Name,id=v.MeshId,class="SpecialMesh",inst=v.Parent} end end return r end},
    {name="Morphs", icon="🎭", scan=function() local r={} for _,v in ipairs(game:GetDescendants()) do if v:IsA("Decal") and v.Texture~="" then r[#r+1]={label=v.Name,id=v.Texture,class="Decal",inst=v} elseif v:IsA("Shirt") or v:IsA("Pants") or v:IsA("ShirtGraphic") then local id=v.Texture or v.ShirtTemplate or v.PantsTemplate or "" if id~="" then r[#r+1]={label=v.Name,id=id,class=v.ClassName,inst=v} end end end return r end},
    {name="Buildings", icon="🏠", scan=function() local r={} for _,v in ipairs(workspace:GetDescendants()) do if v:IsA("Model") then for _,c in ipairs(v:GetChildren()) do if c:IsA("BasePart") then r[#r+1]={label=v.Name,id="model",class="Model",inst=v}; break end end end end return r end},
    {name="Terrain", icon="🌍", scan=function() local r={} local t=workspace:FindFirstChildOfClass("Terrain") if t then r[#r+1]={label="Terrain",id="terrain",class="Terrain",inst=t} end return r end},
}

-- ── gui init ─────────────────────────────────────────────────────
local function build_gui()
    local gui = Instance.new("ScreenGui")
    gui.Name = "JisScripts"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 2000000000
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = lp:FindFirstChildOfClass("PlayerGui") or (gethui and gethui()) or game:GetService("CoreGui")
    return gui
end
local GUI = build_gui()

-- ── splash (4s hold) ─────────────────────────────────────────────
local splash = Instance.new("TextLabel")
splash.Size = UDim2.new(1,0,0,90); splash.Position = UDim2.new(0,0,0.5,-45)
splash.BackgroundTransparency = 1; splash.Text = "Ji & Kai"
splash.TextColor3 = Color3.fromRGB(255,255,255); splash.TextStrokeTransparency = 1
splash.Font = Enum.Font.GothamBlack; splash.TextSize = 44
splash.TextTransparency = 1; splash.ZIndex = 4000; splash.Parent = GUI

-- ── main panel ───────────────────────────────────────────────────
local vp = workspace.CurrentCamera.ViewportSize
local mobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
local W = math.clamp(mobile and 360 or 600, 320, vp.X - 20)
local H = math.clamp(mobile and 400 or 380, 360, vp.Y - 40)

local main = Instance.new("Frame")
main.Size = UDim2.new(0,W,0,H); main.Position = UDim2.new(0.5,-W/2,0.5,-H/2)
main.BackgroundColor3 = Color3.fromRGB(22,22,22)
main.BorderSizePixel = 0; main.Active = true
main.BackgroundTransparency = 1; main.Visible = false
main.ZIndex = 100; main.Parent = GUI
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,10); c.Parent = main end
do local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(40,40,40); s.Thickness = 1.5; s.Parent = main end

-- drag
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

-- ── sidebar ──────────────────────────────────────────────────────
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 150, 1, -40); sidebar.BackgroundColor3 = Color3.fromRGB(22,22,22)
sidebar.BorderSizePixel = 0; sidebar.ZIndex = 101; sidebar.Parent = main
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,10); c.Parent = sidebar end

local sep = Instance.new("Frame"); sep.Size = UDim2.new(0,1,1,0); sep.Position = UDim2.new(1,0,0,0)
sep.BackgroundColor3 = Color3.fromRGB(40,40,40); sep.BorderSizePixel = 0; sep.ZIndex = 102; sep.Parent = sidebar

local logo = Instance.new("ImageLabel")
logo.Size = UDim2.new(0, 32, 0, 32); logo.Position = UDim2.new(0, 15, 0, 15)
logo.BackgroundTransparency = 1; logo.Image = "rbxassetid://72941474566009"
logo.ZIndex = 102; logo.Parent = sidebar

local title_txt = Instance.new("TextLabel")
title_txt.Size = UDim2.new(1,-50,0,20); title_txt.Position = UDim2.new(0, 55, 0, 16)
title_txt.BackgroundTransparency = 1; title_txt.Text = "Ji's Scripts"
title_txt.TextColor3 = Color3.fromRGB(255,255,255); title_txt.Font = Enum.Font.GothamBold
title_txt.TextSize = 14; title_txt.TextXAlignment = Enum.TextXAlignment.Left; title_txt.ZIndex = 102; title_txt.Parent = sidebar

local sub_txt = Instance.new("TextLabel")
sub_txt.Size = UDim2.new(1,-50,0,15); sub_txt.Position = UDim2.new(0, 55, 0, 32)
sub_txt.BackgroundTransparency = 1; sub_txt.Text = "by Ji & Kai"
sub_txt.TextColor3 = Color3.fromRGB(120,120,120); sub_txt.Font = Enum.Font.Gotham
sub_txt.TextSize = 11; sub_txt.TextXAlignment = Enum.TextXAlignment.Left; sub_txt.ZIndex = 102; sub_txt.Parent = sidebar

local tab_layout = Instance.new("UIListLayout")
tab_layout.Padding = UDim.new(0, 4); tab_layout.SortOrder = Enum.SortOrder.LayoutOrder
tab_layout.Parent = sidebar

local spacer = Instance.new("Frame"); spacer.Size = UDim2.new(1,0,0,60); spacer.BackgroundTransparency = 1; spacer.LayoutOrder = 1; spacer.Parent = sidebar

local tabs = {"Extraction", "Settings"}
for i, t_name in ipairs(tabs) do
    local tb = Instance.new("TextButton")
    tb.Size = UDim2.new(1, -20, 0, 36); tb.BackgroundColor3 = i == 1 and Color3.fromRGB(40,40,40) or Color3.fromRGB(22,22,22)
    tb.AutoButtonColor = false; tb.Text = "   " .. t_name
    tb.TextXAlignment = Enum.TextXAlignment.Left
    tb.TextColor3 = i == 1 and Color3.fromRGB(255,255,255) or Color3.fromRGB(120,120,120)
    tb.Font = Enum.Font.Gotham; tb.TextSize = 12; tb.ZIndex = 102; tb.Parent = sidebar; tb.LayoutOrder = i + 1
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,4); c.Parent = tb end
end

-- ── top bar (Content) ────────────────────────────────────────────
local top_bar = Instance.new("Frame")
top_bar.Size = UDim2.new(1, -150, 0, 50); top_bar.Position = UDim2.new(0, 150, 0, 0)
top_bar.BackgroundTransparency = 1; top_bar.ZIndex = 101; top_bar.Parent = main

local top_sep = Instance.new("Frame"); top_sep.Size = UDim2.new(1,-20,0,1); top_sep.Position = UDim2.new(0,10,1,-1)
top_sep.BackgroundColor3 = Color3.fromRGB(40,40,40); top_sep.BorderSizePixel = 0; top_sep.ZIndex = 102; top_sep.Parent = top_bar

local tab_title = Instance.new("TextLabel")
tab_title.Size = UDim2.new(0, 200, 0, 40); tab_title.Position = UDim2.new(0, 15, 0, 5)
tab_title.BackgroundTransparency = 1; tab_title.Text = "👁  Extraction"
tab_title.TextColor3 = Color3.fromRGB(255,255,255); tab_title.Font = Enum.Font.GothamBold
tab_title.TextSize = 14; tab_title.TextXAlignment = Enum.TextXAlignment.Left; tab_title.ZIndex = 102; tab_title.Parent = top_bar

local search_btn = Instance.new("TextButton")
search_btn.Size = UDim2.new(0, 28, 0, 28); search_btn.Position = UDim2.new(1, -75, 0.5, -14)
search_btn.BackgroundColor3 = Color3.fromRGB(30,30,30); search_btn.Text = "🔍"
search_btn.TextColor3 = Color3.fromRGB(150,150,150); search_btn.Font = Enum.Font.Gotham; search_btn.TextSize = 14
search_btn.AutoButtonColor = false; search_btn.ZIndex = 102; search_btn.Parent = top_bar
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,4); c.Parent = search_btn end

local move_btn = Instance.new("TextButton")
move_btn.Size = UDim2.new(0, 28, 0, 28); move_btn.Position = UDim2.new(1, -40, 0.5, -14)
move_btn.BackgroundColor3 = Color3.fromRGB(30,30,30); move_btn.Text = "✥"
move_btn.TextColor3 = Color3.fromRGB(150,150,150); move_btn.Font = Enum.Font.Gotham; move_btn.TextSize = 16
move_btn.AutoButtonColor = false; move_btn.ZIndex = 102; move_btn.Parent = top_bar
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,4); c.Parent = move_btn end

-- ── content area ─────────────────────────────────────────────────
local content = Instance.new("Frame")
content.Size = UDim2.new(1, -150, 1, -90); content.Position = UDim2.new(0, 150, 0, 50)
content.BackgroundTransparency = 1; content.ZIndex = 101; content.Parent = main

-- left column
local col1 = Instance.new("Frame")
col1.Size = UDim2.new(0.5, -15, 1, 0); col1.Position = UDim2.new(0, 10, 0, 0)
col1.BackgroundColor3 = Color3.fromRGB(26,26,26); col1.BorderSizePixel = 0; col1.ZIndex = 102; col1.Parent = content
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,6); c.Parent = col1 end
do local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(40,40,40); s.Parent = col1 end

-- right column
local col2 = Instance.new("Frame")
col2.Size = UDim2.new(0.5, -15, 1, 0); col2.Position = UDim2.new(0.5, 5, 0, 0)
col2.BackgroundColor3 = Color3.fromRGB(26,26,26); col2.BorderSizePixel = 0; col2.ZIndex = 102; col2.Parent = content
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,6); c.Parent = col2 end
do local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(40,40,40); s.Parent = col2 end

-- helper to build rows in columns
local selected = {}; local MAX = 2
local function make_row(parent, cat, order)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 36); row.BackgroundTransparency = 1
    row.LayoutOrder = order; row.ZIndex = 103; row.Parent = parent
    
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1,0,1,0); btn.BackgroundColor3 = Color3.fromRGB(26,26,26)
    btn.AutoButtonColor = false; btn.Text = ""; btn.ZIndex = 104; btn.Parent = row
    
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1,-60,1,0); lbl.Position = UDim2.new(0,10,0,0)
    lbl.BackgroundTransparency = 1; lbl.Text = cat.name; lbl.TextColor3 = Color3.fromRGB(200,200,200)
    lbl.Font = Enum.Font.Gotham; lbl.TextSize = 12; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.ZIndex = 105; lbl.Parent = btn
    
    local track = Instance.new("Frame"); track.Size = UDim2.new(0, 34, 0, 18); track.Position = UDim2.new(1, -44, 0.5, -9)
    track.BackgroundColor3 = Color3.fromRGB(45,45,45); track.ZIndex = 105; track.Parent = btn
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1,0); c.Parent = track end
    
    local knob = Instance.new("Frame"); knob.Size = UDim2.new(0, 14, 0, 14); knob.Position = UDim2.new(0, 2, 0.5, -7)
    knob.BackgroundColor3 = Color3.fromRGB(150,150,150); knob.ZIndex = 106; knob.Parent = track
    do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1,0); c.Parent = knob end
    
    btn.MouseButton1Click:Connect(function()
        if selected[cat.name] then selected[cat.name] = nil
        else
            local n = 0; for _ in pairs(selected) do n = n + 1 end
            if n >= MAX then return end
            selected[cat.name] = true
        end
        local on = selected[cat.name] == true
        Tween:Create(track, TweenInfo.new(0.15), {BackgroundColor3 = on and Color3.fromRGB(220,220,220) or Color3.fromRGB(45,45,45)}):Play()
        Tween:Create(knob, TweenInfo.new(0.15), {
            Position = on and UDim2.new(0, 18, 0.5, -7) or UDim2.new(0, 2, 0.5, -7),
            BackgroundColor3 = on and Color3.fromRGB(25,25,25) or Color3.fromRGB(150,150,150)
        }):Play()
    end)
end

-- headers and lists
local hdr1 = Instance.new("Frame"); hdr1.Size = UDim2.new(1,0,0,30); hdr1.BackgroundColor3 = Color3.fromRGB(35,35,35); hdr1.ZIndex = 103; hdr1.Parent = col1
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,6); c.Parent = hdr1 end
local h1txt = Instance.new("TextLabel"); h1txt.Size = UDim2.new(1,-20,1,0); h1txt.Position = UDim2.new(0,10,0,0); h1txt.BackgroundTransparency = 1
h1txt.Text = "👤  Primary Assets"; h1txt.TextColor3 = Color3.fromRGB(255,255,255); h1txt.Font = Enum.Font.GothamBold; h1txt.TextSize = 12; h1txt.TextXAlignment = Enum.TextXAlignment.Left; h1txt.ZIndex = 104; h1txt.Parent = hdr1

local hdr2 = Instance.new("Frame"); hdr2.Size = UDim2.new(1,0,0,30); hdr2.BackgroundColor3 = Color3.fromRGB(35,35,35); hdr2.ZIndex = 103; hdr2.Parent = col2
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,6); c.Parent = hdr2 end
local h2txt = Instance.new("TextLabel"); h2txt.Size = UDim2.new(1,-20,1,0); h2txt.Position = UDim2.new(0,10,0,0); h2txt.BackgroundTransparency = 1
h2txt.Text = "👤  Extra Assets"; h2txt.TextColor3 = Color3.fromRGB(255,255,255); h2txt.Font = Enum.Font.GothamBold; h2txt.TextSize = 12; h2txt.TextXAlignment = Enum.TextXAlignment.Left; h2txt.ZIndex = 104; h2txt.Parent = hdr2

local list1 = Instance.new("Frame"); list1.Size = UDim2.new(1,0,1,-30); list1.Position = UDim2.new(0,0,0,30); list1.BackgroundTransparency = 1; list1.ZIndex = 103; list1.Parent = col1
local ll1 = Instance.new("UIListLayout"); ll1.SortOrder = Enum.SortOrder.LayoutOrder; ll1.Parent = list1

local list2 = Instance.new("Frame"); list2.Size = UDim2.new(1,0,1,-30); list2.Position = UDim2.new(0,0,0,30); list2.BackgroundTransparency = 1; list2.ZIndex = 103; list2.Parent = col2
local ll2 = Instance.new("UIListLayout"); ll2.SortOrder = Enum.SortOrder.LayoutOrder; ll2.Parent = list2

-- distribute categories
for i, cat in ipairs(CATEGORIES) do
    if i <= 4 then make_row(list1, cat, i)
    else make_row(list2, cat, i) end
end

-- ── footer ───────────────────────────────────────────────────────
local footer = Instance.new("Frame")
footer.Size = UDim2.new(1,0,0,40); footer.Position = UDim2.new(0,0,1,-40)
footer.BackgroundColor3 = Color3.fromRGB(22,22,22); footer.BorderSizePixel = 0; footer.ZIndex = 101; footer.Parent = main
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,10); c.Parent = footer end

local ft_sep = Instance.new("Frame"); ft_sep.Size = UDim2.new(1,0,0,1); ft_sep.Position = UDim2.new(0,0,0,0); ft_sep.BackgroundColor3 = Color3.fromRGB(40,40,40); ft_sep.BorderSizePixel = 0; ft_sep.ZIndex = 102; ft_sep.Parent = footer

local status = Instance.new("TextLabel")
status.Size = UDim2.new(0, 200, 1, 0); status.Position = UDim2.new(0, 15, 0, 0)
status.BackgroundTransparency = 1; status.Text = "Ready"
status.TextColor3 = Color3.fromRGB(120,120,120); status.Font = Enum.Font.Gotham
status.TextSize = 11; status.TextXAlignment = Enum.TextXAlignment.Left; status.ZIndex = 102; status.Parent = footer

local save = Instance.new("TextButton")
save.Size = UDim2.new(0,100,0,26); save.Position = UDim2.new(1,-115,0.5,-13)
save.BackgroundColor3 = Color3.fromRGB(40,40,40); save.Text = "Decompile"
save.TextColor3 = Color3.fromRGB(255,255,255); save.Font = Enum.Font.GothamBold
save.TextSize = 11; save.AutoButtonColor = false; save.ZIndex = 102; save.Parent = footer
do local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,4); c.Parent = save end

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
                if it.inst then
                    local ok, data = pcall(make_rbxm, it.inst)
                    if ok then writefile(base .. ".rbxm", data)
                    else writefile(base .. "_error.txt", tostring(data)) end
                else
                    writefile(base .. ".txt", it.class .. " | " .. it.label .. " | " .. it.id)
                end
            end
            writefile(dir .. "_manifest.json", HttpSvc:JSONEncode({count = #items, items = (function()
                local m = {}; for _, it in ipairs(items) do m[#m+1] = {name = it.label, id = it.id, class = it.class} end; return m
            end)()}))
            total = total + #items
        end
    end
    status.Text = "Saved " .. total .. " assets"
end)

-- ── animation ────────────────────────────────────────────────────
task.spawn(function()
    Tween:Create(splash, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {TextTransparency = 0}):Play()
    task.wait(4.0)
    Tween:Create(splash, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {TextTransparency = 1}):Play()
    task.wait(0.6)
    if splash and splash.Parent then splash:Destroy() end
    
    if not main or not main.Parent then return end
    main.Visible = true
    main.BackgroundTransparency = 1
    Tween:Create(main, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 0}):Play()
end)
