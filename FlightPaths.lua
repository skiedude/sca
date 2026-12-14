local addonName, ns = ...

local activePins = {}
local pinPool = {}
local worldMapToggleBtn
local zoneLevelBanner
local mapHoverUpdater

-- Color-code a zone's level range (minLevel, maxLevel) relative to the player's current level
local function FormatZoneLevelRange(minLvl, maxLvl)
    if not minLvl or not maxLvl or minLvl <= 0 or maxLvl <= 0 then
        return nil
    end
    local playerLvl = UnitLevel("player") or 1
    local avgLvl = (minLvl + maxLvl) / 2
    local hex = "ffffcc00" -- Yellow default

    if playerLvl >= maxLvl + 6 then
        hex = "ff999999" -- Grey (trivial)
    elseif playerLvl > maxLvl then
        hex = "ff40ff40" -- Green (easy)
    elseif playerLvl >= minLvl - 2 and playerLvl <= maxLvl then
        hex = "ffffd100" -- Yellow (appropriate)
    elseif playerLvl >= minLvl - 5 then
        hex = "ffff8040" -- Orange (challenging)
    else
        hex = "ffff3333" -- Red (high level)
    end

    local rangeStr = (minLvl == maxLvl) and tostring(minLvl) or string.format("%d-%d", minLvl, maxLvl)
    return string.format("|c%s(%s)|r", hex, rangeStr), hex
end

-- Look up (minLvl, maxLvl, zoneName) by uiMapID or by zone name
local function GetZoneLevelInfo(mapID, zoneName)
    if mapID and ns.ZoneLevelsByID and ns.ZoneLevelsByID[mapID] then
        local info = ns.ZoneLevelsByID[mapID]
        return info.min, info.max, info.name
    end
    if mapID and C_Map and C_Map.GetMapLevels then
        local ok, minL, maxL = pcall(C_Map.GetMapLevels, mapID)
        if ok and minL and maxL and minL > 0 and maxL > 0 then
            local mInfo = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
            return minL, maxL, (mInfo and mInfo.name) or zoneName
        end
    end
    if zoneName and ns.ZoneLevelsByName then
        local clean = zoneName:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s*%b()$", "")
        clean = clean:lower():gsub("^%s*(.-)%s*$", "%1")
        local info = ns.ZoneLevelsByName[clean]
        if info then
            return info.min, info.max, info.name
        end
    end
    return nil, nil, nil
end

-- Normalize a flight path name (e.g. "Stormwind, Elwynn" -> "stormwind") for matching
local function NormalizeNodeName(name)
    if not name then return "" end
    local short = name:match("^([^,]+)") or name
    return short:lower():gsub("%s+", " "):gsub("^%s*(.-)%s*$", "%1")
end

-- Check whether the player's faction can use a node
-- In C_TaxiMap: Enum.FlightPathFaction: 0 = Neutral, 1 = Horde, 2 = Alliance
local function MatchesPlayerFaction(nodeFaction)
    local playerFaction = UnitFactionGroup("player") -- "Alliance" or "Horde"
    if not playerFaction then return true end

    if type(nodeFaction) == "number" then
        if nodeFaction == 0 then return true end
        if nodeFaction == 1 and playerFaction == "Horde" then return true end
        if nodeFaction == 2 and playerFaction == "Alliance" then return true end
        return false
    elseif type(nodeFaction) == "string" then
        if nodeFaction == "Neutral" or nodeFaction == "Both" then return true end
        return nodeFaction == playerFaction
    end
    return true
end

-- Check if a flight path is discovered/known by the player
local function IsNodeDiscovered(node)
    local charDB = ns.GetCharDB()
    local known = charDB.knownNodes

    if node.nodeID and known[node.nodeID] then
        return true
    end
    if node.name then
        local fullLower = node.name:lower()
        local norm = NormalizeNodeName(node.name)
        if known[fullLower] or known[norm] then
            return true
        end
    end

    -- Also check C_TaxiMap properties if provided by the client
    if node.state ~= nil then
        -- Enum.FlightPathState: 0 = Current, 1 = Reachable, 2 = Unreachable
        if node.state == 0 or node.state == 1 then
            return true
        elseif node.state == 2 then
            return false
        end
    end
    if node.isUndiscovered ~= nil then
        return not node.isUndiscovered
    end
    if type(node.atlasName) == "string" then
        local atlasLower = node.atlasName:lower()
        if atlasLower:find("undiscovered") or atlasLower:find("gray") or atlasLower:find("disabled") then
            return false
        end
    end

    return false
