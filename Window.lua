-- Herb Scout: the window. Three views:
--   Here   the herbs you can pick in the zone you're in, best node first: what to go for and what to skip
--   All    every herb (or every one you can pick) with its price, trend and what a node is worth
--   Zones  every zone by what an average node there is worth to you: where to go
-- Click a herb for the zones it grows in; click a zone (in Zones) for its herbs.

local _, ns = ...
local ItemIcon, ItemName, Money, print_, ZoneName = ns.ItemIcon, ns.ItemName, ns.Money, ns.print_, ns.ZoneName

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ACCENT = { 1.0, 0.72, 0.25 }
local W, PAD, ROW_H, MAX_ROWS, TOP = 540, 12, 18, 18, 66
local MAX_WAYPOINTS = 30
local GO, SKIP = 0.6, 0.25   -- a node worth this share of the best one here or more: go for it; less than SKIP: skip it
local GREY, GREEN, AMBER, RED = "|cff8a8f99", "|cff66e07a", "|cffffc040", "|cffe06060"

local function Text(parent, font)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetJustifyH("LEFT")
    return t
end

-- the columns, right-aligned from the row's right edge: key, header, width, offset, sort key.
-- The first one is the skill in All, and the share of the zone's nodes in Here and in a zone's herbs.
local COLUMNS = {
    { "skill", "Skill", 34, -320, "skill" },
    { "price", "Price", 86, -230, "price" },
    { "trend", "Trend", 44, -182, "trend" },
    { "node", "Per node", 96, -82, "node" },
    { "sells", "Sells", 40, -38 },
    { "have", "Have", 34, 0 },
}

-- money short enough for a column: gold and silver, or silver and copper
local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
local function Coins(c)
    if not c then return GREY .. "-|r" end
    c = math.floor(c + 0.5)
    local g, s, cc = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    if g > 0 then return string.format("%d%s %02d%s", g, GOLD, s, SILVER) end
    if s > 0 then return string.format("%d%s %02d%s", s, SILVER, cc, COPPER) end
    return cc .. COPPER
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
    return lv and (GREY .. "  " .. lv[2] .. "-" .. lv[3] .. "|r") or ""
end

---------------------------------------------------------------------------
-- Map and waypoints
---------------------------------------------------------------------------
local function OpenMap(map)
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
        GameTooltip:AddLine("Its nodes also give", ACCENT[1], ACCENT[2], ACCENT[3])
        for _, x in ipairs(i.extras) do
            Line(QualityName(x.id, x.quality), Often(x.rate) .. (x.price and ("  " .. GREY .. "worth|r " .. Money(x.value)) or ""))
        end
        if i.learnedExtras then
            Note(string.format("Secondaries you've had count over at least %d nodes, so one lucky drop doesn't count "
                .. "as one in every node.", ns.RARE_OVER))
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
    if map then GameTooltip:AddLine("Shift-click: waypoints to its nodes in " .. ZoneName(map), 0.5, 0.5, 0.5) end
    GameTooltip:Show()
end

