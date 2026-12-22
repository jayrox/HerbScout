-- Herb Scout: the look both windows share, laid out as Quest Mob Tracker's window: a coloured line along the top, an
-- icon and title, slim one-line tiles, a card with a coloured edge, then a table with thin bars under its lines.

local _, ns = ...

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ACCENT = { 1.0, 0.72, 0.25 }
local LABEL = { 0.62, 0.64, 0.7 }   -- labels and column headers
local FAINT = { 0.5, 0.52, 0.58 }   -- footers
local PAD = 12
local TILE_Y, TILE_H, CARD_H = 40, 22, 46
local CARD_TOP = TILE_Y + TILE_H + 8
local SCALE, ALPHA = 0.85, 0.6      -- size and background until changed in the settings

local function Text(parent, font, justify)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetJustifyH(justify or "LEFT")
    return t
end

local function Panel(parent, w, h, alpha)
    local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(w, h)
    f:SetBackdrop({ bgFile = WHITE })
    f:SetBackdropColor(1, 1, 1, alpha or 0.06)
    return f
end

local function ApplyLook(f)
    local a = ns.db.alpha or ALPHA
    f:SetBackdropColor(0.06, 0.07, 0.09, a)
    f:SetBackdropBorderColor(0, 0, 0, math.min(1, a + 0.2))
    f:SetScale(ns.db.scale or SCALE)
end

-- a window: backdrop, top line, icon, title, close button and the settings gear beside it.
--   o = { name, width, icon, posKey = where its position is saved, place = function(f) default position,
--         onClose = function() }
local function Window(o)
    local f = CreateFrame("Frame", o.name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(o.width, 200)
    local p = ns.db[o.posKey]
    if p then f:SetPoint(p[1], UIParent, p[3], p[4], p[5]) else o.place(f) end
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not ns.db.locked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local a, _, b, x, y = self:GetPoint()
        ns.db[o.posKey] = { a, nil, b, x, y }
    end)
    f:SetScript("OnHide", function() GameTooltip:Hide() end)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    ApplyLook(f)

    f.accent = f:CreateTexture(nil, "ARTWORK")
    f.accent:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    f.accent:SetPoint("TOPLEFT", 0, 0); f.accent:SetPoint("TOPRIGHT", 0, 0); f.accent:SetHeight(3)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(22, 22); f.icon:SetPoint("TOPLEFT", PAD, -10); f.icon:SetTexture(o.icon)
    f.title = Text(f, "GameFontNormalLarge")
    f.title:SetPoint("LEFT", f.icon, "RIGHT", 8, 0); f.title:SetWidth(o.width - 200)
    f.title:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    if f.title.SetWordWrap then f.title:SetWordWrap(false) end

    -- close button, then the gear to its left; what else sits in the header goes to the gear's left
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 2, 0)
    f.close:SetScript("OnClick", function() o.onClose(); f:Hide() end)
    f.gear = CreateFrame("Button", nil, f)
    f.gear:SetSize(16, 16); f.gear:SetPoint("RIGHT", f.close, "LEFT", -2, 0)
    f.gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    f.gear:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton")
    f.gear:GetHighlightTexture():SetAlpha(0.5)
    f.gear:SetScript("OnClick", function() pcall(ns.OpenConfig) end)
    f.gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Settings"); GameTooltip:Show()
    end)
    f.gear:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end

-- a word that's a button. tip: text, or a function giving it
local function TextButton(parent, label, width, justify, tip, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 14)
    b.text = Text(b, "GameFontNormalSmall", justify); b.text:SetAllPoints(); b.text:SetText(label)
    b.color = ACCENT
    b.text:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        self.text:SetTextColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(type(tip) == "function" and tip() or tip, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.text:SetTextColor(self.color[1], self.color[2], self.color[3]); GameTooltip:Hide()
    end)
    return b
end

-- four slim tiles, one line each ("140 herbs 229/hr"). tips[i](tile) fills and shows tile i's tooltip
local function Tiles(f, width, tips)
    local tw = (width - PAD * 2 - 6 * 3) / 4
    f.tiles = {}
    for i = 1, 4 do
        local t = Panel(f, tw, TILE_H)
        t:SetPoint("TOPLEFT", PAD + (i - 1) * (tw + 6), -TILE_Y)
        t.value = Text(t, "GameFontHighlight"); t.value:SetPoint("LEFT", 7, 0)
        t.label = Text(t, "GameFontNormalSmall"); t.label:SetPoint("LEFT", t.value, "RIGHT", 4, 0)
        t.label:SetTextColor(LABEL[1], LABEL[2], LABEL[3])
        t.sub = Text(t, "GameFontNormalSmall"); t.sub:SetPoint("LEFT", t.label, "RIGHT", 4, 0)
        t.sub:SetTextColor(0.45, 0.47, 0.53)
        t.w = tw
        t:EnableMouse(true)
        t:SetScript("OnEnter", function(self) tips[i](self) end)
        t:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.tiles[i] = t
    end
end

-- the last part shows only when it fits on the line (the tile's tooltip has it anyway)
local function SetTile(t, value, label, sub)
    t.value:SetText(value); t.label:SetText(label or ""); t.sub:SetText(sub or "")
    local used = 14 + t.value:GetStringWidth() + 4 + t.label:GetStringWidth() + 4 + t.sub:GetStringWidth()
    if used > t.w then t.sub:SetText("") end
end

-- the card under the tiles: a coloured edge, a title and a line under it
local function Card(f, width)
    f.card = Panel(f, width - PAD * 2, CARD_H, 0.08)
    f.card:SetPoint("TOPLEFT", PAD, -CARD_TOP)
    f.cardBar = f.card:CreateTexture(nil, "ARTWORK")
    f.cardBar:SetPoint("TOPLEFT"); f.cardBar:SetPoint("BOTTOMLEFT"); f.cardBar:SetWidth(3)
    f.cardTitle = Text(f.card, "GameFontHighlight"); f.cardTitle:SetPoint("TOPLEFT", 14, -9)
    f.cardSub = Text(f.card, "GameFontNormalSmall"); f.cardSub:SetPoint("TOPLEFT", 14, -26)
    f.cardSub:SetWidth(width - PAD * 2 - 60)
    if f.cardSub.SetWordWrap then f.cardSub:SetWordWrap(false) end
    f.cardSub:SetTextColor(LABEL[1], LABEL[2], LABEL[3])
    f.cardIcon = f.card:CreateTexture(nil, "ARTWORK")
    f.cardIcon:SetSize(28, 28); f.cardIcon:SetPoint("RIGHT", -9, 0)
end

-- the top line and the card's edge share a colour
local function SetAccent(f, r, g, b)
    f.accent:SetColorTexture(r, g, b, 1)
    f.cardBar:SetColorTexture(r, g, b, 1)
end

ns.WHITE, ns.ACCENT, ns.LABEL, ns.FAINT, ns.PAD, ns.SCALE, ns.ALPHA = WHITE, ACCENT, LABEL, FAINT, PAD, SCALE, ALPHA
ns.CARD_BOTTOM = CARD_TOP + CARD_H
ns.Style = { Text = Text, Panel = Panel, ApplyLook = ApplyLook, Window = Window,
    TextButton = TextButton, Tiles = Tiles, SetTile = SetTile, Card = Card, SetAccent = SetAccent }
