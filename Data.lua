local addonName, ns = ...

-- Comprehensive database of all Flight Masters in WoW Forever (1.60.1)
-- Includes all classic zones + custom WoW Forever zones (Riverglades 2548, Mount Hyjal 2482).
-- Coordinates are in 0-100 percentage format on the respective zone uiMapID.
ns.FlightMasters = {
    -- ==========================================
    -- EASTERN KINGDOMS
    -- ==========================================
    -- Stormwind City (1453) & Elwynn Forest (1429)
    { uiMapID = 1453, x = 66.2, y = 62.4, name = "Stormwind, Elwynn", npc = "Dungar Longdrink", faction = "Alliance" },
    -- Ironforge (1455) & Dun Morogh (1426)
    { uiMapID = 1455, x = 55.8, y = 48.0, name = "Ironforge, Dun Morogh", npc = "Gryth Thurden", faction = "Alliance" },
    -- Undercity (1458) & Tirisfal Glades (1420)
    { uiMapID = 1458, x = 63.4, y = 48.6, name = "Undercity, Tirisfal", npc = "Michael Garrett", faction = "Horde" },
    -- Arathi Highlands (1417)
    { uiMapID = 1417, x = 45.6, y = 46.0, name = "Refuge Pointe, Arathi", npc = "Cedrik Prose", faction = "Alliance" },
    { uiMapID = 1417, x = 73.0, y = 32.6, name = "Hammerfall, Arathi", npc = "Urda", faction = "Horde" },
    -- Badlands (1418)
    { uiMapID = 1418, x = 4.0,  y = 44.8, name = "Kargath, Badlands", npc = "Gorrik", faction = "Horde" },
    -- Blasted Lands (1419)
    { uiMapID = 1419, x = 65.4, y = 24.4, name = "Nethergarde Keep, Blasted Lands", npc = "Alexandra Constantine", faction = "Alliance" },
    -- Silverpine Forest (1421)
    { uiMapID = 1421, x = 45.4, y = 42.4, name = "The Sepulcher, Silverpine Forest", npc = "Karos Razok", faction = "Horde" },
    -- Western Plaguelands (1422)
    { uiMapID = 1422, x = 42.8, y = 85.0, name = "Chillwind Camp, Western Plaguelands", npc = "Bibilfaz Featherwhistle", faction = "Alliance" },
    -- Eastern Plaguelands (1423)
    { uiMapID = 1423, x = 81.6, y = 59.2, name = "Light's Hope Chapel, Eastern Plaguelands", npc = "Khaelyn Steelwing", faction = "Alliance" },
    { uiMapID = 1423, x = 80.2, y = 57.0, name = "Light's Hope Chapel, Eastern Plaguelands", npc = "Georgia", faction = "Horde" },
    -- Hillsbrad Foothills (1424)
    { uiMapID = 1424, x = 49.4, y = 52.2, name = "Southshore, Hillsbrad", npc = "Darla Harris", faction = "Alliance" },
    { uiMapID = 1424, x = 60.2, y = 18.6, name = "Tarren Mill, Hillsbrad", npc = "Zarise", faction = "Horde" },
    -- The Hinterlands (1425)
    { uiMapID = 1425, x = 11.0, y = 46.0, name = "Aerie Peak, The Hinterlands", npc = "Guthrum Thunderfist", faction = "Alliance" },
    { uiMapID = 1425, x = 81.6, y = 81.8, name = "Revantusk Village, The Hinterlands", npc = "Gorkas", faction = "Horde" },
    -- Searing Gorge (1427)
    { uiMapID = 1427, x = 37.8, y = 30.6, name = "Thorium Point, Searing Gorge", npc = "Lanie Reed", faction = "Alliance" },
    { uiMapID = 1427, x = 34.8, y = 30.8, name = "Thorium Point, Searing Gorge", npc = "Grisha", faction = "Horde" },
    -- Burning Steppes (1428)
    { uiMapID = 1428, x = 84.4, y = 68.2, name = "Morgan's Vigil, Burning Steppes", npc = "Borgus Stoutarm", faction = "Alliance" },
    { uiMapID = 1428, x = 65.6, y = 24.2, name = "Flame Crest, Burning Steppes", npc = "Vahgruk", faction = "Horde" },
    -- Duskwood (1431)
    { uiMapID = 1431, x = 77.4, y = 44.4, name = "Darkshire, Duskwood", npc = "Felicia Maline", faction = "Alliance" },
    -- Loch Modan (1432)
    { uiMapID = 1432, x = 33.8, y = 50.8, name = "Thelsamar, Loch Modan", npc = "Thorgrum Borrelson", faction = "Alliance" },
    -- Redridge Mountains (1433)
    { uiMapID = 1433, x = 30.6, y = 59.4, name = "Lakeshire, Redridge", npc = "Ariena Stormfeather", faction = "Alliance" },
    -- Stranglethorn Vale (1434)
    { uiMapID = 1434, x = 27.4, y = 77.8, name = "Booty Bay, Stranglethorn", npc = "Gyll", faction = "Alliance" },
    { uiMapID = 1434, x = 26.8, y = 77.0, name = "Booty Bay, Stranglethorn", npc = "Gringer", faction = "Horde" },
    { uiMapID = 1434, x = 32.4, y = 29.2, name = "Grom'gol, Stranglethorn", npc = "Thysta", faction = "Horde" },
    -- Swamp of Sorrows (1435)
    { uiMapID = 1435, x = 46.0, y = 54.6, name = "Stonard, Swamp of Sorrows", npc = "Breyk", faction = "Horde" },
    -- Westfall (1436)
    { uiMapID = 1436, x = 56.4, y = 52.6, name = "Sentinel Hill, Westfall", npc = "Thor", faction = "Alliance" },
    -- Wetlands (1437)
    { uiMapID = 1437, x = 9.4,  y = 59.6, name = "Menethil Harbor, Wetlands", npc = "Shellei Brondir", faction = "Alliance" },
    -- Riverglades (2548 - WoW Forever custom zone)
    { uiMapID = 2548, x = 60.6, y = 81.4, name = "Farholde Keep, Riverglades", npc = "Gretchen Mayberry", faction = "Alliance" },
    { uiMapID = 2548, x = 59.6, y = 45.1, name = "Rog'mar, Riverglades", npc = "Grakna", faction = "Horde" },

    -- ==========================================
    -- KALIMDOR
    -- ==========================================
    -- Orgrimmar (1454) & Durotar (1411)
    { uiMapID = 1454, x = 45.2, y = 63.8, name = "Orgrimmar, Durotar", npc = "Doras", faction = "Horde" },
    -- Thunder Bluff (1456) & Mulgore (1412)
    { uiMapID = 1456, x = 46.8, y = 50.0, name = "Thunder Bluff, Mulgore", npc = "Tal", faction = "Horde" },
    -- The Barrens (1413)
    { uiMapID = 1413, x = 51.4, y = 30.2, name = "The Crossroads, The Barrens", npc = "Devrak", faction = "Horde" },
    { uiMapID = 1413, x = 44.4, y = 59.0, name = "Camp Taurajo, The Barrens", npc = "Omusa Thunderhorn", faction = "Horde" },
    { uiMapID = 1413, x = 63.0, y = 37.2, name = "Ratchet, The Barrens", npc = "Bragok", faction = "Neutral" },
    -- Teldrassil (1438)
    { uiMapID = 1438, x = 58.4, y = 94.0, name = "Rut'theran Village, Teldrassil", npc = "Vesprystus", faction = "Alliance" },
    -- Darkshore (1439)
    { uiMapID = 1439, x = 36.4, y = 45.6, name = "Auberdine, Darkshore", npc = "Caylais Moonfeather", faction = "Alliance" },
    -- Ashenvale (1440)
    { uiMapID = 1440, x = 34.4, y = 48.0, name = "Astranaar, Ashenvale", npc = "Daelyshia", faction = "Alliance" },
    { uiMapID = 1440, x = 73.2, y = 61.6, name = "Splintertree Post, Ashenvale", npc = "Vhulgra", faction = "Horde" },
    { uiMapID = 1440, x = 12.2, y = 33.8, name = "Zoram'gar Outpost, Ashenvale", npc = "Andruk", faction = "Horde" },
    -- Thousand Needles (1441)
    { uiMapID = 1441, x = 45.0, y = 49.2, name = "Freewind Post, Thousand Needles", npc = "Nyse", faction = "Horde" },
    -- Stonetalon Mountains (1442)
    { uiMapID = 1442, x = 36.4, y = 7.2,  name = "Stonetalon Peak, Stonetalon Mountains", npc = "Teloren", faction = "Alliance" },
    { uiMapID = 1442, x = 45.2, y = 59.8, name = "Sun Rock Retreat, Stonetalon Mountains", npc = "Tharm", faction = "Horde" },
    -- Desolace (1443)
    { uiMapID = 1443, x = 64.6, y = 10.4, name = "Nijel's Point, Desolace", npc = "Baritanas Skyriver", faction = "Alliance" },
    { uiMapID = 1443, x = 21.6, y = 74.0, name = "Shadowprey Village, Desolace", npc = "Thalon", faction = "Horde" },
    -- Feralas (1444)
    { uiMapID = 1444, x = 30.2, y = 43.2, name = "Feathermoon, Feralas", npc = "Fyldren Moonfeather", faction = "Alliance" },
    { uiMapID = 1444, x = 89.4, y = 45.8, name = "Thalanaar, Feralas", npc = "Thyssiana", faction = "Alliance" },
    { uiMapID = 1444, x = 75.4, y = 44.2, name = "Camp Mojache, Feralas", npc = "Shyn", faction = "Horde" },
    -- Dustwallow Marsh (1445)
    { uiMapID = 1445, x = 67.4, y = 51.2, name = "Theramore, Dustwallow Marsh", npc = "Baldruc", faction = "Alliance" },
    { uiMapID = 1445, x = 35.6, y = 31.8, name = "Brackenwall Village, Dustwallow Marsh", npc = "Shardi", faction = "Horde" },
    -- Tanaris (1446)
    { uiMapID = 1446, x = 51.0, y = 29.2, name = "Gadgetzan, Tanaris", npc = "Bera Stonehammer", faction = "Alliance" },
    { uiMapID = 1446, x = 51.6, y = 25.4, name = "Gadgetzan, Tanaris", npc = "Bulkrek Ragefist", faction = "Horde" },
    -- Azshara (1447)
    { uiMapID = 1447, x = 11.8, y = 77.4, name = "Talrendis Point, Azshara", npc = "Jarrodenus", faction = "Alliance" },
    { uiMapID = 1447, x = 22.0, y = 49.6, name = "Valormok, Azshara", npc = "Kroum", faction = "Horde" },
    -- Felwood (1448)
    { uiMapID = 1448, x = 62.4, y = 24.2, name = "Talonbranch Glade, Felwood", npc = "Mishellena", faction = "Alliance" },
    { uiMapID = 1448, x = 34.4, y = 53.8, name = "Bloodvenom Post, Felwood", npc = "Brakkar", faction = "Horde" },
    -- Un'Goro Crater (1449)
    { uiMapID = 1449, x = 45.2, y = 5.8,  name = "Marshal's Refuge, Un'Goro Crater", npc = "Gryfe", faction = "Neutral" },
    -- Moonglade (1450)
    { uiMapID = 1450, x = 48.0, y = 67.2, name = "Moonglade", npc = "Sindrayl", faction = "Alliance" },
    { uiMapID = 1450, x = 32.2, y = 66.4, name = "Moonglade", npc = "Faustron", faction = "Horde" },
    -- Silithus (1451)
    { uiMapID = 1451, x = 50.6, y = 34.4, name = "Cenarion Hold, Silithus", npc = "Cloud Skydancer", faction = "Alliance" },
    { uiMapID = 1451, x = 48.8, y = 36.6, name = "Cenarion Hold, Silithus", npc = "Runk Windtamer", faction = "Horde" },
    -- Winterspring (1452)
    { uiMapID = 1452, x = 62.2, y = 36.6, name = "Everlook, Winterspring", npc = "Maethrya", faction = "Alliance" },
    { uiMapID = 1452, x = 60.4, y = 36.4, name = "Everlook, Winterspring", npc = "Yugrek", faction = "Horde" },
    -- Mount Hyjal (2482 - WoW Forever custom zone)
    { uiMapID = 2482, x = 55.0, y = 82.8, name = "Tainted Foothills, Mount Hyjal", npc = "Bluebell", faction = "Neutral" },
    { uiMapID = 2482, x = 68.6, y = 44.0, name = "Summit of Eternity, Mount Hyjal", npc = "Fayran Elthas", faction = "Neutral" },
}

