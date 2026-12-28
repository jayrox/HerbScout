-- Herb Scout: settings window, minimap button, slash commands and start-up

local _, ns = ...
local ICON, ItemName, Money, print_, Version, ZoneName = ns.ICON, ns.ItemName, ns.Money, ns.print_, ns.Version, ns.ZoneName

local WHITE, ACCENT, Text = ns.WHITE, ns.ACCENT, ns.Style.Text

-- the best herbs to farm now: the ones you can pick, by what a node is worth
local function Top(n)
    local out, skill = {}, ns.char and ns.char.skill
    for _, h in ipairs(ns.HERBS) do
        local i = ns.Info(h)
        if i.node and (not skill or i.canPick) then out[#out + 1] = i end
    end
    table.sort(out, function(a, b) return a.node > b.node end)
    while #out > n do table.remove(out) end
    return out
end

ns.ScanNow = function()
    local ok, err = ns.Scan()
    if ok then print_("Searching the auction house for every herb (Auctionator's Shopping tab).")
    else print_("Can't scan: " .. tostring(err)) end
end

---------------------------------------------------------------------------
-- Settings window (gear button, /herbscout config, and an entry in the game's AddOns options)
---------------------------------------------------------------------------
local config
ns.OpenConfig = function()
    if config then config:SetShown(not config:IsShown()); return end
    config = CreateFrame("Frame", "HerbScoutConfig", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    config:SetSize(300, 384)
    config:SetPoint("CENTER")
    config:SetFrameStrata("DIALOG")
    config:SetMovable(true); config:EnableMouse(true); config:SetClampedToScreen(true)
    config:RegisterForDrag("LeftButton")
    config:SetScript("OnDragStart", config.StartMoving)
    config:SetScript("OnDragStop", config.StopMovingOrSizing)
    config:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    config:SetBackdropColor(0.06, 0.07, 0.09, 0.96)
    config:SetBackdropBorderColor(0, 0, 0, 1)
    table.insert(UISpecialFrames, "HerbScoutConfig")

    local line = config:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT"); line:SetHeight(2)
    local title = Text(config, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -14); title:SetText("Herb Scout")
    title:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    local x = CreateFrame("Button", nil, config, "UIPanelCloseButton")
    x:SetPoint("TOPRIGHT", 2, 0)

    local function Slider(name, label, y, lo, hi, step, fmt, get, set)
        local sl = CreateFrame("Slider", "HerbScoutConfig" .. name, config, "OptionsSliderTemplate")
        sl:SetPoint("TOPLEFT", 20, y); sl:SetWidth(260)
        sl:SetMinMaxValues(lo, hi); sl:SetValueStep(step)
        if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
        local function Part(k) local v = sl[k] or _G[sl:GetName() .. k]; return type(v) == "table" and v or nil end
        local text, low, high = Part("Text"), Part("Low"), Part("High")
        if low then low:SetText(lo) end
        if high then high:SetText(hi) end
        sl:SetValue(get())
        if text then text:SetText(string.format(fmt, label, get())) end
        sl:SetScript("OnValueChanged", function(_, v)
            v = math.floor(v / step + 0.5) * step
            set(v)
            if text then text:SetText(string.format(fmt, label, v)) end
        end)
    end
    Slider("Scale", "Size", -58, 0.5, 2, 0.05, "%s: %.2f", function() return ns.db.scale or ns.SCALE end,
        function(v) ns.db.scale = v; ns.ApplyLook(); ns.ApplySessionLook() end)
    Slider("Alpha", "Background", -104, 0, 1, 0.05, "%s: %.2f", function() return ns.db.alpha or ns.ALPHA end,
        function(v) ns.db.alpha = v; ns.ApplyLook(); ns.ApplySessionLook() end)

    local function Check(name, label, y, get, set)
        local cb = CreateFrame("CheckButton", "HerbScoutConfig" .. name, config, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", 14, y); cb:SetSize(26, 26)
        local text = cb.Text or _G[cb:GetName() .. "Text"]
        if type(text) ~= "table" then text = nil end
        if text then text:SetText(label); text:SetFontObject("GameFontHighlight") end
        cb:SetChecked(get())
        cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
        cb:SetScript("OnShow", function(self) self:SetChecked(get()) end)
        return cb
    end
    Check("Lock", "Lock window position", -140, function() return ns.db.locked end, function(v) ns.db.locked = v end)
    Check("Pickable", "Only herbs my Herbalism can pick", -168, function() return ns.db.onlyPickable end,
        function(v) ns.db.onlyPickable = v; ns.Refresh() end)
    Check("Extras", "Count secondaries in node value", -196, function() return ns.db.extras end,
        function(v) ns.db.extras = v; ns.Refresh() end)
    Check("NodeTips", "Value and rank on herb node tooltips", -224, function() return ns.db.nodeTips ~= false end,
        function(v) ns.db.nodeTips = v end)
    Check("Minimap", "Show minimap button", -252, function() return not ns.db.hideMinimap end,
        function(v) ns.db.hideMinimap = not v; ns.UpdateMinimapButton() end)
    Check("SessionAuto", "Show session panel when gathering", -280, function() return ns.db.sessionAuto ~= false end,
        function(v) ns.db.sessionAuto = v end)
    Check("Auto", "Open with the auction house", -308, function() return ns.db.autoShow end,
        function(v) ns.db.autoShow = v or nil end)
    Check("UseRoutes", "Draw routes with the Routes addon", -336, function() return ns.db.useRoutes ~= false end,
        function(v) ns.db.useRoutes = v; ns.SendRoutes() end)

    local ver = Text(config, "GameFontNormalSmall")
    ver:SetPoint("BOTTOMRIGHT", -14, 8); ver:SetTextColor(0.5, 0.52, 0.58)
    ver:SetText("Version " .. tostring(Version()))
end

ns.RegisterOptions = function()
    local panel = CreateFrame("Frame")
    panel.name = "Herb Scout"
    local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btn:SetSize(170, 24); btn:SetPoint("TOPLEFT", 16, -16)
    btn:SetText("Open settings")
    btn:SetScript("OnClick", function() ns.OpenConfig() end)
    if Settings and Settings.RegisterCanvasLayoutCategory then
        Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, panel.name))
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

---------------------------------------------------------------------------
-- Minimap button: click toggles the window, right-click opens settings, drag to move it round the minimap
---------------------------------------------------------------------------
local minimapBtn
local function PlaceMinimapButton()
    local a = math.rad(ns.db.minimapAngle or 215)
    local r = (Minimap:GetWidth() / 2) + 5
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

ns.UpdateMinimapButton = function()
    if not Minimap then return end
    if not minimapBtn then
        minimapBtn = CreateFrame("Button", "HerbScoutMinimapButton", Minimap)
        minimapBtn:SetSize(31, 31)
        minimapBtn:SetFrameStrata("MEDIUM"); minimapBtn:SetFrameLevel(8)
        minimapBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        minimapBtn:RegisterForDrag("LeftButton")
        local icon = minimapBtn:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(ICON)
        icon:SetSize(20, 20); icon:SetPoint("CENTER", 0, 1)
        local ring = minimapBtn:CreateTexture(nil, "OVERLAY")
        ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        ring:SetSize(53, 53); ring:SetPoint("TOPLEFT")
        minimapBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        minimapBtn:SetScript("OnClick", function(_, button)
            if button == "RightButton" then pcall(ns.OpenConfig)
            elseif IsShiftKeyDown() then ns.ToggleSession()
            else ns.ToggleWindow() end
        end)
        minimapBtn:SetScript("OnDragStart", function(self)
            self:SetScript("OnUpdate", function()
                local mx, my = Minimap:GetCenter()
                local px, py = GetCursorPosition()
                local s = Minimap:GetEffectiveScale()
                ns.db.minimapAngle = math.deg(math.atan2(py / s - my, px / s - mx))
                PlaceMinimapButton()
            end)
        end)
        minimapBtn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
        minimapBtn:SetScript("OnEnter", function(self)
            ns.Invalidate()
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("Herb Scout", ACCENT[1], ACCENT[2], ACCENT[3])
            local top = Top(5)
            if #top == 0 then
                GameTooltip:AddLine(ns.API() and "No herb prices yet: scan at the auction house." or "Install Auctionator for prices.",
                    0.6, 0.6, 0.6, true)
            else
                GameTooltip:AddLine("Worth farming now (per node)", 0.8, 0.8, 0.8)
                for _, i in ipairs(top) do
                    GameTooltip:AddDoubleLine(ItemName(i.herb.id), Money(i.node), 1, 1, 1, 1, 1, 1)
                end
            end
            local inv = ns.Inventory()
            if inv.total > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddDoubleLine("Herbs on you", Money(inv.total), 0.8, 0.8, 0.8, 1, 1, 1)
            end
            local map = ns.CurrentZone()
            local s = map and ns.ZONES[map] and ns.ZoneSummary(map)
            if s and s.best then
                GameTooltip:AddLine(" ")
                GameTooltip:AddDoubleLine("Best in " .. ZoneName(map), ItemName(s.best.info.herb.id), 0.8, 0.8, 0.8, 0.4, 0.88, 0.48)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click: show or hide the herb list", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("Shift-click: the farming session", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("Right-click: settings", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("Drag: move this button", 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end)
        minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    PlaceMinimapButton()
    minimapBtn:SetShown(not ns.db.hideMinimap)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function PrintTop()
    ns.Invalidate()
    local top = Top(5)
    if #top == 0 then print_("No herb prices yet. Open the auction house and click Scan (or /herbscout scan)."); return end
    print_("Worth farming now, per node:")
    for n, i in ipairs(top) do
        local zones = ns.Zones(i.herb)
        local where = zones[1] and ZoneName(zones[1].map) or "?"
        print_(string.format("  %d. %s  %s  (%s)", n, ItemName(i.herb.id), Money(i.node), where))
    end
end

local function Find(name)
    name = name:lower()
    for _, h in ipairs(ns.HERBS) do
        if ItemName(h.id):lower():find(name, 1, true) or h.name:lower():find(name, 1, true) then return h end
    end
end

local function Debug()
    local skill, max = ns.Skill()
    print_("Version " .. tostring(Version()))
    print_("Herbalism: " .. (skill and (skill .. "/" .. tostring(max)) or "not learned"))
    print_("Auctionator: " .. (ns.API() and "yes" or "no") .. ", Auction Ledger: " .. (ns.LedgerReady() and "yes" or "no")
        .. ", GatherMate2: " .. (ns.GMReady() and "yes" or "no") .. ", TomTom: " .. (TomTom and "yes" or "no")
        .. ", Routes: " .. (ns.RoutesAddon() and "yes" or "no"))
    local priced, nodes, learned = 0, 0, 0
    for _, h in ipairs(ns.HERBS) do
        if ns.Price(h.id) then priced = priced + 1 end
        local l = ns.db.learned[h.id]
        if l then nodes = nodes + l.nodes; if l.nodes >= ns.LEARN_AFTER then learned = learned + 1 end end
    end
    print_(string.format("%d of %d herbs priced; %d nodes picked, %d herbs learned.", priced, #ns.HERBS, nodes, learned))
    local zone = ns.CurrentZone()
    local ok, map = pcall(function() return C_Map.GetBestMapForUnit("player") end)
    print_("Zone: " .. tostring(zone) .. " " .. (zone and ZoneName(zone) or "") .. " (game: map " .. tostring(ok and map or nil)
        .. ", " .. tostring(GetRealZoneText and GetRealZoneText() or nil) .. ")")
end

StaticPopupDialogs["HERBSCOUT_FORGET"] = {
    text = "Forget what Herb Scout has learned?\nThe herbs per node, the zones you've picked each herb in and your pace in each zone are cleared.",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function() wipe(ns.db.learned); wipe(ns.db.picked); ns.db.pace = {}; ns.Refresh(); print_("Forgotten.") end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local HELP = "/herbscout [show | hide | here | all | zones | session [new] | route [record [herb] | stop | cancel | name <name>] | top | bags | find <herb> | price <herb> | scan | config | forget | debug]"

SLASH_HERBSCOUT1 = "/herbscout"
SLASH_HERBSCOUT2 = "/herbs"
SlashCmdList["HERBSCOUT"] = function(input)
    local cmd, rest = (input or ""):match("^(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "toggle" then
        ns.ToggleWindow()
    elseif cmd == "show" then
        ns.ToggleWindow(true)
    elseif cmd == "hide" then
        ns.ToggleWindow(false)
    elseif cmd == "here" or cmd == "all" or cmd == "zones" then
        ns.db.hidden = false
        ns.SetView(cmd)
        ns.ToggleWindow(true)
    elseif cmd == "session" then
        if rest:lower() == "new" then ns.NewSession(); print_("New session: it starts with your next node.")
        else ns.ToggleSession() end
    elseif cmd == "route" or cmd == "routes" then
        ns.RouteCommand(rest)
    elseif cmd == "bags" or cmd == "worth" then
        ns.Invalidate()
        local inv = ns.Inventory()
        if #inv.items == 0 then print_("No herbs in your bags or bank."); return end
        for _, x in ipairs(inv.items) do
            print_(string.format("  %s x%d  %s", ItemName(x.id), x.count, x.price and Money(x.value) or "no price"))
        end
        print_("Herbs in your bags and bank: " .. Money(inv.total) .. (inv.unpriced > 0 and " (some have no price)" or ""))
    elseif cmd == "top" or cmd == "best" then
        PrintTop()
    elseif cmd == "find" or cmd == "where" then
        local h = rest ~= "" and Find(rest)
        if not h then print_("No herb called \"" .. rest .. "\"."); return end
        ns.SelectHerb(h)
    elseif cmd == "price" or cmd == "trend" then
        local h = rest ~= "" and Find(rest)
        if not h then print_("No herb called \"" .. rest .. "\"."); return end
        ns.TogglePrices(h)
    elseif cmd == "scan" then
        ns.ScanNow()
    elseif cmd == "config" or cmd == "settings" or cmd == "options" then
        local ok, err = pcall(ns.OpenConfig)
        if not ok then print_("Could not open settings: " .. tostring(err)) end
    elseif cmd == "forget" then
        StaticPopup_Show("HERBSCOUT_FORGET")
    elseif cmd == "debug" then
        Debug()
    else
        print_(HELP)
    end
end

---------------------------------------------------------------------------
-- Start-up
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ns.ADDON then ns.InitDB() end
    elseif event == "PLAYER_LOGIN" then
        if not ns.db then ns.InitDB() end
        ns.Skill()
        ns.FindZones()
        ns.SeedPace()
        ns.BuildWindow()
        ns.BuildSession()
        ns.BuildRoutes()
        ns.BuildRouteMaps()
        ns.StartRoutes()
        ns.UpdateMinimapButton()
        pcall(ns.RegisterOptions)
        ns.HookTooltips()
        ns.HookPrices()
        -- the skill list isn't always filled in at login
        if C_Timer then C_Timer.After(3, function() ns.Skill(); ns.Refresh() end) end
    elseif event == "AUCTION_HOUSE_SHOW" then
        ns.HookPrices()   -- if Auctionator wasn't ready at login
        if ns.db and ns.db.autoShow then ns.ToggleWindow(true) end
    end
end)
for _, ev in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "AUCTION_HOUSE_SHOW" }) do pcall(frame.RegisterEvent, frame, ev) end

ns.Top, ns.Find = Top, Find
