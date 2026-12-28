-- Herb Scout: the routes panel. The zone's routes, Record, and under the route on show the zone's herbs with how many of
-- each one's nodes it passes: click a herb to mark its nodes on the maps.

local _, ns = ...
local ItemIcon, ItemName, ZoneName, print_ = ns.ItemIcon, ns.ItemName, ns.ZoneName, ns.print_

local Style, ACCENT, LABEL, FAINT, PAD = ns.Style, ns.ACCENT, ns.LABEL, ns.FAINT, ns.PAD
local Text = Style.Text
local W, ROW_H, MAX_ROWS = 372, 18, 12
local HEAD_Y = ns.CARD_BOTTOM + 8
local GREY, GOLD = "|cff8a8f99", "|cffffd133"

local ui, rows, lines, scroll = nil, {}, {}, 0
local zone          -- the zone on show

local function Line(k, v) GameTooltip:AddDoubleLine(k, v, 0.8, 0.8, 0.8, 1, 1, 1) end
local function Note(s) GameTooltip:AddLine(s, 0.6, 0.6, 0.6, true) end
local function Thousands(n)
    local s = tostring(math.floor(n + 0.5))
    return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
local function HerbText(id) return id and ItemName(id) or "every herb" end

StaticPopupDialogs["HERBSCOUT_DELETE_ROUTE"] = {
    text = "Delete %s?\nYou'd have to ride it again to get it back.",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function(_, data)
        if data then ns.DeleteRoute(data.map, data.route); ns.RefreshRoutes() end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

---------------------------------------------------------------------------
-- Record and Stop, for the buttons and /herbscout route
---------------------------------------------------------------------------
-- herb: item ID, or nil for the one the zone's route on show is for
local function Record(herb)
    local r = ns.ShownRoute(ns.CurrentZone())
    local ok, err = ns.StartRecording(herb or (r and r.herb))
    if ok then print_("Recording your route: ride your loop, then click Stop (or /herbscout route stop).")
    else print_("Can't record: " .. err .. ".") end
    ns.RefreshRoutes()
end

local function Stop()
    local rec = ns.RouteRecording()
    local r, err = ns.StopRecording()
    if r then
        local c = ns.RouteNodes(r, rec.map)
        print_(string.format("Saved %s: %s yards%s, past %d known node%s.", ns.RouteName(r),
            Thousands(ns.RouteGeometry(r, rec.map).length), r.loop and ", a loop" or "", c.on, c.on == 1 and "" or "s"))
    else
        print_("No route saved: " .. err .. ".")
    end
    ns.RefreshRoutes()
end

local function Cancel()
    if not ns.RouteRecording() then print_("Nothing is being recorded."); return end
    ns.CancelRecording()
    print_("Recording thrown away.")
    ns.RefreshRoutes()
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------
local function Tip(title, fill)
    return function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(title, ACCENT[1], ACCENT[2], ACCENT[3])
        fill(ns.ShownRoute(zone))
        GameTooltip:Show()
    end
end
local TIPS = {
    Tip("On the route", function(r)
        if r then Line("Known nodes: " .. HerbText(r.herb), tostring(ns.RouteNodes(r, zone).on)) end
        Note("Within " .. ns.ROUTE_NEAR .. " yards of the path. New nodes join by themselves.")
    end),
    Tip("Off the route", function(r)
        if r then Line("Known nodes: " .. HerbText(r.herb), tostring(ns.RouteNodes(r, zone).off)) end
        Note("The rest of the zone's: grey rings on the map. If there are many, a different loop may be better.")
    end),
    Tip("Length", function(r)
        local g = r and ns.RouteGeometry(r, zone)
        if g then Line(r.loop and "Once around" or "End to end", Thousands(g.length) .. " yards") end
    end),
    Tip("Worth", function(r)
        if r then Line("The nodes on the route", ns.Money(ns.RouteNodes(r, zone).value)) end
        Note("If every one of them were up. Usually only some are.")
    end),
}

local function OnRowClick(self, button)
    local l = self.line
    if not l then return end
    if l.route then
        if button == "RightButton" then
            StaticPopup_Show("HERBSCOUT_DELETE_ROUTE", ns.RouteName(l.route), nil, { map = zone, route = l.route })
            return
        end
        ns.ShowRoute(zone, not l.route.shown and l.route or nil)
    elseif l.of and button ~= "RightButton" then
        ns.SetRouteHerb(l.of, l.herb)
    end
    ns.RefreshRoutes()
end

local function OnRowEnter(self)
    local l = self.line
    if not l then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if l.route then
        GameTooltip:AddLine(ns.RouteName(l.route), 1, 1, 1)
        local g = ns.RouteGeometry(l.route, zone)
        if g then Line(l.route.loop and "Loop" or "One way", Thousands(g.length) .. " yards") end
        Note(l.route.shown and "Click: take it off the maps" or "Click: show it on the maps")
        Note("Right-click: delete it")
        Note("/herbscout route name <name>: rename the one on show")
    else
        GameTooltip:AddLine(l.herb and ItemName(l.herb) or "Every herb you can pick", 1, 1, 1)
        if l.count then Line("On the route", tostring(l.count.on)); Line("Off it", tostring(l.count.off)) end
        Note("Click: mark these nodes on the maps")
    end
    GameTooltip:Show()
end

local function Build()
    if ui then return end
    ui = Style.Window({ name = "HerbScoutRoutes", width = W, icon = ns.ICON, posKey = "routePoint",
        place = function(f) f:SetPoint("LEFT", 60, 60) end, onClose = function() ns.db.routesShown = false end })
    ns.routeUI = ui
    ui.title:SetWidth(W - 110)
    Style.Tiles(ui, W, TIPS)
    Style.Card(ui, W)

    local function Cols(row, font)
        row.name = Text(row, font); row.name:SetWidth(230)
        if row.name.SetWordWrap then row.name:SetWordWrap(false) end
        row.on = Text(row, font, "RIGHT"); row.on:SetPoint("RIGHT", -50, 0); row.on:SetWidth(50)
        row.off = Text(row, font, "RIGHT"); row.off:SetPoint("RIGHT", 0, 0); row.off:SetWidth(40)
    end
    ui.head = CreateFrame("Frame", nil, ui)
    ui.head:SetSize(W - PAD * 2, ROW_H); ui.head:SetPoint("TOPLEFT", PAD, -HEAD_Y)
    Cols(ui.head, "GameFontNormalSmall")
    ui.head.name:SetPoint("LEFT", 0, 0)
    for _, k in ipairs({ "name", "on", "off" }) do ui.head[k]:SetTextColor(LABEL[1], LABEL[2], LABEL[3]) end
    ui.head.name:SetText("Route"); ui.head.on:SetText("On it"); ui.head.off:SetText("Off it")

    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, ui)
        row:SetSize(W - PAD * 2, ROW_H)
        row:SetPoint("TOPLEFT", PAD, -HEAD_Y - i * ROW_H)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        row.sel = row:CreateTexture(nil, "BACKGROUND")
        row.sel:SetAllPoints(); row.sel:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.10)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(14, 14); row.icon:SetPoint("LEFT", 14, 0)
        Cols(row)
        row:SetScript("OnClick", OnRowClick)
        row:SetScript("OnEnter", OnRowEnter)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[i] = row
    end

    ui.foot = Text(ui, "GameFontNormalSmall"); ui.foot:SetTextColor(FAINT[1], FAINT[2], FAINT[3])
    ui.record = Style.TextButton(ui, "Record", 50, "RIGHT", function()
        return ns.RouteRecording() and "Save what you've ridden as a route."
            or "Ride your farming loop once while Herb Scout notes the way. Flights and portals are left out."
    end, function() if ns.RouteRecording() then Stop() else Record() end end)
    ui.cancel = Style.TextButton(ui, "Cancel", 50, "RIGHT", "Throw away what you've ridden so far.", Cancel)
    ui.cancel:SetPoint("RIGHT", ui.record, "LEFT", -8, 0)

    ui:EnableMouseWheel(true)
    ui:SetScript("OnMouseWheel", function(_, delta) scroll = scroll - delta; ns.RefreshRoutes() end)
    local since = 0
    ui:SetScript("OnUpdate", function(_, elapsed)   -- the zone you're in, and the length while recording
        since = since + elapsed
        if since >= 1 then since = 0; ns.RefreshRoutes() end
    end)
    ui:SetShown(ns.db.routesShown == true)
    ns.RefreshRoutes()
