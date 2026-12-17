local addonName, ns = ...

local function SafeGetItemInfoInstant(item)
    if not item then return nil end
    if C_Item and C_Item.GetItemInfoInstant then
        return C_Item.GetItemInfoInstant(item)
    elseif GetItemInfoInstant then
        return GetItemInfoInstant(item)
    end
    return nil
end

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

local function SafeGetContainerNumSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        return C_Container.GetContainerNumSlots(bag) or 0
    elseif GetContainerNumSlots then
        return GetContainerNumSlots(bag) or 0
    end
    return 0
end

local function SafeGetContainerSlotInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then
            return info.itemID, info.hyperlink, info.stackCount or 1, info.iconFileID
        end
    elseif GetContainerItemInfo then
        local icon, count, _, _, _, _, link, _, _, itemID = GetContainerItemInfo(bag, slot)
        if itemID or link then
            return itemID, link, count or 1, icon
        end
    end
    return nil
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