end

-- Record known flight paths whenever the player opens a Flight Master window
local function ScanOpenTaxiMap()
    local charDB = ns.GetCharDB()
    local known = charDB.knownNodes
    local newlyLearned = 0

    -- 1. Scan via legacy/classic NumTaxiNodes() if available
    if NumTaxiNodes and TaxiNodeGetType and TaxiNodeName then
        local num = NumTaxiNodes() or 0
        for i = 1, num do
            local nodeType = TaxiNodeGetType(i)
            local name = TaxiNodeName(i)
            -- "CURRENT" or "REACHABLE" means the player has discovered this flight master
            if (nodeType == "CURRENT" or nodeType == "REACHABLE") and name then
                local fullLower = name:lower()
                local norm = NormalizeNodeName(name)
                if not known[fullLower] then
                    known[fullLower] = true
                    newlyLearned = newlyLearned + 1
                end
                known[norm] = true
            end
        end
    end

    -- 2. Also automatically learn when the player discovers a new flight path in-game
    -- (Both via UI_INFO_MESSAGE / ERR_NEWTAXIPATH and TAXIMAP_OPENED)

    -- 3. Scan via C_TaxiMap.GetAllTaxiNodes if available
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes then
        local mapID = (FlightMapFrame and FlightMapFrame.GetMapID and FlightMapFrame:GetMapID())
            or (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
        local mapsToTry = { mapID, 1414, 1415 }
        for _, mID in ipairs(mapsToTry) do
            if mID then
                local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, mID)
                if ok and type(nodes) == "table" then
                    for _, n in ipairs(nodes) do
                        -- state 0 = Current, 1 = Reachable
                        if n.state == 0 or n.state == 1 then
                            if n.nodeID and not known[n.nodeID] then
                                known[n.nodeID] = true
                                newlyLearned = newlyLearned + 1
                            end
                            if n.name then
                                known[n.name:lower()] = true
                                known[NormalizeNodeName(n.name)] = true
                            end
                        end
                    end
                end
            end
        end
    end

    ns.RefreshFlightPins()
end

-- Translate a zone coordinate (0..1) into another map's coordinate space (e.g. continent map)
local function TranslateZoneCoordToMap(zoneMapID, normX, normY, targetMapID)
    if zoneMapID == targetMapID then
        return normX, normY
    end
    if C_Map and C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D then
        local ok1, continentID, worldPos = pcall(C_Map.GetWorldPosFromMapPos, zoneMapID, CreateVector2D(normX, normY))
        if ok1 and continentID and worldPos then
            local ok2, _, mapPos = pcall(C_Map.GetMapPosFromWorldPos, continentID, worldPos, targetMapID)
            if ok2 and mapPos then
                local mx, my = mapPos:GetXY()
                if mx and my and mx >= 0 and mx <= 1 and my >= 0 and my <= 1 then
                    return mx, my
                end
            end
        end
    end
    return nil, nil
end

