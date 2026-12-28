-- Herb Scout: farming routes. You ride a loop once while it records, so a route only ever goes where you can.
--   * recording: your position every few yards, in the zone you started in
--   * a route: that path, cleaned up, and the herb you want from it
--   * its nodes: the ones GatherMate2 knows near the path ("on the route") and the rest of the zone's ("off it")
-- RouteSend.lua gives it to the Routes addon to draw, RouteMap.lua draws the rest, RouteWindow.lua is its panel.

local _, ns = ...
local ItemName, Plain, print_, ZoneName = ns.ItemName, ns.Plain, ns.print_, ns.ZoneName

local STEP = 8           -- yards you move before the next point is noted
local SAMPLE = 0.2       -- seconds between two looks at where you are
local JUMP = 60          -- yards between two points that mean you were carried (a flight, a portal): the path breaks there
local TOLERANCE = 3      -- yards a cleaned-up path may differ from what you rode
local CLOSE = 100        -- a path that ends within this many yards of its start is a loop...
local MIN_LOOP = 500     -- ...if it's at least this long
local MIN_LENGTH = 50    -- a shorter path isn't a route
local NEAR = 75          -- yards from the path a node still counts as on the route
local GAP = 0            -- in a list of points: the path breaks here

---------------------------------------------------------------------------
-- Saved: HerbScoutDB.routes = { [map ID] = { { n = number, name = yours or nil, herb = item ID or nil for every herb,
--   loop = true, shown = true, pts = { point or GAP... } } } }
-- and per character, while recording: char.recording = { map, herb, pts }, so it carries on across a /reload.
-- A point is one number: x and y (0-1 on the zone's map) to four decimals.
---------------------------------------------------------------------------
local function Pack(x, y) return math.floor(x * 10000 + 0.5) * 100000 + math.floor(y * 10000 + 0.5) end
local function Unpack(p) return math.floor(p / 100000) / 10000, (p % 100000) / 10000 end

local function RoutesIn(map)
    ns.db.routes = ns.db.routes or {}
    return map and ns.db.routes[map] or {}
end

local function ShownRoute(map)
    for _, r in ipairs(RoutesIn(map)) do if r.shown then return r end end
end

local function Recording() return ns.char and ns.char.recording end

local function RouteName(r)
    return r.name or ("Route " .. r.n .. ": " .. (r.herb and ItemName(r.herb) or "every herb"))
end

-- anything about the routes or their nodes changed: work it out again, draw again
ns.routeVersion = 1
local nodeCache = setmetatable({}, { __mode = "k" })
local geoCache = setmetatable({}, { __mode = "k" })
local function Changed()
    ns.routeVersion = ns.routeVersion + 1
    wipe(nodeCache)
end

---------------------------------------------------------------------------
-- Distances: a zone's size in yards, and where you are in it
---------------------------------------------------------------------------
local sizes = {}
local function MapSize(map)
    local s = sizes[map]
    if s then return s[1], s[2] end
    if not (map and map > 0 and C_Map) then return nil end
    local ok, w, h
    if C_Map.GetMapWorldSize then ok, w, h = pcall(C_Map.GetMapWorldSize, map) end
    w, h = ok and Plain(w), ok and Plain(h)
    if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return nil end
    sizes[map] = { w, h }
    return w, h
end

-- where you are on a zone's map (0-1), or nil
local function Position(map)
    if not (map and map > 0 and C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or not pos then return nil end
    local x, y = Plain(pos.x), Plain(pos.y)
    if type(x) ~= "number" or type(y) ~= "number" or (x == 0 and y == 0) then return nil end
    return x, y
end

---------------------------------------------------------------------------
-- Geometry
---------------------------------------------------------------------------
-- a path in yards: { segs = { x1, y1, x2, y2, ... }, length }
local function Geometry(r, map)
    local g = geoCache[r]
    if g and g.count == #r.pts and g.loop == r.loop then return g end
    local w, h = MapSize(map)
    if not w then return nil end
    g = { segs = {}, length = 0, count = #r.pts, loop = r.loop }
    local function Seg(x1, y1, x2, y2)
        local s = g.segs
        local n = #s
        s[n + 1], s[n + 2], s[n + 3], s[n + 4] = x1, y1, x2, y2
        g.length = g.length + math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    end
    local fx, fy, px, py
    for _, p in ipairs(r.pts) do
        if p == GAP then
            px, py = nil, nil
        else
            local x, y = Unpack(p)
            x, y = x * w, y * h
            if px then Seg(px, py, x, y) end
            if not fx then fx, fy = x, y end
            px, py = x, y
        end
    end
    if r.loop and px and fx then Seg(px, py, fx, fy) end
    geoCache[r] = g
    return g
end

-- yards from a spot to the nearest part of the path
local function DistanceTo(g, x, y)
    local best = math.huge
    local s = g.segs
    for i = 1, #s, 4 do
        local x1, y1 = s[i], s[i + 1]
        local dx, dy = s[i + 2] - x1, s[i + 3] - y1
        local len2 = dx * dx + dy * dy
        local t = len2 > 0 and ((x - x1) * dx + (y - y1) * dy) / len2 or 0
        t = t < 0 and 0 or (t > 1 and 1 or t)
        local ex, ey = x1 + t * dx - x, y1 + t * dy - y
        local d = ex * ex + ey * ey
        if d < best then best = d end
    end
    return math.sqrt(best)
end

-- drops the points a straight line doesn't need (Douglas-Peucker), stretch by stretch between gaps
local function Simplify(pts, w, h)
    local out = {}
    local function Stretch(a, b)
        local xs, ys, keep = {}, {}, { [a] = true, [b] = true }
        for i = a, b do
            local x, y = Unpack(pts[i])
            xs[i], ys[i] = x * w, y * h
        end
        local stack = { { a, b } }
        while #stack > 0 do
            local s = table.remove(stack)
            local i, j = s[1], s[2]
            local far, at = TOLERANCE, nil
            for k = i + 1, j - 1 do
                local d = DistanceTo({ segs = { xs[i], ys[i], xs[j], ys[j] } }, xs[k], ys[k])
                if d > far then far, at = d, k end
            end
            if at then
                keep[at] = true
                stack[#stack + 1] = { i, at }
                stack[#stack + 1] = { at, j }
            end
        end
        if b > a then   -- a lone point draws nothing
            if #out > 0 then out[#out + 1] = GAP end
            for i = a, b do if keep[i] then out[#out + 1] = pts[i] end end
        end
    end
    local from
    for i = 1, #pts + 1 do
        local p = pts[i]
        if p and p ~= GAP then
            from = from or i
        elseif from then
            Stretch(from, i - 1)
            from = nil
        end
    end
    return out
end

---------------------------------------------------------------------------
-- The nodes of a route's herb (or of every herb you can pick in the zone), near the path and away from it
---------------------------------------------------------------------------
local function ZoneHerbs(map)
    local out = {}
    local s = ns.ZONES[map] and ns.ZoneSummary(map)
    for _, e in ipairs(s and s.herbs or {}) do out[#out + 1] = e.info.herb end
    return out
end

-- { on = n, off = n, value = what the ones on the route are worth, list = { { x, y (yards), on, herb } },
--   herbs = { [item ID] = { on, off } } }. list has only the route's herb, herbs every one in the zone.
local function RouteNodes(r, map)
    local c, now = nodeCache[r], GetTime()
    if c and now - c.at < 30 then return c end   -- prices and your skill change too
    local g, w, h = Geometry(r, map), MapSize(map)
    c = { at = now, on = 0, off = 0, value = 0, list = {}, herbs = {} }
    if not g then return c end
    local herbs, listed = ZoneHerbs(map), false
    for _, herb in ipairs(herbs) do if herb.id == r.herb then listed = true end end
    if r.herb and not listed and ns.HerbByItem[r.herb] then herbs[#herbs + 1] = ns.HerbByItem[r.herb] end
    for _, herb in ipairs(herbs) do
        local n = { on = 0, off = 0 }
        c.herbs[herb.id] = n
        local wanted = not r.herb or r.herb == herb.id
        for _, spot in ipairs(herb.node and ns.NodeSpots(herb, map) or {}) do
            local x, y = spot[1] * w, spot[2] * h
            local on = DistanceTo(g, x, y) <= NEAR
            n[on and "on" or "off"] = n[on and "on" or "off"] + 1
            if wanted then c.list[#c.list + 1] = { x, y, on, herb } end
        end
        if wanted then
            c.on, c.off = c.on + n.on, c.off + n.off
            c.value = c.value + n.on * (ns.Info(herb).node or 0)
        end
    end
    nodeCache[r] = c
    return c
end

---------------------------------------------------------------------------
-- Showing, choosing, deleting
---------------------------------------------------------------------------
local function ShowRoute(map, r)   -- r = nil: none in this zone
    for _, o in ipairs(RoutesIn(map)) do o.shown = o == r or nil end
    Changed()
    ns.SendRoutes()
end

local function SetRouteHerb(r, id) r.herb = id; Changed() end

local function DeleteRoute(map, r)
    local list = RoutesIn(map)
    for i, o in ipairs(list) do if o == r then table.remove(list, i); break end end
    if #list == 0 then ns.db.routes[map] = nil end
    Changed()
    ns.SendRoutes()
end

---------------------------------------------------------------------------
-- Recording
---------------------------------------------------------------------------
local function Yards(map, p, q)
    local w, h = MapSize(map)
    local x1, y1 = Unpack(p)
    local x2, y2 = Unpack(q)
    return math.sqrt(((x2 - x1) * w) ^ 2 + ((y2 - y1) * h) ^ 2)
end

-- notes where you are, when you've moved far enough. force: however little
local function Note(force)
    local rec = Recording()
    if not rec or ns.CurrentZone() ~= rec.map then return end
    if (UnitOnTaxi and UnitOnTaxi("player")) or (UnitIsDeadOrGhost and Plain(UnitIsDeadOrGhost("player"))) then return end
    local x, y = Position(rec.map)
    if not x or x < 0 or x > 1 or y < 0 or y > 1 then return end
    local p, pts = Pack(x, y), rec.pts
    local last = pts[#pts]
    if last then
        local d = Yards(rec.map, last, p)
        if d > JUMP then
            pts[#pts + 1] = GAP
        elseif d < (force and 1 or STEP) then
            return
        end
    end
    pts[#pts + 1] = p
    ns.routeVersion = ns.routeVersion + 1
end

-- herb: the item ID you want from it, or nil for every herb. Returns true, or false and why not
local function StartRecording(herb)
    if Recording() then return false, "already recording" end
    local map = ns.CurrentZone()
    if not (map and MapSize(map) and Position(map)) then return false, "the game gives no position here" end
    ns.char.recording = { map = map, herb = herb, pts = {} }
    ns.AddZone(map, true)
    Note(true)
    Changed()
    return true
end

local function CancelRecording()
    if ns.char then ns.char.recording = nil end
    Changed()
end

-- saves what you rode as a route and shows it. Returns the route, or nil and why not
local function StopRecording()
    local rec = Recording()
    if not rec then return nil, "nothing is being recorded" end
    Note(true)
    local w, h = MapSize(rec.map)
    if not w then return nil, "the game doesn't say how big this zone is yet; try again in a moment" end
    local r = { herb = rec.herb, pts = Simplify(rec.pts, w, h) }
    local g = Geometry(r, rec.map)
    ns.char.recording = nil
    if g.length < MIN_LENGTH then
        Changed()
        return nil, "you hardly moved, so nothing was saved"
    end
    local s = g.segs
    local ends = math.sqrt((s[1] - s[#s - 1]) ^ 2 + (s[2] - s[#s]) ^ 2)
    r.loop = (ends <= CLOSE and g.length >= MIN_LOOP) or nil
    ns.db.routes = ns.db.routes or {}
    local list = ns.db.routes[rec.map]
    if not list then list = {}; ns.db.routes[rec.map] = list end
    r.n = 1
    for _, o in ipairs(list) do r.n = math.max(r.n, o.n + 1) end
    list[#list + 1] = r
    ShowRoute(rec.map, r)
    return r
end

local recorder, since = CreateFrame("Frame"), 0
recorder:SetScript("OnUpdate", function(_, elapsed)
    since = since + elapsed
    if since < SAMPLE then return end
    since = 0
    if Recording() then Note() end
end)

---------------------------------------------------------------------------
-- New nodes: GatherMate2 says when it adds or drops one, and the route's nodes are worked out again. Picking a node it
-- knows can drop it and add it back, so what's reported is a count that went up, a moment later.
---------------------------------------------------------------------------
local pending = false
local function NodesChanged()
    if pending or not ns.db then return end
    local map = ns.CurrentZone()
    local r = ShownRoute(map)
    local on, off
    if r and nodeCache[r] then on, off = nodeCache[r].on, nodeCache[r].off end
    pending = true
    C_Timer.After(1, function()
        pending = false
        ns.Invalidate()
        Changed()
        if on and ShownRoute(map) == r then
            local c = RouteNodes(r, map)
            if c.on + c.off > on + off then
                print_(c.on > on and ("New node on " .. RouteName(r) .. ": " .. c.on .. " now.")
                    or ("New node, but off " .. RouteName(r) .. " (more than " .. NEAR .. " yards from it)."))
            end
        end
        if ns.RefreshRoutes then ns.RefreshRoutes() end
    end)
end

local listener = {}
local function WatchNodes()
    if listener.RegisterMessage or not (GatherMate2 and LibStub) then return end
    pcall(function()
        LibStub("AceEvent-3.0"):Embed(listener)
        for _, m in ipairs({ "GatherMate2NodeAdded", "GatherMate2NodeDeleted", "GatherMate2DataImport", "GatherMate2Cleanup" }) do
            listener:RegisterMessage(m, NodesChanged)
        end
    end)
end

ns.StartRoutes = function()
    WatchNodes()
    C_Timer.After(2, ns.SendRoutes)   -- once Routes is set up too
    local rec = Recording()
    if rec then print_("Still recording your route in " .. ZoneName(rec.map) .. ".") end
end

ns.ROUTE_NEAR = NEAR
ns.PackPoint, ns.UnpackPoint, ns.SimplifyPath, ns.MapSize, ns.MapPosition = Pack, Unpack, Simplify, MapSize, Position
ns.RoutesIn, ns.ShownRoute, ns.RouteRecording, ns.RouteName, ns.RouteGeometry, ns.RouteNodes, ns.RouteHerbs =
    RoutesIn, ShownRoute, Recording, RouteName, Geometry, RouteNodes, ZoneHerbs
ns.ShowRoute, ns.SetRouteHerb, ns.DeleteRoute, ns.RoutesChanged = ShowRoute, SetRouteHerb, DeleteRoute, Changed
ns.StartRecording, ns.StopRecording, ns.CancelRecording, ns.NoteRoutePoint, ns.NodesChanged =
    StartRecording, StopRecording, CancelRecording, Note, NodesChanged
