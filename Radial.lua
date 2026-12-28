local addonName, ns = ...

local MAX_RADIALS = 24
local OUTER_SLOTS = 8
local WHEEL_DIAMETER = 236
local SLOT_RING_RADIUS = 78
local OUTER_SLOT_SIZE = 46
local CENTER_SLOT_SIZE = 48
local DEFAULT_ICON = 134400 -- Interface\Icons\INV_Misc_QuestionMark
local CIRCLE_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local FONT_FACE = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- Direction labels (clockwise from 12 o'clock)
ns.RADIAL_SLOT_LABELS = {
    [0] = "Center",
    [1] = "Top",
    [2] = "Top-Right",
    [3] = "Right",
    [4] = "Bottom-Right",
    [5] = "Bottom",
    [6] = "Bottom-Left",
    [7] = "Left",
    [8] = "Top-Left",
}

-- Angles in degrees clockwise from 12 o'clock (0 = Top, 90 = Right, 180 = Bottom, 270 = Left)
ns.RADIAL_SLOT_ANGLES = {
    [1] = 0,
    [2] = 45,
    [3] = 90,
    [4] = 135,
    [5] = 180,
    [6] = 225,
    [7] = 270,
    [8] = 315,
}

-- Friendly labels for gamepad button keys
local PAD_LABELS = {
    PAD1 = "A",
    PAD2 = "B",
    PAD3 = "X",
    PAD4 = "Y",
    PAD5 = "LB2",
    PAD6 = "RB2",
    PADDUP = "D-Up",
    PADDDOWN = "D-Down",
    PADDLEFT = "D-Left",
    PADDRIGHT = "D-Right",
    PADLSHOULDER = "LB",
    PADRSHOULDER = "RB",
    PADLTRIGGER = "LT",
    PADRTRIGGER = "RT",
    PADLSTICK = "L3",
    PADRSTICK = "R3",
    PADBACK = "Back",
    PADFORWARD = "Start",
    PADSYSTEM = "Home",
    PADSOCIAL = "Share",
    PADPADDLE1 = "P1",
    PADPADDLE2 = "P2",
    PADPADDLE3 = "P3",
    PADPADDLE4 = "P4",
}

local function IsSecret(val)
    return issecretvalue and issecretvalue(val) or false
end

------------------------------------------------------------------------
-- Multi-version Spell / Item / Macro / Toy API helpers
------------------------------------------------------------------------

function ns.RadialGetSpellInfo(spellQuery)
    if not spellQuery then return nil end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, spellQuery)
        if ok and info and not IsSecret(info.name) then
            return info.name, info.iconID, info.spellID
        end
    end
    if GetSpellInfo then
        local ok, name, _, icon, _, _, _, spellID = pcall(GetSpellInfo, spellQuery)
        if ok and name and not IsSecret(name) then
            return name, icon, spellID
        end
    end
    return nil
end

function ns.RadialGetSpellTexture(spellQuery)
    if not spellQuery then return nil end
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, tex = pcall(C_Spell.GetSpellTexture, spellQuery)
        if ok and tex and not IsSecret(tex) then
            return tex
        end
    end
    if GetSpellTexture then
        local ok, tex = pcall(GetSpellTexture, spellQuery)
        if ok and tex and not IsSecret(tex) then
            return tex
        end
    end
    local _, icon = ns.RadialGetSpellInfo(spellQuery)
    return icon
end

local function SafeGetSpellCooldown(spellQuery)
    if not spellQuery then return 0, 0, 1 end
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, spellQuery)
        if ok and info and not IsSecret(info.startTime) and not IsSecret(info.duration) then
            return info.startTime or 0, info.duration or 0, info.isEnabled and 1 or 0
        end
    end
    if GetSpellCooldown then
        local ok, start, duration, enabled = pcall(GetSpellCooldown, spellQuery)
        if ok and not IsSecret(start) and not IsSecret(duration) then
            return start or 0, duration or 0, enabled or 1
        end
    end
    return 0, 0, 1
end

local function SafeIsUsableSpell(spellQuery)
    if not spellQuery then return true, false end
    if C_Spell and C_Spell.IsSpellUsable then
        local ok, usable, noMana = pcall(C_Spell.IsSpellUsable, spellQuery)
        if ok and not IsSecret(usable) and not IsSecret(noMana) then
            return usable ~= false, noMana == true
        end
    end
    if IsUsableSpell then
        local ok, usable, noMana = pcall(IsUsableSpell, spellQuery)
        if ok and not IsSecret(usable) and not IsSecret(noMana) then
            return usable ~= false, noMana == true
        end
    end
    return true, false
end

function ns.RadialGetItemInfo(itemQuery)
    if not itemQuery then return nil end
    local itemID, icon
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, id, _, _, _, instantIcon = pcall(C_Item.GetItemInfoInstant, itemQuery)
        if ok and id then
            itemID = id
            icon = instantIcon
        end
    elseif GetItemInfoInstant then
        local ok, id, _, _, _, instantIcon = pcall(GetItemInfoInstant, itemQuery)
        if ok and id then
            itemID = id
            icon = instantIcon
        end
    end

    local name
    if C_Item and C_Item.GetItemNameByID and itemID then
        local ok, n = pcall(C_Item.GetItemNameByID, itemID)
        if ok and n then name = n end
    end
    if not name and C_Item and C_Item.GetItemInfo then
        local ok, n, _, _, _, _, _, _, _, _, tex = pcall(C_Item.GetItemInfo, itemQuery)
        if ok and n then
            name = n
            icon = icon or tex
        end
    elseif not name and GetItemInfo then
        local ok, n, _, _, _, _, _, _, _, _, tex = pcall(GetItemInfo, itemQuery)
        if ok and n then
            name = n
            icon = icon or tex
        end
    end
    if not icon and C_Item and C_Item.GetItemIconByID and itemID then
        local ok, tex = pcall(C_Item.GetItemIconByID, itemID)
        if ok then icon = tex end
    elseif not icon and GetItemIcon and itemID then
        local ok, tex = pcall(GetItemIcon, itemID)
        if ok then icon = tex end
    end
    return name, icon, itemID
end

local function SafeGetItemCooldown(itemID)
    if not itemID then return 0, 0, 1 end
    if C_Container and C_Container.GetItemCooldown then
        local ok, start, duration, enabled = pcall(C_Container.GetItemCooldown, itemID)
        if ok and not IsSecret(start) and not IsSecret(duration) then
            return start or 0, duration or 0, enabled or 1
        end
    elseif GetItemCooldown then
        local ok, start, duration, enabled = pcall(GetItemCooldown, itemID)
        if ok and not IsSecret(start) and not IsSecret(duration) then
            return start or 0, duration or 0, enabled or 1
        end
    end
    return 0, 0, 1
end

local function SafeGetItemCount(itemID)
    if not itemID then return 0 end
    if C_Item and C_Item.GetItemCount then
        local ok, count = pcall(C_Item.GetItemCount, itemID, false, true)
        if ok and type(count) == "number" then return count end
    elseif GetItemCount then
        local ok, count = pcall(GetItemCount, itemID, false, true)
        if ok and type(count) == "number" then return count end
    end
    return 0
end

-- Resolve live icon, name, cooldown, usability, and stack count for any slot entry
function ns.RadialResolveEntry(entry)
    if not entry then return nil end
    local kind = entry.kind or "spell"
    local name = entry.name or ""
    local icon = entry.icon or DEFAULT_ICON
    local start, duration, enabled = 0, 0, 1
    local usable, noMana = true, false
    local count = nil

    if kind == "spell" then
        local query = entry.id or entry.name
        local sName, sIcon = ns.RadialGetSpellInfo(query)
        if not sName and entry.name and entry.name ~= query then
            sName, sIcon = ns.RadialGetSpellInfo(entry.name)
        end
        name = sName or name
        icon = ns.RadialGetSpellTexture(query) or sIcon or icon
        start, duration, enabled = SafeGetSpellCooldown(entry.id or name)
        usable, noMana = SafeIsUsableSpell(entry.id or name)
    elseif kind == "item" or kind == "toy" then
        local query = entry.id or entry.name
        local iName, iIcon, iID = ns.RadialGetItemInfo(query)
        name = iName or name
        icon = iIcon or icon
        local idNum = iID or tonumber(entry.id)
        if idNum then
            start, duration, enabled = SafeGetItemCooldown(idNum)
            if kind == "item" then
                local c = SafeGetItemCount(idNum)
                if c and c > 1 then
                    count = c
                end
                usable = (c and c > 0) or (IsEquippedItem and IsEquippedItem(idNum)) or false
            end
        end
    elseif kind == "macro" then
        local macroName = entry.id or entry.name
        if GetMacroInfo and macroName then
            local mName, mIcon = GetMacroInfo(macroName)
            if mName then
                name = mName
                icon = mIcon or icon
            end
        end
    end

    return {
        kind = kind,
        name = name,
        icon = icon or DEFAULT_ICON,
        start = start or 0,
        duration = duration or 0,
        enabled = enabled or 1,
        usable = usable,
        noMana = noMana,
        count = count,
    }
end

-- Convert current cursor payload (spell/item/macro/toy/petaction) into a slot entry
function ns.RadialEntryFromCursor()
    local infoType, arg1, arg2, arg3 = GetCursorInfo()
    if not infoType then return nil end

    if infoType == "spell" then
        -- arg1 = spellSlot, arg2 = bookType ("spell"/"pet"), arg3 = spellID (in modern clients)
        local spellID = arg3
        if not spellID and C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
            local bank = (arg2 == "pet") and Enum.SpellBookSpellBank.Pet or Enum.SpellBookSpellBank.Player
            local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, arg1, bank)
            if ok and info then
                spellID = info.spellID or info.actionID
            end
        elseif not spellID and GetSpellBookItemInfo then
            local _, id = GetSpellBookItemInfo(arg1, arg2 or "spell")
            spellID = id
        end

        local name, icon, resolvedID
        if spellID then
            name, icon, resolvedID = ns.RadialGetSpellInfo(spellID)
        end
        if not name and C_SpellBook and C_SpellBook.GetSpellBookItemName then
            local bank = (arg2 == "pet") and Enum.SpellBookSpellBank.Pet or Enum.SpellBookSpellBank.Player
            local ok, sName = pcall(C_SpellBook.GetSpellBookItemName, arg1, bank)
            if ok and sName then
                name = sName
                local _, i2, id2 = ns.RadialGetSpellInfo(sName)
                icon = icon or i2
                resolvedID = resolvedID or id2
            end
        elseif not name and GetSpellBookItemName then
            local sName = GetSpellBookItemName(arg1, arg2 or "spell")
            if sName then
                name = sName
                local _, i2, id2 = ns.RadialGetSpellInfo(sName)
                icon = icon or i2
                resolvedID = resolvedID or id2
            end
        end
        if name or spellID then
            return {
                kind = "spell",
                id = resolvedID or spellID,
                name = name or ("Spell #" .. tostring(spellID)),
                icon = icon or ns.RadialGetSpellTexture(resolvedID or spellID or name) or DEFAULT_ICON,
            }
        end
    elseif infoType == "item" then
        local itemID = arg1
        local name, icon = ns.RadialGetItemInfo(arg2 or itemID)
        if itemID or name then
            return {
                kind = "item",
                id = itemID,
                name = name or ("Item #" .. tostring(itemID)),
                icon = icon or DEFAULT_ICON,
            }
        end
    elseif infoType == "macro" then
        local mName, mIcon = GetMacroInfo(arg1)
        if mName then
            return {
                kind = "macro",
                id = mName,
                name = mName,
                icon = mIcon or DEFAULT_ICON,
            }
        end
    elseif infoType == "mount" then
        if C_MountJournal and C_MountJournal.GetMountInfoByID then
            local mName, spellID, mIcon = C_MountJournal.GetMountInfoByID(arg1)
            if mName and spellID then
                return {
                    kind = "spell",
                    id = spellID,
                    name = mName,
                    icon = mIcon or DEFAULT_ICON,
                }
            end
        end
    elseif infoType == "companion" then
        if GetCompanionInfo then
            local _, cName, spellID, cIcon = GetCompanionInfo(arg2 or "MOUNT", arg1)
            if cName and spellID then
                return {
                    kind = "spell",
                    id = spellID,
                    name = cName,
                    icon = cIcon or DEFAULT_ICON,
                }
            end
        end
    elseif infoType == "petaction" then
        if GetPetActionInfo then
            local pName, pIcon, _, _, _, _, spellID = GetPetActionInfo(arg1)
            if pName then
                return {
                    kind = "spell",
                    id = spellID,
                    name = pName,
                    icon = pIcon or DEFAULT_ICON,
                }
            end
        end
    end

    return nil
end

------------------------------------------------------------------------
-- GamePad & Binding Formatting Helpers
------------------------------------------------------------------------

local function SafeGetCVar(name)
    if C_CVar and C_CVar.GetCVar then
        local ok, val = pcall(C_CVar.GetCVar, name)
        if ok then return val end
    elseif GetCVar then
        local ok, val = pcall(GetCVar, name)
        if ok then return val end
    end
    return nil
end

local function SafeSetCVar(name, value)
    if InCombatLockdown() then return false end
    if C_CVar and C_CVar.SetCVar then
        local ok = pcall(C_CVar.SetCVar, name, value)
        return ok
    elseif SetCVar then
        local ok = pcall(SetCVar, name, value)
        return ok
    end
    return false
end

function ns.RadialGetEmulatedModifiers()
    local shiftPad = SafeGetCVar("GamePadEmulateShift")
    local ctrlPad = SafeGetCVar("GamePadEmulateCtrl")
    local altPad = SafeGetCVar("GamePadEmulateAlt")
    if shiftPad == "none" or shiftPad == "" then shiftPad = nil end
    if ctrlPad == "none" or ctrlPad == "" then ctrlPad = nil end
    if altPad == "none" or altPad == "" then altPad = nil end
    return shiftPad, ctrlPad, altPad
end

