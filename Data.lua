-- Herb Scout: the herbs, the skill each needs, and the zones they grow in.
--
-- The zone lists are a starting guide, best zones first. The addon adds to them as you play: every zone you pick a
-- herb in, and every zone GatherMate2 knows nodes in, shows up under that herb too.

local _, ns = ...

-- zones by their map ID (the same IDs GatherMate2 and TomTom use): English name and the zone's level range
local ZONES = {
    [1411] = { "Durotar", 1, 10 },            [1412] = { "Mulgore", 1, 10 },
    [1413] = { "The Barrens", 10, 25 },       [1416] = { "Alterac Mountains", 30, 40 },
    [1417] = { "Arathi Highlands", 30, 40 },  [1418] = { "Badlands", 35, 45 },
    [1419] = { "Blasted Lands", 45, 55 },     [1420] = { "Tirisfal Glades", 1, 10 },
    [1421] = { "Silverpine Forest", 10, 20 }, [1422] = { "Western Plaguelands", 51, 58 },
    [1423] = { "Eastern Plaguelands", 53, 60 }, [1424] = { "Hillsbrad Foothills", 20, 30 },
    [1425] = { "The Hinterlands", 40, 50 },   [1426] = { "Dun Morogh", 1, 10 },
    [1427] = { "Searing Gorge", 43, 50 },     [1428] = { "Burning Steppes", 50, 58 },
    [1429] = { "Elwynn Forest", 1, 10 },      [1430] = { "Deadwind Pass", 55, 60 },
    [1431] = { "Duskwood", 18, 30 },          [1432] = { "Loch Modan", 10, 20 },
    [1433] = { "Redridge Mountains", 15, 25 }, [1434] = { "Stranglethorn Vale", 30, 45 },
    [1435] = { "Swamp of Sorrows", 35, 45 },  [1436] = { "Westfall", 10, 20 },
    [1437] = { "Wetlands", 20, 30 },          [1438] = { "Teldrassil", 1, 10 },
    [1439] = { "Darkshore", 10, 20 },         [1440] = { "Ashenvale", 18, 30 },
    [1441] = { "Thousand Needles", 25, 35 },  [1442] = { "Stonetalon Mountains", 15, 27 },
    [1443] = { "Desolace", 30, 40 },          [1444] = { "Feralas", 40, 50 },
    [1445] = { "Dustwallow Marsh", 35, 45 },  [1446] = { "Tanaris", 40, 50 },
    [1447] = { "Azshara", 45, 55 },           [1448] = { "Felwood", 48, 55 },
    [1449] = { "Un'Goro Crater", 48, 55 },    [1450] = { "Moonglade", 55, 60 },
    [1451] = { "Silithus", 55, 60 },          [1452] = { "Winterspring", 55, 60 },
}

