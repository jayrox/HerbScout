-- Herb Scout: hands the route on show in each zone to the Routes addon, which draws it on its maps.
-- Routes keeps a route as a list of points and draws lines between them, so the whole path goes in, bends and all. Each
-- zone has one entry of ours there, NAME; the player's own routes are never touched. It isn't linked to any herb in
-- Routes, or Routes would add new nodes to it with a straight line there and back.
-- Without Routes, or with the setting off, RouteMap.lua draws the line itself.

local _, ns = ...

local NAME = "Herb Scout path"
local COLOR = { 0.30, 0.95, 1.0, 0.85 }
local sent = {}   -- [map ID] = true: Routes has this zone's path

-- the Routes addon once it's set up, or nil
local function Addon()
    if not LibStub then return nil end
    local ok, r = pcall(function() return LibStub("AceAddon-3.0"):GetAddon("Routes", true) end)
    if ok and type(r) == "table" and r.db and r.db.global and r.db.global.routes and r.getID then return r end
end

-- a route's points as Routes writes them
local function Points(R, r)
    local out, gap = {}, R.db.global.defaults and R.db.global.defaults.fake_point or -1
    for _, p in ipairs(r.pts) do
        if p == 0 then
            out[#out + 1] = gap
        else
            local x, y = ns.UnpackPoint(p)
            out[#out + 1] = R:getID(math.min(x, 0.9999), math.min(y, 0.9999))   -- 1 would spill into the next digit
        end
    end
    if r.loop and #out > 2 and out[#out] == out[1] then out[#out] = nil end   -- Routes closes it
    return out
end

-- our entry in a zone; make: create it. nil when a route of the player's has the name.
-- Routes' tables make an empty entry for any name that's read, hence rawget
local function Entry(R, map, make)
    local zones = R.db.global.routes
    local zone = rawget(zones, map) or (make and zones[map])
    if not zone then return nil end
    local e = rawget(zone, NAME)
    if e and not e.herbscout and type(e.route) == "table" and #e.route > 0 then return nil end
    if make and not (e and e.herbscout) then
        zone[NAME] = nil
        e = zone[NAME]
        if not e then e = {}; zone[NAME] = e end
        e.herbscout, e.color = true, { COLOR[1], COLOR[2], COLOR[3], COLOR[4] }
    end
    return e and e.herbscout and e or nil
end

-- lists it in Routes' own window, where its colour and width can be changed; at login Routes does this itself
local function AddToMenu(R, map)
    local zones, key, id = R.options.args.routes_group.args, tostring(map), NAME:gsub("%s", "\255")
    if not zones[key] then zones[key] = { type = "group", name = ns.ZoneName(map), args = {} } end
    R.routekeys[map] = rawget(R.routekeys, map) or {}
    if not R.routekeys[map][id] then
        R.routekeys[map][id] = NAME
        zones[key].args[id] = R:GetAceOptRouteTable()
    end
end

local function Send()
    if not ns.db then return end
    wipe(sent)
    local R = Addon()
    if not R then return end
    local on = ns.db.useRoutes ~= false
    ns.db.sentTo = ns.db.sentTo or {}   -- zones with an entry of ours, to clear those whose routes are gone
    for map in pairs(ns.db.routes or {}) do ns.db.sentTo[map] = true end
    for map in pairs(ns.db.sentTo) do
        pcall(function()
            local r = on and ns.ShownRoute(map) or nil
            if not on or #ns.RoutesIn(map) == 0 then
                if Entry(R, map) then R.db.global.routes[map][NAME] = nil end
                ns.db.sentTo[map] = nil
                return
            end
            local e = Entry(R, map, r ~= nil)
            if not e then return end
            -- none on show: an empty path draws nothing, and the entry keeps the colour picked for it
            e.route = r and Points(R, r) or {}
            e.metadata = nil
            e.looped = r and r.loop and 1 or false
            local g = r and ns.RouteGeometry(r, map)
            e.length = g and g.length or 0
            sent[map] = r ~= nil or nil
            if r then pcall(AddToMenu, R, map) end
        end)
    end
    pcall(R.DrawWorldmapLines, R)
    pcall(R.DrawMinimapLines, R, true)
    ns.routeVersion = ns.routeVersion + 1   -- our own line comes or goes
end

ns.SendRoutes = Send
ns.RoutesAddon = Addon
ns.RouteSent = function(map) return sent[map] == true end
