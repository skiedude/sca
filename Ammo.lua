local addonName, ns = ...

local ammoFrame
local DEFAULT_ARROW_ICON = 132382 -- Interface\Icons\INV_Misc_Ammo_Arrow_01
local DEFAULT_BAG_ICON = 133633   -- Interface\Icons\INV_Misc_Bag_08

-- Helper to get instant item classification safely across client builds
local function SafeGetItemInfoInstant(item)
    if not item then return nil end
    if C_Item and C_Item.GetItemInfoInstant then
        return C_Item.GetItemInfoInstant(item)
    elseif GetItemInfoInstant then
        return GetItemInfoInstant(item)
    end
    return nil
end

-- Helper to get item name safely
local function SafeGetItemName(item)
    if not item then return nil end
    if C_Item and C_Item.GetItemNameByID then
        local name = C_Item.GetItemNameByID(item)
        if name then return name end
    end
    if C_Item and C_Item.GetItemInfo then
        local name = C_Item.GetItemInfo(item)
        if name then return name end
    end
    if GetItemInfo then
        local name = GetItemInfo(item)
        if name then return name end
    end
    return nil
end

-- Helper to query container num slots
local function SafeGetContainerNumSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    elseif GetContainerNumSlots then
        return GetContainerNumSlots(bag) or 0
    end
    return 0
end

-- Helper to query container free slots and bag family
local function SafeGetContainerFreeSlots(bag)
    if C_Container and C_Container.GetContainerNumFreeSlots then
        local numFree, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
        return numFree or 0, bagFamily or 0
    elseif GetContainerNumFreeSlots then
        local numFree, bagFamily = GetContainerNumFreeSlots(bag)
        return numFree or 0, bagFamily or 0
    end
    return nil, 0
end

-- Helper to query container slot info
local function SafeGetContainerSlotInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then
            return info.itemID, info.hyperlink, info.stackCount or 1, info.iconFileID
        end
    elseif GetContainerItemInfo then
        local icon, itemCount, _, _, _, _, itemLink, _, _, itemID = GetContainerItemInfo(bag, slot)
        if itemLink or itemID then
            return itemID, itemLink, itemCount or 1, icon
        end
    end
    return nil
end

