local addonName, ns = ...

local activeTimers = {}
local hookedCooldowns = {}
local pendingHideUpdates = {}

local FONT_FACE = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local BASE_ICON_SIZE = 36 -- Standard Blizzard ActionButton size

-- Guard against WoW 12.0+ / Forever "secret" values where arithmetic/comparisons error
local function IsSecret(val)
    return issecretvalue and issecretvalue(val) or false
end

-- Check that a cooldown frame (and its parent chain) is not forbidden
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

-- Safely toggle Blizzard's native countdown numbers without touching frames in combat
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

local function FlushPendingHideUpdates()
    if InCombatLockdown() then
        return
    end
    for cooldown, wantHide in pairs(pendingHideUpdates) do
        pendingHideUpdates[cooldown] = nil
        SetNativeCountdownHidden(cooldown, wantHide)
    end
end

-- Format remaining time (in seconds) and return: text, r, g, b, fontScale, nextUpdateDelay
local function FormatCooldownTime(remaining, db)
    if remaining <= 0 then
        return nil
    end

    -- Under 5 seconds: Red/Orange alert color
    if remaining < 5 then
        local text
        if db.tenths and remaining < 3 then
            text = string.format("%.1f", remaining)
        else
            text = tostring(math.ceil(remaining))
        end
        return text, 1.0, 0.25, 0.25, 1.1, 0.05
    end

    -- Under 60 seconds: Yellow seconds
    if remaining < 60 then
        return tostring(math.floor(remaining + 0.5)), 1.0, 0.85, 0.1, 1.0, 0.1
    end

    -- Under 10 minutes: Optional MM:SS format or concise Nm format
    if remaining < 600 and db.mmss then
        local mins = math.floor(remaining / 60)
        local secs = math.floor(remaining % 60)
        return string.format("%d:%02d", mins, secs), 1.0, 1.0, 1.0, 0.8, 0.2
    end

    -- Under 1 hour: White minutes (e.g., "3m")
    if remaining < 3600 then
        local mins = math.ceil(remaining / 60)
        return string.format("%dm", mins), 0.95, 0.95, 0.95, 0.9, 0.5
    end

    -- 1 hour or longer: Light gray hours (e.g., "2h")
    local hours = math.ceil(remaining / 3600)
    return string.format("%dh", hours), 0.75, 0.75, 0.75, 0.85, 1.0
end

-- Update the font size of a timer based on its parent cooldown frame dimensions and scale multiplier
local function UpdateTimerFont(timer, fontScale)
    local db = ns.db and ns.db.cooldowns
    local baseSize = (db and db.fontSize) or 18
    local cd = timer.cooldown

    local width = 0
    if IsSafeCooldown(cd) then
        local w = cd:GetWidth()
        if w and not IsSecret(w) and w > 0 then
            width = w
        else
            local parent = cd:GetParent()
            if parent and not (parent.IsForbidden and parent:IsForbidden()) then
                local pw = parent:GetWidth()
                if pw and not IsSecret(pw) and pw > 0 then
                    width = pw
                end
            end
        end
    end
    if width <= 0 then
        width = BASE_ICON_SIZE
    end

    local ratio = width / BASE_ICON_SIZE
    -- Clamp ratio so tiny or huge frames stay legible
    if ratio < 0.5 then ratio = 0.5 end
    if ratio > 2.0 then ratio = 2.0 end

    local finalSize = math.floor((baseSize * ratio * (fontScale or 1.0)) + 0.5)
    if finalSize < 8 then finalSize = 8 end

    if timer.currentFontSize ~= finalSize then
        timer.text:SetFont(FONT_FACE, finalSize, "OUTLINE")
        timer.currentFontSize = finalSize
    end
end

local function StopTimer(timer)
    if not timer then return end
    timer.enabled = false
    timer.start = 0
    timer.duration = 0
    activeTimers[timer] = nil
    if timer:IsShown() then
        timer:Hide()
    end
