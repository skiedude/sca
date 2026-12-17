local addonName, ns = ...

------------------------------------------------------------------------
-- Cross Party Frames (Rearranges Blizzard's Built-In Raid-Style Party Frames)
--
-- Keeps 100% of Blizzard's native Raid-Style Party Frame features (class colors,
-- power bars, dispellable-only debuffs in combat, incoming heals, aggro, range,
-- right-click menus) while arranging CompactPartyFrameMember1..5 in a controller
-- LB + D-Pad cross:
--
--              [  PLAYER (A) ]
--              [ PARTY 1 (↑) ]
--   [PARTY 3 (←)]  (LB)  [PARTY 4 (→)]
--              [ PARTY 2 (↓) ]
------------------------------------------------------------------------

local FONT_FACE = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local GAP = 6

local hooksInstalled = false
local applyQueued = false
local pendingCombatUpdate = false
local isApplyingLayout = false
local partyPreviewActive = false

local memberBadges = {} -- [CompactPartyFrameMember] = badgeFrame
local previewFrame = nil

-- Relative grid multipliers (col, row) around CompactPartyFrame CENTER:
--   Player sits directly above Top (party1)
--   Clockwise matching WoW Forever LB + D-Pad:
--   Top = party1 (D-Up), Right = party2 (D-Right), Bottom = party3 (D-Down), Left = party4 (D-Left)
local UNIT_CROSS_SLOTS = {
    player = { dir = "SELF",  col = 0,  row =  1.5 },
    party1 = { dir = "UP",    col = 0,  row =  0.5 },
    party2 = { dir = "RIGHT", col =  1, row = -0.5 },
    party3 = { dir = "DOWN",  col = 0,  row = -1.5 },
    party4 = { dir = "LEFT",  col = -1, row = -0.5 },
}

local function IsSecret(val)
    return issecretvalue and issecretvalue(val) or false
end

local function SafeSetCVar(name, value)
    if InCombatLockdown and InCombatLockdown() then return end
    if C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, name, tostring(value))
    elseif SetCVar then
        pcall(SetCVar, name, tostring(value))
    end
end

-- Crisp texture-based mini D-Pad badge (no missing Unicode arrow glyphs in default WoW fonts)
local function CreateDirectionBadge(parent, size)
    local sz = size or 16
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(sz, sz)
    badge:SetFrameLevel((parent:GetFrameLevel() or 10) + 12)

    local bg = badge:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.04, 0.04, 0.06, 0.85)

    local bdr = badge:CreateTexture(nil, "BACKGROUND", nil, -1)
    bdr:SetPoint("TOPLEFT", -1, 1)
    bdr:SetPoint("BOTTOMRIGHT", 1, -1)
    bdr:SetColorTexture(0.55, 0.48, 0.25, 0.92)

    local selfTxt = badge:CreateFontString(nil, "OVERLAY")
    selfTxt:SetFont(FONT_FACE, 10, "OUTLINE")
    selfTxt:SetPoint("CENTER", badge, "CENTER", 0, 0)
    selfTxt:SetText("A")
    selfTxt:SetTextColor(0.45, 0.95, 0.45, 1)
    selfTxt:Hide()
    badge.selfTxt = selfTxt

    local function MakeArm(w, h, ox, oy)
        local t = badge:CreateTexture(nil, "OVERLAY")
        t:SetSize(w, h)
        t:SetPoint("CENTER", badge, "CENTER", ox, oy)
        return t
    end

    badge.armC = MakeArm(3, 3, 0, 0)
    badge.armU = MakeArm(3, 5, 0, 4)
    badge.armD = MakeArm(3, 5, 0, -4)
    badge.armL = MakeArm(5, 3, -4, 0)
    badge.armR = MakeArm(5, 3, 4, 0)

    function badge:SetDirection(dir)
        local isSelf = (dir == "SELF")
        self.selfTxt:SetShown(isSelf)
        self.armC:SetShown(not isSelf)
        self.armU:SetShown(not isSelf)
        self.armD:SetShown(not isSelf)
        self.armL:SetShown(not isSelf)
        self.armR:SetShown(not isSelf)
        if not isSelf then
            self.armC:SetColorTexture(0.32, 0.34, 0.38, 0.78)
            local function SetArm(tex, active)
                if active then
                    tex:SetColorTexture(1.0, 0.86, 0.22, 1.0)
                else
                    tex:SetColorTexture(0.32, 0.34, 0.38, 0.75)
                end
            end
            SetArm(self.armU, dir == "UP")
            SetArm(self.armD, dir == "DOWN")
            SetArm(self.armL, dir == "LEFT")
            SetArm(self.armR, dir == "RIGHT")
        end
    end

    badge:Hide()
    return badge