-- Gather all flight path nodes for a target uiMapID, combining static database + C_TaxiMap
local function GetFlightNodesForMap(targetMapID)
    if not targetMapID then return {} end

    local results = {}
    local seen = {} -- prevent duplicate pins at the same spot

    -- 1. Static WoW Forever database (includes custom zones Riverglades & Mount Hyjal)
    if ns.FlightMasters then
        for _, entry in ipairs(ns.FlightMasters) do
            if MatchesPlayerFaction(entry.faction) then
                local nx, ny = TranslateZoneCoordToMap(entry.uiMapID, entry.x / 100, entry.y / 100, targetMapID)
                if nx and ny then
                    local key = NormalizeNodeName(entry.name)
                    seen[key] = true
                    local discovered = IsNodeDiscovered(entry)
                    table.insert(results, {
                        name = entry.name,
                        npc = entry.npc,
                        faction = entry.faction,
                        x = nx,
                        y = ny,
                        discovered = discovered,
                    })
                end
            end
        end
    end

    -- 2. Supplement with C_TaxiMap.GetTaxiNodesForMap(targetMapID) if client provides extra nodes
    if C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
        local ok, apiNodes = pcall(C_TaxiMap.GetTaxiNodesForMap, targetMapID)
        if ok and type(apiNodes) == "table" then
            for _, node in ipairs(apiNodes) do
                if MatchesPlayerFaction(node.faction) and node.position then
                    local key = NormalizeNodeName(node.name)
                    if not seen[key] then
                        local nx, ny = node.position:GetXY()
                        if nx and ny and nx > 0 and ny > 0 then
                            seen[key] = true
                            local discovered = IsNodeDiscovered(node)
                            table.insert(results, {
                                nodeID = node.nodeID,
                                name = node.name or "Flight Master",
                                faction = node.faction,
                                x = nx,
                                y = ny,
                                discovered = discovered,
                            })
                        end
                    end
                end
            end
        end
    end

    return results
end

-- Create or recycle a pin frame attached to the World Map canvas
local function AcquirePin(canvas)
    local pin = table.remove(pinPool)
    if not pin then
        pin = CreateFrame("Button", nil, canvas)
        pin:SetFrameLevel(2500)
        pin:EnableMouse(true)
        pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local tex = pin:CreateTexture(nil, "OVERLAY")
        tex:SetAllPoints()
        pin.texture = tex

        local glow = pin:CreateTexture(nil, "BACKGROUND")
        glow:SetPoint("TOPLEFT", -3, 3)
        glow:SetPoint("BOTTOMRIGHT", 3, -3)
        glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        glow:SetBlendMode("ADD")
        pin.glow = glow

        pin:SetScript("OnEnter", function(self)
            if not self.nodeData then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.nodeData.name or "Flight Master", 1, 0.82, 0)
            if self.nodeData.npc then
                GameTooltip:AddLine("Flight Master: " .. self.nodeData.npc, 0.85, 0.85, 0.85)
            end
            local coordText = string.format("%.1f, %.1f", (self.nodeData.x or 0) * 100, (self.nodeData.y or 0) * 100)
            GameTooltip:AddLine("Coordinates: " .. coordText, 0.7, 0.7, 0.7)

            if self.nodeData.discovered then
                GameTooltip:AddLine("Status: Claimed / Discovered", 0.2, 1.0, 0.2)
            else
                GameTooltip:AddLine("Status: Unclaimed (Undiscovered)", 1.0, 0.3, 0.3)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Right-Click to toggle Claimed status manually", 0.5, 0.5, 0.5)
            GameTooltip:Show()
        end)

        pin:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        -- Allow Right-Clicking a pin on the map to manually mark/unmark it as claimed!
        pin:SetScript("OnClick", function(self, button)
            if button == "RightButton" and self.nodeData and self.nodeData.name then
                local charDB = ns.GetCharDB()
                local known = charDB.knownNodes
                local fullLower = self.nodeData.name:lower()
                local norm = NormalizeNodeName(self.nodeData.name)

                if self.nodeData.discovered then
                    known[fullLower] = nil
                    known[norm] = nil
                    if self.nodeData.nodeID then known[self.nodeData.nodeID] = nil end
                    ns.Print("Marked |cffff5555Unclaimed|r: " .. self.nodeData.name)
                else
                    known[fullLower] = true
                    known[norm] = true
                    if self.nodeData.nodeID then known[self.nodeData.nodeID] = true end
                    ns.Print("Marked |cff55ff55Claimed|r: " .. self.nodeData.name)
                end
                GameTooltip:Hide()
                ns.RefreshFlightPins()
            end
        end)
    end

    pin:SetParent(canvas)
    pin:Show()
    table.insert(activePins, pin)
    return pin
end

local function ClearAllPins()
    for i = #activePins, 1, -1 do
        local pin = activePins[i]
        pin:Hide()
        pin.nodeData = nil
        table.insert(pinPool, pin)
        activePins[i] = nil
    end
end

