-- Herb Scout: what each herb is worth, and where it grows.
--   Auctionator   the latest auction house price, the price over the last two weeks, and how many were up
--   Auction Ledger  how your own herb auctions went: what sold, at what price, what's still up
--   GatherMate2   the nodes you (or an imported database) have on the map, by zone
-- Every one of them is optional: what's missing just isn't shown.

local _, ns = ...
local ItemName, Plain = ns.ItemName, ns.Plain

local CALLER = "Herb Scout"
local TREND_DAYS = 14         -- the price now is compared with the average over this many days
local LEDGER_DAYS = 30        -- your sales counted from this far back
local LEARN_AFTER = 5         -- nodes picked before what you learned replaces the default herbs per node
local DEFAULT_YIELD = 1.6     -- herbs per node until learned

---------------------------------------------------------------------------
-- Auctionator
---------------------------------------------------------------------------
local function API()
    return Auctionator and Auctionator.API and Auctionator.API.v1
end

local function Price(id)
    local api = API()
    if not (api and api.GetAuctionPriceByItemID) then return nil end
    local ok, p = pcall(api.GetAuctionPriceByItemID, CALLER, id)
    return ok and type(p) == "number" and p > 0 and p or nil
end

-- days since Auctionator last saw it on the auction house
local function Age(id)
    local api = API()
    if not (api and api.GetAuctionAgeByItemID) then return nil end
    local ok, a = pcall(api.GetAuctionAgeByItemID, CALLER, id)
    return ok and type(a) == "number" and a or nil
end

