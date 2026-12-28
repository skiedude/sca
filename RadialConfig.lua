local addonName, ns = ...

local FONT_FACE = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local DEFAULT_ICON = 134400
local OUTER_SLOTS = 8
local EDITOR_WHEEL_DIAMETER = 248
local EDITOR_RING_RADIUS = 82
local EDITOR_SLOT_SIZE = 44

local configFrame
local spellPickerFrame
local selectedRadialID = nil
local selectedSlotIndex = 1
local dragSourceSlot = nil
local savedEditorFreeLook = nil
local lastStickNavTime = 0
local focusedNode = nil
local navFocusBox = nil

local function AcquireEditorGamePad()
    local flFn = IsGamePadFreelookEnabled or IsGamePadFreeLookEnabled
    if flFn and savedEditorFreeLook == nil then
        local ok, v = pcall(flFn)
        savedEditorFreeLook = ok and (v and true or false) or false
    end
    if SetGamePadFreeLook then pcall(SetGamePadFreeLook, false) end
end

local function RestoreEditorGamePad()
    if savedEditorFreeLook ~= nil then
        if SetGamePadFreeLook then pcall(SetGamePadFreeLook, savedEditorFreeLook) end
        savedEditorFreeLook = nil
    end
end

------------------------------------------------------------------------
-- UI Primitives (Zero external texture/backdrop dependency)
------------------------------------------------------------------------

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

local function CreateFlatButton(parent, width, height, text)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, height)

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.16, 0.16, 0.20, 0.95)
    btn.bg = bg

    local border = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.45, 0.40, 0.25, 0.85)
    btn.border = border

    local label = btn:CreateFontString(nil, "OVERLAY")
    label:SetFont(FONT_FACE, 11, "OUTLINE")
    label:SetPoint("CENTER", btn, "CENTER", 0, 0)
    label:SetText(text or "")
    label:SetTextColor(0.95, 0.92, 0.82, 1)
    btn.label = label

    btn:SetScript("OnEnter", function(self)
        if self:IsEnabled() then
            self.bg:SetColorTexture(0.24, 0.23, 0.28, 1.0)
            self.border:SetColorTexture(0.95, 0.80, 0.30, 1.0)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if self.activeHighlight then
            self.bg:SetColorTexture(0.28, 0.22, 0.10, 1.0)
            self.border:SetColorTexture(1.0, 0.84, 0.24, 1.0)
        else
            self.bg:SetColorTexture(0.16, 0.16, 0.20, 0.95)
            self.border:SetColorTexture(0.45, 0.40, 0.25, 0.85)
        end
    end)

    return btn
end

local function CreateFlatCheckbox(parent, labelText, tooltipText, onChange)
    local cb = CreateFrame("Button", nil, parent)
    cb:SetSize(16, 16)

    local box = cb:CreateTexture(nil, "BACKGROUND")
    box:SetAllPoints()
    box:SetColorTexture(0.10, 0.10, 0.12, 1)

    local border = cb:CreateTexture(nil, "BACKGROUND", nil, -1)
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.55, 0.48, 0.28, 0.9)

    local check = cb:CreateTexture(nil, "ARTWORK")
    check:SetPoint("TOPLEFT", 3, -3)
    check:SetPoint("BOTTOMRIGHT", -3, 3)
    check:SetColorTexture(1.0, 0.84, 0.20, 1)
    check:Hide()
    cb.check = check

    local lbl = cb:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(FONT_FACE, 11, "")
    lbl:SetPoint("LEFT", cb, "RIGHT", 6, 0)
    lbl:SetText(labelText)
    lbl:SetTextColor(0.88, 0.88, 0.90, 1)
    cb.label = lbl

    cb:SetHitRectInsets(0, -(lbl:GetStringWidth() + 10), -2, -2)

    function cb:SetChecked(val)
        self.checked = not not val
        if self.checked then
            self.check:Show()
        else
            self.check:Hide()
        end
    end

    cb:SetScript("OnClick", function(self)
        self:SetChecked(not self.checked)
        if onChange then
            onChange(self.checked)
        end
    end)

    if tooltipText then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(labelText, 1, 0.85, 0.2)
            GameTooltip:AddLine(tooltipText, 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end

    return cb
end

local function CreateCircleTex(parent, diameter, r, g, b, a, layer, sublevel)
    local tex = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 0)
    tex:SetSize(diameter, diameter)
    tex:SetPoint("CENTER", parent, "CENTER", 0, 0)
    tex:SetColorTexture(r, g, b, a or 1)
    ns.RadialApplyCircleMask(parent, tex)
    return tex
end

------------------------------------------------------------------------
-- Known Spells Collector (Spellbook + Pet Spellbook, multi-version safe)
------------------------------------------------------------------------

local function CollectKnownSpells()
    local results = {}
    local seen = {}

    local function AddSpell(name, spellID, icon, subText, isPet)
        if not name or name == "" then return end
        local key = name:lower()
        local entry = {
            kind = "spell",
            id = spellID,
            name = name,
            icon = icon or ns.RadialGetSpellTexture(spellID or name) or DEFAULT_ICON,
            subText = subText or (isPet and "Pet" or ""),
        }
        -- Overwrite earlier ranks so multi-rank Classic/Forever spells always keep the highest rank!
        if seen[key] then
            results[seen[key]] = entry
            return
        end
        table.insert(results, entry)
        seen[key] = #results
    end

    -- Modern C_SpellBook API (11.0+ / 12.0+ / Forever)
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo then
        local numLines = C_SpellBook.GetNumSpellBookSkillLines() or 0
        for line = 1, numLines do
            local lineInfo = C_SpellBook.GetSpellBookSkillLineInfo(line)
            if lineInfo and not lineInfo.isGuild then
                local offset = lineInfo.itemIndexOffset or 0
                local count = lineInfo.numSpellBookItems or 0
                for idx = offset + 1, offset + count do
                    local ok, itemInfo = pcall(C_SpellBook.GetSpellBookItemInfo, idx, Enum.SpellBookSpellBank.Player)
                    if ok and itemInfo and itemInfo.itemType == Enum.SpellBookItemType.Spell and not itemInfo.isPassive then
                        local sName = itemInfo.name
                        local sID = itemInfo.spellID or itemInfo.actionID
                        if not sName and sID then
                            sName = ns.RadialGetSpellInfo(sID)
                        end
                        AddSpell(sName, sID, itemInfo.iconID, lineInfo.name, false)
                    end
                end
            end
        end

        -- Pet spellbook
        if C_SpellBook.HasPetSpells then
            local okPet, numPet = pcall(C_SpellBook.HasPetSpells)
            if okPet and type(numPet) == "number" and numPet > 0 then
                for idx = 1, numPet do
                    local ok, itemInfo = pcall(C_SpellBook.GetSpellBookItemInfo, idx, Enum.SpellBookSpellBank.Pet)
                    if ok and itemInfo and not itemInfo.isPassive then
                        local sName = itemInfo.name
                        local sID = itemInfo.spellID or itemInfo.actionID
                        AddSpell(sName, sID, itemInfo.iconID, "Pet", true)
                    end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
        -- Classic / Legacy Spellbook API
        local numTabs = GetNumSpellTabs() or 0
        for tab = 1, numTabs do
            local tabName, _, offset, numSlots = GetSpellTabInfo(tab)
            if offset and numSlots then
                for idx = offset + 1, offset + numSlots do
                    local itemType, spellID = GetSpellBookItemInfo(idx, "spell")
                    if itemType == "SPELL" then
                        local isPassive = IsPassiveSpell and IsPassiveSpell(idx, "spell")
                        if not isPassive then
                            local sName = GetSpellBookItemName and GetSpellBookItemName(idx, "spell")
                            local sIcon = GetSpellBookItemTexture and GetSpellBookItemTexture(idx, "spell")
                            AddSpell(sName, spellID, sIcon, tabName, false)
                        end
                    end
                end
            end
        end
        if HasPetSpells then
            local numPet = HasPetSpells()
            if type(numPet) == "number" and numPet > 0 then
                for idx = 1, numPet do
                    local itemType, spellID = GetSpellBookItemInfo(idx, "pet")
                    if itemType == "SPELL" or itemType == "PETACTION" then
                        local sName = GetSpellBookItemName and GetSpellBookItemName(idx, "pet")
                        local sIcon = GetSpellBookItemTexture and GetSpellBookItemTexture(idx, "pet")
                        AddSpell(sName, spellID, sIcon, "Pet", true)
                    end
                end
            end
        end
    end

    table.sort(results, function(a, b)
        return a.name:lower() < b.name:lower()
    end)
    return results
end

