local addonName, ns = ...

local defaults = {
    ammo = {
        enabled = true,
        bagsEnabled = true,
        locked = false,
        autoHide = false, -- if true, hides ammo section when 0 ammo
        lowThreshold = 200,
        criticalThreshold = 50,
        lowBagSlots = 6,
        criticalBagSlots = 2,
        scale = 1.0,
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = -140,
    },
    flightPaths = {
        enabled = true,
        showDiscovered = false, -- false = only show undiscovered; true = show both (color-coded)
        showZoneLevels = true,  -- show zone level ranges (##-##) on the World Map
        pinSize = 18,
    },
    cooldowns = {
        enabled = true,
        tenths = false,      -- show tenths of a second (e.g. 2.4) when under 3s
        mmss = false,        -- show MM:SS when under 10 minutes instead of Nm
        fontSize = 18,       -- base font size for standard 36x36 action buttons
        minDuration = 1.55,  -- ignore GCD and cooldowns <= this duration (seconds)
    },
    radials = {
        enabled = true,
        stick = "RIGHT",            -- RIGHT (Camera) or LEFT (Movement)
        gamepadMode = "AUTO",       -- AUTO (Stick OOC + Cursor in combat), CURSOR (cursor always), STICK (direct analog)
        deadzone = 0.30,            -- analog stick deflection threshold
        scale = 1.0,                -- radial wheel scale
        showTriangles = true,       -- yellow flyout triangle above action bar buttons holding radial macros
        autoBindActionSlots = true, -- auto-upgrade action bar macro slots to Hold -> Aim -> Release
        inCombatStickButtons = true, -- enables GamePadStickAxisButtons=1 so stick-release casting works reliably on all controllers & Steam Deck
        centerX = 0,
        centerY = 0,
    },
    camera = {
        extendedZoom = true,  -- unlocks cameraDistanceMaxZoomFactor past the native 2.0 UI slider cap
        maxZoomFactor = 4.0,  -- up to 4.0 in Classic/Forever (Retail clamps to 2.6 automatically)
        savedFactor = nil,
    },
    totems = {
        enabled = true,       -- compact Shaman Call of the Elements HUD bar (Shamans only)
        locked = false,       -- lock Shaman Totem HUD bar position
        scale = 1.0,
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = -190,
    },
    eatDrink = {
        enabled = true,       -- auto-create and keep global macro SCAEatDrink updated with best food & water
    },
    partyCross = {
        enabled = true,       -- custom LB + D-Pad cross layout for 2-5 player parties
        locked = false,
        scale = 1.0,
        point = "LEFT",
        relativePoint = "LEFT",
        x = 36,
        y = 40,
    },
    questSort = {
        enabled = true,       -- auto-sort default quest tracker by quest level (lowest on top)
    },
    characters = {},
}

local function CopyDefaults(src, dst)
    if type(src) ~= "table" then return {} end
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

function ns.GetCharKey()
    local name = UnitName("player") or "Unknown"
    local realm = GetRealmName()
    if not realm or realm == "" then
        realm = "Forever"
    end
    return name .. "-" .. realm
end

function ns.GetCharDB()
    SCADB = SCADB or {}
    SCADB.characters = SCADB.characters or {}
    local key = ns.GetCharKey()
    if not SCADB.characters[key] then
        -- Migrate if WoW Forever returned an empty realm name on an earlier login (e.g. "Bison-")
        local name = UnitName("player") or "Unknown"
        local emptyRealmKey = name .. "-"
        if SCADB.characters[emptyRealmKey] then
            SCADB.characters[key] = SCADB.characters[emptyRealmKey]
            SCADB.characters[emptyRealmKey] = nil
        else
            SCADB.characters[key] = {
                knownNodes = {}, -- [nodeID or normalizedName] = true
            }
        end
    end
    return SCADB.characters[key]
end

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Skiedude]|r " .. tostring(msg))
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_LOGOUT")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and type(arg1) == "string" and arg1:lower() == (addonName or ""):lower() then
        SCADB = CopyDefaults(defaults, SCADB)
        ns.db = SCADB
    elseif event == "PLAYER_LOGOUT" then
        if type(ns.db) == "table" then
            SCADB = ns.db
        end
    elseif event == "PLAYER_LOGIN" then
        SCADB = CopyDefaults(defaults, SCADB)
        ns.db = SCADB
        ns.charDB = ns.GetCharDB()

        local function SafeInit(label, fn)
            if type(fn) == "function" then
                local ok, err = pcall(fn)
                if not ok then
                    ns.Print("|cffff5555Init error (" .. label .. "):|r " .. tostring(err))
                end
            end
        end

        SafeInit("Ammo", ns.InitAmmo)
        SafeInit("EatDrink", ns.InitEatDrink)
        SafeInit("FlightPaths", ns.InitFlightPaths)
        SafeInit("Cooldowns", ns.InitCooldowns)
        SafeInit("PartyCross", ns.InitPartyCross)
        SafeInit("QuestSort", ns.InitQuestSort)
        SafeInit("Radials", ns.InitRadials)
        SafeInit("Totems", ns.InitTotems)
        SafeInit("Camera", ns.InitCamera)
        SafeInit("Options", ns.InitOptions)

        ns.Print("Loaded! Type |cffffff00/ski|r for commands, |cffffff00/ski radial|r for custom radials, or |cffffff00/ski totems|r for totems.")
    end
end)

