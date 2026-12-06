-- AURA SCRIPTS LOADER & AUTH | Target: All Executors (HttpService Bypass)
local HttpService = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local lp = game:GetService("Players").LocalPlayer

-- ── CONFIGURATION ────────────────────────────────────────────────
local GITHUB_USER = "Aurascripts600"
local GITHUB_REPO = "Aura-Scripts"
local GITHUB_TOKEN = "/ghp_VwK1R4VpWYJ8Ri2iXKafj6bHBxU5Li4XINhxc" -- <--- PASTE TOKEN HERE
local DB_FILE = "db.json"
local SCRIPT_URL = "https://raw.githubusercontent.com/Aurascripts600/Aura-Scripts/refs/heads/main/main.lua"

local DB_URL = string.format("https://raw.githubusercontent.com/%s/%s/refs/heads/main/%s", GITHUB_USER, GITHUB_REPO, DB_FILE)
local API_URL = string.format("https://api.github.com/repos/%s/%s/contents/%s", GITHUB_USER, GITHUB_REPO, DB_FILE)

-- ── HARDWARE ID ──────────────────────────────────────────────────
local function get_hwid()
    local ok, hwid = pcall(function() return game:GetService("RbxAnalyticsService"):GetClientId() end)
    if ok and hwid then return hwid end
    return tostring(lp.UserId) .. "-" .. tostring(math.random(1000, 9999))
end
local HWID = get_hwid()

-- ── GITHUB API HELPERS (Executor Bypass) ─────────────────────────
local function fetch_db()
    local ok, res = pcall(function() 
        -- Use game:HttpGet instead of HttpService
        return game:HttpGet(DB_URL .. "?t=" .. os.time()) 
    end)
    
    if not ok then
        lp:Kick("HTTP Error: " .. tostring(res) .. "\nURL Tried: " .. DB_URL)
        return nil
    end
    
    local success, data = pcall(function() return game:GetService("HttpService"):JSONDecode(res) end)
    if not success then
        lp:Kick("JSON Decode Error! Your db.json has a typo.\nError: " .. tostring(data))
        return nil
    end
    return data
end

local function push_db(data)
    local encoded = game:GetService("HttpService"):JSONEncode(data)
    
    local headers = {
        ["Authorization"] = "token " .. GITHUB_TOKEN,
        ["Content-Type"] = "application/json"
    }
    
    local sha = nil
    local sha_ok, sha_res = pcall(function() return game:HttpGet(API_URL) end)
    if sha_ok then
        local decoded = game:GetService("HttpService"):JSONDecode(sha_res)
        sha = decoded.sha
    end
    
    local body = game:GetService("HttpService"):JSONEncode({
        message = "Update DB",
        content = game:GetService("HttpService"):Base64Encode(encoded),
        sha = sha
    })
    
    -- Try using executor's request function first (syn.request, request, http.request)
    local req_func = syn and syn.request or request or http_request
    if req_func then
        local put_ok, put_res = pcall(function() 
            return req_func({
                Url = API_URL, 
                Method = "PUT", 
                Headers = headers, 
                Body = body
            }) 
        end)
        return put_ok and (put_res.Success or (put_res.StatusCode == 200))
    end
    
    -- Fallback to HttpService (might fail on mobile)
    local put_ok, put_res = pcall(function() 
        return game:GetService("HttpService"):RequestAsync({
            Url = API_URL, Method = "PUT", Headers = headers, Body = body
        }) 
    end)
    return put_ok and put_res.Success
end

-- ── INITIAL AUTH FLOW ────────────────────────────────────────────
local db = fetch_db()
if not db then return end -- The kick already happened inside fetch_db

local is_owner = false
for _, o in ipairs(db.owners) do
    if o == HWID then is_owner = true break end
end

if not is_owner and #db.owners < 2 then
    table.insert(db.owners, HWID)
    push_db(db)
    is_owner = true
end

local is_whitelisted = is_owner
if not is_whitelisted then
    for _, w in ipairs(db.whitelist) do
        if w == HWID then is_whitelisted = true break end
    end
end

-- ── LOG RECENT ATTEMPT ───────────────────────────────────────────
if is_owner then 
    table.insert(db.recent_attempts, {hwid = HWID, name = lp.Name, time = os.time()})
    if #db.recent_attempts > 50 then table.remove(db.recent_attempts, 1) end
    push_db(db) 
end

