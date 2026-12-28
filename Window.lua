-- Herb Scout: the window. Three views:
--   Here   the herbs you can pick in the zone you're in, best node first: what to go for and what to skip
--   All    every herb (or every one you can pick) with its price, trend and what a node is worth
--   Zones  every zone by what an hour (once you've farmed there) or an average node there is worth to you: where to go
-- Click a herb for the zones it grows in; click a zone (in Zones) for its herbs.

local _, ns = ...
local ItemIcon, ItemName, Money, print_, ZoneName = ns.ItemIcon, ns.ItemName, ns.Money, ns.print_, ns.ZoneName

local Style, ACCENT, LABEL, FAINT, PAD = ns.Style, ns.ACCENT, ns.LABEL, ns.FAINT, ns.PAD
local Text = Style.Text

local W, ROW_H, MAX_ROWS = 520, 18, 18
local TABS_Y = ns.CARD_BOTTOM + 8        -- the views, under the card
local HEAD_Y = TABS_Y + 18               -- the column headers
local TOP = HEAD_Y + 16                  -- the first row
local MAX_WAYPOINTS = 30
local GO, SKIP = 0.6, 0.25   -- a node worth this share of the best one here or more: go for it; less than SKIP: skip it
local GREY, GREEN, AMBER, RED = "|cff8a8f99", "|cff66e07a", "|cffffc040", "|cffe06060"
local PLAIN = "|cffe6e6e6"   -- names with no verdict

-- the columns, right-aligned from the row's right edge: key, header, width, offset, sort key.
-- The first one is the skill in All, and the share of the zone's nodes in Here and in a zone's herbs.
local COLUMNS = {
    { "skill", "Skill", 36, -254, "skill" },
    { "price", "Price", 66, -184, "price" },
    { "trend", "Trend", 40, -140, "trend" },
    { "node", "Per node", 62, -74, "node" },
    { "sells", "Sells", 36, -34 },
    { "have", "Have", 30, 0 },
}

-- without Auction Ledger there's nothing to put under Sells: leave the column out and close the gap
local function DropSells()
    for i, c in ipairs(COLUMNS) do
        if c[1] == "sells" then
            table.remove(COLUMNS, i)
            for k = 1, i - 1 do COLUMNS[k][4] = COLUMNS[k][4] + c[3] end
            return
        end
    end
end

-- money short enough for a column or a tile: gold and silver, or silver and copper
local function Coins(c)
    if not c then return GREY .. "-|r" end
    return ns.ShortMoney(c + 0.5)
end

local function Pct(x) return string.format("%+d%%", math.floor(x * 100 + (x >= 0 and 0.5 or -0.5))) end

local function TrendText(t)
    if not t then return GREY .. "-|r" end
    if t >= 0.05 then return GREEN .. Pct(t) .. "|r" end
    if t <= -0.05 then return RED .. Pct(t) .. "|r" end
    return GREY .. Pct(t) .. "|r"
end

local function SellsText(l)
    if not (l and l.rate) then return GREY .. "-|r" end
    local c = l.rate >= 0.7 and GREEN or (l.rate >= 0.4 and AMBER or RED)
    return c .. math.floor(l.rate * 100 + 0.5) .. "%|r"
end

-- go for it / worth it / skip, from a herb's node against the best node in the zone
local function Verdict(e)
    if e and e.info.herb.always then return GREEN, "always pick" end   -- Black Lotus, priced or not
    if not (e and e.ratio) then return GREY, "no price" end
    if e.ratio >= GO then return GREEN, e.rank == 1 and "best here" or "go for it" end
    if e.ratio < SKIP then return GREY, "skip" end
    return "|cffffffff", "worth it"
end

-- an item's name in its quality colour
local function QualityName(id, q)
    local name = ItemName(id)
    local hex
    if q and C_Item and C_Item.GetItemQualityColor then
        local ok, _, _, _, h = pcall(C_Item.GetItemQualityColor, q)
        if ok and type(h) == "string" then hex = h end
    end
    if not hex and q and GetItemQualityColor then
        local ok, _, _, _, h = pcall(GetItemQualityColor, q)
        if ok and type(h) == "string" then hex = h end
    end
    return hex and ("|c" .. hex .. name .. "|r") or name
end

-- how often a node gives it: "1.2 a node", "15% of nodes", "1 in 40 nodes"
local function Often(rate)
    if rate >= 1 then return string.format("%.1f a node", rate) end
    if rate >= 0.1 then return math.floor(rate * 100 + 0.5) .. "% of nodes" end
    return "1 in " .. math.floor(1 / rate + 0.5) .. " nodes"
end

-- small icons of a herb's secondaries worth the most, after its name in the list
local function ExtraIcons(i)
    local out, n = "", 0
    for _, x in ipairs(i.extras or {}) do
        if x.price and n < 3 then
            out = out .. " |T" .. ItemIcon(x.id) .. ":12:12|t"
            n = n + 1
        end
    end
    return out
end

local BagsTooltip

local function Levels(map)
    local lv = ns.ZONES[map]
    return lv and lv[2] and (GREY .. "  " .. lv[2] .. "-" .. lv[3] .. "|r") or ""
end

---------------------------------------------------------------------------
-- Map and waypoints
---------------------------------------------------------------------------
local function OpenMap(map)
    if map == ns.HYJAL then map = ns.KALIMDOR end   -- its own map not found
    if OpenWorldMap and pcall(OpenWorldMap, map) then return end
    if WorldMapFrame then
        if not WorldMapFrame:IsShown() and ToggleWorldMap then ToggleWorldMap() end
        if WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, map) end
    end
