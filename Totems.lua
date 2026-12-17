local addonName, ns = ...

local FONT_FACE = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local DEFAULT_ICON = 134400

local function CreatePanelBg(frame, r, g, b, a, br, bg, bb, ba)
    local bgTex = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    bgTex:SetAllPoints()
    bgTex:SetColorTexture(r or 0.08, g or 0.08, b or 0.10, a or 0.94)

    local borderTex = frame:CreateTexture(nil, "BACKGROUND", nil, -3)
    borderTex:SetPoint("TOPLEFT", -1, 1)
    borderTex:SetPoint("BOTTOMRIGHT", 1, -1)
    borderTex:SetColorTexture(br or 0.45, bg or 0.39, bb or 0.22, ba or 0.90)
    return bgTex, borderTex
end

local function CreateCircleTex(parent, diameter, r, g, b, a, layer, sublevel)
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
    tex:SetSize(diameter, diameter)
    tex:SetPoint("CENTER", parent, "CENTER", 0, 0)
    tex:SetColorTexture(r, g, b, a or 1)
    if ns.RadialApplyCircleMask then
        ns.RadialApplyCircleMask(parent, tex)
    end
    return tex
end

local function CollectKnownSpells()
    return ns.CollectKnownSpells and ns.CollectKnownSpells() or {}
end

------------------------------------------------------------------------
-- Shaman Totem Manager (Call of the Elements / Ancestors / Spirits)
-- Compact HUD Bar + Controller Radial Totem Swapper Wheel (/ski totems)
------------------------------------------------------------------------

local TOTEM_ELEMENTS = {
    { idx = 1, key = "FIRE",  name = "Fire",  r = 1.00, g = 0.42, b = 0.18 },
    { idx = 2, key = "EARTH", name = "Earth", r = 0.85, g = 0.66, b = 0.30 },
    { idx = 3, key = "WATER", name = "Water", r = 0.25, g = 0.68, b = 1.00 },
    { idx = 4, key = "AIR",   name = "Air",   r = 0.74, g = 0.58, b = 1.00 },
}

local TOTEM_CALL_SETS = {
    { set = 1, name = "Call of the Elements",  short = "Elements",  spellID = 66842, baseSlot = 132 },
    { set = 2, name = "Call of the Ancestors", short = "Ancestors", spellID = 66843, baseSlot = 136 },
    { set = 3, name = "Call of the Spirits",   short = "Spirits",   spellID = 66844, baseSlot = 140 },
}

-- Fallback totem name lists by element in case a client build doesn't populate GetMultiCastTotemSpells
local FALLBACK_TOTEMS = {
    [1] = { "Searing Totem", "Fire Nova Totem", "Magma Totem", "Flametongue Totem", "Frost Resistance Totem", "Totem of Wrath", "Fire Elemental Totem" },
    [2] = { "Stoneskin Totem", "Earthbind Totem", "Stoneclaw Totem", "Strength of Earth Totem", "Tremor Totem", "Earth Elemental Totem" },
    [3] = { "Healing Stream Totem", "Mana Spring Totem", "Poison Cleansing Totem", "Disease Cleansing Totem", "Cleansing Totem", "Fire Resistance Totem", "Mana Tide Totem" },
    [4] = { "Grace of Air Totem", "Grounding Totem", "Windfury Totem", "Windwall Totem", "Nature Resistance Totem", "Sentry Totem", "Tranquil Air Totem", "Wrath of Air Totem" },
}

local totemHudFrame
local totemWheelFrame
local totemActiveSet = 1
local totemActiveElem = 1
local totemSelectedIndex = 0 -- 0 = Clear/Center, 1..N = outer totem index
local totemCurrentList = {}
local totemSavedYaw = nil
local totemSavedPitch = nil

local function IsPlayerShaman()
    if not UnitClass then return false end
    local _, classFile = UnitClass("player")
    return classFile == "SHAMAN"
end

local function SafeGetTotemCVar(name)
    if C_CVar and C_CVar.GetCVar then
        local ok, v = pcall(C_CVar.GetCVar, name)
        if ok then return v end
    elseif GetCVar then
        local ok, v = pcall(GetCVar, name)
        if ok then return v end
    end
    return nil
end

local function SafeSetTotemCVar(name, val)
    if C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, name, tostring(val))
    elseif SetCVar then
        pcall(SetCVar, name, tostring(val))
    end
end

