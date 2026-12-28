-- Herb Scout
-- Which herbs are worth farming right now, and where to find them.
--
-- For each herb it puts together:
--   * the price: Auctionator's latest auction house price, its trend over the last two weeks, and how many were up
--   * what a node is worth: the herbs a node gives on average (learned as you pick them) at that price, including
--     the extras some nodes give (Swiftthistle, Wildvine)
--   * how it sells for you: from Auction Ledger's records, the share of what you posted that sold, and at what price
--   * where it grows: a zone list to start from, plus the zones you've picked it in and the nodes GatherMate2 knows
--   * whether you can pick it: your Herbalism skill against the skill it needs
--
-- The addon's files, loaded in this order (see the .toc):
--   Core.lua      shared state, the saved variables and helpers
--   Data.lua      the herbs, their skill, nodes and zones
--   Prices.lua    prices (Auctionator), your sales (Auction Ledger), known nodes (GatherMate2), what a node is worth
--   Gather.lua    learns from what you pick: herbs per node, and the zones you pick them in
--   Window.lua    the herb list
--   Route.lua     farming routes: recording the way you ride, and the nodes near it
--   RouteSend.lua hands them to the Routes addon to draw, when it's installed
--   RouteMap.lua  draws them on the minimap and the world map; RouteWindow.lua is their panel
--   Settings.lua  settings window, minimap button, slash commands and start-up
-- They share the table the game passes to each file (ns). A value that never changes is exported at the end of
-- the file that makes it and kept as a local by the files after it; one that changes (db) is always read as ns.db.

local _, ns = ...

local ADDON = "HerbScout"
local ICON = "Interface\\AddOns\\HerbScout\\icon"   -- made by tools/make_icon.py
local HERBALISM = 182   -- the Herbalism skill line

local function Version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local ok, v = pcall(function() return get and get(ADDON, "Version") end)
    return ok and v or "?"
end

local function print_(msg) print("|cffffb840[Herb Scout]|r " .. tostring(msg)) end

-- some values the game hands addons can't be read in places (secret values): treat them as missing
local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function ShortMoney(c)
    c = math.floor(c or 0)
    local g, s, cc = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    if g > 0 then return string.format("|cffffd700%dg|r |cffc7c7cf%ds|r", g, s) end
    if s > 0 then return string.format("|cffc7c7cf%ds|r |cffeda55f%dc|r", s, cc) end
    return string.format("|cffeda55f%dc|r", cc)
end

-- coin text with the coin icons; Auctionator's format when installed, so it matches its tooltips
local function Money(c)
    if not c then return "|cff8a8f99-|r" end
    c = math.floor(c + 0.5)
    if Auctionator and Auctionator.Utilities and Auctionator.Utilities.CreatePaddedMoneyString then
        local ok, t = pcall(Auctionator.Utilities.CreatePaddedMoneyString, c)
        if ok and t then return t end
    end
    if GetCoinTextureString then
        local ok, t = pcall(GetCoinTextureString, c)
        if ok and t then return t end
    end
    return ShortMoney(c)
end

---------------------------------------------------------------------------
-- Saved variables: HerbScoutDB = { settings...,
--   learned = { [herb item ID] = { nodes = n, items = { [item ID] = count } } },   what nodes gave you
--   picked  = { [herb item ID] = { [map ID] = n } },                               where you picked them
--   pace    = { [map ID] = { active = seconds, nodes = n } },                      how fast you find nodes there
--   chars   = { ["Name-Realm"] = { skill = n, max = n } } }                        each character's Herbalism
---------------------------------------------------------------------------
local function CharKey()
    local name = UnitName and UnitName("player") or "?"
    local realm = GetRealmName and GetRealmName() or "?"
    return tostring(name) .. "-" .. tostring(realm)
end

local function InitDB()
    HerbScoutDB = HerbScoutDB or {}
    local db = HerbScoutDB
    db.learned = db.learned or {}
    db.picked = db.picked or {}
    db.chars = db.chars or {}
    db.history = db.history or {}
    if db.onlyPickable == nil then db.onlyPickable = true end
    if db.extras == nil then db.extras = true end
    db.sort = db.sort or "node"
    db.zoneSort = db.zoneSort or "hour"
    db.view = db.view or "here"
    local key = CharKey()
    db.chars[key] = db.chars[key] or {}
    ns.db, ns.char, ns.charKey = db, db.chars[key], key