end

local function Fill(r)
    wipe(lines)
    for _, o in ipairs(ns.RoutesIn(zone)) do
        lines[#lines + 1] = { route = o }
        if o == r then
            local c, all = ns.RouteNodes(o, zone), { on = 0, off = 0 }
            local mark = #lines + 1
            lines[mark] = { of = o, count = all }
            for _, h in ipairs(ns.RouteHerbs(zone)) do
                local n = c.herbs[h.id] or { on = 0, off = 0 }
                all.on, all.off = all.on + n.on, all.off + n.off
                lines[#lines + 1] = { of = o, herb = h.id, count = n }
            end
        end
    end
end

ns.RefreshRoutes = function()
    if not (ui and ui:IsShown()) then return end
    local rec = ns.RouteRecording()
    zone = ns.CurrentZone()
    local r = ns.ShownRoute(zone)
    Fill(r)
    ui.title:SetText("Routes: " .. (zone and ZoneName(zone) or "?"))

    local T, c, g = ui.tiles, r and ns.RouteNodes(r, zone), r and ns.RouteGeometry(r, zone)
    Style.SetTile(T[1], c and c.on or "-", "on it")
    Style.SetTile(T[2], c and c.off or "-", "off it")
    Style.SetTile(T[3], g and Thousands(g.length) or "-", "yd")
    Style.SetTile(T[4], c and c.value > 0 and ns.Coins(c.value) or "-", "")

    ui.cardIcon:SetShown(not rec and r and r.herb and true or false)
    if rec then
        Style.SetAccent(ui, 1.0, 0.30, 0.30)
        local len = ns.RouteGeometry(rec, rec.map)
        ui.cardTitle:SetText("Recording" .. (rec.map ~= zone and (" in " .. ZoneName(rec.map)) or ""))
        ui.cardSub:SetText(Thousands(len and len.length or 0) .. " yards  ·  "
            .. (rec.map ~= zone and "paused until you're back" or "ride your loop, then click Stop"))
    else
        Style.SetAccent(ui, ACCENT[1], ACCENT[2], ACCENT[3])
        if r then
            if r.herb then ui.cardIcon:SetTexture(ItemIcon(r.herb)) end
            ui.cardTitle:SetText(ns.RouteName(r))
            ui.cardSub:SetText((r.loop and "Loop" or "One way") .. "  ·  marking " .. HerbText(r.herb))
        elseif #lines > 0 then
            ui.cardTitle:SetText("No route on the maps")
            ui.cardSub:SetText("Click one to show it")
        else
            ui.cardTitle:SetText("No route here yet")
            ui.cardSub:SetText("Click Record and ride your loop once")
        end
    end

    scroll = math.max(0, math.min(scroll, #lines - MAX_ROWS))
    local shown = 0
    for i = 1, MAX_ROWS do
        local row, l = rows[i], lines[i + scroll]
        row.line = l
        row:SetShown(l ~= nil)
        if l then
            shown = i
            local chosen = l.of and l.of.herb == l.herb
            row.sel:SetShown((l.route and l.route.shown) or chosen or false)
            row.icon:SetShown(l.herb ~= nil)
            row.name:ClearAllPoints(); row.name:SetPoint("LEFT", l.route and 0 or 32, 0)
            if l.route then
                row.name:SetText(ns.RouteName(l.route))
                row.on:SetText(""); row.off:SetText("")
            else
                if l.herb then row.icon:SetTexture(ItemIcon(l.herb)) end
                row.name:SetText((chosen and GOLD or "|cffe6e6e6") .. (l.herb and ItemName(l.herb) or "Every herb") .. "|r")
                row.on:SetText(l.count.on > 0 and l.count.on or (GREY .. "-|r"))
                row.off:SetText(GREY .. (l.count.off > 0 and l.count.off or "-") .. "|r")
            end
        end
    end
    ui.head:SetShown(shown > 0)
    local y = -HEAD_Y - (shown > 0 and (shown + 1) * ROW_H or 0) - 6
    ui.foot:ClearAllPoints(); ui.foot:SetPoint("TOPLEFT", PAD, y)
    ui.foot:SetText(not ns.GMReady() and "Nodes need GatherMate2" or (#lines > MAX_ROWS and "Scroll for more")
        or (r and "Click a herb to mark its nodes") or "")
    ui.record:ClearAllPoints(); ui.record:SetPoint("TOPRIGHT", -PAD, y)
    ui.record.text:SetText(rec and "Stop" or "Record")
    ui.cancel:SetShown(rec ~= nil)
    ui:SetHeight(-y + 14 + PAD)
end

ns.ToggleRoutes = function(show)
    Build()
    if show == nil then show = not ui:IsShown() end
    ns.db.routesShown = show
    ui:SetShown(show)
    if show then ns.RefreshRoutes() end
end

-- /herbscout route [record [herb] | stop | cancel | name <name>]
ns.RouteCommand = function(rest)
    local cmd, arg = rest:match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "" then
        ns.ToggleRoutes()
    elseif cmd == "record" or cmd == "start" then
        local h = arg ~= "" and ns.Find(arg) or nil
        if arg ~= "" and not h then print_("No herb called \"" .. arg .. "\"."); return end
        ns.ToggleRoutes(true)
        Record(h and h.id)
    elseif cmd == "stop" or cmd == "save" then
        Stop()
    elseif cmd == "cancel" then
        Cancel()
    elseif cmd == "name" then
        local r = ns.ShownRoute(ns.CurrentZone())
        if not r then print_("Show a route first: /herbscout route."); return end
        r.name = arg ~= "" and arg or nil
        print_("It's now called " .. ns.RouteName(r) .. ".")
        ns.RefreshRoutes()
    else
        print_("/herbscout route [record [herb] | stop | cancel | name <name>]")
    end
end

ns.BuildRoutes = Build
local applyLook = ns.ApplyLook   -- size and background from the settings
ns.ApplyLook = function()
    applyLook()
    if ui then Style.ApplyLook(ui) end
end