local function LockTotemWheelCamera()
    local curY = SafeGetTotemCVar("GamePadCameraYawSpeed")
    local curP = SafeGetTotemCVar("GamePadCameraPitchSpeed")
    if totemSavedYaw == nil and curY and tonumber(curY) and tonumber(curY) ~= 0 then
        totemSavedYaw = curY
    end
    if totemSavedPitch == nil and curP and tonumber(curP) and tonumber(curP) ~= 0 then
        totemSavedPitch = curP
    end
    SafeSetTotemCVar("GamePadCameraYawSpeed", "0")
    SafeSetTotemCVar("GamePadCameraPitchSpeed", "0")
end

local function RestoreTotemWheelCamera()
    if totemSavedYaw then
        SafeSetTotemCVar("GamePadCameraYawSpeed", totemSavedYaw)
        totemSavedYaw = nil
    end
    if totemSavedPitch then
        SafeSetTotemCVar("GamePadCameraPitchSpeed", totemSavedPitch)
        totemSavedPitch = nil
    end
end

local function GetAvailableCallSets()
    local avail = {}
    for _, cs in ipairs(TOTEM_CALL_SETS) do
        local known = false
        if cs.set == 1 then
            known = true -- Always include Call of the Elements
        elseif IsSpellKnown and IsSpellKnown(cs.spellID) then
            known = true
        elseif IsPlayerSpell and IsPlayerSpell(cs.spellID) then
            known = true
        elseif ns.RadialGetSpellInfo and ns.RadialGetSpellInfo(cs.name) then
            -- Verify it's actually known in spellbook
            if GetSpellBookItemInfo and GetNumSpellTabs then
                local tabs = GetNumSpellTabs() or 0
                for t = 1, tabs do
                    local _, _, off, cnt = GetSpellTabInfo(t)
                    if off and cnt then
                        for i = off + 1, off + cnt do
                            local sName = GetSpellBookItemName and GetSpellBookItemName(i, "spell")
                            if sName == cs.name then
                                known = true
                                break
                            end
                        end
                    end
                    if known then break end
                end
            end
        end
        if known then
            table.insert(avail, cs)
        end
    end
    return avail
end

local function GetMultiCastActionSlot(setIdx, elemIdx)
    local cs = TOTEM_CALL_SETS[setIdx] or TOTEM_CALL_SETS[1]
    return cs.baseSlot + elemIdx
end

local function GetSlottedTotemSpell(setIdx, elemIdx)
    if not GetActionInfo then return nil, nil, nil end
    local slot = GetMultiCastActionSlot(setIdx, elemIdx)
    local ok, actionType, id = pcall(GetActionInfo, slot)
    if ok and actionType == "spell" and id and id > 0 then
        local name, icon = ns.RadialGetSpellInfo(id)
        return id, name or ("Totem #" .. id), icon or ns.RadialGetSpellTexture(id) or DEFAULT_ICON
    end
    return nil, nil, nil
end

local function GetKnownTotemsForElement(elemIdx)
    local list = {}
    local seen = {}

    local function AddTotem(spellID, fallbackName)
        if not spellID or spellID <= 0 then return end
        local name, icon, resolvedID = ns.RadialGetSpellInfo(spellID)
        name = name or fallbackName
        if not name or name == "" then return end
        local key = name:lower()
        local entry = {
            spellID = resolvedID or spellID,
            name = name,
            icon = icon or ns.RadialGetSpellTexture(resolvedID or spellID or name) or DEFAULT_ICON,
        }
        -- Overwrite earlier rank so we always slot the highest known rank
        if seen[key] then
            list[seen[key]] = entry
            return
        end
        table.insert(list, entry)
        seen[key] = #list
    end

    -- 1. Primary Blizzard MultiCast API (exact element-matched totem list!)
    if GetMultiCastTotemSpells then
        local ok, spells = pcall(function() return { GetMultiCastTotemSpells(elemIdx) } end)
        if ok and type(spells) == "table" then
            for _, spID in ipairs(spells) do
                if type(spID) == "number" and spID > 0 then
                    AddTotem(spID)
                end
            end
        end
    end

    -- 2. Fallback: match known spellbook spells against element totem names if API returned empty
    if #list == 0 then
        local known = CollectKnownSpells()
        local fallbackSet = {}
        for _, fn in ipairs(FALLBACK_TOTEMS[elemIdx] or {}) do
            fallbackSet[fn:lower()] = true
        end
        for _, sp in ipairs(known) do
            if sp.name and fallbackSet[sp.name:lower()] and sp.id then
                AddTotem(sp.id, sp.name)
            end
        end
    end

    return list
