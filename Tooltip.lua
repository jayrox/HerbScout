-- Herb Scout: adds to the tooltip of a herb node what it's worth and how it ranks in the zone you're in.
--   * a node in the world: from the game's tooltip post-call for objects (modern clients, as WoW Forever's). The
--     game shows the tooltip right after its post-calls, so nothing here calls Show(): doing that from addon code
--     breaks the game's own handling, and the tooltip flashes and goes away.
--   * GatherMate2's pins and the minimap's tracking blips: they set the tooltip's text (one node per line when
--     several are under the cursor) and then show it, so the lines are added right after the text is set.
--   * clients without post-calls: when the tooltip shows.
-- Item tooltips (bags, the auction house) are left alone: a herb's item isn't a node.

local _, ns = ...
local ItemName, Plain = ns.ItemName, ns.Plain

local names        -- [herb name, lowercased] = herb; the game's names and ours
local function Names()
    if names then return names end
    names = {}
    for _, h in ipairs(ns.HERBS) do
        names[h.name:lower()] = h
        names[ItemName(h.id):lower()] = h
    end
    return names
end

-- the herbs named in a piece of tooltip text: one per line, colour codes ignored
local function HerbsIn(text, found, seen)
    if type(text) ~= "string" then return end
    local lookup = Names()
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    for part in text:gmatch("[^\n]+") do
        local h = lookup[part:gsub("^%s+", ""):gsub("%s+$", ""):lower()]
        if h and not seen[h] then seen[h] = true; found[#found + 1] = h end
    end
end

-- the herbs named on the tooltip's lines
local function HerbsOn(tip)
    local found, seen = {}, {}
    local n = Plain(tip:NumLines()) or 0
    for i = 1, math.min(n, 10) do
        local fs = _G[tip:GetName() .. "TextLeft" .. i]
        HerbsIn(fs and Plain(fs:GetText()), found, seen)
    end
    return found
end

-- the zone a node tooltip is about: the world map's when it's open (GatherMate2's pins), else the one you're in
local function TipZone()
    if WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame.GetMapID then
        local ok, id = pcall(WorldMapFrame.GetMapID, WorldMapFrame)
        id = ok and Plain(id)
        if id and ns.ZONES[id] then return id end
    end
    return ns.CurrentZone()
end

-- the line for one herb: "go for it: 1g 34s a node, #1 of 4 here"
local function NodeLine(h, map)
    local i = ns.Info(h)
    if not i.node then
        if not h.always then return "|cff999999no price yet|r" end   -- so it's clear the herb is known
        local color, word = ns.Verdict({ info = i })   -- Black Lotus: worth a line without a price too
        return color .. word .. "|r"
    end
    local e, s = nil, nil
    if map then e, s = ns.RankIn(h, map) end
    if e then
        local color, word = ns.Verdict(e)
        return string.format("%s%s|r: %s a node, #%d of %d here", color, word, ns.Coins(i.node), e.rank, #s.herbs)
    end
    return ns.Coins(i.node) .. " a node"
end

local function Enabled() return ns.db and ns.db.nodeTips ~= false end

-- adds a line per herb; true when something was added
local function AddLines(tip, herbs)
    if #herbs == 0 then return false end
    local map, added = TipZone(), false
    for _, h in ipairs(herbs) do
        local text = NodeLine(h, map)
        if text then
            tip:AddLine((#herbs > 1 and (ItemName(h.id) .. ": ") or "") .. text, 1, 1, 1)
            added = true
        end
    end
    return added
end

-- a node in the world (the game's object post-call)
local function OnObject(tip, data)
    if tip ~= GameTooltip or not Enabled() then return end
    if tip.IsForbidden and tip:IsForbidden() then return end
    local title = data and data.lines and data.lines[1] and Plain(data.lines[1].leftText)
    local found, seen = {}, {}
    HerbsIn(title, found, seen)
    AddLines(tip, found)
end

-- GatherMate2's pins, the minimap's blips: their text is set, then they show the tooltip
local function OnSetText(tip, text)
    if not Enabled() or (tip.IsForbidden and tip:IsForbidden()) then return end
    -- a tooltip built from the game's data (a world object, an item) is the post-call's
    if tip.GetPrimaryTooltipData then
        local ok, data = pcall(tip.GetPrimaryTooltipData, tip)
        if ok and data then return end
    end
    text = Plain(text)
    if type(text) ~= "string" then return end
    local found, seen = {}, {}
    HerbsIn(text, found, seen)
    AddLines(tip, found)
end

-- older clients: when the tooltip shows, then shown again to fit the new lines
local busy = false
local function OnShow(tip)
    if busy or not Enabled() then return end
    if tip.GetItem then
        local ok, name = pcall(tip.GetItem, tip)
        if ok and Plain(name) then return end
    end
    if AddLines(tip, HerbsOn(tip)) then
        busy = true
        pcall(tip.Show, tip)
        busy = false
    end
end

local hooked = false
ns.HookTooltips = function()
    if hooked or not GameTooltip then return end
    hooked = true
    local modern = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
        and Enum.TooltipDataType.Object
    if modern then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Object, function(tip, data) pcall(OnObject, tip, data) end)
    end
    if modern and hooksecurefunc then
        hooksecurefunc(GameTooltip, "SetText", function(tip, text) pcall(OnSetText, tip, text) end)
    end
    if not modern and GameTooltip.HookScript then
        GameTooltip:HookScript("OnShow", function(tip) pcall(OnShow, tip) end)
    end
end

ns.HerbsOn, ns.NodeLine, ns.NodeTipObject, ns.NodeTipSetText, ns.NodeTipShow = HerbsOn, NodeLine, OnObject, OnSetText, OnShow