end

local function IsInSmallParty()
    if IsInRaid and IsInRaid() then
        return false
    end
    if IsInGroup and IsInGroup() then
        local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
        return n >= 2 and n <= 5
    end
    if GetNumSubgroupMembers then
        local n = GetNumSubgroupMembers() or 0
        return n >= 1 and n <= 4
    end
    return false
end

local function GetMemberUnitToken(member)
    if not member or (member.IsForbidden and member:IsForbidden()) then
        return nil
    end
    local u = member.displayedUnit or member.unit
    if (not u or IsSecret(u)) and member.GetAttribute then
        local ok, attr = pcall(member.GetAttribute, member, "unit")
        if ok and not IsSecret(attr) then
            u = attr
        end
    end
    if type(u) == "string" and not IsSecret(u) then
        return u
    end
    return nil
end

local function HideAllCrossOverlays()
    for _, badge in pairs(memberBadges) do
        if badge then badge:Hide() end
    end
    local title = _G.CompactPartyFrameTitle
    if title and not (title.IsForbidden and title:IsForbidden()) then
        pcall(title.SetAlpha, title, 1)
    end
end

-- Ensure Raid-Style Party Frames are enabled when Cross Party Frames is ON,
-- while honoring 100% of the user's own Blizzard Raid-Style Party Frame settings
-- (class colors, power bars, dispellable debuffs, health text, borders, Edit Mode size/position).
local function EnsureRaidStylePartyEnabled()
    if InCombatLockdown and InCombatLockdown() then return end
    SafeSetCVar("useCompactPartyFrames", "1")
end

-- Restore Blizzard's default vertical/horizontal CompactPartyFrame layout when toggled OFF
local function RestoreBlizzardPartyLayout()
    HideAllCrossOverlays()
    if InCombatLockdown and InCombatLockdown() then
        pendingCombatUpdate = true
        return
    end
    local cpf = _G.CompactPartyFrame
    if not cpf or (cpf.IsForbidden and cpf:IsForbidden()) then
        return
    end
    pcall(cpf.SetScale, cpf, 1.0)
    isApplyingLayout = true
    if type(cpf.UpdateLayout) == "function" then
        pcall(cpf.UpdateLayout, cpf)
    elseif type(_G.CompactPartyFrame_UpdateLayout) == "function" then
        pcall(_G.CompactPartyFrame_UpdateLayout, cpf)
    elseif type(_G.CompactRaidFrameContainer_TryUpdate) == "function" and _G.CompactRaidFrameContainer then
        pcall(_G.CompactRaidFrameContainer_TryUpdate, _G.CompactRaidFrameContainer)
    end
    isApplyingLayout = false
end

-- Arrange Blizzard's built-in CompactPartyFrameMember1..5 into the cross formation
local function ApplyCrossLayoutNow()
    if isApplyingLayout then return end

    local cfg = ns.db and ns.db.partyCross
    local enabled = cfg and cfg.enabled ~= false

    if not enabled then
        RestoreBlizzardPartyLayout()
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        pendingCombatUpdate = true
        return
    end
    pendingCombatUpdate = false

    -- Do not touch frames while Raid (>5 players) is active
    if not IsInSmallParty() then
        HideAllCrossOverlays()
        return
    end

    local cpf = _G.CompactPartyFrame
    if not cpf or (cpf.IsForbidden and cpf:IsForbidden()) then
        return
    end

    -- Collect active CompactPartyFrameMember1..5 frames
    local members = {}
    local memberW, memberH = 0, 0
    for i = 1, 5 do
        local m = _G["CompactPartyFrameMember" .. i]
        if m and not (m.IsForbidden and m:IsForbidden()) then
            local unit = GetMemberUnitToken(m)
            if unit and UNIT_CROSS_SLOTS[unit] and (not m.IsShown or m:IsShown()) then
                table.insert(members, { frame = m, unit = unit, slot = UNIT_CROSS_SLOTS[unit] })
                if memberW <= 0 and m.GetWidth then
                    local okW, w = pcall(m.GetWidth, m)
                    local okH, h = pcall(m.GetHeight, m)
                    if okW and type(w) == "number" and not IsSecret(w) and w > 10 then memberW = w end
                    if okH and type(h) == "number" and not IsSecret(h) and h > 10 then memberH = h end
                end
            end
        end
    end

    if #members == 0 then
        HideAllCrossOverlays()
        return
    end

    if memberW <= 0 then memberW = 108 end
    if memberH <= 0 then memberH = 44 end

    isApplyingLayout = true

    -- Hide "Party" header label so it doesn't overlap the Player card sitting above Top
    local title = _G.CompactPartyFrameTitle
    if title and not (title.IsForbidden and title:IsForbidden()) then
        pcall(title.SetAlpha, title, 0)
    end

    -- Apply optional scale and container size so the cross fits cleanly
    local scale = tonumber(cfg.scale) or 1.0
    if scale < 0.6 then scale = 0.6 elseif scale > 1.6 then scale = 1.6 end
    pcall(cpf.SetScale, cpf, scale)

    local totalW = (memberW * 3) + (GAP * 2)
    local totalH = (memberH * 4) + (GAP * 3)
    pcall(cpf.SetSize, cpf, totalW, totalH)

    -- Hide previous badges before re-assigning to current unit frames
    for _, b in pairs(memberBadges) do
        if b then b:Hide() end
    end

    local stepX = memberW + GAP
    local stepY = memberH + GAP

    for _, entry in ipairs(members) do
        local m = entry.frame
        local sl = entry.slot
        pcall(m.ClearAllPoints, m)
        pcall(m.SetPoint, m, "CENTER", cpf, "CENTER", sl.col * stepX, sl.row * stepY)

        local badge = memberBadges[m]
        if not badge then
            badge = CreateDirectionBadge(m, 16)
            badge:SetPoint("TOPLEFT", m, "TOPLEFT", 2, -2)
            memberBadges[m] = badge
        end
        badge:SetDirection(sl.dir)
        badge:Show()
    end

    isApplyingLayout = false
