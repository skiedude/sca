local _, ns = ...

local isSorting = false
local pendingAfterCombat = false
local pendingAfterMapClose = false
local mapPollActive = false
local sortTimerSeq = 0
local ignoreEventsUntil = 0
local lastFailedOrder = nil
local addMode = "prepend" -- Adds highest->lowest for LIFO watch insertion; auto-verifies index 1

local function Now()
    return (GetTime and GetTime()) or 0
end

local function IsMapOrQuestLogOpen()
    if _G.WorldMapFrame and _G.WorldMapFrame.IsShown and _G.WorldMapFrame:IsShown() then
        return true
    end
    if _G.QuestLogFrame and _G.QuestLogFrame.IsShown and _G.QuestLogFrame:IsShown() then
        return true
    end
    return false
end

local function GetSuperTracked()
    if C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID then
        local ok, id = pcall(C_SuperTrack.GetSuperTrackedQuestID)
        if ok and id and id > 0 then return id end
    end
    if C_QuestLog and C_QuestLog.GetSuperTrackedQuestID then
        local ok, id = pcall(C_QuestLog.GetSuperTrackedQuestID)
        if ok and id and id > 0 then return id end
    end
    return 0
end

local function SetSuperTracked(questID)
    if not questID or questID <= 0 then return end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
        if pcall(C_SuperTrack.SetSuperTrackedQuestID, questID) then return end
    end
    if C_QuestLog and C_QuestLog.SetSuperTrackedQuestID then
        pcall(C_QuestLog.SetSuperTrackedQuestID, questID)
    end
end

local function GetQuestLevelAndTitle(questID)
    local level, title

    if questID and questID > 0 and C_QuestLog then
        if C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetInfo then
            local okIdx, logIndex = pcall(C_QuestLog.GetLogIndexForQuestID, questID)
            if okIdx and logIndex and logIndex > 0 then
                local okInfo, info = pcall(C_QuestLog.GetInfo, logIndex)
                if okInfo and type(info) == "table" then
                    level = info.level
                    title = info.title
                end
            end
        end
        if (not level or level <= 0) and C_QuestLog.GetQuestDifficultyLevel then
            local okLvl, lvl = pcall(C_QuestLog.GetQuestDifficultyLevel, questID)
            if okLvl and lvl then
                level = lvl
            end
        end
        if (not title or title == "") and C_QuestLog.GetTitleForQuestID then
            local okTitle, t = pcall(C_QuestLog.GetTitleForQuestID, questID)
            if okTitle and t then
                title = t
            end
        end
    end

    level = tonumber(level)
    if not level or level <= 0 then
        level = 999
    end
    title = tostring(title or "")
    return level, title
end

local function StartMapCloseWait()
    if mapPollActive then return end
    if not (C_Timer and C_Timer.After) then return end
    mapPollActive = true

    local function Poll()
        if not pendingAfterMapClose then
            mapPollActive = false
            return
        end
        if IsMapOrQuestLogOpen() then
            C_Timer.After(0.2, Poll)
            return
        end
        mapPollActive = false
        pendingAfterMapClose = false
        C_Timer.After(0.1, function()
            ns.SortQuestTracker(false)
        end)
    end

    C_Timer.After(0.2, Poll)
end