-- Determine if an equipped bag is a Quiver or Ammo Pouch (so we don't count its free slots)
local function IsQuiverOrAmmoBag(bag, bagFamily)
    if bag == 0 then return false end -- Backpack is always a normal bag

    -- 1. Check bagFamily bitmask (1 = Arrows, 2 = Bullets)
    if type(bagFamily) == "number" and (bagFamily == 1 or bagFamily == 2 or bagFamily == 3) then
        return true
    end

    -- 2. Check the bag's item classification via inventory slot
    local invSlot = nil
    if C_Container and C_Container.ContainerIDToInventoryID then
        invSlot = C_Container.ContainerIDToInventoryID(bag)
    elseif ContainerIDToInventoryID then
        invSlot = ContainerIDToInventoryID(bag)
    else
        invSlot = 19 + bag -- Standard InventorySlotId for Bag 1..4 is 20..23
    end

    if invSlot then
        local bagItemID = GetInventoryItemID and GetInventoryItemID("player", invSlot)
        local bagLink = GetInventoryItemLink and GetInventoryItemLink("player", invSlot)
        local query = bagItemID or bagLink
        if query then
            local _, itemType, itemSubType, _, _, classID, _ = SafeGetItemInfoInstant(query)
            -- classID 11 = Quiver (subClassID 2 = Quiver, 3 = Ammo Pouch)
            if classID == 11 then
                return true
            end
            if itemType == "Quiver" or itemSubType == "Quiver" or itemSubType == "Ammo Pouch" then
                return true
            end
            local bagName = SafeGetItemName(bagLink or bagItemID)
            if bagName then
                local lower = bagName:lower()
                if lower:find("quiver") or lower:find("ammo") or lower:find("bandolier") or lower:find("shot pouch") then
                    return true
                end
            end
        end
    end

    return false
end

-- Scan general bags (0 to 4) for free and total slots, excluding Quivers / Ammo Pouches
local function ScanFreeBagSlots()
    local totalFree = 0
    local totalSlots = 0
    local bagDetails = {}

    local maxBag = NUM_BAG_SLOTS or 4
    for bag = 0, maxBag do
        local numSlots = SafeGetContainerNumSlots(bag)
        if numSlots and numSlots > 0 then
            local freeSlots, bagFamily = SafeGetContainerFreeSlots(bag)
            if not IsQuiverOrAmmoBag(bag, bagFamily) then
                -- If GetContainerNumFreeSlots wasn't available, count empty slots manually
                if freeSlots == nil then
                    freeSlots = 0
                    for slot = 1, numSlots do
                        local itemID, itemLink = SafeGetContainerSlotInfo(bag, slot)
                        if not itemID and not itemLink then
                            freeSlots = freeSlots + 1
                        end
                    end
                end

                totalFree = totalFree + freeSlots
                totalSlots = totalSlots + numSlots

                local bagName = (bag == 0) and "Backpack" or ("Bag " .. tostring(bag))
                if bag > 0 then
                    local invSlot = (C_Container and C_Container.ContainerIDToInventoryID and C_Container.ContainerIDToInventoryID(bag))
                        or (ContainerIDToInventoryID and ContainerIDToInventoryID(bag))
                        or (19 + bag)
                    local link = GetInventoryItemLink and GetInventoryItemLink("player", invSlot)
                    local name = SafeGetItemName(link)
                    if name then bagName = name end
                end

                table.insert(bagDetails, {
                    name = bagName,
                    free = freeSlots,
                    total = numSlots,
                })
            end
        end
    end

    return totalFree, totalSlots, bagDetails
end

-- Determine if an item is an Arrow or Bullet (Projectile classID = 6)
local function IsAmmoItem(itemID, itemLink)
    local query = itemID or itemLink
    if not query then return false end

    local id, itemType, itemSubType, itemEquipLoc, icon, classID, subClassID = SafeGetItemInfoInstant(query)
    -- In WoW item database: classID 6 = Projectile (subClassID 2 = Arrow, 3 = Bullet)
    if classID == 6 then
        return true, icon, subClassID
    end
    if itemEquipLoc == "INVTYPE_AMMO" then
        return true, icon, subClassID
    end
    if itemSubType == "Arrow" or itemSubType == "Bullet" or itemType == "Projectile" then
        return true, icon, subClassID
    end
    return false
end

-- Scan bags (and equipped ammo slot if used) for all arrows and bullets
local function ScanAmmo()
    local totalArrows = 0
    local totalBullets = 0
    local totalAmmo = 0
    local breakdown = {} -- [itemID] = { name, count, icon, subClassID }
    local primaryIcon = nil

    -- Check equipped ammo slot (slot 0) if the client exposes it
    local equippedAmmoID = GetInventoryItemID and GetInventoryItemID("player", 0)
    local equippedAmmoTexture = GetInventoryItemTexture and GetInventoryItemTexture("player", 0)
    if equippedAmmoID and equippedAmmoID > 0 then
        local isAmmo, icon = IsAmmoItem(equippedAmmoID, nil)
        if isAmmo then
            primaryIcon = equippedAmmoTexture or icon
        end
    end

    -- Scan player bags (0 to 4, plus 5 if an extra bag/reagent slot exists)
    local maxBag = NUM_BAG_SLOTS or 4
    for bag = 0, maxBag do
        local numSlots = SafeGetContainerNumSlots(bag)
        for slot = 1, numSlots do
            local itemID, itemLink, count, slotIcon = SafeGetContainerSlotInfo(bag, slot)
            if itemID or itemLink then
                local isAmmo, instantIcon, subClassID = IsAmmoItem(itemID, itemLink)
                if isAmmo then
                    local key = itemID or itemLink
                    local icon = slotIcon or instantIcon or DEFAULT_ARROW_ICON
                    if not primaryIcon then
                        primaryIcon = icon
                    end

                    totalAmmo = totalAmmo + count
                    if subClassID == 2 then
                        totalArrows = totalArrows + count
                    elseif subClassID == 3 then
                        totalBullets = totalBullets + count
                    end

                    if not breakdown[key] then
                        local name = SafeGetItemName(itemLink or itemID)
                        if not name and type(itemLink) == "string" then
                            name = itemLink:match("%[(.-)%]")
                        end
                        breakdown[key] = {
                            name = name or ("Ammo #" .. tostring(key)),
                            count = 0,
                            icon = icon,
                            subClassID = subClassID,
                        }
                    end
                    breakdown[key].count = breakdown[key].count + count
                end
            end
        end
    end

    -- Fallback: if bags returned 0 but GetInventoryItemCount("player", 0) has a count
    if totalAmmo == 0 and GetInventoryItemCount then
        local eqCount = GetInventoryItemCount("player", 0)
        if eqCount and eqCount > 1 then
            totalAmmo = eqCount
        end
    end

    return totalAmmo, primaryIcon or DEFAULT_ARROW_ICON, breakdown, totalArrows, totalBullets
end

function ns.UpdateAmmoDisplay()
    if not ammoFrame then return end
    local cfg = ns.db and ns.db.ammo
    if not cfg then
        ammoFrame:Hide()
        return
    end

    local totalAmmo, ammoIcon, breakdown = ScanAmmo()
    local freeSlots, totalSlots, bagDetails = ScanFreeBagSlots()

    ammoFrame.currentTotal = totalAmmo
    ammoFrame.currentBreakdown = breakdown
    ammoFrame.freeSlots = freeSlots
    ammoFrame.totalSlots = totalSlots
    ammoFrame.bagDetails = bagDetails

    local showAmmo = cfg.enabled and not (cfg.autoHide and totalAmmo == 0)
    local showBags = (cfg.bagsEnabled ~= false)

    if not showAmmo and not showBags then
        ammoFrame:Hide()
        return
    end

    ammoFrame:Show()

    local leftOffset = 6

    -- 1. Ammo Counter Section
    if showAmmo then
        ammoFrame.icon:Show()
        ammoFrame.text:Show()
        ammoFrame.icon:SetTexture(ammoIcon)
        ammoFrame.text:SetText(tostring(totalAmmo))

        if totalAmmo == 0 then
            ammoFrame.text:SetTextColor(0.6, 0.6, 0.6, 1)
            ammoFrame.icon:SetDesaturated(true)
        elseif totalAmmo <= (cfg.criticalThreshold or 50) then
            ammoFrame.text:SetTextColor(1.0, 0.2, 0.2, 1)
            ammoFrame.icon:SetDesaturated(false)
        elseif totalAmmo <= (cfg.lowThreshold or 200) then
            ammoFrame.text:SetTextColor(1.0, 0.82, 0.0, 1)
            ammoFrame.icon:SetDesaturated(false)
        else
            ammoFrame.text:SetTextColor(1.0, 1.0, 1.0, 1)
            ammoFrame.icon:SetDesaturated(false)
        end

        ammoFrame.icon:ClearAllPoints()
        ammoFrame.icon:SetPoint("LEFT", ammoFrame, "LEFT", leftOffset, 0)
        local ammoTextWidth = math.max(18, ammoFrame.text:GetStringWidth() or 24)
        leftOffset = leftOffset + 24 + 5 + ammoTextWidth + 8
    else
        ammoFrame.icon:Hide()
        ammoFrame.text:Hide()
    end

    -- Divider between Ammo and Free Bag Slots
    if showAmmo and showBags then
        ammoFrame.divider:Show()
        ammoFrame.divider:ClearAllPoints()
        ammoFrame.divider:SetPoint("LEFT", ammoFrame, "LEFT", leftOffset - 4, 0)
        leftOffset = leftOffset + 5
    else
        ammoFrame.divider:Hide()
    end

    -- 2. Free Bag Slots Section (excluding Quiver / Ammo Pouch)
    if showBags then
        ammoFrame.bagIcon:Show()
        ammoFrame.bagText:Show()
        ammoFrame.bagText:SetText(tostring(freeSlots))

        if freeSlots == 0 then
            ammoFrame.bagText:SetTextColor(1.0, 0.2, 0.2, 1) -- Red when full
        elseif freeSlots <= (cfg.criticalBagSlots or 2) then
            ammoFrame.bagText:SetTextColor(1.0, 0.3, 0.2, 1) -- Red/Orange when almost full
        elseif freeSlots <= (cfg.lowBagSlots or 6) then
            ammoFrame.bagText:SetTextColor(1.0, 0.82, 0.0, 1) -- Yellow when low space
        else
            ammoFrame.bagText:SetTextColor(1.0, 1.0, 1.0, 1) -- White when plenty of space
        end

        ammoFrame.bagIcon:ClearAllPoints()
        ammoFrame.bagIcon:SetPoint("LEFT", ammoFrame, "LEFT", leftOffset, 0)
        local bagTextWidth = math.max(16, ammoFrame.bagText:GetStringWidth() or 18)
        leftOffset = leftOffset + 22 + 5 + bagTextWidth + 8
    else
        ammoFrame.bagIcon:Hide()
        ammoFrame.bagText:Hide()
    end

    ammoFrame:SetWidth(math.max(60, leftOffset))
end

function ns.UpdateAmmoLock()
    if not ammoFrame then return end
    local locked = ns.db and ns.db.ammo and ns.db.ammo.locked
    if locked then
        ammoFrame.bg:SetColorTexture(0, 0, 0, 0.45)
        ammoFrame.border:SetVertexColor(0.3, 0.3, 0.3, 0.6)
    else
        ammoFrame.bg:SetColorTexture(0.05, 0.1, 0.15, 0.7)
        ammoFrame.border:SetVertexColor(0.0, 0.8, 1.0, 0.8)
    end
end

function ns.ResetAmmoPosition()
    if not ammoFrame then return end
    local cfg = ns.db.ammo
    ammoFrame:ClearAllPoints()
    ammoFrame:SetPoint(cfg.point or "CENTER", UIParent, cfg.relativePoint or "CENTER", cfg.x or 0, cfg.y or -140)
end

function ns.InitAmmo()
    if ammoFrame then return end
    local cfg = ns.db.ammo

    ammoFrame = CreateFrame("Frame", "SCAAmmoFrame", UIParent)
    ammoFrame:SetSize(130, 32)
    ammoFrame:SetPoint(cfg.point or "CENTER", UIParent, cfg.relativePoint or "CENTER", cfg.x or 0, cfg.y or -140)
    ammoFrame:SetFrameStrata("MEDIUM")
    ammoFrame:SetClampedToScreen(true)
    ammoFrame:EnableMouse(true)
    ammoFrame:SetMovable(true)
    ammoFrame:RegisterForDrag("LeftButton")

    -- Background
    local bg = ammoFrame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.55)
    ammoFrame.bg = bg

    -- Subtle border
    local border = ammoFrame:CreateTexture(nil, "BORDER")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.3, 0.3, 0.3, 0.5)
    border:SetDrawLayer("BACKGROUND", -1)
    ammoFrame.border = border

    -- Ammo Icon
    local icon = ammoFrame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(24, 24)
    icon:SetPoint("LEFT", ammoFrame, "LEFT", 6, 0)
    icon:SetTexture(DEFAULT_ARROW_ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ammoFrame.icon = icon

    -- Ammo Count Text
    local text = ammoFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    text:SetPoint("LEFT", icon, "RIGHT", 5, 0)
    text:SetJustifyH("LEFT")
    text:SetText("0")
    ammoFrame.text = text

    -- Vertical Divider
    local divider = ammoFrame:CreateTexture(nil, "ARTWORK")
    divider:SetSize(1, 20)
    divider:SetColorTexture(0.5, 0.5, 0.5, 0.5)
    ammoFrame.divider = divider

    -- Bag Icon
    local bagIcon = ammoFrame:CreateTexture(nil, "ARTWORK")
    bagIcon:SetSize(22, 22)
    bagIcon:SetTexture(DEFAULT_BAG_ICON)
    bagIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ammoFrame.bagIcon = bagIcon

    -- Bag Free Slots Text
    local bagText = ammoFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    bagText:SetPoint("LEFT", bagIcon, "RIGHT", 5, 0)
    bagText:SetJustifyH("LEFT")
    bagText:SetText("0")
    ammoFrame.bagText = bagText

    -- Dragging behavior
    ammoFrame:SetScript("OnDragStart", function(self)
        if not ns.db.ammo.locked or IsShiftKeyDown() then
            self:StartMoving()
        end
    end)

    ammoFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        ns.db.ammo.point = point
        ns.db.ammo.relativePoint = relativePoint
        ns.db.ammo.x = math.floor(x + 0.5)
        ns.db.ammo.y = math.floor(y + 0.5)
    end)

    -- Right-click to lock/unlock quickly
    ammoFrame:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            ns.db.ammo.locked = not ns.db.ammo.locked
            ns.UpdateAmmoLock()
            ns.Print("Counter frame " .. (ns.db.ammo.locked and "|cffff5555Locked|r" or "|cff55ff55Unlocked|r"))
        end
    end)

    -- Tooltip showing per-type ammo breakdown + per-bag free space
    ammoFrame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Ammo & Bag Space", 0, 0.8, 1)

        -- Ammo section
        local hasItems = false
        if self.currentBreakdown then
            for _, info in pairs(self.currentBreakdown) do
                hasItems = true
                GameTooltip:AddDoubleLine(
                    "|T" .. tostring(info.icon) .. ":14:14:0:0:64:64:5:59:5:59|t " .. tostring(info.name),
                    tostring(info.count),
                    1, 1, 1,
                    1, 0.82, 0
                )
            end
        end
        if not hasItems then
            GameTooltip:AddLine("No arrows or bullets in bags", 0.6, 0.6, 0.6)
        end

        -- Free Bag Space section
        if self.bagDetails and #self.bagDetails > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(
                "Free Bag Slots (excl. Quiver):",
                string.format("%d / %d", self.freeSlots or 0, self.totalSlots or 0),
                0, 0.8, 1,
                1, 1, 1
            )
            for _, bagInfo in ipairs(self.bagDetails) do
                GameTooltip:AddDoubleLine(
                    "  " .. tostring(bagInfo.name),
                    string.format("%d / %d free", bagInfo.free, bagInfo.total),
                    0.85, 0.85, 0.85,
                    0.85, 0.85, 0.85
                )
            end
        end

        GameTooltip:AddLine(" ")
        if ns.db.ammo.locked then
            GameTooltip:AddLine("Right-Click to Unlock | Shift-Drag to Move", 0.5, 0.5, 0.5)
        else
            GameTooltip:AddLine("Left-Drag to Move | Right-Click to Lock", 0.5, 0.5, 0.5)
        end
        GameTooltip:Show()
    end)

    ammoFrame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Register inventory events safely
    local invEvents = {
        "BAG_UPDATE",
        "BAG_UPDATE_DELAYED",
        "PLAYER_ENTERING_WORLD",
        "UNIT_INVENTORY_CHANGED",
        "PLAYER_EQUIPMENT_CHANGED",
    }
    for _, ev in ipairs(invEvents) do
        pcall(ammoFrame.RegisterEvent, ammoFrame, ev)
    end

    ammoFrame:SetScript("OnEvent", function(self, event, unit)
        if event == "UNIT_INVENTORY_CHANGED" and unit and unit ~= "player" then
            return
        end
        ns.UpdateAmmoDisplay()
    end)

    ns.UpdateAmmoLock()
    ns.UpdateAmmoDisplay()