end

local function QueueApplyCrossLayout()
    if applyQueued then return end
    applyQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            applyQueued = false
            ApplyCrossLayoutNow()
        end)
    else
        applyQueued = false
        ApplyCrossLayoutNow()
    end
end

------------------------------------------------------------------------
-- Solo Preview Window (Lets you preview the exact cross shape while solo!)
------------------------------------------------------------------------

local PREVIEW_DATA = {
    { unit = "player", dir = "SELF",  col = 0,  row =  1.5, name = "You",     r = 0.00, g = 0.44, b = 0.87, debuff = false },
    { unit = "party1", dir = "UP",    col = 0,  row =  0.5, name = "Party 1", r = 0.78, g = 0.61, b = 0.43, debuff = true  },
    { unit = "party2", dir = "RIGHT", col =  1, row = -0.5, name = "Party 2", r = 0.95, g = 0.95, b = 0.95, debuff = false },
    { unit = "party3", dir = "DOWN",  col = 0,  row = -1.5, name = "Party 3", r = 0.25, g = 0.78, b = 0.92, debuff = false },
    { unit = "party4", dir = "LEFT",  col = -1, row = -0.5, name = "Party 4", r = 0.67, g = 0.83, b = 0.45, debuff = false },
}

local function EnsurePreviewFrame()
    if previewFrame then return previewFrame end
    local w, h = 112, 44
    local stepX, stepY = w + GAP, h + GAP

    local f = CreateFrame("Frame", "SCAPartyCrossPreview", UIParent)
    f:SetSize((w * 3) + (GAP * 2), (h * 4) + (GAP * 3))
    f:SetPoint("LEFT", UIParent, "LEFT", 40, 40)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()

    local note = f:CreateFontString(nil, "OVERLAY")
    note:SetFont(FONT_FACE, 10, "OUTLINE")
    note:SetPoint("BOTTOM", f, "TOP", 0, 6)
    note:SetText("|cff00ccffCross Party Preview|r  |cffaaaaaa(Uses Blizzard Raid-Style Party Frames in a party)|r")

    for _, d in ipairs(PREVIEW_DATA) do
        local box = CreateFrame("Frame", nil, f)
        box:SetSize(w, h)
        box:SetPoint("CENTER", f, "CENTER", d.col * stepX, d.row * stepY)

        local bdr = box:CreateTexture(nil, "BACKGROUND", nil, -2)
        bdr:SetPoint("TOPLEFT", -1, 1)
        bdr:SetPoint("BOTTOMRIGHT", 1, -1)
        bdr:SetColorTexture(0.10, 0.10, 0.12, 0.95)

        local hp = box:CreateTexture(nil, "BACKGROUND")
        hp:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
        hp:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 6)
        hp:SetColorTexture(d.r, d.g, d.b, 0.92)

        local pow = box:CreateTexture(nil, "BACKGROUND")
        pow:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
        pow:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
        pow:SetHeight(6)
        pow:SetColorTexture(0.12, 0.45, 0.95, 0.95)

        local badge = CreateDirectionBadge(box, 16)
        badge:SetPoint("TOPLEFT", box, "TOPLEFT", 2, -2)
        badge:SetDirection(d.dir)
        badge:Show()

        local lbl = box:CreateFontString(nil, "OVERLAY")
        lbl:SetFont(FONT_FACE, 11, "OUTLINE")
        lbl:SetPoint("LEFT", badge, "RIGHT", 4, 0)
        lbl:SetText(d.name)
        lbl:SetTextColor(1, 1, 1, 1)

        if d.debuff then
            local deb = box:CreateTexture(nil, "OVERLAY")
            deb:SetSize(14, 14)
            deb:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -3, 8)
            deb:SetColorTexture(0.15, 0.72, 0.22, 0.95) -- sample dispellable debuff icon
        end
    end

    previewFrame = f
    return f