end

local function AssignTotemToCallSet(setIdx, elemIdx, spellID, totemName)
    if InCombatLockdown() then
        ns.Print("|cffffaa44Cannot edit Call of the Elements totems during combat.|r")
        return false
    end
    if not SetMultiCastSpell then
        ns.Print("|cffff5555SetMultiCastSpell API is not available on this client.|r")
        return false
    end

    local slot = GetMultiCastActionSlot(setIdx, elemIdx)
    local ok, err = pcall(SetMultiCastSpell, slot, spellID or 0)
    if not ok then
        ns.Print("|cffff5555Failed to set totem:|r " .. tostring(err))
        return false
    end

    local cs = TOTEM_CALL_SETS[setIdx] or TOTEM_CALL_SETS[1]
    local elem = TOTEM_ELEMENTS[elemIdx]
    if spellID and spellID > 0 then
        ns.Print(string.format("%s [%s] -> |cffffff00%s|r", cs.short, elem and elem.name or elemIdx, totemName or ("#" .. spellID)))
    else
        ns.Print(string.format("%s [%s] -> |cffaaaaaaCleared|r", cs.short, elem and elem.name or elemIdx))
    end

    if ns.UpdateTotemHUD then ns.UpdateTotemHUD() end
    return true
end

function ns.CreateTotemEditorMacro(pickupToCursor)
    if InCombatLockdown() then
        ns.Print("Cannot create or pick up macros during combat.")
        return false
    end
    local macroName = "SCATotems"
    local icon = ns.RadialGetSpellTexture(66842) or ns.RadialGetSpellTexture("Call of the Elements") or 136098
    local body = "#showtooltip Call of the Elements\n/ski totems"

    local idx = GetMacroIndexByName and GetMacroIndexByName(macroName) or 0
    if idx and idx > 0 then
        EditMacro(idx, macroName, icon, body)
    else
        local numGlobal, numChar = GetNumMacros()
        local perChar = (numChar or 0) < 18
        if not perChar and (numGlobal or 0) >= 120 then
            ns.Print("Macro slots are full! Delete an unused macro first.")
            return false
        end
        pcall(CreateMacro, macroName, icon, body, perChar)
    end
    if pickupToCursor and PickupMacro then
        PickupMacro(macroName)
        ns.Print("Picked up macro |cffffff00SCATotems|r — drop it onto any controller bar slot to open the Totem Swapper Wheel!")
    end
    return true
end

------------------------------------------------------------------------
-- Compact Shaman Totem HUD Bar (Shows Active Call of the Elements + Timers)
------------------------------------------------------------------------