local function SafeGetItemSpell(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemSpell then
        local ok, spellName = pcall(C_Item.GetItemSpell, itemID)
        if ok and spellName and spellName ~= "" then
            return spellName
        end
    elseif GetItemSpell then
        local ok, spellName = pcall(GetItemSpell, itemID)
        if ok and spellName and spellName ~= "" then
            return spellName
        end
    end
    return nil
end

local function SafeGetItemClassAndEquip(itemID)
    if not itemID then return nil, nil, nil, nil end
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, equipLoc, icon, classID, subClassID = pcall(C_Item.GetItemInfoInstant, itemID)
        if ok then
            return equipLoc, icon, classID, subClassID
        end
    elseif GetItemInfoInstant then
        local ok, _, _, _, equipLoc, icon, classID, subClassID = pcall(GetItemInfoInstant, itemID)
        if ok then
            return equipLoc, icon, classID, subClassID
        end
    end
    return nil, nil, nil, nil
end

local function SafeGetBagNumSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    elseif GetContainerNumSlots then
        return GetContainerNumSlots(bag) or 0
    end
    return 0
end

local function SafeGetBagSlotItemID(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info and info.itemID then
            return info.itemID, info.stackCount or 1, info.iconFileID
        end
        return nil
    elseif GetContainerItemID then
        local id = GetContainerItemID(bag, slot)
        if id then
            local tex, count = nil, 1
            if GetContainerItemInfo then
                tex, count = GetContainerItemInfo(bag, slot)
            end
            return id, count or 1, tex
        end
    end
    return nil
end

local function CollectUsableItems()
    local results = {}
    local byID = {}

    local function AddItem(itemID, priority, tag, count, hintIcon)
        if not itemID or itemID <= 0 then return end
        local existing = byID[itemID]
        if existing then
            existing.count = (existing.count or 0) + (count or 0)
            if priority < existing.priority then
                existing.priority = priority
                existing.tag = tag
            end
            return
        end

        local name, icon = ns.RadialGetItemInfo(itemID)
        local equipLoc, instantIcon = SafeGetItemClassAndEquip(itemID)
        icon = icon or hintIcon or instantIcon or DEFAULT_ICON
        if not name or name == "" then
            name = "Item #" .. tostring(itemID)
        end

        local entry = {
            kind = "item",
            id = itemID,
            name = name,
            icon = icon,
            priority = priority,
            tag = tag or "",
            subText = tag or (equipLoc or ""),
            count = count or 0,
        }
        byID[itemID] = entry
        table.insert(results, entry)
    end

    -- 1. Equipped Trinkets (slots 13 & 14) and any other equipped gear with an on-use effect
    if GetInventoryItemID then
        for invSlot = 1, 19 do
            local itemID = GetInventoryItemID("player", invSlot)
            if itemID and itemID > 0 then
                local isTrinket = (invSlot == 13 or invSlot == 14)
                local useSpell = SafeGetItemSpell(itemID)
                if isTrinket or useSpell then
                    local tag = isTrinket and "Trinket" or "Equipped"
                    local prio = isTrinket and 1 or 2
                    local invTex = GetInventoryItemTexture and GetInventoryItemTexture("player", invSlot) or nil
                    AddItem(itemID, prio, tag, 0, invTex)
                end
            end
        end
    end

    -- 2. Bag items: trinkets, consumables, hearthstone, bandages, potions, food/water, gadgets, mounts
    local maxBag = NUM_BAG_SLOTS or 4
    for bag = 0, maxBag do
        local numSlots = SafeGetBagNumSlots(bag)
        for slot = 1, numSlots do
            local itemID, stackCount, slotIcon = SafeGetBagSlotItemID(bag, slot)
            if itemID and itemID > 0 then
                local equipLoc, _, classID = SafeGetItemClassAndEquip(itemID)
                local useSpell = SafeGetItemSpell(itemID)
                local isTrinket = (equipLoc == "INVTYPE_TRINKET")
                local isConsumable = (classID == 0)
                if isTrinket then
                    AddItem(itemID, 2, "Bag Trinket", stackCount, slotIcon)
                elseif useSpell or isConsumable or itemID == 6948 then
                    AddItem(itemID, 3, isConsumable and "Consumable" or "Usable", stackCount, slotIcon)
                end
            end
        end
    end

    table.sort(results, function(a, b)
        if a.priority ~= b.priority then
            return a.priority < b.priority
        end
        return a.name:lower() < b.name:lower()
    end)

    return results
end

local function CollectMacros()
    local results = {}
    if not (GetNumMacros and GetMacroInfo) then return results end

    local numGlobal, numChar = GetNumMacros()
    local seen = {}

    local function AddRange(startIdx, endIdx, tag, prio)
        for idx = startIdx, endIdx do
            local mName, mIcon, mBody = GetMacroInfo(idx)
            if mName and mName ~= "" and not seen[mName] then
                -- Skip our own SCARad* radial trigger macros to avoid recursion
                local isOwnRadial = mName:match("^SCARad%d+$") or (type(mBody) == "string" and mBody:find("SCARadialTrigger", 1, true))
                if not isOwnRadial then
                    seen[mName] = true
                    table.insert(results, {
                        kind = "macro",
                        id = mName,
                        name = mName,
                        icon = mIcon or DEFAULT_ICON,
                        priority = prio,
                        tag = tag,
                        subText = tag,
                        body = mBody or "",
                    })
                end
            end
        end
    end

    AddRange(121, 120 + (numChar or 0), "Char", 1)
    AddRange(1, numGlobal or 0, "Global", 2)

    table.sort(results, function(a, b)
        if a.priority ~= b.priority then
            return a.priority < b.priority
        end
        return a.name:lower() < b.name:lower()
    end)

    return results
end

------------------------------------------------------------------------
-- Helper: Assign / Clear / Advance Slot
------------------------------------------------------------------------

local RefreshConfigUI -- forward declaration

local function GetCurrentRadial()
    local r = ns.GetRadialByID(selectedRadialID)
    if r then return r end
    local list = ns.GetRadialsList()
    if list[1] then
        selectedRadialID = list[1].id
        return list[1]
    end
    return nil
end

local function AdvanceToNextEmptySlot(radial)
    if not radial or not radial.slots then return end
    for step = 1, OUTER_SLOTS do
        local candidate = ((selectedSlotIndex - 1 + step) % OUTER_SLOTS) + 1
        if not radial.slots[candidate] then
            selectedSlotIndex = candidate
            return
        end
    end
    if not radial.slots[0] then
        selectedSlotIndex = 0
    end
end

local function AssignSlotEntry(slotIdx, entry, autoAdvance)
    local radial = GetCurrentRadial()
    if not radial then return end
    radial.slots = radial.slots or {}
    radial.slots[slotIdx] = entry
    if ns.MarkRadialModified then ns.MarkRadialModified(radial) end
    if autoAdvance and entry then
        AdvanceToNextEmptySlot(radial)
    end
    ns.SyncAllRadials()
    if RefreshConfigUI then
        RefreshConfigUI()
    end
end

-- Parse text input ("Mend Pet", "Hearthstone", "macro:MyMacro", or spell/item ID)
local function ResolveTypedEntry(rawText)
    local text = (rawText or ""):match("^%s*(.-)%s*$")
    if text == "" then return nil end

    -- Explicit macro prefix: "macro:Name"
    local macroArg = text:match("^[Mm]acro:%s*(.+)$")
    if macroArg then
        local mName, mIcon = GetMacroInfo and GetMacroInfo(macroArg)
        if mName then
            return { kind = "macro", id = mName, name = mName, icon = mIcon or DEFAULT_ICON }
        end
        return { kind = "macro", id = macroArg, name = macroArg, icon = DEFAULT_ICON }
    end

    -- Try spell first (by name or numeric ID)
    local num = tonumber(text)
    local sName, sIcon, sID = ns.RadialGetSpellInfo(num or text)
    if sName then
        return {
            kind = "spell",
            id = sID or num,
            name = sName,
            icon = sIcon or ns.RadialGetSpellTexture(sID or sName) or DEFAULT_ICON,
        }
    end

    -- Try macro by exact name
    if GetMacroInfo then
        local mName, mIcon = GetMacroInfo(text)
        if mName then
            return { kind = "macro", id = mName, name = mName, icon = mIcon or DEFAULT_ICON }
        end
    end

    -- Try item (in bags or item cache)
    local iName, iIcon, iID = ns.RadialGetItemInfo(num or text)
    if iName or iID then
        return {
            kind = "item",
            id = iID or num,
            name = iName or text,
            icon = iIcon or DEFAULT_ICON,
        }
    end

    -- Fallback: allow raw spell name so player can type spells even before learned/cached
    return {
        kind = "spell",
        id = nil,
        name = text,
        icon = DEFAULT_ICON,
    }
end

------------------------------------------------------------------------
-- Spells / Items / Macros Browser Popup
------------------------------------------------------------------------

local PICKER_TABS = {
    { key = "spells", label = "Spells", placeholder = "Filter spells..." },
    { key = "items",  label = "Items",  placeholder = "Filter trinkets & bag items..." },
    { key = "macros", label = "Macros", placeholder = "Filter macros..." },
}

local function EnsureSpellPickerFrame()
    if spellPickerFrame then return spellPickerFrame end

    local f = CreateFrame("Frame", "SCARadialSpellPicker", configFrame)
    f:SetSize(262, 460)
    f:SetPoint("TOPLEFT", configFrame, "TOPRIGHT", 6, 0)
    f:SetFrameStrata("DIALOG")
    f:Hide()
    CreatePanelBg(f, 0.07, 0.07, 0.09, 0.96, 0.55, 0.46, 0.24, 0.95)

    local title = f:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT_FACE, 13, "OUTLINE")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -10)
    title:SetText("Add to Radial")
    title:SetTextColor(1.0, 0.85, 0.25, 1)

    local closeBtn = CreateFlatButton(f, 20, 20, "X")
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    closeBtn:SetScript("OnClick", function() f:Hide() end)
    f.closeBtn = closeBtn

    local hint = f:CreateFontString(nil, "OVERLAY")
    hint:SetFont(FONT_FACE, 10, "")
    hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    hint:SetText("[A] Assign  |  [LB/RB] Tabs  |  [B] Back")
    hint:SetTextColor(0.68, 0.78, 0.88, 1)

    f.activeTab = "spells"
    f.tabButtons = {}

    local tabRow = CreateFrame("Frame", nil, f)
    tabRow:SetSize(242, 22)
    tabRow:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -6)

    local searchBox = CreateFrame("EditBox", nil, f)
    searchBox:SetSize(242, 22)
    searchBox:SetPoint("TOPLEFT", tabRow, "BOTTOMLEFT", 0, -6)
    searchBox:SetFont(FONT_FACE, 11, "")
    searchBox:SetAutoFocus(false)
    searchBox:SetTextInsets(6, 6, 2, 2)
    CreatePanelBg(searchBox, 0.03, 0.03, 0.04, 1, 0.4, 0.36, 0.24, 0.9)
    f.searchBox = searchBox

    local placeholder = searchBox:CreateFontString(nil, "OVERLAY")
    placeholder:SetFont(FONT_FACE, 11, "")
    placeholder:SetPoint("LEFT", searchBox, "LEFT", 6, 0)
    placeholder:SetText("Filter spells...")
    placeholder:SetTextColor(0.45, 0.45, 0.50, 1)

    local scroll = CreateFrame("ScrollFrame", "SCARadialSpellPickerScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", searchBox, "BOTTOMLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -26, 8)
    f.scroll = scroll

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(216, 1)
    scroll:SetScrollChild(content)
    f.content = content
    f.rows = {}
    f.filtered = {}
    f.selectedIndex = 1

    local function UpdatePickerHighlight(scrollIntoView)
        local count = #f.filtered
        if count == 0 then
            f.selectedIndex = 0
            return
        end
        if f.selectedIndex < 1 then f.selectedIndex = 1 end
        if f.selectedIndex > count then f.selectedIndex = count end

        for i = 1, count do
            local row = f.rows[i]
            if row then
                if i == f.selectedIndex then
                    row.bg:SetColorTexture(0.30, 0.25, 0.12, 0.98)
                    row.selBorder:Show()
                    row.text:SetTextColor(1.0, 0.92, 0.45, 1)
                else
                    row.bg:SetColorTexture(0.12, 0.12, 0.15, 0.85)
                    row.selBorder:Hide()
                    row.text:SetTextColor(0.92, 0.92, 0.95, 1)
                end
            end
        end

        if scrollIntoView and scroll.SetVerticalScroll then
            local rowH = 28
            local viewH = scroll:GetHeight() or 330
            local maxScroll = math.max(0, (count * rowH) - viewH)
            local targetTop = (f.selectedIndex - 1) * rowH
            local curScroll = scroll:GetVerticalScroll() or 0
            if targetTop < curScroll then
                scroll:SetVerticalScroll(math.max(0, targetTop))
            elseif (targetTop + rowH) > (curScroll + viewH) then
                scroll:SetVerticalScroll(math.min(maxScroll, targetTop + rowH - viewH))
            end
        end
    end

    function f:MoveSelection(delta)
        local count = #self.filtered
        if count == 0 then return end
        self.selectedIndex = math.max(1, math.min(count, (self.selectedIndex or 1) + delta))
        UpdatePickerHighlight(true)
    end

    function f:ConfirmSelection()
        local entry = self.filtered[self.selectedIndex]
        if not entry then return end
        AssignSlotEntry(selectedSlotIndex, {
            kind = entry.kind or "spell",
            id = entry.id,
            name = entry.name,
            icon = entry.icon,
        }, true)
    end

    local function UpdateTabVisuals()
        for _, tInfo in ipairs(PICKER_TABS) do
            local btn = f.tabButtons[tInfo.key]
            if btn then
                if f.activeTab == tInfo.key then
                    btn.bg:SetColorTexture(0.32, 0.27, 0.12, 0.98)
                    btn.label:SetTextColor(1.0, 0.92, 0.45, 1)
                    placeholder:SetText(tInfo.placeholder)
                else
                    btn.bg:SetColorTexture(0.13, 0.13, 0.16, 0.95)
                    btn.label:SetTextColor(0.80, 0.80, 0.85, 1)
                end
            end
        end
    end

    local function PopulatePicker()
        UpdateTabVisuals()

        local query = (searchBox:GetText() or ""):lower():match("^%s*(.-)%s*$")
        if query == "" then
            placeholder:Show()
        else
            placeholder:Hide()
        end

        local items
        if f.activeTab == "items" then
            items = CollectUsableItems()
        elseif f.activeTab == "macros" then
            items = CollectMacros()
        else
            items = CollectKnownSpells()
        end

        local filtered = {}
        for _, sp in ipairs(items) do
            if query == "" or sp.name:lower():find(query, 1, true)
                or (sp.subText and sp.subText:lower():find(query, 1, true))
                or (sp.tag and sp.tag:lower():find(query, 1, true)) then
                table.insert(filtered, sp)
            end
        end
        f.filtered = filtered
        f.selectedIndex = (#filtered > 0) and math.min(f.selectedIndex or 1, #filtered) or 0
        if f.selectedIndex == 0 and #filtered > 0 then
            f.selectedIndex = 1
        end

        for i, sp in ipairs(filtered) do
            local row = f.rows[i]
            if not row then
                row = CreateFrame("Button", nil, content)
                row:SetSize(216, 26)
                row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * 28)

                local rbg = row:CreateTexture(nil, "BACKGROUND")
                rbg:SetAllPoints()
                rbg:SetColorTexture(0.12, 0.12, 0.15, 0.85)
                row.bg = rbg

                local selBorder = row:CreateTexture(nil, "BACKGROUND", nil, -1)
                selBorder:SetPoint("TOPLEFT", -1, 1)
                selBorder:SetPoint("BOTTOMRIGHT", 1, -1)
                selBorder:SetColorTexture(1.0, 0.84, 0.25, 1.0)
                selBorder:Hide()
                row.selBorder = selBorder

                local ico = row:CreateTexture(nil, "ARTWORK")
                ico:SetSize(22, 22)
                ico:SetPoint("LEFT", row, "LEFT", 3, 0)
                ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                row.icon = ico

                local tagTxt = row:CreateFontString(nil, "OVERLAY")
                tagTxt:SetFont(FONT_FACE, 9, "")
                tagTxt:SetPoint("RIGHT", row, "RIGHT", -4, 0)
                tagTxt:SetJustifyH("RIGHT")
                tagTxt:SetTextColor(0.65, 0.78, 0.90, 0.95)
                row.tagText = tagTxt

                local txt = row:CreateFontString(nil, "OVERLAY")
                txt:SetFont(FONT_FACE, 11, "")
                txt:SetPoint("LEFT", ico, "RIGHT", 6, 0)
                txt:SetPoint("RIGHT", tagTxt, "LEFT", -4, 0)
                txt:SetJustifyH("LEFT")
                txt:SetWordWrap(false)
                row.text = txt

                row:SetScript("OnEnter", function(self)
                    f.selectedIndex = self.rowIndex or f.selectedIndex
                    UpdatePickerHighlight(false)
                    if self.spellData then
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        if self.spellData.kind == "item" and self.spellData.id then
                            if GameTooltip.SetItemByID then
                                GameTooltip:SetItemByID(self.spellData.id)
                            else
                                GameTooltip:SetText(self.spellData.name or "Item", 1, 1, 1)
                            end
                        elseif self.spellData.kind == "macro" then
                            GameTooltip:SetText(self.spellData.name or "Macro", 1, 0.85, 0.25)
                            if self.spellData.body and self.spellData.body ~= "" then
                                GameTooltip:AddLine(self.spellData.body, 0.82, 0.82, 0.86, true)
                            end
                        elseif self.spellData.id then
                            GameTooltip:SetSpellByID(self.spellData.id)
                        end
                        GameTooltip:Show()
                    end
                end)
                row:SetScript("OnLeave", function()
                    GameTooltip:Hide()
                end)
                row:SetScript("OnClick", function(self)
                    if not self.spellData then return end
                    AssignSlotEntry(selectedSlotIndex, {
                        kind = self.spellData.kind or "spell",
                        id = self.spellData.id,
                        name = self.spellData.name,
                        icon = self.spellData.icon,
                    }, true)
                end)

                f.rows[i] = row
            end

            row.rowIndex = i
            row.spellData = sp
            row.icon:SetTexture(sp.icon or DEFAULT_ICON)
            row.text:SetText(sp.name)

            local badge = ""
            if sp.kind == "item" then
                if sp.tag == "Trinket" or sp.tag == "Equipped" or sp.tag == "Bag Trinket" then
                    badge = sp.tag
                elseif sp.count and sp.count > 1 then
                    badge = "x" .. tostring(sp.count)
                elseif sp.tag and sp.tag ~= "" then
                    badge = sp.tag
                end
            elseif sp.kind == "macro" then
                badge = sp.tag or ""
            elseif sp.isPet then
                badge = "Pet"
            end
            row.tagText:SetText(badge)
            row:Show()
        end

        for i = #filtered + 1, #f.rows do
            f.rows[i]:Hide()
        end

        content:SetHeight(math.max(1, #filtered * 28))
        UpdatePickerHighlight(true)
    end

    function f:SetTab(tabKey)
        if not tabKey or self.activeTab == tabKey then return end
        self.activeTab = tabKey
        self.selectedIndex = 1
        if scroll.SetVerticalScroll then
            scroll:SetVerticalScroll(0)
        end
        PopulatePicker()
    end

    function f:CycleTab(delta)
        local curIdx = 1
        for i, tInfo in ipairs(PICKER_TABS) do
            if tInfo.key == self.activeTab then
                curIdx = i
                break
            end
        end
        local nextIdx = ((curIdx - 1 + delta) % #PICKER_TABS) + 1
        self:SetTab(PICKER_TABS[nextIdx].key)
    end

    local tabW = 78
    for i, tInfo in ipairs(PICKER_TABS) do
        local tb = CreateFlatButton(tabRow, tabW, 22, tInfo.label)
        tb:SetPoint("LEFT", tabRow, "LEFT", (i - 1) * (tabW + 4), 0)
        tb.label:SetFont(FONT_FACE, 10, "OUTLINE")
        tb:SetScript("OnClick", function()
            f:SetTab(tInfo.key)
        end)
        f.tabButtons[tInfo.key] = tb
    end

    searchBox:SetScript("OnTextChanged", PopulatePicker)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f:SetScript("OnShow", function()
        PopulatePicker()
        if RefreshConfigUI then RefreshConfigUI() end
    end)
    f:SetScript("OnHide", function()
        if RefreshConfigUI then RefreshConfigUI() end
    end)

    spellPickerFrame = f
    return f
end

------------------------------------------------------------------------
-- Main Radial Menu Editor Window (/ski radial)
------------------------------------------------------------------------

local function EnsureConfigFrame()
    if configFrame then return configFrame end

    local f = CreateFrame("Frame", "SCARadialConfigFrame", UIParent)
    f:SetSize(640, 500)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    CreatePanelBg(f, 0.06, 0.06, 0.08, 0.96, 0.62, 0.52, 0.26, 0.95)

    -- Allow closing with ESC
    if UISpecialFrames then
        table.insert(UISpecialFrames, "SCARadialConfigFrame")
    end

    -- Header Bar
    local headerBg = f:CreateTexture(nil, "BACKGROUND")
    headerBg:SetPoint("TOPLEFT", 1, -1)
    headerBg:SetPoint("TOPRIGHT", -1, -1)
    headerBg:SetHeight(32)
    headerBg:SetColorTexture(0.10, 0.10, 0.13, 0.98)

    local title = f:CreateFontString(nil, "OVERLAY")
    title:SetFont(FONT_FACE, 14, "OUTLINE")
    title:SetPoint("LEFT", headerBg, "LEFT", 12, 0)
    title:SetText("|cff00ccffSkiedude Custom Addon|r  Custom Controller Radials")

    local closeBtn = CreateFlatButton(f, 22, 22, "X")
    closeBtn:SetPoint("RIGHT", headerBg, "RIGHT", -6, 0)
    closeBtn:SetScript("OnClick", function() f:Hide() end)
    f.closeBtn = closeBtn

    --------------------------------------------------------------------
    -- Left Sidebar: Custom Radials List
    --------------------------------------------------------------------
    local leftPanel = CreateFrame("Frame", nil, f)
    leftPanel:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -42)
    leftPanel:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 82)
    leftPanel:SetWidth(182)
    CreatePanelBg(leftPanel, 0.04, 0.04, 0.06, 0.90, 0.32, 0.29, 0.19, 0.85)

    local listTitle = leftPanel:CreateFontString(nil, "OVERLAY")
    listTitle:SetFont(FONT_FACE, 11, "OUTLINE")
    listTitle:SetPoint("TOPLEFT", leftPanel, "TOPLEFT", 8, -8)
    listTitle:SetText("Your Radials")
    listTitle:SetTextColor(1.0, 0.85, 0.30, 1)

    local newBtn = CreateFlatButton(leftPanel, 82, 22, "+ New")
    newBtn:SetPoint("BOTTOMLEFT", leftPanel, "BOTTOMLEFT", 6, 6)
    newBtn:SetScript("OnClick", function()
        local r = ns.CreateNewRadial()
        if r then
            selectedRadialID = r.id
            selectedSlotIndex = 1
            RefreshConfigUI()
        end
    end)
    f.newBtn = newBtn

    local delBtn = CreateFlatButton(leftPanel, 82, 22, "Delete")
    delBtn:SetPoint("BOTTOMRIGHT", leftPanel, "BOTTOMRIGHT", -6, 6)
    delBtn:SetScript("OnClick", function()
        local r = GetCurrentRadial()
        if not r then return end
        ns.DeleteRadial(r.id)
        selectedRadialID = nil
        RefreshConfigUI()
    end)
    f.delBtn = delBtn

    local exportBtn = CreateFlatButton(leftPanel, 82, 22, "Export Lua")
    exportBtn.label:SetFont(FONT_FACE, 10, "OUTLINE")
    exportBtn:SetPoint("BOTTOMLEFT", leftPanel, "BOTTOMLEFT", 6, 32)
    exportBtn:SetScript("OnClick", function()
        if IsShiftKeyDown and IsShiftKeyDown() then
            local r = GetCurrentRadial()
            if r then
                ns.ExportRadialPresetsLua(r.id)
                return
            end
        end
        ns.ExportRadialPresetsLua()
    end)
    exportBtn:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(0.24, 0.23, 0.28, 1.0)
        self.border:SetColorTexture(0.95, 0.80, 0.30, 1.0)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Export Radial Presets (Lua)", 1, 0.85, 0.2)
        GameTooltip:AddLine("Click: Export ALL radials for this class as ready-to-paste Lua for Data.lua (Ctrl+C -> commit & push for Steam Deck).", 0.88, 0.88, 0.90, true)
        GameTooltip:AddLine("Shift-Click: Export only the currently selected radial.", 0.65, 0.90, 0.65, true)
        GameTooltip:Show()
    end)
    exportBtn:SetScript("OnLeave", function(self)
        self.bg:SetColorTexture(0.16, 0.16, 0.20, 0.95)
        self.border:SetColorTexture(0.45, 0.40, 0.25, 0.85)
        GameTooltip:Hide()
    end)
    f.exportBtn = exportBtn

    local loadPresetsBtn = CreateFlatButton(leftPanel, 82, 22, "Load Presets")
    loadPresetsBtn.label:SetFont(FONT_FACE, 10, "OUTLINE")
    loadPresetsBtn:SetPoint("BOTTOMRIGHT", leftPanel, "BOTTOMRIGHT", -6, 32)
    loadPresetsBtn:SetScript("OnClick", function()
        local overwrite = IsShiftKeyDown and IsShiftKeyDown() or false
        if ns.LoadClassRadialPresets then
            ns.LoadClassRadialPresets(overwrite, false)
            RefreshConfigUI()
        end
    end)
    loadPresetsBtn:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(0.24, 0.23, 0.28, 1.0)
        self.border:SetColorTexture(0.95, 0.80, 0.30, 1.0)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Load Class Presets from Data.lua", 1, 0.85, 0.2)
        GameTooltip:AddLine("Click: Adds any missing presets from Data.lua without overwriting your local edits.", 0.88, 0.88, 0.90, true)
        GameTooltip:AddLine("Shift-Click: Overwrite matching radial names with the repo presets.", 1.0, 0.75, 0.45, true)
        GameTooltip:Show()
    end)
    loadPresetsBtn:SetScript("OnLeave", function(self)
        self.bg:SetColorTexture(0.16, 0.16, 0.20, 0.95)
        self.border:SetColorTexture(0.45, 0.40, 0.25, 0.85)
        GameTooltip:Hide()
    end)
    f.loadPresetsBtn = loadPresetsBtn

    local listScroll = CreateFrame("ScrollFrame", "SCARadialListScroll", leftPanel, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", leftPanel, "TOPLEFT", 5, -26)
    listScroll:SetPoint("BOTTOMRIGHT", leftPanel, "BOTTOMRIGHT", -24, 60)

    local listContent = CreateFrame("Frame", nil, listScroll)
    listContent:SetSize(150, 1)
    listScroll:SetScrollChild(listContent)
    f.listContent = listContent
    f.listRows = {}

    --------------------------------------------------------------------
    -- Right Panel: Active Radial Visual Editor
    --------------------------------------------------------------------
    local rightPanel = CreateFrame("Frame", nil, f)
    rightPanel:SetPoint("TOPLEFT", leftPanel, "TOPRIGHT", 10, 0)
    rightPanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 82)
    CreatePanelBg(rightPanel, 0.04, 0.04, 0.06, 0.90, 0.32, 0.29, 0.19, 0.85)
    f.rightPanel = rightPanel

    -- Name Input
    local nameLbl = rightPanel:CreateFontString(nil, "OVERLAY")
    nameLbl:SetFont(FONT_FACE, 11, "")
    nameLbl:SetPoint("TOPLEFT", rightPanel, "TOPLEFT", 12, -12)
    nameLbl:SetText("Name:")
    nameLbl:SetTextColor(0.80, 0.80, 0.84, 1)

    local nameBox = CreateFrame("EditBox", nil, rightPanel)
    nameBox:SetSize(165, 22)
    nameBox:SetPoint("LEFT", nameLbl, "RIGHT", 6, 0)
    nameBox:SetFont(FONT_FACE, 12, "")
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(24)
    nameBox:SetTextInsets(6, 6, 2, 2)
    CreatePanelBg(nameBox, 0.09, 0.09, 0.11, 1, 0.45, 0.40, 0.24, 0.9)
    local function SaveRadialName(self)
        local r = GetCurrentRadial()
        if not r then return end
        local txt = (self:GetText() or ""):match("^%s*(.-)%s*$")
        if txt ~= "" and txt ~= r.name then
            r.name = txt
            if ns.MarkRadialModified then ns.MarkRadialModified(r) end
            ns.SyncAllRadials()
            RefreshConfigUI()
        end
    end
    nameBox:SetScript("OnEnterPressed", function(self) SaveRadialName(self); self:ClearFocus() end)
    nameBox:SetScript("OnEditFocusLost", SaveRadialName)
    nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    f.nameBox = nameBox

    -- Test Wheel button
    local testBtn = CreateFlatButton(rightPanel, 88, 22, "Test Wheel")
    testBtn:SetPoint("TOPRIGHT", rightPanel, "TOPRIGHT", -10, -9)
    testBtn:SetScript("OnClick", function()
        local r = GetCurrentRadial()
        if r then
            ns.TestOpenRadial(r.id)
        end
    end)
    f.testBtn = testBtn

    -- Action Bar & Spell Picker Controls Row
    local macroBtn = CreateFlatButton(rightPanel, 180, 24, "Put on Action Bar")
    macroBtn:SetPoint("TOPLEFT", nameLbl, "BOTTOMLEFT", 0, -10)
    macroBtn:SetScript("OnClick", function()
        local r = GetCurrentRadial()
        if r then
            ns.CreateOrUpdateRadialMacro(r, true)
            RefreshConfigUI()
        end
    end)
    macroBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Put on Controller Action Bar", 1, 0.85, 0.2)
        GameTooltip:AddLine("Creates/updates a macro for this radial and picks it up onto your cursor so you can drop it onto ANY slot on your controller action bar (e.g. RT+LT+D-Down or LT+D-Up).", 0.88, 0.88, 0.90, true)
        GameTooltip:Show()
    end)
    macroBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.macroBtn = macroBtn

    local browseBtn = CreateFlatButton(rightPanel, 116, 24, "Browse >>")
    browseBtn:SetPoint("LEFT", macroBtn, "RIGHT", 8, 0)
    browseBtn:SetScript("OnClick", function()
        local sp = EnsureSpellPickerFrame()
        if sp:IsShown() then
            sp:Hide()
        else
            sp:Show()
        end
    end)
    f.browseBtn = browseBtn

    -- Action Bar Status Line
    local bindStatus = rightPanel:CreateFontString(nil, "OVERLAY")
    bindStatus:SetFont(FONT_FACE, 10, "")
    bindStatus:SetPoint("TOPLEFT", macroBtn, "BOTTOMLEFT", 0, -5)
    bindStatus:SetPoint("RIGHT", rightPanel, "RIGHT", -10, 0)
    bindStatus:SetJustifyH("LEFT")
    bindStatus:SetTextColor(0.65, 0.82, 0.95, 1)
    f.bindStatus = bindStatus

    --------------------------------------------------------------------
    -- Interactive Visual Radial Wheel Preview (Drag & Drop + Click!)
    --------------------------------------------------------------------
    local previewWheel = CreateFrame("Frame", nil, rightPanel)
    previewWheel:SetSize(EDITOR_WHEEL_DIAMETER, EDITOR_WHEEL_DIAMETER)
    previewWheel:SetPoint("CENTER", rightPanel, "CENTER", 0, -14)

    CreateCircleTex(previewWheel, EDITOR_WHEEL_DIAMETER,     0.66, 0.56, 0.28, 0.95, "BACKGROUND", -5)
    CreateCircleTex(previewWheel, EDITOR_WHEEL_DIAMETER - 3, 0.07, 0.07, 0.08, 0.98, "BACKGROUND", -4)
    CreateCircleTex(previewWheel, EDITOR_WHEEL_DIAMETER - 6, 0.76, 0.65, 0.34, 0.95, "BACKGROUND", -3)
    CreateCircleTex(previewWheel, EDITOR_WHEEL_DIAMETER - 9, 0.07, 0.07, 0.09, 0.92, "BACKGROUND", -2)

    f.wheelSlots = {}

    local function CreateEditorSlot(slotIdx)
        local sb = CreateFrame("Button", nil, previewWheel)
        sb:SetSize(EDITOR_SLOT_SIZE + 6, EDITOR_SLOT_SIZE + 6)
        sb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        sb:RegisterForDrag("LeftButton")
        sb.slotIdx = slotIdx

        local glow = CreateCircleTex(sb, EDITOR_SLOT_SIZE + 12, 1.0, 0.85, 0.20, 0.0, "BACKGROUND", -2)
        sb.glow = glow

        local border = CreateCircleTex(sb, EDITOR_SLOT_SIZE + 4, 0.45, 0.40, 0.28, 0.95, "BACKGROUND", 0)
        sb.border = border

        local socket = CreateCircleTex(sb, EDITOR_SLOT_SIZE, 0.11, 0.11, 0.14, 0.92, "BORDER", 0)
        sb.socket = socket

        local ico = sb:CreateTexture(nil, "ARTWORK")
        ico:SetSize(EDITOR_SLOT_SIZE, EDITOR_SLOT_SIZE)
        ico:SetPoint("CENTER", sb, "CENTER", 0, 0)
        ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        ns.RadialApplyCircleMask(sb, ico)
        ico:Hide()
        sb.icon = ico

        local numText = sb:CreateFontString(nil, "OVERLAY")
        numText:SetFont(FONT_FACE, 10, "OUTLINE")
        numText:SetPoint("CENTER", sb, "CENTER", 0, 0)
        numText:SetText(slotIdx == 0 and "C" or tostring(slotIdx))
        numText:SetTextColor(0.55, 0.55, 0.62, 0.85)
        sb.numText = numText

        local function AcceptCursorDrop()
            local entry = ns.RadialEntryFromCursor()
            if entry then
                ClearCursor()
                AssignSlotEntry(slotIdx, entry, false)
                selectedSlotIndex = slotIdx
                RefreshConfigUI()
                return true
            end
            return false
        end

        sb:SetScript("OnReceiveDrag", function()
            if dragSourceSlot ~= nil then
                local r = GetCurrentRadial()
                if r and r.slots and dragSourceSlot ~= slotIdx then
                    local tmp = r.slots[slotIdx]
                    r.slots[slotIdx] = r.slots[dragSourceSlot]
                    r.slots[dragSourceSlot] = tmp
                    if ns.MarkRadialModified then ns.MarkRadialModified(r) end
                    dragSourceSlot = nil
                    selectedSlotIndex = slotIdx
                    ns.SyncAllRadials()
                    RefreshConfigUI()
                else
                    dragSourceSlot = nil
                end
                return
            end
            AcceptCursorDrop()
        end)

        sb:SetScript("OnDragStart", function()
            local r = GetCurrentRadial()
            if r and r.slots and r.slots[slotIdx] then
                dragSourceSlot = slotIdx
            end
        end)

        sb:SetScript("OnDragStop", function()
            -- If dropped onto another editor slot, OnReceiveDrag already handled it;
            -- check mouseover slot as fallback for smooth slot-to-slot swapping
            if dragSourceSlot ~= nil then
                for idx = 0, OUTER_SLOTS do
                    local target = f.wheelSlots[idx]
                    if target and target:IsMouseOver() and idx ~= dragSourceSlot then
                        local r = GetCurrentRadial()
                        if r and r.slots then
                            local tmp = r.slots[idx]
                            r.slots[idx] = r.slots[dragSourceSlot]
                            r.slots[dragSourceSlot] = tmp
                            if ns.MarkRadialModified then ns.MarkRadialModified(r) end
                            selectedSlotIndex = idx
                            ns.SyncAllRadials()
                            RefreshConfigUI()
                        end
                        break
                    end
                end
                dragSourceSlot = nil
            end
        end)

        sb:SetScript("OnClick", function(self, mouseBtn)
            if mouseBtn == "RightButton" then
                AssignSlotEntry(slotIdx, nil, false)
                return
            end
            if GetCursorInfo() then
                if AcceptCursorDrop() then
                    return
                end
            end
            selectedSlotIndex = slotIdx
            RefreshConfigUI()
        end)

        sb:SetScript("OnEnter", function(self)
            local r = GetCurrentRadial()
            local entry = r and r.slots and r.slots[slotIdx] or nil
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local dirLabel = ns.RADIAL_SLOT_LABELS[slotIdx] or ("Slot " .. slotIdx)
            if entry then
                local resolved = ns.RadialResolveEntry(entry)
                GameTooltip:SetText((resolved and resolved.name) or entry.name or "Unknown", 1, 0.85, 0.25)
                GameTooltip:AddLine("Position: " .. dirLabel .. " (" .. (entry.kind or "spell") .. ")", 0.75, 0.78, 0.84)
                GameTooltip:AddLine("Drag to rearrange  |  Right-Click to remove", 0.55, 0.90, 0.55)
            else
                GameTooltip:SetText(dirLabel .. " (Empty)", 0.85, 0.85, 0.88)
                if slotIdx == 0 then
                    GameTooltip:AddLine("Optional Center spell (casts if stick stays neutral; leave empty to Cancel in center).", 0.72, 0.72, 0.78, true)
                end
                GameTooltip:AddLine("Drag a spell/item/macro here, or click to select and add below.", 0.55, 0.90, 0.55, true)
            end
            GameTooltip:Show()
        end)
        sb:SetScript("OnLeave", function() GameTooltip:Hide() end)

        return sb
    end

    -- Position center + 8 outer editor slots
    local cSlot = CreateEditorSlot(0)
    cSlot:SetPoint("CENTER", previewWheel, "CENTER", 0, 0)
    f.wheelSlots[0] = cSlot

    for i = 1, OUTER_SLOTS do
        local sb = CreateEditorSlot(i)
        local rad = math.rad(ns.RADIAL_SLOT_ANGLES[i])
        sb:SetPoint("CENTER", previewWheel, "CENTER", math.sin(rad) * EDITOR_RING_RADIUS, math.cos(rad) * EDITOR_RING_RADIUS)
        f.wheelSlots[i] = sb
    end

    -- Quick Add Bar at bottom of Right Panel
    local slotLbl = rightPanel:CreateFontString(nil, "OVERLAY")
    slotLbl:SetFont(FONT_FACE, 10, "OUTLINE")
    slotLbl:SetPoint("BOTTOMLEFT", rightPanel, "BOTTOMLEFT", 12, 34)
    slotLbl:SetText("Selected Slot: Top — Drag spells onto wheel or type name:")
    slotLbl:SetTextColor(0.95, 0.86, 0.45, 1)
    f.slotLbl = slotLbl

    local addBox = CreateFrame("EditBox", nil, rightPanel)
    addBox:SetSize(250, 22)
    addBox:SetPoint("BOTTOMLEFT", rightPanel, "BOTTOMLEFT", 12, 8)
    addBox:SetFont(FONT_FACE, 11, "")
    addBox:SetAutoFocus(false)
    addBox:SetTextInsets(6, 6, 2, 2)
    CreatePanelBg(addBox, 0.09, 0.09, 0.11, 1, 0.45, 0.40, 0.24, 0.9)
    f.addBox = addBox

    local function CommitQuickAdd()
        local entry = ResolveTypedEntry(addBox:GetText())
        if entry then
            AssignSlotEntry(selectedSlotIndex, entry, true)
            addBox:SetText("")
            addBox:ClearFocus()
        end
    end

    addBox:SetScript("OnEnterPressed", CommitQuickAdd)
    addBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local addBtn = CreateFlatButton(rightPanel, 64, 22, "Add")
    addBtn:SetPoint("LEFT", addBox, "RIGHT", 6, 0)
    addBtn:SetScript("OnClick", CommitQuickAdd)
    f.addBtn = addBtn

    local clearSlotBtn = CreateFlatButton(rightPanel, 76, 22, "Clear Slot")
    clearSlotBtn:SetPoint("LEFT", addBtn, "RIGHT", 6, 0)
    clearSlotBtn:SetScript("OnClick", function()
        AssignSlotEntry(selectedSlotIndex, nil, false)
    end)
    f.clearSlotBtn = clearSlotBtn

    --------------------------------------------------------------------
    -- Bottom Settings Strip (Simple: Stick, Scale, Deadzone, AddOn Settings)
    --------------------------------------------------------------------
    local settingsPanel = CreateFrame("Frame", nil, f)
    settingsPanel:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 10)
    settingsPanel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
    settingsPanel:SetHeight(64)
    CreatePanelBg(settingsPanel, 0.04, 0.04, 0.06, 0.92, 0.32, 0.29, 0.19, 0.85)

    -- Row 1: Aim Stick, Scale, Deadzone, AddOn Settings shortcut
    local stickBtn = CreateFlatButton(settingsPanel, 126, 22, "Aim: Right Stick")
    stickBtn:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 8, -8)
    stickBtn:SetScript("OnClick", function()
        local cfg = ns.db.radials
        cfg.stick = (cfg.stick == "LEFT") and "RIGHT" or "LEFT"
        ns.SyncAllRadials()
        RefreshConfigUI()
    end)
    f.stickBtn = stickBtn

    local scaleLbl = settingsPanel:CreateFontString(nil, "OVERLAY")
    scaleLbl:SetFont(FONT_FACE, 11, "")
    scaleLbl:SetPoint("LEFT", stickBtn, "RIGHT", 14, 0)
    scaleLbl:SetText("Scale: 100%")
    scaleLbl:SetTextColor(0.88, 0.88, 0.90, 1)
    f.scaleLbl = scaleLbl

    local scaleMinus = CreateFlatButton(settingsPanel, 22, 20, "-")
    scaleMinus:SetPoint("LEFT", scaleLbl, "RIGHT", 6, 0)
    scaleMinus:SetScript("OnClick", function()
        local cfg = ns.db.radials
        cfg.scale = math.max(0.6, math.floor(((cfg.scale or 1.0) - 0.1) * 10 + 0.5) / 10)
        ns.SyncAllRadials()
        RefreshConfigUI()
    end)
    f.scaleMinus = scaleMinus

    local scalePlus = CreateFlatButton(settingsPanel, 22, 20, "+")
    scalePlus:SetPoint("LEFT", scaleMinus, "RIGHT", 3, 0)
    scalePlus:SetScript("OnClick", function()
        local cfg = ns.db.radials
        cfg.scale = math.min(1.6, math.floor(((cfg.scale or 1.0) + 0.1) * 10 + 0.5) / 10)
        ns.SyncAllRadials()
        RefreshConfigUI()
    end)
    f.scalePlus = scalePlus

    local dzLbl = settingsPanel:CreateFontString(nil, "OVERLAY")
    dzLbl:SetFont(FONT_FACE, 11, "")
    dzLbl:SetPoint("LEFT", scalePlus, "RIGHT", 14, 0)
    dzLbl:SetText("Deadzone: 30%")
    dzLbl:SetTextColor(0.88, 0.88, 0.90, 1)
    f.dzLbl = dzLbl

    local dzMinus = CreateFlatButton(settingsPanel, 22, 20, "-")
    dzMinus:SetPoint("LEFT", dzLbl, "RIGHT", 6, 0)
    dzMinus:SetScript("OnClick", function()
        local cfg = ns.db.radials
        cfg.deadzone = math.max(0.15, math.floor(((cfg.deadzone or 0.30) - 0.05) * 100 + 0.5) / 100)
        ns.SyncAllRadials()
        RefreshConfigUI()
    end)
    f.dzMinus = dzMinus

    local dzPlus = CreateFlatButton(settingsPanel, 22, 20, "+")
    dzPlus:SetPoint("LEFT", dzMinus, "RIGHT", 3, 0)
    dzPlus:SetScript("OnClick", function()
        local cfg = ns.db.radials
        cfg.deadzone = math.min(0.60, math.floor(((cfg.deadzone or 0.30) + 0.05) * 100 + 0.5) / 100)
        ns.SyncAllRadials()
        RefreshConfigUI()
    end)
    f.dzPlus = dzPlus

    local optsBtn = CreateFlatButton(settingsPanel, 112, 22, "AddOn Options")
    optsBtn:SetPoint("TOPRIGHT", settingsPanel, "TOPRIGHT", -8, -8)
    optsBtn:SetScript("OnClick", function()
        if ns.OpenSettingsPanel then
            ns.OpenSettingsPanel()
        end
    end)
    f.optsBtn = optsBtn

    -- Row 2: Simple instruction + Yellow Triangle toggle
    local cbTri = CreateFlatCheckbox(
        settingsPanel,
        "Yellow Bar Triangle",
        "Shows a yellow flyout triangle above action bar buttons holding your custom radial macros.",
        function(val)
            ns.db.radials.showTriangles = val
            ns.ScanActionBarRadials()
        end
    )
    cbTri:SetPoint("BOTTOMLEFT", settingsPanel, "BOTTOMLEFT", 10, 10)
    f.cbTri = cbTri

    local simpleTip = settingsPanel:CreateFontString(nil, "OVERLAY")
    simpleTip:SetFont(FONT_FACE, 10, "OUTLINE")
    simpleTip:SetPoint("LEFT", cbTri, "RIGHT", 132, 0)
    simpleTip:SetPoint("RIGHT", settingsPanel, "RIGHT", -8, 0)
    simpleTip:SetJustifyH("RIGHT")
    simpleTip:SetText("|cffffd84a[D-Pad]|r Move   |cffffd84a[A]|r Select / Click   |cffffd84a[X]|r Clear Slot   |cffffd84a[B]|r Back / Close")
    simpleTip:SetTextColor(0.82, 0.88, 0.95, 1)
    f.simpleTip = simpleTip

    --------------------------------------------------------------------
    -- Bright Cyan-Gold D-Pad Focus Indicator Frame
    --------------------------------------------------------------------
    navFocusBox = CreateFrame("Frame", "SCARadialNavFocusHighlight", f)
    navFocusBox:SetFrameStrata("DIALOG")
    navFocusBox:SetFrameLevel(f:GetFrameLevel() + 18)
    navFocusBox:Hide()

    local function MakeEdge(p1, p2, w, h)
        local t = navFocusBox:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(0.0, 0.90, 1.0, 0.98)
        t:SetPoint(p1, navFocusBox, p1, 0, 0)
        t:SetPoint(p2, navFocusBox, p2, 0, 0)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        return t
    end
    MakeEdge("TOPLEFT", "TOPRIGHT", nil, 2)
    MakeEdge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
    MakeEdge("TOPLEFT", "BOTTOMLEFT", 2, nil)
    MakeEdge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)

    --------------------------------------------------------------------
    -- Full-UI Spatial D-Pad Focus Navigation (Moves Across EVERY Control!)
    --------------------------------------------------------------------
    local function IsNodeUsable(w)
        if not w or not w:IsShown() or not w:IsVisible() then
            return false
        end
        if w.IsEnabled and not w:IsEnabled() then
            return false
        end
        return true
    end

    local function SetNavFocus(widget)
        if not widget or not IsNodeUsable(widget) then
            focusedNode = nil
            if navFocusBox then navFocusBox:Hide() end
            return
        end
        focusedNode = widget
        if navFocusBox then
            navFocusBox:ClearAllPoints()
            navFocusBox:SetPoint("TOPLEFT", widget, "TOPLEFT", -3, 3)
            navFocusBox:SetPoint("BOTTOMRIGHT", widget, "BOTTOMRIGHT", 3, -3)
            navFocusBox:SetFrameLevel((widget:GetFrameLevel() or 10) + 12)
            navFocusBox:Show()
        end
        -- Sync active wheel slot when focus lands on a wheel slot
        if type(widget.slotIdx) == "number" and widget.slotIdx ~= selectedSlotIndex then
            selectedSlotIndex = widget.slotIdx
            RefreshConfigUI()
        end
        -- Sync picker selection highlight when focus lands on a spell picker row
        if spellPickerFrame and spellPickerFrame:IsShown() and type(widget.rowIndex) == "number" and type(widget.spellData) == "table" then
            spellPickerFrame.selectedIndex = widget.rowIndex
            spellPickerFrame:MoveSelection(0)
        end
    end

    local function CollectNavNodes()
        local nodes = {}
        local function Add(w)
            if IsNodeUsable(w) then
                table.insert(nodes, w)
            end
        end

        -- Header & Sidebar
        Add(f.closeBtn)
        for _, row in ipairs(f.listRows) do
            Add(row)
        end
        Add(f.exportBtn)
        Add(f.loadPresetsBtn)
        Add(f.newBtn)
        Add(f.delBtn)

        -- Right Editor Panel controls
        Add(f.nameBox)
        Add(f.testBtn)
        Add(f.macroBtn)
        Add(f.browseBtn)
        for idx = 0, OUTER_SLOTS do
            Add(f.wheelSlots[idx])
        end
        Add(f.addBox)
        Add(f.addBtn)
        Add(f.clearSlotBtn)

        -- Bottom Settings Strip
        Add(f.stickBtn)
        Add(f.scaleMinus)
        Add(f.scalePlus)
        Add(f.dzMinus)
        Add(f.dzPlus)
        Add(f.optsBtn)
        Add(f.cbTri)

        -- Spells / Items / Macros Picker (when open)
        if spellPickerFrame and spellPickerFrame:IsShown() then
            Add(spellPickerFrame.closeBtn)
            if spellPickerFrame.tabButtons then
                for _, tInfo in ipairs(PICKER_TABS) do
                    Add(spellPickerFrame.tabButtons[tInfo.key])
                end
            end
            Add(spellPickerFrame.searchBox)
            -- Include the active row (or row 1) as the entry point into the scrollable list
            local idx = math.max(1, spellPickerFrame.selectedIndex or 1)
            local activeRow = spellPickerFrame.rows[idx] or spellPickerFrame.rows[1]
            Add(activeRow)
        end

        return nodes
    end

    local function MoveNavFocus(dir)
        -- Special smooth scrolling inside the Known Spells list
        if spellPickerFrame and spellPickerFrame:IsShown() and focusedNode and type(focusedNode.spellData) == "table" and type(focusedNode.rowIndex) == "number" then
            local curIdx = focusedNode.rowIndex
            if dir == "DOWN" then
                if curIdx < #spellPickerFrame.filtered then
                    spellPickerFrame:MoveSelection(1)
                    SetNavFocus(spellPickerFrame.rows[spellPickerFrame.selectedIndex])
                end
                return
            elseif dir == "UP" then
                if curIdx > 1 then
                    spellPickerFrame:MoveSelection(-1)
                    SetNavFocus(spellPickerFrame.rows[spellPickerFrame.selectedIndex])
                else
                    SetNavFocus(spellPickerFrame.searchBox)
                end
                return
            elseif dir == "LEFT" then
                SetNavFocus(f.browseBtn or f.wheelSlots[selectedSlotIndex])
                return
            end
        end

        -- Moving Down from the Spell Picker search box enters the spell list smoothly
        if spellPickerFrame and spellPickerFrame:IsShown() and focusedNode == spellPickerFrame.searchBox and dir == "DOWN" then
            local row = spellPickerFrame.rows[math.max(1, spellPickerFrame.selectedIndex or 1)] or spellPickerFrame.rows[1]
            if row and IsNodeUsable(row) then
                SetNavFocus(row)
                return
            end
        end

        local nodes = CollectNavNodes()
        if #nodes == 0 then return end

        if not focusedNode or not IsNodeUsable(focusedNode) then
            SetNavFocus(f.wheelSlots[selectedSlotIndex] or nodes[1])
            return
        end

        local fx, fy = focusedNode:GetCenter()
        if not fx or not fy then
            SetNavFocus(nodes[1])
            return
        end

        local bestNode = nil
        local bestScore = math.huge

        for _, candidate in ipairs(nodes) do
            if candidate ~= focusedNode then
                local cx, cy = candidate:GetCenter()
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
                            bestNode = candidate
                        end
                    end
                end
            end
        end

        if bestNode then
            SetNavFocus(bestNode)
        end
    end

    local function ActivateFocusedNode()
        if not focusedNode or not IsNodeUsable(focusedNode) then
            SetNavFocus(f.wheelSlots[selectedSlotIndex] or f.macroBtn)
            return
        end

        -- EditBox: focus for typing
        if focusedNode.GetObjectType and focusedNode:GetObjectType() == "EditBox" then
            focusedNode:SetFocus()
            return
        end

        -- Wheel Slot: select it and open Known Spells picker, jumping focus into the spell list
        if type(focusedNode.slotIdx) == "number" then
            selectedSlotIndex = focusedNode.slotIdx
            RefreshConfigUI()
            local sp = EnsureSpellPickerFrame()
            sp:Show()
            local row = sp.rows[math.max(1, sp.selectedIndex or 1)] or sp.rows[1]
            SetNavFocus(row or sp.searchBox)
            return
        end

        -- Spell Picker row: assign spell and keep focus on picker so user can fill multiple slots fast
        if type(focusedNode.spellData) == "table" and spellPickerFrame and spellPickerFrame:IsShown() then
            spellPickerFrame:ConfirmSelection()
            return
        end

        -- Standard button / checkbox / radial row: trigger its OnClick script
        local onClick = focusedNode.GetScript and focusedNode:GetScript("OnClick")
        if onClick then
            onClick(focusedNode, "LeftButton")
            if not IsNodeUsable(focusedNode) then
                SetNavFocus(f.wheelSlots[selectedSlotIndex] or f.newBtn)
            end
        end
    end

    f:SetScript("OnGamePadButtonDown", function(self, button)
        -- If typing in an EditBox, B exits text entry and Enter commits
        local activeEdit = nil
        if f.nameBox:HasFocus() then
            activeEdit = f.nameBox
        elseif f.addBox:HasFocus() then
            activeEdit = f.addBox
        elseif spellPickerFrame and spellPickerFrame.searchBox and spellPickerFrame.searchBox:HasFocus() then
            activeEdit = spellPickerFrame.searchBox
        end

        if activeEdit then
            if button == "PAD2" then
                activeEdit:ClearFocus()
            elseif button == "PAD1" then
                local onEnter = activeEdit:GetScript("OnEnterPressed")
                if onEnter then onEnter(activeEdit) else activeEdit:ClearFocus() end
            end
            return
        end

        -- Spatial D-Pad navigation across ALL UI elements
        if button == "PADDUP" then
            MoveNavFocus("UP")
        elseif button == "PADDDOWN" then
            MoveNavFocus("DOWN")
        elseif button == "PADDLEFT" then
            MoveNavFocus("LEFT")
        elseif button == "PADDRIGHT" then
            MoveNavFocus("RIGHT")
        elseif button == "PADLSHOULDER" and spellPickerFrame and spellPickerFrame:IsShown() then
            spellPickerFrame:CycleTab(-1)
            local row = spellPickerFrame.rows[math.max(1, spellPickerFrame.selectedIndex or 1)] or spellPickerFrame.rows[1]
            SetNavFocus(row or spellPickerFrame.searchBox)
        elseif button == "PADRSHOULDER" and spellPickerFrame and spellPickerFrame:IsShown() then
            spellPickerFrame:CycleTab(1)
            local row = spellPickerFrame.rows[math.max(1, spellPickerFrame.selectedIndex or 1)] or spellPickerFrame.rows[1]
            SetNavFocus(row or spellPickerFrame.searchBox)
        elseif button == "PADLTRIGGER" and spellPickerFrame and spellPickerFrame:IsShown() and focusedNode and type(focusedNode.spellData) == "table" then
            spellPickerFrame:MoveSelection(-8)
            SetNavFocus(spellPickerFrame.rows[spellPickerFrame.selectedIndex])
        elseif button == "PADRTRIGGER" and spellPickerFrame and spellPickerFrame:IsShown() and focusedNode and type(focusedNode.spellData) == "table" then
            spellPickerFrame:MoveSelection(8)
            SetNavFocus(spellPickerFrame.rows[spellPickerFrame.selectedIndex])
        elseif button == "PAD1" then
            ActivateFocusedNode()
        elseif button == "PAD3" then
            -- [X] Quick-clear the currently selected/focused radial slot
            AssignSlotEntry(selectedSlotIndex, nil, false)
        elseif button == "PAD2" then
            -- [B] Back out cleanly: close Spell Picker first, then close Editor
            if spellPickerFrame and spellPickerFrame:IsShown() then
                spellPickerFrame:Hide()
                SetNavFocus(f.wheelSlots[selectedSlotIndex] or f.browseBtn)
            else
                self:Hide()
            end
        end
    end)

    f:SetScript("OnGamePadStick", function(self, stick, x, y, len)
        local mag = type(len) == "number" and len or math.sqrt((x or 0)^2 + (y or 0)^2)
        if mag < 0.55 then return end

        local now = GetTime()
        if (now - lastStickNavTime) < 0.16 then return end
        lastStickNavTime = now

        -- Stick behaves just like D-Pad directional movement across the entire UI
        if math.abs(x or 0) > math.abs(y or 0) then
            MoveNavFocus((x or 0) > 0 and "RIGHT" or "LEFT")
        else
            MoveNavFocus((y or 0) > 0 and "UP" or "DOWN")
        end
    end)

    f:SetScript("OnShow", function(self)
        AcquireEditorGamePad()
        if self.EnableGamePadButton then
            pcall(self.EnableGamePadButton, self, true)
        end
        if self.EnableGamePadStick then
            pcall(self.EnableGamePadStick, self, true)
        end
        SetNavFocus(self.wheelSlots[selectedSlotIndex] or self.macroBtn)
    end)

    f:SetScript("OnHide", function(self)
        if navFocusBox then navFocusBox:Hide() end
        focusedNode = nil
        if self.EnableGamePadButton then
            pcall(self.EnableGamePadButton, self, false)
        end
        if self.EnableGamePadStick then
            pcall(self.EnableGamePadStick, self, false)
        end
        RestoreEditorGamePad()
        if spellPickerFrame then
            spellPickerFrame:Hide()
        end
    end)

    configFrame = f
    return f