-- Zone level ranges for WoW Forever (1.60.1), indexed by uiMapID and normalized zone name
ns.ZoneLevelsByID = {
    -- Eastern Kingdoms
    [1429] = { min = 1,  max = 10, name = "Elwynn Forest" },
    [1426] = { min = 1,  max = 10, name = "Dun Morogh" },
    [1420] = { min = 1,  max = 10, name = "Tirisfal Glades" },
    [1432] = { min = 10, max = 20, name = "Loch Modan" },
    [1436] = { min = 10, max = 20, name = "Westfall" },
    [1421] = { min = 10, max = 20, name = "Silverpine Forest" },
    [1433] = { min = 15, max = 25, name = "Redridge Mountains" },
    [1431] = { min = 18, max = 30, name = "Duskwood" },
    [1424] = { min = 20, max = 30, name = "Hillsbrad Foothills" },
    [1437] = { min = 20, max = 30, name = "Wetlands" },
    [1416] = { min = 30, max = 40, name = "Alterac Mountains" },
    [1417] = { min = 30, max = 40, name = "Arathi Highlands" },
    [1434] = { min = 30, max = 45, name = "Stranglethorn Vale" },
    [2548] = { min = 35, max = 45, name = "The Riverglades" }, -- WoW Forever custom zone
    [1418] = { min = 35, max = 45, name = "Badlands" },
    [1435] = { min = 35, max = 45, name = "Swamp of Sorrows" },
    [1425] = { min = 40, max = 50, name = "The Hinterlands" },
    [1427] = { min = 43, max = 50, name = "Searing Gorge" },
    [1419] = { min = 45, max = 55, name = "Blasted Lands" },
    [1428] = { min = 50, max = 58, name = "Burning Steppes" },
    [1422] = { min = 51, max = 58, name = "Western Plaguelands" },
    [1423] = { min = 53, max = 60, name = "Eastern Plaguelands" },
    [1430] = { min = 55, max = 60, name = "Deadwind Pass" },

    -- Kalimdor
    [1411] = { min = 1,  max = 10, name = "Durotar" },
    [1412] = { min = 1,  max = 10, name = "Mulgore" },
    [1438] = { min = 1,  max = 10, name = "Teldrassil" },
    [2991] = { min = 1,  max = 12, name = "Zephras Isle" },    -- WoW Forever custom zone
    [2521] = { min = 1,  max = 12, name = "Zephras Isle" },
    [2665] = { min = 1,  max = 12, name = "Zephras Isle" },
    [1439] = { min = 10, max = 20, name = "Darkshore" },
    [1413] = { min = 10, max = 25, name = "The Barrens" },
    [1442] = { min = 15, max = 27, name = "Stonetalon Mountains" },
    [1440] = { min = 18, max = 30, name = "Ashenvale" },
    [1441] = { min = 25, max = 35, name = "Thousand Needles" },
    [1443] = { min = 30, max = 40, name = "Desolace" },
    [1445] = { min = 35, max = 45, name = "Dustwallow Marsh" },
    [2652] = { min = 35, max = 45, name = "Shen'dralas" },     -- WoW Forever custom zone
    [1444] = { min = 40, max = 50, name = "Feralas" },
    [1446] = { min = 40, max = 50, name = "Tanaris" },
    [1447] = { min = 45, max = 55, name = "Azshara" },
    [1448] = { min = 48, max = 55, name = "Felwood" },
    [1449] = { min = 48, max = 55, name = "Un'Goro Crater" },
    [1452] = { min = 53, max = 60, name = "Winterspring" },
    [1451] = { min = 55, max = 60, name = "Silithus" },
    [2482] = { min = 58, max = 60, name = "Mount Hyjal" },     -- WoW Forever custom zone
}