local function EnsureTotemHUD()
    if totemHudFrame then return totemHudFrame end

    local f = CreateFrame("Frame", "SCATotemHUD", UIParent)
    f:SetSize(166, 46)
    local cfg = ns.db and ns.db.totems or {}
    f:SetPoint(cfg.point or "CENTER", UIParent, cfg.relativePoint or "CENTER", cfg.x or 0, cfg.y or -190)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:Hide()
    local _, hudBorder = CreatePanelBg(f, 0.05, 0.05, 0.07, 0.78, 0.55, 0.47, 0.25, 0.85)
    f.border = hudBorder

    local function BeginTotemDrag()
        local tcfg = ns.db and ns.db.totems
        if not (tcfg and tcfg.locked) or IsShiftKeyDown() then
            f:StartMoving()
        end
    end

    local function EndTotemDrag()
        f:StopMovingOrSizing()
        local tcfg = ns.db and ns.db.totems
        if tcfg then
            local p, _, rp, x, y = f:GetPoint()
            tcfg.point = p
            tcfg.relativePoint = rp
            tcfg.x = math.floor((x or 0) + 0.5)
            tcfg.y = math.floor((y or 0) + 0.5)
        end
    end

    f:SetScript("OnDragStart", BeginTotemDrag)
    f:SetScript("OnDragStop", EndTotemDrag)

    f.elemBtns = {}
    for i, elem in ipairs(TOTEM_ELEMENTS) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(36, 36)
        b:SetPoint("LEFT", f, "LEFT", 6 + (i - 1) * 39, 0)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", BeginTotemDrag)
        b:SetScript("OnDragStop", EndTotemDrag)

        local rim = CreateCircleTex(b, 36, elem.r, elem.g, elem.b, 0.90, "BACKGROUND", 0)
        b.rim = rim

        local sock = CreateCircleTex(b, 32, 0.09, 0.09, 0.11, 0.95, "BORDER", 0)
        b.sock = sock

        local ico = b:CreateTexture(nil, "ARTWORK")
        ico:SetSize(30, 30)
        ico:SetPoint("CENTER", b, "CENTER", 0, 0)
        ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        ns.RadialApplyCircleMask(b, ico)
        ico:Hide()
        b.icon = ico

        local timerText = b:CreateFontString(nil, "OVERLAY")
        timerText:SetFont(FONT_FACE, 12, "OUTLINE")
        timerText:SetPoint("CENTER", b, "CENTER", 0, 0)
        timerText:SetTextColor(1.0, 0.95, 0.35, 1)
        timerText:Hide()
        b.timerText = timerText

        b:SetScript("OnClick", function(_, mouseBtn)
            if mouseBtn == "RightButton" then
                local sets = GetAvailableCallSets()
                if #sets > 1 then
                    totemActiveSet = (totemActiveSet % #sets) + 1
                    ns.UpdateTotemHUD()
                else
                    ns.OpenTotemWheel(elem.idx)
                end
            else
                ns.OpenTotemWheel(elem.idx)
            end
        end)

        b:SetScript("OnEnter", function(self)
            local _, sName = GetSlottedTotemSpell(totemActiveSet, elem.idx)
            local cs = TOTEM_CALL_SETS[totemActiveSet] or TOTEM_CALL_SETS[1]
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(elem.name .. " Totem (" .. cs.short .. ")", elem.r, elem.g, elem.b)
            GameTooltip:AddLine("Slotted: " .. (sName or "Empty"), 1, 1, 1)
            GameTooltip:AddLine("Click or run /ski totems to swap totems with controller.", 0.65, 0.90, 0.65)
            local tcfg = ns.db and ns.db.totems
            if tcfg and tcfg.locked then
                GameTooltip:AddLine("Locked (Shift-drag to move, or unlock in /ski options).", 0.65, 0.68, 0.72)
            else
                GameTooltip:AddLine("Unlocked (drag anywhere on bar to move).", 0.40, 0.85, 1.0)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)

        f.elemBtns[i] = b
    end

    -- Live active world totem countdown updater (10Hz)
    local timerAcc = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        timerAcc = timerAcc + elapsed
        if timerAcc < 0.2 then return end
        timerAcc = 0
        if not GetTotemInfo then return end

        local now = GetTime()
        for i, elem in ipairs(TOTEM_ELEMENTS) do
            local b = self.elemBtns[i]
            local haveTotem, _, startTime, duration = GetTotemInfo(elem.idx)
            if haveTotem and startTime and duration and duration > 0 then
                local rem = (startTime + duration) - now
                if rem > 0.5 then
                    local txt = rem >= 60 and string.format("%dm", math.ceil(rem / 60)) or tostring(math.ceil(rem))
                    b.timerText:SetText(txt)
                    b.timerText:Show()
                    b.rim:SetColorTexture(1.0, 0.92, 0.35, 1.0)
                else
                    b.timerText:Hide()
                    b.rim:SetColorTexture(elem.r, elem.g, elem.b, 0.85)
                end
            else
                b.timerText:Hide()
                b.rim:SetColorTexture(elem.r, elem.g, elem.b, 0.85)
            end
        end
    end)

    totemHudFrame = f
    return f
end

function ns.ResetTotemHUDPosition()
    if not totemHudFrame then return end
    local cfg = ns.db and ns.db.totems or {}
    totemHudFrame:ClearAllPoints()
    totemHudFrame:SetPoint(cfg.point or "CENTER", UIParent, cfg.relativePoint or "CENTER", cfg.x or 0, cfg.y or -190)
end

function ns.UpdateTotemHUD()
    if not IsPlayerShaman() then
        if totemHudFrame then totemHudFrame:Hide() end
        return
    end
    local cfg = ns.db and ns.db.totems
    if not cfg or cfg.enabled == false then
        if totemHudFrame then totemHudFrame:Hide() end
        return
    end

    local f = EnsureTotemHUD()
    f:SetScale(cfg.scale or 1.0)
    if f.border then
        if cfg.locked then
            f.border:SetColorTexture(0.55, 0.47, 0.25, 0.85)
        else
            f.border:SetColorTexture(0.0, 0.80, 1.0, 0.85)
        end
    end
    f:Show()

    for i, elem in ipairs(TOTEM_ELEMENTS) do
        local b = f.elemBtns[i]
        local spellID, _, icon = GetSlottedTotemSpell(totemActiveSet, elem.idx)
        if spellID and icon then
            b.icon:SetTexture(icon)
            b.icon:Show()
        else
            b.icon:Hide()
        end
    end