end

------------------------------------------------------------------------
-- Refresh UI State
------------------------------------------------------------------------

RefreshConfigUI = function()
    if not configFrame then return end

    local list = ns.GetRadialsList()
    local current = GetCurrentRadial()
    local cfg = ns.db and ns.db.radials or {}

    -- 1. Left list rows
    for i, radial in ipairs(list) do
        local row = configFrame.listRows[i]
        if not row then
            row = CreateFrame("Button", nil, configFrame.listContent)
            row:SetSize(150, 34)
            row:SetPoint("TOPLEFT", configFrame.listContent, "TOPLEFT", 0, -(i - 1) * 37)

            local rbg = row:CreateTexture(nil, "BACKGROUND")
            rbg:SetAllPoints()
            row.bg = rbg

            local rborder = row:CreateTexture(nil, "BACKGROUND", nil, -1)
            rborder:SetPoint("TOPLEFT", -1, 1)
            rborder:SetPoint("BOTTOMRIGHT", 1, -1)
            row.border = rborder

            local ico = row:CreateTexture(nil, "ARTWORK")
            ico:SetSize(24, 24)
            ico:SetPoint("LEFT", row, "LEFT", 5, 0)
            ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            ns.RadialApplyCircleMask(row, ico)
            row.icon = ico

            local nameText = row:CreateFontString(nil, "OVERLAY")
            nameText:SetFont(FONT_FACE, 11, "OUTLINE")
            nameText:SetPoint("TOPLEFT", ico, "TOPRIGHT", 6, -1)
            nameText:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            nameText:SetJustifyH("LEFT")
            nameText:SetWordWrap(false)
            row.nameText = nameText

            local subText = row:CreateFontString(nil, "OVERLAY")
            subText:SetFont(FONT_FACE, 9, "")
            subText:SetPoint("BOTTOMLEFT", ico, "BOTTOMRIGHT", 6, 0)
            subText:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            subText:SetJustifyH("LEFT")
            subText:SetWordWrap(false)
            row.subText = subText

            row:SetScript("OnClick", function(self)
                selectedRadialID = self.radialID
                selectedSlotIndex = 1
                RefreshConfigUI()
            end)

            configFrame.listRows[i] = row
        end

        row.radialID = radial.id
        local isSel = (current and current.id == radial.id)
        if isSel then
            row.bg:SetColorTexture(0.24, 0.20, 0.10, 0.95)
            row.border:SetColorTexture(1.0, 0.84, 0.25, 1.0)
        else
            row.bg:SetColorTexture(0.11, 0.11, 0.14, 0.90)
            row.border:SetColorTexture(0.28, 0.26, 0.20, 0.70)
        end

        local primary = ns.GetRadialPrimaryEntry(radial)
        local resolved = primary and ns.RadialResolveEntry(primary) or nil
        row.icon:SetTexture((resolved and resolved.icon) or DEFAULT_ICON)
        row.nameText:SetText(radial.name or ("Radial " .. radial.id))
        row.nameText:SetTextColor(isSel and 1 or 0.90, isSel and 0.92 or 0.90, isSel and 0.55 or 0.92, 1)

        local count = ns.CountRadialSlots(radial)
        local barSlots = ns.GetDetectedRadialActionSlots(radial.id)
        local onBar = (barSlots and #barSlots > 0)
        row.subText:SetText(string.format("%d/9  %s", count, onBar and "On Action Bar" or (ns.GetRadialMacroName(radial) or "")))
        row.subText:SetTextColor(onBar and 0.55 or 0.65, onBar and 0.90 or 0.72, onBar and 0.65 or 0.78, 1)
        row:Show()
    end

    for i = #list + 1, #configFrame.listRows do
        configFrame.listRows[i]:Hide()
    end
    configFrame.listContent:SetHeight(math.max(1, #list * 37))

    -- 2. Right Editor Panel
    if current then
        configFrame.delBtn:Enable()
        configFrame.testBtn:Enable()
        configFrame.macroBtn:Enable()
        if configFrame.nameBox.SetEnabled then
            configFrame.nameBox:SetEnabled(true)
        else
            configFrame.nameBox:EnableMouse(true)
        end
        if not configFrame.nameBox:HasFocus() then
            configFrame.nameBox:SetText(current.name or "")
        end

        local macroName = ns.GetRadialMacroName(current) or ("SCARad" .. current.id)
        local barSlots = ns.GetDetectedRadialActionSlots(current.id)
        if barSlots and #barSlots > 0 then
            configFrame.bindStatus:SetText("Macro |cff55ff55" .. macroName .. "|r active on your action bar — press bar combo, flick & release Right Stick.")
        else
            configFrame.bindStatus:SetText("Click 'Put on Action Bar' to pick up macro |cffffff00" .. macroName .. "|r and drop it onto any controller bar slot.")
        end

        -- Update 8+1 visual slots
        for idx = 0, OUTER_SLOTS do
            local sb = configFrame.wheelSlots[idx]
            local entry = current.slots and current.slots[idx] or nil
            local isSelected = (idx == selectedSlotIndex)

            if entry then
                local resolved = ns.RadialResolveEntry(entry)
                sb.icon:SetTexture((resolved and resolved.icon) or DEFAULT_ICON)
                sb.icon:Show()
                sb.numText:Hide()
            else
                sb.icon:Hide()
                sb.numText:Show()
            end

            if isSelected then
                sb.border:SetColorTexture(1.0, 0.85, 0.22, 1.0)
                sb.glow:SetColorTexture(1.0, 0.84, 0.18, 0.45)
            else
                if entry then
                    sb.border:SetColorTexture(0.60, 0.52, 0.34, 0.95)
                else
                    sb.border:SetColorTexture(0.32, 0.32, 0.36, 0.85)
                end
                sb.glow:SetColorTexture(1.0, 0.84, 0.18, 0.0)
            end
        end

        local selDir = ns.RADIAL_SLOT_LABELS[selectedSlotIndex] or ("Slot " .. selectedSlotIndex)
        local selEntry = current.slots and current.slots[selectedSlotIndex]
        local selName = selEntry and (" [" .. (selEntry.name or "Filled") .. "]") or " [Empty]"
        configFrame.slotLbl:SetText("Slot: " .. selDir .. selName .. " — Drag onto wheel or type spell/item:")
    else
        configFrame.delBtn:Disable()
        configFrame.testBtn:Disable()
        configFrame.macroBtn:Disable()
        configFrame.nameBox:SetText("")
        if configFrame.nameBox.SetEnabled then
            configFrame.nameBox:SetEnabled(false)
        else
            configFrame.nameBox:EnableMouse(false)
        end
        configFrame.bindStatus:SetText("Click '+ New' on the left to create your first custom radial menu!")
        for idx = 0, OUTER_SLOTS do
            local sb = configFrame.wheelSlots[idx]
            sb.icon:Hide()
            sb.numText:Show()
            sb.border:SetColorTexture(0.28, 0.28, 0.32, 0.70)
            sb.glow:SetColorTexture(1.0, 0.84, 0.18, 0.0)
        end
    end

    -- 3. Bottom settings bar
    configFrame.stickBtn.label:SetText("Aim: " .. ((cfg.stick == "LEFT") and "Left Stick" or "Right Stick"))
    configFrame.scaleLbl:SetText(string.format("Scale: %d%%", math.floor((cfg.scale or 1.0) * 100 + 0.5)))
    configFrame.dzLbl:SetText(string.format("Deadzone: %d%%", math.floor((cfg.deadzone or 0.30) * 100 + 0.5)))
    configFrame.cbTri:SetChecked(cfg.showTriangles ~= false)
    if configFrame.simpleTip then
        if spellPickerFrame and spellPickerFrame:IsShown() then
            configFrame.simpleTip:SetText("|cffffd84a[D-Pad]|r Move / Scroll   |cffffd84a[LB/RB]|r Page   |cffffd84a[A]|r Assign   |cffffd84a[B]|r Back")
        else
            configFrame.simpleTip:SetText("|cffffd84a[D-Pad]|r Move   |cffffd84a[A]|r Select / Click   |cffffd84a[X]|r Clear Slot   |cffffd84a[B]|r Back / Close")
        end
    end
end

function ns.RefreshRadialConfigUI()
    if configFrame and configFrame:IsShown() then
        RefreshConfigUI()
    end
end

function ns.GetSelectedRadialID()
    return selectedRadialID
end

function ns.ToggleRadialConfig()
    local f = EnsureConfigFrame()
    if f:IsShown() then
        f:Hide()
        return
    end

    -- Auto-create a starter custom radial if the character doesn't have any yet
    local list = ns.GetRadialsList()
    if #list == 0 then
        local starter = ns.CreateNewRadial("My Radial 1")
        if starter then
            selectedRadialID = starter.id
            selectedSlotIndex = 1
        end
    end

    if ns.ScanActionBarRadials then
        local ok, err = pcall(ns.ScanActionBarRadials)
        if not ok then
            ns.Print("|cffff5555Radial bar scan warning:|r " .. tostring(err))
        end
    end
    RefreshConfigUI()
    f:Show()
end

ns.CollectKnownSpells = CollectKnownSpells