end

------------------------------------------------------------------------
-- Global Auto Eat & Drink Macro (Account-Wide: SCAEatDrink)
-- Automatically scans bags for best Conjured -> Plain -> Buff food & water
------------------------------------------------------------------------

local EATDRINK_MACRO_NAME = "SCAEatDrink"
local foodScanTooltip = nil
local foodClassifyCache = {}
local eatDrinkPendingCombat = false
local eatDrinkUpdateQueued = false

local function GetItemDetailsSafe(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemInfo then
        local ok, name, _, _, _, minLevel, _, _, _, _, icon, _, classID, subClassID = pcall(C_Item.GetItemInfo, itemID)
        if ok and name then
            return name, minLevel or 0, icon, classID, subClassID
        end
    end
    if GetItemInfo then
        local ok, name, _, _, _, minLevel, _, _, _, _, icon, _, classID, subClassID = pcall(GetItemInfo, itemID)
        if ok and name then
            return name, minLevel or 0, icon, classID, subClassID
        end
    end
    local _, _, _, _, icon, classID, subClassID = SafeGetItemInfoInstant(itemID)
    local name = SafeGetItemName(itemID)
    return name, 0, icon, classID, subClassID
end

local function ReadItemTooltipLines(itemID)
    local lines = {}
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, line in ipairs(data.lines) do
                if type(line.leftText) == "string" and line.leftText ~= "" then
                    table.insert(lines, line.leftText)
                end
            end
            if #lines > 0 then
                return lines
            end
        end
    end

    if CreateFrame then
        if not foodScanTooltip then
            foodScanTooltip = CreateFrame("GameTooltip", "SCAFoodScanTooltip", nil, "GameTooltipTemplate")
            foodScanTooltip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
        end
        foodScanTooltip:ClearLines()
        pcall(foodScanTooltip.SetItemByID, foodScanTooltip, itemID)
        local num = foodScanTooltip:NumLines() or 0
        for i = 1, num do
            local fs = _G["SCAFoodScanTooltipTextLeft" .. i]
            local txt = fs and fs.GetText and fs:GetText()
            if type(txt) == "string" and txt ~= "" then
                table.insert(lines, txt)
            end
        end
    end
    return lines
end

local function ParseRestoredAmount(lowText, resourceWord)
    if not lowText then return 0 end
    local clean = lowText:gsub(",", "")
    -- Match "2148 health" or "2148 ... health"
    local num = clean:match("(%d+)%s+" .. resourceWord)
    if num then return tonumber(num) or 0 end
    local pct = clean:match("(%d+)%%%s+[^%.]-" .. resourceWord)
    if pct then return (tonumber(pct) or 0) * 100 end
    -- Match "restores 2148 ... over ... sec" fallback
    local anyNum = clean:match("restores?%s+(%d+)")
    if anyNum then return tonumber(anyNum) or 0 end
    return 0
end

local function ClassifyConsumableItem(itemID)
    if not itemID then return nil end
    local cached = foodClassifyCache[itemID]
    if cached ~= nil then
        return cached ~= false and cached or nil
    end

    local _, _, _, _, instantIcon, classID, subClassID = SafeGetItemInfoInstant(itemID)
    local name, minLevel, fullIcon, fullClassID, fullSubClassID = GetItemDetailsSafe(itemID)
    classID = classID or fullClassID
    subClassID = subClassID or fullSubClassID

    -- Require Consumable (0) and Food & Drink (5), or generic Consumable (0) if explicitly Conjured
    local isConjuredName = type(name) == "string" and name:lower():find("conjured", 1, true) ~= nil
    if classID ~= 0 or (subClassID ~= 5 and not (subClassID == 0 and isConjuredName)) then
        foodClassifyCache[itemID] = false
        return nil
    end

    local lines = ReadItemTooltipLines(itemID)
    if #lines == 0 then
        -- Item not cached yet; do not permanently cache miss so GET_ITEM_INFO_RECEIVED retries cleanly
        return nil
    end

    local isConjured = isConjuredName
    local isBuff = false
    local hasHealth, hasMana = false, false
    local healthAmt, manaAmt = 0, 0
    local isDrinkOrFoodUse = false

    for _, raw in ipairs(lines) do
        local low = raw:lower()
        if low:find("conjured", 1, true) then
            isConjured = true
        end
        if low:find("well fed", 1, true)
            or low:find("if you spend at least", 1, true)
            or low:find("increases your", 1, true)
            or low:find("bonus", 1, true) then
            isBuff = true
        end
        if low:find("use:", 1, true) or low:find("restores", 1, true) or low:find("seated", 1, true) then
            if low:find("restores", 1, true) or low:find("seated", 1, true) then
                isDrinkOrFoodUse = true
            end
            if low:find("health", 1, true) then
                hasHealth = true
                local a = ParseRestoredAmount(low, "health")
                if a > healthAmt then healthAmt = a end
            end
            if low:find("mana", 1, true) then
                hasMana = true
                local a = ParseRestoredAmount(low, "mana")
                if a > manaAmt then manaAmt = a end
            end
        end
    end

    if not isDrinkOrFoodUse or (not hasHealth and not hasMana) then
        foodClassifyCache[itemID] = false
        return nil
    end

    local info = {
        itemID = itemID,
        name = name or ("Item #" .. tostring(itemID)),
        icon = fullIcon or instantIcon,
        minLevel = tonumber(minLevel) or 0,
        isConjured = isConjured,
        isBuff = isBuff,
        hasHealth = hasHealth,
        hasMana = hasMana,
        healthAmt = healthAmt,
        manaAmt = manaAmt,
    }
    foodClassifyCache[itemID] = info
    return info
end

local function PlayerUsesMana()
    if UnitPowerMax then
        local ok, maxMana = pcall(UnitPowerMax, "player", 0)
        if ok and type(maxMana) == "number" and maxMana > 0 then
            return true
        end
    end
    if UnitClass then
        local _, classFile = UnitClass("player")
        if classFile == "WARRIOR" or classFile == "ROGUE" or classFile == "DEATHKNIGHT" then
            return false
        end
        if classFile then
            return true
        end
    end
    return true
end

function ns.ScanBestEatDrink()
    local playerLevel = (UnitLevel and UnitLevel("player")) or 60
    local seen = {}

    for bag = 0, 4 do
        local numSlots = SafeGetContainerNumSlots(bag)
        for slot = 1, numSlots do
            local itemID, _, stackCount = SafeGetContainerSlotInfo(bag, slot)
            if itemID then
                seen[itemID] = (seen[itemID] or 0) + (stackCount or 1)
            end
        end
    end

    local bestFood, bestFoodScore = nil, -1
    local bestWater, bestWaterScore = nil, -1

    for itemID, totalCount in pairs(seen) do
        local info = ClassifyConsumableItem(itemID)
        if info and info.minLevel <= playerLevel then
            local tier = info.isConjured and 1000000 or (info.isBuff and 0 or 100000)
            if info.hasHealth then
                local score = tier + (info.healthAmt or 0) + (info.minLevel * 20)
                if score > bestFoodScore then
                    bestFoodScore = score
                    bestFood = { itemID = itemID, name = info.name, count = totalCount, isConjured = info.isConjured, isBuff = info.isBuff }
                end
            end
            if info.hasMana then
                local score = tier + (info.manaAmt or 0) + (info.minLevel * 20)
                if score > bestWaterScore then
                    bestWaterScore = score
                    bestWater = { itemID = itemID, name = info.name, count = totalCount, isConjured = info.isConjured, isBuff = info.isBuff }
                end
            end
        end
    end

    return bestFood, bestWater, PlayerUsesMana()
end

function ns.BuildEatDrinkMacroBody()
    local bestFood, bestWater, usesMana = ns.ScanBestEatDrink()
    local lines = { "#showtooltip" }

    if usesMana and bestWater and bestFood then
        if bestWater.itemID == bestFood.itemID then
            table.insert(lines, "/use item:" .. tostring(bestWater.itemID))
        else
            table.insert(lines, "/use item:" .. tostring(bestWater.itemID))
            table.insert(lines, "/use item:" .. tostring(bestFood.itemID))
        end
    elseif usesMana and bestWater then
        table.insert(lines, "/use item:" .. tostring(bestWater.itemID))
    elseif bestFood then
        table.insert(lines, "/use item:" .. tostring(bestFood.itemID))
    else
        table.insert(lines, '/run print("|cff00ccff[Skiedude]|r No food or water found in bags.")')
    end

    return table.concat(lines, "\n"), bestFood, bestWater, usesMana
end

function ns.UpdateEatDrinkMacro(createIfMissing, pickupToCursor)
    if InCombatLockdown and InCombatLockdown() then
        eatDrinkPendingCombat = true
        if pickupToCursor then
            ns.Print("Cannot pick up or edit macros while in combat.")
        end
        return false
    end
    eatDrinkPendingCombat = false

    if not GetMacroIndexByName or not CreateMacro or not EditMacro then
        return false
    end

    local body, bestFood, bestWater = ns.BuildEatDrinkMacroBody()
    local idx = GetMacroIndexByName(EATDRINK_MACRO_NAME) or 0

    if idx > 0 then
        local _, _, oldBody = GetMacroInfo and GetMacroInfo(idx)
        if oldBody ~= body then
            pcall(EditMacro, idx, EATDRINK_MACRO_NAME, "INV_MISC_QUESTIONMARK", body)
        end
    elseif createIfMissing then
        local numGlobal = GetNumMacros and select(1, GetNumMacros()) or 0
        if numGlobal >= 120 then
            ns.Print("Global (Account) macro slots are full! Delete an unused global macro first.")
            return false
        end
        -- perCharacter = false -> Global / Account-Wide macro shared across all characters!
        local ok, newIdx = pcall(CreateMacro, EATDRINK_MACRO_NAME, "INV_MISC_QUESTIONMARK", body, false)
        if not ok or not newIdx then
            ns.Print("Failed to create global macro '" .. EATDRINK_MACRO_NAME .. "': " .. tostring(newIdx))
            return false
        end
    else
        return false
    end

    if pickupToCursor and PickupMacro then
        PickupMacro(EATDRINK_MACRO_NAME)
        ns.Print("Picked up global macro |cffffff00" .. EATDRINK_MACRO_NAME .. "|r — drop it onto any action bar slot!")
    end
    return true, bestFood, bestWater
end

function ns.InitEatDrink()
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("BAG_UPDATE_DELAYED")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("PLAYER_LEVEL_UP")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")

    local function QueueUpdate()
        if not (ns.db and ns.db.eatDrink and ns.db.eatDrink.enabled ~= false) then
            return
        end
        if eatDrinkUpdateQueued then return end
        eatDrinkUpdateQueued = true
        if C_Timer and C_Timer.After then
            C_Timer.After(0.25, function()
                eatDrinkUpdateQueued = false
                if ns.db and ns.db.eatDrink and ns.db.eatDrink.enabled ~= false then
                    ns.UpdateEatDrinkMacro(true, false)
                end
            end)
        else
            eatDrinkUpdateQueued = false
            ns.UpdateEatDrinkMacro(true, false)
        end
    end

    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_ENABLED" then
            if eatDrinkPendingCombat and ns.db and ns.db.eatDrink and ns.db.eatDrink.enabled ~= false then
                ns.UpdateEatDrinkMacro(true, false)
            end
        elseif event == "PLAYER_LEVEL_UP" then
            QueueUpdate()
        else
            QueueUpdate()
        end
    end)

    if ns.db and ns.db.eatDrink and ns.db.eatDrink.enabled ~= false then
        ns.UpdateEatDrinkMacro(true, false)
    end
end