SLASH_SKIEDUDE1 = "/ski"
SLASH_SKIEDUDE2 = "/skiedude"
SlashCmdList["SKIEDUDE"] = function(msg)
    local cmd, rest = (msg or ""):match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()

    if cmd == "options" or cmd == "config" or cmd == "settings" then
        if ns.OpenSettingsPanel then
            ns.OpenSettingsPanel()
        end
    elseif cmd == "lock" then
        ns.db.ammo.locked = not ns.db.ammo.locked
        ns.Print("Counter frame " .. (ns.db.ammo.locked and "|cffff5555Locked|r" or "|cff55ff55Unlocked (drag to move)|r"))
        if ns.UpdateAmmoLock then ns.UpdateAmmoLock() end
    elseif cmd == "reset" then
        ns.db.ammo.point = "CENTER"
        ns.db.ammo.relativePoint = "CENTER"
        ns.db.ammo.x = 0
        ns.db.ammo.y = -140
        if ns.ResetAmmoPosition then ns.ResetAmmoPosition() end
        ns.Print("Counter position reset to center.")
    elseif cmd == "food" or cmd == "eat" or cmd == "drink" or cmd == "eatdrink" then
        local sub = (rest or ""):match("^(%S*)")
        sub = (sub or ""):lower()
        if sub == "toggle" or sub == "off" or sub == "on" then
            if sub == "off" then
                ns.db.eatDrink.enabled = false
            elseif sub == "on" then
                ns.db.eatDrink.enabled = true
            else
                ns.db.eatDrink.enabled = not ns.db.eatDrink.enabled
            end
            ns.Print("Auto Eat & Drink global macro " .. (ns.db.eatDrink.enabled and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
            if ns.db.eatDrink.enabled and ns.UpdateEatDrinkMacro then
                ns.UpdateEatDrinkMacro(true, false)
            end
        elseif sub == "status" then
            if ns.ScanBestEatDrink then
                local bestFood, bestWater, usesMana = ns.ScanBestEatDrink()
                local fTxt = bestFood and (bestFood.name .. " (x" .. bestFood.count .. ")") or "none"
                local wTxt = usesMana and (bestWater and (bestWater.name .. " (x" .. bestWater.count .. ")") or "none") or "n/a (no mana)"
                ns.Print("SCAEatDrink -> Food: |cffffff00" .. fTxt .. "|r | Water: |cff55ccff" .. wTxt .. "|r")
            end
        else
            if ns.UpdateEatDrinkMacro then
                ns.UpdateEatDrinkMacro(true, true)
            end
        end
    elseif cmd == "party" or cmd == "cross" then
        local sub, arg = (rest or ""):match("^(%S*)%s*(.-)$")
        sub = (sub or ""):lower()
        if sub == "preview" or sub == "test" then
            if ns.TogglePartyCrossPreview then ns.TogglePartyCrossPreview() end
        elseif sub == "lock" then
            ns.db.partyCross.locked = not ns.db.partyCross.locked
            ns.Print("Cross Party Frames " .. (ns.db.partyCross.locked and "|cffff5555Locked|r" or "|cff55ff55Unlocked (drag any card to move)|r"))
        elseif sub == "scale" and tonumber(arg) then
            local sc = math.max(0.6, math.min(1.6, math.floor(tonumber(arg) * 10 + 0.5) / 10))
            ns.db.partyCross.scale = sc
            if ns.UpdatePartyCrossLayout then ns.UpdatePartyCrossLayout() end
            ns.Print(string.format("Cross Party Frames scale set to |cffffff00%.0f%%|r", sc * 100))
        elseif sub == "reset" then
            if ns.ResetPartyCrossPosition then ns.ResetPartyCrossPosition() end
            ns.Print("Cross Party Frames position reset.")
        else
            ns.db.partyCross.enabled = not ns.db.partyCross.enabled
            ns.Print("Cross Party Frames " .. (ns.db.partyCross.enabled and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
            if ns.UpdatePartyCrossLayout then ns.UpdatePartyCrossLayout() end
        end
    elseif cmd == "quest" or cmd == "quests" or cmd == "questsort" then
        local sub = (rest or ""):match("^(%S*)")
        sub = (sub or ""):lower()
        if sub == "now" or sub == "sort" then
            if ns.SortQuestTracker then
                ns.SortQuestTracker(true)
                ns.Print("Sorted quest tracker by level (lowest on top).")
            end
        elseif sub == "debug" or sub == "status" then
            if ns.PrintQuestSortDebug then
                ns.PrintQuestSortDebug()
            end
        else
            ns.db.questSort.enabled = not ns.db.questSort.enabled
            ns.Print("Quest Tracker Sort by Level " .. (ns.db.questSort.enabled and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
            if ns.SortQuestTracker then
                ns.SortQuestTracker(true)
            end
        end
    elseif cmd == "ammo" then
        ns.db.ammo.enabled = not ns.db.ammo.enabled
        ns.Print("Ammo counter " .. (ns.db.ammo.enabled and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
        if ns.UpdateAmmoDisplay then ns.UpdateAmmoDisplay() end
    elseif cmd == "bags" or cmd == "bag" then
        ns.db.ammo.bagsEnabled = not ns.db.ammo.bagsEnabled
        ns.Print("Free bag slots counter " .. (ns.db.ammo.bagsEnabled and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
        if ns.UpdateAmmoDisplay then ns.UpdateAmmoDisplay() end
    elseif cmd == "autohide" then
        ns.db.ammo.autoHide = not ns.db.ammo.autoHide
        ns.Print("Ammo auto-hide when 0 " .. (ns.db.ammo.autoHide and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
        if ns.UpdateAmmoDisplay then ns.UpdateAmmoDisplay() end
    elseif cmd == "fp" or cmd == "flight" or cmd == "flights" then
        if rest == "all" or rest == "toggle" then
            ns.db.flightPaths.showDiscovered = not ns.db.flightPaths.showDiscovered
            ns.Print("Flight Path filter: " .. (ns.db.flightPaths.showDiscovered and "|cff55ff55Showing ALL (Discovered + Undiscovered)|r" or "|cffffff00Showing UNDISCOVERED only|r"))
        else
            ns.db.flightPaths.enabled = not ns.db.flightPaths.enabled
            ns.Print("Flight Path map pins " .. (ns.db.flightPaths.enabled and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
        end
        if ns.RefreshFlightPins then ns.RefreshFlightPins() end
    elseif cmd == "fpall" then
        ns.db.flightPaths.showDiscovered = not ns.db.flightPaths.showDiscovered
        ns.Print("Flight Path filter: " .. (ns.db.flightPaths.showDiscovered and "|cff55ff55Showing ALL (Discovered + Undiscovered)|r" or "|cffffff00Showing UNDISCOVERED only|r"))
        if ns.RefreshFlightPins then ns.RefreshFlightPins() end
    elseif cmd == "levels" or cmd == "level" then
        ns.db.flightPaths.showZoneLevels = not ns.db.flightPaths.showZoneLevels
        ns.Print("World Map zone levels " .. (ns.db.flightPaths.showZoneLevels and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
        if ns.RefreshZoneLevelDisplay then ns.RefreshZoneLevelDisplay() end
    elseif cmd == "cd" or cmd == "cooldown" or cmd == "cooldowns" then
        local sub, arg = (rest or ""):match("^(%S*)%s*(.-)$")
        sub = (sub or ""):lower()
        if sub == "tenths" or sub == "decimal" or sub == "decimals" then
            ns.db.cooldowns.tenths = not ns.db.cooldowns.tenths
            ns.Print("Cooldown tenths of a second (<3s) " .. (ns.db.cooldowns.tenths and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
        elseif sub == "mmss" or sub == "time" then
            ns.db.cooldowns.mmss = not ns.db.cooldowns.mmss
            ns.Print("Cooldown MM:SS format (<10m) " .. (ns.db.cooldowns.mmss and "|cff55ff55Enabled|r" or "|cffff5555Disabled (using Nm)|r"))
        elseif sub == "size" and tonumber(arg) then
            local sz = math.max(10, math.min(32, math.floor(tonumber(arg))))
            ns.db.cooldowns.fontSize = sz
            ns.Print("Cooldown base font size set to |cffffff00" .. sz .. "|r")
        else
            ns.db.cooldowns.enabled = not ns.db.cooldowns.enabled
            ns.Print("Ability cooldown countdowns " .. (ns.db.cooldowns.enabled and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
        end
        if ns.RefreshAllCooldowns then ns.RefreshAllCooldowns() end
    elseif cmd == "zoom" or cmd == "camera" then
        local num = tonumber(rest)
        if num then
            num = math.max(1.0, math.min(4.0, math.floor(num * 10 + 0.5) / 10))
            ns.db.camera.maxZoomFactor = num
            ns.db.camera.extendedZoom = true
            ns.ApplyCameraZoom()
            ns.Print(string.format("Extended max camera zoom set to |cffffff00%.1fx|r", num))
        else
            ns.db.camera.extendedZoom = not ns.db.camera.extendedZoom
            ns.ApplyCameraZoom()
            ns.Print("Extended max camera zoom " .. (ns.db.camera.extendedZoom and string.format("|cff55ff55Enabled (%.1fx)|r", ns.db.camera.maxZoomFactor or 4.0) or "|cffff5555Disabled (restored native zoom)|r"))
        end
    elseif cmd == "totem" or cmd == "totems" then
        local sub, arg = (rest or ""):match("^(%S*)%s*(.-)$")
        sub = (sub or ""):lower()
        if sub == "macro" or sub == "bar" then
            if ns.CreateTotemEditorMacro then ns.CreateTotemEditorMacro(true) end
        elseif sub == "lock" then
            ns.db.totems.locked = not ns.db.totems.locked
            ns.Print("Totem HUD bar " .. (ns.db.totems.locked and "|cffff5555Locked|r" or "|cff55ff55Unlocked (drag to move)|r"))
            if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end
        elseif sub == "scale" and tonumber(arg) then
            local sc = math.max(0.5, math.min(2.0, math.floor(tonumber(arg) * 10 + 0.5) / 10))
            ns.db.totems.scale = sc
            if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end
            ns.Print(string.format("Totem HUD bar scale set to |cffffff00%.0f%%|r", sc * 100))
        elseif sub == "reset" then
            ns.db.totems.point = "CENTER"
            ns.db.totems.relativePoint = "CENTER"
            ns.db.totems.x = 0
            ns.db.totems.y = -190
            if ns.ResetTotemHUDPosition then ns.ResetTotemHUDPosition() end
            ns.Print("Totem HUD bar position reset to center.")
        elseif sub == "toggle" or sub == "hud" then
            ns.db.totems.enabled = not ns.db.totems.enabled
            ns.Print("Shaman Totem HUD bar " .. (ns.db.totems.enabled and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
            if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end
        else
            if ns.OpenTotemWheel then ns.OpenTotemWheel() end
        end
    elseif cmd == "radial" or cmd == "radials" or cmd == "ring" or cmd == "rings" then
        local sub, arg = (rest or ""):match("^(%S*)%s*(.-)$")
        sub = (sub or ""):lower()
        if sub == "stick" then
            local s = (arg or ""):upper()
            if s == "LEFT" or s == "RIGHT" then
                ns.db.radials.stick = s
                ns.Print("Radial aim stick set to |cffffff00" .. s .. "|r")
                if ns.SyncAllRadials then ns.SyncAllRadials() end
            else
                ns.Print("Usage: /ski radial stick right|left")
            end
        elseif sub == "mode" then
            local m = (arg or ""):upper()
            if m == "AUTO" or m == "CURSOR" or m == "STICK" then
                ns.db.radials.gamepadMode = m
                ns.Print("Radial gamepad mode set to |cffffff00" .. m .. "|r")
                if ns.SyncAllRadials then ns.SyncAllRadials() end
            else
                ns.Print("Usage: /ski radial mode auto|cursor|stick")
            end
        elseif sub == "scale" and tonumber(arg) then
            local sc = math.max(0.6, math.min(1.6, tonumber(arg)))
            ns.db.radials.scale = sc
            if ns.SyncAllRadials then ns.SyncAllRadials() end
            ns.Print(string.format("Radial wheel scale set to |cffffff00%.0f%%|r", sc * 100))
        elseif sub == "export" or sub == "preset" then
            if ns.ExportRadialPresetsLua then
                local aLow = (arg or ""):lower()
                if aLow == "one" or aLow == "current" then
                    local curID = ns.GetSelectedRadialID and ns.GetSelectedRadialID()
                    ns.ExportRadialPresetsLua(curID)
                elseif tonumber(arg) then
                    ns.ExportRadialPresetsLua(tonumber(arg))
                else
                    ns.ExportRadialPresetsLua()
                end
            end
        elseif sub == "presets" or sub == "load" or sub == "import" then
            if ns.LoadClassRadialPresets then
                local aLow = (arg or ""):lower()
                local overwrite = (aLow == "overwrite" or aLow == "force" or aLow == "reset")
                ns.LoadClassRadialPresets(overwrite, false)
                if ns.RefreshRadialConfigUI then
                    ns.RefreshRadialConfigUI()
                end
            end
        elseif sub == "inspect" or sub == "debug" then
            if ns.InspectRadialGamePad then ns.InspectRadialGamePad() end
        elseif sub == "log" or sub == "copy" then
            if ns.ShowRadialLogPopup then ns.ShowRadialLogPopup() end
        elseif sub == "trace" then
            ns.radialTrace = not ns.radialTrace
            ns.Print("Radial cast trace " .. (ns.radialTrace and "|cff55ff55ON|r" or "|cffff5555OFF|r"))
        elseif sub == "rescan" or sub == "sync" then
            if ns.SyncRadialsFromMacros then ns.SyncRadialsFromMacros(false) end
            if ns.SyncAllRadials then ns.SyncAllRadials() end
            ns.Print("Synced controller radials with macros and rescanned action bars.")
        elseif sub == "toggle" then
            ns.db.radials.enabled = not ns.db.radials.enabled
            ns.Print("Custom radials " .. (ns.db.radials.enabled and "|cff55ff55Enabled|r" or "|cffff5555Disabled|r"))
            if ns.SyncAllRadials then ns.SyncAllRadials() end
        else
            if ns.ToggleRadialConfig then
                local ok, err = pcall(ns.ToggleRadialConfig)
                if not ok then
                    ns.Print("|cffff5555Radial UI error:|r " .. tostring(err))
                end
            else
                ns.Print("|cffff5555RadialConfig module did not load.|r")
            end
        end
    else
        ns.Print("Commands:")
        print("  |cffffff00/ski options|r - Open Interface > AddOns > Skiedude Custom Addon settings")
        print("  |cffffff00/ski zoom [1.0-4.0]|r - Toggle or set extended max camera zoom distance")
        print("  |cffffff00/ski radial|r - Open the Custom Controller Radials editor")
        print("  |cffffff00/ski radial export [one|#]|r - Export radials as Lua preset code for Data.lua")
        print("  |cffffff00/ski radial presets [overwrite]|r - Load missing class presets from Data.lua")
        print("  |cffffff00/ski radial stick right|left|r - Choose aiming stick (default: right)")
        print("  |cffffff00/ski radial inspect|r - Open copyable gamepad & radial diagnostics")
        print("  |cffffff00/ski totems|r - Open the Shaman Call of the Elements radial swapper")
        print("  |cffffff00/ski totems macro|r - Create & pick up a macro button for the Totem Swapper")
        print("  |cffffff00/ski totems scale <0.5-2.0>|r - Set Shaman Totem HUD bar scale")
        print("  |cffffff00/ski totems lock|r / |cffffff00reset|r - Lock/unlock or reset Totem HUD bar")
        print("  |cffffff00/ski lock|r - Lock/unlock the counter frame")
        print("  |cffffff00/ski reset|r - Reset counter position")
        print("  |cffffff00/ski party [preview|lock|scale|reset]|r - Toggle or preview Cross Party Frames")
        print("  |cffffff00/ski quests [now]|r - Toggle auto-sorting quest tracker by level (lowest on top)")
        print("  |cffffff00/ski food|r - Create/pick up global auto Eat & Drink macro (|cffffff00/ski food status|r / |cffffff00toggle|r)")
        print("  |cffffff00/ski ammo|r - Toggle the ammo counter on/off")
        print("  |cffffff00/ski bags|r - Toggle the free bag slots counter on/off")
        print("  |cffffff00/ski autohide|r - Toggle hiding ammo counter when you have 0 ammo")
        print("  |cffffff00/ski cd|r - Toggle ability cooldown countdown numbers on/off")
        print("  |cffffff00/ski cd tenths|r - Toggle tenths of a second when < 3s remaining")
        print("  |cffffff00/ski cd mmss|r - Toggle MM:SS vs Nm format for minutes")
        print("  |cffffff00/ski cd size <10-32>|r - Set base font size for cooldown numbers")
        print("  |cffffff00/ski fp|r - Toggle flight path pins on the World Map")
        print("  |cffffff00/ski fp all|r - Toggle between Undiscovered-only vs. All flight paths")
        print("  |cffffff00/ski levels|r - Toggle zone level ranges (##-##) on the World Map")
    end
end

------------------------------------------------------------------------
-- Extended Max Camera Zoom
------------------------------------------------------------------------

local function SafeGetZoomCVar(name)
    if C_CVar and C_CVar.GetCVar then
        local ok, v = pcall(C_CVar.GetCVar, name)
        if ok then return v end
    elseif GetCVar then
        local ok, v = pcall(GetCVar, name)
        if ok then return v end
    end
    return nil
end

local function SafeSetZoomCVar(name, value)
    if C_CVar and C_CVar.SetCVar then
        return pcall(C_CVar.SetCVar, name, tostring(value))
    elseif SetCVar then
        return pcall(SetCVar, name, tostring(value))
    end
    return false
end

function ns.ApplyCameraZoom()
    local cfg = ns.db and ns.db.camera
    if not cfg then return end

    if cfg.extendedZoom then
        local cur = tonumber(SafeGetZoomCVar("cameraDistanceMaxZoomFactor") or "")
        if not cfg.savedFactor and cur and cur > 0 and cur <= 2.0 then
            cfg.savedFactor = cur
        end
        local factor = tonumber(cfg.maxZoomFactor) or 4.0
        SafeSetZoomCVar("cameraDistanceMaxZoomFactor", string.format("%.2f", factor))
        -- Also bump legacy cameraDistanceMax if this client exposes it
        if SafeGetZoomCVar("cameraDistanceMax") ~= nil then
            SafeSetZoomCVar("cameraDistanceMax", "50")
        end
    else
        local restore = tonumber(cfg.savedFactor) or 2.0
        SafeSetZoomCVar("cameraDistanceMaxZoomFactor", string.format("%.2f", restore))
    end
end

function ns.InitCamera()
    ns.ApplyCameraZoom()
    local camEv = CreateFrame("Frame")
    camEv:RegisterEvent("PLAYER_ENTERING_WORLD")
    camEv:SetScript("OnEvent", function()
        if ns.db and ns.db.camera and ns.db.camera.extendedZoom then
            ns.ApplyCameraZoom()
        end
    end)
end

------------------------------------------------------------------------
-- In-Game Settings (Standalone Controller Window + Interface > AddOns + Main Menu Shortcut)
------------------------------------------------------------------------

local settingsPanel
local standaloneSettingsFrame
local optionCheckboxes = {}
local optionRefreshers = {}

local function RefreshOptionsPanel()
    for _, cb in ipairs(optionCheckboxes) do
        if cb.getVal then
            cb:SetChecked(cb.getVal() and true or false)
        end
    end
    for _, fn in ipairs(optionRefreshers) do
        pcall(fn)
    end
end

local function CreateOptionsHeader(parent, text, xOff, yOff)
    local header = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    header:SetPoint("TOPLEFT", parent, "TOPLEFT", xOff, yOff)
    header:SetText(text)
    header:SetTextColor(1.0, 0.82, 0.0, 1.0)

    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetWidth(260)
    line:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -3)
    line:SetColorTexture(0.65, 0.55, 0.28, 0.55)
    return header
end

local function CreateOptionsCheckbox(parent, navNodes, labelText, tooltipText, x, y, getVal, setVal)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)

    local label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    label:SetText(labelText)
    cb.label = label

    local w = label.GetStringWidth and label:GetStringWidth() or 160
    if (issecretvalue and issecretvalue(w)) or type(w) ~= "number" or w <= 0 then
        w = 160
    end
    cb.focusRightPad = math.min(230, math.max(110, w)) + 8
    cb:SetHitRectInsets(0, -cb.focusRightPad, 0, 0)

    cb.getVal = getVal
    cb.setVal = setVal

    cb:SetScript("OnClick", function(self)
        local checked = self:GetChecked() and true or false
        if self.setVal then
            self.setVal(checked)
        end
        RefreshOptionsPanel()
    end)

    if tooltipText then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(labelText, 1.0, 0.85, 0.2)
            GameTooltip:AddLine(tooltipText, 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end

    table.insert(optionCheckboxes, cb)
    if navNodes then
        table.insert(navNodes, cb)
    end
    return cb
end

-- Attach full spatial D-Pad + Left Stick controller navigation to any settings container
local function AttachControllerNav(container, navNodes, onClose)
    local focusBox = CreateFrame("Frame", nil, container)
    focusBox:SetFrameStrata(container:GetFrameStrata() or "DIALOG")
    focusBox:SetFrameLevel((container:GetFrameLevel() or 10) + 20)
    focusBox:Hide()

    local function MakeEdge(p1, p2, w, h)
        local t = focusBox:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(0.0, 0.90, 1.0, 0.98)
        t:SetPoint(p1, focusBox, p1, 0, 0)
        t:SetPoint(p2, focusBox, p2, 0, 0)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        return t
    end
    MakeEdge("TOPLEFT", "TOPRIGHT", nil, 2)
    MakeEdge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
    MakeEdge("TOPLEFT", "BOTTOMLEFT", 2, nil)
    MakeEdge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)

    local focusedNode = nil
    local lastStickTime = 0
    local savedFreeLook = nil

    local function IsUsable(w)
        if not w or not w:IsShown() or not w:IsVisible() then return false end
        if w.IsEnabled and not w:IsEnabled() then return false end
        return true
    end

    local function SetFocusNode(w)
        if focusedNode and focusedNode.label and focusedNode.label.SetTextColor then
            focusedNode.label:SetTextColor(1.0, 1.0, 1.0, 1.0)
        end
        if not w or not IsUsable(w) then
            focusedNode = nil
            focusBox:Hide()
            return
        end
        focusedNode = w
        if w.label and w.label.SetTextColor then
            w.label:SetTextColor(1.0, 0.88, 0.25, 1.0)
        end
        focusBox:ClearAllPoints()
        focusBox:SetPoint("TOPLEFT", w, "TOPLEFT", -3, 3)
        focusBox:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", (w.focusRightPad or 0) + 3, -3)
        focusBox:SetFrameLevel((w:GetFrameLevel() or 10) + 12)
        focusBox:Show()
    end

    local function GetNodeCenter(w)
        local cx, cy = w:GetCenter()
        if not cx or not cy then return nil, nil end
        -- For checkboxes, anchor X near the checkbox's left side so vertical D-Pad stays inside the same column
        if w.focusRightPad then
            cx = cx + 30
        end
        return cx, cy
    end

    local function MoveFocus(dir)
        if not focusedNode or not IsUsable(focusedNode) then
            for _, n in ipairs(navNodes) do
                if IsUsable(n) then SetFocusNode(n); return end
            end
            return
        end

        local fx, fy = GetNodeCenter(focusedNode)
        if not fx or not fy then return end

        local best, bestScore = nil, math.huge
        for _, cand in ipairs(navNodes) do
            if cand ~= focusedNode and IsUsable(cand) then
                local cx, cy = GetNodeCenter(cand)
                if cx and cy then
                    local dx = cx - fx
                    local dy = cy - fy
                    local primary, perp = nil, nil
                    if dir == "UP" and dy > 4 then
                        primary, perp = dy, math.abs(dx)
                    elseif dir == "DOWN" and dy < -4 then
                        primary, perp = -dy, math.abs(dx)
                    elseif dir == "RIGHT" and dx > 4 then
                        primary, perp = dx, math.abs(dy)
                    elseif dir == "LEFT" and dx < -4 then
                        primary, perp = -dx, math.abs(dy)
                    end
                    if primary then
                        local score = primary + (perp * 2.4)
                        if score < bestScore then
                            bestScore = score
                            best = cand
                        end
                    end
                end
            end
        end

        if best then
            SetFocusNode(best)
        end
    end

    local function ActivateFocused()
        if not focusedNode or not IsUsable(focusedNode) then
            for _, n in ipairs(navNodes) do
                if IsUsable(n) then SetFocusNode(n); return end
            end
            return
        end
        -- CheckButton: flip checked state before running OnClick (standard Click() handles both!)
        if focusedNode.Click then
            pcall(focusedNode.Click, focusedNode, "LeftButton")
        else
            local onClick = focusedNode.GetScript and focusedNode:GetScript("OnClick")
            if onClick then onClick(focusedNode, "LeftButton") end
        end
    end

    container:SetScript("OnGamePadButtonDown", function(self, button)
        if not self:IsShown() then return end
        if button == "PADDUP" then
            MoveFocus("UP")
        elseif button == "PADDDOWN" then
            MoveFocus("DOWN")
        elseif button == "PADDLEFT" then
            MoveFocus("LEFT")
        elseif button == "PADDRIGHT" then
            MoveFocus("RIGHT")
        elseif button == "PAD1" then
            ActivateFocused()
        elseif button == "PAD2" then
            if onClose then onClose() else self:Hide() end
        end
    end)

    container:SetScript("OnGamePadStick", function(self, _, x, y, len)
        if not self:IsShown() then return end
        local mag = type(len) == "number" and len or math.sqrt((x or 0)^2 + (y or 0)^2)
        if mag < 0.55 then return end
        local now = GetTime()
        if (now - lastStickTime) < 0.16 then return end
        lastStickTime = now
        if math.abs(x or 0) > math.abs(y or 0) then
            MoveFocus((x or 0) > 0 and "RIGHT" or "LEFT")
        else
            MoveFocus((y or 0) > 0 and "UP" or "DOWN")
        end
    end)

    -- CRITICAL: Setting OnGamePadButtonDown / OnGamePadStick automatically enables gamepad capture!
    -- Explicitly disable both immediately so nothing is captured until OnShow actually opens the window.
    if container.EnableGamePadButton then pcall(container.EnableGamePadButton, container, false) end
    if container.EnableGamePadStick then pcall(container.EnableGamePadStick, container, false) end

    container:HookScript("OnShow", function(self)
        local flFn = IsGamePadFreelookEnabled or IsGamePadFreeLookEnabled
        if flFn and savedFreeLook == nil then
            local ok, v = pcall(flFn)
            savedFreeLook = ok and (v and true or false) or false
        end
        if SetGamePadFreeLook then pcall(SetGamePadFreeLook, false) end
        if self.EnableGamePadButton then pcall(self.EnableGamePadButton, self, true) end
        if self.EnableGamePadStick then pcall(self.EnableGamePadStick, self, true) end
        for _, n in ipairs(navNodes) do
            if IsUsable(n) then SetFocusNode(n); break end
        end
    end)

    container:HookScript("OnHide", function(self)
        focusBox:Hide()
        if focusedNode and focusedNode.label and focusedNode.label.SetTextColor then
            focusedNode.label:SetTextColor(1.0, 1.0, 1.0, 1.0)
        end
        focusedNode = nil
        if self.EnableGamePadButton then pcall(self.EnableGamePadButton, self, false) end
        if self.EnableGamePadStick then pcall(self.EnableGamePadStick, self, false) end
        if savedFreeLook ~= nil then
            if SetGamePadFreeLook then pcall(SetGamePadFreeLook, savedFreeLook) end
            savedFreeLook = nil
        end
    end)
end

-- Shared settings layout builder (populates both the standalone controller window and Interface > AddOns panel)
local function BuildSettingsContents(panel, isStandalone)
    local navNodes = {}
    local function AddBtn(btn)
        table.insert(navNodes, btn)
        return btn
    end

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    title:SetText("|cff00ccffSkiedude Custom Addon|r  Settings")

    if isStandalone then
        local closeBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        closeBtn:SetSize(26, 22)
        closeBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -12, -12)
        closeBtn:SetText("X")
        closeBtn:SetScript("OnClick", function() panel:Hide() end)
        AddBtn(closeBtn)
    else
        local popBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        popBtn:SetSize(166, 22)
        popBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -16, -14)
        popBtn:SetText("Controller Window")
        popBtn:SetScript("OnClick", function()
            if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then
                InterfaceOptionsFrame:Hide()
            end
            ns.OpenSettingsPanel()
        end)
        AddBtn(popBtn)
    end

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    subtitle:SetText("|cffffd84a[D-Pad / Stick]|r Move   |cffffd84a[A]|r Toggle / Click   |cffffd84a[B]|r Close")
    subtitle:SetTextColor(0.80, 0.86, 0.94, 1)

    local leftX = 16
    local rightX = 310

    -- Left Column: HUD Counters & Cooldowns
    CreateOptionsHeader(panel, "HUD Counters (Ammo & Bags)", leftX, -64)

    CreateOptionsCheckbox(panel, navNodes, "Ammo Counter", "Show ammo count on the HUD counter frame.", leftX, -88,
        function() return ns.db and ns.db.ammo and ns.db.ammo.enabled end,
        function(v) ns.db.ammo.enabled = v; if ns.UpdateAmmoDisplay then ns.UpdateAmmoDisplay() end end
    )
    CreateOptionsCheckbox(panel, navNodes, "Free Bag Slots Counter", "Show remaining free bag slots on the HUD counter frame.", leftX, -116,
        function() return ns.db and ns.db.ammo and ns.db.ammo.bagsEnabled ~= false end,
        function(v) ns.db.ammo.bagsEnabled = v; if ns.UpdateAmmoDisplay then ns.UpdateAmmoDisplay() end end
    )
    CreateOptionsCheckbox(panel, navNodes, "Auto-hide Ammo When 0", "Hide the ammo section automatically when you have 0 ammo.", leftX, -144,
        function() return ns.db and ns.db.ammo and ns.db.ammo.autoHide end,
        function(v) ns.db.ammo.autoHide = v; if ns.UpdateAmmoDisplay then ns.UpdateAmmoDisplay() end end
    )
    CreateOptionsCheckbox(panel, navNodes, "Lock Counter Position", "Lock the HUD counter frame against accidental dragging.", leftX, -172,
        function() return ns.db and ns.db.ammo and ns.db.ammo.locked end,
        function(v) ns.db.ammo.locked = v; if ns.UpdateAmmoLock then ns.UpdateAmmoLock() end end
    )

    CreateOptionsHeader(panel, "Ability Cooldown Numbers", leftX, -220)

    local cdSizeLabel
    local function RefreshCdSizeLabel()
        if cdSizeLabel and ns.db and ns.db.cooldowns then
            local sz = tonumber(ns.db.cooldowns.fontSize) or 18
            cdSizeLabel:SetText(string.format("Cooldown Font Size: |cffffff00%d|r", sz))
        end
    end
    table.insert(optionRefreshers, RefreshCdSizeLabel)

    CreateOptionsCheckbox(panel, navNodes, "Cooldown Countdowns", "Enable bold outlined gold countdown numbers on all action bar cooldowns (works in combat!).", leftX, -244,
        function() return ns.db and ns.db.cooldowns and ns.db.cooldowns.enabled end,
        function(v) ns.db.cooldowns.enabled = v; if ns.RefreshAllCooldowns then ns.RefreshAllCooldowns() end end
    )

    cdSizeLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    cdSizeLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", leftX + 6, -276)
    RefreshCdSizeLabel()

    local cdSizeMinus = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    cdSizeMinus:SetSize(24, 20)
    cdSizeMinus:SetPoint("LEFT", cdSizeLabel, "RIGHT", 10, 0)
    cdSizeMinus:SetText("-")
    cdSizeMinus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.cooldowns.fontSize) or 18
        ns.db.cooldowns.fontSize = math.max(10, cur - 2)
        if ns.RefreshAllCooldowns then ns.RefreshAllCooldowns() end
        RefreshOptionsPanel()
    end)

    local cdSizePlus = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    cdSizePlus:SetSize(24, 20)
    cdSizePlus:SetPoint("LEFT", cdSizeMinus, "RIGHT", 4, 0)
    cdSizePlus:SetText("+")
    cdSizePlus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.cooldowns.fontSize) or 18
        ns.db.cooldowns.fontSize = math.min(32, cur + 2)
        if ns.RefreshAllCooldowns then ns.RefreshAllCooldowns() end
        RefreshOptionsPanel()
    end)

    CreateOptionsHeader(panel, "Shaman Totems (Call of the Elements)", leftX, -334)

    local totemScaleLabel
    local function RefreshTotemScaleLabel()
        if totemScaleLabel and ns.db and ns.db.totems then
            local sc = tonumber(ns.db.totems.scale) or 1.0
            totemScaleLabel:SetText(string.format("Totem Bar Scale: |cffffff00%d%%|r", math.floor(sc * 100 + 0.5)))
        end
    end
    table.insert(optionRefreshers, RefreshTotemScaleLabel)

    CreateOptionsCheckbox(panel, navNodes, "Shaman Totem HUD Bar", "Show compact 4-element Call of the Elements HUD bar with active totem timers (Shamans only).", leftX, -356,
        function() return ns.db and ns.db.totems and ns.db.totems.enabled ~= false end,
        function(v) ns.db.totems.enabled = v; if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end end
    )
    CreateOptionsCheckbox(panel, navNodes, "Lock Totem HUD Bar", "Lock the Shaman Totem HUD bar position (unlock to drag anywhere on the bar; Shift-drag always moves it).", leftX, -382,
        function() return ns.db and ns.db.totems and ns.db.totems.locked == true end,
        function(v) ns.db.totems.locked = v; if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end end
    )

    totemScaleLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    totemScaleLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", leftX + 6, -412)
    RefreshTotemScaleLabel()

    local totemScaleMinus = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    totemScaleMinus:SetSize(24, 20)
    totemScaleMinus:SetPoint("LEFT", totemScaleLabel, "RIGHT", 10, 0)
    totemScaleMinus:SetText("-")
    totemScaleMinus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.totems.scale) or 1.0
        ns.db.totems.scale = math.max(0.5, math.floor((cur - 0.1) * 10 + 0.5) / 10)
        if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end
        RefreshOptionsPanel()
    end)

    local totemScalePlus = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    totemScalePlus:SetSize(24, 20)
    totemScalePlus:SetPoint("LEFT", totemScaleMinus, "RIGHT", 4, 0)
    totemScalePlus:SetText("+")
    totemScalePlus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.totems.scale) or 1.0
        ns.db.totems.scale = math.min(2.0, math.floor((cur + 0.1) * 10 + 0.5) / 10)
        if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end
        RefreshOptionsPanel()
    end)

    -- Right Column: World Map, Custom Radials, Camera & Eat/Drink
    CreateOptionsHeader(panel, "World Map (Flight Paths & Levels)", rightX, -64)

    CreateOptionsCheckbox(panel, navNodes, "Flight Path Map Pins", "Show flight master pins on the World Map.", rightX, -88,
        function() return ns.db and ns.db.flightPaths and ns.db.flightPaths.enabled end,
        function(v) ns.db.flightPaths.enabled = v; if ns.RefreshFlightPins then ns.RefreshFlightPins() end end
    )
    CreateOptionsCheckbox(panel, navNodes, "Show Discovered Flight Paths", "Show both discovered and undiscovered flight paths.", rightX, -116,
        function() return ns.db and ns.db.flightPaths and ns.db.flightPaths.showDiscovered end,
        function(v) ns.db.flightPaths.showDiscovered = v; if ns.RefreshFlightPins then ns.RefreshFlightPins() end end
    )
    CreateOptionsCheckbox(panel, navNodes, "World Map Zone Levels", "Show color-coded zone level ranges on the World Map.", rightX, -144,
        function() return ns.db and ns.db.flightPaths and ns.db.flightPaths.showZoneLevels ~= false end,
        function(v) ns.db.flightPaths.showZoneLevels = v; if ns.RefreshZoneLevelDisplay then ns.RefreshZoneLevelDisplay() end end
    )

    CreateOptionsHeader(panel, "Custom Controller Radials", rightX, -220)

    CreateOptionsCheckbox(panel, navNodes, "Custom Radial Menus", "Enable custom controller radial menus and bindings.", rightX, -244,
        function() return ns.db and ns.db.radials and ns.db.radials.enabled ~= false end,
        function(v) ns.db.radials.enabled = v; if ns.SyncAllRadials then ns.SyncAllRadials() end end
    )
    CreateOptionsCheckbox(panel, navNodes, "Yellow Triangle on Action Bars", "Show a yellow triangle above action bar buttons holding radial macros.", rightX, -272,
        function() return ns.db and ns.db.radials and ns.db.radials.showTriangles ~= false end,
        function(v) ns.db.radials.showTriangles = v; if ns.ScanActionBarRadials then ns.ScanActionBarRadials() end end
    )

    CreateOptionsHeader(panel, "Camera & Consumables", rightX, -312)

    local zoomFactorLabel
    local function RefreshZoomLabel()
        if zoomFactorLabel and ns.db and ns.db.camera then
            local factor = tonumber(ns.db.camera.maxZoomFactor) or 4.0
            zoomFactorLabel:SetText(string.format("Max Zoom Factor: |cffffff00%.1fx|r", factor))
        end
    end
    table.insert(optionRefreshers, RefreshZoomLabel)

    CreateOptionsCheckbox(panel, navNodes, "Extended Max Camera Zoom", "Unlocks cameraDistanceMaxZoomFactor up to 4.0x (beyond the native 2.0x UI slider limit) so you can zoom out much further.", rightX, -336,
        function() return ns.db and ns.db.camera and ns.db.camera.extendedZoom ~= false end,
        function(v)
            ns.db.camera.extendedZoom = v
            if ns.ApplyCameraZoom then ns.ApplyCameraZoom() end
            RefreshOptionsPanel()
        end
    )

    zoomFactorLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    zoomFactorLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", rightX + 6, -368)
    RefreshZoomLabel()

    local zoomMinus = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    zoomMinus:SetSize(24, 20)
    zoomMinus:SetPoint("LEFT", zoomFactorLabel, "RIGHT", 10, 0)
    zoomMinus:SetText("-")
    zoomMinus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.camera.maxZoomFactor) or 4.0
        ns.db.camera.maxZoomFactor = math.max(2.0, math.floor((cur - 0.2) * 10 + 0.5) / 10)
        ns.db.camera.extendedZoom = true
        ns.ApplyCameraZoom()
        RefreshOptionsPanel()
    end)

    local zoomPlus = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    zoomPlus:SetSize(24, 20)
    zoomPlus:SetPoint("LEFT", zoomMinus, "RIGHT", 4, 0)
    zoomPlus:SetText("+")
    zoomPlus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.camera.maxZoomFactor) or 4.0
        ns.db.camera.maxZoomFactor = math.min(4.0, math.floor((cur + 0.2) * 10 + 0.5) / 10)
        ns.db.camera.extendedZoom = true
        ns.ApplyCameraZoom()
        RefreshOptionsPanel()
    end)

    CreateOptionsCheckbox(panel, navNodes, "Auto Eat & Drink Macro", "Automatically creates and keeps a global (account-wide) macro 'SCAEatDrink' updated with your best conjured or regular food & water.", rightX, -396,
        function() return ns.db and ns.db.eatDrink and ns.db.eatDrink.enabled ~= false end,
        function(v)
            ns.db.eatDrink.enabled = v
            if v and ns.UpdateEatDrinkMacro then ns.UpdateEatDrinkMacro(true, false) end
        end
    )

    local eatDrinkBtn = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    eatDrinkBtn:SetSize(166, 22)
    eatDrinkBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", rightX + 26, -422)
    eatDrinkBtn:SetText("Pick Up Eat/Drink Macro")
    eatDrinkBtn:SetScript("OnClick", function()
        if ns.UpdateEatDrinkMacro then
            ns.UpdateEatDrinkMacro(true, true)
        end
    end)

    -- Left Column Bottom: Cross Party Frames (LB + D-Pad)
    CreateOptionsHeader(panel, "Cross Party Frames (LB + D-Pad)", leftX, -442)

    local partyScaleLabel
    local function RefreshPartyScaleLabel()
        if partyScaleLabel and ns.db and ns.db.partyCross then
            local sc = tonumber(ns.db.partyCross.scale) or 1.0
            partyScaleLabel:SetText(string.format("Party Cross Scale: |cffffff00%d%%|r", math.floor(sc * 100 + 0.5)))
        end
    end
    table.insert(optionRefreshers, RefreshPartyScaleLabel)

    CreateOptionsCheckbox(panel, navNodes, "Cross Party Frames", "Arranges Blizzard's built-in Raid-Style Party Frames into a D-Pad cross (Player above Top; Up=P1, Right=P2, Down=P3, Left=P4) with class colors, power bars, and dispellable debuffs. Move in Edit Mode.", leftX, -464,
        function() return ns.db and ns.db.partyCross and ns.db.partyCross.enabled ~= false end,
        function(v) ns.db.partyCross.enabled = v; if ns.UpdatePartyCrossLayout then ns.UpdatePartyCrossLayout() end end
    )

    partyScaleLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    partyScaleLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", leftX + 6, -496)
    RefreshPartyScaleLabel()

    local partyScaleMinus = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    partyScaleMinus:SetSize(24, 20)
    partyScaleMinus:SetPoint("LEFT", partyScaleLabel, "RIGHT", 10, 0)
    partyScaleMinus:SetText("-")
    partyScaleMinus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.partyCross.scale) or 1.0
        ns.db.partyCross.scale = math.max(0.6, math.floor((cur - 0.1) * 10 + 0.5) / 10)
        if ns.UpdatePartyCrossLayout then ns.UpdatePartyCrossLayout() end
        RefreshOptionsPanel()
    end)

    local partyScalePlus = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    partyScalePlus:SetSize(24, 20)
    partyScalePlus:SetPoint("LEFT", partyScaleMinus, "RIGHT", 4, 0)
    partyScalePlus:SetText("+")
    partyScalePlus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.partyCross.scale) or 1.0
        ns.db.partyCross.scale = math.min(1.6, math.floor((cur + 0.1) * 10 + 0.5) / 10)
        if ns.UpdatePartyCrossLayout then ns.UpdatePartyCrossLayout() end
        RefreshOptionsPanel()
    end)

    -- Right Column Bottom: Party Cross Preview & Quest Tracker Sort
    local partyPreviewBtn = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    partyPreviewBtn:SetSize(166, 22)
    partyPreviewBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", rightX + 26, -464)
    partyPreviewBtn:SetText("Preview Party Cross")
    partyPreviewBtn:SetScript("OnClick", function()
        if ns.TogglePartyCrossPreview then
            ns.TogglePartyCrossPreview()
            RefreshOptionsPanel()
        end
    end)

    CreateOptionsCheckbox(panel, navNodes, "Sort Quest Tracker by Level", "Sorts only the right-side tracked quest sidebar by quest level (lowest level on top, alphabetical tie-breaker). Does not change your Quest Log or Map.", rightX, -492,
        function() return ns.db and ns.db.questSort and ns.db.questSort.enabled ~= false end,
        function(v)
            ns.db.questSort.enabled = v
            if ns.SortQuestTracker then
                ns.SortQuestTracker(true)
            end
        end
    )

    -- Bottom Divider & Action Buttons
    local bottomDivider = panel:CreateTexture(nil, "ARTWORK")
    bottomDivider:SetHeight(1)
    bottomDivider:SetPoint("TOPLEFT", panel, "TOPLEFT", leftX, -522)
    bottomDivider:SetWidth(568)
    bottomDivider:SetColorTexture(0.55, 0.48, 0.26, 0.55)

    local reloadBtn = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    reloadBtn:SetSize(110, 26)
    reloadBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", leftX, -534)
    reloadBtn:SetText("Reload UI")
    reloadBtn:SetScript("OnClick", function()
        ReloadUI()
    end)

    local radialBtn = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    radialBtn:SetSize(148, 28)
    radialBtn:SetPoint("LEFT", reloadBtn, "RIGHT", 8, 0)
    radialBtn:SetText("Radial Editor")
    radialBtn:SetScript("OnClick", function()
        if isStandalone then panel:Hide() end
        if ns.ToggleRadialConfig then
            ns.ToggleRadialConfig()
        end
    end)

    local totemBtn = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    totemBtn:SetSize(146, 28)
    totemBtn:SetPoint("LEFT", radialBtn, "RIGHT", 8, 0)
    totemBtn:SetText("Totem Wheel")
    totemBtn:SetScript("OnClick", function()
        if isStandalone then panel:Hide() end
        if ns.OpenTotemWheel then
            ns.OpenTotemWheel()
        end
    end)

    local resetPosBtn = AddBtn(CreateFrame("Button", nil, panel, "UIPanelButtonTemplate"))
    resetPosBtn:SetSize(140, 28)
    resetPosBtn:SetPoint("LEFT", totemBtn, "RIGHT", 8, 0)
    resetPosBtn:SetText("Reset HUD Positions")
    resetPosBtn:SetScript("OnClick", function()
        ns.db.ammo.point = "CENTER"
        ns.db.ammo.relativePoint = "CENTER"
        ns.db.ammo.x = 0
        ns.db.ammo.y = -140
        if ns.ResetAmmoPosition then ns.ResetAmmoPosition() end
        ns.db.totems.point = "CENTER"
        ns.db.totems.relativePoint = "CENTER"
        ns.db.totems.x = 0
        ns.db.totems.y = -190
        if ns.ResetTotemHUDPosition then ns.ResetTotemHUDPosition() end
        if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end
        if ns.ResetPartyCrossPosition then ns.ResetPartyCrossPosition() end
        ns.Print("HUD positions reset to center.")
    end)

    panel:SetScript("OnShow", function()
        RefreshOptionsPanel()
    end)

    return navNodes
end

-- Add a direct "Skiedude Addon" shortcut right on the Main Menu (GameMenuFrame)
local function InstallGameMenuShortcut()
    if not GameMenuFrame then return end

    local function OpenFromGameMenu()
        if HideUIPanel then
            pcall(HideUIPanel, GameMenuFrame)
        else
            GameMenuFrame:Hide()
        end
        ns.OpenSettingsPanel()
    end

    -- Modern GameMenuFrame (InitButtons + AddButton pool):
    -- Place right below "AddOns" in the middle of the Game Menu (no extra section gap)
    -- so both mouse and controller D-Pad pass straight through it cleanly!
    if type(GameMenuFrame.InitButtons) == "function" and type(GameMenuFrame.AddButton) == "function" then
        hooksecurefunc(GameMenuFrame, "InitButtons", function(self)
            local ok, btn = pcall(self.AddButton, self, "|cff00ccffSkiedude Addon|r", OpenFromGameMenu)
            if not ok or not btn then return end

            -- Locate "AddOns" (fallback "Options") to slot right below it in the middle of the menu
            local anchor = nil
            local function ScanList(list)
                if type(list) ~= "table" then return end
                for _, b in ipairs(list) do
                    if b and b ~= btn and b.GetText then
                        local t = b:GetText()
                        if t == _G.ADDONS or t == "AddOns" then
                            anchor = b
                            return
                        elseif not anchor and (t == _G.GAMEMENU_OPTIONS or t == "Options") then
                            anchor = b
                        end
                    end
                end
            end

            if self.buttonPool and self.buttonPool.EnumerateActive then
                local active = {}
                for b in self.buttonPool:EnumerateActive() do
                    table.insert(active, b)
                end
                ScanList(active)
            end
            if not anchor and type(self.buttons) == "table" then
                ScanList(self.buttons)
            end
            if not anchor and self.GetLayoutChildren then
                local okC, children = pcall(self.GetLayoutChildren, self)
                if okC then ScanList(children) end
            end

            if anchor and type(anchor.layoutIndex) == "number" then
                btn.layoutIndex = anchor.layoutIndex + 0.5
                btn.topPadding = nil
            end

            -- Keep self.buttons array in exact visual order if GameMenuFrame tracks one for D-Pad focus
            if type(self.buttons) == "table" and anchor then
                for i = #self.buttons, 1, -1 do
                    if self.buttons[i] == btn then
                        table.remove(self.buttons, i)
                    end
                end
                for i, b in ipairs(self.buttons) do
                    if b == anchor then
                        table.insert(self.buttons, i + 1, btn)
                        break
                    end
                end
            end

            if self.MarkDirty then pcall(self.MarkDirty, self) end
            if self.Layout then pcall(self.Layout, self) end
        end)
        return
    end

    -- Classic GameMenuFrame fallback: insert button below AddOns / Macros and resize cleanly
    if not _G.SCAGameMenuButton then
        local btn = CreateFrame("Button", "SCAGameMenuButton", GameMenuFrame, "GameMenuButtonTemplate")
        btn:SetText("|cff00ccffSkiedude Addon|r")
        btn:SetScript("OnClick", OpenFromGameMenu)

        local function LayoutClassicMenuButton()
            local anchor = _G.GameMenuButtonAddons or _G.GameMenuButtonMacros or _G.GameMenuButtonOptions
            if not anchor then return end
            btn:SetSize(anchor:GetWidth() or 144, anchor:GetHeight() or 21)
            btn:ClearAllPoints()
            btn:SetPoint("TOP", anchor, "BOTTOM", 0, -4)
            btn:Show()

            -- Shift buttons below anchor down once per show if needed
            local below = _G.GameMenuButtonLogout
            if below and not btn._shiftedHeight then
                local pt, rel, relPt, ox, oy = below:GetPoint(1)
                if rel == anchor then
                    below:ClearAllPoints()
                    below:SetPoint(pt or "TOP", btn, relPt or "BOTTOM", ox or 0, oy or -16)
                end
                local curH = GameMenuFrame:GetHeight()
                if type(curH) == "number" and curH > 0 then
                    GameMenuFrame:SetHeight(curH + (btn:GetHeight() or 21) + 6)
                end
                btn._shiftedHeight = true
            end
        end

        GameMenuFrame:HookScript("OnShow", function()
            pcall(LayoutClassicMenuButton)
        end)
    end
end

function ns.OpenSettingsPanel()
    if standaloneSettingsFrame then
        if standaloneSettingsFrame:IsShown() then
            standaloneSettingsFrame:Hide()
        else
            RefreshOptionsPanel()
            standaloneSettingsFrame:Show()
        end
        return
    end
    if InterfaceOptionsFrame and InterfaceOptionsFrame_OpenToCategory and settingsPanel then
        InterfaceOptionsFrame_OpenToCategory(settingsPanel)
        InterfaceOptionsFrame_OpenToCategory(settingsPanel)
    elseif Settings and Settings.OpenToCategory and ns.settingsCategory then
        local id = ns.settingsCategory.GetID and ns.settingsCategory:GetID() or ns.settingsCategory.ID
        if id then
            Settings.OpenToCategory(id)
        end
    end
end

function ns.InitOptions()
    if settingsPanel then return end

    -- 1. Standalone Controller-First Settings Window (opened from Main Menu -> "Skiedude Addon" or /ski options)
    local win = CreateFrame("Frame", "SCASettingsFrame", UIParent)
    win:SetSize(600, 574)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 16)
    win:SetFrameStrata("DIALOG")
    win:SetFrameLevel(80)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:Hide()

    local wBg = win:CreateTexture(nil, "BACKGROUND", nil, -2)
    wBg:SetAllPoints()
    wBg:SetColorTexture(0.06, 0.06, 0.08, 0.96)
    local wBorder = win:CreateTexture(nil, "BACKGROUND", nil, -3)
    wBorder:SetPoint("TOPLEFT", -1, 1)
    wBorder:SetPoint("BOTTOMRIGHT", 1, -1)
    wBorder:SetColorTexture(0.62, 0.52, 0.26, 0.95)

    if UISpecialFrames then
        table.insert(UISpecialFrames, "SCASettingsFrame")
    end

    local winNodes = BuildSettingsContents(win, true)
    AttachControllerNav(win, winNodes, function() win:Hide() end)
    standaloneSettingsFrame = win

    -- 2. Standard Interface > AddOns > Skiedude Custom Addon panel (starts hidden, no global gamepad capture)
    local panel = CreateFrame("Frame", "SCAOptionsPanel", UIParent)
    panel:Hide()
    panel.name = "Skiedude Custom Addon"
    settingsPanel = panel

    BuildSettingsContents(panel, false)

    if InterfaceOptionsFrame and InterfaceOptions_AddCategory then
        pcall(InterfaceOptions_AddCategory, panel)
    elseif Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, panel, "Skiedude Custom Addon")
        if ok and category then
            pcall(Settings.RegisterAddOnCategory, category)
            ns.settingsCategory = category
        end
    end

    -- 3. Main Menu (ESC / Start) shortcut straight to Skiedude Addon settings
    InstallGameMenuShortcut()
end