-- the price over the last two weeks, from Auctionator's daily lows:
--   { avg, low, high, days = days with a price, available = how many were up at the last scan,
--     usual = the median of the days before the latest one, older = how many days that is }
-- The trend compares the price now with "usual": a median, so one odd day (a lone cheap stack, a day with only
-- a few expensive ones up) doesn't swing it.
local function History(id)
    local db = Auctionator and Auctionator.Database
    if not (db and db.GetPriceHistory) then return nil end
    local ok, h = pcall(db.GetPriceHistory, db, tostring(id))
    if not ok or type(h) ~= "table" or #h == 0 then return nil end
    local newest = h[1].rawDay or 0
    local sum, n, low, high, older = 0, 0, nil, nil, {}
    for i, e in ipairs(h) do
        local p = e.minSeen
        if p and p > 0 and (e.rawDay or newest) > newest - TREND_DAYS then
            sum, n = sum + p, n + 1
            low = math.min(low or p, p)
            high = math.max(high or p, p)
            if i > 1 then older[#older + 1] = p end
        end
    end
    if n == 0 then return nil end
    local usual
    if #older > 0 then
        table.sort(older)
        local m = math.floor((#older + 1) / 2)
        usual = #older % 2 == 1 and older[m] or (older[m] + older[m + 1]) / 2
    end
    return { avg = sum / n, low = low, high = high, days = n, available = h[1].available, usual = usual, older = #older }
end

---------------------------------------------------------------------------
-- The price graph's bars, oldest first: { low, high = the cheapest listing's lowest and highest in that time (nil when
-- it wasn't seen), available, label, tip }
---------------------------------------------------------------------------
local KEEP_HOURS = 48   -- hours of noted prices kept

local function DayZero()
    return Auctionator and Auctionator.Constants and Auctionator.Constants.SCAN_DAY_0
        or time({ year = 2020, month = 1, day = 1, hour = 0 })
end

-- the days the trend looks at: the TREND_DAYS up to the latest day Auctionator saw it
local function PriceDays(id)
    local db = Auctionator and Auctionator.Database
    if not (db and db.GetPriceHistory) then return {} end
    local ok, h = pcall(db.GetPriceHistory, db, tostring(id))
    if not ok or type(h) ~= "table" or #h == 0 or not h[1].rawDay then return {} end
    local byDay, newest, out = {}, h[1].rawDay, {}
    for _, e in ipairs(h) do byDay[e.rawDay or 0] = e end
    for day = newest - TREND_DAYS + 1, newest do
        local e, t = byDay[day], DayZero() + day * 86400 + 43200   -- its noon, so a clock change can't move the date
        local low = e and e.minSeen and e.minSeen > 0 and e.minSeen or nil
        out[#out + 1] = { low = low, high = low and math.max(low, e.maxSeen or low), available = e and e.available,
            label = date("%b %d", t), tip = date("%a %b %d", t) }
    end
    return out
end

-- the hours noted for this realm: { [item ID] = { [hour number] = { l, h, a } } }
local function HourStore()
    local realm = Auctionator and Auctionator.State and Auctionator.State.CurrentRealm
    if type(realm) ~= "string" then realm = GetRealmName and GetRealmName() or "?" end
    ns.db.hours = ns.db.hours or {}
    ns.db.hours[realm] = ns.db.hours[realm] or {}
    return ns.db.hours[realm]
end

-- Auctionator just recorded a price
local isHerb
local function NotePrice(key, price, available)
    if not isHerb then isHerb = {}; for _, h in ipairs(ns.HERBS) do isHerb[h.id] = true end end
    local id = tonumber(key)
    if not (ns.db and id and isHerb[id] and type(price) == "number" and price > 0) then return end
    local store, hour = HourStore(), math.floor(time() / 3600)
    local hours = store[id]
    if not hours then hours = {}; store[id] = hours end
    local e = hours[hour]
    if not e then
        for k in pairs(hours) do if k <= hour - KEEP_HOURS then hours[k] = nil end end
        e = { l = price, h = price }
        hours[hour] = e
    end
    e.l, e.h = math.min(e.l, price), math.max(e.h, price)
    if type(available) == "number" then e.a = math.max(e.a or 0, available) end
end

local function PriceHours(id)
    local hours, now, out = HourStore()[id] or {}, math.floor(time() / 3600), {}
    for hour = now - 23, now do
        local e, t = hours[hour], hour * 3600
        out[#out + 1] = { low = e and e.l, high = e and e.h, available = e and e.a,
            label = date("%H:00", t), tip = date("%a %H:00", t) }
    end
    return out
end

local hooked = false
local function HookPrices()
    local db = Auctionator and Auctionator.Database
    if hooked or not (hooksecurefunc and db and db.SetPrice) then return end
    hooked = true
    hooksecurefunc(db, "SetPrice", function(_, ...) pcall(NotePrice, ...) end)
end

-- searches the auction house for every herb through Auctionator's Shopping tab, so their prices are fresh
local function Scan()
    local api = API()
    if not (api and api.MultiSearchExact) then return false, "Auctionator isn't installed." end
    local names = {}
    for _, h in ipairs(ns.HERBS) do names[#names + 1] = ItemName(h.id) end
    for id in pairs(ns.EXTRAS) do names[#names + 1] = ItemName(id) end
    local ok, err = pcall(api.MultiSearchExact, CALLER, names)
    if not ok then
        return false, (AuctionHouseFrame or AuctionFrame) and tostring(err) or "Open the auction house first."
    end
    return true
end

---------------------------------------------------------------------------
-- Auction Ledger: your own auctions of a herb, on every character, over the last month
--   { sold, unsold (expired or cancelled), live (still up), revenue (what the sold ones went for) }
---------------------------------------------------------------------------
local SOLD = { sold = true, mailed = true, collected = true }
local UNSOLD = { expired = true, cancelled = true }

local function LedgerReady()
    return type(AuctionLedgerDB) == "table" and type(AuctionLedgerDB.chars) == "table"
end

local function Ledger(id)
    if not LedgerReady() then return nil end
    local since = time() - LEDGER_DAYS * 86400
    local t = { sold = 0, unsold = 0, live = 0, revenue = 0 }
    for _, c in pairs(AuctionLedgerDB.chars) do
        for _, r in ipairs(type(c) == "table" and c.auctions or {}) do
            if r.itemID == id then
                local n = r.count or 1
                if SOLD[r.state] and (r.soldAt or r.postedAt or 0) >= since then
                    local price = r.salePrice or ((r.buyout or 0) > 0 and r.buyout) or r.bid or 0
                    if price > 0 then t.sold, t.revenue = t.sold + n, t.revenue + price end
                elseif UNSOLD[r.state] and (r.endedAt or r.postedAt or 0) >= since then
                    t.unsold = t.unsold + n
                elseif r.state == "posted" then
                    t.live = t.live + n
                end
            end
        end
    end
    if t.sold > 0 then t.each = t.revenue / t.sold end
    if t.sold + t.unsold > 0 then t.rate = t.sold / (t.sold + t.unsold) end
    return t
end

---------------------------------------------------------------------------
-- GatherMate2: the nodes on its map. GatherMate2HerbDB = { [map ID] = { [coord] = node ID } }
---------------------------------------------------------------------------
local gm   -- [node ID] = { [map ID] = count }, built once per refresh

local function GMReady() return type(GatherMate2HerbDB) == "table" end

local function GMCounts()
    if gm then return gm end
    gm = {}
    if not GMReady() then return gm end
    for map, nodes in pairs(GatherMate2HerbDB) do
        if type(map) == "number" and type(nodes) == "table" then
            for _, node in pairs(nodes) do
                if type(node) == "number" then
                    local m = gm[node]
                    if not m then m = {}; gm[node] = m end
                    m[map] = (m[map] or 0) + 1
                end
            end
        end
    end
    return gm
end

-- GatherMate2 packs a node's place into one number: x (4 digits), y (4 digits), then 2 digits of level
local function DecodeCoord(coord)
    local x = math.floor(coord / 1000000) / 10000
    local y = math.floor((coord % 1000000) / 100) / 10000
    return x, y
end

-- where GatherMate2 has this herb in a zone: { { x, y }, ... } (0-1 map coordinates)
local function NodeSpots(h, map)
    local out = {}
    local nodes = GMReady() and GatherMate2HerbDB[map]
    if type(nodes) ~= "table" then return out end
    for coord, node in pairs(nodes) do
        if node == h.node and type(coord) == "number" then
            local x, y = DecodeCoord(coord)
            out[#out + 1] = { x, y }
        end
    end
    return out
end

---------------------------------------------------------------------------
-- What a node is worth
---------------------------------------------------------------------------
-- how many of an item a node of herb h gives, on average; true when it's learned from your own picking.
--   the herb itself, and the extras every such node can give (Swiftthistle...): learned once you've picked
--     LEARN_AFTER nodes, a typical number until then
--   any other secondary a node gave you (a Black Lotus, the herbs WoW Forever added...): what you got, but over at
--     least RARE_OVER nodes, so one lucky drop in your first few nodes doesn't count as one in every node
local RARE_OVER = 20
local function Yield(h, item)
    local l = ns.db.learned[h.id]
    local nodes = l and l.nodes or 0
    local got = l and l.items and l.items[item] or 0
    local default = item == h.id and DEFAULT_YIELD or (h.extra and h.extra[item])
    if default then
        if nodes >= LEARN_AFTER then return got / nodes, true end
        return default, false
    end
    if got == 0 then return 0, false end
    return got / math.max(nodes, RARE_OVER), true
end

-- the items besides the herb that a node of herb h gives: the listed extras and every secondary it gave you
local function ExtraItems(h)
    local ids, seen = {}, {}
    for id in pairs(h.extra or {}) do if not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
    local l = ns.db.learned[h.id]
    for id in pairs(l and l.items or {}) do
        if id ~= h.id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
    return ids
end

-- an item's quality (0 poor ... 4 epic), when the game has it
local function Quality(id)
    if C_Item and C_Item.GetItemQualityByID then
        local ok, q = pcall(C_Item.GetItemQualityByID, id)
        if ok and type(q) == "number" then return q end
    end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if get then
        local ok, _, _, q = pcall(get, id)
        if ok and type(q) == "number" then return q end
    end
    return nil
end

local function Count(id)
    local get = (C_Item and C_Item.GetItemCount) or GetItemCount   -- the old global is gone on newer clients
    if not get then return 0 end
    local ok, n = pcall(get, id, true)
    n = ok and Plain(n)
    return type(n) == "number" and n or 0
end

-- the price used for an item: the auction house's, else what it sold for in your ledger
local function UnitPrice(id)
    local p = Price(id)
    if p then return p, "ah" end
    local l = Ledger(id)
    if l and l.each then return l.each, "ledger" end
    return nil
end

local cache = {}

-- everything about a herb, for the window and tooltips (cached until the next refresh)
local function Info(h)
    if cache[h] then return cache[h] end
    local i = { herb = h }
    i.price, i.priceFrom = UnitPrice(h.id)
    i.age = Age(h.id)
    i.history = History(h.id)
    if i.price and i.priceFrom == "ah" and i.history and i.history.older >= 3 and i.history.usual > 0 then
        i.trend = i.price / i.history.usual - 1
    end
    i.ledger = Ledger(h.id)
    i.yield, i.learned = Yield(h, h.id)
    local l = ns.db.learned[h.id]
    i.nodesPicked = l and l.nodes or 0
    -- the secondaries: { id, rate = per node, price, value = rate x price, quality, listed = a known extra }
    i.extras = {}
    i.extraValue = 0
    for _, id in ipairs(ExtraItems(h)) do
        local rate = Yield(h, id)
        if rate > 0 then
            local p = UnitPrice(id)
            local x = { id = id, rate = rate, price = p, value = p and rate * p or 0, quality = Quality(id),
                listed = (h.extra and h.extra[id]) ~= nil }
            i.extras[#i.extras + 1] = x
            if p and ns.db.extras then i.extraValue = i.extraValue + x.value end
        end
    end
    table.sort(i.extras, function(a, b) return a.value > b.value end)
    if i.price then i.node = i.yield * i.price + i.extraValue end
    i.have = Count(h.id)
    if i.price then i.haveValue = i.have * i.price end
    local skill = ns.char and ns.char.skill
    i.canPick = skill ~= nil and skill >= h.skill
    cache[h] = i
    return i
end

-- the zones a herb grows in: the list to start from, the ones you've picked it in, and GatherMate2's.
--   { map, picked = you picked it here, known = GatherMate2 nodes, listed = in the starting list, here = you're in it }
-- Zones you know it from come first, most first; then the rest of the list in its order.
local function Zones(h)
    local byMap, out = {}, {}
    local here = ns.CurrentZone()
    local function Get(map)
        local z = byMap[map]
        if not z then
            z = { map = map, picked = 0, known = 0, order = 1000 + map, here = map == here }
            byMap[map] = z
            out[#out + 1] = z
        end
        return z
    end
    for i, map in ipairs(h.zones or {}) do local z = Get(map); z.listed, z.order = true, i end
    for map, n in pairs(ns.db.picked[h.id] or {}) do Get(map).picked = n end
    for map, n in pairs(GMCounts()[h.node] or {}) do Get(map).known = n end
    table.sort(out, function(a, b)
        local ka, kb = a.picked + a.known, b.picked + b.known
        if (ka > 0) ~= (kb > 0) then return ka > 0 end
        if ka ~= kb then return ka > kb end
        return a.order < b.order
    end)
    return out
end

-- the herbs to show, sorted. sort: "node" (what a node is worth), "price", "trend", "skill" or "name"
local SORTS = {
    node = function(a, b) return (a.node or -1) > (b.node or -1) end,
    price = function(a, b) return (a.price or -1) > (b.price or -1) end,
    trend = function(a, b) return (a.trend or -99) > (b.trend or -99) end,
    skill = function(a, b) return a.herb.skill < b.herb.skill end,
    name = function(a, b) return a.herb.name < b.herb.name end,
}

local function List()
    local out, skill = {}, ns.char and ns.char.skill
    for _, h in ipairs(ns.HERBS) do
        local i = Info(h)
        if not (ns.db.onlyPickable and skill and not i.canPick) then out[#out + 1] = i end
    end
    local sort = SORTS[ns.db.sort] or SORTS.node
    table.sort(out, function(a, b)
        if sort(a, b) then return true end
        if sort(b, a) then return false end
        return a.herb.skill < b.herb.skill
    end)
    return out
end

---------------------------------------------------------------------------
-- Zones: what a node is worth where you are, and which zone is best to farm
---------------------------------------------------------------------------
local zoneCache = {}
local PACE_MIN = 600   -- seconds of farming in a zone before its nodes and value per hour are shown

-- the herbs you can pick in a zone, best node first:
--   { herbs = { { info, known, picked, weight, share, rank, ratio } }, avg = what an average node here is worth,
--     best = the best herb's entry, nodes = nodes known here, guess = true when no node here is known yet,
--     timed = seconds you've farmed here, perHour = nodes you find an hour, hour = what those are worth }
-- A herb's weight is how many of its nodes you know here (GatherMate2's plus the ones you picked), plus one when
-- it's on the starting list; with none known anywhere in the zone, each herb on the list counts the same.
local function ZoneSummary(map)
    if not map then return nil end
    if zoneCache[map] then return zoneCache[map] end
    local s = { map = map, herbs = {}, avg = nil, nodes = 0 }
    local counts, skill = GMCounts(), ns.char and ns.char.skill
    for _, h in ipairs(ns.HERBS) do
        local known = (counts[h.node] or {})[map] or 0
        local picked = (ns.db.picked[h.id] or {})[map] or 0
        local listed = false
        for _, z in ipairs(h.zones or {}) do if z == map then listed = true; break end end
        if listed or known > 0 or picked > 0 then
            local i = Info(h)
            if not skill or i.canPick then
                -- a listed herb counts as one node more than you know of, so one you haven't met here yet still counts
                s.herbs[#s.herbs + 1] = { info = i, known = known, picked = picked,
                    weight = known + picked + (listed and 1 or 0) }
                s.nodes = s.nodes + known + picked
            end
        end
    end
    s.guess = s.nodes == 0
    local sum, wsum = 0, 0
    for _, e in ipairs(s.herbs) do
        if s.guess then e.weight = 1 end
        if e.info.node then sum, wsum = sum + e.weight * e.info.node, wsum + e.weight end
    end
    if wsum > 0 then s.avg = sum / wsum end
    local pace = (ns.db.pace or {})[map]
    s.timed = pace and pace.active or 0
    if s.timed >= PACE_MIN then
        s.perHour = pace.nodes * 3600 / s.timed
        s.hour = s.avg and s.avg * s.perHour
    end
    local total = 0
    for _, e in ipairs(s.herbs) do total = total + e.weight end
    for _, e in ipairs(s.herbs) do e.share = total > 0 and e.weight / total or 0 end
    table.sort(s.herbs, function(a, b)
        local la, lb = a.info.herb.always or false, b.info.herb.always or false
        if la ~= lb then return la end   -- Black Lotus first, whatever its price
        if (a.info.node or -1) ~= (b.info.node or -1) then return (a.info.node or -1) > (b.info.node or -1) end
        return a.info.herb.skill > b.info.herb.skill
    end)
    -- the best herb, and the best ordinary one: the others are judged against that, or a Black Lotus, worth many times
    -- any other node, would make every one of them a skip
    local bar
    for _, e in ipairs(s.herbs) do
        if e.info.node then
            s.best = s.best or e
            if not e.info.herb.always then bar = bar or e.info.node end
        end
    end
    for r, e in ipairs(s.herbs) do
        e.rank = r
        e.ratio = e.info.node and e.info.node / (bar or e.info.node) or nil
    end
    zoneCache[map] = s
    return s
end

-- every zone with a herb you can pick, by what an average node there is worth; or (by = "hour") the ones you've timed
-- by what an hour there is worth, then the rest by their average node
local function ZoneRanking(by)
    local out = {}
    for map in pairs(ns.ZONES) do
        local s = ZoneSummary(map)
        if s and s.avg then out[#out + 1] = s end
    end
    table.sort(out, function(a, b)
        if by == "hour" and a.hour ~= b.hour then return (a.hour or -1) > (b.hour or -1) end
        return a.avg > b.avg
    end)
    return out
end

-- how a herb ranks in a zone: its ZoneSummary entry, or nil when it doesn't grow there
local function RankIn(h, map)
    local s = ZoneSummary(map)
    if not s then return nil end
    for _, e in ipairs(s.herbs) do if e.info.herb == h then return e, s end end
end

-- the herbs in your bags and bank, and what they're worth: every herb, the listed extras, and every secondary a
-- node ever gave you. { total, items = { { id, count, price, value } } (most valuable first), unpriced = count }
local inventory
local function Inventory()
    if inventory then return inventory end
    local ids, seen = {}, {}
    local function Add(id) if not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
    for _, h in ipairs(ns.HERBS) do Add(h.id) end
    for id in pairs(ns.EXTRAS) do Add(id) end
    for _, l in pairs(ns.db.learned) do for id in pairs(l.items or {}) do Add(id) end end
    local t = { total = 0, items = {}, unpriced = 0 }
    for _, id in ipairs(ids) do
        local n = Count(id)
        if n > 0 then
            local p = UnitPrice(id)
            local v = p and n * p or 0
            t.items[#t.items + 1] = { id = id, count = n, price = p, value = v }
            t.total = t.total + v
            if not p then t.unpriced = t.unpriced + 1 end
        end
    end
    table.sort(t.items, function(a, b) return a.value > b.value end)
    inventory = t
    return t
end

-- forget what was worked out, so the next look reads everything again
local function Invalidate()
    inventory = nil
    wipe(cache)
    wipe(zoneCache)
    gm = nil
end

ns.PriceDays, ns.PriceHours, ns.HookPrices = PriceDays, PriceHours, HookPrices
ns.Price, ns.Age, ns.History, ns.Scan, ns.Ledger, ns.LedgerReady = Price, Age, History, Scan, Ledger, LedgerReady
ns.GMReady, ns.GMCounts, ns.NodeSpots, ns.DecodeCoord, ns.Yield, ns.UnitPrice = GMReady, GMCounts, NodeSpots, DecodeCoord, Yield, UnitPrice
ns.ZoneSummary, ns.ZoneRanking, ns.RankIn = ZoneSummary, ZoneRanking, RankIn
ns.PACE_MIN = PACE_MIN
ns.Inventory, ns.ExtraItems, ns.Quality = Inventory, ExtraItems, Quality
ns.Info, ns.Zones, ns.List, ns.Invalidate, ns.API, ns.LEARN_AFTER, ns.TREND_DAYS, ns.LEDGER_DAYS =
    Info, Zones, List, Invalidate, API, LEARN_AFTER, TREND_DAYS, LEDGER_DAYS
