-- Herb Scout: the farming session panel. What this run has given you, and what it's worth:
--   herbs gathered, nodes picked, gold per hour, the run's value, your Herbalism gained, the latest find, every
--   item with its count and value, and the runs before this one.
--
-- A session starts with the first node you pick. Time counts while you gather: a gap of up to IDLE seconds between
-- two nodes counts in full (riding to the next one is farming); a longer one (you stopped, went to town) counts as
-- just FIRST_NODE seconds, so gold per hour isn't dragged down by a break. After BREAK seconds without a node, the
-- next node starts a new session; "New session" starts one at once. Finished sessions go to the history.

local _, ns = ...
local ItemIcon, ItemName, Money = ns.ItemIcon, ns.ItemName, ns.Money

local IDLE = 300          -- seconds between two nodes that still count as farming
local FIRST_NODE = 30     -- seconds counted for the first node after a break
local BREAK = 1800        -- seconds without a node before the next one starts a new session
local KEEP = 30           -- sessions kept in the history
local MIN_RATE_TIME = 120 -- seconds of farming before gold per hour is shown

local Style, ACCENT, LABEL, FAINT, PAD = ns.Style, ns.ACCENT, ns.LABEL, ns.FAINT, ns.PAD
local Text = Style.Text
local W, ROW_H, MAX_ROWS = 372, 18, 10
local HEAD_Y = ns.CARD_BOTTOM + 8
local GREY = "|cff8a8f99"

---------------------------------------------------------------------------
-- Sessions: HerbScoutDB.session = { start, last, active, nodes, items = { [id] = n }, zones = { [map] = nodes },
--   latest = { id, qty, at }, skillStart }; HerbScoutDB.history = { newest first: { start, finish, active, nodes,
--   items, zones, value, skillStart, skillEnd } }
---------------------------------------------------------------------------
local function Clock(sec)
    sec = math.max(0, math.floor(sec or 0))
    local h, m, s = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
    return string.format("%d:%02d", m, s)
end

-- seconds of farming so far, counting the time since the last node while you're still at it
local function Active(s, now)
    if not s then return 0 end
    now = now or time()
    local since = now - (s.last or now)
    return (s.active or 0) + ((since > 0 and since <= IDLE) and since or 0)
end