end

local function Timer_OnUpdate(self, elapsed)
    self.nextUpdate = (self.nextUpdate or 0) - elapsed
    if self.nextUpdate > 0 then
        return
    end

    local db = ns.db and ns.db.cooldowns
    if not db or not db.enabled then
        StopTimer(self)
        return
    end

    local cd = self.cooldown
    if not IsSafeCooldown(cd) or not cd:IsVisible() then
        StopTimer(self)
        return
    end

    local remaining = (self.start + self.duration) - GetTime()
    if remaining <= 0.05 then
        StopTimer(self)
        return
    end

    local text, r, g, b, fontScale, delay = FormatCooldownTime(remaining, db)
    if not text then
        StopTimer(self)
        return
    end

    UpdateTimerFont(self, fontScale)
    self.text:SetText(text)
    self.text:SetTextColor(r, g, b, 1)
    self.nextUpdate = delay or 0.1
end

local function GetOrCreateTimer(cooldown)
    local timer = hookedCooldowns[cooldown]
    if timer then
        return timer
    end

    -- Overlay frame parented to the Cooldown frame so it sits above the swipe animation.
    -- Scripts are attached only to our own overlay frame (never HookScript on Blizzard frames)
    -- to avoid tainting or mutating protected frames during combat.
    timer = CreateFrame("Frame", nil, cooldown)
    timer:SetAllPoints(cooldown)
    local level = cooldown:GetFrameLevel() or 0
    timer:SetFrameLevel(math.min(level + 5, 10000))
    timer:Hide()

    local text = timer:CreateFontString(nil, "OVERLAY")
    text:SetPoint("CENTER", timer, "CENTER", 0, 0)
    text:SetJustifyH("CENTER")
    text:SetJustifyV("MIDDLE")
    text:SetFont(FONT_FACE, 18, "OUTLINE")
    text:SetShadowColor(0, 0, 0, 0.9)
    text:SetShadowOffset(1, -1)

    timer.text = text
    timer.cooldown = cooldown
    timer:SetScript("OnUpdate", Timer_OnUpdate)

    -- Automatically stop when parent cooldown hides (fires on child when parent hides)
    timer:SetScript("OnHide", function(self)
        if self.enabled then
            StopTimer(self)
        end
    end)

    -- Automatically adjust font when parent cooldown resizes (via SetAllPoints)
    timer:SetScript("OnSizeChanged", function(self)
        self.currentFontSize = nil
    end)

    hookedCooldowns[cooldown] = timer
    return timer
end

local function ShouldShowCooldown(cooldown, start, duration)
    local db = ns.db and ns.db.cooldowns
    if not db or not db.enabled then
        return false
    end

    if not IsSafeCooldown(cooldown) then
        return false
    end

    -- Respect frames explicitly marked to suppress cooldown counts
    if cooldown.noCooldownCount then
        return false
    end

    -- Ignore secret values or invalid timestamps
    if IsSecret(start) or IsSecret(duration) then
        return false
    end
    if type(start) ~= "number" or type(duration) ~= "number" or start <= 0 then
        return false
    end

    -- Ignore Global Cooldown (GCD <= minDuration, default 1.55s)
    local minDuration = db.minDuration or 1.55
    if duration <= minDuration then
        return false
    end

    -- Ignore tiny decorative frames (< 14px wide) if their size is already known
    local width = cooldown:GetWidth()
    if IsSecret(width) or not width or width <= 0 then
        local parent = cooldown:GetParent()
        if parent and not (parent.IsForbidden and parent:IsForbidden()) then
            width = parent:GetWidth()
        end
    end
    if width and not IsSecret(width) and width > 0 and width < 14 then
        return false
    end

    return true
end