-- Determine the WorldMap canvas frame and current uiMapID
local function GetMapCanvasAndID()
    if not WorldMapFrame or not WorldMapFrame:IsShown() then
        return nil, nil
    end
    local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    if not mapID and C_Map and C_Map.GetBestMapForUnit then
        mapID = C_Map.GetBestMapForUnit("player")
    end
    local canvas = (WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas())
        or WorldMapDetailFrame
        or WorldMapFrame.ScrollContainer
        or WorldMapFrame
    return canvas, mapID
end

function ns.RefreshFlightPins()
    ClearAllPins()

    local cfg = ns.db and ns.db.flightPaths
    if not cfg or not cfg.enabled then
        if worldMapToggleBtn then
            worldMapToggleBtn.text:SetText("FP: Off")
        end
        return
    end

    if worldMapToggleBtn then
        if cfg.showDiscovered then
            worldMapToggleBtn.text:SetText("FP: All")
        else
            worldMapToggleBtn.text:SetText("FP: Missing")
        end
    end

    local canvas, mapID = GetMapCanvasAndID()
    if not canvas or not mapID then return end

    local width = canvas:GetWidth()
    local height = canvas:GetHeight()
    if not width or not height or width <= 0 or height <= 0 then return end

    local nodes = GetFlightNodesForMap(mapID)
    local pinSize = cfg.pinSize or 18

    for _, node in ipairs(nodes) do
        if cfg.showDiscovered or not node.discovered then
            local pin = AcquirePin(canvas)
            pin.nodeData = node
            pin:SetSize(pinSize, pinSize)
            pin:SetFrameLevel((canvas:GetFrameLevel() or 10) + 50)

            -- Use standard wing/boot flight master icon
            pin.texture:SetTexture("Interface\\TaxiFrame\\UI-Taxi-Icon-White")
            if node.discovered then
                -- Green tint for claimed flight paths
                pin.texture:SetVertexColor(0.2, 1.0, 0.2, 0.95)
                pin.glow:SetVertexColor(0.1, 0.8, 0.1, 0.35)
                pin.glow:Show()
            else
                -- Bright orange/red tint for unclaimed flight paths so they stand out clearly
                pin.texture:SetVertexColor(1.0, 0.35, 0.15, 1.0)
                pin.glow:SetVertexColor(1.0, 0.2, 0.1, 0.65)
                pin.glow:Show()
            end

            pin:ClearAllPoints()
            pin:SetPoint("CENTER", canvas, "TOPLEFT", node.x * width, -node.y * height)
        end
    end

    UpdateZoneLevelBanner()
end