function ns.RadialFormatBinding(binding)
    if not binding or binding == "" then
        return "Unbound"
    end
    local shiftPad, ctrlPad, altPad = ns.RadialGetEmulatedModifiers()
    local isPadBind = binding:find("PAD", 1, true) ~= nil
    local parts = {}
    for token in binding:gmatch("[^%-]+") do
        local up = token:upper()
        if up == "SHIFT" then
            parts[#parts + 1] = (shiftPad and PAD_LABELS[shiftPad:upper()]) or (isPadBind and "LT") or "Shift"
        elseif up == "CTRL" then
            parts[#parts + 1] = (ctrlPad and PAD_LABELS[ctrlPad:upper()]) or (isPadBind and "RT") or "Ctrl"
        elseif up == "ALT" then
            parts[#parts + 1] = (altPad and PAD_LABELS[altPad:upper()]) or (isPadBind and "RB") or "Alt"
        else
            parts[#parts + 1] = PAD_LABELS[up] or up
        end
    end
    return table.concat(parts, " + ")
end

-- Check if a gamepad key is currently configured as an emulated Shift/Ctrl/Alt modifier
function ns.RadialIsEmulatedModifierKey(key)
    if not key then return false end
    local up = key:upper()
    local shiftPad, ctrlPad, altPad = ns.RadialGetEmulatedModifiers()
    if shiftPad and shiftPad:upper() == up then return true end
    if ctrlPad and ctrlPad:upper() == up then return true end
    if altPad and altPad:upper() == up then return true end
    return false
end

-- Extract best matching stick (x, y, len) from a single C_GamePad mapped state table
local function ExtractStickFromState(state, wantRight)
    if not state or not state.sticks then
        return nil
    end

    local primaryIdx, secondaryIdx = nil, nil
    if C_GamePad and C_GamePad.StickIndexToConfigName then
        for i = 1, #state.sticks do
            -- WoW's C_GamePad.StickIndexToConfigName expects a 0-based C++ stick index (i - 1)
            local okName, sName = pcall(C_GamePad.StickIndexToConfigName, i - 1)
            if okName and type(sName) == "string" then
                local low = sName:lower()
                if wantRight then
                    if not primaryIdx and (low == "right" or low == "padrstick") then
                        primaryIdx = i
                    elseif not secondaryIdx and (low == "camera" or low == "look") then
                        secondaryIdx = i
                    end
                else
                    if not primaryIdx and (low == "left" or low == "padlstick") then
                        primaryIdx = i
                    elseif not secondaryIdx and low == "movement" then
                        secondaryIdx = i
                    end
                end
            end
        end
    end

    if not primaryIdx then
        primaryIdx = wantRight and 2 or 1
    end

    local bestX, bestY, bestLen = nil, nil, -1
    local function Consider(idx)
        local stick = idx and state.sticks[idx]
        if stick and type(stick.x) == "number" and type(stick.y) == "number" then
            local x, y = stick.x, stick.y
            local len = type(stick.len) == "number" and stick.len or math.sqrt(x * x + y * y)
            if len > bestLen then
                bestX, bestY, bestLen = x, y, len
            end
        end
    end

    Consider(primaryIdx)
    if bestLen < 0.05 and secondaryIdx then
        Consider(secondaryIdx)
    end
    if bestLen >= 0 then
        return bestX, bestY, bestLen
    end
    return nil
end

-- Read analog stick state from C_GamePad.GetDeviceMappedState() across combined, active, and all Steam/HID devices
local function PollStickFromMappedState(wantStick)
    if not C_GamePad or not C_GamePad.GetDeviceMappedState then
        return nil
    end

    local wantRight = (wantStick ~= "LEFT")
    local bestX, bestY, bestLen = nil, nil, -1
    local checked = {}

    local function CheckDevice(devID)
        local key = devID == nil and "COMBINED" or tostring(devID)
        if checked[key] then return end
        checked[key] = true

        local ok, state
        if devID == nil then
            ok, state = pcall(C_GamePad.GetDeviceMappedState)
        else
            ok, state = pcall(C_GamePad.GetDeviceMappedState, devID)
        end
        if ok and state and state.sticks then
            local x, y, len = ExtractStickFromState(state, wantRight)
            if x and y and len and len > bestLen then
                bestX, bestY, bestLen = x, y, len
            end
        end
    end

    -- 1. Combined / default active mapped state (most reliable on Steam Deck / Proton)
    CheckDevice(nil)

    -- 2. Explicitly active device ID
    if bestLen < 0.15 and C_GamePad.GetActiveDeviceID then
        local okId, activeID = pcall(C_GamePad.GetActiveDeviceID)
        if okId and activeID then
            CheckDevice(activeID)
        end
    end

    -- 3. Fallback across all connected gamepad device IDs (handles multi-device Steam Input setups)
    if bestLen < 0.15 and C_GamePad.GetAllDeviceIDs then
        local okAll, ids = pcall(C_GamePad.GetAllDeviceIDs)
        if okAll and type(ids) == "table" then
            for _, id in ipairs(ids) do
                CheckDevice(id)
            end
        end
    end

    if bestLen >= 0 then
        return bestX, bestY, bestLen
    end
    return nil
end

local function DoesStickNameMatch(stickName, wantStick)
    if type(stickName) ~= "string" then return false end
    local low = stickName:lower()
    if wantStick == "LEFT" then
        return low == "left" or low == "movement" or low == "padlstick"
    else
        return low == "right" or low == "camera" or low == "padrstick"
    end
end

-- Convert stick (x, y, len) to sector 1..8 (clockwise from Top) or 0 (neutral/center)
local function StickVectorToSector(x, y, len, deadzone, currentSector)
    local dz = deadzone or 0.30
    -- Apply slight hysteresis when leaving an already-selected outer slot to prevent edge flicker
    local releaseThresh = dz * 0.65
    if (currentSector and currentSector > 0) then
        if len < releaseThresh then
            return 0
        end
    else
        if len < dz then
            return 0
        end
    end

    local deg = math.deg(math.atan2(x, y))
    if deg < 0 then
        deg = deg + 360
    end
    return (math.floor((deg + 22.5) / 45) % 8) + 1
end

------------------------------------------------------------------------
-- Circle Mask & Visual Helpers (Matches WoW Forever Radial + Yellow Triangle)
------------------------------------------------------------------------

local function ApplyCircleMask(parent, tex)
    if not parent or not tex or not parent.CreateMaskTexture then
        return nil
    end
    local ok, mask = pcall(parent.CreateMaskTexture, parent)
    if not ok or not mask then
        return nil
    end
    mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
    return mask
end

function ns.RadialApplyCircleMask(parent, tex)
    return ApplyCircleMask(parent, tex)
end

-- Build a crisp layered circular ring texture stack (matching the WoW Forever double gold border)
local function CreateCircleDisc(parent, diameter, r, g, b, a, layer, sublevel)
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
    tex:SetSize(diameter, diameter)
    tex:SetPoint("CENTER", parent, "CENTER", 0, 0)
    tex:SetColorTexture(r, g, b, a or 1)
    ApplyCircleMask(parent, tex)
    return tex
end

-- Build a crisp yellow upward triangle indicator matching Screenshot 2 (zero external texture dependency)
local function CreateYellowFlyoutTriangle(parent)
    local tri = CreateFrame("Frame", nil, parent)
    tri:SetSize(16, 8)
    tri:SetPoint("BOTTOM", parent, "TOP", 0, -2)
    local level = (parent.GetFrameLevel and parent:GetFrameLevel()) or 1
    tri:SetFrameLevel(math.min(level + 6, 10000))

    -- 6 stacked horizontal bars forming a sharp pyramid with dark bottom/side framing
    local rows = {
        { w = 16, y = 0, r = 0.25, g = 0.16, b = 0.02, a = 0.95 }, -- dark bottom rim
        { w = 14, y = 1, r = 0.95, g = 0.72, b = 0.04, a = 1.00 }, -- warm gold base
        { w = 12, y = 2, r = 1.00, g = 0.84, b = 0.08, a = 1.00 },
        { w = 10, y = 3, r = 1.00, g = 0.88, b = 0.14, a = 1.00 },
        { w = 7,  y = 4, r = 1.00, g = 0.92, b = 0.22, a = 1.00 },
        { w = 4,  y = 5, r = 1.00, g = 0.95, b = 0.35, a = 1.00 },
        { w = 2,  y = 6, r = 1.00, g = 0.98, b = 0.55, a = 1.00 },
    }
    for _, row in ipairs(rows) do
        local bar = tri:CreateTexture(nil, "OVERLAY")
        bar:SetSize(row.w, 1.4)
        bar:SetPoint("BOTTOM", tri, "BOTTOM", 0, row.y)
        bar:SetColorTexture(row.r, row.g, row.b, row.a)
    end

    return tri
end

------------------------------------------------------------------------
-- Character Radial Storage & CRUD Helpers
------------------------------------------------------------------------

function ns.GetRadialsList()
    ns.charDB = ns.charDB or ns.GetCharDB()
    ns.charDB.radials = ns.charDB.radials or {}
    return ns.charDB.radials
end

function ns.GetRadialByID(id)
    if not id then return nil end
    local list = ns.GetRadialsList()
    for i, r in ipairs(list) do
        if r.id == id then
            return r, i
        end
    end
    return nil
end

function ns.GetRadialPrimaryEntry(radial)
    if not radial or not radial.slots then return nil end
    if radial.slots[0] then
        return radial.slots[0]
    end
    for i = 1, OUTER_SLOTS do
        if radial.slots[i] then
            return radial.slots[i]
        end
    end
    return nil
end

function ns.CountRadialSlots(radial)
    if not radial or not radial.slots then return 0 end
    local n = 0
    for idx = 0, OUTER_SLOTS do
        if radial.slots[idx] then
            n = n + 1
        end
    end
    return n
end

local function NowEpoch()
    if GetServerTime then
        local ok, t = pcall(GetServerTime)
        if ok and type(t) == "number" and t > 0 then
            return math.floor(t)
        end
    end
    if time then
        local ok, t = pcall(time)
        if ok and type(t) == "number" and t > 0 then
            return math.floor(t)
        end
    end
    return 1
end

function ns.MarkRadialModified(radial)
    if not radial then return end
    local now = NowEpoch()
    local prev = tonumber(radial.updatedAt) or 0
    radial.updatedAt = (now > prev) and now or (prev + 1)
end

local pendingMacroDeletions = {}
local isWritingRadialMacro = false
local ignoreMacroEventsUntil = 0

local function FindRadialMacroIndex(radialID, macroName)
    if not (GetNumMacros and GetMacroInfo) then
        if macroName and GetMacroIndexByName then
            return GetMacroIndexByName(macroName) or 0
        end
        return 0
    end

    local numGlobal, numChar = GetNumMacros()
    local wantName = macroName or ("SCARad" .. tostring(radialID))
    local suffix = "RadialTrigger" .. tostring(radialID)

    local function ScanRange(startIdx, endIdx)
        local byTrigger = 0
        for idx = startIdx, endIdx do
            local mName, _, mBody = GetMacroInfo(idx)
            if mName == wantName then
                return idx
            end
            if byTrigger == 0 and type(mBody) == "string" and mBody:find(suffix .. " ", 1, true) then
                byTrigger = idx
            end
        end
        return byTrigger
    end

    -- Prefer character-specific macros (121..138) so alts never collide
    local idx = ScanRange(121, 120 + (numChar or 0))
    if idx > 0 then return idx end
    return ScanRange(1, numGlobal or 0)
end

local function DeleteRadialMacroByID(id, macroName)
    if not id then return false end
    if InCombatLockdown and InCombatLockdown() then
        pendingMacroDeletions[id] = macroName or ("SCARad" .. tostring(id))
        return false
    end
    pendingMacroDeletions[id] = nil
    if not DeleteMacro then return false end

    local idx = FindRadialMacroIndex(id, macroName)
    if idx and idx > 0 then
        isWritingRadialMacro = true
        pcall(DeleteMacro, idx)
        isWritingRadialMacro = false
        ignoreMacroEventsUntil = ((GetTime and GetTime()) or 0) + 0.3
        return true
    end
    return false
end

local function FlushPendingMacroDeletions()
    if InCombatLockdown and InCombatLockdown() then return end
    for id, mName in pairs(pendingMacroDeletions) do
        DeleteRadialMacroByID(id, mName)
    end
end

function ns.CreateNewRadial(name)
    local list = ns.GetRadialsList()
    if #list >= MAX_RADIALS then
        ns.Print("Maximum of " .. MAX_RADIALS .. " custom radials reached.")
        return nil
    end

    -- Find first unused ID in 1..MAX_RADIALS so trigger buttons map 1:1 cleanly
    local used = {}
    for _, r in ipairs(list) do
        used[r.id] = true
    end
    local nextID = nil
    for id = 1, MAX_RADIALS do
        if not used[id] then
            nextID = id
            break
        end
    end
    if not nextID then return nil end

    local radial = {
        id = nextID,
        name = (name and name ~= "") and name or ("Radial " .. nextID),
        binding = nil,
        macroName = "SCARad" .. nextID,
        slots = {},
        updatedAt = NowEpoch(),
    }
    pendingMacroDeletions[nextID] = nil
    table.insert(list, radial)
    ns.SyncAllRadials()
    return radial
end

function ns.DeleteRadial(id)
    local list = ns.GetRadialsList()
    for i, r in ipairs(list) do
        if r.id == id then
            local mName = ns.GetRadialMacroName(r)
            table.remove(list, i)
            DeleteRadialMacroByID(id, mName)
            ns.SyncAllRadials()
            return true
        end
    end
    return false
end

------------------------------------------------------------------------
-- Radial Presets: Export to Ready-to-Paste Lua & Non-Destructive Load
------------------------------------------------------------------------

local function EscapeLuaString(str)
    str = tostring(str or "")
    str = str:gsub("\\", "\\\\")
    str = str:gsub("\"", "\\\"")
    str = str:gsub("\r", "\\r")
    str = str:gsub("\n", "\\n")
    return "\"" .. str .. "\""
end

local function FormatPresetEntryLua(radial, indent)
    local ind = indent or "    "
    local lines = {}
    table.insert(lines, ind .. "{")
    table.insert(lines, ind .. "    name = " .. EscapeLuaString(radial.name or "Radial") .. ",")
    table.insert(lines, ind .. "    slots = {")
    for idx = 0, OUTER_SLOTS do
        local e = radial.slots and radial.slots[idx]
        if e then
            local parts = {
                "kind = " .. EscapeLuaString(e.kind or "spell"),
            }
            if type(e.id) == "number" then
                table.insert(parts, "id = " .. tostring(e.id))
            elseif type(e.id) == "string" and e.id ~= "" then
                table.insert(parts, "id = " .. EscapeLuaString(e.id))
            end
            if type(e.name) == "string" and e.name ~= "" then
                table.insert(parts, "name = " .. EscapeLuaString(e.name))
            end
            table.insert(lines, string.format("%s        [%d] = { %s },", ind, idx, table.concat(parts, ", ")))
        end
    end
    table.insert(lines, ind .. "    },")
    table.insert(lines, ind .. "},")
    return table.concat(lines, "\n")
end

local function GetPlayerClassFile()
    if UnitClass then
        local _, classFile = UnitClass("player")
        if type(classFile) == "string" and classFile ~= "" then
            return classFile:upper()
        end
    end
    return "ALL"
end

function ns.BuildRadialPresetsLua(onlyRadialID)
    local classFile = GetPlayerClassFile()
    local lines = {}

    if onlyRadialID then
        local r = ns.GetRadialByID(onlyRadialID)
        if not r then
            return nil, "No radial found with ID " .. tostring(onlyRadialID)
        end
        table.insert(lines, "-- Paste this entry inside ns.RadialPresets." .. classFile .. " in Data.lua:")
        table.insert(lines, FormatPresetEntryLua(r, "    "))
        return table.concat(lines, "\n"), classFile
    end

    local list = ns.GetRadialsList()
    table.insert(lines, "-- Paste into Data.lua (replaces ns.RadialPresets." .. classFile .. "):")
    table.insert(lines, "ns.RadialPresets." .. classFile .. " = {")
    for _, r in ipairs(list) do
        table.insert(lines, FormatPresetEntryLua(r, "    "))
    end
    table.insert(lines, "}")
    return table.concat(lines, "\n"), classFile
end

function ns.ExportRadialPresetsLua(onlyRadialID)
    local code, classOrErr = ns.BuildRadialPresetsLua(onlyRadialID)
    if not code then
        ns.Print("|cffff5555Export failed:|r " .. tostring(classOrErr))
        return nil
    end
    local title
    if onlyRadialID then
        title = "|cff00ccffSkiedude Custom Addon|r  Export Single Preset  |cffaaaaaa(Ctrl+C, paste into Data.lua)|r"
    else
        title = "|cff00ccffSkiedude Custom Addon|r  Export " .. tostring(classOrErr) .. " Presets  |cffaaaaaa(Ctrl+C, paste into Data.lua)|r"
    end
    ns.ShowRadialLogPopup(code, title)
    ns.Print("Preset Lua exported (highlighted & ready for |cffffff00Ctrl+C|r — paste into |cffffff00Data.lua|r).")
    return code
end

local function ClonePresetSlots(presetSlots)
    local cloned = {}
    if type(presetSlots) ~= "table" then
        return cloned
    end
    for idx = 0, OUTER_SLOTS do
        local src = presetSlots[idx]
        if type(src) == "table" then
            local entry = {
                kind = src.kind or "spell",
                id = src.id,
                name = src.name or "",
                icon = src.icon,
            }
            local resolved = ns.RadialResolveEntry(entry)
            if resolved then
                if entry.name == "" and resolved.name and resolved.name ~= "" then
                    entry.name = resolved.name
                end
                entry.icon = resolved.icon or entry.icon or DEFAULT_ICON
            else
                entry.icon = entry.icon or DEFAULT_ICON
            end
            cloned[idx] = entry
        end
    end
    return cloned
end

function ns.LoadClassRadialPresets(overwrite, silent)
    local presetsRoot = ns.RadialPresets
    if type(presetsRoot) ~= "table" then
        if not silent then
            ns.Print("No radial presets are defined in Data.lua yet.")
        end
        return 0, 0, 0
    end

    local classFile = GetPlayerClassFile()
    local sourcePresets = {}
    if type(presetsRoot[classFile]) == "table" then
        for _, p in ipairs(presetsRoot[classFile]) do
            table.insert(sourcePresets, p)
        end
    end
    if classFile ~= "ALL" and type(presetsRoot.ALL) == "table" then
        for _, p in ipairs(presetsRoot.ALL) do
            table.insert(sourcePresets, p)
        end
    end

    if #sourcePresets == 0 then
        if not silent then
            ns.Print("No radial presets found in Data.lua for class |cffffff00" .. classFile .. "|r.")
        end
        return 0, 0, 0
    end

    local list = ns.GetRadialsList()
    local byName = {}
    for _, r in ipairs(list) do
        if type(r.name) == "string" and r.name ~= "" then
            byName[r.name:lower()] = r
        end
    end

    local added, updated, skipped = 0, 0, 0
    local changedRadials = {}

    for _, preset in ipairs(sourcePresets) do
        if type(preset) == "table" and type(preset.name) == "string" and preset.name ~= "" then
            local key = preset.name:lower()
            local existing = byName[key]
            if existing then
                if overwrite then
                    existing.slots = ClonePresetSlots(preset.slots)
                    ns.MarkRadialModified(existing)
                    updated = updated + 1
                    table.insert(changedRadials, existing)
                else
                    skipped = skipped + 1
                end
            else
                if #list < MAX_RADIALS then
                    local used = {}
                    for _, r in ipairs(list) do
                        used[r.id] = true
                    end
                    local nextID = nil
                    for id = 1, MAX_RADIALS do
                        if not used[id] then
                            nextID = id
                            break
                        end
                    end
                    if nextID then
                        local newRadial = {
                            id = nextID,
                            name = preset.name,
                            binding = nil,
                            macroName = "SCARad" .. nextID,
                            slots = ClonePresetSlots(preset.slots),
                            updatedAt = NowEpoch(),
                        }
                        pendingMacroDeletions[nextID] = nil
                        table.insert(list, newRadial)
                        byName[key] = newRadial
                        added = added + 1
                        table.insert(changedRadials, newRadial)
                    end
                end
            end
        end
    end

    if added > 0 or updated > 0 then
        ns.SyncAllRadials()
        if not InCombatLockdown() then
            for _, r in ipairs(changedRadials) do
                ns.CreateOrUpdateRadialMacro(r, false)
            end
        end
    end

    if not silent then
        if added == 0 and updated == 0 then
            ns.Print(string.format("All %d %s preset(s) already exist locally. (Hold Shift + click Load Presets or run |cffffff00/ski radial presets overwrite|r to overwrite matches.)",
                skipped, classFile))
        else
            ns.Print(string.format("Presets loaded for |cffffff00%s|r: |cff55ff55%d added|r, |cffffff00%d updated|r, %d kept as-is.",
                classFile, added, updated, skipped))
        end
    end

    return added, updated, skipped
end

------------------------------------------------------------------------
-- Two-Way Macro Comment Sync (Server-Synced Across Machines!)
------------------------------------------------------------------------

local MACRO_MAX_BYTES = 255

local function SanitizeMacroToken(str)
    str = tostring(str or "")
    str = str:gsub("[\r\n]", " "):gsub(",", " "):match("^%s*(.-)%s*$") or ""
    return str
end

local function SanitizeMacroHeaderName(str)
    str = tostring(str or "")
    str = str:gsub("[\r\n]", " "):match("^%s*(.-)%s*$") or ""
    return str
end

local function EncodeSlotToken(entry)
    if type(entry) ~= "table" then return "-" end
    local kind = entry.kind or "spell"
    local numID = tonumber(entry.id)

    if kind == "spell" then
        if numID and numID > 0 then
            return "s" .. tostring(math.floor(numID))
        end
        local nm = SanitizeMacroToken(entry.name)
        return (nm ~= "") and ("sn" .. nm) or "-"
    elseif kind == "item" then
        if numID and numID > 0 then
            return "i" .. tostring(math.floor(numID))
        end
        local nm = SanitizeMacroToken(entry.name)
        return (nm ~= "") and ("in" .. nm) or "-"
    elseif kind == "toy" then
        if numID and numID > 0 then
            return "t" .. tostring(math.floor(numID))
        end
        local nm = SanitizeMacroToken(entry.name)
        return (nm ~= "") and ("tn" .. nm) or "-"
    elseif kind == "macro" then
        local nm = SanitizeMacroToken(entry.id or entry.name)
        return (nm ~= "") and ("m" .. nm) or "-"
    end
    return "-"
end

local function ResolveDecodedEntry(kind, id, name)
    local entry = {
        kind = kind or "spell",
        id = id,
        name = name or "",
        icon = DEFAULT_ICON,
    }
    local resolved = ns.RadialResolveEntry(entry)
    if resolved then
        if (entry.name == "" or entry.name == nil) and resolved.name and resolved.name ~= "" then
            entry.name = resolved.name
        end
        entry.icon = resolved.icon or DEFAULT_ICON
    end
    if kind == "spell" and not entry.id and entry.name ~= "" then
        local sName, sIcon, sID = ns.RadialGetSpellInfo(entry.name)
        if sName then entry.name = sName end
        if sIcon then entry.icon = sIcon end
        if sID then entry.id = sID end
    elseif (kind == "item" or kind == "toy") then
        if not entry.id and entry.name ~= "" then
            local iName, iIcon, iID = ns.RadialGetItemInfo(entry.name)
            if iName then entry.name = iName end
            if iIcon then entry.icon = iIcon end
            if iID then entry.id = iID end
        elseif type(entry.id) == "number" and entry.name == "" and C_Item and C_Item.RequestLoadItemDataByID then
            pcall(C_Item.RequestLoadItemDataByID, entry.id)
        end
    end
    return entry
end

local function DecodeSlotToken(rawTok)
    local tok = tostring(rawTok or ""):match("^%s*(.-)%s*$") or ""
    if tok == "" or tok == "-" or tok:lower() == "empty" or tok:lower() == "none" then
        return nil
    end

    local idStr = tok:match("^s(%d+)$")
    if idStr then
        return ResolveDecodedEntry("spell", tonumber(idStr), "")
    end
    idStr = tok:match("^i(%d+)$")
    if idStr then
        return ResolveDecodedEntry("item", tonumber(idStr), "")
    end
    idStr = tok:match("^t(%d+)$")
    if idStr then
        return ResolveDecodedEntry("toy", tonumber(idStr), "")
    end

    local nameStr = tok:match("^sn(.+)$")
    if nameStr then
        return ResolveDecodedEntry("spell", nil, nameStr)
    end
    nameStr = tok:match("^in(.+)$")
    if nameStr then
        return ResolveDecodedEntry("item", nil, nameStr)
    end
    nameStr = tok:match("^tn(.+)$")
    if nameStr then
        return ResolveDecodedEntry("toy", nil, nameStr)
    end
    nameStr = tok:match("^m(.+)$")
    if nameStr then
        return ResolveDecodedEntry("macro", nameStr, nameStr)
    end

    -- Fallback: bare spell/item/macro name
    local sName, sIcon, sID = ns.RadialGetSpellInfo(tok)
    if sName or sID then
        return { kind = "spell", id = sID, name = sName or tok, icon = sIcon or DEFAULT_ICON }
    end
    local iName, iIcon, iID = ns.RadialGetItemInfo(tok)
    if iName or iID then
        return { kind = "item", id = iID, name = iName or tok, icon = iIcon or DEFAULT_ICON }
    end
    if GetMacroInfo then
        local mName, mIcon = GetMacroInfo(tok)
        if mName then
            return { kind = "macro", id = mName, name = mName, icon = mIcon or DEFAULT_ICON }
        end
    end
    return { kind = "spell", id = nil, name = tok, icon = DEFAULT_ICON }
end

local function SerializeRadialSlotString(radial)
    local tokens = {}
    for idx = 0, OUTER_SLOTS do
        tokens[idx + 1] = EncodeSlotToken(radial and radial.slots and radial.slots[idx] or nil)
    end
    return table.concat(tokens, ",")
end

local function BuildRadialMacroBody(radial, tooltipTarget)
    local rev = tonumber(radial.updatedAt) or 0
    if rev <= 0 then
        rev = NowEpoch()
        radial.updatedAt = rev
    end
    local cleanName = SanitizeMacroHeaderName(radial.name or ("Radial " .. tostring(radial.id)))
    local slotLine = "#S:" .. SerializeRadialSlotString(radial)
    local clickLine = string.format("/click SCARadialTrigger%d macro 1", radial.id)

    local function Assemble(tip, nm)
        local headerLine = string.format("#SCA1:%d:%s", rev, nm)
        return string.format("#showtooltip%s\n%s\n%s\n%s", tip, clickLine, headerLine, slotLine)
    end

    local body = Assemble(tooltipTarget or "", cleanName)
    if #body > MACRO_MAX_BYTES then
        -- Drop tooltip spell name first (icon is already set via EditMacro iconArg)
        body = Assemble("", cleanName)
    end
    if #body > MACRO_MAX_BYTES then
        -- Trim display name if macro-name slots made #S: unusually long
        local overhead = #Assemble("", "")
        local allowedName = math.max(0, MACRO_MAX_BYTES - overhead)
        body = Assemble("", cleanName:sub(1, allowedName))
    end
    return body
end

function ns.ParseRadialMacroBody(body, fallbackID, fallbackName)
    if type(body) ~= "string" or body == "" then return nil end

    local radialID = tonumber(body:match("SCARadialTrigger(%d+)")) or tonumber(fallbackID)
    if not radialID or radialID < 1 or radialID > MAX_RADIALS then
        return nil
    end

    local rev, headerName, compactSlots = nil, nil, nil
    local manualComments = {}

    for rawLine in (body .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        local line = rawLine:match("^%s*(.-)%s*$") or ""
        if line:sub(1, 1) == "#" then
            local lower = line:lower()
            if lower:sub(1, 5) == "#sca1" then
                local rStr, nm = line:match("^#[Ss][Cc][Aa]1:(%d+):(.*)$")
                if rStr then
                    rev = tonumber(rStr) or 0
                    headerName = SanitizeMacroHeaderName(nm)
                end
            elseif line:sub(1, 3) == "#S:" or line:sub(1, 3) == "#s:" then
                compactSlots = line:sub(4)
            elseif not lower:match("^#show") then
                local commentText = line:sub(2):match("^%s*(.-)%s*$") or ""
                if commentText ~= "" then
                    table.insert(manualComments, commentText)
                end
            end
        end
    end

    -- Format 1: Compact machine-synced #SCA1:<rev>:<name> + #S:<0..8>
    if compactSlots then
        local slots = {}
        local slotIdx = 0
        for tok in (compactSlots .. ","):gmatch("([^,]*),") do
            if slotIdx <= OUTER_SLOTS then
                slots[slotIdx] = DecodeSlotToken(tok)
            end
            slotIdx = slotIdx + 1
        end
        return {
            id = radialID,
            rev = rev or 0,
            name = (headerName and headerName ~= "") and headerName or (fallbackName or ("Radial " .. radialID)),
            slots = slots,
            isCompact = true,
        }
    end

    -- Format 2: Hand-written multiline "# Spell Name" / "# empty" comments (starting at slot 1 = Top)
    if #manualComments > 0 then
        local slots = {}
        for i = 1, math.min(#manualComments, OUTER_SLOTS) do
            slots[i] = DecodeSlotToken(manualComments[i])
        end
        return {
            id = radialID,
            rev = rev or 0,
            name = (headerName and headerName ~= "") and headerName or (fallbackName or ("Radial " .. radialID)),
            slots = slots,
            isManual = true,
        }
    end

    return nil
end

local function RadialDataMatchesParsed(radial, parsed)
    if not radial or not parsed then return false end
    if SanitizeMacroHeaderName(radial.name or "") ~= SanitizeMacroHeaderName(parsed.name or "") then
        return false
    end
    for idx = 0, OUTER_SLOTS do
        local a = EncodeSlotToken(radial.slots and radial.slots[idx] or nil)
        local b = EncodeSlotToken(parsed.slots and parsed.slots[idx] or nil)
        if a ~= b then
            return false
        end
    end
    return true
end

function ns.SyncRadialsFromMacros(silent)
    if not (GetNumMacros and GetMacroInfo) then
        return 0, 0, 0
    end

    local numGlobal, numChar = GetNumMacros()
    numGlobal = numGlobal or 0
    numChar = numChar or 0

    -- Scan character-specific macros (121..138) so alts on the same account never collide.
    -- Also keep track of general macros (1..120) ONLY for radial IDs already owned locally
    -- (in case a character overflowed the 18 per-char macro limit).
    local list = ns.GetRadialsList()
    local localByID = {}
    for _, r in ipairs(list) do
        localByID[r.id] = r
    end

    local foundByID = {}
    local function ScanMacroIndex(idx, isCharSlot)
        local mName, _, mBody = GetMacroInfo(idx)
        if type(mBody) ~= "string" then return end
        local trigID = tonumber(mBody:match("SCARadialTrigger(%d+)"))
        local nameID = (type(mName) == "string") and tonumber(mName:match("^SCARad(%d+)$")) or nil
        local id = trigID or nameID
        if not id or id < 1 or id > MAX_RADIALS then return end
        if foundByID[id] then return end
        -- Only pull from general macros if this character already owns that radial ID locally
        if not isCharSlot and not localByID[id] then return end

        local parsed = ns.ParseRadialMacroBody(mBody, id, mName)
        foundByID[id] = {
            idx = idx,
            name = mName,
            parsed = parsed,
            hasMacro = true,
        }
    end

    for idx = 121, 120 + numChar do
        ScanMacroIndex(idx, true)
    end
    for idx = 1, numGlobal do
        ScanMacroIndex(idx, false)
    end

    local imported, updated, deleted = 0, 0, 0
    local deletedNames = {}

    -- 1. Import newly created radials & pull newer edits from macros
    for id = 1, MAX_RADIALS do
        local info = foundByID[id]
        local parsed = info and info.parsed or nil
        if parsed then
            local existing = localByID[id]
            if not existing then
                local newRadial = {
                    id = id,
                    name = parsed.name,
                    binding = nil,
                    macroName = "SCARad" .. tostring(id),
                    slots = parsed.slots,
                    updatedAt = (parsed.rev and parsed.rev > 0) and parsed.rev or NowEpoch(),
                    syncedToMacro = true,
                }
                table.insert(list, newRadial)
                localByID[id] = newRadial
                imported = imported + 1
            else
                local localRev = tonumber(existing.updatedAt) or 0
                local macroRev = tonumber(parsed.rev) or 0
                local shouldPull = false
                if parsed.isManual then
                    shouldPull = not RadialDataMatchesParsed(existing, parsed)
                elseif macroRev > localRev then
                    shouldPull = true
                elseif macroRev == localRev and not existing.syncedToMacro and not RadialDataMatchesParsed(existing, parsed) then
                    shouldPull = true
                end

                if shouldPull then
                    existing.name = parsed.name
                    existing.slots = parsed.slots
                    existing.macroName = "SCARad" .. tostring(id)
                    existing.updatedAt = (macroRev > 0) and macroRev or NowEpoch()
                    existing.syncedToMacro = true
                    updated = updated + 1
                elseif macroRev == localRev and RadialDataMatchesParsed(existing, parsed) then
                    existing.syncedToMacro = true
                end
            end
        end
    end

    -- 2. Sync deletions: if a radial was previously synced to a macro (syncedToMacro == true)
    --    and its SCARad<id> macro no longer exists on this character, remove it locally too.
    --    Guard: require synchronizeMacros ~= "0" and macros actually loaded (at least 1 macro total,
    --    or this character already had macro sync active on a previous login after entering world).
    local syncCVar = SafeGetCVar and SafeGetCVar("synchronizeMacros") or nil
    local macrosLoaded = (numGlobal + numChar) > 0
    if syncCVar ~= "0" and macrosLoaded then
        for i = #list, 1, -1 do
            local r = list[i]
            if r.syncedToMacro and not foundByID[r.id] then
                table.insert(deletedNames, r.name or ("Radial " .. tostring(r.id)))
                table.remove(list, i)
                deleted = deleted + 1
            end
        end
    end

    -- Keep radials sorted cleanly by ID
    if imported > 0 or deleted > 0 then
        table.sort(list, function(a, b) return (a.id or 0) < (b.id or 0) end)
    end

    if (imported > 0 or updated > 0 or deleted > 0) then
        if not silent then
            local parts = {}
            if imported > 0 then table.insert(parts, "|cff55ff55" .. imported .. " imported|r") end
            if updated > 0 then table.insert(parts, "|cffffff00" .. updated .. " updated|r") end
            if deleted > 0 then table.insert(parts, "|cffff8888" .. deleted .. " removed|r (" .. table.concat(deletedNames, ", ") .. ")") end
            ns.Print("Synced radials from macros: " .. table.concat(parts, ", ") .. ".")
        end
        if ns.RefreshRadialConfigUI then
            ns.RefreshRadialConfigUI()
        end
    end

    return imported, updated, deleted
end

------------------------------------------------------------------------
-- Macro Generation (Drag onto Normal Controller Action Bars!)
------------------------------------------------------------------------

function ns.GetRadialMacroName(radial)
    if not radial then return nil end
    return radial.macroName or ("SCARad" .. tostring(radial.id))
end

function ns.CreateOrUpdateRadialMacro(radial, pickupToCursor)
    if not radial then return false end
    if InCombatLockdown() then
        if pickupToCursor then
            ns.Print("Cannot create or pick up macros while in combat.")
        end
        return false
    end

    local macroName = ns.GetRadialMacroName(radial)
    radial.macroName = macroName

    local primary = ns.GetRadialPrimaryEntry(radial)
    local resolved = primary and ns.RadialResolveEntry(primary) or nil
    local tooltipTarget = (resolved and resolved.name and resolved.name ~= "") and (" " .. resolved.name) or ""
    local iconArg = (resolved and resolved.icon) or "INV_MISC_QUESTIONMARK"

    -- Clicking the secure trigger with button="macro" works cleanly as fallback AND
    -- our action-bar scanner recognizes "SCARadialTrigger<id>" to attach the yellow triangle
    -- and auto-upgrade the slot's controller combo to Hold -> Aim Right Stick -> Release!
    -- Comment lines (#SCA1 & #S) store the radial definition right inside the server-synced macro.
    local body = BuildRadialMacroBody(radial, tooltipTarget)

    local existingIdx = FindRadialMacroIndex(radial.id, macroName)
    if existingIdx and existingIdx > 0 then
        local curName, curIcon, curBody = GetMacroInfo(existingIdx)
        if curName ~= macroName or curBody ~= body or (type(iconArg) == "number" and curIcon ~= iconArg) then
            isWritingRadialMacro = true
            EditMacro(existingIdx, macroName, iconArg, body)
            isWritingRadialMacro = false
            ignoreMacroEventsUntil = ((GetTime and GetTime()) or 0) + 0.3
        end
        radial.syncedToMacro = true
    else
        local numGlobal, numChar = GetNumMacros()
        local perChar = true
        if (numChar or 0) >= 18 then
            if (numGlobal or 0) < 120 then
                perChar = false
            else
                ns.Print("Your macro slots are full! Delete an unused macro first.")
                return false
            end
        end
        isWritingRadialMacro = true
        local ok, idxOrErr = pcall(CreateMacro, macroName, iconArg, body, perChar)
        isWritingRadialMacro = false
        ignoreMacroEventsUntil = ((GetTime and GetTime()) or 0) + 0.3
        if not ok or not idxOrErr then
            ns.Print("Failed to create macro '" .. macroName .. "': " .. tostring(idxOrErr))
            return false
        end
        radial.syncedToMacro = true
    end

    if pickupToCursor and PickupMacro then
        PickupMacro(macroName)
        ns.Print("Picked up macro |cffffff00" .. macroName .. "|r — drop it onto any slot on your controller action bar!")
    end

    -- Refresh bar scan shortly after macro update
    if C_Timer and C_Timer.After then
        C_Timer.After(0.1, function()
            if ns.ScanActionBarRadials then
                ns.ScanActionBarRadials()
            end
        end)
    end
    return true
end

------------------------------------------------------------------------
-- Live Radial Wheel Visual Frame & Combat-Safe Secure Controller Engine
------------------------------------------------------------------------

local wheelFrame
local stickCapture
local afterCapture
local aimWatch
local aimButton
local closeButton
local triggerButtons = {}
local directBindOwner
local slotBindOwner
local pendingCombatSync = false

local activeRadialID = nil
local activeSelectedSlot = 0
local capturingStick = false

local AIM_CAPTURE_ON_SQ  = 0.16 * 0.16
local AIM_CAPTURE_OFF_SQ = 0.10 * 0.10
local AFTER_RELEASE_SQ   = 0.15 * 0.15
local AFTER_RELEASE_MAX  = 0.45

local function SafeSetCVarAnytime(name, value)
    if C_CVar and C_CVar.SetCVar then
        local ok, res = pcall(C_CVar.SetCVar, name, tostring(value))
        return ok and res ~= false
    elseif SetCVar then
        local ok, res = pcall(SetCVar, name, tostring(value))
        return ok and res ~= false
    end
    return false
end

local AXIS_CVAR = "GamePadStickAxisButtons"

-- Only enable GamePadStickAxisButtons while OUR wheel is actively open!
-- Leaving it on globally sends virtual PADRSTICK* key presses that immediately close WoW's built-in radial menus.
local function EnableAxisButtonsForWheel()
    local cur = SafeGetCVar(AXIS_CVAR)
    if cur ~= "1" then
        if ns.db and ns.db.radials and ns.db.radials.axisSaved == nil then
            ns.db.radials.axisSaved = cur or "0"
        end
        SafeSetCVarAnytime(AXIS_CVAR, "1")
    end
end

local function RestoreAxisButtonsAfterWheel()
    if wheelFrame and wheelFrame:IsShown() then
        return
    end
    if ns.db and ns.db.radials and ns.db.radials.axisSaved ~= nil then
        if SafeSetCVarAnytime(AXIS_CVAR, ns.db.radials.axisSaved) then
            ns.db.radials.axisSaved = nil
        end
    end
end

local function GetStickConfigIndex(name)
    if C_GamePad and C_GamePad.StickConfigNameToIndex then
        local ok, idx = pcall(C_GamePad.StickConfigNameToIndex, name)
        if ok and type(idx) == "number" and idx >= 0 then
            return idx + 1
        end
    end
    return nil
end

local function SetStickCaptureEnabled(on)
    local want = not not on
    if want == capturingStick then return end
    capturingStick = want
    if stickCapture and stickCapture.EnableGamePadStick then
        pcall(stickCapture.EnableGamePadStick, stickCapture, want)
    end
end

local function IsAimStickPushed(threshSq)
    local cfg = ns.db and ns.db.radials
    local wantStick = (cfg and cfg.stick) or "RIGHT"
    local sx, sy, slen = PollStickFromMappedState(wantStick)
    if not sx or not sy then return false end
    local lenSq = (sx * sx) + (sy * sy)
    return lenSq > (threshSq or AFTER_RELEASE_SQ)
end

-- Unit direction vectors for slots 1..8 (clockwise from Top = 0 deg)
local SLOT_UNIT_DX = {}
local SLOT_UNIT_DY = {}
for i = 1, OUTER_SLOTS do
    local rad = math.rad(ns.RADIAL_SLOT_ANGLES[i])
    SLOT_UNIT_DX[i] = math.sin(rad)
    SLOT_UNIT_DY[i] = math.cos(rad)
end

-- Mirror the RestrictedEnvironment dot-product pick on the UI side so visual highlight matches 1:1
local function PickSlotFromVector(radial, x, y, lenSq, neededSq)
    if not radial or not radial.slots or lenSq < neededSq then
        return nil
    end
    local len = math.sqrt(lenSq)
    local minDot = len * 0.5 -- within 60 deg of a populated slot
    local best, bestDot = nil, 0
    for i = 1, OUTER_SLOTS do
        if radial.slots[i] then
            local dot = (x * SLOT_UNIT_DX[i]) + (y * SLOT_UNIT_DY[i])
            if dot >= minDot and dot > bestDot then
                best, bestDot = i, dot
            end
        end
    end
    return best or 0
end

local function CreateWheelSlotWidget(parent, slotIndex, size)
    local slot = CreateFrame("Frame", nil, parent)
    slot:SetSize(size + 6, size + 6)
    slot.slotIndex = slotIndex
    slot.baseSize = size + 6

    -- Outer glow ring (visible when selected/aimed)
    local glow = CreateCircleDisc(slot, size + 12, 1.0, 0.85, 0.20, 0.0, "BACKGROUND", -2)
    slot.glow = glow

    -- Circular metallic ring border (muted bronze normally, bright gold when highlighted)
    local border = CreateCircleDisc(slot, size + 4, 0.42, 0.38, 0.30, 0.95, "BACKGROUND", 0)
    slot.border = border

    -- Dark inner socket (visible when slot is empty)
    local socket = CreateCircleDisc(slot, size, 0.11, 0.11, 0.13, 0.88, "BORDER", 0)
    slot.socket = socket

    -- Circular masked spell icon
    local icon = slot:CreateTexture(nil, "ARTWORK", nil, 0)
    icon:SetSize(size, size)
    icon:SetPoint("CENTER", slot, "CENTER", 0, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ApplyCircleMask(slot, icon)
    icon:Hide()
    slot.icon = icon

    -- Cooldown swipe overlay
    local cd = CreateFrame("Cooldown", nil, slot, "CooldownFrameTemplate")
    cd:SetSize(size - 2, size - 2)
    cd:SetPoint("CENTER", slot, "CENTER", 0, 0)
    if cd.SetSwipeTexture then
        pcall(cd.SetSwipeTexture, cd, CIRCLE_MASK)
    end
    if cd.SetDrawEdge then
        cd:SetDrawEdge(false)
    end
    slot.cooldown = cd

    -- Stack count text (for items/consumables)
    local countText = slot:CreateFontString(nil, "OVERLAY")
    countText:SetFont(FONT_FACE, 12, "OUTLINE")
    countText:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -3, 3)
    countText:SetTextColor(1, 1, 1, 1)
    countText:Hide()
    slot.countText = countText

    return slot
end

local function SetWheelSelection(newSlot, isArmed)
    if not wheelFrame then return end
    newSlot = tonumber(newSlot) or 0
    if newSlot < 0 or newSlot > OUTER_SLOTS then
        newSlot = 0
    end
    local armed = isArmed ~= false

    activeSelectedSlot = newSlot
    local radial = ns.GetRadialByID(activeRadialID)

    -- Update outer slot visuals:
    --   Armed (sca-sticky locked) = bright gold glow + scale up (100% guaranteed to cast on release!)
    --   Preview (stick tilted but not yet past WoW's axis-button threshold) = subtle cyan border
    for i = 1, OUTER_SLOTS do
        local sw = wheelFrame.slots[i]
        local hasEntry = radial and radial.slots and radial.slots[i] ~= nil
        local isSelected = (newSlot == i)

        if isSelected and armed then
            sw:SetScale(1.16)
            sw.border:SetColorTexture(1.0, 0.85, 0.25, 1.0)
            sw.glow:SetColorTexture(1.0, 0.82, 0.15, hasEntry and 0.45 or 0.18)
        elseif isSelected and not armed then
            sw:SetScale(1.05)
            sw.border:SetColorTexture(0.35, 0.85, 1.0, 0.90)
            sw.glow:SetColorTexture(0.25, 0.80, 1.0, 0.16)
        else
            sw:SetScale(1.0)
            if hasEntry then
                sw.border:SetColorTexture(0.56, 0.48, 0.34, 0.95)
            else
                sw.border:SetColorTexture(0.28, 0.28, 0.32, 0.80)
            end
            sw.glow:SetColorTexture(1.0, 0.82, 0.15, 0.0)
        end
    end

    -- Update center slot visual & live preview
    local centerWidget = wheelFrame.slots[0]
    local centerEntry = radial and radial.slots and radial.slots[0] or nil
    local aimedEntry = (newSlot > 0 and radial and radial.slots) and radial.slots[newSlot] or centerEntry

    if newSlot == 0 then
        centerWidget:SetScale(centerEntry and 1.12 or 1.0)
        if centerEntry then
            centerWidget.border:SetColorTexture(1.0, 0.85, 0.25, 1.0)
            centerWidget.glow:SetColorTexture(1.0, 0.82, 0.15, 0.35)
        else
            centerWidget.border:SetColorTexture(0.42, 0.38, 0.30, 0.85)
            centerWidget.glow:SetColorTexture(1.0, 0.82, 0.15, 0.0)
        end
    else
        centerWidget:SetScale(1.0)
        centerWidget.border:SetColorTexture(armed and 0.95 or 0.45, armed and 0.80 or 0.72, armed and 0.30 or 0.82, 0.95)
        centerWidget.glow:SetColorTexture(1.0, 0.82, 0.15, 0.0)
    end

    -- Preview aimed spell in center circle
    if aimedEntry then
        local resolved = ns.RadialResolveEntry(aimedEntry)
        centerWidget.icon:SetTexture(resolved and resolved.icon or DEFAULT_ICON)
        centerWidget.icon:SetAlpha(newSlot > 0 and (armed and 0.96 or 0.55) or 1.0)
        centerWidget.icon:Show()
    else
        centerWidget.icon:Hide()
    end

    -- Directional golden pointer dot between center and selected outer slot
    if newSlot > 0 and wheelFrame.pointer then
        wheelFrame.pointer:ClearAllPoints()
        wheelFrame.pointer:SetPoint("CENTER", wheelFrame, "CENTER", SLOT_UNIT_DX[newSlot] * 40, SLOT_UNIT_DY[newSlot] * 40)
        if armed then
            wheelFrame.pointer:SetColorTexture(1.0, 0.86, 0.25, 0.98)
        else
            wheelFrame.pointer:SetColorTexture(0.35, 0.88, 1.0, 0.65)
        end
        wheelFrame.pointer:Show()
    elseif wheelFrame.pointer then
        wheelFrame.pointer:Hide()
    end

    -- Update spell name label below wheel
    if aimedEntry then
        local resolved = ns.RadialResolveEntry(aimedEntry)
        local displayName = (resolved and resolved.name and resolved.name ~= "") and resolved.name or aimedEntry.name or ""
        wheelFrame.labelText:SetText(displayName)
        if armed or newSlot == 0 then
            wheelFrame.labelText:SetTextColor(1.0, 0.90, 0.45, 1.0)
        else
            wheelFrame.labelText:SetTextColor(0.65, 0.88, 1.0, 0.95)
        end
    else
        if newSlot > 0 then
            wheelFrame.labelText:SetText("Empty (" .. (ns.RADIAL_SLOT_LABELS[newSlot] or "") .. ")")
            wheelFrame.labelText:SetTextColor(0.60, 0.60, 0.65, 1.0)
        else
            wheelFrame.labelText:SetText(radial and radial.name or "Cancel")
            wheelFrame.labelText:SetTextColor(0.80, 0.80, 0.84, 1.0)
        end
    end

    if wheelFrame.hintText then
        if newSlot > 0 and armed then
            wheelFrame.hintText:SetText("|cff55ff55Release Stick to Cast|r  |  B: Cancel")
        elseif newSlot > 0 and not armed then
            wheelFrame.hintText:SetText("|cff55ccffPush Stick Further to Lock|r  |  B: Cancel")
        else
            local cfg = ns.db and ns.db.radials
            local stickName = (cfg and cfg.stick == "LEFT") and "Left Stick" or "Right Stick"
            wheelFrame.hintText:SetText("Push " .. stickName .. " to Edge & Release")
            wheelFrame.hintText:SetTextColor(0.75, 0.78, 0.85, 0.88)
        end
    end
end

local function PopulateWheelSlots(radial)
    if not wheelFrame or not radial then return end

    for idx = 0, OUTER_SLOTS do
        local sw = wheelFrame.slots[idx]
        local entry = radial.slots and radial.slots[idx] or nil
        if entry then
            local info = ns.RadialResolveEntry(entry)
            sw.icon:SetTexture(info and info.icon or DEFAULT_ICON)
            sw.icon:Show()

            if info and info.noMana then
                sw.icon:SetVertexColor(0.35, 0.50, 1.0, 1.0)
                sw.icon:SetDesaturated(false)
            elseif info and not info.usable then
                sw.icon:SetVertexColor(0.55, 0.55, 0.55, 1.0)
                sw.icon:SetDesaturated(true)
            else
                sw.icon:SetVertexColor(1.0, 1.0, 1.0, 1.0)
                sw.icon:SetDesaturated(false)
            end

            if info and info.start and info.duration and not IsSecret(info.start) and not IsSecret(info.duration)
                and info.start > 0 and info.duration > 1.5 then
                sw.cooldown:SetCooldown(info.start, info.duration)
            else
                sw.cooldown:Clear()
            end

            if info and info.count and info.count > 1 then
                sw.countText:SetText(tostring(info.count))
                sw.countText:Show()
            else
                sw.countText:Hide()
            end
        else
            sw.icon:Hide()
            sw.cooldown:Clear()
            sw.countText:Hide()
        end
    end
end

local function ApplyWheelLayout()
    if not wheelFrame or InCombatLockdown() then return end
    local cfg = ns.db and ns.db.radials or {}
    local scale = tonumber(cfg.scale) or 1.0
    if scale < 0.6 then scale = 0.6 elseif scale > 1.6 then scale = 1.6 end
    wheelFrame:SetScale(scale)
    wheelFrame:ClearAllPoints()
    wheelFrame:SetPoint("CENTER", UIParent, "CENTER", (cfg.centerX or 0) / scale, (cfg.centerY or 0) / scale)
end

-- Secure snippet: read live 360-degree analog stick directly inside RestrictedEnvironment (works in combat!).
-- Returns:
--   1..8 -> nearest populated slot within 60 degrees
--   0    -> stick pushed past `neededSq` into empty space
--   nil  -> stick below `neededSq` (neutral / releasing)
local PICK_BODY_SNIPPET = [=[
    local neededSq = ...
    local state = GetGamePadState()
    local sticks = state and state.sticks
    if not sticks then
        return nil
    end

    local x, y, lenSq = 0, 0, 0
    for _, attr in ipairs(newtable("sca-stick", "sca-stick-alt")) do
        local idx = self:GetAttribute(attr)
        local st = idx and sticks[idx]
        if st and st.x and st.y then
            local sq = (st.x * st.x) + (st.y * st.y)
            if sq > lenSq then
                x, y, lenSq = st.x, st.y, sq
            end
        end
    end

    if lenSq < neededSq then
        return nil
    end

    local rid = self:GetAttribute("sca-active-id") or 0
    local rPrefix = "r" .. rid
    local minDotSq = lenSq * 0.25 -- within 60 deg of a populated slot (dot > 0 and dot >= 0.5 * len)
    local best, bestDot = nil, 0

    for i = 1, 8 do
        if self:GetAttribute(rPrefix .. "-has-" .. i) then
            local dx = self:GetAttribute("dir-dx-" .. i) or 0
            local dy = self:GetAttribute("dir-dy-" .. i) or 0
            local dot = (x * dx) + (y * dy)
            if dot > 0 and (dot * dot) >= minDotSq and dot > bestDot then
                best, bestDot = i, dot
            end
        end
    end

    return best or 0
]=]

local RING_ONSHOW_SNIPPET = [=[
    self:SetAttribute("ax-U", false)
    self:SetAttribute("ax-D", false)
    self:SetAttribute("ax-L", false)
    self:SetAttribute("ax-R", false)
    local stickPrefix = self:GetAttribute("sca-stick-prefix") or "PADRSTICK"
    for _, mod in ipairs(newtable("", "SHIFT-", "CTRL-", "ALT-", "CTRL-SHIFT-", "ALT-SHIFT-", "CTRL-ALT-", "CTRL-ALT-SHIFT-")) do
        self:SetBindingClick(true, mod .. stickPrefix .. "UP", "SCARadialAim", "U")
        self:SetBindingClick(true, mod .. stickPrefix .. "DOWN", "SCARadialAim", "D")
        self:SetBindingClick(true, mod .. stickPrefix .. "LEFT", "SCARadialAim", "L")
        self:SetBindingClick(true, mod .. stickPrefix .. "RIGHT", "SCARadialAim", "R")
        self:SetBindingClick(true, mod .. "PAD2", "SCARadialClose", "LeftButton")
        self:SetBindingClick(true, mod .. "ESCAPE", "SCARadialClose", "LeftButton")
        -- Keep Left Stick walking smoothly while stickCapture blocks Right Stick camera rotation
        if stickPrefix == "PADRSTICK" then
            self:SetBinding(true, mod .. "PADLSTICKUP", "MOVEFORWARD")
            self:SetBinding(true, mod .. "PADLSTICKDOWN", "MOVEBACKWARD")
            self:SetBinding(true, mod .. "PADLSTICKLEFT", "STRAFELEFT")
            self:SetBinding(true, mod .. "PADLSTICKRIGHT", "STRAFERIGHT")
        end
    end
]=]

local RING_ONHIDE_SNIPPET = [=[
    self:ClearBindings()
    self:SetAttribute("sca-sticky", nil)
    self:SetAttribute("ax-U", false)
    self:SetAttribute("ax-D", false)
    self:SetAttribute("ax-L", false)
    self:SetAttribute("ax-R", false)
]=]

-- Dedicated secure Aim button: useOnKeyDown = false guarantees release-to-cast ALWAYS fires on KeyUp
-- regardless of ActionButtonUseKeyDown, both in combat and out of combat!
local AIM_ONCLICK_SNIPPET = [=[
    self:SetAttribute("type", nil)
    self:SetAttribute("macrotext", nil)
    self:SetAttribute("macro", nil)

    local ring = self:GetFrameRef("ring")
    if not ring or not ring:IsShown() then
        return false
    end

    local axisAttr = "ax-" .. button
    local prevCount = (ring:GetAttribute("ax-U") and 1 or 0)
        + (ring:GetAttribute("ax-D") and 1 or 0)
        + (ring:GetAttribute("ax-L") and 1 or 0)
        + (ring:GetAttribute("ax-R") and 1 or 0)

    if down then
        ring:SetAttribute(axisAttr, true)
        -- Read exact 360-degree analog vector on every axis press to lock sca-sticky
        local pick = ring:RunAttribute("sca-pick-body", 0.06)
        if pick and pick >= 1 then
            ring:SetAttribute("sca-sticky", pick)
        elseif pick == 0 then
            ring:SetAttribute("sca-sticky", nil)
        end
        return false
    end

    -- Axis released (down == false):
    ring:SetAttribute(axisAttr, false)
    local anyHeld = ring:GetAttribute("ax-U") or ring:GetAttribute("ax-D")
        or ring:GetAttribute("ax-L") or ring:GetAttribute("ax-R")

    if anyHeld then
        -- A second axis is still held: only keep the wheel open if thumb is firmly pressed against
        -- the outer plastic rim (lenSq >= 0.75 -> len >= 0.87, deliberate rim-gliding between slots).
        -- Otherwise the user is releasing a diagonal (one axis crossed 0.50 a few ms early):
        -- keep sca-sticky frozen at the diagonal slot and cast immediately!
        local rimPick = ring:RunAttribute("sca-pick-body", 0.75)
        if rimPick ~= nil then
            if rimPick >= 1 then
                ring:SetAttribute("sca-sticky", rimPick)
            else
                ring:SetAttribute("sca-sticky", nil)
            end
            return false
        end
    end

    -- Finalize slot to cast:
    --   - For a diagonal release (prevCount >= 2), trust sca-sticky locked while both axes were held.
    --   - For a single-axis release (prevCount <= 1), check live 360-degree angle first so soft
    --     diagonals (e.g. 35 deg where only one axis crossed 0.50) still cast the diagonal slot!
    local chosen = ring:GetAttribute("sca-sticky")
    if prevCount <= 1 then
        local liveRelease = ring:RunAttribute("sca-pick-body", 0.09)
        if liveRelease and liveRelease >= 1 then
            chosen = liveRelease
        elseif liveRelease == 0 then
            chosen = nil
        end
    end

    if chosen and chosen >= 1 then
        local rid = ring:GetAttribute("sca-active-id") or 0
        local p = "r" .. rid
        local actionType = ring:GetAttribute(p .. "-type-" .. chosen)
        local mt = ring:GetAttribute(p .. "-macrotext-" .. chosen)
        local mn = ring:GetAttribute(p .. "-macro-" .. chosen)
        ring:Hide()
        if actionType then
            if mt then self:SetAttribute("macrotext", mt) end
            if mn then self:SetAttribute("macro", mn) end
            self:SetAttribute("type", actionType)
            return
        end
    end

    return false
]=]

-- Trigger button for each custom radial (/click SCARadialTrigger<id> macro 1, or hold-release on keyboard bars)
local TRIGGER_ONCLICK_SNIPPET = [=[
    self:SetAttribute("type", nil)
    self:SetAttribute("macrotext", nil)
    self:SetAttribute("macro", nil)

    local ring = self:GetFrameRef("ring")
    if not ring then return false end
    local rid = self:GetAttribute("radial-id") or 0

    if button == "macro" then
        if ring:IsShown() and ring:GetAttribute("sca-active-id") == rid then
            ring:Hide()
            return false
        end
        ring:SetAttribute("sca-active-id", rid)
        ring:SetAttribute("sca-sticky", nil)
        ring:Show()
        return false
    end

    -- Hold -> Aim -> Release (keyboard / direct bar override)
    if down then
        ring:SetAttribute("sca-active-id", rid)
        ring:SetAttribute("sca-sticky", nil)
        ring:Show()
        return false
    else
        if not ring:IsShown() or ring:GetAttribute("sca-active-id") ~= rid then
            return false
        end
        local dzSq = ring:GetAttribute("sca-dz-sq") or 0.09
        local pick = ring:RunAttribute("sca-pick-body", dzSq)
        local chosen = (pick and pick >= 1 and pick) or ring:GetAttribute("sca-sticky") or 0
        ring:Hide()
        local p = "r" .. rid
        if ring:GetAttribute(p .. "-has-" .. chosen) then
            local actionType = ring:GetAttribute(p .. "-type-" .. chosen)
            local mt = ring:GetAttribute(p .. "-macrotext-" .. chosen)
            local mn = ring:GetAttribute(p .. "-macro-" .. chosen)
            if actionType then
                if mt then self:SetAttribute("macrotext", mt) end
                if mn then self:SetAttribute("macro", mn) end
                self:SetAttribute("type", actionType)
                return
            end
        end
        return false
    end
]=]

local function EnsureWheelFrame()
    if wheelFrame then return wheelFrame end

    -- Secure wheel frame so Show(), Hide(), and temporary gamepad bindings execute 100% in combat!
    wheelFrame = CreateFrame("Frame", "SCARadialWheel", UIParent, "SecureHandlerBaseTemplate")
    wheelFrame:SetSize(WHEEL_DIAMETER, WHEEL_DIAMETER)
    wheelFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    wheelFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    wheelFrame:SetFrameLevel(100)
    wheelFrame:Hide()

    for i = 1, OUTER_SLOTS do
        wheelFrame:SetAttribute("dir-dx-" .. i, SLOT_UNIT_DX[i])
        wheelFrame:SetAttribute("dir-dy-" .. i, SLOT_UNIT_DY[i])
    end
    wheelFrame:SetAttribute("sca-pick-body", PICK_BODY_SNIPPET)
    wheelFrame:SetAttribute("sca-stick", GetStickConfigIndex("Right") or 2)
    wheelFrame:SetAttribute("sca-stick-alt", GetStickConfigIndex("Camera") or 6)
    wheelFrame:SetAttribute("sca-stick-prefix", "PADRSTICK")
    wheelFrame:SetAttribute("sca-dz-sq", 0.09)

    SecureHandlerWrapScript(wheelFrame, "OnShow", wheelFrame, RING_ONSHOW_SNIPPET)
    SecureHandlerWrapScript(wheelFrame, "OnHide", wheelFrame, RING_ONHIDE_SNIPPET)

    -- Child stick capture frame: swallows Right Stick camera rotation cleanly (including in combat!)
    -- Activated only once the aim stick moves past deadzone so an already-walking Left Stick is uninterrupted.
    stickCapture = CreateFrame("Frame", nil, wheelFrame)
    stickCapture:SetAllPoints(wheelFrame)
    if stickCapture.EnableGamePadStick then
        stickCapture:SetScript("OnGamePadStick", function() end)
        stickCapture:EnableGamePadStick(false)
    end

    -- Brief post-close stick capture so the camera never jerks while the Right Stick finishes springing back
    afterCapture = CreateFrame("Frame", nil, UIParent)
    afterCapture:SetAllPoints(UIParent)
    afterCapture:SetFrameStrata("DIALOG")
    afterCapture:Hide()
    if afterCapture.EnableGamePadStick then
        afterCapture:SetScript("OnGamePadStick", function() end)
        afterCapture:EnableGamePadStick(true)
    end
    afterCapture:SetScript("OnUpdate", function(self, elapsed)
        self.held = (self.held or 0) + (elapsed or 0)
        if self.held >= AFTER_RELEASE_MAX or not IsAimStickPushed(AFTER_RELEASE_SQ) then
            self:Hide()
        end
    end)

    -- Concentric layered circles matching WoW Forever's double-gold-ring dark radial wheel
    CreateCircleDisc(wheelFrame, WHEEL_DIAMETER,      0.66, 0.56, 0.28, 0.96, "BACKGROUND", -5)
    CreateCircleDisc(wheelFrame, WHEEL_DIAMETER - 3,  0.07, 0.07, 0.08, 0.98, "BACKGROUND", -4)
    CreateCircleDisc(wheelFrame, WHEEL_DIAMETER - 6,  0.76, 0.65, 0.34, 0.96, "BACKGROUND", -3)
    CreateCircleDisc(wheelFrame, WHEEL_DIAMETER - 9,  0.07, 0.07, 0.09, 0.91, "BACKGROUND", -2)

    local pointer = CreateCircleDisc(wheelFrame, 10, 1.0, 0.86, 0.25, 0.95, "ARTWORK", 4)
    pointer:Hide()
    wheelFrame.pointer = pointer

    local livePip = CreateCircleDisc(wheelFrame, 7, 0.25, 0.95, 1.0, 0.95, "ARTWORK", 5)
    livePip:Hide()
    wheelFrame.livePip = livePip

    wheelFrame.slots = {}

    local centerSlot = CreateWheelSlotWidget(wheelFrame, 0, CENTER_SLOT_SIZE)
    centerSlot:SetPoint("CENTER", wheelFrame, "CENTER", 0, 0)
    wheelFrame.slots[0] = centerSlot

    for i = 1, OUTER_SLOTS do
        local sw = CreateWheelSlotWidget(wheelFrame, i, OUTER_SLOT_SIZE)
        sw:SetPoint("CENTER", wheelFrame, "CENTER", SLOT_UNIT_DX[i] * SLOT_RING_RADIUS, SLOT_UNIT_DY[i] * SLOT_RING_RADIUS)
        wheelFrame.slots[i] = sw
    end

    -- Spell name pill below the wheel
    local labelBg = CreateFrame("Frame", nil, wheelFrame)
    labelBg:SetSize(220, 38)
    labelBg:SetPoint("TOP", wheelFrame, "BOTTOM", 0, -8)

    local bgTex = labelBg:CreateTexture(nil, "BACKGROUND")
    bgTex:SetAllPoints()
    bgTex:SetColorTexture(0.05, 0.05, 0.07, 0.82)

    local borderTex = labelBg:CreateTexture(nil, "BORDER")
    borderTex:SetPoint("TOPLEFT", -1, 1)
    borderTex:SetPoint("BOTTOMRIGHT", 1, -1)
    borderTex:SetColorTexture(0.58, 0.49, 0.26, 0.85)
    borderTex:SetDrawLayer("BACKGROUND", -1)

    local labelText = labelBg:CreateFontString(nil, "OVERLAY")
    labelText:SetFont(FONT_FACE, 13, "OUTLINE")
    labelText:SetPoint("TOP", labelBg, "TOP", 0, -4)
    labelText:SetWidth(210)
    labelText:SetJustifyH("CENTER")
    wheelFrame.labelText = labelText

    local hintText = labelBg:CreateFontString(nil, "OVERLAY")
    hintText:SetFont(FONT_FACE, 10, "OUTLINE")
    hintText:SetPoint("BOTTOM", labelBg, "BOTTOM", 0, 4)
    hintText:SetWidth(210)
    hintText:SetJustifyH("CENTER")
    wheelFrame.hintText = hintText

    -- Live stick watcher & honest visual highlight updater (runs while wheelFrame is shown, combat-safe!)
    local activeWasArmed = false
    aimWatch = CreateFrame("Frame", nil, wheelFrame)
    aimWatch:SetScript("OnUpdate", function()
        local rid = wheelFrame:GetAttribute("sca-active-id")
        if not rid then return end
        if activeRadialID ~= rid then
            activeRadialID = rid
            local r = ns.GetRadialByID(rid)
            if r then PopulateWheelSlots(r) end
        end

        local cfg = ns.db and ns.db.radials
        local wantStick = (cfg and cfg.stick) or "RIGHT"
        local dz = (cfg and cfg.deadzone) or 0.30
        local dzSq = dz * dz
        local radial = ns.GetRadialByID(activeRadialID)

        -- Keep stickCapture engaged for the entire time the wheel is open so camera NEVER spins!
        SetStickCaptureEnabled(true)

        local sx, sy, slen = PollStickFromMappedState(wantStick)
        local lenSq = (sx and sy) and ((sx * sx) + (sy * sy)) or 0

        -- Update live 360-degree cyan direction pip
        if wheelFrame.livePip then
            if sx and sy and slen and slen >= 0.16 then
                local deg = math.deg(math.atan2(sx, sy))
                local rad = math.rad(deg)
                local dist = math.min(44, 16 + slen * 28)
                wheelFrame.livePip:ClearAllPoints()
                wheelFrame.livePip:SetPoint("CENTER", wheelFrame, "CENTER", math.sin(rad) * dist, math.cos(rad) * dist)
                wheelFrame.livePip:Show()
            else
                wheelFrame.livePip:Hide()
            end
        end

        local livePick = (sx and sy) and PickSlotFromVector(radial, sx, sy, lenSq, dzSq) or nil
        local anyAxis = wheelFrame:GetAttribute("ax-U") or wheelFrame:GetAttribute("ax-D")
            or wheelFrame:GetAttribute("ax-L") or wheelFrame:GetAttribute("ax-R")
        local sticky = wheelFrame:GetAttribute("sca-sticky")

        -- Out of combat: while at least one stick axis is armed, keep sca-sticky synced with 360-deg angle
        if not InCombatLockdown() and anyAxis and livePick ~= nil and lenSq >= 0.25 then
            if livePick >= 1 then
                wheelFrame:SetAttribute("sca-sticky", livePick)
                sticky = livePick
            elseif livePick == 0 then
                wheelFrame:SetAttribute("sca-sticky", nil)
                sticky = nil
            end
        end

        -- Honest visual state:
        --   ARMED (bright gold) = stick axis is engaged AND slot is locked (releasing WILL cast!)
        --   PREVIEW (soft cyan) = stick is pointing toward slot, push slightly further to arm
        local displaySlot = 0
        local displayArmed = false
        if anyAxis and sticky and sticky >= 1 then
            displaySlot = (livePick and livePick >= 1) and livePick or sticky
            displayArmed = true
        elseif sticky and sticky >= 1 then
            displaySlot = sticky
            displayArmed = true
        elseif livePick and livePick >= 1 then
            displaySlot = livePick
            displayArmed = false
        end

        if displaySlot ~= activeSelectedSlot or displayArmed ~= activeWasArmed then
            activeWasArmed = displayArmed
            SetWheelSelection(displaySlot, displayArmed)
        end
    end)
    aimWatch:SetScript("OnHide", function()
        activeWasArmed = false
        SetStickCaptureEnabled(false)
    end)

    wheelFrame:HookScript("OnShow", function(self)
        afterCapture:Hide()
        self:SetAlpha(1)
        EnableAxisButtonsForWheel()
        local native = _G.GamepadRadial
        if native and native.IsShown and native:IsShown() and not InCombatLockdown() then
            pcall(native.Hide, native)
        end
        activeWasArmed = false
        activeRadialID = self:GetAttribute("sca-active-id")
        local radial = ns.GetRadialByID(activeRadialID)
        if radial then
            PopulateWheelSlots(radial)
        end
        SetWheelSelection(self:GetAttribute("sca-sticky") or 0, false)
        -- Lock camera immediately from frame 0 while wheel is open (PADLSTICK bindings keep Left Stick walking!)
        SetStickCaptureEnabled(true)
        if ns.radialTrace then
            ns.AppendRadialLog(string.format("OPEN radial=%s combat=%s", tostring(activeRadialID), tostring(InCombatLockdown())))
        end
    end)

    wheelFrame:HookScript("OnHide", function()
        SetStickCaptureEnabled(false)
        RestoreAxisButtonsAfterWheel()
        if IsAimStickPushed(AFTER_RELEASE_SQ) then
            afterCapture.held = 0
            afterCapture:Show()
        end
        if wheelFrame.livePip then wheelFrame.livePip:Hide() end
        if ns.radialTrace then
            ns.AppendRadialLog(string.format("CLOSE radial=%s slot=%s", tostring(activeRadialID), tostring(activeSelectedSlot)))
        end
        activeRadialID = nil
        activeSelectedSlot = 0
    end)

    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("Gamepad.ShowMainMenu", function()
            if not wheelFrame or not wheelFrame:IsShown() then return end
            if InCombatLockdown() then
                wheelFrame:SetAlpha(0)
            else
                wheelFrame:Hide()
            end
        end, wheelFrame)
        EventRegistry:RegisterCallback("Gamepad.HideMainMenu", function()
            if wheelFrame then wheelFrame:SetAlpha(1) end
        end, wheelFrame)
    end

    wheelFrame:HookScript("OnAttributeChanged", function(self, name, value)
        if name == "sca-active-id" and self:IsShown() and type(value) == "number" then
            activeRadialID = value
            local radial = ns.GetRadialByID(value)
            if radial then
                PopulateWheelSlots(radial)
                SetWheelSelection(self:GetAttribute("sca-sticky") or 0)
            end
        end
    end)

    return wheelFrame
end

local function CreateSecureRingButton(name)
    local btn = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate,SecureHandlerBaseTemplate")
    btn:SetSize(1, 1)
    btn:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)
    SecureHandlerSetFrameRef(btn, "ring", wheelFrame)
    return btn
end

local function EnsureSecureSystem()
    EnsureWheelFrame()
    if aimButton then return end

    directBindOwner = CreateFrame("Frame", "SCARadialDirectBindOwner", UIParent)
    slotBindOwner = CreateFrame("Frame", "SCARadialSlotBindOwner", UIParent)

    -- Dedicated Aim / Release-to-Cast button (fires on KeyUp regardless of ActionButtonUseKeyDown!)
    aimButton = CreateSecureRingButton("SCARadialAim")
    aimButton:RegisterForClicks("AnyDown", "AnyUp")
    aimButton:SetAttribute("useOnKeyDown", false)
    SecureHandlerWrapScript(aimButton, "OnClick", aimButton, AIM_ONCLICK_SNIPPET)

    -- Dedicated Close button (B / ESC)
    closeButton = CreateSecureRingButton("SCARadialClose")
    closeButton:RegisterForClicks("AnyDown")
    SecureHandlerWrapScript(closeButton, "OnClick", closeButton, [[
        local ring = self:GetFrameRef("ring")
        if ring then ring:Hide() end
        return false
    ]])

    -- Pre-create pool of MAX_RADIALS secure trigger buttons (out of combat at login)
    for id = 1, MAX_RADIALS do
        local btn = CreateSecureRingButton("SCARadialTrigger" .. id)
        btn:RegisterForClicks("AnyDown", "AnyUp")
        btn:SetAttribute("useOnKeyDown", false)
        btn:SetAttribute("radial-id", id)
        SecureHandlerWrapScript(btn, "OnClick", btn, TRIGGER_ONCLICK_SNIPPET)
        triggerButtons[id] = btn
    end
end

-- Configure secure slot attributes for a radial directly on wheelFrame (must be out of combat)
local function ConfigureRadialAttributes(radial)
    if InCombatLockdown() or not radial or not wheelFrame then return end
    local p = "r" .. tostring(radial.id)

    for idx = 0, OUTER_SLOTS do
        local entry = radial.slots and radial.slots[idx] or nil
        wheelFrame:SetAttribute(p .. "-has-" .. idx, false)
        wheelFrame:SetAttribute(p .. "-type-" .. idx, nil)
        wheelFrame:SetAttribute(p .. "-macrotext-" .. idx, nil)
        wheelFrame:SetAttribute(p .. "-macro-" .. idx, nil)

        if entry then
            local kind = entry.kind or "spell"
            if kind == "spell" then
                local sName = (entry.name and ns.RadialGetSpellInfo(entry.name)) or ns.RadialGetSpellInfo(entry.id) or entry.name
                if sName and sName ~= "" then
                    wheelFrame:SetAttribute(p .. "-type-" .. idx, "macro")
                    wheelFrame:SetAttribute(p .. "-macrotext-" .. idx, "/cast " .. sName)
                    wheelFrame:SetAttribute(p .. "-has-" .. idx, true)
                end
            elseif kind == "item" or kind == "toy" then
                local iName = ns.RadialGetItemInfo(entry.id or entry.name) or entry.name
                local useVal = (entry.id and ("item:" .. tostring(entry.id))) or iName
                if useVal and useVal ~= "" then
                    wheelFrame:SetAttribute(p .. "-type-" .. idx, "macro")
                    wheelFrame:SetAttribute(p .. "-macrotext-" .. idx, "/use " .. useVal)
                    wheelFrame:SetAttribute(p .. "-has-" .. idx, true)
                end
            elseif kind == "macro" then
                local mName = entry.id or entry.name
                if mName and mName ~= "" then
                    wheelFrame:SetAttribute(p .. "-type-" .. idx, "macro")
                    wheelFrame:SetAttribute(p .. "-macro-" .. idx, mName)
                    wheelFrame:SetAttribute(p .. "-has-" .. idx, true)
                end
            end
        end
    end
end

------------------------------------------------------------------------
-- Action Bar Scanner: Yellow Flyout Triangles & Auto Hold-Release Upgrade
------------------------------------------------------------------------

local triangleOverlays = {}   -- [actionButton] = triangleFrame
local detectedSlotMap = {}    -- [radialID] = { { slot = N, button = btn, keys = {...} }, ... }

local STANDARD_BAR_MAPS = {
    { prefix = "ActionButton",               cmd = "ACTIONBUTTON" },
    { prefix = "MultiBarBottomLeftButton",   cmd = "MULTIACTIONBAR1BUTTON" },
    { prefix = "MultiBarBottomRightButton",  cmd = "MULTIACTIONBAR2BUTTON" },
    { prefix = "MultiBarRightButton",        cmd = "MULTIACTIONBAR3BUTTON" },
    { prefix = "MultiBarLeftButton",         cmd = "MULTIACTIONBAR4BUTTON" },
    { prefix = "MultiBar5Button",            cmd = "MULTIACTIONBAR5BUTTON" },
    { prefix = "MultiBar6Button",            cmd = "MULTIACTIONBAR6BUTTON" },
    { prefix = "MultiBar7Button",            cmd = "MULTIACTIONBAR7BUTTON" },
}

-- Parse a macro's body/name to see if it belongs to one of our custom radials
local function GetRadialIDFromActionSlot(actionSlot)
    if not actionSlot or type(actionSlot) ~= "number" or actionSlot <= 0 then
        return nil
    end
    local actionType, id = GetActionInfo(actionSlot)
    if actionType ~= "macro" or not id then
        return nil
    end
    local mName, _, mBody = GetMacroInfo(id)
    if type(mBody) == "string" then
        local trigID = mBody:match("SCARadialTrigger(%d+)")
        if trigID then
            return tonumber(trigID)
        end
    end
    if type(mName) == "string" then
        local nameID = mName:match("^SCARad(%d+)$")
        if nameID then
            return tonumber(nameID)
        end
    end
    return nil
end

local GAMEPAD_SCAN_KEYS = {
    "PAD1", "PAD2", "PAD3", "PAD4", "PAD5", "PAD6",
    "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT",
    "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER",
    "PADLSTICK", "PADRSTICK",
    "PADPADDLE1", "PADPADDLE2", "PADPADDLE3", "PADPADDLE4",
}

local MODIFIER_PREFIXES = {
    "", "SHIFT-", "CTRL-", "ALT-",
    "CTRL-SHIFT-", "ALT-SHIFT-", "ALT-CTRL-", "ALT-CTRL-SHIFT-",
}

local function AddUniqueKey(list, key)
    if not key or key == "" then return end
    for _, existing in ipairs(list) do
        if existing == key then return end
    end
    table.insert(list, key)
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return false, nil end
    return pcall(fn, ...)
end

local function SafeIsForbidden(frame)
    if not frame then return true end
    local okFn, isForbFn = pcall(function() return frame.IsForbidden end)
    if not okFn then return true end
    if type(isForbFn) == "function" then
        local ok, forb = pcall(isForbFn, frame)
        if not ok or IsSecret(forb) or forb then
            return true
        end
    end
    return false
end

local function SafeGetFrameName(frame)
    if SafeIsForbidden(frame) then return nil end
    local ok, name = pcall(function()
        return frame.GetName and frame:GetName()
    end)
    if ok and not IsSecret(name) and type(name) == "string" and name ~= "" then
        return name
    end
    return nil
end

local function SafeIsVisible(frame)
    if SafeIsForbidden(frame) then return false end
    local ok, vis = pcall(function()
        return frame.IsVisible and frame:IsVisible()
    end)
    if ok and not IsSecret(vis) and vis then
        return true
    end
    return false
end

-- Build reverse lookup tables from ALL bindings + active gamepad override bindings:
--   cmdToKeys[commandName] = { "CTRL-SHIFT-PAD4", ... }
--   btnToKeys[buttonName]  = { "CTRL-SHIFT-PAD4", ... }
local function CollectAllBindingMaps()
    local cmdToKeys = {}
    local btnToKeys = {}

    local function Record(cmd, key)
        if IsSecret(cmd) or IsSecret(key) then return end
        if type(cmd) ~= "string" or cmd == "" or type(key) ~= "string" or key == "" then
            return
        end
        if cmd:find("SCARadialTrigger", 1, true) then
            return
        end
        cmdToKeys[cmd] = cmdToKeys[cmd] or {}
        AddUniqueKey(cmdToKeys[cmd], key)

        local targetBtn = cmd:match("^CLICK%s+([^:]+):")
        if targetBtn then
            btnToKeys[targetBtn] = btnToKeys[targetBtn] or {}
            AddUniqueKey(btnToKeys[targetBtn], key)
        end
    end

    -- 1. Standard GetBinding table
    if GetNumBindings and GetBinding then
        local okNum, num = pcall(GetNumBindings)
        if okNum and type(num) == "number" then
            for i = 1, num do
                local okB, cmd, _, k1, k2 = pcall(GetBinding, i)
                if okB then
                    if k1 and k1 ~= "" then Record(cmd, k1) end
                    if k2 and k2 ~= "" then Record(cmd, k2) end
                end
            end
        end
    end

    -- 2. Reverse-scan every gamepad button x modifier combo via GetBindingAction(combo, true)
    --    This catches WoW Forever's built-in controller override bindings automatically!
    if GetBindingAction then
        for _, mod in ipairs(MODIFIER_PREFIXES) do
            for _, padKey in ipairs(GAMEPAD_SCAN_KEYS) do
                local combo = mod .. padKey
                local okA, cmd = pcall(GetBindingAction, combo, true)
                if okA and not IsSecret(cmd) and type(cmd) == "string" and cmd ~= "" then
                    Record(cmd, combo)
                end
            end
        end
    end

    return cmdToKeys, btnToKeys
end

local function GetButtonActionSlot(btn)
    if SafeIsForbidden(btn) then
        return nil
    end
    local okAct, act = pcall(function() return btn.action end)
    if okAct and not IsSecret(act) and type(act) == "number" and act >= 1 and act <= 180 then
        return act
    end
    local okAttr, a = pcall(function()
        return btn.GetAttribute and btn:GetAttribute("action")
    end)
    if okAttr and not IsSecret(a) and type(a) == "number" and a >= 1 and a <= 180 then
        return a
    end
    return nil
end

-- Discover ALL action buttons (both standard Blizzard bars AND WoW Forever's controller CheckButtons/Buttons)
local function CollectAllActionButtons()
    local buttons = {}
    local seen = {}

    local function AddButton(btn, bindingCmd)
        if not btn or seen[btn] or SafeIsForbidden(btn) then return end
        seen[btn] = true
        table.insert(buttons, { frame = btn, cmd = bindingCmd })
    end

    -- 1. Standard Blizzard action buttons
    for _, bar in ipairs(STANDARD_BAR_MAPS) do
        for i = 1, 12 do
            local btn = _G[bar.prefix .. i]
            if btn then
                AddButton(btn, bar.cmd .. i)
            end
        end
    end

    -- 2. Enumerate ALL frames (zero depth limit!) catching BOTH CheckButton and Button action widgets
    if EnumerateFrames then
        local okFirst, frame = pcall(EnumerateFrames)
        if not okFirst then frame = nil end
        local safetyCount = 0
        while frame and safetyCount < 15000 do
            safetyCount = safetyCount + 1
            if not SafeIsForbidden(frame) then
                local okType, objType = pcall(function()
                    return frame.GetObjectType and frame:GetObjectType()
                end)
                if okType and not IsSecret(objType) and (objType == "CheckButton" or objType == "Button") then
                    local bName = SafeGetFrameName(frame) or ""
                    if not bName:find("^SCARadial") then
                        local act = GetButtonActionSlot(frame)
                        if act then
                            local okCmd, cmd = pcall(function()
                                return frame.commandName or frame.bindingAction
                            end)
                            if not okCmd or IsSecret(cmd) or type(cmd) ~= "string" then
                                cmd = nil
                            end
                            if not cmd then
                                local okB, bAttr = pcall(function()
                                    return frame.GetAttribute and frame:GetAttribute("binding")
                                end)
                                if okB and not IsSecret(bAttr) and type(bAttr) == "string" and bAttr ~= "" then
                                    cmd = bAttr
                                end
                            end
                            AddButton(frame, cmd)
                        end
                    end
                end
            end
            local okNext, nextFrame = pcall(EnumerateFrames, frame)
            frame = okNext and nextFrame or nil
        end
    end

    return buttons
end

local function SetButtonYellowTriangle(btn, show)
    if SafeIsForbidden(btn) then return end
    local existing = triangleOverlays[btn]
    if show then
        if not existing then
            existing = CreateYellowFlyoutTriangle(btn)
            triangleOverlays[btn] = existing
        end
        existing:Show()
    elseif existing then
        existing:Hide()
    end
end

function ns.ScanActionBarRadials()
    local cfg = ns.db and ns.db.radials or {}
    local showTriangles = (cfg.enabled ~= false) and (cfg.showTriangles ~= false)
    local autoBind = (cfg.enabled ~= false) and (cfg.autoBindActionSlots ~= false)

    -- Hide all existing triangle overlays first
    for btn, tri in pairs(triangleOverlays) do
        if tri then tri:Hide() end
    end

    wipe(detectedSlotMap)

    -- Clear our own slot overrides FIRST so GetBindingAction reads the underlying bar bindings cleanly!
    if not InCombatLockdown() and slotBindOwner then
        ClearOverrideBindings(slotBindOwner)
    end

    if cfg.enabled == false then
        return
    end

    local cmdToKeys, btnToKeys = CollectAllBindingMaps()
    local allButtons = CollectAllActionButtons()

    for _, info in ipairs(allButtons) do
        local btn = info.frame
        local actionSlot = GetButtonActionSlot(btn)

        if type(actionSlot) == "number" and actionSlot > 0 then
            local radialID = GetRadialIDFromActionSlot(actionSlot)
            if radialID and ns.GetRadialByID(radialID) then
                local isVis = SafeIsVisible(btn)

                -- 1. Attach crisp yellow flyout triangle matching Screenshot 2
                if showTriangles and isVis then
                    SetButtonYellowTriangle(btn, true)
                end

                -- 2. Find ALL keybindings attached to this action button
                local keys = {}
                if info.cmd and type(info.cmd) == "string" then
                    if GetBindingKey then
                        local okK, k1, k2 = pcall(GetBindingKey, info.cmd)
                        if okK then
                            if not IsSecret(k1) and type(k1) == "string" and k1 ~= "" then AddUniqueKey(keys, k1) end
                            if not IsSecret(k2) and type(k2) == "string" and k2 ~= "" then AddUniqueKey(keys, k2) end
                        end
                    end
                    if cmdToKeys[info.cmd] then
                        for _, k in ipairs(cmdToKeys[info.cmd]) do
                            AddUniqueKey(keys, k)
                        end
                    end
                end
                local bName = SafeGetFrameName(btn)
                if bName and btnToKeys[bName] then
                    for _, k in ipairs(btnToKeys[bName]) do
                        AddUniqueKey(keys, k)
                    end
                end
                local okBind, btnBind = pcall(function() return btn.binding end)
                if okBind and not IsSecret(btnBind) and type(btnBind) == "string" and btnBind ~= "" then
                    AddUniqueKey(keys, btnBind)
                end

                detectedSlotMap[radialID] = detectedSlotMap[radialID] or {}
                table.insert(detectedSlotMap[radialID], {
                    slot = actionSlot,
                    button = bName or "(unnamed)",
                    cmd = info.cmd,
                    visible = isVis,
                    keys = keys,
                })

                -- 3. Auto-upgrade visible action bar button's hotkey to Hold -> Aim -> Release!
                if autoBind and isVis and not InCombatLockdown() and slotBindOwner and triggerButtons[radialID] then
                    local trigName = triggerButtons[radialID]:GetName()
                    for _, key in ipairs(keys) do
                        if type(key) == "string" and not key:find("BUTTON") then
                            pcall(SetOverrideBindingClick, slotBindOwner, true, key, trigName, "LeftButton")
                        end
                    end
                end
            end
        end
    end
end

function ns.GetDetectedRadialActionSlots(radialID)
    return detectedSlotMap[radialID]
end

------------------------------------------------------------------------
-- Sync All Radials (Secure Attributes + Direct Keybinds + Action Bar Scan)
------------------------------------------------------------------------

function ns.SyncAllRadials()
    EnsureSecureSystem()

    if InCombatLockdown() then
        pendingCombatSync = true
        return
    end
    pendingCombatSync = false

    local cfg = ns.db and ns.db.radials or {}

    if directBindOwner then
        ClearOverrideBindings(directBindOwner)
    end

    -- Configure wheelFrame stick, deadzone, and layout out of combat
    local wantLeft = (cfg.stick == "LEFT")
    wheelFrame:SetAttribute("sca-stick-prefix", wantLeft and "PADLSTICK" or "PADRSTICK")
    wheelFrame:SetAttribute("sca-stick", GetStickConfigIndex(wantLeft and "Left" or "Right") or (wantLeft and 1 or 2))
    wheelFrame:SetAttribute("sca-stick-alt", GetStickConfigIndex(wantLeft and "Movement" or "Camera") or (wantLeft and 5 or 6))
    local dz = math.max(0.15, math.min(0.60, tonumber(cfg.deadzone) or 0.30))
    wheelFrame:SetAttribute("sca-dz-sq", dz * dz)
    ApplyWheelLayout()

    -- Clear all radial slot attributes first
    for id = 1, MAX_RADIALS do
        local p = "r" .. id
        for s = 0, OUTER_SLOTS do
            wheelFrame:SetAttribute(p .. "-has-" .. s, false)
            wheelFrame:SetAttribute(p .. "-type-" .. s, nil)
            wheelFrame:SetAttribute(p .. "-macrotext-" .. s, nil)
            wheelFrame:SetAttribute(p .. "-macro-" .. s, nil)
        end
    end

    if cfg.enabled == false then
        if wheelFrame:IsShown() then wheelFrame:Hide() end
        ns.ScanActionBarRadials()
        return
    end

    local list = ns.GetRadialsList()
    FlushPendingMacroDeletions()
    for _, radial in ipairs(list) do
        radial.binding = nil
        ConfigureRadialAttributes(radial)

        -- Keep existing macro icon/tooltip/sync-comments fresh, and rename/create SCARad<id> automatically
        radial.macroName = "SCARad" .. tostring(radial.id)
        ns.CreateOrUpdateRadialMacro(radial, false)
    end

    ns.ScanActionBarRadials()
end

-- Open a radial immediately for live visual & stick testing (out of combat preview)
function ns.TestOpenRadial(radialID)
    EnsureSecureSystem()
    if InCombatLockdown() then
        ns.Print("Cannot open test preview during combat.")
        return
    end
    if wheelFrame:IsShown() and wheelFrame:GetAttribute("sca-active-id") == radialID then
        wheelFrame:Hide()
        return
    end
    wheelFrame:SetAttribute("sca-active-id", radialID)
    wheelFrame:SetAttribute("sca-sticky", nil)
    wheelFrame:Show()
end

-- Test whether the client's binding engine actually accepts a given binding string
-- (e.g. raw gamepad chords like "PADLTRIGGER-PADRTRIGGER-PADDDOWN" on WoW Forever)
function ns.RadialTestBindingKeySupported(keyString)
    if not keyString or keyString == "" or InCombatLockdown() then
        return false
    end
    if not SetOverrideBindingClick or not ClearOverrideBindings or not GetBindingAction then
        return false
    end
    local probeOwner = CreateFrame("Frame")
    local ok = pcall(SetOverrideBindingClick, probeOwner, true, keyString, "SCARadialTrigger1", "LeftButton")
    local boundCmd = ""
    if ok then
        local okGet, cmd = pcall(GetBindingAction, keyString, true)
        if okGet and type(cmd) == "string" then
            boundCmd = cmd
        end
    end
    pcall(ClearOverrideBindings, probeOwner)
    return boundCmd:find("SCARadialTrigger1", 1, true) ~= nil
end

local logCopyFrame

function ns.ShowRadialLogPopup(text, customTitle)
    if not logCopyFrame then
        local f = CreateFrame("Frame", "SCARadialLogPopup", UIParent)
        f:SetSize(520, 360)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:Hide()

        local bg = f:CreateTexture(nil, "BACKGROUND", nil, -2)
        bg:SetAllPoints()
        bg:SetColorTexture(0.05, 0.05, 0.07, 0.96)

        local border = f:CreateTexture(nil, "BACKGROUND", nil, -3)
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
        border:SetColorTexture(0.65, 0.55, 0.28, 0.95)

        local title = f:CreateFontString(nil, "OVERLAY")
        title:SetFont(FONT_FACE, 12, "OUTLINE")
        title:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -10)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText("|cff00ccffSkiedude Custom Addon|r  Diagnostic Log  |cffaaaaaa(Ctrl+C to copy)|r")
        f.titleText = title

        local closeBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        closeBtn:SetSize(64, 22)
        closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -7)
        closeBtn:SetText("Close")
        closeBtn:SetScript("OnClick", function() f:Hide() end)

        local selectBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        selectBtn:SetSize(80, 22)
        selectBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
        selectBtn:SetText("Select All")
        title:SetPoint("RIGHT", selectBtn, "LEFT", -8, 0)

        local scroll = CreateFrame("ScrollFrame", "SCARadialLogScroll", f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -36)
        scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -30, 10)

        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFont(FONT_FACE, 11, "")
        edit:SetWidth(470)
        edit:SetTextColor(0.92, 0.94, 0.96, 1)
        edit:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(edit)
        f.edit = edit

        selectBtn:SetScript("OnClick", function()
            edit:SetFocus()
            edit:HighlightText()
        end)

        if UISpecialFrames then
            table.insert(UISpecialFrames, "SCARadialLogPopup")
        end

        logCopyFrame = f
    end

    local content = text
    if not content or content == "" then
        local log = (SCADB and SCADB.debugLog) or {}
        content = (#log > 0) and table.concat(log, "\n") or "(Log is empty. Run /ski radial inspect first.)"
    end

    if logCopyFrame.titleText then
        logCopyFrame.titleText:SetText(customTitle or "|cff00ccffSkiedude Custom Addon|r  Diagnostic Log  |cffaaaaaa(Press Ctrl+C to copy, ESC to close)|r")
    end
    logCopyFrame:Show()
    logCopyFrame.edit:SetText(content)
    logCopyFrame.edit:SetFocus()
    logCopyFrame.edit:HighlightText()
end

-- Append a timestamped line to SCADB.debugLog (saved to WTF/.../SavedVariables/sca.lua on /reload!)
function ns.AppendRadialLog(line)
    SCADB = SCADB or {}
    SCADB.debugLog = SCADB.debugLog or {}
    local log = SCADB.debugLog
    table.insert(log, string.format("[%.2f] %s", GetTime and GetTime() or 0, tostring(line)))
    while #log > 150 do
        table.remove(log, 1)
    end
end

-- Diagnostic helper: saves full gamepad, modifier, stick, and action bar report to SavedVariables (SCADB.debugLog)
function ns.InspectRadialGamePad()
    SCADB = SCADB or {}
    SCADB.debugLog = {}
    local out = SCADB.debugLog
    local function Log(s)
        table.insert(out, tostring(s))
    end

    Log("=== Skiedude Custom Addon Radial / GamePad Diagnostics ===")
    local shiftPad, ctrlPad, altPad = ns.RadialGetEmulatedModifiers()
    Log(string.format("Emulated Modifiers: Shift=%s, Ctrl=%s, Alt=%s",
        tostring(shiftPad or "none"), tostring(ctrlPad or "none"), tostring(altPad or "none")))
    Log(string.format("CVars: ActionButtonUseKeyDown=%s, GamePadStickAxisButtons=%s, GamePadEnable=%s, RawChordSupport=%s",
        tostring(SafeGetCVar("ActionButtonUseKeyDown")),
        tostring(SafeGetCVar("GamePadStickAxisButtons")),
        tostring(SafeGetCVar("GamePadEnable")),
        tostring(ns.RadialTestBindingKeySupported("PADLTRIGGER-PADDDOWN"))))

    if C_GamePad and C_GamePad.GetDeviceMappedState then
        local devID = C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()
        local allIDs = C_GamePad.GetAllDeviceIDs and C_GamePad.GetAllDeviceIDs() or {}
        local idStrs = {}
        for _, id in ipairs(allIDs) do
            table.insert(idStrs, tostring(id))
        end
        Log(string.format("GamePad IDs: active=%s, all=[%s]", tostring(devID), table.concat(idStrs, ",")))

        local ok, state = pcall(C_GamePad.GetDeviceMappedState)
        if not ok or not state then
            ok, state = pcall(C_GamePad.GetDeviceMappedState, devID)
        end
        if ok and state then
            Log(string.format("GamePad: %s (sticks=%d, buttons=%d)",
                tostring(state.name or "Unknown"), state.stickCount or #(state.sticks or {}), state.buttonCount or 0))
            if state.sticks then
                for i, st in ipairs(state.sticks) do
                    local sName = C_GamePad.StickIndexToConfigName and C_GamePad.StickIndexToConfigName(i - 1) or ("#" .. i)
                    Log(string.format("  Stick[%d] (%s): x=%.2f y=%.2f len=%.2f",
                        i, tostring(sName), st.x or 0, st.y or 0, st.len or 0))
                end
            end
        else
            Log("GamePad: No active mapped gamepad state detected.")
        end
    end

    local list = ns.GetRadialsList()
    Log("Custom Radials: " .. #list)
    for _, r in ipairs(list) do
        local slots = detectedSlotMap[r.id]
        local slotSummary = "not on action bar"
        if slots and #slots > 0 then
            local parts = {}
            for _, s in ipairs(slots) do
                parts[#parts + 1] = string.format("slot %d (%s, vis=%s, cmd=%s, keys=%s)",
                    s.slot, s.button, tostring(s.visible), tostring(s.cmd or "none"),
                    #s.keys > 0 and table.concat(s.keys, ",") or "none")
            end
            slotSummary = table.concat(parts, "; ")
        end
        Log(string.format("  #%d %s | DirectBind=%s | Bar: %s",
            r.id, r.name, ns.RadialFormatBinding(r.binding), slotSummary))
        for idx = 0, OUTER_SLOTS do
            local e = r.slots and r.slots[idx]
            if e then
                local p = "r" .. r.id
                local mt = wheelFrame and (wheelFrame:GetAttribute(p .. "-macrotext-" .. idx) or wheelFrame:GetAttribute(p .. "-macro-" .. idx)) or "(unset)"
                Log(string.format("    [%d %s] kind=%s id=%s name=%s -> %s",
                    idx, ns.RADIAL_SLOT_LABELS[idx] or "", tostring(e.kind), tostring(e.id), tostring(e.name), tostring(mt)))
            end
        end
    end

    -- Log ALL active gamepad bindings so we can see exactly how WoW Forever binds controller action bars
    if GetBindingAction then
        local sample = {}
        for _, mod in ipairs(MODIFIER_PREFIXES) do
            for _, padKey in ipairs(GAMEPAD_SCAN_KEYS) do
                local combo = mod .. padKey
                local okA, cmd = pcall(GetBindingAction, combo, true)
                if okA and type(cmd) == "string" and cmd ~= "" then
                    table.insert(sample, combo .. "->" .. cmd)
                end
            end
        end
        Log("Active Pad Bindings (" .. #sample .. "): " .. (#sample > 0 and table.concat(sample, " | ") or "none"))
    end

    ns.ShowRadialLogPopup(table.concat(out, "\n"))
    ns.Print("Diagnostic log opened (highlighted & ready for Ctrl+C, also saved to SavedVariables).")
end

------------------------------------------------------------------------
-- Initialization & Event Wiring
------------------------------------------------------------------------

function ns.InitRadials()
    -- Safety restore: if the game was reloaded/closed while a radial had camera speed locked at 0,
    -- immediately restore the player's saved camera yaw/pitch speed!
    local curYaw = tonumber(SafeGetCVar("GamePadCameraYawSpeed") or "")
    local curPitch = tonumber(SafeGetCVar("GamePadCameraPitchSpeed") or "")
    if (curYaw == 0 or curPitch == 0) then
        local fallbackYaw = (ns.db and ns.db.radials and ns.db.radials.savedYaw) or "2"
        local fallbackPitch = (ns.db and ns.db.radials and ns.db.radials.savedPitch) or "1"
        if curYaw == 0 then SafeSetCVarAnytime("GamePadCameraYawSpeed", fallbackYaw) end
        if curPitch == 0 then SafeSetCVarAnytime("GamePadCameraPitchSpeed", fallbackPitch) end
    end

    EnsureSecureSystem()
    EnsureWheelFrame()

    -- Restore GamePadStickAxisButtons if a previous session reloaded mid-wheel, and perform a
    -- one-time cleanup if an older addon version left it enabled globally (which breaks built-in radials).
    if ns.db and ns.db.radials then
        if ns.db.radials.axisSaved ~= nil then
            RestoreAxisButtonsAfterWheel()
        elseif not ns.db.radials.axisScopedMigrated then
            if SafeGetCVar(AXIS_CVAR) == "1" then
                SafeSetCVarAnytime(AXIS_CVAR, "0")
            end
            ns.db.radials.axisScopedMigrated = true
        end
    end

    -- 1. First import any radials / edits / deletions synced via server-side SCARad* macros!
    ns.charDB = ns.charDB or ns.GetCharDB()
    ns.SyncRadialsFromMacros(false)

    -- 2. Only auto-load committed class presets if neither local radials nor synced macros exist
    if not ns.charDB.presetsInitialized then
        local existing = ns.GetRadialsList()
        if #existing == 0 then
            local added = ns.LoadClassRadialPresets(false, true)
            if added and added > 0 then
                ns.Print("Auto-loaded |cff55ff55" .. added .. "|r class radial preset(s) from Data.lua! Open |cffffff00/ski radial|r to put them on your action bar.")
            end
        end
        ns.charDB.presetsInitialized = true
    end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
    ev:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
    ev:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
    ev:RegisterEvent("UPDATE_BINDINGS")
    ev:RegisterEvent("UPDATE_MACROS")
    ev:RegisterEvent("SPELLS_CHANGED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")

    local scanQueued = false
    local macroSyncQueued = false
    local function QueueScan()
        if scanQueued then return end
        scanQueued = true
        if C_Timer and C_Timer.After then
            C_Timer.After(0.15, function()
                scanQueued = false
                ns.ScanActionBarRadials()
            end)
        else
            scanQueued = false
            ns.ScanActionBarRadials()
        end
    end

    local function QueueMacroImport()
        if macroSyncQueued or isWritingRadialMacro then return end
        if ((GetTime and GetTime()) or 0) < ignoreMacroEventsUntil then return end
        macroSyncQueued = true
        if C_Timer and C_Timer.After then
            C_Timer.After(0.25, function()
                macroSyncQueued = false
                if isWritingRadialMacro or InCombatLockdown() then return end
                local imp, upd, del = ns.SyncRadialsFromMacros(false)
                if imp > 0 or upd > 0 or del > 0 then
                    ns.SyncAllRadials()
                end
            end)
        else
            macroSyncQueued = false
        end
    end

    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            RestoreAxisButtonsAfterWheel()
            FlushPendingMacroDeletions()
            if pendingCombatSync then
                ns.SyncAllRadials()
            else
                QueueScan()
            end
        elseif event == "UPDATE_MACROS" then
            QueueMacroImport()
        elseif event == "PLAYER_ENTERING_WORLD" then
            ns.SyncRadialsFromMacros(false)
            ns.SyncAllRadials()
        elseif event == "SPELLS_CHANGED" then
            ns.SyncAllRadials()
        else
            QueueScan()
        end
    end)

    ns.SyncAllRadials()
end