-- id: the herb's item ID; skill: Herbalism needed to pick it; node: GatherMate2's node ID for it;
-- zones: where it grows; zoneNames: the same for zones WoW Forever added, whose map ID is looked up (see ns.AddZone);
-- extra: other herbs its node can give, with the share of nodes that give one (until learned)
local HERBS = {
    { id = 2447, name = "Peacebloom", skill = 1, node = 401,
      zones = { 1429, 1426, 1438, 1411, 1412, 1420, 1436, 1432, 1439, 1413, 1421 } },
    { id = 765, name = "Silverleaf", skill = 1, node = 402,
      zones = { 1429, 1426, 1438, 1411, 1412, 1420, 1436, 1432, 1439, 1413, 1421, 1433 } },
    { id = 2449, name = "Earthroot", skill = 15, node = 403,
      zones = { 1411, 1412, 1413, 1436, 1432, 1433, 1439, 1421, 1426, 1429, 1438, 1420, 1442 } },
    { id = 785, name = "Mageroyal", skill = 50, node = 404, extra = { [2452] = 0.15 },
      zones = { 1436, 1439, 1413, 1421, 1432, 1433, 1431, 1424, 1437, 1442, 1440 } },
    { id = 2450, name = "Briarthorn", skill = 70, node = 405, extra = { [2452] = 0.15 },
      zones = { 1436, 1439, 1413, 1421, 1432, 1433, 1431, 1424, 1437, 1442, 1440, 1441 } },
    { id = 3820, name = "Stranglekelp", skill = 85, node = 407,
      zones = { 1436, 1439, 1437, 1421, 1424, 1434, 1440, 1435, 1417, 1443, 1445, 1446, 1444 } },
    { id = 2453, name = "Bruiseweed", skill = 100, node = 408,
      zones = { 1413, 1442, 1440, 1433, 1431, 1437, 1424, 1441, 1417, 1434, 1443 } },
    { id = 3355, name = "Wild Steelbloom", skill = 115, node = 409,
      zones = { 1442, 1413, 1441, 1417, 1434, 1418, 1431, 1437, 1424, 1443, 1416 } },
    { id = 3369, name = "Grave Moss", skill = 120, node = 410,
      zones = { 1431, 1437, 1417, 1443, 1413 } },
    { id = 3356, name = "Kingsblood", skill = 125, node = 411,
      zones = { 1424, 1437, 1440, 1442, 1413, 1441, 1431, 1417, 1434, 1416, 1443, 1435, 1445 } },
    { id = 3357, name = "Liferoot", skill = 150, node = 412,
      zones = { 1437, 1424, 1417, 1434, 1416, 1435, 1445, 1443, 1440, 1444, 1422 } },
    { id = 3818, name = "Fadeleaf", skill = 160, node = 413,
      zones = { 1434, 1435, 1417, 1424, 1416, 1445, 1425 } },
    { id = 3821, name = "Goldthorn", skill = 170, node = 414,
      zones = { 1434, 1417, 1416, 1418, 1425, 1443, 1435, 1445, 1444, 1446, 1447 } },
    { id = 3358, name = "Khadgar's Whisker", skill = 185, node = 415,
      zones = { 1417, 1434, 1435, 1425, 1416, 1445, 1444, 1447 } },
    { id = 3819, name = "Wintersbite", skill = 195, node = 416, zones = { 1416 } },
    { id = 4625, name = "Firebloom", skill = 205, node = 417, zones = { 1427, 1418, 1446, 1419 } },
    { id = 8831, name = "Purple Lotus", skill = 210, node = 418, extra = { [8153] = 0.1 },
      zones = { 1446, 1444, 1447, 1434, 1425, 1440, 1418 } },
    { id = 8836, name = "Arthas' Tears", skill = 220, node = 420, zones = { 1422, 1423, 1448 } },
    { id = 8838, name = "Sungrass", skill = 230, node = 421,
      zones = { 1444, 1449, 1425, 1447, 1448, 1451, 1422, 1423, 1419 } },
    { id = 8839, name = "Blindweed", skill = 235, node = 422, zones = { 1435, 1449 } },
    { id = 8845, name = "Ghost Mushroom", skill = 245, node = 423, zones = { 1425, 1443 } },
    { id = 8846, name = "Gromsblood", skill = 250, node = 424, zones = { 1448, 1419, 1443, 1440 } },
    { id = 13464, name = "Golden Sansam", skill = 260, node = 425,
      zones = { 1444, 1449, 1447, 1448, 1425, 1428, 1435, 1451, 1423 } },
    { id = 13463, name = "Dreamfoil", skill = 270, node = 426,
      zones = { 1449, 1447, 1448, 1451, 1428, 1423, 1422 } },
    { id = 13465, name = "Mountain Silversage", skill = 280, node = 427,
      zones = { 1452, 1449, 1447, 1448, 1428, 1451, 1423, 1422 } },
    { id = 13466, name = "Plaguebloom", skill = 285, node = 428, zones = { 1423, 1422, 1448 } },
    { id = 13467, name = "Icecap", skill = 290, node = 429, zones = { 1452 } },
    { id = 13468, name = "Black Lotus", skill = 300, node = 431, always = true,   -- never a skip
       zones = { 1452, 1428, 1451, 1423 } },
    -- new in WoW Forever
    { id = 248821, name = "Demonsage", skill = 300, node = 4401, zones = {}, zoneNames = { "Mount Hyjal" } },
    { id = 248823, name = "Marefoil", skill = 300, zones = {}, zoneNames = { "Mount Hyjal" } },
}

-- herbs that only come out of other herbs' nodes: priced, and counted in the nodes that give them
local EXTRAS = {
    [2452] = "Swiftthistle",
    [8153] = "Wildvine",
}