end

------------------------------------------------------------------------
-- Controller Radial Totem Swapper Wheel (/ski totems)
------------------------------------------------------------------------

local function RefreshTotemWheel()
    if not totemWheelFrame then return end
    local wf = totemWheelFrame

    local cs = TOTEM_CALL_SETS[totemActiveSet] or TOTEM_CALL_SETS[1]
    local elem = TOTEM_ELEMENTS[totemActiveElem] or TOTEM_ELEMENTS[1]
    local slottedID = GetSlottedTotemSpell(totemActiveSet, totemActiveElem)

    totemCurrentList = GetKnownTotemsForElement(totemActiveElem)
    local count = #totemCurrentList

    wf.titleText:SetText(string.format("|cffffd84a%s|r  —  %s Totems", cs.name, elem.name))

    -- Update top element tabs
    for i, e in ipairs(TOTEM_ELEMENTS) do
        local tab = wf.elemTabs[i]
        local isCur = (i == totemActiveElem)
        local sID, _, sIcon = GetSlottedTotemSpell(totemActiveSet, e.idx)
        if sIcon then
            tab.icon:SetTexture(sIcon)
            tab.icon:Show()
        else
            tab.icon:Hide()
        end
        if isCur then
            tab.bg:SetColorTexture(e.r * 0.35, e.g * 0.35, e.b * 0.35, 0.96)
            tab.border:SetColorTexture(e.r, e.g, e.b, 1.0)
            tab.label:SetTextColor(1, 1, 1, 1)
        else
            tab.bg:SetColorTexture(0.08, 0.08, 0.10, 0.88)
            tab.border:SetColorTexture(e.r * 0.5, e.g * 0.5, e.b * 0.5, 0.65)
            tab.label:SetTextColor(0.70, 0.72, 0.76, 1)
        end
    end

    -- Clamp selection
    if totemSelectedIndex > count then
        totemSelectedIndex = count > 0 and 1 or 0
    end
    if totemSelectedIndex < 0 then
        totemSelectedIndex = 0
    end

    -- Position dynamic totem slots evenly around the ring (clockwise from 12 o'clock)
    local radius = 84
    for i = 1, 10 do
        local slot = wf.totemSlots[i]
        local data = totemCurrentList[i]
        if data then
            local deg = (i - 1) * (360 / count)
            local rad = math.rad(deg)
            slot:ClearAllPoints()
            slot:SetPoint("CENTER", wf.wheel, "CENTER", math.sin(rad) * radius, math.cos(rad) * radius)
            slot.totemData = data
            slot.icon:SetTexture(data.icon or DEFAULT_ICON)
            slot.icon:Show()

            local isSlotted = (slottedID and data.spellID == slottedID)
            local isSel = (totemSelectedIndex == i)

            if isSel then
                slot:SetScale(1.18)
                slot.border:SetColorTexture(1.0, 0.86, 0.22, 1.0)
                slot.glow:SetColorTexture(1.0, 0.82, 0.15, 0.45)
            elseif isSlotted then
                slot:SetScale(1.04)
                slot.border:SetColorTexture(0.25, 0.95, 0.35, 1.0)
                slot.glow:SetColorTexture(0.20, 0.90, 0.30, 0.22)
            else
                slot:SetScale(1.0)
                slot.border:SetColorTexture(elem.r * 0.75, elem.g * 0.75, elem.b * 0.75, 0.90)
                slot.glow:SetColorTexture(1.0, 0.82, 0.15, 0.0)
            end
            slot:Show()
        else
            slot.totemData = nil
            slot:Hide()
        end
    end

    -- Center Clear / Preview slot
    local cSlot = wf.centerSlot
    if totemSelectedIndex == 0 then
        cSlot:SetScale(1.12)
        cSlot.border:SetColorTexture(1.0, 0.45, 0.45, 1.0)
        cSlot.clearText:Show()
        cSlot.icon:Hide()
        wf.nameText:SetText("Clear " .. elem.name .. " Slot (None)")
        wf.nameText:SetTextColor(1.0, 0.55, 0.55, 1)
    else
        cSlot:SetScale(1.0)
        cSlot.border:SetColorTexture(elem.r, elem.g, elem.b, 0.90)
        local sel = totemCurrentList[totemSelectedIndex]
        if sel then
            cSlot.icon:SetTexture(sel.icon or DEFAULT_ICON)
            cSlot.icon:Show()
            cSlot.clearText:Hide()
            local isCur = (slottedID and sel.spellID == slottedID)
            wf.nameText:SetText(sel.name .. (isCur and "  |cff55ff55(Active)|r" or ""))
            wf.nameText:SetTextColor(1.0, 0.90, 0.45, 1)
        else
            cSlot.icon:Hide()
            cSlot.clearText:Show()
            wf.nameText:SetText("No known " .. elem.name .. " totems")
            wf.nameText:SetTextColor(0.65, 0.65, 0.70, 1)
        end
    end
end

local function EnsureTotemWheel()
    if totemWheelFrame then return totemWheelFrame end

    local f = CreateFrame("Frame", "SCATotemWheel", UIParent)
    f:SetSize(380, 380)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(110)
    f:Hide()

    if UISpecialFrames then
        table.insert(UISpecialFrames, "SCATotemWheel")
    end

    -- Top Title
    local titleText = f:CreateFontString(nil, "OVERLAY")
    titleText:SetFont(FONT_FACE, 13, "OUTLINE")
    titleText:SetPoint("TOP", f, "TOP", 0, -4)
    f.titleText = titleText

    -- Element Tabs Row ([LB] Fire | Earth | Water | Air [RB])
    f.elemTabs = {}
    for i, elem in ipairs(TOTEM_ELEMENTS) do
        local tab = CreateFrame("Button", nil, f)
        tab:SetSize(82, 26)
        tab:SetPoint("TOPLEFT", f, "TOPLEFT", 18 + (i - 1) * 88, -24)

        local bg = tab:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        tab.bg = bg

        local border = tab:CreateTexture(nil, "BACKGROUND", nil, -1)
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
        tab.border = border

        local ico = tab:CreateTexture(nil, "ARTWORK")
        ico:SetSize(18, 18)
        ico:SetPoint("LEFT", tab, "LEFT", 4, 0)
        ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        ns.RadialApplyCircleMask(tab, ico)
        tab.icon = ico

        local lbl = tab:CreateFontString(nil, "OVERLAY")
        lbl:SetFont(FONT_FACE, 11, "OUTLINE")
        lbl:SetPoint("LEFT", ico, "RIGHT", 5, 0)
        lbl:SetText(elem.name)
        tab.label = lbl

        tab:SetScript("OnClick", function()
            totemActiveElem = elem.idx
            totemSelectedIndex = 1
            RefreshTotemWheel()
        end)

        f.elemTabs[i] = tab
    end

    -- Circular Radial Wheel Body (matching WoW Forever double-gold aesthetic)
    local wheel = CreateFrame("Frame", nil, f)
    wheel:SetSize(246, 246)
    wheel:SetPoint("CENTER", f, "CENTER", 0, -4)
    f.wheel = wheel

    CreateCircleTex(wheel, 246, 0.66, 0.56, 0.28, 0.96, "BACKGROUND", -5)
    CreateCircleTex(wheel, 243, 0.07, 0.07, 0.08, 0.98, "BACKGROUND", -4)
    CreateCircleTex(wheel, 240, 0.76, 0.65, 0.34, 0.96, "BACKGROUND", -3)
    CreateCircleTex(wheel, 237, 0.07, 0.07, 0.09, 0.92, "BACKGROUND", -2)

    -- Smooth 360-degree live stick direction pip
    local stickPip = CreateCircleTex(wheel, 9, 0.25, 0.95, 1.0, 0.95, "ARTWORK", 5)
    stickPip:Hide()
    f.stickPip = stickPip

    -- Center Slot (Clear / Preview)
    local cSlot = CreateFrame("Button", nil, wheel)
    cSlot:SetSize(52, 52)
    cSlot:SetPoint("CENTER", wheel, "CENTER", 0, 0)
    cSlot.border = CreateCircleTex(cSlot, 50, 0.55, 0.48, 0.30, 0.95, "BACKGROUND", 0)
    CreateCircleTex(cSlot, 46, 0.10, 0.10, 0.12, 0.94, "BORDER", 0)
    local cIco = cSlot:CreateTexture(nil, "ARTWORK")
    cIco:SetSize(44, 44)
    cIco:SetPoint("CENTER", cSlot, "CENTER", 0, 0)
    cIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ns.RadialApplyCircleMask(cSlot, cIco)
    cIco:Hide()
    cSlot.icon = cIco

    local clearText = cSlot:CreateFontString(nil, "OVERLAY")
    clearText:SetFont(FONT_FACE, 10, "OUTLINE")
    clearText:SetPoint("CENTER", cSlot, "CENTER", 0, 0)
    clearText:SetText("Clear")
    clearText:SetTextColor(1.0, 0.55, 0.55, 1)
    clearText:Hide()
    cSlot.clearText = clearText

    cSlot:SetScript("OnClick", function()
        AssignTotemToCallSet(totemActiveSet, totemActiveElem, 0, nil)
        RefreshTotemWheel()
    end)
    f.centerSlot = cSlot

    -- Pool of 10 outer circular totem slots
    f.totemSlots = {}
    for i = 1, 10 do
        local s = CreateFrame("Button", nil, wheel)
        s:SetSize(50, 50)
        s:Hide()
        s.glow = CreateCircleTex(s, 56, 1.0, 0.85, 0.20, 0.0, "BACKGROUND", -2)
        s.border = CreateCircleTex(s, 48, 0.55, 0.48, 0.30, 0.95, "BACKGROUND", 0)
        CreateCircleTex(s, 44, 0.10, 0.10, 0.12, 0.92, "BORDER", 0)

        local ico = s:CreateTexture(nil, "ARTWORK")
        ico:SetSize(42, 42)
        ico:SetPoint("CENTER", s, "CENTER", 0, 0)
        ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        ns.RadialApplyCircleMask(s, ico)
        s.icon = ico

        s:SetScript("OnEnter", function(self)
            if self.totemData then
                totemSelectedIndex = i
                RefreshTotemWheel()
            end
        end)
        s:SetScript("OnClick", function(self)
            if self.totemData then
                AssignTotemToCallSet(totemActiveSet, totemActiveElem, self.totemData.spellID, self.totemData.name)
                RefreshTotemWheel()
            end
        end)
        f.totemSlots[i] = s
    end

    -- Bottom Name & Controller Legend Pill
    local pill = CreateFrame("Frame", nil, f)
    pill:SetSize(350, 42)
    pill:SetPoint("BOTTOM", f, "BOTTOM", 0, 4)
    CreatePanelBg(pill, 0.05, 0.05, 0.07, 0.88, 0.58, 0.49, 0.26, 0.90)

    local nameText = pill:CreateFontString(nil, "OVERLAY")
    nameText:SetFont(FONT_FACE, 12, "OUTLINE")
    nameText:SetPoint("TOP", pill, "TOP", 0, -5)
    f.nameText = nameText

    local legend = pill:CreateFontString(nil, "OVERLAY")
    legend:SetFont(FONT_FACE, 10, "OUTLINE")
    legend:SetPoint("BOTTOM", pill, "BOTTOM", 0, 5)
    legend:SetText("|cffffd84a[Stick/D-Pad]|r Pick  |cffffd84a[A]|r Assign  |cffffd84a[LB/RB]|r Element  |cffffd84a[X]|r Clear  |cffffd84a[Y]|r Macro  |cffffd84a[B]|r Close")
    legend:SetTextColor(0.80, 0.84, 0.90, 1)

    -- Passive 60fps Right Stick aiming inside Totem Wheel
    f:SetScript("OnUpdate", function(self)
        if not C_GamePad or not C_GamePad.GetDeviceMappedState then return end
        local devID = C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()
        local ok, state = pcall(C_GamePad.GetDeviceMappedState, devID)
        if not ok or not state or not state.sticks then return end

        -- Read Right Stick (index 2, 0-based config name "Right")
        local st = state.sticks[2]
        if C_GamePad.StickIndexToConfigName then
            for i = 1, #state.sticks do
                local okN, n = pcall(C_GamePad.StickIndexToConfigName, i - 1)
                if okN and type(n) == "string" and n:lower() == "right" then
                    st = state.sticks[i]
                    break
                end
            end
        end
        if not st then return end

        local x, y = st.x or 0, st.y or 0
        local len = st.len or math.sqrt(x * x + y * y)
        if len >= 0.35 and #totemCurrentList > 0 then
            local deg = math.deg(math.atan2(x, y))
            if deg < 0 then deg = deg + 360 end
            local rad = math.rad(deg)
            self.stickPip:ClearAllPoints()
            self.stickPip:SetPoint("CENTER", self.wheel, "CENTER", math.sin(rad) * 42, math.cos(rad) * 42)
            self.stickPip:Show()

            local seg = 360 / #totemCurrentList
            local idx = (math.floor((deg + seg / 2) / seg) % #totemCurrentList) + 1
            if idx ~= totemSelectedIndex then
                totemSelectedIndex = idx
                RefreshTotemWheel()
            end
        else
            self.stickPip:Hide()
        end
    end)

    -- Full Handheld Controller Buttons on Totem Wheel
    f:SetScript("OnGamePadButtonDown", function(self, button)
        local count = #totemCurrentList
        if button == "PADLSHOULDER" then
            -- [LB] Previous Element
            totemActiveElem = ((totemActiveElem - 2) % 4) + 1
            totemSelectedIndex = 1
            RefreshTotemWheel()
        elseif button == "PADRSHOULDER" then
            -- [RB] Next Element
            totemActiveElem = (totemActiveElem % 4) + 1
            totemSelectedIndex = 1
            RefreshTotemWheel()
        elseif button == "PADLTRIGGER" or button == "PADRTRIGGER" then
            -- [LT/RT] Cycle Call Set (Elements / Ancestors / Spirits)
            local sets = GetAvailableCallSets()
            if #sets > 1 then
                local curPos = 1
                for idx, s in ipairs(sets) do
                    if s.set == totemActiveSet then curPos = idx break end
                end
                local delta = (button == "PADRTRIGGER") and 1 or -1
                local nextPos = ((curPos - 1 + delta) % #sets) + 1
                totemActiveSet = sets[nextPos].set
                RefreshTotemWheel()
                ns.UpdateTotemHUD()
            end
        elseif button == "PADDRIGHT" or button == "PADDDOWN" then
            if count > 0 then
                totemSelectedIndex = (totemSelectedIndex % count) + 1
                RefreshTotemWheel()
            end
        elseif button == "PADDLEFT" or button == "PADDUP" then
            if count > 0 then
                totemSelectedIndex = ((totemSelectedIndex - 2) % count) + 1
                RefreshTotemWheel()
            end
        elseif button == "PAD1" then
            -- [A] Assign selected totem into Call of the Elements
            if totemSelectedIndex == 0 then
                AssignTotemToCallSet(totemActiveSet, totemActiveElem, 0, nil)
            else
                local sel = totemCurrentList[totemSelectedIndex]
                if sel then
                    AssignTotemToCallSet(totemActiveSet, totemActiveElem, sel.spellID, sel.name)
                end
            end
            RefreshTotemWheel()
        elseif button == "PAD3" then
            -- [X] Clear current element slot
            AssignTotemToCallSet(totemActiveSet, totemActiveElem, 0, nil)
            RefreshTotemWheel()
        elseif button == "PAD4" then
            -- [Y] Pick up /ski totems macro to drop on controller action bar
            ns.CreateTotemEditorMacro(true)
        elseif button == "PAD2" then
            -- [B] Close
            self:Hide()
        end
    end)

    f:SetScript("OnShow", function(self)
        LockTotemWheelCamera()
        if self.EnableGamePadButton then
            pcall(self.EnableGamePadButton, self, true)
        end
        RefreshTotemWheel()
    end)

    f:SetScript("OnHide", function(self)
        if self.EnableGamePadButton then
            pcall(self.EnableGamePadButton, self, false)
        end
        RestoreTotemWheelCamera()
    end)

    totemWheelFrame = f
    return f
end

function ns.OpenTotemWheel(elemIdx)
    if not IsPlayerShaman() then
        ns.Print("The Totem Swapper Wheel is for Shaman characters.")
        return
    end
    local wf = EnsureTotemWheel()
    if elemIdx and elemIdx >= 1 and elemIdx <= 4 then
        totemActiveElem = elemIdx
        totemSelectedIndex = 1
        RefreshTotemWheel()
        wf:Show()
        return
    end
    if wf:IsShown() then
        wf:Hide()
    else
        totemSelectedIndex = 1
        RefreshTotemWheel()
        wf:Show()
    end
end

function ns.InitTotems()
    if not IsPlayerShaman() then return end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("UPDATE_MULTI_CAST_ACTIONBAR")
    ev:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
    ev:RegisterEvent("PLAYER_TOTEM_UPDATE")
    ev:RegisterEvent("SPELLS_CHANGED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function()
        ns.UpdateTotemHUD()
        if totemWheelFrame and totemWheelFrame:IsShown() then
            RefreshTotemWheel()
        end
    end)

    ns.UpdateTotemHUD()
end
