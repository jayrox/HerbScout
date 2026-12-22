-- Herb Scout: learns from what you pick.
--   * how many herbs a node of each herb gives (and how often it gives an extra, like Swiftthistle)
--   * which zones you've picked each herb in
-- A herb node is a loot window from an object (not a corpse) holding a herb from the list, or any loot window
-- right after a Herb Gathering cast. With auto-loot LOOT_READY comes before LOOT_OPENED, so both are read, once.

local _, ns = ...
local Plain = ns.Plain

local CAST_WINDOW = 5   -- seconds after a Herb Gathering cast that a loot window counts as that herb
local HERB_SPELL = 2366 -- Herb Gathering (rank 1; every rank has the same name)

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, id)
        if ok and n then return n end
    end
    if GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, id)
        if ok and n then return n end
    end
    return nil
end

local lastCast = nil     -- { at = GetTime(), used = true once a loot window was counted for it }
local seen, seenOrder = {}, {}   -- loot sources already counted

local function Seen(key)
    if seen[key] then return true end
    seen[key] = true
    seenOrder[#seenOrder + 1] = key
    if #seenOrder > 50 then seen[table.remove(seenOrder, 1)] = nil end
    return false
end

local function SlotItem(slot)
    local link = GetLootSlotLink and Plain(GetLootSlotLink(slot))
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    if not id then return nil end
    local qty = 1
    if GetLootSlotInfo then
        local ok, _, _, q = pcall(GetLootSlotInfo, slot)
        q = ok and Plain(q)
        if type(q) == "number" and q > 0 then qty = q end
    end
    return id, qty
end

-- reads the open loot window; returns what it counted, for the tests and /herbscout debug
local function ReadLoot()
    if not (GetNumLootItems and ns.db) then return nil end
    local n = Plain(GetNumLootItems()) or 0
    local items, node, source = {}, nil, nil
    for slot = 1, n do
        local id, qty = SlotItem(slot)
        if id then
            -- everything the node gives: its herb, and any secondary (Swiftthistle, a Black Lotus, the herbs
            -- WoW Forever added...), so what a node is worth counts them all
            items[id] = (items[id] or 0) + qty
            if ns.HerbByItem[id] and not node then node = ns.HerbByItem[id] end
            if GetLootSourceInfo and not source then
                local ok, guid = pcall(GetLootSourceInfo, slot)
                guid = ok and Plain(guid)
                if type(guid) == "string" then source = guid end
            end
        end
    end
    if not node then return nil end
    local now = GetTime and GetTime() or 0
    local casted = lastCast and now - lastCast.at <= CAST_WINDOW
    local fromObject = source and source:find("^GameObject") ~= nil
    if not (fromObject or casted) then return nil end   -- a herb from a mob or a chest isn't a node
    if source then
        if Seen(source) then return nil end
    else
        if lastCast.used then return nil end
    end
    if lastCast then lastCast.used = true end

    local l = ns.db.learned[node.id]
    if not l then l = { nodes = 0, items = {} }; ns.db.learned[node.id] = l end
    l.nodes = l.nodes + 1
    for id, qty in pairs(items) do l.items[id] = (l.items[id] or 0) + qty end
    local zone = ns.CurrentZone()
    if zone and ns.AddZone(zone, true) then   -- not a continent
        local p = ns.db.picked[node.id]
        if not p then p = {}; ns.db.picked[node.id] = p end
        p[zone] = (p[zone] or 0) + 1
    end
    if ns.SessionAdd then ns.SessionAdd(node, items, zone) end
    if ns.Refresh then ns.Refresh() end
    return node, items
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if unit ~= "player" then return end
        spellID = Plain(spellID)
        if spellID and SpellName(spellID) == (SpellName(HERB_SPELL) or "Herb Gathering") then
            lastCast = { at = GetTime() }
        end
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        pcall(ReadLoot)
    elseif event == "SKILL_LINES_CHANGED" or event == "CHAT_MSG_SKILL" then
        if ns.db then ns.Skill(); if ns.Refresh then ns.Refresh() end end
    end
end)
for _, ev in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "LOOT_OPENED", "LOOT_READY", "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL" }) do
    pcall(frame.RegisterEvent, frame, ev)   -- not every event is in every client
end

ns.ReadLoot = ReadLoot
