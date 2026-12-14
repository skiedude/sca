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
    }
    table.insert(list, radial)
    ns.SyncAllRadials()
    return radial
end

function ns.DeleteRadial(id)
    local list = ns.GetRadialsList()
    for i, r in ipairs(list) do
        if r.id == id then
            table.remove(list, i)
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
                        }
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
-- Macro Generation (Drag onto Normal Controller Action Bars!)
------------------------------------------------------------------------

function ns.GetRadialMacroName(radial)
    if not radial then return nil end
    return radial.macroName or ("SCARad" .. tostring(radial.id))
end

function ns.CreateOrUpdateRadialMacro(radial, pickupToCursor)
    if not radial then return false end
    if InCombatLockdown() then
        ns.Print("Cannot create or pick up macros while in combat.")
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
    local body = string.format("#showtooltip%s\n/click SCARadialTrigger%d macro 1", tooltipTarget, radial.id)

    local existingIdx = GetMacroIndexByName and GetMacroIndexByName(macroName) or 0
    -- Also find any legacy radial macro for this ID by its trigger click line and rename it in place
    -- so existing action bar placements stay intact!
    if (not existingIdx or existingIdx == 0) and GetNumMacros and GetMacroInfo then
        local numGlobal, numChar = GetNumMacros()
        local suffix = "RadialTrigger" .. tostring(radial.id)
        local function FindLegacyInRange(startIdx, endIdx)
            for idx = startIdx, endIdx do
                local _, _, mBody = GetMacroInfo(idx)
                if type(mBody) == "string" and mBody:find(suffix .. " ", 1, true) then
                    return idx
                end
            end
            return 0
        end
        existingIdx = FindLegacyInRange(121, 120 + (numChar or 0))
        if existingIdx == 0 then
            existingIdx = FindLegacyInRange(1, numGlobal or 0)
        end
    end
    if existingIdx and existingIdx > 0 then
        EditMacro(existingIdx, macroName, iconArg, body)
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
        local ok, idxOrErr = pcall(CreateMacro, macroName, iconArg, body, perChar)
        if not ok or not idxOrErr then
            ns.Print("Failed to create macro '" .. macroName .. "': " .. tostring(idxOrErr))
            return false
        end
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
-- Live Radial Wheel Visual Frame (Matches Screenshot 1)
------------------------------------------------------------------------

local wheelFrame
local secureControl
local triggerButtons = {}
local directBindOwner
local slotBindOwner
local pendingCombatSync = false

local activeRadialID = nil
local activeToggleMode = false
local activeSelectedSlot = 0
local activeCursorMode = false
local openCursorX, openCursorY = 0.5, 0.5
local savedGamePadCursor = nil
local savedGamePadFreeLook = nil
local lastStickEventTime = 0
local neutralSince = 0
local prevStickLen = 0
local peakStickLen = 0
local snapBackLockUntil = 0
local openTime = 0

-- Safe wrappers for Blizzard's native GamePad cursor & freelook controls
local function SafeIsGamePadCursorEnabled()
    if IsGamePadCursorControlEnabled then
        local ok, v = pcall(IsGamePadCursorControlEnabled)
        if ok then return v and true or false end
    end
    return false
end

local function SafeIsGamePadFreeLookEnabled()
    local fn = IsGamePadFreelookEnabled or IsGamePadFreeLookEnabled
    if fn then
        local ok, v = pcall(fn)
        if ok then return v and true or false end
    end
    return false
end

local function SafeSetGamePadCursorControl(enable)
    if SetGamePadCursorControl then
        pcall(SetGamePadCursorControl, enable and true or false)
    end
end

local function SafeSetGamePadFreeLook(enable)
    if SetGamePadFreeLook then
        pcall(SetGamePadFreeLook, enable and true or false)
    end
end

local savedCamYaw = nil
local savedCamPitch = nil

local function SafeSetCVarAnytime(name, value)
    if C_CVar and C_CVar.SetCVar then
        local ok = pcall(C_CVar.SetCVar, name, tostring(value))
        return ok
    elseif SetCVar then
        local ok = pcall(SetCVar, name, tostring(value))
        return ok
    end
    return false
end

local function LockCameraStick()
    local curYaw = SafeGetCVar("GamePadCameraYawSpeed")
    local curPitch = SafeGetCVar("GamePadCameraPitchSpeed")

    if savedCamYaw == nil and curYaw and tonumber(curYaw) and tonumber(curYaw) ~= 0 then
        savedCamYaw = curYaw
        if ns.db and ns.db.radials then
            ns.db.radials.savedYaw = curYaw
        end
    end
    if savedCamPitch == nil and curPitch and tonumber(curPitch) and tonumber(curPitch) ~= 0 then
        savedCamPitch = curPitch
        if ns.db and ns.db.radials then
            ns.db.radials.savedPitch = curPitch
        end
    end

    -- Zero out ONLY Right Stick camera yaw/pitch speed so the camera stays completely still
    -- while Left Stick character movement continues 100% uninterrupted!
    SafeSetCVarAnytime("GamePadCameraYawSpeed", "0")
    SafeSetCVarAnytime("GamePadCameraPitchSpeed", "0")
end

local function RestoreCameraStick()
    local restoreYaw = savedCamYaw or (ns.db and ns.db.radials and ns.db.radials.savedYaw)
    local restorePitch = savedCamPitch or (ns.db and ns.db.radials and ns.db.radials.savedPitch)
    if restoreYaw and tonumber(restoreYaw) and tonumber(restoreYaw) ~= 0 then
        SafeSetCVarAnytime("GamePadCameraYawSpeed", restoreYaw)
    end
    if restorePitch and tonumber(restorePitch) and tonumber(restorePitch) ~= 0 then
        SafeSetCVarAnytime("GamePadCameraPitchSpeed", restorePitch)
    end
    savedCamYaw = nil
    savedCamPitch = nil
end