end

function ns.UpdatePartyCrossLayout()
    local cfg = ns.db and ns.db.partyCross
    local enabled = cfg and cfg.enabled ~= false
    if enabled then
        EnsureRaidStylePartyEnabled()
    end
    if previewFrame then
        local scale = tonumber(cfg and cfg.scale) or 1.0
        if scale < 0.6 then scale = 0.6 elseif scale > 1.6 then scale = 1.6 end
        previewFrame:SetScale(scale)
        previewFrame:SetShown(partyPreviewActive and enabled and not IsInSmallParty())
    end
    ApplyCrossLayoutNow()
end

function ns.TogglePartyCrossPreview()
    partyPreviewActive = not partyPreviewActive
    if partyPreviewActive and ns.db and ns.db.partyCross then
        ns.db.partyCross.enabled = true
    end
    EnsurePreviewFrame()
    ns.UpdatePartyCrossLayout()
    ns.Print("Cross Party Preview " .. (partyPreviewActive and "|cff55ff55ON|r" or "|cffff5555OFF|r"))
end

function ns.ResetPartyCrossPosition()
    if previewFrame then
        previewFrame:ClearAllPoints()
        previewFrame:SetPoint("LEFT", UIParent, "LEFT", 40, 40)
    end
    if ns.db and ns.db.partyCross then
        ns.db.partyCross.scale = 1.0
    end
    ns.UpdatePartyCrossLayout()
end

local function InstallCompactPartyHooks()
    if hooksInstalled then return end
    hooksInstalled = true

    if type(_G.CompactPartyFrame_Generate) == "function" then
        hooksecurefunc("CompactPartyFrame_Generate", QueueApplyCrossLayout)
    end
    if type(_G.CompactPartyFrame_UpdateLayout) == "function" then
        hooksecurefunc("CompactPartyFrame_UpdateLayout", QueueApplyCrossLayout)
    end
    if type(_G.CompactUnitFrameProfiles_ApplyCurrentSettings) == "function" then
        hooksecurefunc("CompactUnitFrameProfiles_ApplyCurrentSettings", QueueApplyCrossLayout)
    end
    if _G.CompactPartyFrame and type(_G.CompactPartyFrame.UpdateLayout) == "function" then
        hooksecurefunc(_G.CompactPartyFrame, "UpdateLayout", QueueApplyCrossLayout)
    end
    if _G.CompactPartyFrame and type(_G.CompactPartyFrame.RefreshMembers) == "function" then
        hooksecurefunc(_G.CompactPartyFrame, "RefreshMembers", QueueApplyCrossLayout)
    end
    if _G.EditModeManagerFrame and type(_G.EditModeManagerFrame.ExitEditMode) == "function" then
        hooksecurefunc(_G.EditModeManagerFrame, "ExitEditMode", QueueApplyCrossLayout)
    end
end

function ns.InitPartyCross()
    InstallCompactPartyHooks()

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("CVAR_UPDATE")

    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            if pendingCombatUpdate then
                ApplyCrossLayoutNow()
            end
        else
            if not hooksInstalled or (_G.CompactPartyFrame and not _G.CompactPartyFrame._scaHooked) then
                if _G.CompactPartyFrame then
                    _G.CompactPartyFrame._scaHooked = true
                    if type(_G.CompactPartyFrame.UpdateLayout) == "function" then
                        hooksecurefunc(_G.CompactPartyFrame, "UpdateLayout", QueueApplyCrossLayout)
                    end
                    if type(_G.CompactPartyFrame.RefreshMembers) == "function" then
                        hooksecurefunc(_G.CompactPartyFrame, "RefreshMembers", QueueApplyCrossLayout)
                    end
                end
            end
            QueueApplyCrossLayout()
        end
    end)

    ns.UpdatePartyCrossLayout()
end