-- ── OWNER PANEL UI ───────────────────────────────────────────────
if is_owner then
    local gui = Instance.new("ScreenGui")
    gui.Name = "OwnerPanel"; gui.Parent = lp:WaitForChild("PlayerGui")
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 400, 0, 300); frame.Position = UDim2.new(0.5, -200, 0.5, -150)
    frame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); frame.Parent = gui
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = frame
    
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 40); title.BackgroundTransparency = 1
    title.Text = "Aura Auth | Owner Panel"; title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Font = Enum.Font.GothamBold; title.Parent = frame
    
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -40, 0, 40); btn.Position = UDim2.new(0, 20, 0, 50)
    btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255); btn.Text = "Generate New Key"
    btn.TextColor3 = Color3.fromRGB(20, 20, 20); btn.Font = Enum.Font.GothamBold; btn.Parent = frame
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 5); bc.Parent = btn
    
    local key_display = Instance.new("TextBox")
    key_display.Size = UDim2.new(1, -40, 0, 40); key_display.Position = UDim2.new(0, 20, 0, 100)
    key_display.BackgroundColor3 = Color3.fromRGB(30, 30, 30); key_display.TextColor3 = Color3.fromRGB(255, 255, 255)
    key_display.Text = "Generated keys will appear here"; key_display.Font = Enum.Font.Gotham; key_display.Parent = frame
    
    btn.MouseButton1Click:Connect(function()
        local new_key = "AS-" .. tostring(math.random(100000, 999999))
        local fresh_db = fetch_db()
        fresh_db.keys[new_key] = {used = false}
        push_db(fresh_db)
        key_display.Text = "Key: " .. new_key
    end)
    
    local list = Instance.new("ScrollingFrame")
    list.Size = UDim2.new(1, -40, 0, 100); list.Position = UDim2.new(0, 20, 0, 150)
    list.BackgroundColor3 = Color3.fromRGB(30, 30, 30); list.Parent = frame
    local lc = Instance.new("UICorner"); lc.CornerRadius = UDim.new(0, 5); lc.Parent = list
    
    for i, a in ipairs(db.recent_attempts) do
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -10, 0, 20); lbl.Position = UDim2.new(0, 5, 0, (i-1)*20)
        lbl.BackgroundTransparency = 1; lbl.Text = a.name .. " (" .. a.hwid:sub(1,8) .. "...)"
        lbl.TextColor3 = Color3.fromRGB(200, 200, 200); lbl.TextSize = 12; lbl.Font = Enum.Font.Gotham
        lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.Parent = list
    end
    list.CanvasSize = UDim2.new(0, 0, 0, #db.recent_attempts * 20)
end

-- ── AUTH PROMPT (For non-owners) ─────────────────────────────────
if not is_whitelisted then
    local gui = Instance.new("ScreenGui")
    gui.Name = "AuthUI"; gui.Parent = lp:WaitForChild("PlayerGui")
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 300, 0, 200); frame.Position = UDim2.new(0.5, -150, 0.5, -100)
    frame.BackgroundColor3 = Color3.fromRGB(20, 20, 20); frame.Parent = gui
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = frame
    
    local input = Instance.new("TextBox")
    input.Size = UDim2.new(1, -40, 0, 40); input.Position = UDim2.new(0, 20, 0, 60)
    input.BackgroundColor3 = Color3.fromRGB(30, 30, 30); input.TextColor3 = Color3.fromRGB(255, 255, 255)
    input.PlaceholderText = "Enter Key"; input.Parent = frame
    
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -40, 0, 40); btn.Position = UDim2.new(0, 20, 0, 120)
    btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255); btn.Text = "Verify"
    btn.TextColor3 = Color3.fromRGB(20, 20, 20); btn.Font = Enum.Font.GothamBold; btn.Parent = frame
    local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(0, 5); bc.Parent = btn
    
    btn.MouseButton1Click:Connect(function()
        local key = input.Text
        local fresh_db = fetch_db()
        if fresh_db.keys[key] then
            table.insert(fresh_db.whitelist, HWID)
            fresh_db.keys[key] = nil
            push_db(fresh_db)
            btn.Text = "Success!"; btn.BackgroundColor3 = Color3.fromRGB(100, 255, 100)
            task.wait(1); gui:Destroy()
            loadstring(game:HttpGet(SCRIPT_URL))()
        else
            btn.Text = "Invalid Key"; btn.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
            task.wait(2); btn.Text = "Verify"; btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        end
    end)
    return
end

loadstring(game:HttpGet(SCRIPT_URL))()