local function AcquireGamePadControls(useCursorMode)
    -- Lock Right Stick camera rotation without touching FreeLook (so Left Stick keeps running!)
    LockCameraStick()
    if useCursorMode then
        if savedGamePadCursor == nil then
            savedGamePadCursor = SafeIsGamePadCursorEnabled()
        end
        SafeSetGamePadCursorControl(true)
    end
end

local function RestoreGamePadControls()
    RestoreCameraStick()
    if savedGamePadCursor ~= nil then
        SafeSetGamePadCursorControl(savedGamePadCursor)
        savedGamePadCursor = nil
    end
end

local function ComputeCursorSector(curX, curY, baseX, baseY, minPx)
    if not curX or not curY or not baseX or not baseY then return 0 end
    local w = (UIParent and UIParent:GetWidth()) or 1920
    local h = (UIParent and UIParent:GetHeight()) or 1080
    local dx = (curX - baseX) * w
    local dy = (curY - baseY) * h
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < (minPx or 24) then
        return 0
    end
    local deg = math.deg(math.atan2(dx, dy))
    if deg < 0 then deg = deg + 360 end
    return (math.floor((deg + 22.5) / 45) % 8) + 1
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

    -- Dark inner socket (visible when slot is empty, matching top-left empty socket in Screenshot 1)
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

local function SetWheelSelection(newSlot, fromSecure)
    if not wheelFrame then return end
    if newSlot < 0 or newSlot > OUTER_SLOTS then
        newSlot = 0
    end

    activeSelectedSlot = newSlot
    local radial = ns.GetRadialByID(activeRadialID)

    -- Update out-of-combat secure button attributes so release ALWAYS casts the exact 360° analog slot!
    -- Keep ooc-last-slot sticky during quick stick snap-back (cleared only if held neutral >= 0.35s).
    if not fromSecure and activeRadialID and not InCombatLockdown() then
        local btn = triggerButtons[activeRadialID]
        if btn then
            btn:SetAttribute("ooc-slot", newSlot)
            if newSlot > 0 then
                btn:SetAttribute("ooc-last-slot", newSlot)
                neutralSince = 0
            elseif neutralSince == 0 then
                neutralSince = GetTime()
            end
        end
    end

    -- Update outer slot visuals
    for i = 1, OUTER_SLOTS do
        local sw = wheelFrame.slots[i]
        local hasEntry = radial and radial.slots and radial.slots[i] ~= nil
        local isSelected = (newSlot == i)

        if isSelected then
            sw:SetScale(1.16)
            sw.border:SetColorTexture(1.0, 0.85, 0.25, 1.0)
            sw.glow:SetColorTexture(1.0, 0.82, 0.15, hasEntry and 0.42 or 0.18)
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
        centerWidget.border:SetColorTexture(0.68, 0.58, 0.36, 0.95)
        centerWidget.glow:SetColorTexture(1.0, 0.82, 0.15, 0.0)
    end

    -- Preview aimed spell in center circle (matches Screenshot 1 where center echoes active spell)
    if aimedEntry then
        local resolved = ns.RadialResolveEntry(aimedEntry)
        centerWidget.icon:SetTexture(resolved and resolved.icon or DEFAULT_ICON)
        centerWidget.icon:SetAlpha(newSlot > 0 and 0.92 or 1.0)
        centerWidget.icon:Show()
    else
        centerWidget.icon:Hide()
    end

    -- Directional golden pointer dot/pip between center and selected outer slot
    if newSlot > 0 and wheelFrame.pointer then
        local rad = math.rad(ns.RADIAL_SLOT_ANGLES[newSlot])
        local px = math.sin(rad) * 40
        local py = math.cos(rad) * 40
        wheelFrame.pointer:ClearAllPoints()
        wheelFrame.pointer:SetPoint("CENTER", wheelFrame, "CENTER", px, py)
        wheelFrame.pointer:Show()
    elseif wheelFrame.pointer then
        wheelFrame.pointer:Hide()
    end

    -- Update spell name label below wheel
    if aimedEntry then
        local resolved = ns.RadialResolveEntry(aimedEntry)
        local displayName = (resolved and resolved.name and resolved.name ~= "") and resolved.name or aimedEntry.name or ""
        wheelFrame.labelText:SetText(displayName)
        wheelFrame.labelText:SetTextColor(1.0, 0.90, 0.45, 1.0)
    else
        if newSlot > 0 then
            wheelFrame.labelText:SetText("Empty (" .. (ns.RADIAL_SLOT_LABELS[newSlot] or "") .. ")")
            wheelFrame.labelText:SetTextColor(0.60, 0.60, 0.65, 1.0)
        else
            wheelFrame.labelText:SetText(radial and radial.name or "Cancel")
            wheelFrame.labelText:SetTextColor(0.80, 0.80, 0.84, 1.0)
        end
    end

    -- Hint line
    if wheelFrame.hintText then
        wheelFrame.hintText:SetText("Point Right Stick & Release")
        wheelFrame.hintText:SetTextColor(0.75, 0.78, 0.85, 0.88)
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

            if info and info.start and info.start > 0 and info.duration and info.duration > 0 then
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