local function SortModernWatchList(force)
    local numWatches = C_QuestLog.GetNumQuestWatches() or 0
    if numWatches < 2 then
        lastFailedOrder = nil
        return false
    end

    local watched = {}
    for i = 1, numWatches do
        local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if questID and questID > 0 then
            local level, title = GetQuestLevelAndTitle(questID)
            local watchType = nil
            if C_QuestLog.GetQuestWatchType then
                local okType, wt = pcall(C_QuestLog.GetQuestWatchType, questID)
                if okType then
                    watchType = wt
                end
            end
            table.insert(watched, {
                questID = questID,
                level = level,
                title = title,
                lowerTitle = title:lower(),
                watchType = watchType,
            })
        end
    end

    if #watched < 2 then
        lastFailedOrder = nil
        return false
    end

    local sorted = {}
    for i = 1, #watched do
        sorted[i] = watched[i]
    end
    table.sort(sorted, function(a, b)
        if a.level ~= b.level then
            return a.level < b.level -- lowest level at top
        end
        if a.lowerTitle ~= b.lowerTitle then
            return a.lowerTitle < b.lowerTitle
        end
        return a.questID < b.questID
    end)

    -- Already in lowest-level-first order: do nothing (zero churn)
    local alreadyLowestFirst = true
    local orderParts = {}
    for i = 1, #watched do
        orderParts[i] = tostring(watched[i].questID)
        if watched[i].questID ~= sorted[i].questID then
            alreadyLowestFirst = false
        end
    end
    if alreadyLowestFirst then
        lastFailedOrder = nil
        return false
    end

    -- Circuit-breaker: if a previous attempt on this exact order could not change it, don't loop
    local currentOrder = table.concat(orderParts, ",")
    if not force and currentOrder == lastFailedOrder then
        return false
    end

    local superTracked = GetSuperTracked()

    local function AddItem(item)
        if item.watchType ~= nil then
            if not pcall(C_QuestLog.AddQuestWatch, item.questID, item.watchType) then
                C_QuestLog.AddQuestWatch(item.questID)
            end
        else
            C_QuestLog.AddQuestWatch(item.questID)
        end
    end

    local function ApplyOrder(mode)
        for i = #watched, 1, -1 do
            C_QuestLog.RemoveQuestWatch(watched[i].questID)
        end
        if mode == "prepend" then
            for i = #sorted, 1, -1 do
                AddItem(sorted[i])
            end
        else
            for i = 1, #sorted do
                AddItem(sorted[i])
            end
        end
    end

    isSorting = true
    local ok, err = pcall(function()
        ApplyOrder(addMode)
        -- Auto-verify index 1 holds the lowest-level quest; if client appends instead, flip once
        local firstID = C_QuestLog.GetQuestIDForQuestWatchIndex(1)
        if firstID == sorted[#sorted].questID and sorted[1].questID ~= sorted[#sorted].questID then
            addMode = (addMode == "prepend") and "append" or "prepend"
            ApplyOrder(addMode)
        end
        if superTracked and superTracked > 0 then
            SetSuperTracked(superTracked)
        end
    end)
    isSorting = false
    ignoreEventsUntil = Now() + 0.15

    if not ok then
        lastFailedOrder = currentOrder
        if ns.Print then
            ns.Print("|cffff5555Quest sort error:|r " .. tostring(err))
        end
        return false
    end

    -- Verify the sort actually took effect; if not, record order to prevent any retry loop
    local afterParts = {}
    local matchesSorted = true
    local afterNum = C_QuestLog.GetNumQuestWatches() or 0
    for i = 1, afterNum do
        local qid = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        afterParts[i] = tostring(qid or 0)
        if not sorted[i] or qid ~= sorted[i].questID then
            matchesSorted = false
        end
    end
    if matchesSorted and afterNum == #sorted then
        lastFailedOrder = nil
    else
        lastFailedOrder = table.concat(afterParts, ",")
    end

    return true
end

function ns.SortQuestTracker(force)
    if isSorting then return false end
    if not (ns.db and ns.db.questSort and ns.db.questSort.enabled ~= false) then
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        pendingAfterCombat = true
        return false
    end
    if not force and IsMapOrQuestLogOpen() then
        pendingAfterMapClose = true
        StartMapCloseWait()
        return false
    end

    pendingAfterCombat = false
    pendingAfterMapClose = false

    if C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex
        and C_QuestLog.RemoveQuestWatch and C_QuestLog.AddQuestWatch then
        return SortModernWatchList(force)
    end
    return false
end

function ns.PrintQuestSortDebug()
    ns.Print("QuestSort: native C_QuestLog (" .. addMode .. "), enabled=" .. tostring(ns.db and ns.db.questSort and ns.db.questSort.enabled ~= false))
    if C_QuestLog and C_QuestLog.GetNumQuestWatches then
        local n = C_QuestLog.GetNumQuestWatches() or 0
        ns.Print("Tracked quests (" .. n .. "):")
        for i = 1, n do
            local qid = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
            local lvl, title = GetQuestLevelAndTitle(qid)
            print(string.format("  %d. [%d] %s (ID %s)", i, lvl, title, tostring(qid)))
        end
    end
end

local function ScheduleSort(delay, bypassIgnore)
    if isSorting then return end
    if not bypassIgnore and Now() < ignoreEventsUntil then return end
    if not (ns.db and ns.db.questSort and ns.db.questSort.enabled ~= false) then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        pendingAfterCombat = true
        return
    end
    if IsMapOrQuestLogOpen() then
        pendingAfterMapClose = true
        StartMapCloseWait()
        return
    end

    sortTimerSeq = sortTimerSeq + 1
    local mySeq = sortTimerSeq
    if C_Timer and C_Timer.After then
        C_Timer.After(delay or 0.35, function()
            if mySeq ~= sortTimerSeq then return end
            if not bypassIgnore and Now() < ignoreEventsUntil then return end
            ns.SortQuestTracker(false)
        end)
    else
        ns.SortQuestTracker(false)
    end
end

function ns.InitQuestSort()
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    ev:RegisterEvent("QUEST_WATCH_LIST_CHANGED")
    ev:RegisterEvent("QUEST_ACCEPTED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")

    ev:SetScript("OnEvent", function(_, event)
        if isSorting then return end

        if event == "PLAYER_REGEN_ENABLED" then
            if pendingAfterCombat then
                pendingAfterCombat = false
                ScheduleSort(0.25, true)
            end
        elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
            lastFailedOrder = nil
            ScheduleSort(0.9, true)
        elseif event == "QUEST_WATCH_LIST_CHANGED" or event == "QUEST_ACCEPTED" then
            if Now() < ignoreEventsUntil then return end
            ScheduleSort(0.25, false)
        end
    end)

    ScheduleSort(0.8, true)
end