end

-- a waypoint on each node GatherMate2 has of this herb in the zone (TomTom), or on the first one (the game's own pin)
local function Waypoints(h, map)
    local spots = ns.NodeSpots(h, map)
    local zone = ZoneName(map)
    if #spots == 0 then
        print_(string.format("GatherMate2 has no %s nodes in %s yet.", ItemName(h.id), zone))
        return
    end
    if TomTom and TomTom.AddWaypoint then
        local n = math.min(#spots, MAX_WAYPOINTS)
        for i = 1, n do
            pcall(TomTom.AddWaypoint, TomTom, map, spots[i][1], spots[i][2],
                { title = ItemName(h.id), persistent = false, minimap = true, world = true })
        end
        print_(string.format("Added %d TomTom waypoint%s for %s in %s%s.", n, n == 1 and "" or "s", ItemName(h.id), zone,
            #spots > n and (" (of " .. #spots .. ")") or ""))
    elseif C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, spots[1][1], spots[1][2]))
        if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
        print_(string.format("Map pin on a %s node in %s. Install TomTom for a waypoint on every node.", ItemName(h.id), zone))
    else
        print_("Install TomTom for waypoints to the nodes.")
    end
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
local function Line(k, v) GameTooltip:AddDoubleLine(k, v, 0.8, 0.8, 0.8, 1, 1, 1) end
local function Note(s) GameTooltip:AddLine(s, 0.6, 0.6, 0.6, true) end

-- a herb: its price, what a node gives, your auctions. In a zone (e: its ZoneSummary entry), how it ranks there.
local function HerbTooltip(row, i, e, map)
    local h = i.herb
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, h.id) then
        GameTooltip:AddLine(" ")
    else
        GameTooltip:AddLine(ItemName(h.id), 1, 1, 1)
    end
    if e and map then
        local color, word = Verdict(e)
        local s = ns.ZoneSummary(map)
        GameTooltip:AddLine(string.format("%s%s|r: #%d of %d in %s", color, word, e.rank, #s.herbs, ZoneName(map)), 1, 1, 1)
        if not s.guess then Line("Its share of the nodes here", math.floor(e.share * 100 + 0.5) .. "%") end
        if s.avg then Line("An average node here", Money(s.avg)) end
        GameTooltip:AddLine(" ")
    end
    local skill = ns.char and ns.char.skill
    Line("Herbalism needed", (skill and skill < h.skill and RED or "") .. h.skill .. (skill and skill < h.skill and "|r" or ""))
    if i.price then
        Line(i.priceFrom == "ledger" and "Price (your sales)" or "Auction house price", Money(i.price))
    else
        Line("Auction house price", GREY .. "not seen|r")
    end
    if i.age then Line("Last seen", i.age == 0 and "today" or (i.age == 1 and "yesterday" or (i.age .. " days ago"))) end
    local hist = i.history
    if hist then
        if hist.usual then Line("Usual price (" .. ns.TREND_DAYS .. " days)", Money(hist.usual)) end
        if hist.low ~= hist.high then Line("Low / high", Money(hist.low) .. " / " .. Money(hist.high)) end
        if hist.available then Line("Up at the last scan", tostring(hist.available)) end
    end
    if i.trend then Line("Now against the usual", TrendText(i.trend)) end

    GameTooltip:AddLine(" ")
    Line("Herbs per node", string.format("%.1f", i.yield))
    Note(i.learned and string.format("Learned from the %d nodes you've picked.", i.nodesPicked)
        or string.format("A typical node, until you've picked %d (%d so far).", ns.LEARN_AFTER, i.nodesPicked))
    if #(i.extras or {}) > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Its nodes may also give", ACCENT[1], ACCENT[2], ACCENT[3])
        for _, x in ipairs(i.extras) do
            Line(QualityName(x.id, x.quality), Often(x.rate) .. (x.price and (GREY .. ",|r " .. Money(x.price) .. GREY .. " each, adds|r "
                .. Money(x.value) .. GREY .. " a node|r") or (GREY .. ", no price|r")))
        end
    end
    if i.node then Line("A node is worth", Money(i.node) .. ((ns.db.extras or #(i.extras or {}) == 0) and "" or " (herb only)")) end

    local l = i.ledger
    if l and (l.sold + l.unsold + l.live) > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Your auctions (Auction Ledger, last " .. ns.LEDGER_DAYS .. " days)", ACCENT[1], ACCENT[2], ACCENT[3])
        if l.sold > 0 then Line("Sold", l.sold .. " at " .. Money(l.each) .. " each") end
        if l.unsold > 0 then Line("Didn't sell", tostring(l.unsold)) end
        if l.rate then Line("Sells", SellsText(l)) end
        if l.live > 0 then Line("Up now", tostring(l.live)) end
    end
    if i.have and i.have > 0 then
        Line("In your bags and bank", i.have .. (i.haveValue and ("  " .. GREY .. "worth|r " .. Money(i.haveValue)) or ""))
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: where it grows", 0.5, 0.5, 0.5)
    GameTooltip:AddLine("Click its trend: the price by day or hour", 0.5, 0.5, 0.5)
    if map then GameTooltip:AddLine("Shift-click: waypoints to its nodes in " .. ZoneName(map), 0.5, 0.5, 0.5) end
    GameTooltip:Show()
end

-- one of a herb's zones
local function ZoneTooltip(row, z, h)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ZoneName(z.map), 1, 1, 1)
    local lv = ns.ZONES[z.map]
    if lv and lv[2] then Line("Zone level", lv[2] .. "-" .. lv[3]) end
    if z.picked > 0 then Line("You picked " .. ItemName(h.id) .. " here", z.picked .. " times") end
    if z.known > 0 then Line("Nodes on GatherMate2's map", tostring(z.known)) end
    if z.picked == 0 and z.known == 0 then Note("From the starting list: it grows here, but you haven't found it here yet.") end
    local e, s = ns.RankIn(h, z.map)
    if e and s.avg then Line("Rank here", string.format("#%d of %d", e.rank, #s.herbs)) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: open the map", 0.5, 0.5, 0.5)
    if z.known > 0 then GameTooltip:AddLine("Shift-click: waypoints to the nodes", 0.5, 0.5, 0.5) end
    GameTooltip:Show()
end

-- a zone in the Zones view: what an average node is worth there, and its herbs
local function AreaTooltip(row, s, anchor)
    GameTooltip:SetOwner(row, anchor or "ANCHOR_RIGHT")
    GameTooltip:AddLine(ZoneName(s.map), 1, 1, 1)
    local lv = ns.ZONES[s.map]
    if lv and lv[2] then Line("Zone level", lv[2] .. "-" .. lv[3]) end
    Line("An average node here", Money(s.avg))
    if s.hour then
        Line("Nodes you find an hour", string.format("%.0f", s.perHour))
        Line("Worth an hour", Money(s.hour))
        Note(string.format("From %d minutes of farming here.", s.timed / 60))
    else
        Note(string.format("Its value per hour shows once you've farmed here for %d minutes (%d so far).", ns.PACE_MIN / 60, s.timed / 60))
    end
    if s.guess then
        Note("No nodes known here yet, so every herb that grows here counts the same. Pick some, or let GatherMate2 "
            .. "map them, for a truer number.")
    else
        Line("Nodes known here", tostring(s.nodes))
    end
    GameTooltip:AddLine(" ")
    for _, e in ipairs(s.herbs) do
        local color = Verdict(e)
        GameTooltip:AddDoubleLine(color .. ItemName(e.info.herb.id) .. "|r" .. (s.guess and "" or
            (GREY .. "  " .. math.floor(e.share * 100 + 0.5) .. "% of nodes|r")), Money(e.info.node), 1, 1, 1, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    if not anchor then GameTooltip:AddLine("Click: its herbs. Shift-click: open the map", 0.5, 0.5, 0.5) end
    GameTooltip:Show()
end

-- the herbs in your bags and bank, each with what it's worth
BagsTooltip = function(owner)
    local inv = ns.Inventory()
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Herbs in your bags and bank", ACCENT[1], ACCENT[2], ACCENT[3])
    if #inv.items == 0 then
        Note("None.")
    else
        for _, x in ipairs(inv.items) do
            GameTooltip:AddDoubleLine("|T" .. ItemIcon(x.id) .. ":14:14|t " .. QualityName(x.id, ns.Quality(x.id))
                .. GREY .. " x" .. x.count .. "|r", x.price and Money(x.value) or (GREY .. "no price|r"), 1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine(" ")
        Line("Total", Money(inv.total))
        if inv.unpriced > 0 then Note("Herbs with no price aren't in the total.") end
    end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Building the window
---------------------------------------------------------------------------
local ui, rows, heads, tabs = nil, {}, {}, {}
local scroll = 0
local selected, openArea = nil, nil   -- the herb whose zones are open; the zone whose herbs are open (Zones view)
-- what the list shows:
--   { info = i, entry = e, map = m }   a herb (in a zone, with its rank there)
--   { zone = z, herb = h }             one of the open herb's zones
--   { area = s }                       a zone in the Zones view
--   { text = "..." }
local lines = {}

local function OnRowClick(self)
    local l = self.line
    if not l then return end
    if l.info then
        if IsShiftKeyDown() and l.map then Waypoints(l.info.herb, l.map); return end
        selected = selected ~= l.info.herb and l.info.herb or nil
        ns.RefreshWindow()
    elseif l.zone then
        if IsShiftKeyDown() then Waypoints(l.herb, l.zone.map) else OpenMap(l.zone.map) end
    elseif l.area then
        if IsShiftKeyDown() then OpenMap(l.area.map); return end
        openArea = openArea ~= l.area.map and l.area.map or nil
        selected = nil
        ns.RefreshWindow()
    end
end

local function SetView(v)
    ns.db.view = v
    scroll, selected = 0, nil
    ns.Refresh()
end

-- the tiles' tooltips: the zone you're in, your Herbalism, what you carry
local TIPS = {
    function(self)
        local s = ns.ZoneSummary(ns.CurrentZone())
        if s and s.avg then AreaTooltip(self, s, "ANCHOR_BOTTOM") end
    end,
    function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("The best zones for you", ACCENT[1], ACCENT[2], ACCENT[3])
        local here = ns.CurrentZone()
        for k, s in ipairs(ns.ZoneRanking()) do
            if k <= 5 or s.map == here then
                Line((s.map == here and GREEN or "") .. k .. ". " .. ZoneName(s.map) .. (s.map == here and "|r" or ""), Money(s.avg))
            end
        end
        Note("By what an average node is worth.")
        GameTooltip:Show()
    end,
    function(self)
        local skill, max = ns.char and ns.char.skill, ns.char and ns.char.max
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Herbalism", ACCENT[1], ACCENT[2], ACCENT[3])
        Line("Your skill", skill and (skill .. " / " .. (max or 300)) or "not learned")
        Line("Prices from Auctionator", ns.API() and "yes" or (RED .. "not installed|r"))
        if ns.LedgerReady() then Line("Your sales from Auction Ledger", "yes") end
        Line("Nodes from GatherMate2", ns.GMReady() and "yes" or "no")
        GameTooltip:Show()
    end,
    function(self) BagsTooltip(self) end,
}

ns.BuildWindow = function()
    if ui then return end
    if not ns.LedgerReady() then DropSells() end
    ui = Style.Window({ name = "HerbScoutFrame", width = W, icon = ns.ICON, posKey = "point",
        place = function(f) f:SetPoint("CENTER", 0, 80) end, onClose = function() ns.db.hidden = true end })
    ns.ui = ui
    table.insert(UISpecialFrames, "HerbScoutFrame")   -- Escape closes it

    -- header, left of the gear
    local scan = Style.TextButton(ui, "Scan", 34, "RIGHT", "Search the auction house for every herb with Auctionator, so the "
        .. "prices are fresh. The auction house must be open.", function() ns.ScanNow() end)
    scan:SetPoint("RIGHT", ui.gear, "LEFT", -10, 0)
    local session = Style.TextButton(ui, "Session", 50, "RIGHT", "The farming session: what this run has given you, per hour, "
        .. "and your past runs.", function() ns.ToggleSession() end)
    session:SetPoint("RIGHT", scan, "LEFT", -8, 0)
    local routes = Style.TextButton(ui, "Routes", 46, "RIGHT", "Farming routes: ride a loop once to record it, then follow it on "
        .. "the minimap and the world map, with its nodes marked.", function() ns.ToggleRoutes() end)
    routes:SetPoint("RIGHT", session, "LEFT", -8, 0)
    ui.title:SetWidth(W - 246)

    Style.Tiles(ui, W, TIPS)
    Style.Card(ui, W)
    Style.SetAccent(ui, ACCENT[1], ACCENT[2], ACCENT[3])

    -- the views, under the card
    for i, v in ipairs({ { "here", "Here", "The herbs in the zone you're in: what to go for and what to skip." },
                         { "all", "All", "Every herb, with its price, trend and what a node is worth." },
                         { "zones", "Zones", "Every zone by what an hour or an average node there is worth to you: where to farm." } }) do
        local b = Style.TextButton(ui, v[2], 40, "LEFT", v[3], function() SetView(v[1]) end)
        b:SetPoint("TOPLEFT", PAD + (i - 1) * 46, -TABS_Y)
        b.view = v[1]
        tabs[i] = b
    end
    ui.filter = Style.TextButton(ui, "", 70, "RIGHT", function()
        return ns.db.onlyPickable and "Showing the herbs your Herbalism can pick. Click to show every herb."
            or "Showing every herb. Click to show only the ones your Herbalism can pick."
    end, function() ns.db.onlyPickable = not ns.db.onlyPickable; ns.Refresh() end)
    ui.filter:SetPoint("TOPRIGHT", -PAD, -TABS_Y)

    -- column headers: click one to sort by it (All view)
    local headRow = CreateFrame("Frame", nil, ui)
    headRow:SetSize(W - PAD * 2, 14); headRow:SetPoint("TOPLEFT", PAD, -HEAD_Y)
    -- (or, with areaSort, in the zone list)
    local function Head(key, label, sortKey, justify, width, point, x, areaSort)
        local b = CreateFrame("Button", nil, headRow)
        b:SetSize(width, 14); b:SetPoint(point, x, 0)
        b.text = Text(b, "GameFontNormalSmall", justify); b.text:SetAllPoints(); b.text:SetText(label)
        b.text:SetTextColor(LABEL[1], LABEL[2], LABEL[3])
        b.sortKey, b.areaSort = sortKey, areaSort
        if sortKey then
            b:SetScript("OnClick", function()
                if ns.db.view ~= "all" then return end
                ns.db.sort = sortKey; scroll = 0; ns.RefreshWindow()
            end)
            b:SetScript("OnEnter", function(self) if ns.db.view == "all" then self.text:SetTextColor(1, 1, 1) end end)
            b:SetScript("OnLeave", function() ns.RefreshWindow() end)
        elseif areaSort then
            b:SetScript("OnClick", function() ns.db.zoneSort = areaSort; scroll = 0; ns.RefreshWindow() end)
            b:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
            b:SetScript("OnLeave", function() ns.RefreshWindow() end)
        end
        heads[key] = b
    end
    Head("name", "Herb", "name", "LEFT", 150, "LEFT", 0)
    for _, c in ipairs(COLUMNS) do Head(c[1], c[2], c[5], "RIGHT", c[3], "RIGHT", c[4]) end
    Head("mid", "Best herb", nil, "LEFT", 118, "LEFT", 176)   -- the zone list's own columns
    Head("avg", "Avg node", nil, "RIGHT", 62, "RIGHT", -138, "node")
    Head("pace", "Nodes/hr", nil, "RIGHT", 54, "RIGHT", -70)
    Head("hour", "Per hour", nil, "RIGHT", 60, "RIGHT", 0, "hour")

    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, ui)
        row:SetSize(W - PAD * 2, ROW_H)
        row:SetPoint("TOPLEFT", PAD, -TOP - (i - 1) * ROW_H)
        row:RegisterForClicks("LeftButtonUp")
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        row.sel = row:CreateTexture(nil, "BACKGROUND")
        row.sel:SetAllPoints(); row.sel:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.10)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(14, 14); row.icon:SetPoint("LEFT", 0, 0)
        row.name = Text(row); row.name:SetPoint("LEFT", 18, 0); row.name:SetWidth(150)
        if row.name.SetWordWrap then row.name:SetWordWrap(false) end
        row.cols = {}
        for _, c in ipairs(COLUMNS) do
            local t = Text(row); t:SetPoint("RIGHT", c[4], 0); t:SetWidth(c[3]); t:SetJustifyH("RIGHT")
            row.cols[c[1]] = t
        end
        -- the trend is a button of its own: what it means on hover, the price graph on click
        local tb = CreateFrame("Button", nil, row)
        tb:SetSize(44, ROW_H); tb:SetPoint("RIGHT", row.cols.trend, "RIGHT", 2, 0)
        local under = tb:CreateTexture(nil, "HIGHLIGHT")
        under:SetPoint("BOTTOMLEFT", 2, 1); under:SetPoint("BOTTOMRIGHT", -2, 1); under:SetHeight(1)
        under:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
        tb:SetScript("OnEnter", function(self)
            local l = row.line
            if l and l.info then ns.TrendTooltip(self, l.info, true) end
        end)
        tb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        tb:SetScript("OnClick", function()
            local l = row.line
            if l and l.info then ns.TogglePrices(l.info.herb) end
        end)
        row.trendBtn = tb
        -- a herb's zone: name and levels on the left, what's known there on the right
        row.zone = Text(row); row.zone:SetPoint("LEFT", 30, 0); row.zone:SetWidth(210)
        row.where = Text(row); row.where:SetPoint("RIGHT", 0, 0); row.where:SetWidth(210); row.where:SetJustifyH("RIGHT")
        -- a zone in the Zones view: name, its best herb, what an average node is worth, nodes and value an hour
        row.area = Text(row); row.area:SetPoint("LEFT", 0, 0); row.area:SetWidth(172)
        row.mid = Text(row); row.mid:SetPoint("LEFT", 176, 0); row.mid:SetWidth(118)
        if row.mid.SetWordWrap then row.mid:SetWordWrap(false) end
        row.avg = Text(row); row.avg:SetPoint("RIGHT", -138, 0); row.avg:SetWidth(62); row.avg:SetJustifyH("RIGHT")
        row.pace = Text(row); row.pace:SetPoint("RIGHT", -70, 0); row.pace:SetWidth(54); row.pace:SetJustifyH("RIGHT")
        row.hour = Text(row); row.hour:SetPoint("RIGHT", 0, 0); row.hour:SetWidth(60); row.hour:SetJustifyH("RIGHT")
        row:SetScript("OnEnter", function(self)
            local l = self.line
            if not l then return end
            if l.info then HerbTooltip(self, l.info, l.entry, l.map)
            elseif l.zone then ZoneTooltip(self, l.zone, l.herb)
            elseif l.area then AreaTooltip(self, l.area) end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", OnRowClick)
        rows[i] = row
    end
    ui.footer = Text(ui, "GameFontNormalSmall"); ui.footer:SetPoint("BOTTOMLEFT", PAD, PAD - 3)
    ui.footer:SetTextColor(FAINT[1], FAINT[2], FAINT[3]); ui.footer:SetWidth(W - PAD * 2)
    if ui.footer.SetWordWrap then ui.footer:SetWordWrap(false) end

    ui:EnableMouseWheel(true)
    ui:SetScript("OnMouseWheel", function(_, delta)
        scroll = math.max(0, math.min(math.max(0, #lines - MAX_ROWS), scroll - delta * 3))
        ns.RefreshWindow()
    end)
    local since = 0
    ui:SetScript("OnUpdate", function(_, elapsed)   -- prices change as Auctionator scans
        since = since + elapsed
        if since >= 10 then since = 0; ns.Refresh() end
    end)
    ui:SetShown(not ns.db.hidden)
    ns.RefreshWindow()
end

---------------------------------------------------------------------------
-- What each view lists
---------------------------------------------------------------------------
local function AddHerb(i, entry, map)
    lines[#lines + 1] = { info = i, entry = entry, map = map }
    if selected == i.herb then
        for _, z in ipairs(ns.Zones(i.herb)) do lines[#lines + 1] = { zone = z, herb = i.herb } end
    end
end

local function AddZoneHerbs(s)
    for _, e in ipairs(s.herbs) do AddHerb(e.info, e, s.map) end
end

local function AddAreas(n)
    for k, s in ipairs(ns.ZoneRanking(ns.db.zoneSort)) do
        if n and k > n then break end
        lines[#lines + 1] = { area = s }
        if openArea == s.map then AddZoneHerbs(s) end
    end
end

-- fills the list for the view on show. Returns the window's title, the card ({ title, sub, icon = item ID }), and
-- whether the list is zones (they have their own columns)
local function Build()
    wipe(lines)
    local view, sep = ns.db.view or "here", "  ·  "
    local ranking = ns.ZoneRanking(ns.db.zoneSort)
    -- what the first zone in the list is best at. By the hour it's only the best of the ones you've timed.
    local function Best(s)
        if ns.db.zoneSort ~= "hour" or not s.hour then return "Best zone for you", Coins(s.avg) .. " a node" end
        local timed = 0
        for _, z in ipairs(ranking) do if z.hour then timed = timed + 1 end end
        return timed == 1 and "The only zone timed so far" or ("Best of " .. timed .. " zones timed"), Coins(s.hour) .. " an hour"
    end
    local card
    if not ns.API() then card = { "No prices", "Install Auctionator: without prices there's nothing to rank" }
    elseif not ranking[1] then card = { "No prices yet", "Open the auction house and click Scan" } end
    if view == "here" then
        local map = ns.CurrentZone()
        local s = map and ns.ZONES[map] and ns.ZoneSummary(map)
        local title = map and ZoneName(map) or "Herb Scout"
        if s and #s.herbs > 0 then
            AddZoneHerbs(s)
            local e = s.best
            if e then
                card = { ItemName(e.info.herb.id), "Best here: " .. Coins(e.info.node) .. " a node" .. sep .. (s.guess
                    and "no nodes known here yet"
                    or (math.floor(e.share * 100 + 0.5) .. "% of the " .. s.nodes .. " nodes known here")), e.info.herb.id }
            end
            return title, card or { title, #s.herbs .. " herbs grow here, none with a price yet" }, false
        end
        AddAreas(10)
        if ranking[1] then
            local what, worth = Best(ranking[1])
            card = { "Nothing to pick here", what .. ": " .. ZoneName(ranking[1].map) .. ", " .. worth }
        end
        return title, card, true
    elseif view == "zones" then
        AddAreas()
        local s = ranking[1]
        if s then
            local what, worth = Best(s)
            card = { ZoneName(s.map), what .. ": " .. worth .. (s.best and (sep .. "best herb "
                .. ItemName(s.best.info.herb.id)) or ""), s.best and s.best.info.herb.id }
        end
        return "Where to farm", card, true
    end
    local best
    for _, i in ipairs(ns.List()) do
        AddHerb(i)
        if i.node and (not best or i.node > best.node) then best = i end
    end
    if #lines == 0 then lines[1] = { text = "No herbs to show. Learn Herbalism, or click \"Can pick\" to see them all." } end
    if best then
        local z = ns.Zones(best.herb)[1]
        card = { ItemName(best.herb.id), "Worth the most: " .. Coins(best.node) .. " a node"
            .. (z and (sep .. "grows in " .. ZoneName(z.map)) or ""), best.herb.id }
    end
    return "Every herb", card, false
end

local function DrawHerb(row, l, areas)
    local i, h, e = l.info, l.info.herb, l.entry
    local skill = ns.char.skill
    row.icon:SetTexture(ItemIcon(h.id))
    local dim = skill and not i.canPick
    local share
    local color = dim and GREY or PLAIN
    if e then   -- in a zone: green go for it, white worth it, grey skip
        color = Verdict(e)
        dim = color == GREY
        share = ns.ZoneSummary(l.map).guess and "?" or (math.floor(e.share * 100 + 0.5) .. "%")
        row.cols.skill:SetText(GREY .. share .. "|r")
    else
        row.cols.skill:SetText(skill and skill < h.skill and (RED .. h.skill .. "|r") or (GREY .. h.skill .. "|r"))
    end
    row.name:SetText(color .. ItemName(h.id) .. "|r" .. ExtraIcons(i))
    row.icon:SetAlpha(dim and 0.5 or 1)
    if areas then   -- under a zone, in the zone list's columns
        row.mid:SetText(GREY .. share .. " of nodes|r")
        row.avg:SetText(Coins(i.node))
        row.pace:SetText(""); row.hour:SetText("")
        return
    end
    row.cols.price:SetText((i.priceFrom == "ledger" and "~" or "") .. Coins(i.price))
    row.cols.trend:SetText(TrendText(i.trend))
    row.cols.node:SetText(Coins(i.node))
    if row.cols.sells then row.cols.sells:SetText(SellsText(i.ledger)) end
    row.cols.have:SetText(i.have and i.have > 0 and tostring(i.have) or (GREY .. "-|r"))
end

local function DrawArea(row, s)
    local here = s.map == ns.CurrentZone()
    row.area:SetText((here and GREEN or PLAIN) .. ZoneName(s.map) .. "|r" .. Levels(s.map))
    row.mid:SetText((s.guess and GREY or PLAIN) .. (s.best and ItemName(s.best.info.herb.id) or "") .. "|r")
    row.avg:SetText((s.guess and (GREY .. "?|r ") or "") .. Coins(s.avg))   -- ?: no node known here yet
    row.pace:SetText(s.perHour and string.format("%.0f", s.perHour) or (GREY .. "-|r"))
    row.hour:SetText(Coins(s.hour))
end

-- the tiles: what an average node is worth where you are, how the zone ranks, your Herbalism, what you carry
local function DrawTiles()
    local T, map, ranking = ui.tiles, ns.CurrentZone(), ns.ZoneRanking()
    local s = map and ns.ZONES[map] and ns.ZoneSummary(map)
    local rank
    for k, z in ipairs(ranking) do if z.map == map then rank = k; break end end
    Style.SetTile(T[1], s and s.avg and Coins(s.avg) or "-", "a node")
    Style.SetTile(T[2], rank and ("#" .. rank) or "-", "zone", rank and ("of " .. #ranking) or nil)
    local skill, max = ns.char.skill, ns.char.max
    Style.SetTile(T[3], skill or "-", "skill", skill and ("of " .. (max or 300)) or nil)
    local inv = ns.Inventory()
    Style.SetTile(T[4], inv.total > 0 and Coins(inv.total) or "-", "on you")
end

ns.RefreshWindow = function()
    if not ui or not ns.char then return end
    local view = ns.db.view or "here"
    local title, card, areas = Build()
    ui.title:SetText(title)
    DrawTiles()
    card = card or { "Herb Scout", "" }
    ui.cardTitle:SetText(card[1]); ui.cardSub:SetText(card[2])
    ui.cardIcon:SetShown(card[3] ~= nil)
    if card[3] then ui.cardIcon:SetTexture(ItemIcon(card[3])) end
    ui.filter:SetShown(view == "all")
    ui.filter.text:SetText(ns.db.onlyPickable and "Can pick" or "All herbs")
    for _, b in ipairs(tabs) do
        b.color = b.view == view and { 1, 1, 1 } or ACCENT
        b.text:SetTextColor(b.color[1], b.color[2], b.color[3])
    end
    heads.skill.text:SetText(view == "all" and "Skill" or "Nodes")
    heads.name.text:SetText(areas and "Zone" or "Herb")
    for _, c in ipairs(COLUMNS) do heads[c[1]]:SetShown(not areas) end
    for _, k in ipairs({ "mid", "avg", "pace", "hour" }) do heads[k]:SetShown(areas) end
    for _, b in pairs(heads) do
        local on = view == "all" and b.sortKey and b.sortKey == ns.db.sort or areas and b.areaSort and b.areaSort == ns.db.zoneSort
        local c = on and { 1, 1, 1 } or LABEL
        b.text:SetTextColor(c[1], c[2], c[3])
    end
    scroll = math.max(0, math.min(scroll, #lines - MAX_ROWS))

    local shown = 0
    for r = 1, MAX_ROWS do
        local row, l = rows[r], lines[r + scroll]
        row.line = l
        if not l then
            row:Hide()
        else
            shown = r
            row:Show()
            local isHerb, isArea = l.info ~= nil, l.area ~= nil
            row.icon:SetShown(isHerb)
            row.name:SetShown(isHerb)
            for _, t in pairs(row.cols) do t:SetShown(isHerb and not areas) end
            row.trendBtn:SetShown(isHerb and not areas)
            row.zone:SetShown(l.zone ~= nil or l.text ~= nil)
            row.where:SetShown(l.zone ~= nil)
            row.area:SetShown(isArea)
            row.mid:SetShown(isArea or (isHerb and areas))
            row.avg:SetShown(isArea or (isHerb and areas))
            row.pace:SetShown(isArea); row.hour:SetShown(isArea)
            row.sel:SetShown((isHerb and selected == l.info.herb) or (isArea and openArea == l.area.map))
            if l.text then
                row.zone:SetWidth(W - PAD * 2 - 30); row.zone:SetText(GREY .. l.text .. "|r")
            elseif l.zone then
                local z = l.zone
                row.zone:SetWidth(210)
                row.zone:SetText((z.here and GREEN or PLAIN) .. ZoneName(z.map) .. "|r" .. Levels(z.map))
                local bits = {}
                if z.here then bits[#bits + 1] = GREEN .. "you are here|r" end
                if z.picked > 0 then bits[#bits + 1] = "picked " .. z.picked end
                if z.known > 0 then bits[#bits + 1] = z.known .. " on the map" end
                if #bits == 0 then bits[1] = GREY .. "not found here yet|r" end
                row.where:SetText(table.concat(bits, GREY .. " · |r"))
            elseif isArea then
                DrawArea(row, l.area)
            else
                DrawHerb(row, l, areas)
            end
        end
    end
    local hint
    if areas then hint = "Click a zone for its herbs, a column to sort. Shift-click: map."
    elseif view == "here" then hint = "Green: go for it. Grey: skip. Shift-click: waypoints."
    else hint = selected and "Click a zone for its map, Shift-click for waypoints."
        or "Click a herb for where it grows, a column to sort." end
    ui.footer:SetText((#lines > MAX_ROWS and "Scroll for more. " or "") .. hint)
    ui:SetHeight(TOP + shown * ROW_H + 6 + 14 + PAD)
end

-- herbs' details arrived, or something they're counted from changed: redraw once, a moment later
local evFrame, pending = CreateFrame("Frame"), false
evFrame:SetScript("OnEvent", function()
    if pending or not (ui and ui:IsShown()) then return end
    pending = true
    C_Timer.After(0.3, function() pending = false; ns.Refresh() end)
end)
for _, ev in ipairs({ "GET_ITEM_INFO_RECEIVED", "BAG_UPDATE_DELAYED", "ZONE_CHANGED_NEW_AREA" }) do
    pcall(evFrame.RegisterEvent, evFrame, ev)
end

ns.Refresh = function()
    ns.Invalidate()
    ns.RefreshWindow()
end
ns.ApplyLook = function() if ui then Style.ApplyLook(ui) end end
ns.ToggleWindow = function(show)
    if not ui then return end
    if show == nil then show = not ui:IsShown() end
    ns.db.hidden = not show
    ui:SetShown(show)
    if show then ns.Refresh() end
end
-- open the All view with a herb's zones listed
ns.SelectHerb = function(h) ns.db.view = "all"; selected = h; scroll = 0; ns.ToggleWindow(true) end
ns.SetView = SetView
ns.OpenMap, ns.Waypoints, ns.TrendText, ns.Coins, ns.Verdict = OpenMap, Waypoints, TrendText, Coins, Verdict