local function EnsureWheelFrame()
    if wheelFrame then return wheelFrame end

    wheelFrame = CreateFrame("Frame", "SCARadialWheel", UIParent)
    wheelFrame:SetSize(WHEEL_DIAMETER, WHEEL_DIAMETER)
    wheelFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    wheelFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    wheelFrame:SetFrameLevel(100)
    wheelFrame:Hide()

    -- Concentric layered circles matching WoW Forever's double-gold-ring dark radial wheel!
    CreateCircleDisc(wheelFrame, WHEEL_DIAMETER,      0.66, 0.56, 0.28, 0.96, "BACKGROUND", -5) -- Outer gold ring
    CreateCircleDisc(wheelFrame, WHEEL_DIAMETER - 3,  0.07, 0.07, 0.08, 0.98, "BACKGROUND", -4) -- Thin dark gap
    CreateCircleDisc(wheelFrame, WHEEL_DIAMETER - 6,  0.76, 0.65, 0.34, 0.96, "BACKGROUND", -3) -- Inner crisp gold ring
    CreateCircleDisc(wheelFrame, WHEEL_DIAMETER - 9,  0.07, 0.07, 0.09, 0.91, "BACKGROUND", -2) -- Dark translucent interior

    -- Subtle golden directional indicator dot between center and aimed outer slot
    local pointer = CreateCircleDisc(wheelFrame, 10, 1.0, 0.86, 0.25, 0.95, "ARTWORK", 4)
    pointer:Hide()
    wheelFrame.pointer = pointer

    -- Live continuous 360-degree Right Stick angle pip so you always see exact stick direction!
    local livePip = CreateCircleDisc(wheelFrame, 7, 0.25, 0.95, 1.0, 0.95, "ARTWORK", 5)
    livePip:Hide()
    wheelFrame.livePip = livePip

    wheelFrame.slots = {}

    -- Center slot (0)
    local centerSlot = CreateWheelSlotWidget(wheelFrame, 0, CENTER_SLOT_SIZE)
    centerSlot:SetPoint("CENTER", wheelFrame, "CENTER", 0, 0)
    wheelFrame.slots[0] = centerSlot

    -- 8 Outer slots (1..8 clockwise from 12 o'clock)
    for i = 1, OUTER_SLOTS do
        local sw = CreateWheelSlotWidget(wheelFrame, i, OUTER_SLOT_SIZE)
        local rad = math.rad(ns.RADIAL_SLOT_ANGLES[i])
        local x = math.sin(rad) * SLOT_RING_RADIUS
        local y = math.cos(rad) * SLOT_RING_RADIUS
        sw:SetPoint("CENTER", wheelFrame, "CENTER", x, y)
        wheelFrame.slots[i] = sw
    end

    -- Spell name pill below the wheel
    local labelBg = CreateFrame("Frame", nil, wheelFrame)
    labelBg:SetSize(210, 38)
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
    labelText:SetWidth(200)
    labelText:SetJustifyH("CENTER")
    wheelFrame.labelText = labelText

    local hintText = labelBg:CreateFontString(nil, "OVERLAY")
    hintText:SetFont(FONT_FACE, 10, "OUTLINE")
    hintText:SetPoint("BOTTOM", labelBg, "BOTTOM", 0, 4)
    hintText:SetWidth(200)
    hintText:SetJustifyH("CENTER")
    wheelFrame.hintText = hintText

    -- Unified 360-degree analog stick processor with anti-snapback & freeze-on-release!
    -- Prevents thumbstick curve-off (sliding from a diagonal into an adjacent slot while letting go)
    -- AND prevents spring overshoot bounce-back to the opposite side.
    local function ProcessAnalogStick(x, y, mag, dz)
        local now = GetTime()
        local deadzone = dz or 0.30
        local releaseThresh = deadzone * 0.65

        -- 1. If we are inside the post-return snap-back lockout window, ignore small opposite-side bounce!
        if now < snapBackLockUntil then
            if mag < math.max(0.65, deadzone + 0.25) then
                prevStickLen = mag
                return
            end
            -- User deliberately pushed stick strongly in a new direction; end lockout early
            snapBackLockUntil = 0
        end

        -- 2. Stick returned to center
        if mag < releaseThresh then
            if peakStickLen >= deadzone then
                -- Trigger brief 140ms snap-back lockout to swallow thumbstick spring bounce
                snapBackLockUntil = now + 0.14
            end
            peakStickLen = 0
            prevStickLen = mag
            if activeRadialID and not InCombatLockdown() and triggerButtons[activeRadialID] then
                triggerButtons[activeRadialID]:SetAttribute("ooc-releasing", true)
            end
            if activeSelectedSlot ~= 0 then
                SetWheelSelection(0, false)
            end
            return
        end

        -- 3. Stick is actively collapsing back toward center (user letting go of stick):
        --    FREEZE the current aimed sector so diagonal curve-off never jumps into a neighbor slot!
        local isCollapsing = (peakStickLen >= 0.45) and (mag < peakStickLen - 0.14) and (mag <= prevStickLen - 0.03)
        if isCollapsing and activeSelectedSlot ~= 0 then
            prevStickLen = mag
            if activeRadialID and not InCombatLockdown() and triggerButtons[activeRadialID] then
                triggerButtons[activeRadialID]:SetAttribute("ooc-releasing", true)
            end
            return
        end

        if activeRadialID and not InCombatLockdown() and triggerButtons[activeRadialID] then
            triggerButtons[activeRadialID]:SetAttribute("ooc-releasing", false)
        end

        -- 4. Update peak magnitude when pushing outward / gliding steadily along the rim
        if mag > peakStickLen then
            peakStickLen = mag
        elseif mag >= deadzone and math.abs(mag - prevStickLen) < 0.03 then
            -- Steady hold at a moderate radius: slowly relax peak so deliberate rim-gliding stays responsive
            peakStickLen = math.max(mag, peakStickLen - 0.04)
        end
        prevStickLen = mag

        local sector = StickVectorToSector(x or 0, y or 0, mag, deadzone, activeSelectedSlot)
        if sector ~= activeSelectedSlot then
            SetWheelSelection(sector, false)
        end
    end

    -- Capture analog stick directly via OnGamePadStick while open (in direct Stick mode)
    wheelFrame:SetScript("OnGamePadStick", function(self, stick, x, y, len)
        if not activeRadialID or activeCursorMode then return end
        local cfg = ns.db and ns.db.radials
        local wantStick = (cfg and cfg.stick) or "RIGHT"
        if not DoesStickNameMatch(stick, wantStick) then
            return
        end
        lastStickEventTime = GetTime()
        local mag = type(len) == "number" and len or math.sqrt((x or 0)^2 + (y or 0)^2)
        ProcessAnalogStick(x or 0, y or 0, mag, cfg and cfg.deadzone or 0.30)
    end)

    -- Live polling: cursor delta tracking (in Cursor / Combat-Auto mode) OR direct stick polling
    wheelFrame:SetScript("OnUpdate", function(self, elapsed)
        if not activeRadialID then
            self:Hide()
            return
        end
        local cfg = ns.db and ns.db.radials
        local wantStick = (cfg and cfg.stick) or "RIGHT"
        local now = GetTime()

        if activeCursorMode then
            -- Match the RestrictedEnvironment's control:GetMousePosition() math 1:1
            local mx, my = GetCursorPosition()
            local scale = (UIParent and UIParent:GetEffectiveScale()) or 1
            local w = (UIParent and UIParent:GetWidth()) or 1920
            local h = (UIParent and UIParent:GetHeight()) or 1080
            if mx and my and w > 0 and h > 0 then
                local nx = (mx / scale) / w
                local ny = (my / scale) / h
                local sector = ComputeCursorSector(nx, ny, openCursorX, openCursorY, 24)
                if sector ~= activeSelectedSlot then
                    SetWheelSelection(sector, true)
                end
            end
            return
        end

        -- If stick has been intentionally held at dead center >= 0.35s, clear sticky ooc-last-slot (cancel)
        if activeSelectedSlot == 0 and neutralSince > 0 and (now - neutralSince) >= 0.35 then
            neutralSince = 0
            if not InCombatLockdown() then
                local btn = triggerButtons[activeRadialID]
                if btn then
                    btn:SetAttribute("ooc-last-slot", 0)
                end
            end
        end

        -- Poll mapped gamepad stick state passively every frame (read-only, so it NEVER
        -- swallows WoW's PADRSTICKUP/DOWN/LEFT/RIGHT release bindings!)
        local sx, sy, slen = PollStickFromMappedState(wantStick)
        if sx and sy and slen then
            local dz = (cfg and cfg.deadzone) or 0.30
            if slen >= (dz * 0.5) then
                lastStickEventTime = now
            end
            if self.livePip then
                if slen >= 0.18 then
                    local deg = math.deg(math.atan2(sx, sy))
                    local rad = math.rad(deg)
                    local r = math.min(44, 16 + slen * 28)
                    self.livePip:ClearAllPoints()
                    self.livePip:SetPoint("CENTER", self, "CENTER", math.sin(rad) * r, math.cos(rad) * r)
                    self.livePip:Show()
                else
                    self.livePip:Hide()
                end
            end
            ProcessAnalogStick(sx, sy, slen, dz)
        elseif self.livePip then
            self.livePip:Hide()
        end

        -- Also allow mouse aiming when testing without a controller (only if stick is idle and cursor actively moves)
        if (now - lastStickEventTime) > 0.5 and self:IsMouseOver(60, 60, 60, 60) then
            local cx, cy = GetCursorPosition()
            local scale = self:GetEffectiveScale() or 1
            cx, cy = cx / scale, cy / scale
            if self.lastMouseX and self.lastMouseY then
                local moved = math.abs(cx - self.lastMouseX) + math.abs(cy - self.lastMouseY)
                if moved > 6 then
                    local wx, wy = self:GetCenter()
                    if wx and wy then
                        local dx = cx - wx
                        local dy = cy - wy
                        local dist = math.sqrt(dx * dx + dy * dy)
                        if dist > 26 then
                            local sector = StickVectorToSector(dx, dy, 1.0, 0.1, activeSelectedSlot)
                            if sector ~= activeSelectedSlot then
                                SetWheelSelection(sector, false)
                            end
                        elseif dist < 20 and activeSelectedSlot ~= 0 then
                            SetWheelSelection(0, false)
                        end
                    end
                    self.lastMouseX, self.lastMouseY = cx, cy
                end
            else
                self.lastMouseX, self.lastMouseY = cx, cy
            end
        end
    end)

    wheelFrame:SetScript("OnHide", function(self)
        if self.EnableGamePadStick then
            pcall(self.EnableGamePadStick, self, false)
        end
        RestoreGamePadControls()
        self.lastMouseX = nil
        self.lastMouseY = nil
    end)

    return wheelFrame
end

------------------------------------------------------------------------
-- Secure Handler Control Frame & Trigger Buttons (Hold -> Aim -> Release)
------------------------------------------------------------------------

-- Restricted-environment OnClick wrapper snippet for every SCARadialTrigger<N> button!
-- Supports:
--   1. Hold-Release mode (button == "LeftButton"):
--      - down == true  -> opens wheel, sets temporary stick-axis bindings, suppresses action (returns false)
--      - down == false -> clears bindings, closes wheel, returns chosen slot ("slot1".."slot8" or "center") to cast!
--   2. Macro-Toggle mode (button == "macro"):
--      - First press  -> opens wheel, binds A/R3 to confirm, B/ESC to cancel, stick axes to aim, returns false
--      - Second press -> closes wheel and casts chosen slot!
--   3. Confirm/Cancel/Aim virtual clicks while open (100% combat-safe!):
--      - "aimU"/"aimD"/"aimL"/"aimR" -> updates 8-way stick direction inside RestrictedEnvironment!
--      - "confirm" -> closes wheel and casts chosen slot!
--      - "cancel"  -> closes wheel and cancels!
local TRIGGER_PRECLICK_SNIPPET = [=[
    local radialID = self:GetAttribute("radial-id") or 0
    local isOpen = self:GetAttribute("is-open") == true

    -- Helper logic inlined (RestrictedEnvironment has no closures across calls)
    if button == "aimU" or button == "aimD" or button == "aimL" or button == "aimR" then
        if not isOpen then return false end
        local sx = self:GetAttribute("stick-x") or 0
        local sy = self:GetAttribute("stick-y") or 0

        if button == "aimU" then
            sy = down and 1 or (sy == 1 and 0 or sy)
        elseif button == "aimD" then
            sy = down and -1 or (sy == -1 and 0 or sy)
        elseif button == "aimR" then
            sx = down and 1 or (sx == 1 and 0 or sx)
        elseif button == "aimL" then
            sx = down and -1 or (sx == -1 and 0 or sx)
        end

        self:SetAttribute("stick-x", sx)
        self:SetAttribute("stick-y", sy)

        local slot = 0
        if sx == 0 and sy == 1 then slot = 1
        elseif sx == 1 and sy == 1 then slot = 2
        elseif sx == 1 and sy == 0 then slot = 3
        elseif sx == 1 and sy == -1 then slot = 4
        elseif sx == 0 and sy == -1 then slot = 5
        elseif sx == -1 and sy == -1 then slot = 6
        elseif sx == -1 and sy == 0 then slot = 7
        elseif sx == -1 and sy == 1 then slot = 8
        end

        -- In macro/stick-release mode, releasing the stick back to neutral casts the aimed slot immediately!
        -- Also triggers if ooc-releasing is true (stick collapsing to center) so a desynced axis can NEVER leave the wheel stuck open!
        local oocReleasing = (not PlayerInCombat()) and (self:GetAttribute("ooc-releasing") == true)
        if self:GetAttribute("toggle-mode") == true and (not down) and (slot == 0 or oocReleasing) then
            local lastAim = 0
            if not PlayerInCombat() then
                lastAim = self:GetAttribute("ooc-last-slot") or 0
            end
            if lastAim == 0 then
                local useCursor = (self:GetAttribute("gamepad-mode") == "CURSOR")
                if useCursor then
                    local mx, my = control:GetMousePosition()
                    local ox, oy = self:GetAttribute("open-mx"), self:GetAttribute("open-my")
                    local cw, ch = control:GetWidth(), control:GetHeight()
                    if mx and my and ox and oy and cw and ch then
                        local dx = (mx - ox) * cw
                        local dy = (my - oy) * ch
                        if (dx * dx + dy * dy) >= 576 then
                            local deg = math.deg(math.atan2(dx, dy))
                            if deg < 0 then deg = deg + 360 end
                            lastAim = (math.floor((deg + 22.5) / 45) % 8) + 1
                        end
                    end
                end
            end
            if lastAim == 0 then
                lastAim = self:GetAttribute("last-aim-slot") or 0
            end
            if lastAim >= 1 and lastAim <= 8 then
                self:SetAttribute("is-open", false)
                self:SetAttribute("toggle-mode", false)
                self:SetAttribute("secure-slot", 0)
                self:SetAttribute("last-aim-slot", 0)
                self:SetAttribute("stick-x", 0)
                self:SetAttribute("stick-y", 0)
                self:ClearBindings()
                control:CallMethod("OnRadialClose", radialID, lastAim)
                if self:GetAttribute("has-slot" .. lastAim) then
                    return "slot" .. lastAim
                end
                return false
            end
        end

        -- Only update last-aim-slot when pushing the stick (down == true) so releasing a diagonal
        -- (where one axis releases a few ms before the other) never overwrites the diagonal slot!
        if down and slot > 0 then
            self:SetAttribute("last-aim-slot", slot)
        end
        self:SetAttribute("secure-slot", slot)
        control:CallMethod("OnSecureAim", radialID, slot)
        return false
    end

    if button == "cancel" then
        if isOpen then
            self:SetAttribute("is-open", false)
            self:SetAttribute("toggle-mode", false)
            self:SetAttribute("secure-slot", 0)
            self:SetAttribute("last-aim-slot", 0)
            self:SetAttribute("stick-x", 0)
            self:SetAttribute("stick-y", 0)
            self:ClearBindings()
            control:CallMethod("OnRadialClose", radialID)
        end
        return false
    end

    if button == "macro" then
        if not isOpen then
            -- Opened via action bar macro: point Right Stick & release stick (or tap again) to cast!
            self:SetAttribute("is-open", true)
            self:SetAttribute("toggle-mode", true)
            self:SetAttribute("secure-slot", 0)
            self:SetAttribute("last-aim-slot", 0)
            self:SetAttribute("stick-x", 0)
            self:SetAttribute("stick-y", 0)

            local btnName = self:GetName()
            local stickPrefix = self:GetAttribute("stick-prefix") or "PADRSTICK"
            for m in ("NONE,SHIFT-,CTRL-,ALT-,CTRL-SHIFT-,ALT-SHIFT-,ALT-CTRL-"):gmatch("[^,]+") do
                local p = (m == "NONE") and "" or m
                self:SetBindingClick(true, p .. stickPrefix .. "UP", btnName, "aimU")
                self:SetBindingClick(true, p .. stickPrefix .. "DOWN", btnName, "aimD")
                self:SetBindingClick(true, p .. stickPrefix .. "LEFT", btnName, "aimL")
                self:SetBindingClick(true, p .. stickPrefix .. "RIGHT", btnName, "aimR")
            end
            self:SetBindingClick(true, "PAD2", btnName, "cancel")
            self:SetBindingClick(true, "ESCAPE", btnName, "cancel")

            control:CallMethod("OnRadialOpen", radialID, true)
            local ox, oy = control:GetMousePosition()
            self:SetAttribute("open-mx", ox or 0.5)
            self:SetAttribute("open-my", oy or 0.5)
            return false
        else
            -- Tapping the macro again casts the currently highlighted spell and closes
            local chosen = 0
            local useCursor = (self:GetAttribute("gamepad-mode") == "CURSOR")
            if useCursor then
                local mx, my = control:GetMousePosition()
                local ox, oy = self:GetAttribute("open-mx"), self:GetAttribute("open-my")
                local cw, ch = control:GetWidth(), control:GetHeight()
                if mx and my and ox and oy and cw and ch then
                    local dx = (mx - ox) * cw
                    local dy = (my - oy) * ch
                    if (dx * dx + dy * dy) >= 576 then
                        local deg = math.deg(math.atan2(dx, dy))
                        if deg < 0 then deg = deg + 360 end
                        chosen = (math.floor((deg + 22.5) / 45) % 8) + 1
                    end
                end
            else
                -- Out of combat: ALWAYS trust the exact 360-degree analog slot shown on screen first!
                chosen = self:GetAttribute("ooc-slot") or 0
                if chosen == 0 then
                    chosen = self:GetAttribute("ooc-last-slot") or 0
                end
            end
            if chosen == 0 then
                chosen = self:GetAttribute("secure-slot") or 0
            end
            self:SetAttribute("is-open", false)
            self:SetAttribute("toggle-mode", false)
            self:SetAttribute("secure-slot", 0)
            self:SetAttribute("last-aim-slot", 0)
            self:SetAttribute("stick-x", 0)
            self:SetAttribute("stick-y", 0)
            self:ClearBindings()
            control:CallMethod("OnRadialClose", radialID, chosen)

            if chosen >= 1 and chosen <= 8 and self:GetAttribute("has-slot" .. chosen) then
                return "slot" .. chosen
            elseif chosen == 0 and self:GetAttribute("has-center") then
                return "center"
            end
            return false
        end
    end

    -- Standard Hold-Release mode (direct controller keybind OR auto-bound action bar slot!)
    if down then
        self:SetAttribute("is-open", true)
        self:SetAttribute("toggle-mode", false)
        self:SetAttribute("secure-slot", 0)
        self:SetAttribute("last-aim-slot", 0)
        self:SetAttribute("stick-x", 0)
        self:SetAttribute("stick-y", 0)

        local btnName = self:GetName()
        local stickPrefix = self:GetAttribute("stick-prefix") or "PADRSTICK"
        local triggerKey = self:GetAttribute("trigger-key") or ""
        for m in ("NONE,SHIFT-,CTRL-,ALT-,CTRL-SHIFT-,ALT-SHIFT-,ALT-CTRL-"):gmatch("[^,]+") do
            local p = (m == "NONE") and "" or m
            self:SetBindingClick(true, p .. stickPrefix .. "UP", btnName, "aimU")
            self:SetBindingClick(true, p .. stickPrefix .. "DOWN", btnName, "aimD")
            self:SetBindingClick(true, p .. stickPrefix .. "LEFT", btnName, "aimL")
            self:SetBindingClick(true, p .. stickPrefix .. "RIGHT", btnName, "aimR")
        end
        if not triggerKey:find("PAD2") then
            self:SetBindingClick(true, "PAD2", btnName, "cancel")
        end
        self:SetBindingClick(true, "ESCAPE", btnName, "cancel")

        control:CallMethod("OnRadialOpen", radialID, false)
        local ox, oy = control:GetMousePosition()
        self:SetAttribute("open-mx", ox or 0.5)
        self:SetAttribute("open-my", oy or 0.5)
        return false
    else
        if not isOpen then
            return false
        end
        local chosen = 0
        local useCursor = (self:GetAttribute("gamepad-mode") == "CURSOR")
        if useCursor then
            local mx, my = control:GetMousePosition()
            local ox, oy = self:GetAttribute("open-mx"), self:GetAttribute("open-my")
            local cw, ch = control:GetWidth(), control:GetHeight()
            if mx and my and ox and oy and cw and ch then
                local dx = (mx - ox) * cw
                local dy = (my - oy) * ch
                if (dx * dx + dy * dy) >= 576 then
                    local deg = math.deg(math.atan2(dx, dy))
                    if deg < 0 then deg = deg + 360 end
                    chosen = (math.floor((deg + 22.5) / 45) % 8) + 1
                end
            end
        else
            -- Out of combat: ALWAYS trust the exact 360-degree analog slot shown on screen first!
            chosen = self:GetAttribute("ooc-slot") or 0
            if chosen == 0 then
                chosen = self:GetAttribute("ooc-last-slot") or 0
            end
        end
        if chosen == 0 then
            chosen = self:GetAttribute("secure-slot") or 0
        end

        self:SetAttribute("is-open", false)
        self:SetAttribute("toggle-mode", false)
        self:SetAttribute("secure-slot", 0)
        self:SetAttribute("last-aim-slot", 0)
        self:SetAttribute("stick-x", 0)
        self:SetAttribute("stick-y", 0)
        self:ClearBindings()
        control:CallMethod("OnRadialClose", radialID, chosen)

        if chosen >= 1 and chosen <= 8 and self:GetAttribute("has-slot" .. chosen) then
            return "slot" .. chosen
        elseif chosen == 0 and self:GetAttribute("has-center") then
            return "center"
        end
        return false
    end
]=]

local function EnsureSecureSystem()
    if secureControl then return end

    secureControl = CreateFrame("Frame", "SCARadialControl", UIParent, "SecureHandlerBaseTemplate")
    -- Keep secureControl full-screen and visible (non-interactive) so control:GetMousePosition()
    -- returns normalized 0..1 screen coordinates inside the RestrictedEnvironment during combat!
    secureControl:SetAllPoints(UIParent)
    secureControl:EnableMouse(false)
    secureControl:Show()

    directBindOwner = CreateFrame("Frame", "SCARadialDirectBindOwner", UIParent)
    slotBindOwner = CreateFrame("Frame", "SCARadialSlotBindOwner", UIParent)

    function secureControl:OnRadialOpen(radialID, isToggle)
        local radial = ns.GetRadialByID(radialID)
        if not radial then return end

        local wf = EnsureWheelFrame()
        local cfg = ns.db and ns.db.radials or {}
        local mode = (cfg.gamepadMode or "AUTO"):upper()
        -- Only hijack hardware cursor if user explicitly picks CURSOR mode;
        -- default AUTO/STICK keeps Left Stick running 100% uninterrupted in & out of combat!
        local useCursor = (mode == "CURSOR")

        -- Lock camera yaw/pitch speed while aiming Right Stick, without stopping Left Stick run
        AcquireGamePadControls(useCursor)

        wf:SetScale(cfg.scale or 1.0)
        wf:ClearAllPoints()
        wf:SetPoint("CENTER", UIParent, "CENTER", cfg.centerX or 0, cfg.centerY or 0)

        activeRadialID = radialID
        activeToggleMode = isToggle == true
        activeCursorMode = useCursor
        activeSelectedSlot = 0
        openTime = GetTime()
        lastStickEventTime = 0
        neutralSince = 0
        prevStickLen = 0
        peakStickLen = 0
        snapBackLockUntil = 0

        -- Snapshot starting cursor position (normalized 0..1) right after AcquireGamePadControls
        local mx, my = GetCursorPosition()
        local scale = (UIParent and UIParent:GetEffectiveScale()) or 1
        local uw = (UIParent and UIParent:GetWidth()) or 1920
        local uh = (UIParent and UIParent:GetHeight()) or 1080
        openCursorX = (mx and uw > 0) and ((mx / scale) / uw) or 0.5
        openCursorY = (my and uh > 0) and ((my / scale) / uh) or 0.5

        if not InCombatLockdown() then
            local btn = triggerButtons[radialID]
            if btn then
                btn:SetAttribute("ooc-slot", 0)
                btn:SetAttribute("ooc-last-slot", 0)
                btn:SetAttribute("ooc-releasing", false)
            end
        end

        PopulateWheelSlots(radial)
        SetWheelSelection(0, false)
        wf:Show()

        -- NOTE: Do NOT call wf:EnableGamePadStick(true) here — enabling OnGamePadStick on a
        -- visible frame swallows Right Stick input before PADRSTICKUP/DOWN/LEFT/RIGHT bindings
        -- can fire! Passive C_GamePad.GetDeviceMappedState() polling in OnUpdate reads 360-degree
        -- stick coordinates every frame without blocking stick release events.
        if ns.radialTrace then
            ns.AppendRadialLog(string.format("OPEN radial=%d toggle=%s cursor=%s combat=%s",
                tonumber(radialID) or 0, tostring(isToggle), tostring(useCursor), tostring(InCombatLockdown())))
        end

        -- Read immediate stick position in direct stick mode in case player already tilted the stick
        if not useCursor then
            local sx, sy, slen = PollStickFromMappedState(cfg.stick or "RIGHT")
            if sx and sy and slen then
                local sector = StickVectorToSector(sx, sy, slen, cfg.deadzone or 0.30, 0)
                if sector ~= 0 then
                    SetWheelSelection(sector, false)
                end
            end
        end
    end

    function secureControl:OnSecureAim(radialID, slot)
        if activeRadialID ~= radialID then return end
        if ns.radialTrace then
            ns.AppendRadialLog(string.format("SECURE_AIM radial=%d digitalSlot=%s oocSlot=%d",
                tonumber(radialID) or 0, tostring(slot), tonumber(activeSelectedSlot) or 0))
        end
        -- Drive visuals from digital 8-way stick axis events in combat, OR out of combat whenever
        -- analog polling hasn't recently detected stick movement (e.g., alternative controller mappings).
        if not activeCursorMode and (InCombatLockdown() or (GetTime() - lastStickEventTime) > 0.25) then
            SetWheelSelection(slot or 0, true)
            if not InCombatLockdown() and slot and slot >= 1 and slot <= OUTER_SLOTS then
                local btn = triggerButtons[radialID]
                if btn then
                    btn:SetAttribute("ooc-slot", slot)
                    btn:SetAttribute("ooc-last-slot", slot)
                end
            end
        end
    end

    function secureControl:OnRadialClose(radialID, chosenSlot)
        if activeRadialID and radialID and activeRadialID ~= radialID then
            return
        end
        if ns.radialTrace and chosenSlot ~= nil then
            local btn = triggerButtons[radialID]
            local suffix = (chosenSlot == 0) and "center" or ("slot" .. tostring(chosenSlot))
            local mt = btn and btn:GetAttribute("macrotext-" .. suffix) or "(none)"
            local msg = string.format("CLOSE radial=%d -> %s | macrotext=%s", tonumber(radialID) or 0, suffix, tostring(mt))
            ns.AppendRadialLog(msg)
            ns.Print(msg)
        end
        activeRadialID = nil
        activeToggleMode = false
        activeCursorMode = false
        activeSelectedSlot = 0
        RestoreGamePadControls()
        if wheelFrame then
            wheelFrame:Hide()
        end
    end

    -- Pre-create the pool of MAX_RADIALS secure action trigger buttons (out of combat at login)
    for id = 1, MAX_RADIALS do
        local btn = CreateFrame("Button", "SCARadialTrigger" .. id, UIParent, "SecureActionButtonTemplate")
        btn:Hide()
        btn:RegisterForClicks("AnyDown", "AnyUp")
        -- Critical for WoW 10.0+ / Forever: enables typerelease on KeyUp regardless of ActionButtonUseKeyDown!
        btn:SetAttribute("pressAndHoldAction", true)
        btn:SetAttribute("radial-id", id)
        btn:SetAttribute("is-open", false)
        btn:SetAttribute("ooc-slot", 0)
        btn:SetAttribute("secure-slot", 0)
        btn:SetAttribute("stick-x", 0)
        btn:SetAttribute("stick-y", 0)

        secureControl:WrapScript(btn, "OnClick", TRIGGER_PRECLICK_SNIPPET)
        triggerButtons[id] = btn
    end
end

-- Configure secure attributes on trigger button for a given radial (must be out of combat)
local function ConfigureTriggerButton(radial)
    if InCombatLockdown() or not radial then return end
    local btn = triggerButtons[radial.id]
    if not btn then return end

    local cfg = ns.db and ns.db.radials or {}
    local stickPrefix = (cfg.stick == "LEFT") and "PADLSTICK" or "PADRSTICK"
    btn:SetAttribute("stick-prefix", stickPrefix)
    btn:SetAttribute("gamepad-mode", (cfg.gamepadMode or "AUTO"):upper())
    btn:SetAttribute("trigger-key", radial.binding or "")

    for idx = 0, OUTER_SLOTS do
        local suffix = (idx == 0) and "center" or ("slot" .. idx)
        local hasAttr = (idx == 0) and "has-center" or ("has-slot" .. idx)
        local entry = radial.slots and radial.slots[idx] or nil

        -- Clear previous attributes cleanly
        btn:SetAttribute("type-" .. suffix, nil)
        btn:SetAttribute("typerelease-" .. suffix, nil)
        btn:SetAttribute("spell-" .. suffix, nil)
        btn:SetAttribute("item-" .. suffix, nil)
        btn:SetAttribute("macro-" .. suffix, nil)
        btn:SetAttribute("macrotext-" .. suffix, nil)
        btn:SetAttribute(hasAttr, false)

        if entry then
            local kind = entry.kind or "spell"
            if kind == "spell" then
                local sName = (entry.name and ns.RadialGetSpellInfo(entry.name)) or ns.RadialGetSpellInfo(entry.id) or entry.name
                if sName and sName ~= "" then
                    -- Use macrotext "/cast <name>" instead of raw type="spell" so held controller
                    -- trigger modifiers (Shift/Ctrl/Alt -> Focus/Self cast keys) never block self-buffs
                    -- like Lightning Shield, and multi-rank spells always cast highest rank!
                    btn:SetAttribute("type-" .. suffix, "macro")
                    btn:SetAttribute("typerelease-" .. suffix, "macro")
                    btn:SetAttribute("macrotext-" .. suffix, "/cast " .. sName)
                    btn:SetAttribute(hasAttr, true)
                end
            elseif kind == "item" or kind == "toy" then
                local iName = ns.RadialGetItemInfo(entry.id or entry.name) or entry.name
                local useVal = (entry.id and ("item:" .. tostring(entry.id))) or iName
                if useVal and useVal ~= "" then
                    btn:SetAttribute("type-" .. suffix, "macro")
                    btn:SetAttribute("typerelease-" .. suffix, "macro")
                    btn:SetAttribute("macrotext-" .. suffix, "/use " .. useVal)
                    btn:SetAttribute(hasAttr, true)
                end
            elseif kind == "macro" then
                local mName = entry.id or entry.name
                if mName and mName ~= "" then
                    btn:SetAttribute("type-" .. suffix, "macro")
                    btn:SetAttribute("typerelease-" .. suffix, "macro")
                    btn:SetAttribute("macro-" .. suffix, mName)
                    btn:SetAttribute(hasAttr, true)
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

    -- Always enable GamePadStickAxisButtons=1 whenever radials are enabled so Right Stick
    -- release-to-cast works reliably on every device (even if an older SavedVariables had false)
    if cfg.enabled ~= false then
        cfg.inCombatStickButtons = true
        SafeSetCVar("GamePadStickAxisButtons", "1")
    end

    if directBindOwner then
        ClearOverrideBindings(directBindOwner)
    end

    -- Clear all trigger buttons first
    for id = 1, MAX_RADIALS do
        local btn = triggerButtons[id]
        if btn then
            btn:SetAttribute("has-center", false)
            for s = 1, OUTER_SLOTS do
                btn:SetAttribute("has-slot" .. s, false)
            end
        end
    end

    if cfg.enabled == false then
        ns.ScanActionBarRadials()
        return
    end

    local list = ns.GetRadialsList()
    for _, radial in ipairs(list) do
        -- Clear any legacy direct keybinds so action bar macros own all controller hotkeys cleanly
        radial.binding = nil
        ConfigureTriggerButton(radial)

        -- Keep existing macro icon/tooltip fresh, and rename/create SCARad<id> automatically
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
    if activeRadialID == radialID and wheelFrame and wheelFrame:IsShown() then
        local btn = triggerButtons[radialID]
        if btn then
            ClearOverrideBindings(btn)
            btn:SetAttribute("is-open", false)
            btn:SetAttribute("toggle-mode", false)
        end
        secureControl:OnRadialClose(radialID)
        return
    end
    secureControl:OnRadialOpen(radialID, true)
    -- Bind stick axes + B/ESC temporarily for test wheel preview
    local btn = triggerButtons[radialID]
    if btn then
        local stickPrefix = (ns.db and ns.db.radials and ns.db.radials.stick == "LEFT") and "PADLSTICK" or "PADRSTICK"
        SetOverrideBindingClick(btn, true, stickPrefix .. "UP", btn:GetName(), "aimU")
        SetOverrideBindingClick(btn, true, stickPrefix .. "DOWN", btn:GetName(), "aimD")
        SetOverrideBindingClick(btn, true, stickPrefix .. "LEFT", btn:GetName(), "aimL")
        SetOverrideBindingClick(btn, true, stickPrefix .. "RIGHT", btn:GetName(), "aimR")
        SetOverrideBindingClick(btn, true, "PAD2", btn:GetName(), "cancel")
        SetOverrideBindingClick(btn, true, "ESCAPE", btn:GetName(), "cancel")
        btn:SetAttribute("is-open", true)
        btn:SetAttribute("toggle-mode", true)
        btn:SetAttribute("last-aim-slot", 0)
    end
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
        local btn = triggerButtons[r.id]
        for idx = 0, OUTER_SLOTS do
            local e = r.slots and r.slots[idx]
            if e then
                local suf = (idx == 0) and "center" or ("slot" .. idx)
                local mt = btn and btn:GetAttribute("macrotext-" .. suf) or btn and btn:GetAttribute("macro-" .. suf) or "(unset)"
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

    -- Auto-load committed class presets on fresh characters (e.g. first login on Steam Deck via WoWDeck)
    ns.charDB = ns.charDB or ns.GetCharDB()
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
    ev:RegisterEvent("SPELLS_CHANGED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")

    local scanQueued = false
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

    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            if pendingCombatSync then
                ns.SyncAllRadials()
            else
                QueueScan()
            end
        elseif event == "SPELLS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
            ns.SyncAllRadials()
        else
            QueueScan()
        end
    end)

    ns.SyncAllRadials()
end