ns.ZoneLevelsByName = {}
for _, info in pairs(ns.ZoneLevelsByID) do
    ns.ZoneLevelsByName[info.name:lower()] = info
end
ns.ZoneLevelsByName["riverglades"] = ns.ZoneLevelsByID[2548]
ns.ZoneLevelsByName["the riverglades"] = ns.ZoneLevelsByID[2548]
ns.ZoneLevelsByName["hyjal"] = ns.ZoneLevelsByID[2482]
ns.ZoneLevelsByName["mount hyjal"] = ns.ZoneLevelsByID[2482]
ns.ZoneLevelsByName["shen'dralas"] = ns.ZoneLevelsByID[2652]
ns.ZoneLevelsByName["shendralas"] = ns.ZoneLevelsByID[2652]
ns.ZoneLevelsByName["shen'dralar"] = ns.ZoneLevelsByID[2652]
ns.ZoneLevelsByName["zephras isle"] = ns.ZoneLevelsByID[2991]

------------------------------------------------------------------------
-- Radial Menu Presets (Committed to Repo for Steam Deck / Multi-Device Sync)
--
-- Workflow:
--   1. Edit your radials in-game (/ski radial), then click "Export Lua"
--      (or run /ski radial export) and press Ctrl+C.
--   2. Paste/replace your class block below, commit, tag & push to GitHub.
--   3. Update the addon via WoWDeck on Steam Deck:
--      - Fresh characters automatically load their class presets on login.
--      - Existing characters can click "Load Presets" (/ski radial presets)
--        to pull in newly added presets without overwriting local edits
--        (Shift-click or /ski radial presets overwrite to overwrite matches).
------------------------------------------------------------------------
ns.RadialPresets = ns.RadialPresets or {}