local function OnSetCooldown(cooldown, start, duration)
    if not IsSafeCooldown(cooldown) then
        return
    end

    if not ShouldShowCooldown(cooldown, start, duration) then
        local existing = hookedCooldowns[cooldown]
        if existing then
            StopTimer(existing)
        end
        return
    end

    local remaining = (start + duration) - GetTime()
    if remaining <= 0.05 then
        local existing = hookedCooldowns[cooldown]
        if existing then
            StopTimer(existing)
        end
        return
    end

    -- Suppress Blizzard's native countdown numbers (deferred if in combat)
    SetNativeCountdownHidden(cooldown, true)

    local timer = GetOrCreateTimer(cooldown)
    timer.start = start
    timer.duration = duration
    timer.enabled = true
    timer.nextUpdate = 0
    timer.currentFontSize = nil
    activeTimers[timer] = true
    timer:Show()
    Timer_OnUpdate(timer, 0)
end

local function OnClearCooldown(cooldown)
    if not cooldown then return end
    local existing = hookedCooldowns[cooldown]
    if existing then
        StopTimer(existing)
    end
end

-- Scan standard action bar buttons and refresh any active cooldowns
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

local function TryRefreshCooldown(cd, enabled)
    if not IsSafeCooldown(cd) then
        return
    end

    SetNativeCountdownHidden(cd, enabled and not cd.noCooldownCount)

    if not enabled then
        local existing = hookedCooldowns[cd]
        if existing then
            StopTimer(existing)
        end
        return
    end

    if cd.GetCooldownTimes then
        local ok, startMS, durationMS = pcall(cd.GetCooldownTimes, cd)
        if ok and not IsSecret(startMS) and not IsSecret(durationMS)
            and type(startMS) == "number" and type(durationMS) == "number"
            and startMS > 0 and durationMS > 0 then
            OnSetCooldown(cd, startMS / 1000, durationMS / 1000)
        end
    end
end

function ns.RefreshAllCooldowns()
    local db = ns.db and ns.db.cooldowns
    local enabled = db and db.enabled or false

    -- Update existing hooked cooldowns
    for cooldown, timer in pairs(hookedCooldowns) do
        if not IsSafeCooldown(cooldown) then
            StopTimer(timer)
        else
            timer.currentFontSize = nil
            timer.nextUpdate = 0
            TryRefreshCooldown(cooldown, enabled)
        end
    end

    -- Pre-configure and check standard action buttons (also hides native numbers before combat)
    for _, prefix in ipairs(ACTION_BUTTON_PREFIXES) do
        for i = 1, 12 do
            local btn = _G[prefix .. i]
            local cd = btn and (btn.cooldown or _G[prefix .. i .. "Cooldown"])
            if cd then
                TryRefreshCooldown(cd, enabled)
            end
        end
    end
end

function ns.InitCooldowns()
    -- Hook the Cooldown widget metatable so every Cooldown frame is caught via secure post-hooks
    -- without hooking global CooldownFrame_* helpers (which call these widget methods internally).
    local sampleCooldown = ActionButton1Cooldown
    if not sampleCooldown then
        sampleCooldown = CreateFrame("Cooldown")
        sampleCooldown:Hide()
    end

    local mt = getmetatable(sampleCooldown)
    local index = mt and mt.__index

    if type(index) == "table" then
        if type(index.SetCooldown) == "function" then
            hooksecurefunc(index, "SetCooldown", OnSetCooldown)
        end
        if type(index.SetCooldownDuration) == "function" then
            hooksecurefunc(index, "SetCooldownDuration", function(cd, duration)
                if not IsSafeCooldown(cd) or IsSecret(duration) then
                    return
                end
                if type(duration) == "number" and duration > 0 then
                    OnSetCooldown(cd, GetTime(), duration)
                else
                    OnClearCooldown(cd)
                end
            end)
        end
        if type(index.Clear) == "function" then
            hooksecurefunc(index, "Clear", OnClearCooldown)
        end
    end

    -- Refresh on entering world and flush any deferred native-countdown toggles after combat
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