end

---------------------------------------------------------------------------
-- Herbalism skill: from Forever's skill list, else the professions list. nil = not learned
---------------------------------------------------------------------------
local function ReadSkill()
    if C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID then
        local ok, s = pcall(C_SkillInfo.GetSkillLineInfoByID, HERBALISM)
        -- a skill you haven't learned may still come back, with no maximum
        if ok and s and Plain(s.rank) and (Plain(s.maxRank) or 0) > 0 then return s.rank, s.maxRank end
    end
    if GetProfessions and GetProfessionInfo then
        local ok, a, b = pcall(GetProfessions)
        if ok then
            for _, i in ipairs({ a, b }) do
                local ok2, _, _, rank, max, _, _, line = pcall(GetProfessionInfo, i)
                if ok2 and line == HERBALISM then return rank, max end
            end
        end
    end
    return nil
end

-- this character's skill, kept up to date and saved (nil = no Herbalism)
local function Skill()
    local rank, max = ReadSkill()
    if ns.char then ns.char.skill, ns.char.max = rank, max end
    return rank, max
end

---------------------------------------------------------------------------
-- Zones
---------------------------------------------------------------------------
local function ZoneName(mapID)
    if mapID and mapID > 0 and C_Map and C_Map.GetMapInfo then
        local ok, info = pcall(C_Map.GetMapInfo, mapID)
        if ok and info and info.name then return info.name end
    end
    local z = ns.ZONES and ns.ZONES[mapID]
    return z and z[1] or ("Zone " .. tostring(mapID))
end

-- the zone you're in, as a zone-level map ID (a city or cave inside it counts as the zone)
local function CurrentZone()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
    if not ok then return nil end
    id = Plain(id)
    local guard = 0
    while id and not (ns.ZONES and ns.ZONES[id]) and not (ns.AddZone and ns.AddZone(id)) and C_Map.GetMapInfo and guard < 5 do
        local info = C_Map.GetMapInfo(id)
        if not info or not info.parentMapID or info.parentMapID == 0 then break end
        if info.mapType and info.mapType <= 2 then break end   -- reached a continent
        local up = C_Map.GetMapInfo(info.parentMapID)
        if up and up.mapType and up.mapType <= 2 then break end        -- a zone we don't know: stay on it
        id, guard = info.parentMapID, guard + 1
    end
    if ns.NamedZone and not (id and ns.ZONES[id]) then return ns.NamedZone() or id end   -- Mount Hyjal
    return id
end

local function ItemName(id)
    local h = ns.HerbByItem and ns.HerbByItem[id]
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if get then
        local ok, name = pcall(get, id)
        if ok and name then return name end
    end
    return (h and h.name) or (ns.EXTRAS and ns.EXTRAS[id]) or ("item:" .. tostring(id))
end

-- An item's icon. Like Auction Ledger: the C_Item functions first, as this client lacks the old global ones. None of
-- the first three needs the item loaded.
local QUESTION, QUESTION_ID = "Interface\\Icons\\INV_Misc_QuestionMark", 134400
local function ItemIcon(id)
    local function Try(get, n)
        if not get or not id then return nil end
        local ok, tex = pcall(function() return (select(n, get(id))) end)
        if ok and tex and tex ~= QUESTION_ID and tex ~= QUESTION then return tex end
    end
    return Try(C_Item and C_Item.GetItemIconByID, 1)
        or Try((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, 5)
        or Try(GetItemIcon, 1)
        or Try((C_Item and C_Item.GetItemInfo) or GetItemInfo, 10)
        or QUESTION
end

ns.ADDON, ns.ICON, ns.Version, ns.print_, ns.Plain, ns.Money, ns.ShortMoney = ADDON, ICON, Version, print_, Plain, Money, ShortMoney
ns.CharKey, ns.InitDB, ns.Skill, ns.ZoneName, ns.CurrentZone, ns.ItemName, ns.ItemIcon =
    CharKey, InitDB, Skill, ZoneName, CurrentZone, ItemName, ItemIcon
