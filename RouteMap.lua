-- Herb Scout: draws the zone's shown route, and the one you're recording, on the minimap and the world map, with a ring
-- round each node of the route's herb: gold on the route, grey off it. The route's own line is left to the Routes addon
-- when that has it (RouteSend.lua).
-- Neither map is hooked: each has an overlay frame of ours that looks, while it's visible, whether it has to redraw.

local _, ns = ...
local Plain = ns.Plain

local RING = "Interface\\AddOns\\HerbScout\\ring"   -- made by tools/make_icon.py
local ROUTE, TRAIL = { 0.30, 0.95, 1.0, 0.85 }, { 1.0, 0.30, 0.30, 0.9 }   -- a route, the one being recorded
local ON, OFF = { 1.0, 0.82, 0.2, 1 }, { 0.7, 0.7, 0.7, 0.7 }              -- rings
local MINI_EVERY, WORLD_EVERY = 0.04, 0.1   -- seconds between two looks
-- the minimap's radius in yards by zoom, for a client that doesn't tell
local RADIUS = { [0] = 233 + 1 / 3, [1] = 200, [2] = 166 + 2 / 3, [3] = 133 + 1 / 3, [4] = 100, [5] = 66 + 2 / 3 }

---------------------------------------------------------------------------
-- An overlay's lines and rings, reused from one drawing to the next
---------------------------------------------------------------------------
local function Overlay(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f.lines, f.rings, f.nLines, f.nRings = {}, {}, 0, 0
    return f
end

local function Begin(f) f.nLines, f.nRings = 0, 0 end

local function Finish(f)
    for i = f.nLines + 1, #f.lines do f.lines[i]:Hide() end
    for i = f.nRings + 1, #f.rings do f.rings[i]:Hide() end
end

local function DrawLine(f, point, x1, y1, x2, y2, width, c)
    f.nLines = f.nLines + 1
    local l = f.lines[f.nLines]
    if not l then l = f:CreateLine(nil, "ARTWORK"); f.lines[f.nLines] = l end
    l:SetColorTexture(c[1], c[2], c[3], c[4])
    l:SetThickness(width)
    l:SetStartPoint(point, f, x1, y1)
    l:SetEndPoint(point, f, x2, y2)
    l:Show()
end

local function DrawRing(f, point, x, y, size, c)
    f.nRings = f.nRings + 1
    local t = f.rings[f.nRings]
    if not t then t = f:CreateTexture(nil, "OVERLAY"); t:SetTexture(RING); f.rings[f.nRings] = t end
    t:SetVertexColor(c[1], c[2], c[3], c[4])
    t:SetSize(size, size)
    t:ClearAllPoints()
    t:SetPoint("CENTER", f, point, x, y)
    t:Show()
end

---------------------------------------------------------------------------
-- The part of a line inside the minimap, centred on 0, 0: a circle of radius r, or a square of half-width r
---------------------------------------------------------------------------
local function ClipCircle(x1, y1, x2, y2, r)
    local dx, dy = x2 - x1, y2 - y1
    local a = dx * dx + dy * dy
    if a == 0 then return nil end
    local b, c = x1 * dx + y1 * dy, x1 * x1 + y1 * y1 - r * r
    local disc = b * b - a * c
    if disc <= 0 then return nil end
    local root = math.sqrt(disc)
    local t1, t2 = math.max(0, (-b - root) / a), math.min(1, (-b + root) / a)
    if t1 >= t2 then return nil end
    return x1 + t1 * dx, y1 + t1 * dy, x1 + t2 * dx, y1 + t2 * dy
end

local function ClipSquare(x1, y1, x2, y2, r)
    local dx, dy, t1, t2 = x2 - x1, y2 - y1, 0, 1
    local function Side(p, q)   -- false: all of it is outside this side
        if p == 0 then return q >= 0 end
        local t = q / p
        if p < 0 then t1 = math.max(t1, t) else t2 = math.min(t2, t) end
        return true
    end
    if not (Side(-dx, x1 + r) and Side(dx, r - x1) and Side(-dy, y1 + r) and Side(dy, r - y1)) or t1 >= t2 then return nil end
    return x1 + t1 * dx, y1 + t1 * dy, x1 + t2 * dx, y1 + t2 * dy
end

---------------------------------------------------------------------------
-- Minimap: you're in the middle, north (or the way you face) is up
---------------------------------------------------------------------------
local mini
local last = {}

local function MiniRadius()
    if C_Minimap and C_Minimap.GetViewRadius then
        local ok, r = pcall(C_Minimap.GetViewRadius)
        r = ok and Plain(r)
        if type(r) == "number" and r > 0 then return r end
    end
    return RADIUS[Minimap:GetZoom()] or RADIUS[0]
end

local function Rotates()
    local get = (C_CVar and C_CVar.GetCVar) or GetCVar
    return get and get("rotateMinimap") == "1"
end

local function DrawMini(map, x, y, facing, radius)
    Begin(mini)
    local w, h = ns.MapSize(map)
    local rec, r = ns.RouteRecording(), ns.ShownRoute(map)
    if rec and rec.map ~= map then rec = nil end
    if w and x and (rec or r) then
        local px, py = x * w, y * h
        local half = mini:GetWidth() / 2
        local scale = half / radius
        local sin, cos = math.sin(facing or 0), math.cos(facing or 0)
        local square = GetMinimapShape and GetMinimapShape() == "SQUARE"
        local Clip = square and ClipSquare or ClipCircle
        local edge = half - 2
        local function At(ex, ny)   -- yards east and north of you, to the minimap's own units
            return (ex * cos + ny * sin) * scale, (ny * cos - ex * sin) * scale
        end
        local function Path(route, color)
            local g = ns.RouteGeometry(route, map)
            local s = g and g.segs or {}
            for i = 1, #s, 4 do
                local x1, y1 = At(s[i] - px, py - s[i + 1])
                local x2, y2 = At(s[i + 2] - px, py - s[i + 3])
                x1, y1, x2, y2 = Clip(x1, y1, x2, y2, edge)
                if x1 then DrawLine(mini, "CENTER", x1, y1, x2, y2, 2.5, color) end
            end
        end
        if r then
            if not ns.RouteSent(map) then Path(r, ROUTE) end
            for _, n in ipairs(ns.RouteNodes(r, map).list) do
                local nx, ny = At(n[1] - px, py - n[2])
                local inside
                if square then inside = math.max(math.abs(nx), math.abs(ny)) < half - 8
                else inside = nx * nx + ny * ny < (half - 8) ^ 2 end
                if inside then DrawRing(mini, "CENTER", nx, ny, 18, n[3] and ON or OFF) end
            end
        end
        if rec then Path(rec, TRAIL) end
    end
    Finish(mini)
end

-- whether you moved, turned or zoomed, or the route changed, since the last drawing
local function LookMini(force)
    if not ns.db then return end
    local now = GetTime()
    if force or not last.zoneAt or now - last.zoneAt > 1 then last.zone, last.zoneAt = ns.CurrentZone(), now end
    local map = last.zone
    local rec = ns.RouteRecording()
    local any = map and (ns.ShownRoute(map) or (rec and rec.map == map))
    if not any then
        if last.any then Begin(mini); Finish(mini); last.any = false end
        return
    end
    local x, y = ns.MapPosition(map)
    local facing = Rotates() and GetPlayerFacing and Plain(GetPlayerFacing()) or nil
    local radius = MiniRadius()
    if not force and last.any and last.map == map and last.x == x and last.y == y and last.facing == facing
        and last.radius == radius and last.version == ns.routeVersion then return end
    last.any, last.map, last.x, last.y, last.facing, last.radius, last.version = true, map, x, y, facing, radius, ns.routeVersion
    DrawMini(map, x, y, facing, radius)
end

---------------------------------------------------------------------------
-- World map: over the whole zone, moving and zooming with it
---------------------------------------------------------------------------
local world
local shown = {}

local function LookWorld(force)
    if not ns.db then return end
    local map = Plain(WorldMapFrame:GetMapID())
    local fw, fh = world:GetWidth(), world:GetHeight()
    local scale = world:GetEffectiveScale() / WorldMapFrame:GetEffectiveScale()   -- how far the map is zoomed in
    if not (fw and fw > 0 and scale > 0) then return end
    if not force and shown.map == map and shown.w == fw and shown.scale == scale and shown.version == ns.routeVersion then return end
    shown.map, shown.w, shown.scale, shown.version = map, fw, scale, ns.routeVersion
    -- above the map's own art, below its icons
    local ok, level = pcall(function()
        return WorldMapFrame:GetPinFrameLevelsManager():GetValidFrameLevel("PIN_FRAME_LEVEL_MAP_HIGHLIGHT")
    end)
    world:SetFrameLevel(ok and type(level) == "number" and level or 2100)
    Begin(world)
    local w, h = ns.MapSize(map)
    if w then
        local rec, r = ns.RouteRecording(), ns.ShownRoute(map)
        local function Path(route, color)
            local g = ns.RouteGeometry(route, map)
            local s = g and g.segs or {}
            for i = 1, #s, 4 do
                DrawLine(world, "TOPLEFT", s[i] / w * fw, -s[i + 1] / h * fh, s[i + 2] / w * fw, -s[i + 3] / h * fh, 3 / scale, color)
            end
        end
        if r then
            if not ns.RouteSent(map) then Path(r, ROUTE) end
            for _, n in ipairs(ns.RouteNodes(r, map).list) do
                DrawRing(world, "TOPLEFT", n[1] / w * fw, -n[2] / h * fh, 20 / scale, n[3] and ON or OFF)
            end
        end
        if rec and rec.map == map then Path(rec, TRAIL) end
    end
    Finish(world)
end

---------------------------------------------------------------------------
-- Start-up
---------------------------------------------------------------------------
-- calls look every so often while f is visible. An error stops it, said once, rather than one every frame
local function Watch(f, every, look, what)
    local since = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        since = since + elapsed
        if since < every then return end
        since = 0
        local ok, err = pcall(look)
        if not ok then
            self:SetScript("OnUpdate", nil)
            Begin(self); Finish(self)
            ns.print_("Can't draw routes on the " .. what .. ": " .. tostring(err))
        end
    end)
end

local function BuildWorld()
    if world or not (WorldMapFrame and WorldMapFrame.GetCanvas) then return end
    local canvas = WorldMapFrame:GetCanvas()
    if not canvas then return end
    world = Overlay(canvas)
    Watch(world, WORLD_EVERY, LookWorld, "world map")
    ns.routeWorld = world
end

ns.BuildRouteMaps = function()
    if not mini and Minimap then
        mini = Overlay(Minimap)
        mini:SetFrameLevel((tonumber(Minimap:GetFrameLevel()) or 1) + 1)
        Watch(mini, MINI_EVERY, LookMini, "minimap")
        ns.routeMini = mini
    end
    BuildWorld()
end

ns.ClipCircle, ns.ClipSquare, ns.LookMini, ns.LookWorld = ClipCircle, ClipSquare, LookMini, LookWorld