ns.RadialPresets.SHAMAN = {
    {
        name = "Weapons/shields",
        slots = {
            [1] = { kind = "spell", id = 8024, name = "Flametongue Weapon" },
            [2] = { kind = "spell", id = 8033, name = "Frostbrand Weapon" },
            [3] = { kind = "spell", id = 8017, name = "Rockbiter Weapon" },
            [4] = { kind = "spell", id = 325,  name = "Lightning Shield" },
            [5] = { kind = "spell", id = 2008, name = "Ancestral Spirit" },
        },
    },
    {
        name = "Earth Totems",
        slots = {
            [1] = { kind = "spell", id = 2484, name = "Earthbind Totem" },
            [2] = { kind = "spell", id = 8154, name = "Stoneskin Totem" },
            [3] = { kind = "spell", id = 8075, name = "Strength of Earth Totem" },
            [5] = { kind = "spell", id = 8143, name = "Tremor Totem" },
            [7] = { kind = "spell", id = 6390, name = "Stoneclaw Totem" },
        },
    },
    {
        name = "Water Totems",
        slots = {
            [1] = { kind = "spell", id = 5394, name = "Healing Stream Totem" },
            [2] = { kind = "spell", id = 8166, name = "Poison Cleansing Totem" },
        },
    },
    {
        name = "Recall",
        slots = {
            [1] = { kind = "spell", id = 66842,  name = "Call of the Elements" },
            [3] = { kind = "spell", id = 437009, name = "Totemic Call" },
            [5] = { kind = "spell", id = 36936,  name = "Totemic Recall" },
        },
    },
}