-- the session's items at today's prices: total, and { { id, count, price, value } } most valuable first
local function Valued(items)
    local list, total = {}, 0
    for id, n in pairs(items or {}) do
        local p = ns.UnitPrice(id)
        local v = p and n * p or 0
        list[#list + 1] = { id = id, count = n, price = p, value = v }
        total = total + v
    end
    table.sort(list, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.count > b.count
    end)
    return total, list
end

local function Gathered(items)
    local n = 0
    for _, c in pairs(items or {}) do n = n + c end
    return n
end

local function PerHour(value, active)
    if not value or active < MIN_RATE_TIME then return nil end
    return value * 3600 / active
end

-- the session into the history (when it gathered anything), and none running
local function EndSession()
    local s = ns.db.session
    ns.db.session = nil
    if not (s and (s.nodes or 0) > 0) then return end
    local value = Valued(s.items)
    table.insert(ns.db.history, 1, {
        start = s.start, finish = s.last, active = s.active, nodes = s.nodes, items = s.items, zones = s.zones,
        value = value, skillStart = s.skillStart, skillEnd = ns.char and ns.char.skill,
    })
    while #ns.db.history > KEEP do table.remove(ns.db.history) end
end

---------------------------------------------------------------------------
-- Pace: how fast you find nodes in each zone. HerbScoutDB.pace = { [map] = { active = seconds, nodes } }
-- Unlike a session's clock, a gap over IDLE counts as IDLE, not as next to nothing: where nodes are far apart, a long
-- ride to the next one is what the zone costs you. The way in from another zone isn't counted.
---------------------------------------------------------------------------
local function PaceAdd(map, active, nodes)
    if not (map and ns.ZONES[map]) then return end
    ns.db.pace = ns.db.pace or {}
    local p = ns.db.pace[map]
    if not p then p = { active = 0, nodes = 0 }; ns.db.pace[map] = p end
    p.active, p.nodes = p.active + active, p.nodes + nodes
end

-- once, at login: start from the sessions already kept. Only those spent in one zone, and with at most one gap over
-- IDLE in them, as the rest don't say how long each zone took. Each such gap left at least IDLE - FIRST_NODE out of the
-- session's clock, so less than twice that missing means there was just one, and here it counts as IDLE.
local function SeedPace()
    if ns.db.pace then return end
    ns.db.pace = {}
    local function Add(s, last)
        local map = next(s.zones or {})
        if not map or next(s.zones, map) or not (s.start and last and s.active) then return end
        local missing, gap = last - s.start + FIRST_NODE - s.active, IDLE - FIRST_NODE
        if s.zones[map] ~= s.nodes or missing >= 2 * gap then return end
        if map == ns.KALIMDOR or map == ns.HYJAL then map = ns.HyjalMap() end   -- as FindZones does for the picks
        PaceAdd(map, s.active + (missing > 0 and gap or 0), s.nodes)
    end
    for _, h in ipairs(ns.db.history or {}) do Add(h, h.finish) end
    if ns.db.session then Add(ns.db.session, ns.db.session.last) end
    ns.Invalidate()
end

local function NewSession()
    EndSession()
    if ns.RefreshSession then ns.RefreshSession() end
end

-- a node was picked: count it in the session, starting one if none is running or the last node was long ago
local function SessionAdd(node, items, zone)
    if not ns.db then return end
    local now = time()
    local s = ns.db.session
    if s and s.last and now - s.last > BREAK then EndSession(); s = nil end
    if not s then
        s = { start = now, active = 0, nodes = 0, items = {}, zones = {}, skillStart = ns.char and ns.char.skill }
        ns.db.session = s
    elseif s.last then
        local gap = now - s.last
        s.active = s.active + (gap <= IDLE and gap or FIRST_NODE)
    end
    if s.nodes == 0 then s.active = s.active + FIRST_NODE end
    PaceAdd(zone, s.last and s.lastZone == zone and math.min(now - s.last, IDLE) or FIRST_NODE, 1)
    s.lastZone = zone
    s.last = now
    s.nodes = s.nodes + 1
    for id, qty in pairs(items or {}) do s.items[id] = (s.items[id] or 0) + qty end
    if zone then s.zones[zone] = (s.zones[zone] or 0) + 1 end
    -- the latest find: the rarest item this node gave (a secondary over the herb itself)
    local best, bestQ = node and node.id, -1
    for id in pairs(items or {}) do
        local q = (ns.Quality(id) or 1) + (id ~= (node and node.id) and 0.5 or 0)
        if q > bestQ then best, bestQ = id, q end
    end
    if best then s.latest = { id = best, qty = items and items[best] or 1, at = now } end
    if ns.db.sessionAuto ~= false and ns.ToggleSession then ns.ToggleSession(true) end
    if ns.RefreshSession then ns.RefreshSession() end
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------
local ui, rows = nil, {}
local showHistory, scroll = false, 0

local function QualityName(id)
    local name = ItemName(id)
    local q = ns.Quality(id)
    if q and C_Item and C_Item.GetItemQualityColor then
        local ok, _, _, _, hex = pcall(C_Item.GetItemQualityColor, q)
        if ok and type(hex) == "string" then return "|c" .. hex .. name .. "|r" end
    end
    return name
end

local function Line(k, v) GameTooltip:AddDoubleLine(k, v, 0.8, 0.8, 0.8, 1, 1, 1) end

local function HistoryTooltip(row, h)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(date("%a %b %d, %H:%M", h.start) .. " - " .. date("%H:%M", h.finish or h.start), 1, 1, 1)
    Line("Farming", Clock(h.active))
    Line("Nodes", tostring(h.nodes))
    Line("Value (when it ended)", Money(h.value))
    local rate = PerHour(h.value, h.active or 0)
    if rate then Line("Per hour", Money(rate)) end
    if h.skillStart and h.skillEnd and h.skillEnd > h.skillStart then
        Line("Herbalism", h.skillStart .. " > " .. h.skillEnd)
    end
    local zones = {}
    for map, n in pairs(h.zones or {}) do zones[#zones + 1] = { map, n } end
    table.sort(zones, function(a, b) return a[2] > b[2] end)
    for k, z in ipairs(zones) do
        if k > 3 then break end
        Line(ns.ZoneName(z[1]), z[2] .. " nodes")
    end
    GameTooltip:AddLine(" ")
    local _, list = Valued(h.items)
    for k, x in ipairs(list) do
        if k > 12 then break end
        GameTooltip:AddDoubleLine("|T" .. ItemIcon(x.id) .. ":14:14|t " .. QualityName(x.id) .. GREY .. " x" .. x.count .. "|r",
            x.price and Money(x.value) or (GREY .. "-|r"), 1, 1, 1, 1, 1, 1)
    end
    GameTooltip:Show()
end

local function Skill() return ns.char and ns.char.skill, ns.char and ns.char.max or 300 end

-- the tiles' tooltips: what the tile has no room for
local function Tip(title, fill)
    return function(self)
        local s = ns.db.session
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(title, ACCENT[1], ACCENT[2], ACCENT[3])
        fill(s, Active(s))
        GameTooltip:Show()
    end
end
local function Rate(n, active, show)
    local r = PerHour(n, active)
    Line("Per hour", r and show(r) or "after two minutes")
end
local function Whole(n) return tostring(math.floor(n + 0.5)) end
local TIPS = {
    Tip("Gathered", function(s, active)
        local n = Gathered(s and s.items)
        Line("So far", tostring(n)); Rate(n, active, Whole)
    end),
    Tip("Nodes", function(s, active)
        local n = s and s.nodes or 0
        Line("Picked", tostring(n)); Rate(n, active, Whole)
    end),
    Tip("Value", function(s) Line("At today's prices", Money((Valued(s and s.items)))) end),
    Tip("Per hour", function(s, active)
        Rate((Valued(s and s.items)), active, Money)
        Line("Farming", Clock(active))
        GameTooltip:AddLine("Up to five minutes between two nodes counts; a longer break doesn't.", 0.6, 0.6, 0.6, true)
    end),
}

local function Build()
    if ui then return end
    ui = Style.Window({ name = "HerbScoutSession", width = W, icon = ns.ICON, posKey = "sessionPoint",
        place = function(f) f:SetPoint("RIGHT", -60, 60) end, onClose = function() ns.db.sessionShown = false end })
    ns.sessionUI = ui
    ui.clock = Text(ui, "GameFontHighlight", "RIGHT"); ui.clock:SetPoint("RIGHT", ui.gear, "LEFT", -10, 0)
    Style.Tiles(ui, W, TIPS)
    Style.Card(ui, W)

    local function Cols(row, font)
        row.name = Text(row, font); row.name:SetWidth(200)
        if row.name.SetWordWrap then row.name:SetWordWrap(false) end
        row.count = Text(row, font, "RIGHT"); row.count:SetPoint("RIGHT", -84, 0); row.count:SetWidth(50)
        row.value = Text(row, font, "RIGHT"); row.value:SetPoint("RIGHT", 0, 0); row.value:SetWidth(80)
    end
    ui.head = CreateFrame("Frame", nil, ui)
    ui.head:SetSize(W - PAD * 2, ROW_H); ui.head:SetPoint("TOPLEFT", PAD, -HEAD_Y)
    Cols(ui.head, "GameFontNormalSmall")
    ui.head.name:SetPoint("LEFT", 0, 0)
    for _, k in ipairs({ "name", "count", "value" }) do ui.head[k]:SetTextColor(LABEL[1], LABEL[2], LABEL[3]) end
    ui.head.value:SetText("Value")

    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, ui)
        row:SetSize(W - PAD * 2, ROW_H)
        row:SetPoint("TOPLEFT", PAD, -HEAD_Y - i * ROW_H)
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(14, 14); row.icon:SetPoint("LEFT", 0, 0)
        Cols(row)
        row.name:SetPoint("LEFT", 18, 0)
        row:SetScript("OnEnter", function(self)
            if self.history then HistoryTooltip(self, self.history)
            elseif self.item then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.item)) then
                    GameTooltip:AddLine(ItemName(self.item), 1, 1, 1)
                end
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[i] = row
    end

    ui.foot = Text(ui, "GameFontNormalSmall"); ui.foot:SetTextColor(FAINT[1], FAINT[2], FAINT[3])
    ui.newBtn = Style.TextButton(ui, "New session", 72, "RIGHT",
        "End this session (it goes to the history) and start a new one with your next node.", function() NewSession() end)
    ui.histBtn = Style.TextButton(ui, "History", 72, "RIGHT", "Your last " .. KEEP .. " sessions. Hover one for what it gave.",
        function() showHistory = not showHistory; scroll = 0; ns.RefreshSession() end)
    ui.histBtn:SetPoint("RIGHT", ui.newBtn, "LEFT", -10, 0)

    -- your Herbalism, along the bottom until it's maxed; what this session gained is the green part
    ui.skill = CreateFrame("Frame", nil, ui)
    ui.skill:SetSize(W - PAD * 2, 6); ui.skill:SetPoint("BOTTOMLEFT", PAD, PAD)
    ui.skill:EnableMouse(true)
    local bg = ui.skill:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, 0.08)
    ui.skill.cur = ui.skill:CreateTexture(nil, "ARTWORK")
    ui.skill.cur:SetColorTexture(0.25, 0.55, 1, 0.95)
    ui.skill.cur:SetPoint("TOPLEFT"); ui.skill.cur:SetPoint("BOTTOMLEFT")
    ui.skill.gain = ui.skill:CreateTexture(nil, "ARTWORK")
    ui.skill.gain:SetColorTexture(0.3, 0.85, 0.4, 0.95)
    ui.skill.gain:SetPoint("TOPLEFT", ui.skill.cur, "TOPRIGHT"); ui.skill.gain:SetPoint("BOTTOMLEFT", ui.skill.cur, "BOTTOMRIGHT")
    ui.skill:SetScript("OnEnter", function(self)
        local skill, max = Skill()
        local s = ns.db.session
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Herbalism", ACCENT[1], ACCENT[2], ACCENT[3])
        Line("Your skill", (skill or 0) .. " / " .. max)
        if s and s.skillStart and skill and skill > s.skillStart then Line("This session", "+" .. (skill - s.skillStart)) end
        GameTooltip:Show()
    end)
    ui.skill:SetScript("OnLeave", function() GameTooltip:Hide() end)

    ui:EnableMouseWheel(true)
    ui:SetScript("OnMouseWheel", function(_, delta) scroll = scroll - delta; ns.RefreshSession() end)
    local since = 0
    ui:SetScript("OnUpdate", function(_, elapsed)   -- the clock
        since = since + elapsed
        if since >= 1 then since = 0; ns.RefreshSession() end
    end)
    ui:SetShown(ns.db.sessionShown == true)
