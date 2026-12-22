-- Herb Scout: the price graph, what the Trend column stands for. Click a herb's trend to open it.
--   Day    the days the trend is worked out from, as Auctionator keeps them
--   Hour   the last 24 hours, as noted while Auctionator scans (it keeps no hours itself)
-- A bar is the cheapest listing seen in that time: solid up to the lowest it was, pale up to the highest. The white
-- line is the usual price, which the trend compares the price now with.

local _, ns = ...
local ItemIcon, ItemName, Money = ns.ItemIcon, ns.ItemName, ns.Money
local Style, ACCENT, LABEL, FAINT, PAD = ns.Style, ns.ACCENT, ns.LABEL, ns.FAINT, ns.PAD
local Text, Coins = Style.Text, ns.Coins

local W = 440
local TABS_Y = 72
local PLOT_L, PLOT_T, PLOT_H = 52, 96, 120   -- plot area: left edge, top, height
local PLOT_W = W - PLOT_L - PAD
local MAX_BARS, GAP = 24, 3
local GREY = "|cff8a8f99"

local ui, bars, labels, tabs, grid = nil, {}, {}, {}, {}
local herb   -- the herb on show

local function Line(k, v) GameTooltip:AddDoubleLine(k, v, 0.8, 0.8, 0.8, 1, 1, 1) end
local function Note(s) GameTooltip:AddLine(s, 0.6, 0.6, 0.6, true) end

-- "4.5g", "35s", "80c": short enough for the axis
local function Compact(c)
    c = math.floor(c or 0)
    if c >= 100000 then return string.format("%dg", math.floor(c / 10000 + 0.5)) end
    if c >= 10000 then return (string.format("%.1fg", c / 10000):gsub("%.0g$", "g")) end
    if c >= 100 then return string.format("%ds", math.floor(c / 100 + 0.5)) end
    return c .. "c"
end

local function View() return ns.db.priceView == "hour" and "hour" or "day" end

-- what a herb's trend compares, in words
local function TrendWords(i)
    local h = i.history
    if not (h and h.usual) then return "No trend yet: Auctionator has seen it on fewer than two days." end
    if not i.trend then
        return "No trend yet: it takes three days with a price before the latest one, and there "
            .. (h.older == 1 and "is one." or ("are " .. h.older .. "."))
    end
    return string.format("The cheapest one now against the usual price: the middle one of the %d earlier days' cheapest "
        .. "listings, from the last %d days.", h.older, ns.TREND_DAYS)
end

-- the tooltip of a herb's trend, on the list and on the graph
local function TrendTooltip(owner, i, hint)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Auction house price trend: " .. ItemName(i.herb.id), ACCENT[1], ACCENT[2], ACCENT[3])
    if i.price and i.priceFrom == "ah" then Line("Price now", Money(i.price)) end
    if i.history and i.history.usual then Line("Usual price", Money(i.history.usual)) end
    if i.trend then Line("Now against the usual", ns.TrendText(i.trend)) end
    Note(TrendWords(i))
    if hint then GameTooltip:AddLine(" "); GameTooltip:AddLine("Click: the price by day or hour", 0.5, 0.5, 0.5) end
    GameTooltip:Show()
end

local TIPS = {
    function(self) if herb then TrendTooltip(self, ns.Info(herb)) end end,
    function(self) if herb then TrendTooltip(self, ns.Info(herb)) end end,
    function(self) if herb then TrendTooltip(self, ns.Info(herb)) end end,
    function(self)
        local i = herb and ns.Info(herb)
        if not i then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("On the auction house", ACCENT[1], ACCENT[2], ACCENT[3])
        if i.history and i.history.available then Line("Up, the latest day it was seen", tostring(i.history.available)) end
        if i.age then Line("Last seen", i.age == 0 and "today" or (i.age == 1 and "yesterday" or (i.age .. " days ago"))) end
        GameTooltip:Show()
    end,
}

local function BarTooltip(self)
    local p = self.point
    if not p then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(p.tip, 1, 1, 1)
    if not p.low then
        Note("No price seen.")
    else
        if p.high > p.low then
            Line("Cheapest listing, lowest", Money(p.low)); Line("Cheapest listing, highest", Money(p.high))
        else
            Line("Cheapest listing", Money(p.low))
        end
        if p.available then Line("Up", tostring(p.available)) end
        if self.prev then Line("Against " .. self.prev.tip, ns.TrendText(p.low / self.prev.low - 1)) end
        if self.usual then Line("Against the usual price", ns.TrendText(p.low / self.usual - 1)) end
    end
    GameTooltip:Show()
