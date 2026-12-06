local HttpService = game:GetService("HttpService")
local lp = game:GetService("Players").LocalPlayer

local GITHUB_USER = "Aurascrupts600"
local GITHUB_REPO = "Aura-Scripts"
local GITHUB_TOKEN = "ghp_VwK1R4VpWYJ8Ri2iХKafj6bHBxU5Li4ХINhх" -- PUT YOUR TOKEN HERE

local DB_FILE = "db.json"
local SCRIPT_URL = "https://raw.githubusercontent.com/Aurascrupts600/Aura-Scripts/main/main.lua"

local DB_URL = string.format("https://raw.githubusercontent.com/%s/%s/main/%s", GITHUB_USER, GITHUB_REPO, DB_FILE)
local API_URL = string.format("https://api.github.com/repos/%s/%s/contents/%s", GITHUB_USER, GITHUB_REPO, DB_FILE)

-- ... [rest of the script from my previous message] ...
