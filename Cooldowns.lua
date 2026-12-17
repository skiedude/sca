local addonName, ns = ...

local styledCooldowns = {}
local pendingHideUpdates = {}

local FONT_FACE = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local BASE_ICON_SIZE = 36 -- Standard Blizzard ActionButton size

local function IsSecret(val)
    return issecretvalue and issecretvalue(val) or false
end

local function SafeSetCVar(name, value)
    if C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, name, tostring(value))
    elseif SetCVar then
        pcall(SetCVar, name, tostring(value))
    end
end

local function IsSafeCooldown(cooldown)
    if not cooldown then
        return false
    end
    if cooldown.IsForbidden and cooldown:IsForbidden() then
        return false
    end
    local parent = cooldown.GetParent and cooldown:GetParent()
    if parent and parent.IsForbidden and parent:IsForbidden() then
        return false
    end
    return true
end

-- Locate Blizzard's native engine-driven countdown FontString on a Cooldown frame.
-- Styling the native FontString works 100% IN COMBAT even when start/duration are secret values!
local function FindNativeCountdownFontString(cooldown)
    if not IsSafeCooldown(cooldown) then
        return nil
    end
    if cooldown.GetCountdownFontString then
        local ok, fs = pcall(cooldown.GetCountdownFontString, cooldown)
        if ok and fs and not IsSecret(fs) then
            return fs
        end
    end
    if cooldown.GetRegions then
        local ok, r1, r2, r3, r4, r5 = pcall(cooldown.GetRegions, cooldown)
        if ok then
            local regs = { r1, r2, r3, r4, r5 }
            for _, region in ipairs(regs) do
                if region and region.GetObjectType then
                    local okType, objType = pcall(region.GetObjectType, region)
                    if okType and objType == "FontString" then
                        return region
                    end
                end
            end
        end
    end
    return nil
end

local function SetNativeCountdownHidden(cooldown, wantHide)
    if not IsSafeCooldown(cooldown) or not cooldown.SetHideCountdownNumbers then
        return
    end
    wantHide = not not wantHide

    if cooldown.GetHideCountdownNumbers then
        local ok, current = pcall(cooldown.GetHideCountdownNumbers, cooldown)
        if ok and not IsSecret(current) and current == wantHide then
            pendingHideUpdates[cooldown] = nil
            return
        end
    end

    if InCombatLockdown() then
        pendingHideUpdates[cooldown] = wantHide
        return
    end

    pendingHideUpdates[cooldown] = nil
    pcall(cooldown.SetHideCountdownNumbers, cooldown, wantHide)
end

local function ComputeFontSize(cooldown)
    local db = ns.db and ns.db.cooldowns
    local baseSize = (db and db.fontSize) or 18
    local width = 0

    if IsSafeCooldown(cooldown) then
        local okW, w = pcall(cooldown.GetWidth, cooldown)
        if okW and type(w) == "number" and not IsSecret(w) and w > 0 then
            width = w
        else
            local parent = cooldown.GetParent and cooldown:GetParent()
            if parent and not (parent.IsForbidden and parent:IsForbidden()) and parent.GetWidth then
                local okPW, pw = pcall(parent.GetWidth, parent)
                if okPW and type(pw) == "number" and not IsSecret(pw) and pw > 0 then
                    width = pw
                end
            end
        end
    end

    if width <= 0 then
        width = BASE_ICON_SIZE
    end

    local ratio = width / BASE_ICON_SIZE
    if ratio < 0.55 then ratio = 0.55 end
    if ratio > 2.0 then ratio = 2.0 end

    local finalSize = math.floor((baseSize * ratio) + 0.5)
    if finalSize < 9 then finalSize = 9 end
    return finalSize
end

