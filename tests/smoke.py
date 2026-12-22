"""Smoke tests for Herb Scout. Not part of the release package (see .pkgmeta).

Runs the addon's Lua against stubbed WoW, Auctionator, Auction Ledger, GatherMate2 and TomTom: prices and trends,
what a node is worth, your sales, the zones, learning from loot, the window, tooltips and slash commands.
Needs Python with the `lupa` package:

    pip install lupa
    py tests/smoke.py
"""
import os, sys
try:
    import lupa.lua51 as lupa   # the Lua version WoW runs
except ImportError:
    import lupa

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
l = lupa.LuaRuntime()
l.execute(r'''
now = 100000
local failures, lines = {}, {}
local realprint = print
function print(...) local t = {} for i = 1, select('#', ...) do t[#t+1] = tostring((select(i, ...))) end lines[#lines+1] = table.concat(t, " ") end
function check(name, ok) if ok then realprint("ok    " .. name) else realprint("FAIL  " .. name); failures[#failures+1] = name end end
function sawLine(text) for _, ln in ipairs(lines) do if ln:find(text, 1, true) then return true end end return false end
function clearLines() lines = {} end
function failed() return #failures end

local function stub()
  return setmetatable({}, {__index = function(t, k)
    if k == "GetText" then return function() return "" end end
    if k == "IsShown" then return function() return rawget(t, "_shown") ~= false end end
    if k == "GetChecked" then return function() return false end end
    if k == "GetStringWidth" then return function() return 7 * #tostring(rawget(t, "_text") or "") end end
    if k == "GetWidth" then return function() return 140 end end
    if k == "GetCenter" then return function() return 0, 0 end end
    if k == "GetEffectiveScale" then return function() return 1 end end
    if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
    if k == "GetName" then return function() return "stub" end end
    if k == "SetText" then return function(self, v) rawset(self, "_text", v) return self end end
    if k == "SetShown" then return function(self, v) rawset(self, "_shown", v and true or false) end end
    if k == "Show" then return function(self) rawset(self, "_shown", true) end end
    if k == "Hide" then return function(self) rawset(self, "_shown", false) end end
    return function(self, ...) return self end end})
end
frames = {}
function CreateFrame()
  local f = stub()
  f.SetScript = function(self, ev, fn) local t = rawget(self, '_s'); if not t then t = {}; rawset(self, '_s', t) end; t[ev] = fn end
  f.GetScript = function(self, ev) local t = rawget(self, '_s'); return t and t[ev] end
  f.RegisterEvent = function(self, ev) local t = rawget(self, '_e'); if not t then t = {}; rawset(self, '_e', t) end; t[ev] = true end
  f.CreateTexture = function() return stub() end
  f.CreateFontString = function() return stub() end
  table.insert(frames, f); return f
end
function fire(ev, ...)
  for _, f in ipairs(frames) do
    local e, s = rawget(f, '_e'), rawget(f, '_s')
    if e and e[ev] and s and s.OnEvent then s.OnEvent(f, ev, ...) end
  end
end
tipLines = {}
GameTooltip = stub()
GameTooltip.AddLine = function(self, t) tipLines[#tipLines + 1] = tostring(t) end
GameTooltip.AddDoubleLine = function(self, a, b) tipLines[#tipLines + 1] = tostring(a) .. " = " .. tostring(b) end
tipText = {}
GameTooltip.NumLines = function() return #tipText end
GameTooltip.GetName = function() return "GameTooltip" end
GameTooltip.GetItem = function() return tipItem end
GameTooltip.HookScript = function(self, ev, fn) tipHook = fn end
tipShows = 0
GameTooltip.IsForbidden = function() return false end
GameTooltip.GetPrimaryTooltipData = function() return nil end
GameTooltip.Show = function() tipShows = tipShows + 1 end
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) if kind == 3 then objectPost = fn end end }
Enum = { TooltipDataType = { Object = 3 } }
setmetatable(_G, { __index = function(_, k)
  local n = type(k) == "string" and tonumber(k:match("^GameTooltipTextLeft(%d+)$"))
  if n then return { GetText = function() return tipText[n] end } end
end })
function tipHas(text) for _, t in ipairs(tipLines) do if t:find(text, 1, true) then return true end end return false end
UIParent = stub(); Minimap = stub()
UISpecialFrames = {}
StaticPopupDialogs = {}
function StaticPopup_Show() end
BackdropTemplateMixin = true
function time() return now end
function GetTime() return now end
function UnitName() return "Picker" end
function GetRealmName() return "Forever" end
shift = false
function IsShiftKeyDown() return shift end
function GetCursorPosition() return 0, 0 end
hooks = {}
function hooksecurefunc(a, b, c) if type(a) == "table" then hooks[b] = c else hooks[a] = b end end
C_Timer = { After = function(_, fn) fn() end, NewTicker = function() end }
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
date = os.date
function GetCoinTextureString(c) return c .. "c" end
function GetItemIcon() return "icon" end
SlashCmdList = {}

-- Herbalism 150/225 through the professions list
skill = 150
function GetProfessions() return 1, nil end
function GetProfessionInfo(i) return "Herbalism", "icon", skill, 225, 0, 0, 182 end
local HERB_RANKS = { [2366] = true, [2368] = true, [3570] = true, [11993] = true }
function GetSpellInfo(id) if HERB_RANKS[id] then return "Herb Gathering" end return "Spell " .. id end

-- bags
bags = { [3356] = 12 }
function GetItemCount(id) return bags[id] or 0 end

-- maps: you're in the Wetlands
zone = 1437
C_Map = { GetBestMapForUnit = function() return zone end, GetMapInfo = function(id) return { name = "Map" .. id, mapType = 3, parentMapID = 1415 } end }
opened = nil
function OpenWorldMap(id) opened = id end

-- Auctionator: prices per unit, and a two-week history (newest first)
prices = { [3356] = 5000, [3357] = 3000, [3818] = 2000, [2453] = 900, [785] = 400, [2452] = 1000, [2447] = 100 }
history = { [3356] = { { rawDay = 30, minSeen = 5000, available = 40 }, { rawDay = 29, minSeen = 4000 }, { rawDay = 28, minSeen = 4200 },
  { rawDay = 27, minSeen = 1000 } } }   -- one odd cheap day: the median (4000) ignores it
searched = nil
Auctionator = {
  API = { v1 = {
    GetAuctionPriceByItemID = function(caller, id) assert(type(caller) == "string"); return prices[id] end,
    GetAuctionAgeByItemID = function(caller, id) return prices[id] and 0 or nil end,
    MultiSearchExact = function(caller, terms) if not ahOpen then error("auction house closed") end; searched = terms end,
  } },
  Database = { SetPrice = function() end, GetPriceHistory = function(self, key) return history[tonumber(key)] or {} end },
}

-- Auction Ledger: Kingsblood sold 3 of 4 stacks, one expired; one stack still up
AuctionLedgerDB = { chars = { ["Picker-Forever"] = { auctions = {
  { itemID = 3356, count = 20, state = "collected", salePrice = 100000, soldAt = now - 3600 },
  { itemID = 3356, count = 20, state = "sold", buyout = 120000, soldAt = now - 600 },
  { itemID = 3356, count = 20, state = "mailed", salePrice = 80000, soldAt = now - 1200 },
  { itemID = 3356, count = 20, state = "expired", buyout = 200000, endedAt = now - 100 },
  { itemID = 3356, count = 10, state = "posted", buyout = 60000 },
  { itemID = 3820, count = 5, state = "collected", salePrice = 2500, soldAt = now - 100 },
} } } }

-- GatherMate2: Kingsblood (411) in Hillsbrad twice, Liferoot (412) in Wetlands
GatherMate2HerbDB = {
  [1424] = { [5000250000] = 411, [6000350000] = 411, [1000100000] = 401 },
  [1437] = { [4000400000] = 412 },
}
waypoints = {}
TomTom = { AddWaypoint = function(self, map, x, y, opts) waypoints[#waypoints + 1] = { map, x, y, opts.title } end }

-- the loot window
loot = {}
function GetNumLootItems() return #loot end
function GetLootSlotLink(i) return "|Hitem:" .. loot[i].id .. "|h[x]|h" end
function GetLootSlotInfo(i) return "icon", "name", loot[i].qty end
function GetLootSourceInfo(i) return loot[i].guid end

local ns = {}
for _, file in ipairs({ "Core.lua", "Style.lua", "Data.lua", "Prices.lua", "Gather.lua", "Tooltip.lua", "Window.lua", "Session.lua", "Graph.lua", "Settings.lua" }) do
  local chunk = assert(loadfile(file))
  chunk("HerbScout", ns)
end
addon = ns
''')