local byItem, byNode = {}, {}
for _, h in ipairs(HERBS) do
    byItem[h.id] = h
    if h.node then byNode[h.node] = h end
end

-- Zones that aren't in the list above, like the ones WoW Forever added: known by their name in a herb's zoneNames, or
-- because you picked a herb there (force). They have no level range. Returns whether the zone is known now.
-- Mount Hyjal is there from the start under an ID of ours, until the game's map for it is found.
local KALIMDOR, HYJAL, HYJAL_NAME = 1414, -1, "Mount Hyjal"

local function MovePicks(from, to)
    for _, zones in pairs(ns.db and ns.db.picked or {}) do
        if zones[from] then
            zones[to] = (zones[to] or 0) + zones[from]
            zones[from] = nil
        end
    end
    local pace = ns.db and ns.db.pace
    if pace and pace[from] then   -- the time spent farming there goes along
        local p = pace[to] or { active = 0, nodes = 0 }
        p.active, p.nodes = p.active + pace[from].active, p.nodes + pace[from].nodes
        pace[to], pace[from] = p, nil
    end
end

local function GrowsIn(map, zone)
    local grows = false
    for _, h in ipairs(HERBS) do
        for _, name in ipairs(h.zoneNames or {}) do
            if name == zone then h.zones[#h.zones + 1] = map; grows = true end
        end
    end
    return grows
end

local function AddZone(map, force)
    if not map then return false end
    if ZONES[map] then return true end
    local ok, info
    if C_Map and C_Map.GetMapInfo then ok, info = pcall(C_Map.GetMapInfo, map) end
    if not ok or not info or not info.name or (info.mapType or 3) <= 2 then return false end   -- 2 = a continent
    if not (GrowsIn(map, info.name) or force) then return false end
    ZONES[map] = { info.name }
    if info.name == HYJAL_NAME and ZONES[HYJAL] then   -- the real map takes over
        ZONES[HYJAL] = nil
        for _, h in ipairs(HERBS) do
            for k = #h.zones, 1, -1 do if h.zones[k] == HYJAL then table.remove(h.zones, k) end end
        end
        MovePicks(HYJAL, map)
    end
    if ns.Invalidate then ns.Invalidate() end
    return true
end

local function Hyjal()
    for map, z in pairs(ZONES) do if z[1] == HYJAL_NAME then return map end end
end

-- the zone you're in by its name (English), for when the game's map is only a continent
local function NamedZone()
    local ok, name
    if GetRealZoneText then ok, name = pcall(GetRealZoneText) end
    name = ok and ns.Plain(name)
    if name == HYJAL_NAME then return Hyjal() end
end

-- at login: the added zones on both continents and GatherMate2's maps, and every zone you've picked a herb in
local function FindZones()
    if C_Map and C_Map.GetMapChildrenInfo then
        for _, continent in ipairs({ KALIMDOR, 1415 }) do
            local ok, kids = pcall(C_Map.GetMapChildrenInfo, continent, nil, true)
            for _, info in ipairs(ok and type(kids) == "table" and kids or {}) do AddZone(info.mapID) end
        end
    end
    if type(GatherMate2HerbDB) == "table" then
        for map in pairs(GatherMate2HerbDB) do if type(map) == "number" then AddZone(map) end end
    end
    if not Hyjal() then
        ZONES[HYJAL] = { HYJAL_NAME }
        GrowsIn(HYJAL, HYJAL_NAME)
    end
    -- versions before 0.6.3 noted what you picked in Hyjal under Kalimdor
    MovePicks(KALIMDOR, Hyjal())
    if Hyjal() ~= HYJAL then MovePicks(HYJAL, Hyjal()) end
    local picked = {}
    for _, zones in pairs(ns.db and ns.db.picked or {}) do for map in pairs(zones) do picked[map] = true end end
    for map in pairs(picked) do AddZone(map, true) end
end

ns.KALIMDOR, ns.HYJAL, ns.AddZone, ns.FindZones, ns.NamedZone, ns.HyjalMap = KALIMDOR, HYJAL, AddZone, FindZones, NamedZone, Hyjal

ns.ZONES, ns.HERBS, ns.EXTRAS, ns.HerbByItem, ns.HerbByNode = ZONES, HERBS, EXTRAS, byItem, byNode
