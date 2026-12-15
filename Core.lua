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
    local realm = GetRealmName() or "Forever"
    return name .. "-" .. realm
end

function ns.GetCharDB()
    SCADB = SCADB or {}
    SCADB.characters = SCADB.characters or {}
    local key = ns.GetCharKey()
    if not SCADB.characters[key] then
        SCADB.characters[key] = {
            knownNodes = {}, -- [nodeID or normalizedName] = true
        }
    end
    return SCADB.characters[key]
end

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[Skiedude]|r " .. tostring(msg))
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        SCADB = CopyDefaults(defaults, SCADB)
        ns.db = SCADB
    elseif event == "PLAYER_LOGIN" then
        ns.db = CopyDefaults(defaults, SCADB)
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
        SafeInit("FlightPaths", ns.InitFlightPaths)
        SafeInit("Cooldowns", ns.InitCooldowns)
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
            if ns.SyncAllRadials then ns.SyncAllRadials() end
            ns.Print("Rescanned controller radials and action bars.")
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
-- In-Game Options > AddOns > Skiedude Custom Addon Settings Page
------------------------------------------------------------------------

local settingsPanel
local optionCheckboxes = {}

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

local function CreateOptionsCheckbox(parent, labelText, tooltipText, x, y, getVal, setVal)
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
    cb:SetHitRectInsets(0, -(math.min(240, math.max(120, w)) + 8), 0, 0)

    cb.getVal = getVal
    cb.setVal = setVal

    cb:SetScript("OnClick", function(self)
        local checked = self:GetChecked() and true or false
        if self.setVal then
            self.setVal(checked)
        end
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
    return cb
end

local function RefreshOptionsPanel()
    for _, cb in ipairs(optionCheckboxes) do
        if cb.getVal then
            cb:SetChecked(cb.getVal() and true or false)
        end
    end
end

function ns.OpenSettingsPanel()
    if InterfaceOptionsFrame and InterfaceOptionsFrame_OpenToCategory and settingsPanel then
        InterfaceOptionsFrame_OpenToCategory(settingsPanel)
        InterfaceOptionsFrame_OpenToCategory(settingsPanel)
        return
    end
    if Settings and Settings.OpenToCategory and ns.settingsCategory then
        local id = ns.settingsCategory.GetID and ns.settingsCategory:GetID() or ns.settingsCategory.ID
        if id then
            Settings.OpenToCategory(id)
        end
    end
end

function ns.InitOptions()
    if settingsPanel then return end

    local panel = CreateFrame("Frame", "SCAOptionsPanel", UIParent)
    panel.name = "Skiedude Custom Addon"
    settingsPanel = panel

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    title:SetText("|cff00ccffSkiedude Custom Addon|r  Settings")

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    subtitle:SetText("Check or uncheck any feature to enable/disable it. Click Reload UI below whenever you want to reload.")
    subtitle:SetTextColor(0.75, 0.78, 0.82, 1)

    local leftX = 16
    local rightX = 310

    -- Left Column: HUD Counters & Cooldowns
    CreateOptionsHeader(panel, "HUD Counters (Ammo & Bags)", leftX, -64)

    CreateOptionsCheckbox(panel, "Ammo Counter", "Show ammo count on the HUD counter frame.", leftX, -88,
        function() return ns.db and ns.db.ammo and ns.db.ammo.enabled end,
        function(v) ns.db.ammo.enabled = v; if ns.UpdateAmmoDisplay then ns.UpdateAmmoDisplay() end end
    )
    CreateOptionsCheckbox(panel, "Free Bag Slots Counter", "Show remaining free bag slots on the HUD counter frame.", leftX, -116,
        function() return ns.db and ns.db.ammo and ns.db.ammo.bagsEnabled ~= false end,
        function(v) ns.db.ammo.bagsEnabled = v; if ns.UpdateAmmoDisplay then ns.UpdateAmmoDisplay() end end
    )
    CreateOptionsCheckbox(panel, "Auto-hide Ammo When 0", "Hide the ammo section automatically when you have 0 ammo.", leftX, -144,
        function() return ns.db and ns.db.ammo and ns.db.ammo.autoHide end,
        function(v) ns.db.ammo.autoHide = v; if ns.UpdateAmmoDisplay then ns.UpdateAmmoDisplay() end end
    )
    CreateOptionsCheckbox(panel, "Lock Counter Position", "Lock the HUD counter frame against accidental dragging.", leftX, -172,
        function() return ns.db and ns.db.ammo and ns.db.ammo.locked end,
        function(v) ns.db.ammo.locked = v; if ns.UpdateAmmoLock then ns.UpdateAmmoLock() end end
    )

    CreateOptionsHeader(panel, "Ability Cooldown Numbers", leftX, -220)

    CreateOptionsCheckbox(panel, "Cooldown Countdowns", "Show bold countdown numbers on action bar cooldowns.", leftX, -244,
        function() return ns.db and ns.db.cooldowns and ns.db.cooldowns.enabled end,
        function(v) ns.db.cooldowns.enabled = v; if ns.RefreshAllCooldowns then ns.RefreshAllCooldowns() end end
    )
    CreateOptionsCheckbox(panel, "Show Tenths (< 3s)", "Show tenths of a second (e.g. 2.4) when under 3 seconds.", leftX, -272,
        function() return ns.db and ns.db.cooldowns and ns.db.cooldowns.tenths end,
        function(v) ns.db.cooldowns.tenths = v; if ns.RefreshAllCooldowns then ns.RefreshAllCooldowns() end end
    )
    CreateOptionsCheckbox(panel, "Show MM:SS Format (< 10m)", "Display M:SS instead of Nm for cooldowns under 10 minutes.", leftX, -300,
        function() return ns.db and ns.db.cooldowns and ns.db.cooldowns.mmss end,
        function(v) ns.db.cooldowns.mmss = v; if ns.RefreshAllCooldowns then ns.RefreshAllCooldowns() end end
    )

    CreateOptionsHeader(panel, "Shaman Totems (Call of the Elements)", leftX, -334)

    local totemScaleLabel
    local function RefreshTotemScaleLabel()
        if totemScaleLabel and ns.db and ns.db.totems then
            local sc = tonumber(ns.db.totems.scale) or 1.0
            totemScaleLabel:SetText(string.format("Totem Bar Scale: |cffffff00%d%%|r", math.floor(sc * 100 + 0.5)))
        end
    end

    CreateOptionsCheckbox(panel, "Shaman Totem HUD Bar", "Show compact 4-element Call of the Elements HUD bar with active totem timers (Shamans only).", leftX, -356,
        function() return ns.db and ns.db.totems and ns.db.totems.enabled ~= false end,
        function(v) ns.db.totems.enabled = v; if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end end
    )
    CreateOptionsCheckbox(panel, "Lock Totem HUD Bar", "Lock the Shaman Totem HUD bar position (unlock to drag anywhere on the bar; Shift-drag always moves it).", leftX, -382,
        function() return ns.db and ns.db.totems and ns.db.totems.locked == true end,
        function(v) ns.db.totems.locked = v; if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end end
    )

    totemScaleLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    totemScaleLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", leftX + 6, -412)
    RefreshTotemScaleLabel()

    local totemScaleMinus = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    totemScaleMinus:SetSize(24, 20)
    totemScaleMinus:SetPoint("LEFT", totemScaleLabel, "RIGHT", 10, 0)
    totemScaleMinus:SetText("-")
    totemScaleMinus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.totems.scale) or 1.0
        ns.db.totems.scale = math.max(0.5, math.floor((cur - 0.1) * 10 + 0.5) / 10)
        if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end
        RefreshTotemScaleLabel()
    end)

    local totemScalePlus = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    totemScalePlus:SetSize(24, 20)
    totemScalePlus:SetPoint("LEFT", totemScaleMinus, "RIGHT", 4, 0)
    totemScalePlus:SetText("+")
    totemScalePlus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.totems.scale) or 1.0
        ns.db.totems.scale = math.min(2.0, math.floor((cur + 0.1) * 10 + 0.5) / 10)
        if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end
        RefreshTotemScaleLabel()
    end)

    -- Right Column: World Map & Custom Controller Radials
    CreateOptionsHeader(panel, "World Map (Flight Paths & Levels)", rightX, -64)

    CreateOptionsCheckbox(panel, "Flight Path Map Pins", "Show flight master pins on the World Map.", rightX, -88,
        function() return ns.db and ns.db.flightPaths and ns.db.flightPaths.enabled end,
        function(v) ns.db.flightPaths.enabled = v; if ns.RefreshFlightPins then ns.RefreshFlightPins() end end
    )
    CreateOptionsCheckbox(panel, "Show Discovered Flight Paths", "Show both discovered and undiscovered flight paths.", rightX, -116,
        function() return ns.db and ns.db.flightPaths and ns.db.flightPaths.showDiscovered end,
        function(v) ns.db.flightPaths.showDiscovered = v; if ns.RefreshFlightPins then ns.RefreshFlightPins() end end
    )
    CreateOptionsCheckbox(panel, "World Map Zone Levels", "Show color-coded zone level ranges on the World Map.", rightX, -144,
        function() return ns.db and ns.db.flightPaths and ns.db.flightPaths.showZoneLevels ~= false end,
        function(v) ns.db.flightPaths.showZoneLevels = v; if ns.RefreshZoneLevelDisplay then ns.RefreshZoneLevelDisplay() end end
    )

    CreateOptionsHeader(panel, "Custom Controller Radials", rightX, -220)

    CreateOptionsCheckbox(panel, "Custom Radial Menus", "Enable custom controller radial menus and bindings.", rightX, -244,
        function() return ns.db and ns.db.radials and ns.db.radials.enabled ~= false end,
        function(v) ns.db.radials.enabled = v; if ns.SyncAllRadials then ns.SyncAllRadials() end end
    )
    CreateOptionsCheckbox(panel, "Yellow Triangle on Action Bars", "Show a yellow triangle above action bar buttons holding radial macros.", rightX, -272,
        function() return ns.db and ns.db.radials and ns.db.radials.showTriangles ~= false end,
        function(v) ns.db.radials.showTriangles = v; if ns.ScanActionBarRadials then ns.ScanActionBarRadials() end end
    )

    CreateOptionsHeader(panel, "Camera", rightX, -312)

    local zoomFactorLabel
    local function RefreshZoomLabel()
        if zoomFactorLabel and ns.db and ns.db.camera then
            local factor = tonumber(ns.db.camera.maxZoomFactor) or 4.0
            zoomFactorLabel:SetText(string.format("Max Zoom Factor: |cffffff00%.1fx|r", factor))
        end
    end

    CreateOptionsCheckbox(panel, "Extended Max Camera Zoom", "Unlocks cameraDistanceMaxZoomFactor up to 4.0x (beyond the native 2.0x UI slider limit) so you can zoom out much further.", rightX, -336,
        function() return ns.db and ns.db.camera and ns.db.camera.extendedZoom ~= false end,
        function(v)
            ns.db.camera.extendedZoom = v
            if ns.ApplyCameraZoom then ns.ApplyCameraZoom() end
            RefreshZoomLabel()
        end
    )

    zoomFactorLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    zoomFactorLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", rightX + 6, -368)
    RefreshZoomLabel()

    local zoomMinus = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    zoomMinus:SetSize(24, 20)
    zoomMinus:SetPoint("LEFT", zoomFactorLabel, "RIGHT", 10, 0)
    zoomMinus:SetText("-")
    zoomMinus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.camera.maxZoomFactor) or 4.0
        ns.db.camera.maxZoomFactor = math.max(2.0, math.floor((cur - 0.2) * 10 + 0.5) / 10)
        ns.db.camera.extendedZoom = true
        ns.ApplyCameraZoom()
        RefreshOptionsPanel()
        RefreshZoomLabel()
    end)

    local zoomPlus = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    zoomPlus:SetSize(24, 20)
    zoomPlus:SetPoint("LEFT", zoomMinus, "RIGHT", 4, 0)
    zoomPlus:SetText("+")
    zoomPlus:SetScript("OnClick", function()
        local cur = tonumber(ns.db.camera.maxZoomFactor) or 4.0
        ns.db.camera.maxZoomFactor = math.min(4.0, math.floor((cur + 0.2) * 10 + 0.5) / 10)
        ns.db.camera.extendedZoom = true
        ns.ApplyCameraZoom()
        RefreshOptionsPanel()
        RefreshZoomLabel()
    end)

    -- Bottom Divider & Buttons
    local bottomDivider = panel:CreateTexture(nil, "ARTWORK")
    bottomDivider:SetHeight(1)
    bottomDivider:SetPoint("TOPLEFT", panel, "TOPLEFT", leftX, -442)
    bottomDivider:SetWidth(560)
    bottomDivider:SetColorTexture(0.55, 0.48, 0.26, 0.55)

    local reloadBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    reloadBtn:SetSize(110, 28)
    reloadBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", leftX, -456)
    reloadBtn:SetText("Reload UI")
    reloadBtn:SetScript("OnClick", function()
        ReloadUI()
    end)

    local radialBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    radialBtn:SetSize(148, 28)
    radialBtn:SetPoint("LEFT", reloadBtn, "RIGHT", 8, 0)
    radialBtn:SetText("Radial Editor (/ski)")
    radialBtn:SetScript("OnClick", function()
        if ns.ToggleRadialConfig then
            ns.ToggleRadialConfig()
        end
    end)

    local totemBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    totemBtn:SetSize(146, 28)
    totemBtn:SetPoint("LEFT", radialBtn, "RIGHT", 8, 0)
    totemBtn:SetText("Totem Wheel")
    totemBtn:SetScript("OnClick", function()
        if ns.OpenTotemWheel then
            ns.OpenTotemWheel()
        end
    end)

    local resetPosBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetPosBtn:SetSize(136, 28)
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
        ns.Print("HUD positions reset to center.")
    end)

    panel:SetScript("OnShow", function()
        RefreshOptionsPanel()
        RefreshZoomLabel()
        RefreshTotemScaleLabel()
    end)

    -- Register with Interface > AddOns (classic/WoW Forever InterfaceOptionsFrame) or modern Settings UI
    if InterfaceOptionsFrame and InterfaceOptions_AddCategory then
        pcall(InterfaceOptions_AddCategory, panel)
    elseif Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, panel, "Skiedude Custom Addon")
        if ok and category then
            pcall(Settings.RegisterAddOnCategory, category)
            ns.settingsCategory = category
        end
    end
end