end

local function Build()
    ui = Style.Window({ name = "HerbScoutPrices", width = W, icon = ns.ICON, posKey = "pricePoint",
        place = function(f) f:SetPoint("CENTER", 0, -160) end, onClose = function() end })
    ns.priceUI = ui
    table.insert(UISpecialFrames, "HerbScoutPrices")   -- Escape closes it
    Style.Tiles(ui, W, TIPS)

    for i, v in ipairs({ { "day", "Day", "The cheapest listing each day, from Auctionator. The trend is worked out from these." },
                         { "hour", "Hour", "The cheapest listing in each of the last 24 hours. Auctionator keeps only days, so "
                             .. "Herb Scout notes the hours as you scan." } }) do
        local b = Style.TextButton(ui, v[2], 36, "LEFT", v[3], function() ns.db.priceView = v[1]; ns.RefreshPrices() end)
        b:SetPoint("TOPLEFT", PAD + (i - 1) * 42, -TABS_Y)
        b.view = v[1]
        tabs[i] = b
    end
    ui.legend = Text(ui, "GameFontNormalSmall", "RIGHT"); ui.legend:SetPoint("TOPRIGHT", -PAD, -TABS_Y)
    ui.legend:SetTextColor(LABEL[1], LABEL[2], LABEL[3])

    -- top, middle and base lines, with their prices on the left
    for i = 1, 3 do
        local g = ui:CreateTexture(nil, "BORDER")
        g:SetSize(PLOT_W, 1); g:SetPoint("TOPLEFT", PLOT_L, -(PLOT_T + PLOT_H * (i - 1) / 2))
        g:SetColorTexture(1, 1, 1, i == 3 and 0.25 or 0.08)
        local t = Text(ui, nil, "RIGHT"); t:SetWidth(PLOT_L - 8); t:SetPoint("RIGHT", g, "LEFT", -4, 0)
        t:SetTextColor(LABEL[1], LABEL[2], LABEL[3])
        grid[i] = t
    end
    for i = 1, MAX_BARS do
        local b = CreateFrame("Button", nil, ui)
        local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.07)
        b.solid = b:CreateTexture(nil, "ARTWORK"); b.solid:SetPoint("BOTTOMLEFT"); b.solid:SetPoint("BOTTOMRIGHT")
        b.pale = b:CreateTexture(nil, "ARTWORK")
        b.pale:SetPoint("BOTTOMLEFT", b.solid, "TOPLEFT"); b.pale:SetPoint("BOTTOMRIGHT", b.solid, "TOPRIGHT")
        b:SetScript("OnEnter", BarTooltip)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        bars[i] = b
        labels[i] = Text(ui, nil, "CENTER"); labels[i]:SetTextColor(LABEL[1], LABEL[2], LABEL[3])
    end
    -- the usual price, over the bars (which are frames of their own)
    ui.usual = CreateFrame("Frame", nil, ui)
    ui.usual:SetSize(PLOT_W, 1)
    if ui.usual.SetFrameLevel then ui.usual:SetFrameLevel((tonumber(ui:GetFrameLevel()) or 1) + 10) end
    local u = ui.usual:CreateTexture(nil, "OVERLAY"); u:SetAllPoints(); u:SetColorTexture(1, 1, 1, 0.75)

    ui.empty = Text(ui, "GameFontDisable", "CENTER"); ui.empty:SetWidth(PLOT_W - 40)
    ui.empty:SetPoint("CENTER", ui, "TOPLEFT", PLOT_L + PLOT_W / 2, -(PLOT_T + PLOT_H / 2))
    ui.note = Text(ui, "GameFontNormalSmall"); ui.note:SetPoint("TOPLEFT", PAD, -(PLOT_T + PLOT_H + 24))
    ui.note:SetWidth(W - PAD * 2); ui.note:SetTextColor(FAINT[1], FAINT[2], FAINT[3])
    ui:SetHeight(PLOT_T + PLOT_H + 24 + 38 + PAD)

    local since = 0
    ui:SetScript("OnUpdate", function(_, elapsed)   -- a new scan, or the hour rolling over
        since = since + elapsed
        if since >= 5 then since = 0; ns.Invalidate(); ns.RefreshPrices() end
    end)
    ui:Hide()