-- Create or update the Zone Level Range display on the World Map
local function UpdateZoneLevelBanner()
    if not WorldMapFrame or not WorldMapFrame:IsShown() then
        if zoneLevelBanner then zoneLevelBanner:Hide() end
        return
    end

    local cfg = ns.db and ns.db.flightPaths
    if not cfg or cfg.showZoneLevels == false then
        if zoneLevelBanner then zoneLevelBanner:Hide() end
        return
    end

    local canvas, mapID = GetMapCanvasAndID()
    if not canvas or not mapID then return end

    if not zoneLevelBanner then
        zoneLevelBanner = CreateFrame("Frame", "JZAddonZoneLevelBanner", WorldMapFrame)
        zoneLevelBanner:SetSize(320, 24)
        zoneLevelBanner:SetPoint("TOP", WorldMapFrame, "TOP", 0, -34)
        zoneLevelBanner:SetFrameStrata("HIGH")
        zoneLevelBanner:SetFrameLevel((WorldMapFrame:GetFrameLevel() or 10) + 110)

        local text = zoneLevelBanner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        text:SetPoint("CENTER")
        text:SetShadowOffset(1, -1)
        zoneLevelBanner.text = text
    end

    -- 1. Check if the player's cursor is hovering over a child zone on a Continent map
    local hoverMin, hoverMax, hoverName
    if canvas:IsMouseOver() and C_Map and C_Map.GetMapInfoAtPosition then
        local cursorX, cursorY
        if WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.GetNormalizedCursorPosition then
            cursorX, cursorY = WorldMapFrame.ScrollContainer:GetNormalizedCursorPosition()
        else
            local scale = canvas:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            cx, cy = cx / scale, cy / scale
            local left, top, width, height = canvas:GetLeft(), canvas:GetTop(), canvas:GetWidth(), canvas:GetHeight()
            if left and top and width and height and width > 0 and height > 0 then
                cursorX = (cx - left) / width
                cursorY = (top - cy) / height
            end
        end

        if cursorX and cursorY and cursorX >= 0 and cursorX <= 1 and cursorY >= 0 and cursorY <= 1 then
            local ok, childInfo = pcall(C_Map.GetMapInfoAtPosition, mapID, cursorX, cursorY)
            if ok and childInfo and childInfo.mapID and childInfo.mapID ~= mapID then
                hoverMin, hoverMax, hoverName = GetZoneLevelInfo(childInfo.mapID, childInfo.name)
            end
        end
    end

    -- 2. Also append `(##-##)` to the built-in WorldMap area label if present and not already tagged
    if WorldMapFrameAreaLabel and WorldMapFrameAreaLabel.GetText and WorldMapFrameAreaLabel:IsShown() then
        local lblText = WorldMapFrameAreaLabel:GetText()
        if lblText and not lblText:find("%(%d+%-%d+%)") then
            local lMin, lMax = GetZoneLevelInfo(nil, lblText)
            if lMin and lMax then
                local rangeTag = FormatZoneLevelRange(lMin, lMax)
                if rangeTag then
                    WorldMapFrameAreaLabel:SetText(lblText .. " " .. rangeTag)
                end
            end
        end
    end

    -- 3. Determine what to show in the top header banner (Hovered zone on continent, or Current open zone)
    local minLvl, maxLvl, zName = hoverMin, hoverMax, hoverName
    if not minLvl or not maxLvl then
        local mapInfo = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        minLvl, maxLvl, zName = GetZoneLevelInfo(mapID, mapInfo and mapInfo.name)
    end

    if minLvl and maxLvl and zName then
        local rangeTag = FormatZoneLevelRange(minLvl, maxLvl)
        if rangeTag then
            zoneLevelBanner.text:SetText("|cffffffff" .. zName .. "|r " .. rangeTag)
            zoneLevelBanner:Show()
            return
        end
    end

    zoneLevelBanner:Hide()
end

function ns.RefreshZoneLevelDisplay()
    UpdateZoneLevelBanner()
end