local function StyleNativeCooldown(cooldown)
    local db = ns.db and ns.db.cooldowns
    local enabled = db and db.enabled or false

    if not IsSafeCooldown(cooldown) then
        return
    end

    styledCooldowns[cooldown] = true

    if cooldown.noCooldownCount or not enabled then
        SetNativeCountdownHidden(cooldown, true)
        return
    end

    -- Keep Blizzard's native engine countdown ENABLED so it renders seamlessly in combat
    -- even when start/duration timestamps are secret values!
    SetNativeCountdownHidden(cooldown, false)

    local fs = FindNativeCountdownFontString(cooldown)
    if fs then
        local fontSize = ComputeFontSize(cooldown)
        pcall(fs.SetFont, fs, FONT_FACE, fontSize, "OUTLINE")
        pcall(fs.SetTextColor, fs, 1.0, 0.86, 0.14, 1.0)
        pcall(fs.SetShadowColor, fs, 0, 0, 0, 0.95)
        pcall(fs.SetShadowOffset, fs, 1, -1)
    end
end

local function FlushPendingHideUpdates()
    if InCombatLockdown() then
        return
    end
    for cooldown, wantHide in pairs(pendingHideUpdates) do
        pendingHideUpdates[cooldown] = nil
        SetNativeCountdownHidden(cooldown, wantHide)
    end
end

local function OnCooldownActivity(cooldown)
    if not IsSafeCooldown(cooldown) then
        return
    end
    StyleNativeCooldown(cooldown)
end

local ACTION_BUTTON_PREFIXES = {
    "ActionButton",
    "MultiBarBottomLeftButton",
    "MultiBarBottomRightButton",
    "MultiBarRightButton",
    "MultiBarLeftButton",
    "MultiBar5Button",
    "MultiBar6Button",
    "MultiBar7Button",
    "BonusActionButton",
    "PetActionButton",
    "StanceButton",
    "ShapeshiftButton",
}

function ns.RefreshAllCooldowns()
    local db = ns.db and ns.db.cooldowns
    local enabled = db and db.enabled or false

    -- Toggle Blizzard's engine countdown CVar so combat & controller action bars render numbers natively
    if not InCombatLockdown() then
        SafeSetCVar("countdownForCooldowns", enabled and "1" or "0")
    end

    -- Refresh every cooldown frame we have already seen (including controller crossbar buttons!)
    for cooldown in pairs(styledCooldowns) do
        if IsSafeCooldown(cooldown) then
            StyleNativeCooldown(cooldown)
        else
            styledCooldowns[cooldown] = nil
        end
    end

    -- Pre-style standard action buttons
    for _, prefix in ipairs(ACTION_BUTTON_PREFIXES) do
        for i = 1, 12 do
            local btn = _G[prefix .. i]
            local cd = btn and (btn.cooldown or _G[prefix .. i .. "Cooldown"])
            if cd then
                StyleNativeCooldown(cd)
            end
        end
    end

    -- Also discover any extra Cooldown frames (e.g. WoW Forever controller crossbar buttons)
    if EnumerateFrames then
        local frame = EnumerateFrames()
        local guard = 0
        while frame and guard < 15000 do
            guard = guard + 1
            if IsSafeCooldown(frame) and frame.GetObjectType then
                local okType, objType = pcall(frame.GetObjectType, frame)
                if okType and objType == "Cooldown" then
                    StyleNativeCooldown(frame)
                end
            end
            frame = EnumerateFrames(frame)
        end
    end
end

function ns.InitCooldowns()
    local sampleCooldown = ActionButton1Cooldown
    if not sampleCooldown then
        sampleCooldown = CreateFrame("Cooldown")
        sampleCooldown:Hide()
    end

    local mt = getmetatable(sampleCooldown)
    local index = mt and mt.__index

    if type(index) == "table" then
        if type(index.SetCooldown) == "function" then
            hooksecurefunc(index, "SetCooldown", OnCooldownActivity)
        end
        if type(index.SetCooldownDuration) == "function" then
            hooksecurefunc(index, "SetCooldownDuration", OnCooldownActivity)
        end
        if type(index.SetCooldownFromDurationObject) == "function" then
            hooksecurefunc(index, "SetCooldownFromDurationObject", OnCooldownActivity)
        end
    end

    local evFrame = CreateFrame("Frame")
    evFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    evFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    evFrame:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            FlushPendingHideUpdates()
        elseif event == "PLAYER_ENTERING_WORLD" then
            ns.RefreshAllCooldowns()
        end
    end)

    ns.RefreshAllCooldowns()
end