end

ns.RefreshPrices = function()
    if not (ui and herb and ui:IsShown()) then return end
    local i, view = ns.Info(herb), View()
    local usual = i.history and i.history.usual
    ui.icon:SetTexture(ItemIcon(herb.id))
    ui.title:SetText(ItemName(herb.id))
    Style.SetTile(ui.tiles[1], i.priceFrom == "ah" and Coins(i.price) or "-", "now")
    Style.SetTile(ui.tiles[2], usual and Coins(usual) or "-", "usual")
    Style.SetTile(ui.tiles[3], ns.TrendText(i.trend), "trend")
    Style.SetTile(ui.tiles[4], i.history and i.history.available or "-", "up")
    for _, b in ipairs(tabs) do
        b.color = b.view == view and { 1, 1, 1 } or ACCENT
        b.text:SetTextColor(b.color[1], b.color[2], b.color[3])
    end

    local points = view == "hour" and ns.PriceHours(herb.id) or ns.PriceDays(herb.id)
    local n, top, seen, last = #points, usual or 0, 0, nil
    for k, p in ipairs(points) do
        if p.low then seen, last, top = seen + 1, k, math.max(top, p.high) end
    end
    top = top * 1.1   -- some air above the tallest
    local some = seen > 0
    grid[1]:SetText(some and Compact(top) or ""); grid[2]:SetText(some and Compact(top / 2) or ""); grid[3]:SetText(some and "0" or "")
    ui.usual:SetShown(some and usual ~= nil)
    ui.legend:SetText(some and usual and ("White line: the usual price, " .. Coins(usual)) or "")
    if some and usual then
        ui.usual:ClearAllPoints()
        ui.usual:SetPoint("TOPLEFT", PLOT_L, -(PLOT_T + PLOT_H * (1 - usual / top)))
    end

    local w = n > 0 and (PLOT_W - GAP * (n - 1)) / n or 0
    local every, prev = view == "hour" and 3 or 2, nil
    for k = 1, MAX_BARS do
        local b, l, p = bars[k], labels[k], points[k]
        b.point, b.prev, b.usual = p or false, prev or false, usual or false
        b:SetShown(p ~= nil)
        l:SetShown(p ~= nil and (n - k) % every == 0)
        if p then
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", PLOT_L + (k - 1) * (w + GAP), -PLOT_T); b:SetSize(w, PLOT_H)
            local col = p.low and ACCENT or { 1, 1, 1 }
            b.solid:SetHeight(p.low and math.max(1, PLOT_H * p.low / top) or 1)
            b.solid:SetColorTexture(col[1], col[2], col[3], not p.low and 0.12 or (k == last and 1 or 0.6))
            local extra = p.low and PLOT_H * (p.high - p.low) / top or 0
            b.pale:SetShown(extra > 0)
            if extra > 0 then b.pale:SetHeight(extra); b.pale:SetColorTexture(col[1], col[2], col[3], 0.25) end
            l:ClearAllPoints(); l:SetPoint("TOP", b, "BOTTOM", 0, -3); l:SetWidth(w * every + GAP)
            l:SetText(p.label)
            if p.low then prev = p end
        end
    end

    if view == "hour" then
        ui.empty:SetText(some and "" or "No prices noted in the last 24 hours. Scan at the auction house to add one.")
        ui.note:SetText("A bar for each hour you scanned. Auctionator keeps only days, so Herb Scout notes the hours itself, "
            .. "from version 0.6.0 on.")
    else
        ui.empty:SetText(some and "" or "Auctionator hasn't seen this herb yet. Scan at the auction house.")
        ui.note:SetText(TrendWords(i) .. GREY .. " Pale: the cheapest was higher at another scan that day.|r")
    end
end

-- opens the graph on a herb; on the herb it already shows, closes it
ns.TogglePrices = function(h)
    if not ui then Build() end
    if ui:IsShown() and herb == h then ui:Hide(); return end
    herb = h
    ui:Show()
    ns.RefreshPrices()
end
ns.TrendTooltip = TrendTooltip

-- the size and background sliders change the graph too
local applyWindow = ns.ApplyLook
ns.ApplyLook = function()
    applyWindow()
    if ui then Style.ApplyLook(ui) end
end