-- Hook into Blizzard's AreaLabelDataProvider on the WorldMapFrame so hovering over zones on a continent map
-- natively appends the (##-##) level range right onto the floating zone title
local function HookMapAreaLabels()
    if not WorldMapFrame or not WorldMapFrame.dataProviders then return end
    for provider in pairs(WorldMapFrame.dataProviders) do
        if provider.Label and provider.Label.Name and not provider._jzHooked then
            provider._jzHooked = true
            if provider.Label.EvaluateLabels then
                hooksecurefunc(provider.Label, "EvaluateLabels", function(labelFrame)
                    if not ns.db or not ns.db.flightPaths or ns.db.flightPaths.showZoneLevels == false then
                        return
                    end
                    local nameFS = labelFrame.Name
                    if nameFS and nameFS.GetText then
                        local text = nameFS:GetText()
                        if text and not text:find("%(%d+%-%d+%)") then
                            local minL, maxL = GetZoneLevelInfo(nil, text)
                            if minL and maxL then
                                local rangeTag = FormatZoneLevelRange(minL, maxL)
                                if rangeTag then
                                    nameFS:SetText(text .. " " .. rangeTag)
                                end
                            end
                        end
                    end
                end)
            end
        end
    end
end

-- Create a small toggle button on the World Map header/corner for quick switching
local function CreateWorldMapToggleButton()
    if worldMapToggleBtn or not WorldMapFrame then return end

    local btn = CreateFrame("Button", "JZAddonWorldMapFPButton", WorldMapFrame, "UIPanelButtonTemplate")
    btn:SetSize(90, 22)
    btn:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -65, -32)
    btn:SetFrameStrata("HIGH")
    btn:SetFrameLevel((WorldMapFrame:GetFrameLevel() or 10) + 100)

    local label = btn:GetFontString() or btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    btn.text = label
    btn:SetText("FP: Missing")

    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            ns.db.flightPaths.enabled = not ns.db.flightPaths.enabled
        else
            if not ns.db.flightPaths.enabled then
                ns.db.flightPaths.enabled = true
                ns.db.flightPaths.showDiscovered = false
            else
                ns.db.flightPaths.showDiscovered = not ns.db.flightPaths.showDiscovered
            end
        end
        ns.RefreshFlightPins()
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine("Skiedude Custom Addon - Flight Paths", 0, 0.8, 1)
        GameTooltip:AddLine("Left-Click: Toggle Missing Only / All", 1, 1, 1)
        GameTooltip:AddLine("Right-Click: Turn Pins On / Off", 1, 1, 1)
        GameTooltip:AddLine("Right-Click any Pin: Mark Claimed/Unclaimed", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    worldMapToggleBtn = btn
end

function ns.InitFlightPaths()
    local fpEventFrame = CreateFrame("Frame")
    local events = {
        "TAXIMAP_OPENED",
        "UI_INFO_MESSAGE",
        "PLAYER_ENTERING_WORLD",
        "ZONE_CHANGED_NEW_AREA",
    }
    for _, ev in ipairs(events) do
        pcall(fpEventFrame.RegisterEvent, fpEventFrame, ev)
    end

    fpEventFrame:SetScript("OnEvent", function(self, event, arg1, arg2)
        if event == "TAXIMAP_OPENED" then
            ScanOpenTaxiMap()
        elseif event == "UI_INFO_MESSAGE" then
            -- If "New flight path discovered!" fires, mark the closest flight master in the current zone as known
            local msg = type(arg2) == "string" and arg2 or (type(arg1) == "string" and arg1 or nil)
            if msg and ERR_NEWTAXIPATH and msg == ERR_NEWTAXIPATH then
                local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
                local pos = mapID and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
                if mapID and pos then
                    local px, py = pos:GetXY()
                    local bestEntry, bestDist = nil, 999
                    for _, entry in ipairs(ns.FlightMasters or {}) do
                        if entry.uiMapID == mapID and MatchesPlayerFaction(entry.faction) then
                            local dx = (entry.x / 100) - px
                            local dy = (entry.y / 100) - py
                            local dist = dx * dx + dy * dy
                            if dist < bestDist then
                                bestDist = dist
                                bestEntry = entry
                            end
                        end
                    end
                    if bestEntry and bestDist < 0.02 then
                        local charDB = ns.GetCharDB()
                        charDB.knownNodes[bestEntry.name:lower()] = true
                        charDB.knownNodes[NormalizeNodeName(bestEntry.name)] = true
                    end
                end
            end
        else
            if WorldMapFrame and WorldMapFrame:IsShown() then
                ns.RefreshFlightPins()
            end
        end
    end)

    -- Hook into WorldMapFrame to refresh pins whenever the map opens or changes zone/zoom
    if WorldMapFrame then
        CreateWorldMapToggleButton()
        HookMapAreaLabels()

        -- Lightweight OnUpdate while WorldMapFrame is open so hovering zones on continent map updates the level range
        if not mapHoverUpdater then
            mapHoverUpdater = CreateFrame("Frame", nil, WorldMapFrame)
            local elapsedAcc = 0
            mapHoverUpdater:SetScript("OnUpdate", function(self, elapsed)
                elapsedAcc = elapsedAcc + (elapsed or 0.05)
                if elapsedAcc >= 0.1 then
                    elapsedAcc = 0
                    UpdateZoneLevelBanner()
                end
            end)
        end

        WorldMapFrame:HookScript("OnShow", function()
            HookMapAreaLabels()
            ns.RefreshFlightPins()
        end)

        if WorldMapFrame.SetMapID then
            hooksecurefunc(WorldMapFrame, "SetMapID", function()
                ns.RefreshFlightPins()
            end)
        end

        if WorldMapFrame.OnMapChanged then
            hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
                ns.RefreshFlightPins()
            end)
        end

        local canvas = WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
        if canvas then
            canvas:HookScript("OnSizeChanged", function()
                if WorldMapFrame:IsShown() then
                    ns.RefreshFlightPins()
                end
            end)
        end
    end
end