-- one of a herb's zones
local function ZoneTooltip(row, z, h)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ZoneName(z.map), 1, 1, 1)
    local lv = ns.ZONES[z.map]
    if lv then Line("Zone level", lv[2] .. "-" .. lv[3]) end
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
local function AreaTooltip(row, s)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ZoneName(s.map), 1, 1, 1)
    local lv = ns.ZONES[s.map]
    if lv then Line("Zone level", lv[2] .. "-" .. lv[3]) end
    Line("An average node here", Money(s.avg))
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
    GameTooltip:AddLine("Click: its herbs. Shift-click: open the map", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

-- the herbs in your bags and bank, each with what it's worth
BagsTooltip = function(owner)
    local inv = ns.Inventory()
    GameTooltip:SetOwner(owner, "ANCHOR_TOPRIGHT")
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

local function ApplyLook()
    local a = ns.db.alpha or 0.85
    ui:SetBackdropColor(0.06, 0.07, 0.09, a)
    ui:SetBackdropBorderColor(0, 0, 0, math.min(1, a + 0.2))
    ui:SetScale(ns.db.scale or 1)
end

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

ns.BuildWindow = function()
    if ui then return end
    ui = CreateFrame("Frame", "HerbScoutFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    ns.ui = ui
    ui:SetSize(W, 120)
    local p = ns.db.point
    if p then ui:SetPoint(p[1], UIParent, p[3], p[4], p[5]) else ui:SetPoint("CENTER", 0, 80) end
    ui:SetFrameStrata("MEDIUM")
    ui:SetMovable(true); ui:EnableMouse(true); ui:SetClampedToScreen(true)
    ui:RegisterForDrag("LeftButton")
    ui:SetScript("OnDragStart", function(self) if not ns.db.locked then self:StartMoving() end end)
    ui:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local a, _, b, x, y = self:GetPoint()
        ns.db.point = { a, nil, b, x, y }
    end)
    ui:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    ApplyLook()
    table.insert(UISpecialFrames, "HerbScoutFrame")   -- Escape closes it
    ui:SetScript("OnHide", function() GameTooltip:Hide() end)

    local line = ui:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT"); line:SetHeight(2)
    local title = Text(ui, "GameFontNormal")
    title:SetPoint("TOPLEFT", PAD, -10); title:SetText("Herb Scout")
    title:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    local x = CreateFrame("Button", nil, ui, "UIPanelCloseButton")
    x:SetPoint("TOPRIGHT", 2, 2); x:SetSize(26, 26)
    x:SetScript("OnClick", function() ns.db.hidden = true; ui:Hide() end)
    local gear = CreateFrame("Button", nil, ui)
    gear:SetSize(14, 14); gear:SetPoint("RIGHT", x, "LEFT", -2, 0)
    gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    gear:SetScript("OnClick", function() pcall(ns.OpenConfig) end)

    local function TextButton(label, tip, onClick)
        local b = CreateFrame("Button", nil, ui)
        b:SetSize(60, 14)
        b.text = Text(b, "GameFontNormalSmall"); b.text:SetAllPoints(); b.text:SetText(label)
        b:SetScript("OnClick", onClick)
        b:SetScript("OnEnter", function(self)
            self.text:SetTextColor(1, 1, 1)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(type(tip) == "function" and tip() or tip, 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide(); ns.RefreshWindow() end)
        return b
    end
    local scan = TextButton("Scan", "Search the auction house for every herb with Auctionator, so the prices are fresh. "
        .. "The auction house must be open.", function() ns.ScanNow() end)
    scan:SetPoint("RIGHT", gear, "LEFT", -10, 0); scan.text:SetJustifyH("RIGHT")
    ui.filter = TextButton("", function()
        return ns.db.onlyPickable and "Showing the herbs your Herbalism can pick. Click to show every herb."
            or "Showing every herb. Click to show only the ones your Herbalism can pick."
    end, function() ns.db.onlyPickable = not ns.db.onlyPickable; ns.Refresh() end)
    ui.filter:SetPoint("RIGHT", scan, "LEFT", -10, 0); ui.filter.text:SetJustifyH("RIGHT")

    -- the views, after the title
    local prev = title
    for _, v in ipairs({ { "here", "Here", "The herbs in the zone you're in: what to go for and what to skip." },
                         { "all", "All", "Every herb, with its price, trend and what a node is worth." },
                         { "zones", "Zones", "Every zone by what an average node there is worth to you: where to farm." } }) do
        local b = TextButton(v[2], v[3], function() SetView(v[1]) end)
        b:SetWidth(44); b:SetPoint("LEFT", prev, "RIGHT", prev == title and 18 or 4, 0)
        b.view = v[1]
        tabs[#tabs + 1] = b
        prev = b
    end

    ui.status = Text(ui); ui.status:SetPoint("TOPLEFT", PAD, -30); ui.status:SetWidth(W - PAD * 2)
    ui.status:SetTextColor(0.6, 0.62, 0.68)

    -- column headers: click one to sort by it (All view)
    local headRow = CreateFrame("Frame", nil, ui)
    headRow:SetSize(W - PAD * 2, 14); headRow:SetPoint("TOPLEFT", PAD, -48)
    local function Head(key, label, sortKey, anchorFn)
        local b = CreateFrame("Button", nil, headRow)
        b.text = Text(b, "GameFontNormalSmall"); b.text:SetAllPoints(); b.text:SetText(label)
        anchorFn(b)
        b.sortKey, b.key = sortKey, key
        if sortKey then
            b:SetScript("OnClick", function()
                if ns.db.view ~= "all" then return end
                ns.db.sort = sortKey; scroll = 0; ns.RefreshWindow()
            end)
            b:SetScript("OnEnter", function(self) if ns.db.view == "all" then self.text:SetTextColor(1, 1, 1) end end)
            b:SetScript("OnLeave", function() ns.RefreshWindow() end)
        end
        heads[key] = b
        return b
    end
    Head("name", "Herb", "name", function(b) b:SetSize(150, 14); b:SetPoint("LEFT", 18, 0) end)
    for _, c in ipairs(COLUMNS) do
        local h = Head(c[1], c[2], c[5], function(b) b:SetSize(c[3], 14); b:SetPoint("RIGHT", c[4], 0) end)
        h.text:SetJustifyH("RIGHT")
    end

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
        -- a herb's zone: name and levels on the left, what's known there on the right
        row.zone = Text(row); row.zone:SetPoint("LEFT", 30, 0); row.zone:SetWidth(240)
        row.where = Text(row); row.where:SetPoint("RIGHT", 0, 0); row.where:SetWidth(240); row.where:SetJustifyH("RIGHT")
        -- a zone in the Zones view: name, its best herb and nodes, what an average node is worth
        row.area = Text(row); row.area:SetPoint("LEFT", 4, 0); row.area:SetWidth(190)
        row.mid = Text(row); row.mid:SetPoint("LEFT", 196, 0); row.mid:SetWidth(232)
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
    ui.footer = Text(ui); ui.footer:SetPoint("BOTTOMLEFT", PAD, 8); ui.footer:SetTextColor(0.5, 0.52, 0.58)
    ui.footer:SetWidth(W - PAD * 2 - 150)
    if ui.footer.SetWordWrap then ui.footer:SetWordWrap(false) end

    -- what the herbs in your bags and bank are worth; hover for each one
    ui.bags = CreateFrame("Button", nil, ui)
    ui.bags:SetSize(150, 14); ui.bags:SetPoint("BOTTOMRIGHT", -PAD, 7)
    ui.bags.text = Text(ui.bags); ui.bags.text:SetAllPoints(); ui.bags.text:SetJustifyH("RIGHT")
    ui.bags:SetScript("OnEnter", function(self) BagsTooltip(self) end)
    ui.bags:SetScript("OnLeave", function() GameTooltip:Hide() end)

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
    for k, s in ipairs(ns.ZoneRanking()) do
        if n and k > n then break end
        lines[#lines + 1] = { area = s }
        if openArea == s.map then AddZoneHerbs(s) end
    end
end

local function SkillText()
    local skill, max = ns.char and ns.char.skill, ns.char and ns.char.max
    return skill and string.format("Herbalism %d/%d", skill, max or 300) or (RED .. "No Herbalism|r")
end

local function Build()
    wipe(lines)
    local view, sep = ns.db.view or "here", GREY .. "  ·  |r"
    if not ns.API() then
        lines[1] = { text = RED .. "Auctionator isn't installed: no prices, so nothing to rank.|r" }
    end
    if view == "here" then
        local map = ns.CurrentZone()
        local s = map and ns.ZONES[map] and ns.ZoneSummary(map)
        if s and #s.herbs > 0 then
            local status = GREEN .. ZoneName(map) .. "|r"
            if s.avg then status = status .. sep .. "average node " .. Coins(s.avg) end
            if s.best then status = status .. sep .. "best: " .. ItemName(s.best.info.herb.id) end
            if s.guess then status = status .. sep .. AMBER .. "no nodes known here yet|r" end
            AddZoneHerbs(s)
            return status
        end
        lines[#lines + 1] = { text = "Nothing you can pick grows in " .. (map and ZoneName(map) or "this zone")
            .. ". The best zones for you:" }
        AddAreas(10)
        return SkillText()
    elseif view == "zones" then
        AddAreas()
        return SkillText() .. sep .. "zones by what an average node is worth to you"
    end
    local list = ns.List()
    for _, i in ipairs(list) do AddHerb(i) end
    if #list == 0 then lines[#lines + 1] = { text = "No herbs to show. Learn Herbalism, or click \"Can pick\" to see them all." } end
    local parts = { SkillText() }
    if ns.LedgerReady() then parts[#parts + 1] = "Auction Ledger" end
    if ns.GMReady() then parts[#parts + 1] = "GatherMate2" end
    return table.concat(parts, sep)
end

local function DrawHerb(row, l)
    local i, h, e = l.info, l.info.herb, l.entry
    local skill = ns.char.skill
    row.icon:SetTexture(ItemIcon(h.id))
    local name = ItemName(h.id)
    local dim = skill and not i.canPick
    if e then
        local color = Verdict(e)
        dim = color == GREY
        row.name:SetText(color .. name .. "|r" .. ExtraIcons(i))
        local s = ns.ZoneSummary(l.map)
        row.cols.skill:SetText(s.guess and (GREY .. "?|r") or (GREY .. math.floor(e.share * 100 + 0.5) .. "%|r"))
    else
        row.name:SetText((dim and (GREY .. name .. "|r") or name) .. ExtraIcons(i))
        row.cols.skill:SetText(skill and skill < h.skill and (RED .. h.skill .. "|r") or (GREY .. h.skill .. "|r"))
    end
    row.icon:SetAlpha(dim and 0.5 or 1)
    row.cols.price:SetText(i.price and ((i.priceFrom == "ledger" and "~" or "") .. Coins(i.price)) or (GREY .. "-|r"))
    row.cols.trend:SetText(TrendText(i.trend))
    row.cols.node:SetText(dim and (GREY .. Coins(i.node) .. "|r") or Coins(i.node))
    row.cols.sells:SetText(SellsText(i.ledger))
    row.cols.have:SetText(i.have and i.have > 0 and tostring(i.have) or (GREY .. "-|r"))
end

local function DrawArea(row, s)
    local here = s.map == ns.CurrentZone()
    row.area:SetText((here and GREEN or "") .. ZoneName(s.map) .. (here and "|r" or "") .. Levels(s.map))
    local mid = s.best and ("best " .. ItemName(s.best.info.herb.id)) or ""
    mid = mid .. GREY .. (s.guess and "  ·  no nodes known" or ("  ·  " .. s.nodes .. " nodes known")) .. "|r"
    row.mid:SetText(mid)
    row.cols.node:SetText(Coins(s.avg))
end

ns.RefreshWindow = function()
    if not ui or not ns.char then return end
    local view = ns.db.view or "here"
    ui.status:SetText(Build())
    ui.filter:SetShown(view == "all")
    ui.filter.text:SetText(ns.db.onlyPickable and "Can pick" or "All herbs")
    for _, b in ipairs(tabs) do
        if b.view == view then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3]) end
    end
    heads.skill.text:SetText(view == "all" and "Skill" or "Nodes")
    heads.node.text:SetText(view == "zones" and "Avg node" or "Per node")
    heads.name.text:SetText(view == "zones" and "Zone" or "Herb")
    for _, key in ipairs({ "skill", "price", "trend", "sells", "have" }) do heads[key]:SetShown(view ~= "zones") end
    for _, b in pairs(heads) do
        if view == "all" and b.sortKey == ns.db.sort then b.text:SetTextColor(1, 1, 1)
        else b.text:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3]) end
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
            local isHerb = l.info ~= nil
            row.icon:SetShown(isHerb)
            row.name:SetShown(isHerb)
            for k, t in pairs(row.cols) do t:SetShown(isHerb or (l.area ~= nil and k == "node")) end
            row.zone:SetShown(l.zone ~= nil or l.text ~= nil)
            row.where:SetShown(l.zone ~= nil)
            row.area:SetShown(l.area ~= nil)
            row.mid:SetShown(l.area ~= nil)
            row.sel:SetShown((isHerb and selected == l.info.herb) or (l.area ~= nil and openArea == l.area.map))
            if l.text then
                row.zone:SetWidth(W - PAD * 2 - 30); row.zone:SetText(GREY .. l.text .. "|r")
            elseif l.zone then
                local z = l.zone
                row.zone:SetWidth(240)
                row.zone:SetText((z.here and GREEN or "") .. ZoneName(z.map) .. (z.here and "|r" or "") .. Levels(z.map))
                local bits = {}
                if z.here then bits[#bits + 1] = GREEN .. "you are here|r" end
                if z.picked > 0 then bits[#bits + 1] = "picked " .. z.picked end
                if z.known > 0 then bits[#bits + 1] = z.known .. " on the map" end
                if #bits == 0 then bits[1] = GREY .. "not found here yet|r" end
                row.where:SetText(table.concat(bits, GREY .. " · |r"))
            elseif l.area then
                DrawArea(row, l.area)
            else
                DrawHerb(row, l)
            end
        end
    end
    local hint
    if view == "here" then hint = "Green: go for it. Grey: skip. Shift-click: waypoints."
    elseif view == "zones" then hint = "Click a zone for its herbs, Shift-click for its map."
    else hint = selected and "Click a zone for its map, Shift-click for waypoints."
        or "Click a herb for where it grows, a column to sort." end
    ui.footer:SetText((#lines > MAX_ROWS and "Scroll for more. " or "") .. hint)
    local inv = ns.Inventory()
    ui.bags.text:SetText(inv.total > 0 and (GREY .. "On you|r " .. Coins(inv.total)) or "")
    ui:SetHeight(TOP + shown * ROW_H + 26)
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
ns.ApplyLook = function() if ui then ApplyLook() end end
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