l.execute(r'''
local ns = addon
fire("ADDON_LOADED", "HerbScout")
fire("PLAYER_LOGIN")
check("saved variables made", HerbScoutDB ~= nil and HerbScoutDB.chars["Picker-Forever"] ~= nil)
check("window built", ns.ui ~= nil)
check("herbalism skill read", ns.char.skill == 150 and ns.char.max == 225)

local KB, LR, FL = ns.HerbByItem[3356], ns.HerbByItem[3357], ns.HerbByItem[3818]
local kb = ns.Info(KB)
check("price from Auctionator", kb.price == 5000 and kb.priceFrom == "ah")
check("trend against the usual (median) price", kb.trend and math.abs(kb.trend - 0.25) < 0.001)
check("default herbs per node", math.abs(kb.yield - 1.6) < 0.001 and not kb.learned)
check("node worth = herbs per node x price", math.abs(kb.node - 8000) < 0.01)
check("can pick within skill", kb.canPick and not ns.Info(FL).canPick)
check("bags and bank counted", kb.have == 12)
check("ledger: sold, unsold, live", kb.ledger.sold == 60 and kb.ledger.unsold == 20 and kb.ledger.live == 10)
check("ledger: sell-through and price each", math.abs(kb.ledger.rate - 0.75) < 0.001 and math.abs(kb.ledger.each - 5000) < 0.01)

local mr = ns.Info(ns.HerbByItem[785])
check("extras add to a node", math.abs(mr.node - (1.6 * 400 + 0.15 * 1000)) < 0.01)
HerbScoutDB.extras = false; ns.Invalidate()
check("extras can be left out", math.abs(ns.Info(ns.HerbByItem[785]).node - 1.6 * 400) < 0.01)
HerbScoutDB.extras = true; ns.Invalidate()

local sk = ns.Info(ns.HerbByItem[3820])
check("price falls back to your sales", sk.price == 500 and sk.priceFrom == "ledger")

-- the list: only pickable herbs, best node first
local list = ns.List()
local names = {}
for _, i in ipairs(list) do names[#names + 1] = i.herb.name end
check("only herbs within skill", (function() for _, i in ipairs(list) do if i.herb.skill > 150 then return false end end return true end)())
check("best node first", list[1].herb == KB and list[2].herb == LR)
HerbScoutDB.onlyPickable = false
check("every herb when the filter is off", #ns.List() == #ns.HERBS)
HerbScoutDB.sort = "skill"
check("sort by skill", ns.List()[1].herb.skill == 1)
HerbScoutDB.sort = "trend"
check("sort by trend", ns.List()[1].herb == KB)
HerbScoutDB.sort, HerbScoutDB.onlyPickable = "node", true

-- zones: known ones first
local zones = ns.Zones(KB)
check("GatherMate2 zone first", zones[1].map == 1424 and zones[1].known == 2)
check("listed zones follow", zones[2].listed and zones[2].known == 0)
check("you are here", (function() for _, z in ipairs(zones) do if z.map == 1437 then return z.here end end end)())
local spots = ns.NodeSpots(KB, 1424)
check("node coordinates decoded", #spots == 2 and (math.abs(spots[1][1] - 0.5) < 0.001 or math.abs(spots[1][1] - 0.6) < 0.001))
local x, y = ns.DecodeCoord(5000250000)
check("coordinate decoding", math.abs(x - 0.5) < 1e-9 and math.abs(y - 0.25) < 1e-9)

-- the zone you're in (Wetlands): what to go for and what to skip
local wet = ns.ZoneSummary(1437)
check("zone herbs: only pickable", (function() for _, e in ipairs(wet.herbs) do if e.info.herb.skill > 150 then return false end end return true end)())
check("zone herbs: best first", wet.best.info.herb == KB and wet.herbs[2].info.herb == LR)
check("zone: known node weighs more", not wet.guess and wet.herbs[2].weight == 2 and wet.herbs[1].weight == 1)
check("verdicts", select(2, ns.Verdict(wet.herbs[1])) == "best here" and select(2, ns.Verdict(wet.herbs[2])) == "go for it")
local mrE = ns.RankIn(ns.HerbByItem[785], 1437)
check("cheap herb is a skip", select(2, ns.Verdict(mrE)) == "skip")
local ranking = ns.ZoneRanking()
check("zones ranked best first", #ranking > 5 and ranking[1].avg >= ranking[2].avg and ranking[2].avg >= ranking[#ranking].avg)
check("zone with no known nodes is a guess", ns.ZoneSummary(1416).guess)

-- node tooltips: a node in the world (the game's object post-call), never shown again by us
check("tooltip hooks in", objectPost ~= nil and hooks.SetText ~= nil and tipHook == nil)
tipLines, tipShows = {}, 0
objectPost(GameTooltip, { lines = { { leftText = "Kingsblood" }, { leftText = "Requires Herbalism" } } })
check("node tooltip: verdict and rank here", tipHas("best here") and tipHas("#1 of"))
check("node tooltip: no Show() of our own", tipShows == 0)
tipLines = {}
objectPost(GameTooltip, { lines = { { leftText = "Copper Vein" } } })
check("other objects left alone", #tipLines == 0)
-- GatherMate2's pins and the minimap: several nodes in one text
tipLines = {}
hooks.SetText(GameTooltip, "|cffff00ffLiferoot|r\n|cffff00ffMageroyal|r")
check("minimap tooltip: each herb", tipHas("Liferoot: |cff66e07ago for it") and tipHas("Mageroyal: |cff8a8f99skip"))
check("minimap tooltip: no Show() of our own", tipShows == 0)
GameTooltip.GetPrimaryTooltipData = function() return { type = 3 } end
tipLines = {}
hooks.SetText(GameTooltip, "Kingsblood")
check("a data tooltip's text is the post-call's", #tipLines == 0)
GameTooltip.GetPrimaryTooltipData = function() return nil end
HerbScoutDB.nodeTips = false; tipLines = {}
objectPost(GameTooltip, { lines = { { leftText = "Kingsblood" } } })
hooks.SetText(GameTooltip, "Kingsblood")
check("node tooltips can be turned off", #tipLines == 0)
HerbScoutDB.nodeTips = nil

-- picking herbs: a node from an object counts once, even when both loot events come
loot = { { id = 3356, qty = 2, guid = "GameObject-0-1-2-3-4-5" } }
fire("LOOT_READY"); fire("LOOT_OPENED")
check("node picked once", HerbScoutDB.learned[3356].nodes == 1 and HerbScoutDB.learned[3356].items[3356] == 2)
check("zone it was picked in", HerbScoutDB.picked[3356][1437] == 1)
loot = { { id = 3356, qty = 1, guid = "Creature-0-1-2-3-4-5" } }
fire("LOOT_OPENED")
check("a herb from a mob isn't a node", HerbScoutDB.learned[3356].nodes == 1)
-- no loot source in this client: a loot window right after Herb Gathering counts, once
GetLootSourceInfo = nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 2368)
loot = { { id = 785, qty = 3 }, { id = 2452, qty = 1 } }
fire("LOOT_READY"); fire("LOOT_OPENED")
check("cast + loot counts once", HerbScoutDB.learned[785].nodes == 1 and HerbScoutDB.learned[785].items[2452] == 1)
for n = 2, 5 do
  now = now + 10
  fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 2368)
  loot = { { id = 785, qty = 2 } }
  fire("LOOT_OPENED")
end
ns.Invalidate()
local learned = ns.Info(ns.HerbByItem[785])
check("herbs per node learned after five", learned.learned and math.abs(learned.yield - 11 / 5) < 0.001)
check("extra rate learned", math.abs(ns.Yield(ns.HerbByItem[785], 2452) - 0.2) < 0.001)
check("picked zone shows first", ns.Zones(ns.HerbByItem[785])[1].map == 1437)

-- a rare secondary: a Black Lotus out of a Kingsblood node counts, but over at least 20 nodes
prices[13468] = 100000
GetLootSourceInfo = function(i) return loot[i].guid end
loot = { { id = 3356, qty = 1, guid = "GameObject-0-1-2-3-4-77" }, { id = 13468, qty = 1, guid = "GameObject-0-1-2-3-4-77" } }
fire("LOOT_OPENED")
ns.Invalidate()
check("secondary learned from the node", HerbScoutDB.learned[3356].items[13468] == 1)
check("rare secondary spread over 20 nodes", math.abs(ns.Yield(KB, 13468) - 0.05) < 1e-9)
local kb2 = ns.Info(KB)
check("secondary in what a node is worth", math.abs(kb2.node - (1.6 * 5000 + 0.05 * 100000)) < 0.01)
check("secondary listed with its value", kb2.extras[1].id == 13468 and math.abs(kb2.extras[1].value - 5000) < 0.01)
HerbScoutDB.extras = false; ns.Invalidate()
check("secondaries can be left out", math.abs(ns.Info(KB).node - 1.6 * 5000) < 0.01)
HerbScoutDB.extras = true; ns.Invalidate()

-- the herbs you carry, and what they're worth
bags[2452] = 3; bags[13468] = 1; bags[99999] = 0
ns.Invalidate()
local inv = ns.Inventory()
check("inventory: every herb and secondary you carry", #inv.items == 3)
check("inventory: total", inv.total == 12 * 5000 + 3 * 1000 + 100000)
check("inventory: most valuable first", inv.items[1].id == 13468)
check("herb's own bag value", ns.Info(KB).haveValue == 60000)

-- the views
local function rowsWith(field) local n = 0 for _, f in ipairs(frames) do local ln = rawget(f, "line"); if ln and ln[field] and rawget(f, "_shown") ~= false then n = n + 1 end end return n end
ns.ToggleWindow(true)
ns.SetView("here")
check("here view: the zone's herbs with their rank", rowsWith("entry") > 0 and (rawget(ns.ui.title, "_text") or ""):find("Map1437", 1, true))
zone = 1453   -- a city: nothing grows
ns.Refresh()
check("nowhere to pick: best zones instead", rowsWith("area") > 0)
zone = 1437
ns.SetView("zones")
check("zones view", rowsWith("area") > 0)
local areaRow
for _, f in ipairs(frames) do local ln = rawget(f, "line"); if ln and ln.area and not areaRow then areaRow = f end end
tipLines = {}
areaRow:GetScript("OnEnter")(areaRow)
check("zone tooltip lists its herbs", tipHas("An average node here"))
areaRow:GetScript("OnClick")(areaRow)
check("click a zone: its herbs", rowsWith("entry") > 0)
SlashCmdList.HERBSCOUT("all")
check("/herbscout all", HerbScoutDB.view == "all")

-- the window and its tooltips
ns.RefreshWindow()
check("window refresh", true)
local function said(fs) return tostring(rawget(fs, "_text") or "") end
check("tiles: skill, zone rank", said(ns.ui.tiles[3].value) == "150" and said(ns.ui.tiles[2].value):find("#", 1, true))
tipLines = {}
for i = 1, 4 do ns.ui.tiles[i]:GetScript("OnEnter")(ns.ui.tiles[i]) end
check("tile tooltips", tipHas("The best zones for you") and tipHas("Your skill = 150 / 225") and tipHas("Your sales from Auction Ledger = yes"))
ns.SetView("here")
check("card: the best herb here", said(ns.ui.cardTitle) == "Kingsblood" and said(ns.ui.cardSub):find("Best here", 1, true))
local best
for _, f in ipairs(frames) do
  local ln = rawget(f, "line")
  if ln and ln.entry and ln.entry.rank == 1 then best = said(rawget(f, "name")) end
end
check("here: the best herb's name is green", best ~= nil and best:find("|cff66e07a", 1, true) == 1)
ns.SelectHerb(KB)
check("selected herb opens its zones", true)
-- walk the rows: a herb row tooltip and a zone row tooltip and clicks
local herbRow, zoneRow
for _, f in ipairs(frames) do
  local ln = rawget(f, "line")
  if ln and ln.info and ln.info.herb == KB then herbRow = f end
  if ln and ln.zone and ln.zone.map == 1424 then zoneRow = f end
end
check("herb row and zone row drawn", herbRow ~= nil and zoneRow ~= nil)
tipLines = {}
herbRow:GetScript("OnEnter")(herbRow)
check("tooltip: secondaries", tipHas("Its nodes may also give") and tipHas("1 in 20 nodes") and tipHas("each, adds") and not tipHas("lucky drop"))
check("tooltip: price, average, node, sales", tipHas("Auction house price") and tipHas("Usual price (14 days)")
  and tipHas("A node is worth") and tipHas("Sold = 60") and tipHas("In your bags and bank = 12"))
tipLines = {}
zoneRow:GetScript("OnEnter")(zoneRow)
check("zone tooltip", tipHas("Nodes on GatherMate2's map = 2"))
zoneRow:GetScript("OnClick")(zoneRow)
check("click a zone opens its map", opened == 1424)
shift = true
zoneRow:GetScript("OnClick")(zoneRow)
shift = false
check("shift-click adds TomTom waypoints", #waypoints == 2 and waypoints[1][1] == 1424)

-- the bag value under the list
check("bag value shown", said(ns.ui.tiles[4].value) ~= "-" and said(ns.ui.tiles[4].label) == "on you")
tipLines = {}
ns.ui.tiles[4]:GetScript("OnEnter")(ns.ui.tiles[4])
check("bag tooltip lists each herb and the total", tipHas("x12") and tipHas("Total"))

-- slash commands
clearLines()
SlashCmdList.HERBSCOUT("bags")
check("/herbscout bags", sawLine("Herbs in your bags and bank"))
clearLines()
SlashCmdList.HERBSCOUT("top")
check("/herbscout top", sawLine("Worth farming now") and sawLine("Kingsblood"))
clearLines()
SlashCmdList.HERBSCOUT("scan")
check("scan needs the auction house", sawLine("Can't scan") and searched == nil)
ahOpen = true
SlashCmdList.HERBSCOUT("scan")
check("scan searches every herb", searched and #searched == #ns.HERBS + 2)
SlashCmdList.HERBSCOUT("find liferoot")
check("/herbscout find", true)
clearLines()
SlashCmdList.HERBSCOUT("find nothing")
check("/herbscout find unknown", sawLine("No herb called"))
clearLines()
SlashCmdList.HERBSCOUT("debug")
check("/herbscout debug", sawLine("Herbalism: 150/225") and sawLine("herbs priced"))
SlashCmdList.HERBSCOUT("config")
SlashCmdList.HERBSCOUT("")
clearLines()
SlashCmdList.HERBSCOUT("nope")
check("help", sawLine("/herbscout ["))

-- the farming session
wipe(HerbScoutDB.history); HerbScoutDB.session = nil
local function pick(id, qty, extra)
  local g = "GameObject-0-1-2-3-4-" .. now
  loot = { { id = id, qty = qty, guid = g } }
  if extra then loot[2] = { id = extra, qty = 1, guid = g } end
  fire("LOOT_OPENED")
end
pick(3356, 2)
local S = HerbScoutDB.session
check("session starts with a node", S and S.nodes == 1 and S.items[3356] == 2 and S.active == ns.SESSION_FIRST)
check("session panel shows itself", ns.sessionUI and ns.sessionUI:IsShown())
now = now + 60; pick(3356, 3)
now = now + 90; pick(3357, 1, 13468)
check("time between nodes counts", S.active == ns.SESSION_FIRST + 150 and S.nodes == 3)
check("latest find: the secondary", S.latest.id == 13468)
now = now + 1000; pick(3356, 1)   -- a break, not long enough to end the session
check("a break counts only a little", S.active == ns.SESSION_FIRST * 2 + 150 and HerbScoutDB.session == S)
local value, list = ns.SessionValued(S.items)
check("session value at today's prices", value == 6 * 5000 + 1 * 3000 + 100000 and list[1].id == 13468)
check("live clock counts the time since the last node", ns.SessionActive(S, now + 20) == S.active + 20
  and ns.SessionActive(S, now + 1000) == S.active)
ns.RefreshSession()
check("session tiles and card", said(ns.sessionUI.tiles[1].value) == "8" and said(ns.sessionUI.tiles[2].value) == "4"
  and said(ns.sessionUI.cardSub):find("Latest find", 1, true))
now = now + ns.SESSION_BREAK + 1; pick(3357, 1)
check("a long break starts a new session", HerbScoutDB.session ~= S and #HerbScoutDB.history == 1
  and HerbScoutDB.history[1].nodes == 4 and HerbScoutDB.history[1].value == value)
SlashCmdList.HERBSCOUT("session new")
check("/herbscout session new", HerbScoutDB.session == nil and #HerbScoutDB.history == 2)
SlashCmdList.HERBSCOUT("session new")
check("an empty session isn't kept", #HerbScoutDB.history == 2)
ns.RefreshSession()
check("panel with no session", said(ns.sessionUI.cardTitle) == "No session yet")
tipLines = {}
for i = 1, 4 do ns.sessionUI.tiles[i]:GetScript("OnEnter")(ns.sessionUI.tiles[i]) end
check("session tile tooltips", tipHas("Gathered") and tipHas("Farming"))
-- history view and its tooltip
local histBtn = ns.sessionUI.histBtn
histBtn:GetScript("OnClick")(histBtn)
local hrow
for _, f in ipairs(frames) do if rawget(f, "history") then hrow = f; break end end
check("history rows", hrow ~= nil)
tipLines = {}
hrow:GetScript("OnEnter")(hrow)
check("history tooltip", tipHas("Nodes") and tipHas("Value (when it ended)"))
histBtn:GetScript("OnClick")(histBtn)
HerbScoutDB.sessionAuto = false
ns.ToggleSession(false)
pick(3356, 1)
check("panel stays closed when set not to show", not ns.sessionUI:IsShown())
SlashCmdList.HERBSCOUT("session")
check("/herbscout session", ns.sessionUI:IsShown())

-- Black Lotus is never a skip, and doesn't make the others one
do
  local BL, skill, maxs = nil, ns.char.skill, ns.char.max
  for _, h in ipairs(ns.HERBS) do if h.id == 13468 then BL = h end end
  ns.char.skill = 300
  local function summary() ns.Invalidate(); return ns.ZoneSummary(1451) end
  local function entry(s, id) for _, e in ipairs(s.herbs) do if e.info.herb.id == id then return e end end end
  prices[13468], prices[13463], prices[13465], prices[13464] = 1000000, 4000, 600, 3500
  local s = summary()
  local _, dream = ns.Verdict(entry(s, 13463))
  local _, sage = ns.Verdict(entry(s, 13465))
  local c, lotus = ns.Verdict(entry(s, 13468))
  check("Black Lotus zone: lotus first, the best ordinary herb is a go", s.herbs[1].info.herb == BL and lotus == "always pick" and dream == "go for it")
  check("Black Lotus zone: a poor herb is still a skip", sage == "skip")
  prices[13468] = 1; s = summary(); c, lotus = ns.Verdict(entry(s, 13468))
  check("a cheap Black Lotus is still picked", s.herbs[1].info.herb == BL and lotus == "always pick")
  prices[13468] = nil; s = summary(); c, lotus = ns.Verdict(entry(s, 13468))
  check("an unpriced Black Lotus too, and the zone still has a best herb", s.herbs[1].info.herb == BL and lotus == "always pick" and s.best.info.herb.id == 13463)
  check("node tooltip for an unpriced Black Lotus", (ns.NodeLine(BL, 1451) or ""):find("always pick", 1, true))
  prices[13463], prices[13465], prices[13464] = nil, nil, nil
  ns.char.skill, ns.char.max = skill, maxs; ns.Invalidate()
end

-- the price graph
local days = ns.PriceDays(3356)
check("price days: the trend's two weeks, newest last", #days == ns.TREND_DAYS and days[14].low == 5000 and days[14].available == 40
  and days[13].low == 4000 and days[11].low == 1000 and days[10].low == nil)
check("price days: high never under low", days[13].high == 4000)
local function Graph() return ns.priceUI end
SlashCmdList.HERBSCOUT("price kingsblood")
check("graph opens on the herb", Graph():IsShown() and said(Graph().title) == "Kingsblood")
check("graph tiles", said(Graph().tiles[3].value):find("+25%", 1, true) and said(Graph().tiles[2].value):find("40", 1, true))
check("the note says what the trend is", said(Graph().note):find("3 earlier days", 1, true))
local function Bars() local n = 0; for _, f in ipairs(frames) do local p = rawget(f, "point"); if p and p.low and rawget(f, "_shown") then n = n + 1 end end; return n end
check("a bar for each day seen", Bars() == 4)
tipLines = {}
for _, f in ipairs(frames) do if rawget(f, "point") == nil then else f:GetScript("OnEnter")(f) end end
check("bar tooltips: against the day before and the usual", tipHas("Against the usual price") and tipHas("Against ") and tipHas("No price seen"))
tipLines = {}
for i = 1, 4 do Graph().tiles[i]:GetScript("OnEnter")(Graph().tiles[i]) end
check("graph tile tooltips", tipHas("Usual price") and tipHas("On the auction house"))
HerbScoutDB.priceView = "hour"; ns.RefreshPrices()
check("no hours noted yet", Bars() == 0 and said(Graph().empty):find("last 24 hours", 1, true))
check("Auctionator's prices are watched", hooks["SetPrice"] ~= nil)
local note = hooks["SetPrice"]
note(Auctionator.Database, "3356", 5000, 40); note(Auctionator.Database, "3356", 4500); note(Auctionator.Database, "3356", 4800, 60)
note(Auctionator.Database, "99999", 10); note(Auctionator.Database, "3356", 0)
local hrs = ns.PriceHours(3356)
check("hours: low, high and most up", #hrs == 24 and hrs[24].low == 4500 and hrs[24].high == 5000 and hrs[24].available == 60)
now = now + 3600 * 3; note(Auctionator.Database, "3356", 6000)
hrs = ns.PriceHours(3356)
check("hours: a gap between scans", hrs[24].low == 6000 and hrs[23].low == nil and hrs[21].low == 4500)
ns.RefreshPrices(); check("hour bars", Bars() == 2)
now = now + 3600 * 49; note(Auctionator.Database, "3356", 6100)
local store, kept = HerbScoutDB.hours["Forever"], 0
for _ in pairs(store[3356]) do kept = kept + 1 end
check("old hours dropped, only herbs noted", kept == 1 and store[99999] == nil)
ns.TogglePrices(KB); check("the same herb again closes it", not Graph():IsShown())
ns.SetView("here")
local tb; for _, f in ipairs(frames) do local ln = rawget(f, "line"); if ln and ln.entry and ln.info.herb == KB and rawget(f, "trendBtn") then tb = f.trendBtn end end
tipLines = {}
if tb then tb:GetScript("OnEnter")(tb); tb:GetScript("OnClick")(tb) end
check("the trend on the list explains itself and opens the graph", tb ~= nil and tipHas("trend: Kingsblood") and Graph():IsShown())
HerbScoutDB.priceView = nil

do  -- Demonsage, in a zone WoW Forever added that isn't on the list
  local oldInfo, oldZone, oldSkill = C_Map.GetMapInfo, zone, ns.char.skill
  C_Map.GetMapInfo = function(id)
    if id == 9001 then return { name = "Mount Hyjal", mapType = 3, parentMapID = 1414 } end
    if id == 9002 then return { name = "Cave", mapType = 4, parentMapID = 9001 } end
    if id == 9003 then return { name = "New Zone", mapType = 3, parentMapID = 1414 } end
    if id == 1414 then return { name = "Kalimdor", mapType = 2, parentMapID = 947 } end
    return oldInfo(id)
  end
  ns.char.skill = 300
  local DS = ns.HerbByItem[248821]
  check("Demonsage without a price still gets a line", (ns.NodeLine(DS, 9001) or ""):find("no price yet", 1, true))
  prices[248821], prices[248823] = 9000, 1000
  zone = 9002; ns.Invalidate()
  check("a cave in Hyjal counts as Hyjal", ns.CurrentZone() == 9001 and ns.ZONES[9001] ~= nil)
  local tip = GameTooltip
  local lines, oldAdd = {}, tip.AddLine
  tip.AddLine = function(_, t) lines[#lines + 1] = t end
  ns.NodeTipObject(tip, { lines = { { leftText = "Demonsage" } } })
  tip.AddLine = oldAdd
  check("Demonsage node tooltip", (lines[1] or ""):find("#1 of 2 here", 1, true))
  -- no map for Hyjal found: only Kalimdor and the zone's name
  ns.ZONES[9001] = nil
  for _, h in ipairs(ns.HERBS) do for k = #h.zones, 1, -1 do if h.zones[k] == 9001 then table.remove(h.zones, k) end end end
  local oldPicked = ns.db.picked
  ns.db.picked = { [248821] = { [1414] = 3 }, [13463] = { [1414] = 2, [1449] = 1 } }
  ns.FindZones(); ns.Invalidate()
  zone = 1414
  check("Kalimdor without a known zone name stays Kalimdor", ns.CurrentZone() == 1414)
  GetRealZoneText = function() return "Mount Hyjal" end
  local hy = ns.CurrentZone()
  check("Hyjal told by its name", hy == ns.HYJAL and ns.ZoneName(hy) == "Mount Hyjal")
  check("picks noted under Kalimdor moved to Hyjal", ns.db.picked[248821][hy] == 3 and ns.db.picked[13463][hy] == 2
    and ns.db.picked[13463][1414] == nil and ns.db.picked[13463][1449] == 1)
  check("Hyjal ranks Demonsage", ns.ZoneSummary(hy).best.info.herb == DS and #ns.ZoneSummary(hy).herbs == 3)
  local ranked; for _, s in ipairs(ns.ZoneRanking()) do if s.map == hy then ranked = true end end
  check("Hyjal in the zone list", ranked)
  ns.SetView("here"); check("Here shows Hyjal", said(ns.ui.title) == "Mount Hyjal")
  SlashCmdList.HERBSCOUT("debug"); ns.char.skill = 300   -- it reads the skill again
  zone = 1449; check("the zone's name isn't used when the map knows", ns.CurrentZone() == 1449)
  -- then its real map turns up, whatever type the game gives it, with GatherMate2 nodes on it
  local plain = C_Map.GetMapInfo
  C_Map.GetMapInfo = function(id)
    if id == 9001 then return { name = "Mount Hyjal", mapType = 5, parentMapID = 1414 } end
    return plain(id)
  end
  local oldGM = GatherMate2HerbDB
  GatherMate2HerbDB = { [9001] = { [5000500000] = 4401, [6000600000] = 4401, [7000700000] = 426 } }
  zone = 9001; ns.Invalidate()
  check("the real Hyjal map takes over", ns.CurrentZone() == 9001 and ns.ZONES[ns.HYJAL] == nil and ns.db.picked[248821][9001] == 3
    and #DS.zones == 1 and DS.zones[1] == 9001)
  check("Hyjal counts GatherMate2's nodes", ns.ZoneSummary(9001).nodes == 3 + 2 + 3)
  -- the same found at login, from GatherMate2's maps
  ns.ZONES[9001] = nil; for _, h in ipairs(ns.HERBS) do for k = #h.zones, 1, -1 do if h.zones[k] == 9001 then table.remove(h.zones, k) end end end
  ns.db.picked = { [248821] = { [-1] = 1, [1414] = 2 } }
  ns.FindZones()
  check("Hyjal's map found at login", ns.ZONES[9001] ~= nil and ns.ZONES[ns.HYJAL] == nil and ns.db.picked[248821][9001] == 3)
  zone = 1414; check("the name leads to the real map", ns.CurrentZone() == 9001)
  GatherMate2HerbDB = oldGM; C_Map.GetMapInfo = plain
  GetRealZoneText, ns.db.picked = nil, oldPicked
  zone = 9003
  check("an unknown zone isn't taken for its continent", ns.CurrentZone() == 9003 and ns.ZONES[9003] == nil)
  check("an unknown zone is kept once picked in", ns.AddZone(9003, true) and ns.ZONES[9003] ~= nil and not ns.AddZone(1414, true))
  ns.Refresh()
  C_Map.GetMapInfo, zone, ns.char.skill = oldInfo, oldZone, oldSkill
  prices[248821], prices[248823] = nil, nil; ns.Invalidate()
end

-- without any of the optional addons
Auctionator, AuctionLedgerDB, GatherMate2HerbDB, TomTom = nil, nil, nil, nil
ns.Refresh()
local bare = ns.Info(KB)
do  -- icons: this client has only the C_Item functions
    local oldC, oldG, oldI, oldInfo = C_Item, GetItemIcon, GetItemInfoInstant, GetItemInfo
    GetItemIcon, GetItemInfoInstant, GetItemInfo = false, false, false
    C_Item = { GetItemIconByID = function(id) return 1000 + id end }
    check("icon from C_Item", ns.ItemIcon(5) == 1005)
    C_Item = { GetItemIconByID = function() return 134400 end, GetItemInfoInstant = function(id) return id, "", "", "", 77 end }
    check("icon past a question mark", ns.ItemIcon(5) == 77)
    C_Item = {}
    check("question mark when nothing knows it", ns.ItemIcon(5) == "Interface\\Icons\\INV_Misc_QuestionMark")
    C_Item, GetItemIcon, GetItemInfoInstant, GetItemInfo = oldC, oldG, oldI, oldInfo
end
check("no prices without Auctionator", bare.price == nil and bare.node == nil and bare.ledger == nil)
check("zones still listed", #ns.Zones(KB) >= #KB.zones)
check("top is empty", #ns.Top(5) == 0)
ns.RefreshPrices(); check("graph without prices", said(ns.priceUI.empty) ~= "")
do  -- a fresh start without Auction Ledger: no Sells column, and the others close the gap
  local function sells(from)
    for i = from, #frames do local c = rawget(frames[i], "cols"); if c then return c.price ~= nil, c.sells ~= nil end end
  end
  local _, had = sells(1)
  local fresh, from = {}, #frames + 1
  for _, file in ipairs({ "Core.lua", "Style.lua", "Data.lua", "Prices.lua", "Gather.lua", "Tooltip.lua", "Window.lua", "Session.lua", "Graph.lua", "Settings.lua" }) do
    assert(loadfile(file))("HerbScout", fresh)
  end
  fresh.InitDB(); fresh.Skill(); fresh.BuildWindow()
  for _, v in ipairs({ "all", "here", "zones" }) do fresh.db.view = v; fresh.Refresh() end
  local price, has = sells(from)
  check("Sells column only with Auction Ledger", had and price and not has)
end
''')
n = l.eval("failed()")
print("\n%s" % ("all passed" if n == 0 else "%d FAILED" % n))
sys.exit(1 if n else 0)