end

local function Ago(t)
    local d = time() - (t or time())
    if d < 10 then return "just now" end
    if d < 60 then return d .. "s ago" end
    if d < 3600 then return math.floor(d / 60) .. "m ago" end
    return math.floor(d / 3600) .. "h ago"
end

ns.RefreshSession = function()
    if not (ui and ui:IsShown()) then return end
    local s, now = ns.db.session, time()
    local active = Active(s, now)
    local value, list = Valued(s and s.items)
    local farming = s and s.last and now - s.last <= IDLE
    ui.title:SetText(showHistory and "Past sessions" or "Farming session")
    ui.clock:SetText((farming and "" or GREY) .. Clock(active) .. (farming and "" or "|r"))

    local T, n, nodes = ui.tiles, Gathered(s and s.items), s and s.nodes or 0
    local nRate, nodeRate, rate = PerHour(n, active), PerHour(nodes, active), PerHour(value, active)
    Style.SetTile(T[1], n, "herbs", nRate and (Whole(nRate) .. "/hr"))
    Style.SetTile(T[2], nodes, "nodes", nodeRate and (Whole(nodeRate) .. "/hr"))
    Style.SetTile(T[3], value > 0 and ns.Coins(value) or "-", "")
    Style.SetTile(T[4], rate and ns.Coins(rate) or "-", "/hr")

    -- the card: the latest find, or what the history adds up to. Its edge and the top line go grey while you're idle
    local l = not showHistory and s and s.latest
    if farming then Style.SetAccent(ui, ACCENT[1], ACCENT[2], ACCENT[3]) else Style.SetAccent(ui, 0.55, 0.56, 0.6) end
    ui.cardIcon:SetShown(l and true or false)
    if showHistory then
        local total = 0
        for _, h in ipairs(ns.db.history) do total = total + (h.value or 0) end
        ui.cardTitle:SetText(#ns.db.history .. (#ns.db.history == 1 and " session" or " sessions"))
        ui.cardSub:SetText(#ns.db.history > 0 and ("Worth " .. ns.Coins(total) .. " in all") or "Finished sessions show here")
    elseif l then
        ui.cardIcon:SetTexture(ItemIcon(l.id))
        ui.cardTitle:SetText(QualityName(l.id) .. ((l.qty or 1) > 1 and (" |cffaaaaaax" .. l.qty .. "|r") or ""))
        ui.cardSub:SetText("Latest find  ·  " .. Ago(l.at))
    else
        ui.cardTitle:SetText("No session yet")
        ui.cardSub:SetText("Pick a herb to start one")
    end

    ui.head.name:SetText(showHistory and "Session" or "Item"); ui.head.count:SetText(showHistory and "Nodes" or "Count")
    local all = showHistory and ns.db.history or list
    scroll = math.max(0, math.min(scroll, #all - MAX_ROWS))
    local shown = 0
    for i = 1, MAX_ROWS do
        local row, x = rows[i], all[i + scroll]
        row.item, row.history = nil, nil
        row:SetShown(x ~= nil)
        if x then
            shown = i
            if showHistory then
                row.history = x
                row.icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
                row.name:SetText(date("%b %d %H:%M", x.start) .. GREY .. "  " .. Clock(x.active) .. "|r")
                row.count:SetText(x.nodes)
                row.value:SetText(ns.Coins(x.value))
            else
                row.item = x.id
                row.icon:SetTexture(ItemIcon(x.id))
                row.name:SetText(QualityName(x.id))
                row.count:SetText(x.count)
                row.value:SetText(x.price and ns.Coins(x.value) or (GREY .. "-|r"))
            end
        end
    end
    ui.head:SetShown(shown > 0)

    -- below the table: the footer, then the skill bar
    local y = -HEAD_Y - (shown > 0 and (shown + 1) * ROW_H or 0) - 6
    ui.foot:ClearAllPoints(); ui.foot:SetPoint("TOPLEFT", PAD, y)
    ui.foot:SetText(#all > MAX_ROWS and "Scroll for more" or (s and ("Started " .. date("%H:%M", s.start)) or ""))
    ui.newBtn:ClearAllPoints(); ui.newBtn:SetPoint("TOPRIGHT", -PAD, y)
    ui.histBtn.text:SetText(showHistory and "This session" or "History")
    local height = -y + 14 + PAD
    local skill, max = Skill()
    local leveling = skill and max > 0 and skill < max
    ui.skill:SetShown(leveling and true or false)
    if leveling then
        local start = math.min(s and s.skillStart or skill, skill)
        local bw = W - PAD * 2
        ui.skill.cur:SetWidth(math.max(0.001, bw * start / max))
        ui.skill.gain:SetWidth(math.max(0.001, bw * (skill - start) / max))
        height = height + 6 + 6
    end
    ui:SetHeight(height)
end

ns.ToggleSession = function(show)
    Build()
    if show == nil then show = not ui:IsShown() end
    ns.db.sessionShown = show
    ui:SetShown(show)
    if show then ns.RefreshSession() end
end
ns.ApplySessionLook = function() if ui then Style.ApplyLook(ui) end end
ns.BuildSession = Build
ns.SessionAdd, ns.NewSession, ns.EndSession, ns.SessionActive, ns.SessionValued = SessionAdd, NewSession, EndSession, Active, Valued
ns.SeedPace = SeedPace
ns.SESSION_IDLE, ns.SESSION_BREAK, ns.SESSION_FIRST = IDLE, BREAK, FIRST_NODE
