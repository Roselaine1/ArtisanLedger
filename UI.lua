-- The ledger window, styled after your race, plus a profit preview on the profession window
local _, ns = ...
local UI = ns.Module("UI")

------------------------------------------------------------------------
-- What's in the window: four areas, each with a few views
------------------------------------------------------------------------
local MAINS = {
    { key = "prof", label = "Professions", views = { "recipes", "unlearned", "level" } },
    { key = "best", label = "Best to make", views = { "best" } },
    { key = "mats", label = "Materials", views = { "mats", "matrecipes" } },
    { key = "money", label = "Money", views = { "log", "gold" } },
    { key = "items", label = "Items", views = { "bags", "market" } },
    { key = "rep", label = "Reputation", views = { "rep" } },
}
local VIEW_LABEL = {
    recipes = "Known", unlearned = "To learn", level = "Level up",
    log = "Crafts", gold = "Gold", bags = "Bags", market = "Prices", rep = "Recipes",
    mats = "By material", matrecipes = "By recipe", best = "Best to make",
}
local MAIN_OF = {}
for _, m in ipairs(MAINS) do for _, v in ipairs(m.views) do MAIN_OF[v] = m end end
UI.MAINS, UI.VIEW_LABEL = MAINS, VIEW_LABEL

-- Best to make: three ways to look at it
local BEST_FILTERS = {
    { key = "profit", label = "Most profit", tip = "Every recipe you know that makes money, most profit per craft first" },
    { key = "ready", label = "Ready now", tip = "Only what you have the materials for right now (bags and bank)" },
    { key = "margin", label = "Best margin", tip = "Most profit for what you spend: good when gold is tight" },
}

local REP_FILTERS = {
    { key = "mine", label = "My professions" },
    { key = "buy", label = "Buyable now" },
    { key = "all", label = "Everything" },
}

-- The line under the list: what you can do here
local TIPS = {
    recipes = "|cffffd100Click|r a recipe to get it ready to craft at the bottom.  |cffffd100Click a column name|r to sort.",
    unlearned = "Recipes you could still learn and where they come from. |cffffd100Hover|r one for the details.",
    level = "The cheapest way to 300. |cffffd100Click a heading|r to fold it, |cffffd100a recipe|r to get it ready to craft.",
    log = "Repeated crafts are grouped. |cffffd100Click a group|r to see each craft.",
    gold = "Where your gold came from and went. Pick a period with the button on the left.",
    bags = "What everything in your bags is worth. The best choice for each item is highlighted.",
    market = "Prices you've seen at the auction house. |cffffd100Click|r an item for its price chart.",
    rep = "Recipes sold by factions, and whether you can buy them yet.",
    mats = "Every material your recipes use. |cffffd100Click|r one for where to farm it. Search finds zones too, like \"Feralas\".",
    best = "What this character can make for the most profit. |cffffd100Click|r one to get it ready to craft.",
    matrecipes = "Your recipes and what each one needs. |cffffd100Click|r a recipe to open it, a material to see where to farm it.",
}
local K = function(s) return "|cffffd100" .. s .. "|r" end
local ROW_HINTS = {
    craft = K("Click") .. " get ready to craft   " .. K("Ctrl-click") .. " preview   " .. K("Right-click") .. " set a price   " .. K("Shift-click") .. " link",
    learn = K("Hover") .. " to see where to learn it   " .. K("Ctrl-click") .. " preview   " .. K("Right-click") .. " set a price",
    section = K("Click") .. " to fold or unfold this section",
    group = K("Click") .. " to show each craft   " .. K("Right-click") .. " set a price   " .. K("Shift-click") .. " link",
    log = K("Right-click") .. " set a price   " .. K("Shift-click") .. " link",
    rep = K("Ctrl-click") .. " preview on your character   " .. K("Hover") .. " for requirements",
    market = K("Click") .. " price chart   " .. K("Ctrl-click") .. " preview   " .. K("Right-click") .. " set a price",
    bags = K("Hover") .. " for vendor, auction and disenchant values   " .. K("Shift-click") .. " link",
    shop = K("Click") .. " search the auction house for it (when it's open)   " .. K("Right-click") .. " set a price",
    mat = K("Click") .. " where to get it   " .. K("Right-click") .. " set a price   " .. K("Shift-click") .. " link",
    matrec = K("Click") .. " show or hide its materials   " .. K("Shift-click") .. " link",
    matneed = K("Click") .. " jump to this material and where to farm it   " .. K("Right-click") .. " set a price",
    mataction = K("Click") .. " to start or stop a farm run: I'll count, time and map it, and plot a loop through the spots",
}

local state = {
    tab = "recipes", offset = 0, filter = "", prof = nil, data = {}, repFilter = 1, goldPeriod = 1,
    sort = {}, expanded = {}, collapsed = {}, offsets = {}, lastView = {}, qty = 1, matOpen = {}, matRecOpen = {},
    bestFilter = 1,
}
UI.state = state
local f -- main frame
local function inCombat() return InCombatLockdown and InCombatLockdown() end

-- The spell that opens a profession's window (Mining's window is opened by Smelting)
local function professionSpell(rec)
    local p = rec and (ns.char.professions[rec.prof])
    local name = p and p.name
    if not name then return nil end
    if name:lower() == "mining" then return "Smelting" end
    return name
end
UI.ProfessionSpell = professionSpell

------------------------------------------------------------------------
-- Small builders
------------------------------------------------------------------------
local function TS() return (ns.db and ns.db.settings.textSize) or 1 end

local function setFont(fs, path, size, flags)
    fs:SetFont(path, size, flags or "")
    if not fs:GetFont() then fs:SetFont("Fonts\\FRIZQT__.TTF", size, flags or "") end
end

local function text(parent, size, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    setFont(fs, "Fonts\\FRIZQT__.TTF", size or 11)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.85)
    return fs
end

local function button(parent, label, w, h, template)
    local b = CreateFrame("Button", nil, parent, template or "BackdropTemplate")
    b:SetSize(w, h or 22)
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    b.sheen = b:CreateTexture(nil, "ARTWORK")
    b.sheen:SetPoint("TOPLEFT", 1, -1) b.sheen:SetPoint("TOPRIGHT", -1, -1)
    b.sheen:SetHeight(math.floor((h or 22) / 2))
    b.sheen:SetTexture("Interface\\Buttons\\WHITE8X8")
    b.sheen:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0.02), CreateColor(1, 1, 1, 0.12))
    b.label = text(b, 11, "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnEnter", function(self) self.hover = true UI:StyleButton(self) end)
    b:SetScript("OnLeave", function(self) self.hover = false UI:StyleButton(self) end)
    UI.buttons = UI.buttons or {}
    UI.buttons[#UI.buttons + 1] = b
    -- style it now (an unstyled backdrop is plain white), and again whenever it's shown, so a look
    -- set after creation (b.kind = "ghost") is always applied
    UI:StyleButton(b)
    b:HookScript("OnShow", function(self) UI:StyleButton(self) end)
    return b
end

-- A button that opens a profession, by casting its spell. Addons can't open a profession any
-- other way, so this is a secure button (like an action bar slot). It lives in the ledger's own
-- window, never on top of Blizzard's, and only changes outside combat.
local PROFESSION_SPELL = { Mining = "Smelting" }
function UI.OpenProfessionButton(parent, w, h)
    local b = button(parent, "Open", w, h, "SecureActionButtonTemplate,BackdropTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "spell")
    b.openProfession = true
    -- point it at a profession (by name); returns false in combat, when it can't be changed
    function b:SetProfession(name)
        if InCombatLockdown and InCombatLockdown() then return false end
        if name and name ~= self.prof then
            self.prof = name
            self:SetAttribute("spell", PROFESSION_SPELL[name] or name)
        end
        self.label:SetText("Open " .. (name or "profession"))
        return true
    end
    -- show or hide, but never in combat (secure frames are locked then)
    function b:SetVisible(show)
        if InCombatLockdown and InCombatLockdown() then return false end
        self:SetShown(show and true or false)
        return true
    end
    b:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Open " .. (self.prof or "the profession"), 1, 1, 1)
        GameTooltip:AddLine("The game only crafts while the profession is open. Click once, then craft from here.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    return b
end

-- Button looks (b.kind):
--   nil / "primary": filled with the theme's accent, for doing things (Craft)
--   "ghost": a light outline, for everything secondary (More, Farm, Clear...)
--   "tab": just the label, underlined in the accent when selected (professions, filters)
function UI:StyleButton(b)
    local t = self.theme or ns.Themes.list.Default
    local a, br, tx = t.accent, t.border, t.text
    local on, hover, off = b.selected, b.hover and not b.disabled, b.disabled
    if b.kind == "tab" then
        b:SetBackdropColor(a[1], a[2], a[3], hover and 0.12 or 0)
        b:SetBackdropBorderColor(0, 0, 0, 0)
        if b.sheen then b.sheen:Hide() end
        if not b.underline then
            b.underline = b:CreateTexture(nil, "OVERLAY")
            b.underline:SetPoint("BOTTOMLEFT", 6, 0) b.underline:SetPoint("BOTTOMRIGHT", -6, 0) b.underline:SetHeight(2)
            b.underline:SetTexture("Interface\\Buttons\\WHITE8X8")
        end
        b.underline:SetVertexColor(br[1], br[2], br[3], 1)
        b.underline:SetShown(on and true or false)
        local c = on and t.titleColor or tx
        b.label:SetTextColor(c[1], c[2], c[3], off and 0.35 or (on and 1) or (hover and 0.95) or 0.62)
        return
    end
    if b.kind == "ghost" then
        b:SetBackdropColor(a[1] * 0.5, a[2] * 0.5, a[3] * 0.5, (on and 0.55) or (hover and 0.4) or 0.14)
        b:SetBackdropBorderColor(br[1], br[2], br[3], (on or hover) and 0.75 or 0.32)
        if b.sheen then b.sheen:SetShown(hover and true or false) end
        b.label:SetTextColor(tx[1], tx[2], tx[3], off and 0.35 or ((on or hover) and 1 or 0.82))
        return
    end
    local mul = (on and 1.0) or (hover and 0.85) or 0.6
    b:SetBackdropColor(a[1] * mul, a[2] * mul, a[3] * mul, off and 0.45 or 0.95)
    b:SetBackdropBorderColor(br[1], br[2], br[3], off and 0.3 or 0.9)
    if b.sheen then b.sheen:Show() end
    b.label:SetTextColor(tx[1], tx[2], tx[3], off and 0.4 or 1)
end

-- Set a button's look and restyle it
function UI:SetKind(b, kind)
    b.kind = kind
    self:StyleButton(b)
    return b
end

local function setDisabled(b, off)
    b.disabled = off and true or nil
    UI:StyleButton(b)
end

-- A button that opens a menu: label on the left, a small arrow on the right
local function dropdown(parent, w)
    local b = button(parent, "", w, 24)
    b.label:ClearAllPoints()
    b.label:SetPoint("LEFT", 9, 0)
    b.label:SetPoint("RIGHT", -20, 0)
    b.label:SetJustifyH("LEFT")
    b.arrow = b:CreateTexture(nil, "OVERLAY")
    b.arrow:SetTexture("Interface\\AddOns\\ArtisanLedger\\Media\\FX\\arrow")
    b.arrow:SetSize(9, 9)
    b.arrow:SetPoint("RIGHT", -8, 0)
    b.arrow:SetTexCoord(0, 1, 1, 0)
    return b
end

-- Shared with the options window and minimap button
UI.Button, UI.Text, UI.SetFont = button, text, setFont

------------------------------------------------------------------------
-- Menus (our own: Blizzard's dropdown code taints easily)
------------------------------------------------------------------------
local menu
function UI:CloseMenu()
    if menu then menu:Hide() menu.catcher:Hide() menu.anchor = nil end
end

function UI:OpenMenu(anchor, items)
    if menu and menu:IsShown() and menu.anchor == anchor then self:CloseMenu() return end
    if not menu then
        menu = CreateFrame("Frame", "ArtisanLedgerMenu", UIParent, "BackdropTemplate")
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        menu:SetClampedToScreen(true)
        menu.items = {}
        -- clicking anywhere else closes the menu
        menu.catcher = CreateFrame("Button", nil, UIParent)
        menu.catcher:SetAllPoints(UIParent)
        menu.catcher:SetFrameStrata("FULLSCREEN")
        menu.catcher:RegisterForClicks("AnyUp")
        menu.catcher:SetScript("OnClick", function() UI:CloseMenu() end)
        menu.catcher:Hide()
        menu:Hide()
    end
    local t = self.theme or ns.Themes.list.Default
    menu:SetBackdropColor(0.04, 0.04, 0.05, 0.97)
    menu:SetBackdropBorderColor(t.border[1], t.border[2], t.border[3], 0.9)
    local w = math.max(anchor:GetWidth(), 190)
    for i, it in ipairs(items) do
        local b = menu.items[i]
        if not b then
            b = CreateFrame("Button", nil, menu)
            b:SetHeight(22)
            b.hl = b:CreateTexture(nil, "HIGHLIGHT") b.hl:SetAllPoints()
            b.check = b:CreateTexture(nil, "OVERLAY")
            b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            b.check:SetSize(16, 16) b.check:SetPoint("LEFT", 4, 0)
            b.label = text(b, 12) b.label:SetPoint("LEFT", 24, 0) b.label:SetPoint("RIGHT", -8, 0)
            b.note = text(b, 11, "RIGHT") b.note:SetPoint("RIGHT", -8, 0)
            menu.items[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 22)
        b:SetWidth(w - 8)
        b.hl:SetColorTexture(t.highlight[1], t.highlight[2], t.highlight[3], 0.35)
        b.check:SetShown(it.checked and true or false)
        b.label:SetText(it.label)
        b.label:SetTextColor(it.isTitle and t.titleColor[1] or t.text[1], it.isTitle and t.titleColor[2] or t.text[2],
            it.isTitle and t.titleColor[3] or t.text[3], it.disabled and 0.45 or 1)
        b.note:SetText(it.note or "")
        b:SetEnabled(not (it.isTitle or it.disabled))
        b:SetScript("OnClick", function() UI:CloseMenu() if it.func then it.func() end end)
        b:Show()
    end
    for i = #items + 1, #menu.items do menu.items[i]:Hide() end
    menu:SetSize(w, #items * 22 + 8)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    menu.anchor = anchor
    menu.catcher:Show()
    menu:Show()
end
UI.GetMenu = function() return menu end

------------------------------------------------------------------------
-- Layout grid. Everything lines up on these numbers.
------------------------------------------------------------------------
local W, H = 700, 500   -- default size; the window can be resized
local MIN_W, MIN_H, MAX_W, MAX_H = 690, 460, 1300, 1000
local M = 20            -- side margin for tabs, toolbar, list and panel
local CLEAR = 42        -- keep text this far from the window edge near the corner ornaments
local BAND_H = 50       -- title band
local TABS_Y = -60
local TOOL_Y = -92
local PANEL_TOP = -124
local CTRL_H = 24
local SCROLL_W = 8
local LIST_TOP = PANEL_TOP - 6 - 18 - 4
local LIST_BOTTOM = 70  -- room for the hint line and the footer
local COL_W = { 96, 96, 104 } -- the three money columns
local function rowH() return math.floor(22 * TS() + 0.5) end
local function colW(i) return math.floor(COL_W[i] * math.max(1, TS()) + 0.5) end

-- Places the four text columns identically on rows and on the header
local function layoutColumns(parent, c1, c2, c3, c4, iconPad)
    c4:ClearAllPoints() c4:SetPoint("RIGHT", parent, "RIGHT", -8, 0) c4:SetWidth(colW(3))
    c3:ClearAllPoints() c3:SetPoint("RIGHT", c4, "LEFT", -8, 0) c3:SetWidth(colW(2))
    c2:ClearAllPoints() c2:SetPoint("RIGHT", c3, "LEFT", -8, 0) c2:SetWidth(colW(1))
    c1:ClearAllPoints() c1:SetPoint("LEFT", parent, "LEFT", iconPad, 0) c1:SetPoint("RIGHT", c2, "LEFT", -8, 0)
end

-- Themed single-line edit box (Blizzard's gold InputBoxTemplate clashes with the race styles)
local function editBox(parent, w, h, placeholder)
    local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    e:SetSize(w, h or CTRL_H)
    e:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    e:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
    e:SetTextInsets(8, 8, 0, 0)
    e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e.hint = text(e, 11)
    e.hint:SetPoint("LEFT", 8, 0)
    e.hint:SetText(placeholder or "")
    local function hint() e.hint:SetShown(e:GetText() == "" and not e:HasFocus()) end
    e:HookScript("OnEditFocusGained", hint)
    e:HookScript("OnEditFocusLost", hint)
    e:HookScript("OnTextChanged", hint)
    UI.edits = UI.edits or {}
    UI.edits[#UI.edits + 1] = e
    UI:StyleEdit(e) -- style now, or it's plain white until a theme pass reaches it
    return e
end
UI.EditBox = editBox

function UI:StyleEdit(e)
    local t = self.theme or ns.Themes.list.Default
    e:SetBackdropColor(0, 0, 0, 0.82)
    e:SetBackdropBorderColor(t.border[1], t.border[2], t.border[3], 0.7)
    e:SetTextColor(t.text[1], t.text[2], t.text[3])
    e.hint:SetTextColor(t.text[1], t.text[2], t.text[3], 0.45)
end

------------------------------------------------------------------------
-- Rows
------------------------------------------------------------------------
local CRAFT_KINDS = { recipe = true, levelbest = true, levelstep = true, best = true }
local function canSelect(e)
    return e and CRAFT_KINDS[e.kind] and e.rec and e.id and not (e.st and not e.st.known)
end

local function rowHint(e)
    if not e then return nil end
    if canSelect(e) then return ROW_HINTS.craft end
    if e.kind == "levelstep" or e.kind == "unlearned" then return ROW_HINTS.learn end
    if (e.kind == "levelhead" and e.section) or e.kind == "matgroup" then return ROW_HINTS.section end
    if e.kind == "loggroup" then return ROW_HINTS.group end
    return ROW_HINTS[e.kind]
end

local function buildRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 2)
    r.sel:SetAllPoints()
    r.sel:Hide()
    r.selEdge = r:CreateTexture(nil, "ARTWORK")
    r.selEdge:SetPoint("TOPLEFT") r.selEdge:SetPoint("BOTTOMLEFT") r.selEdge:SetWidth(3)
    r.selEdge:Hide()
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetPoint("LEFT", 6, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.iconBorder = r:CreateTexture(nil, "ARTWORK", nil, 1)
    r.iconBorder:SetTexture("Interface\\Buttons\\WHITE8X8")
    r.iconBorder:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -1, 1)
    r.iconBorder:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 1, -1)
    r.iconBorder:SetDrawLayer("ARTWORK", -1)
    r.c1 = text(r, 12)
    r.c2 = text(r, 12, "RIGHT")
    r.c3 = text(r, 12, "RIGHT")
    r.c4 = text(r, 12, "RIGHT")
    r:SetScript("OnEnter", function(self)
        if self.entry then
            UI:RowTooltip(self, self.entry)
            UI:SetHint(rowHint(self.entry))
        end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() UI:SetHint(nil) end)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, mouse) UI:RowClick(self.entry, mouse) end)
    return r
end

function UI:RowClick(e, mouse)
    if not e then return end
    if mouse == "RightButton" then
        if e.out and e.kind ~= "levelhead" and e.kind ~= "leveltrain" and e.kind ~= "gold" and e.kind ~= "matinfo" then ns.Options:EditPriceFor(e) end
        return
    end
    if IsModifiedClick("DRESSUP") then self:Preview(e) return end
    if IsModifiedClick("CHATLINK") then
        self:ItemShiftClick(e.out or (e.e and e.e.out))
        return
    end
    if e.kind == "loggroup" then
        state.expanded[e.key] = not state.expanded[e.key] or nil
        self:Refresh()
        return
    end
    if e.kind == "levelhead" and e.section then
        state.collapsed[e.section] = not state.collapsed[e.section] or nil
        self:Refresh()
        return
    end
    if e.kind == "matgroup" then
        local k = "mat:" .. e.key
        state.collapsed[k] = not state.collapsed[k] or nil
        self:Refresh()
        return
    end
    if e.kind == "mat" then state.matOpen[e.id] = not state.matOpen[e.id] or nil self:Refresh() return end
    if e.kind == "matrec" then state.matRecOpen[e.id] = not state.matRecOpen[e.id] or nil self:Refresh() return end
    if e.kind == "matneed" then self:ShowMaterial(e.id) return end
    if e.kind == "mataction" then
        if ns.Farm:Active() and ns.Farm:Active().id == e.id then ns.Farm:Stop() else ns.Farm:Start(e.id) end
        self:Refresh()
        return
    end
    if e.kind == "market" then ns.History:Show(e.id) return end
    if e.kind == "shop" then self:SearchAH(e.id) return end
    if canSelect(e) then
        local sel = state.selected
        if sel and sel.id == e.id and not IsAltKeyDown() then
            state.selected = nil
        else
            state.selected = { id = e.id, rec = e.rec }
            state.qty = 1
            if IsAltKeyDown() then state.qty = math.max(1, UI.Craftable(e.id) or 1) end
        end
        self:Refresh(true)
    end
end

------------------------------------------------------------------------
-- Remember where you were, per character
------------------------------------------------------------------------
function UI:LoadPlace()
    if not ns.char then return end
    local u = ns.char.ui or {}
    ns.char.ui = u
    u.sort, u.collapsed, u.offsets, u.lastView = u.sort or {}, u.collapsed or {}, u.offsets or {}, u.lastView or {}
    state.sort, state.collapsed, state.offsets, state.lastView = u.sort, u.collapsed, u.offsets, u.lastView
    state.tab = (u.tab and MAIN_OF[u.tab]) and u.tab or "recipes"
    state.prof = (u.prof and ns.char.professions[u.prof]) and u.prof or nil
    state.repFilter = u.repFilter or 1
    state.goldPeriod = u.goldPeriod or 1
    state.bestFilter = u.bestFilter or 1
    state.offset = state.offsets[state.tab] or 0
    state.placeChar = ns.char
end

function UI:SavePlace()
    local u = ns.char and ns.char.ui
    if not u then return end
    u.tab, u.repFilter, u.goldPeriod, u.bestFilter = state.tab, state.repFilter, state.goldPeriod, state.bestFilter
    if ns.View() == ns.char then u.prof = state.prof end
    state.offsets[state.tab] = state.offset
end

function UI:SetView(view)
    if not MAIN_OF[view] then return end
    state.offsets[state.tab] = state.offset
    state.tab = view
    state.lastView[MAIN_OF[view].key] = view
    state.offset = state.offsets[view] or 0
    self:SavePlace()
    self:Refresh()
end

------------------------------------------------------------------------
-- Main window
------------------------------------------------------------------------
function UI:Build()
    if f then return end
    if state.placeChar ~= ns.char then self:LoadPlace() end
    f = CreateFrame("Frame", "ArtisanLedgerFrame", UIParent)
    local pos = ns.cdb.window or {}
    f:SetSize(math.max(MIN_W, math.min(MAX_W, pos.w or W)), math.max(MIN_H, math.min(MAX_H, pos.h or H)))
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
    elseif f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) f:SetMaxResize(MAX_W, MAX_H) end
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        UI.docked = false
        if UI.secureOpen and not inCombat() then UI.secureOpen:Hide() end
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        local win = ns.cdb.window or {}
        win.p, win.rp, win.x, win.y = p, rp, x, y
        ns.cdb.window = win
        UI:PlaceSecureOpen()
    end)
    if pos.p then f:SetPoint(pos.p, UIParent, pos.rp, pos.x, pos.y) else f:SetPoint("CENTER") end
    f:Hide()
    tinsert(UISpecialFrames, "ArtisanLedgerFrame")
    f:HookScript("OnHide", function()
        UI:CloseMenu()
        UI:PlaceSecureOpen()
        UI:SavePlace()
        if UI.docked then UI.docked = false UI:RestorePosition() end
        if not UI.closingFromCraft and ns.Craft then ns.Craft:OnLedgerHidden() end
        UI.closingFromCraft = false
    end)

    -- HD skin: race artwork, dark glass panel behind the list, bevel edges and race corners
    ns.Skin:Decorate(f, { shadeTop = PANEL_TOP, shadeBottom = 48, shadeInset = M - 6, corner = 56 })

    -- Title band ------------------------------------------------------------
    f.band = f:CreateTexture(nil, "BORDER")
    f.band:SetPoint("TOPLEFT", 4, -4)
    f.band:SetPoint("TOPRIGHT", -4, -4)
    f.band:SetHeight(BAND_H - 4)
    f.band:SetTexture("Interface\\Buttons\\WHITE8X8")
    -- dark strip behind the footer so totals stay readable over bright paintings
    f.footShade = f:CreateTexture(nil, "BACKGROUND", nil, 2)
    f.footShade:SetPoint("BOTTOMLEFT", 4, 4)
    f.footShade:SetPoint("BOTTOMRIGHT", -4, 4)
    f.footShade:SetHeight(46)
    f.footShade:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.footShade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.7), CreateColor(0, 0, 0, 0.25))
    f.bandSheen = f:CreateTexture(nil, "BORDER", nil, 1)
    f.bandSheen:SetPoint("TOPLEFT", f.band, "TOPLEFT")
    f.bandSheen:SetPoint("TOPRIGHT", f.band, "TOPRIGHT")
    f.bandSheen:SetHeight(16)
    f.bandSheen:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.bandSheen:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.08))
    f.bandLine = f:CreateTexture(nil, "BORDER", nil, 2)
    f.bandLine:SetPoint("TOPLEFT", f.band, "BOTTOMLEFT", M, 0)
    f.bandLine:SetPoint("TOPRIGHT", f.band, "BOTTOMRIGHT", -M, 0)
    f.bandLine:SetHeight(1)

    f.title = f:CreateFontString(nil, "OVERLAY")
    f.title:SetPoint("TOPLEFT", CLEAR, -10)
    f.flavor = text(f, 10)
    f.flavor:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 2, -2)

    -- Close, Options, Help and Mini sit inside the band, clear of the corner ornament
    local function bandTip(b, title, body)
        b:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(title, 1, 1, 1)
            if body then GameTooltip:AddLine(body, 0.8, 0.8, 0.8, true) end
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    f.close = button(f, "X", CTRL_H, CTRL_H)
    f.close:SetPoint("TOPRIGHT", -CLEAR, -13)
    f.close:SetScript("OnClick", function() f:Hide() end)
    bandTip(f.close, "Close", "Escape closes it too.")
    f.opts = button(f, "Options", 76, CTRL_H)
    f.opts:SetPoint("RIGHT", f.close, "LEFT", -6, 0)
    f.opts:SetScript("OnClick", function() ns.Options:Toggle() end)
    f.help = button(f, "?", CTRL_H, CTRL_H)
    f.help:SetPoint("RIGHT", f.opts, "LEFT", -6, 0)
    f.help:SetScript("OnClick", function() UI:ToggleGuide() end)
    bandTip(f.help, "Help", "Getting started, and every mouse shortcut in one place.")
    f.miniBtn = button(f, "_", CTRL_H, CTRL_H)
    f.miniBtn:SetPoint("RIGHT", f.help, "LEFT", -6, 0)
    f.miniBtn:SetScript("OnClick", function() UI:ShowMini() end)
    bandTip(f.miniBtn, "Shrink to a mini bar", "A small bar with your session profit and the next cheap skill-up. Click Open on it to come back.")

    -- Main tabs --------------------------------------------------------------
    f.mainTabs = {}
    for _, m in ipairs(MAINS) do
        local b = button(f, m.label, 100, 26)
        b.main = m
        b:SetScript("OnClick", function() UI:SetView(state.lastView[m.key] or m.views[1]) end)
        f.mainTabs[#f.mainTabs + 1] = b
    end

    -- Toolbar: character and filter menus on the left, views and search on the right
    f.charBtn = dropdown(f, 120)
    f.charBtn:SetPoint("TOPLEFT", M, TOOL_Y)
    f.charBtn:SetScript("OnClick", function(self) UI:OpenMenu(self, UI:CharacterMenu()) end)
    bandTip(f.charBtn, "Character", "Each character has its own recipes, crafts and gold. You always start on the one you're playing.")

    f.filterBtn = dropdown(f, 156)
    f.filterBtn:SetPoint("LEFT", f.charBtn, "RIGHT", 6, 0)
    f.filterBtn:SetScript("OnClick", function(self) UI:OpenMenu(self, UI:FilterMenu()) end)
    f.profBtn = f.filterBtn

    f.search = editBox(f, 120, CTRL_H, "Search...")
    f.search:SetPoint("TOPRIGHT", -M, TOOL_Y)
    f.search:HookScript("OnTextChanged", function(self)
        state.filter = (self:GetText() or ""):lower()
        state.offset = 0
        UI:Refresh()
    end)
    f.searchHint = f.search.hint

    -- view switches for the current area (and the reputation filter on Reputation)
    f.tabs, f.segGroups = {}, {}
    for _, m in ipairs(MAINS) do
        local group = {}
        local list = (m.key == "rep" and REP_FILTERS) or (m.key == "best" and BEST_FILTERS) or m.views
        for i, v in ipairs(list) do
            local label = m.key == "rep" and (i == 1 and "Mine" or i == 2 and "Buyable" or "All")
                or m.key == "best" and v.label or VIEW_LABEL[v]
            local b = button(f, label, m.key == "best" and 88 or 74, CTRL_H)
            if m.key == "best" then
                b.bestIndex = i
                b:SetScript("OnClick", function()
                    state.bestFilter = i state.offset = 0 UI:SavePlace() UI:Refresh()
                end)
                b:HookScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                    GameTooltip:AddLine(BEST_FILTERS[i].tip, 1, 1, 1, true)
                    GameTooltip:Show()
                end)
                b:HookScript("OnLeave", function() GameTooltip:Hide() end)
            elseif m.key == "rep" then
                b.repIndex = i
                b:SetScript("OnClick", function()
                    state.repFilter = i state.offset = 0 UI:SavePlace() UI:Refresh()
                end)
                b:HookScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                    GameTooltip:AddLine(REP_FILTERS[i].label, 1, 1, 1)
                    GameTooltip:Show()
                end)
                b:HookScript("OnLeave", function() GameTooltip:Hide() end)
            else
                b.key = v
                b:SetScript("OnClick", function() UI:SetView(v) end)
                f.tabs[#f.tabs + 1] = b
            end
            group[#group + 1] = b
        end
        f.segGroups[m.key] = group
    end

    -- Column headers, laid out exactly like the rows ----------------------------
    f.header = CreateFrame("Frame", nil, f)
    f.header:SetPoint("TOPLEFT", M, PANEL_TOP - 6)
    f.header:SetHeight(18)
    f.h1 = text(f.header, 11) f.h2 = text(f.header, 11, "RIGHT")
    f.h3 = text(f.header, 11, "RIGHT") f.h4 = text(f.header, 11, "RIGHT")
    -- clickable headers: high to low, low to high, then back to the view's default order
    f.hbtn = {}
    for i, h in ipairs({ f.h1, f.h2, f.h3, f.h4 }) do
        local b = CreateFrame("Button", nil, f.header)
        b:SetPoint("TOPLEFT", h, "TOPLEFT", -4, 3)
        b:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 4, -3)
        b.arrow = b:CreateTexture(nil, "OVERLAY")
        b.arrow:SetTexture("Interface\\AddOns\\ArtisanLedger\\Media\\FX\\arrow")
        b.arrow:SetSize(9, 9)
        b.arrow:Hide()
        b.text, b.col = h, i
        b:SetScript("OnClick", function()
            if state.tab == "level" then return end
            local cur = state.sort[state.tab]
            if not cur or cur.col ~= i then state.sort[state.tab] = { col = i, asc = false }
            elseif not cur.asc then cur.asc = true
            else state.sort[state.tab] = nil end
            state.offset = 0
            UI:Refresh()
        end)
        b:SetScript("OnEnter", function(self)
            if state.tab == "level" then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("Click to sort: high to low, low to high, then back to normal", 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.hbtn[i] = b
    end
    f.headerLine = f.header:CreateTexture(nil, "ARTWORK")
    f.headerLine:SetPoint("TOPLEFT", f.header, "BOTTOMLEFT", 0, -1)
    f.headerLine:SetPoint("TOPRIGHT", f.header, "BOTTOMRIGHT", SCROLL_W + 6, -1)
    f.headerLine:SetHeight(1)

    -- List --------------------------------------------------------------------
    f.list = CreateFrame("Frame", nil, f)
    f.list:SetPoint("TOPLEFT", f.header, "BOTTOMLEFT", 0, -4)
    f.rows = {}
    f.list:EnableMouseWheel(true)
    f.list:SetScript("OnMouseWheel", function(_, delta)
        state.offset = math.max(0, math.min(state.offset - delta * 3, math.max(0, #state.data - UI.ROWS)))
        UI:Refresh(true)
    end)

    f.empty = text(f.list, 12, "CENTER")
    f.empty:SetPoint("CENTER", 0, 30)
    f.empty:SetWordWrap(true)
    f.emptyBtns = {}
    for i = 1, 4 do
        local b = button(f.list, "", 200, CTRL_H)
        b:SetPoint("TOP", f.empty, "BOTTOM", 0, -14 - (i - 1) * 30)
        b:Hide()
        f.emptyBtns[i] = b
    end

    f.scroll = CreateFrame("Slider", nil, f)
    f.scroll:SetOrientation("VERTICAL")
    f.scroll:SetPoint("TOPLEFT", f.list, "TOPRIGHT", 6, 0)
    f.scroll:SetPoint("BOTTOMLEFT", f.list, "BOTTOMRIGHT", 6, 0)
    f.scroll:SetWidth(SCROLL_W)
    f.scroll.track = f.scroll:CreateTexture(nil, "BACKGROUND")
    f.scroll.track:SetAllPoints()
    f.scroll.track:SetColorTexture(0, 0, 0, 0.4)
    f.scroll.thumb = f.scroll:CreateTexture(nil, "OVERLAY")
    f.scroll.thumb:SetSize(SCROLL_W, 34)
    f.scroll:SetThumbTexture(f.scroll.thumb)
    f.scroll:SetValueStep(1)
    f.scroll:SetObeyStepOnDrag(true)
    f.scroll:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v + 0.5)
        if v ~= state.offset then state.offset = v UI:Refresh(true) end
    end)

    -- Hint line: what you can do with the row under the mouse
    f.hint = text(f, 10)
    f.hint:SetPoint("BOTTOMLEFT", M + 4, 54)
    f.hint:SetPoint("BOTTOMRIGHT", -M - 4, 54)

    -- Footer: totals on the left, price health or scan button on the right
    f.footer = text(f, 11)
    f.footer:SetPoint("BOTTOMLEFT", CLEAR, 20)
    f.scanBtn = button(f, "Scan Auction House", 170, CTRL_H)
    f.scanBtn:SetPoint("BOTTOMRIGHT", -CLEAR, 14)
    f.scanBtn:SetScript("OnClick", function() ns.Prices:StartFullScan() end)
    f.scanBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Full auction house scan", 1, 1, 1)
        GameTooltip:AddLine("Reads every price on the auction house in one go. The game allows one every 15 minutes.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.scanBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    f.scanStatus = text(f, 11, "RIGHT")
    f.scanStatus:SetPoint("BOTTOMRIGHT", -CLEAR, 20)

    self:BuildCraftBar()
    self:BuildGuide()

    -- Resize grip -----------------------------------------------------------------
    f.grip = CreateFrame("Button", nil, f)
    f.grip:SetSize(16, 16)
    f.grip:SetPoint("BOTTOMRIGHT", -5, 5)
    f.grip:SetFrameLevel(f:GetFrameLevel() + 20)
    f.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    f.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    f.grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    f.grip:SetScript("OnMouseDown", function() UI.docked = false f:StartSizing("BOTTOMRIGHT") end)
    f.grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        local win = ns.cdb.window or {}
        local p, _, rp, x, y = f:GetPoint()
        win.p, win.rp, win.x, win.y = p, rp, x, y
        win.w, win.h = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
        ns.cdb.window = win
        if ns.Anim then ns.Anim:SetTheme(UI.themeKey) end
    end)
    f.grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Drag to resize", 1, 1, 1)
        GameTooltip:Show()
    end)
    f.grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:HookScript("OnSizeChanged", function() UI:Layout() UI:Refresh(true) UI:PlaceSecureOpen() end)

    ns.Anim:Attach(f)
    self:Layout()
    self:ApplyTheme()
end

-- Positions everything that depends on the window size or the text size
function UI:Layout()
    if not f then return end
    local w, h = f:GetWidth(), f:GetHeight()
    local gap = 6
    local tabW = (w - 2 * M - gap * (#MAINS - 1)) / #MAINS
    for i, b in ipairs(f.mainTabs) do
        b:SetSize(tabW, 26)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", M + (i - 1) * (tabW + gap), TABS_Y)
    end
    local rowW = w - 2 * M - SCROLL_W - 6
    UI.ROW_W = rowW
    f.header:SetWidth(rowW)
    local ts = TS()
    for _, hd in ipairs({ f.h1, f.h2, f.h3, f.h4 }) do setFont(hd, "Fonts\\FRIZQT__.TTF", math.floor(11 * ts + 0.5)) end
    layoutColumns(f.header, f.h1, f.h2, f.h3, f.h4, rowH() + 10)

    local rh = rowH()
    local listH = h + LIST_TOP - LIST_BOTTOM
    local n = math.max(4, math.floor(listH / rh))
    for i = 1, n do
        local r = f.rows[i]
        if not r then r = buildRow(f.list) f.rows[i] = r end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", f.list, "TOPLEFT", 0, -(i - 1) * rh)
        r:SetSize(rowW, rh)
        r.icon:SetSize(rh - 4, rh - 4)
        for _, c in ipairs({ r.c1, r.c2, r.c3, r.c4 }) do setFont(c, "Fonts\\FRIZQT__.TTF", math.floor(12 * ts + 0.5)) end
        layoutColumns(r, r.c1, r.c2, r.c3, r.c4, rh + 10)
    end
    for i = n + 1, #f.rows do f.rows[i]:Hide() f.rows[i].entry = nil end
    UI.ROWS = n
    f.list:SetSize(rowW, n * rh)
    f.empty:SetWidth(rowW - 80)
    f.footer:SetWidth(w / 2 - CLEAR + 30)
    f.scanStatus:SetWidth(w / 2 - CLEAR - 10)
    if f.guide then f.guide:SetHeight(math.max(300, n * rh + 40)) end
    self:ApplyRowColors()
end

-- Zebra stripes; detail lines get one even shade instead, so they read as part of the row above
local function stripe(r, detail)
    local t = UI.theme
    if not t then return end
    if detail then r.bg:SetColorTexture(0, 0, 0, 0.35)
    elseif (r.index or 1) % 2 == 0 then r.bg:SetColorTexture(t.rowAlt[1], t.rowAlt[2], t.rowAlt[3], t.rowAlt[4])
    else r.bg:SetColorTexture(0, 0, 0, 0) end
end
UI.Stripe = stripe

function UI:ApplyRowColors()
    local t = self.theme
    if not (f and t) then return end
    for i, r in ipairs(f.rows) do
        r.index = i
        stripe(r, r.entry and (r.entry.kind == "matinfo" or r.entry.kind == "mataction"))
        r.hl:SetColorTexture(t.highlight[1], t.highlight[2], t.highlight[3], t.highlight[4])
        r.sel:SetColorTexture(t.accent[1], t.accent[2], t.accent[3], 0.45)
        r.selEdge:SetColorTexture(t.border[1], t.border[2], t.border[3], 1)
        r.c1:SetTextColor(t.text[1], t.text[2], t.text[3])
    end
end

function UI:ApplyTheme()
    local t, key = ns.Themes:Resolve()
    self.theme, self.themeKey = t, key
    if not f then
        if ns.Anim then ns.Anim:SetTheme(key) end
        return
    end
    local br, ac = t.border, t.accent
    f:SetScale(ns.db.settings.uiScale or 1)
    ns.Skin:Apply(f, t, key)
    if ns.Anim then ns.Anim:SetTheme(key) end
    f.band:SetGradient("VERTICAL",
        CreateColor(ac[1] * 0.35, ac[2] * 0.35, ac[3] * 0.35, 0.55),
        CreateColor(ac[1] * 0.8, ac[2] * 0.8, ac[3] * 0.8, 0.70))
    setFont(f.title, t.font, t.titleSize, "OUTLINE")
    f.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    f.title:SetText(t.title)
    f.flavor:SetText(t.flavor or "")
    f.flavor:SetTextColor(t.text[1], t.text[2], t.text[3], 0.75)
    for _, h in ipairs({ f.h1, f.h2, f.h3, f.h4 }) do h:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3]) end
    f.hint:SetTextColor(t.text[1], t.text[2], t.text[3], 0.8)
    f.scroll.thumb:SetColorTexture(br[1], br[2], br[3], 0.9)
    f.bandLine:SetColorTexture(br[1], br[2], br[3], 0.6)
    f.headerLine:SetColorTexture(br[1], br[2], br[3], 0.35)
    for _, b in ipairs({ f.charBtn, f.filterBtn }) do b.arrow:SetVertexColor(t.titleColor[1], t.titleColor[2], t.titleColor[3]) end
    self:Layout()
    for _, b in ipairs(self.buttons or {}) do self:StyleButton(b) end
    for _, e in ipairs(self.edits or {}) do self:StyleEdit(e) end
    self:StyleGuide()
    if self.mini then self:StyleMini() end
    if self.farmBar then self:StyleFarmBar() end
    if ns.Options and ns.Options.ApplyTheme then ns.Options:ApplyTheme() end
    if ns.History and ns.History.ApplyTheme then ns.History:ApplyTheme() end
    if ns.Minimap and ns.Minimap.Update then ns.Minimap:Update() end
    self:Refresh()
end

------------------------------------------------------------------------
-- Menus for the toolbar
------------------------------------------------------------------------
local function profLabel(p, short)
    if not p then return "All professions" end
    local s = p.name or "?"
    if p.skill then s = s .. " " .. p.skill .. (short and "" or ("/" .. (p.max or "?"))) end
    return s
end

function UI:CharacterMenu()
    local list = {}
    for _, c in pairs(ns.db.characters) do
        if c.name and (next(c.professions or {}) or (c.log and #c.log > 0) or c.gold) then list[#list + 1] = c end
    end
    table.sort(list, function(a, b)
        if a == ns.char then return true end
        if b == ns.char then return false end
        return (a.name or "") < (b.name or "")
    end)
    local items = { { label = "Show the ledger of", isTitle = true } }
    local cur = ns.View()
    for _, c in ipairs(list) do
        local profs = {}
        for _, p in pairs(c.professions or {}) do profs[#profs + 1] = p.name end
        table.sort(profs)
        items[#items + 1] = {
            label = (c.name or "?") .. (c == ns.char and " (you)" or ""),
            note = "|cff9a9a9a" .. (table.concat(profs, ", "):gsub("(%a%a%a)%a+", "%1")) .. "|r",
            checked = c == cur,
            func = function() UI:SelectCharacter(c) end,
        }
    end
    return items
end

function UI:SelectCharacter(c)
    ns.viewChar = (c ~= ns.char) and c or nil
    state.prof, state.offset, state.selected = nil, 0, nil
    if ns.View() == ns.char then state.prof = ns.char.ui and ns.char.ui.prof end
    self:Refresh()
end

function UI:FilterMenu()
    local items = {}
    if state.tab == "best" then
        items[1] = { label = "All my professions", checked = not state.bestProf,
            func = function() state.bestProf = nil state.offset = 0 UI:Refresh() end }
        local ids = {}
        for id in pairs(ns.char.professions) do ids[#ids + 1] = id end
        table.sort(ids, function(a, b) return (ns.char.professions[a].name or "") < (ns.char.professions[b].name or "") end)
        for _, id in ipairs(ids) do
            local p = ns.char.professions[id]
            items[#items + 1] = { label = p.name or "?", checked = state.bestProf == id,
                func = function() state.bestProf = id state.offset = 0 UI:Refresh() end }
        end
        return items
    end
    if state.tab == "gold" then
        items[1] = { label = "Show gold for", isTitle = true }
        for i, p in ipairs(ns.Gold.PERIODS) do
            items[#items + 1] = { label = p.label, checked = state.goldPeriod == i,
                func = function() state.goldPeriod = i state.offset = 0 UI:SavePlace() UI:Refresh() end }
        end
        return items
    end
    items[1] = { label = "All professions", checked = not state.prof,
        func = function() UI:SelectProfession(nil) end }
    local ids = {}
    for id in pairs(ns.View().professions) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b) return (ns.View().professions[a].name or "") < (ns.View().professions[b].name or "") end)
    for _, id in ipairs(ids) do
        local p = ns.View().professions[id]
        items[#items + 1] = { label = p.name or "?", note = p.skill and ("|cff9a9a9a" .. p.skill .. "/" .. (p.max or "?") .. "|r") or nil,
            checked = state.prof == id, func = function() UI:SelectProfession(id) end }
    end
    return items
end

function UI:SelectProfession(id)
    state.prof, state.offset = id, 0
    self:SavePlace()
    self:Refresh()
end

------------------------------------------------------------------------
-- Data for each view
------------------------------------------------------------------------
local function matches(name)
    return state.filter == "" or (name and name:lower():find(state.filter, 1, true))
end

local function profOK(rec)
    return not state.prof or (rec and rec.prof == state.prof)
end

-- Sort keys per view and column (nil values always sort last)
local REP_PRICE = function(it) local e = it.e return e.favor and (1e9 + e.favor) or e.gold end
local REP_STATUS = { buy = 1, need = 2, known = 3, notmine = 4, side = 5 }
local SORT_KEYS = {
    log = {
        function(it) return it.e.n end, function(it) return it.e.cost end,
        function(it) return it.e.value end, function(it) return it.e.profit end },
    recipes = {
        function(it) return it.rec.n end, function(it) return it.est and it.est.cost end,
        function(it) return it.est and it.est.value end, function(it) return it.est and it.est.profit end },
    unlearned = {
        function(it) return it.rec.n end, function(it) return it.srcLabel end,
        function(it) return it.est and it.est.cost end, function(it) return it.est and it.est.profit end },
    rep = {
        function(it) return it.e.makes end, function(it) return it.e.st end, REP_PRICE,
        function(it)
            local e = it.e
            local need = type(e.needs and e.needs.rep) == "number" and e.needs.rep or 0
            return (REP_STATUS[e.status] or 9) * 1e6 + need
        end },
    market = {
        function(it) return it.name end, function(it) return it.now end,
        function(it) return it.avg end, function(it) return it.change end },
    bags = {
        function(it) return it.name end, function(it) return it.vendor end,
        function(it) return it.ah end, function(it) return it.de end },
    gold = {
        function(it) return it.name end, function(it) return it.e end,
        function(it) return it.s end, function(it) return it.net end },
    best = {
        function(it) return it.rec.n end, function(it) return it.can end,
        function(it) return it.est.profit end, function(it) return it.margin end },
    mats = {
        function(it) return it.name end, function(it) return it.have end,
        function(it) return it.price end, function(it) return it.info.label end },
    matrecipes = {
        function(it) return it.rec.n end, function(it) return it.can end,
        function(it) return it.est and it.est.cost end, function(it) return it.missing end },
}

local function applySort(view, data)
    local sort = state.sort[view]
    local keys = SORT_KEYS[view]
    if not (sort and keys and keys[sort.col]) then return end
    local key, asc = keys[sort.col], sort.asc
    local cache = {}
    for _, it in ipairs(data) do
        local v = key(it)
        if type(v) == "string" then v = v:lower() end
        cache[it] = v
    end
    table.sort(data, function(a, b)
        local va, vb = cache[a], cache[b]
        if va == nil and vb == nil then return false end
        if va == nil then return false end
        if vb == nil then return true end
        if va == vb then return false end
        if asc then return va < vb else return va > vb end
    end)
end

local function byProfitThenName(a, b)
    local pa = a.est and a.est.profit
    local pb = b.est and b.est.profit
    if pa and pb then if pa ~= pb then return pa > pb end
    elseif pa then return true
    elseif pb then return false end
    return (a.rec.n or "") < (b.rec.n or "")
end

local function addNum(a, b) if a and b then return a + b end return a or b end

-- Repeated crafts of the same recipe within ten minutes of each other become one group
local GROUP_GAP = 600
local function logGroups()
    local log = ns.View().log or {}
    local groups, cur = {}, nil
    for i = #log, 1, -1 do
        local e = log[i]
        local rec = ns.db.recipes[e.id]
        if matches(e.n) and profOK(rec) then
            if cur and cur.id == e.id and math.abs((cur.lastT or 0) - (e.t or 0)) <= GROUP_GAP then
                local g = cur.e
                cur.children[#cur.children + 1] = e
                cur.lastT = e.t
                g.cost, g.value, g.profit = addNum(g.cost, e.cost), addNum(g.value, e.value), addNum(g.profit, e.profit)
                g.qty = (g.qty or 1) + (e.qty or 1)
                g.missing = g.missing or e.missing or (e.cost == nil) or (e.value == nil)
                g.first = e.t
            else
                cur = { kind = "log", id = e.id, rec = rec, out = e.out, children = { e }, lastT = e.t,
                    e = { n = e.n, t = e.t, first = e.t, out = e.out, id = e.id, cost = e.cost, value = e.value,
                        profit = e.profit, qty = e.qty or 1, missing = e.missing, src = e.src } }
                groups[#groups + 1] = cur
            end
        end
    end
    for _, g in ipairs(groups) do
        if #g.children > 1 then
            g.kind = "loggroup"
            g.key = (g.children[#g.children].t or 0) .. ":" .. (g.id or 0)
        else
            g.e = g.children[1]
        end
    end
    return groups
end

local function levelData(data)
    local who = ns.View()
    local profID = state.prof
    if not profID or not who.professions[profID] or (who.professions[profID].skill or 0) >= 300 then
        profID = (ns.Recipes.currentProfession and who.professions[ns.Recipes.currentProfession]) and ns.Recipes.currentProfession or nil
        if not profID then
            for id, pr in pairs(who.professions) do
                if pr.name and ns.Leveling.ROUTES[pr.name] and (pr.skill or 0) < 300 then profID = id break end
            end
        end
    end
    local p = profID and who.professions[profID]
    state.levelProf = profID
    state.levelTotal, state.shopTotal = nil, nil
    if not (p and (p.skill or 0) < 300) then return data end

    local function head(section, label, note)
        local folded = state.collapsed[section]
        data[#data + 1] = { kind = "levelhead", section = section, folded = folded,
            text = (folded and "+ " or "- ") .. label .. (note and ("  |cff9a9a9a" .. note .. "|r") or "") }
        return not folded
    end

    local knownNames = {}
    for id in pairs(p.known or {}) do local r = ns.db.recipes[id] if r then knownNames[ns.Sources.Norm(r.n)] = true end end

    if head("now", "Cheapest skill-ups right now", ("%s %d, colours from your last scan"):format(p.name or "?", p.skill or 0)) then
        local best = ns.Leveling:BestNow(profID, p)
        local shown = 0
        for i = 1, #best do
            local b = best[i]
            if shown < 6 and matches(b.rec.n) then
                shown = shown + 1
                data[#data + 1] = { kind = "levelbest", id = b.id, rec = b.rec, out = b.rec.out, b = b }
            end
        end
        if #best == 0 then
            data[#data + 1] = { kind = "levelnote", text = "No recipe gives skill-ups yet. Open your " .. (p.name or "profession") .. " window once so I can read your recipe colours." }
        end
    end

    local steps, total, complete = ns.Leveling:Route(profID, p.name, p.skill or 0, knownNames)
    if not steps then
        data[#data + 1] = { kind = "levelnote", text = "There's no ready-made route for " .. (p.name or "this profession") .. "." }
        return data
    end
    state.levelTotal, state.levelComplete = total, complete
    if head("route", "Route to 300", "computed from Forever's game data, priced with your prices") then
        for _, st in ipairs(steps) do
            if st.train then
                data[#data + 1] = { kind = "leveltrain", st = st }
            elseif matches(st.name) then
                data[#data + 1] = { kind = "levelstep", st = st, id = st.id, rec = st.rec, out = st.rec and st.rec.out }
            end
        end
    end

    local list, shopTotal, shopComplete, unknown = ns.Leveling:Shopping(steps)
    state.shopTotal, state.shopComplete = shopTotal, shopComplete
    local toBuy = 0
    for _, s in ipairs(list) do if s.buy > 0 then toBuy = toBuy + 1 end end
    local bankNote = ns.Bank:Known() and "counts your bags and bank" or "counts your bags; visit your bank once to include it"
    if head("shop", "Shopping list (" .. toBuy .. " to buy)", bankNote) then
        for _, s in ipairs(list) do
            local name = ns.ItemInfo(s.id) or ("Item " .. s.id)
            if matches(name) then data[#data + 1] = { kind = "shop", id = s.id, out = s.id, s = s, name = name } end
        end
        if unknown > 0 then
            data[#data + 1] = { kind = "levelnote", text = unknown .. " step(s) use recipes I haven't seen yet, so their materials aren't counted." }
        end
    end
    return data
end

-- Materials used by your known recipes (selected profession, or all of them)
local function materialUsage()
    local use, order = {}, {}
    for _, u in ipairs(ns.Recipes:Known(state.prof)) do
        for _, r in ipairs(u.rec.r or {}) do
            local m = use[r.id]
            if not m then m = { id = r.id, recipes = {} } use[r.id] = m order[#order + 1] = m end
            m.recipes[#m.recipes + 1] = u.rec
        end
    end
    return order
end

local function matRow(id)
    local name, _, quality, icon = ns.ItemInfo(id)
    name = name or ("Item " .. id)
    local info = ns.Materials:Info(id, name)
    local unit = ns.Prices:ReagentCost(id)
    return { kind = "mat", id = id, out = id, name = name, icon = icon, quality = quality, info = info,
        have = ns.Bank:Have(id), price = unit }
end

local HOW_COLOR = {
    SKIN = "|cffd6a36b", SCALE = "|cffd6a36b", MINE = "|cffb8c4d0", GEM = "|cffb8c4d0", BAR = "|cffb8c4d0",
    HERB = "|cff7fd36b", CLOTH = "|cffe8dcc0", CRAFT = "|cffffd100", DE = "|cffc08cff", ELEM = "|cff6fc8ff",
    DROP = "|cffff9a6a", FISH = "|cff6fc8ff", MEAT = "|cffff9a6a", VENDOR = "|cffffffff",
}
UI.HOW_COLOR = HOW_COLOR

local function namesOf(recipes, max)
    local names, seen = {}, {}
    for _, r in ipairs(recipes) do
        if r.n and not seen[r.n] then seen[r.n] = true names[#names + 1] = r.n end
    end
    table.sort(names)
    local shown = {}
    for i = 1, math.min(max, #names) do shown[i] = names[i] end
    local s = table.concat(shown, ", ")
    if #names > max then s = s .. (" (+%d more)"):format(#names - max) end
    return s, #names
end

-- Detail lines under an opened material
local function matDetails(data, m, uses)
    local info = m.info
    local function line(txt) data[#data + 1] = { kind = "matinfo", text = txt } end
    if info.where then
        line("|cffffd100Get it:|r " .. (HOW_COLOR[info.how] or "") .. info.label .. "|r  " .. info.where)
    else
        line("|cffffd100Get it:|r |cff9a9a9aNo farming data yet. Check the auction house, or loot it once and I'll remember where.|r")
    end
    if info.detail and info.detail ~= "" then line("|cff9a9a9a" .. info.detail .. "|r") end
    if #info.yours > 0 then
        local parts = {}
        for i = 1, math.min(3, #info.yours) do parts[i] = info.yours[i][1] .. " (" .. info.yours[i][2] .. ")" end
        line("|cffffd100You've looted it in:|r " .. table.concat(parts, ", "))
    end
    if uses then line("|cffffd100Used in:|r " .. (namesOf(uses, 4))) end
    local best = ns.Farm:BestZones(m.id)
    if #best > 0 then
        local parts = {}
        for i = 1, math.min(3, #best) do parts[i] = ("%s %d/hour"):format(best[i].zone, math.floor(best[i].perHour + 0.5)) end
        line("|cffffd100Your best farms:|r " .. table.concat(parts, ", "))
    end
    local maps = ns.Farm:KnownMaps(m.id)
    if #maps > 0 then
        local parts = {}
        for i = 1, math.min(3, #maps) do
            local mi = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(maps[i][1])
            parts[i] = ((mi and mi.name) or ("map " .. maps[i][1])) .. " (" .. maps[i][2] .. " spots)"
        end
        line("|cffffd100Routes ready:|r " .. table.concat(parts, ", "))
    end
    local run = ns.Farm:Active()
    local farming = run and run.id == m.id
    data[#data + 1] = { kind = "mataction", id = m.id,
        text = farming and "|cffff9933[ Stop farming ]|r  |cff9a9a9a" .. run.count .. " looted so far|r"
            or ns.Good("[ Start farming this ]") .. "  |cff9a9a9acounts your loot per hour and plots a loop through the spots you know|r" }
end

local function matsData()
    local data, groups = {}, {}
    for _, u in ipairs(materialUsage()) do
        local m = matRow(u.id)
        m.uses = u.recipes
        local hit = matches(m.name) or (m.info.where and matches(m.info.where))
        if not hit then for _, r in ipairs(u.recipes) do if matches(r.n) then hit = true break end end end
        if hit then
            local g = m.info.group or "Unknown"
            groups[g] = groups[g] or {}
            table.insert(groups[g], m)
        end
    end
    for _, g in ipairs(ns.Materials.GROUP_ORDER) do
        local list = groups[g]
        if list then
            table.sort(list, function(a, b) return a.name < b.name end)
            applySort("mats", list)
            local folded = state.collapsed["mat:" .. g]
            data[#data + 1] = { kind = "matgroup", key = g, folded = folded, count = #list }
            if not folded then
                for _, m in ipairs(list) do
                    data[#data + 1] = m
                    if state.matOpen[m.id] or (state.filter ~= "" and #list <= 3) then matDetails(data, m, m.uses) end
                end
            end
        end
    end
    return data
end

local function matRecipesData()
    local data = {}
    for _, u in ipairs(ns.Recipes:Known(state.prof)) do
        local rec = u.rec
        if rec.r and #rec.r > 0 then
            local hitRecipe = matches(rec.n)
            local mats, hitMat, missing = {}, false, 0
            for _, r in ipairs(rec.r) do
                local name = ns.ItemInfo(r.id) or ("Item " .. r.id)
                if state.filter ~= "" and matches(name) then hitMat = true end
                local have = ns.Bank:Have(r.id)
                if have < r.q then missing = missing + 1 end
                mats[#mats + 1] = { id = r.id, q = r.q, name = name, have = have }
            end
            if hitRecipe or hitMat then
                data[#data + 1] = { kind = "matrec", id = u.id, rec = rec, out = rec.out, mats = mats,
                    est = ns.Recipes:Estimate(u.id), can = UI.CraftableWithBank(rec) or 0, missing = missing,
                    autoOpen = hitMat }
            end
        end
    end
    table.sort(data, function(a, b) return (a.rec.n or "") < (b.rec.n or "") end)
    applySort("matrecipes", data)
    local out = {}
    for _, it in ipairs(data) do
        out[#out + 1] = it
        if state.matRecOpen[it.id] or it.autoOpen then
            for _, m in ipairs(it.mats) do
                local info = ns.Materials:Info(m.id, m.name)
                out[#out + 1] = { kind = "matneed", id = m.id, out = m.id, q = m.q, have = m.have, name = m.name,
                    info = info, price = ns.Prices:ReagentCost(m.id) }
            end
        end
    end
    return out
end

function UI:ShowMaterial(itemID)
    state.matOpen[itemID] = true
    state.collapsed["mat:" .. ((ns.Materials:Info(itemID).group) or "Unknown")] = nil
    if f and f.search:GetText() ~= "" then f.search:SetText("") state.filter = "" end
    self:SetView("mats")
    for i, it in ipairs(state.data) do
        if it.kind == "mat" and it.id == itemID then
            state.offset = math.max(0, i - 2)
            self:Refresh(true)
            break
        end
    end
end

-- Best to make: always the character you're playing, never an alt you're looking at
local function bestData()
    local data = {}
    local saved = ns.viewChar
    ns.viewChar = nil
    local known = ns.Recipes:Known(state.bestProf)
    ns.viewChar = saved
    local mode = BEST_FILTERS[state.bestFilter or 1].key
    local total, seen = 0, {}
    for _, u in ipairs(known) do
        local rec = u.rec
        local est = rec.out and ns.Recipes:Estimate(u.id)
        if est and est.profit and est.profit > 0 and est.cost and not seen[rec.out] and matches(rec.n) then
            local can = UI.CraftableWithBank(rec) or 0
            if mode ~= "ready" or can > 0 then
                seen[rec.out] = true
                local margin = est.cost > 0 and est.profit / est.cost or nil
                data[#data + 1] = { kind = "best", id = u.id, rec = rec, out = rec.out, est = est, can = can,
                    margin = margin, profName = u.profName }
                total = total + est.profit * can
            end
        end
    end
    table.sort(data, function(a, b)
        if mode == "margin" then
            if (a.margin or 0) ~= (b.margin or 0) then return (a.margin or 0) > (b.margin or 0) end
        elseif mode == "ready" then
            local ta, tb = a.est.profit * a.can, b.est.profit * b.can
            if ta ~= tb then return ta > tb end
        end
        if a.est.profit ~= b.est.profit then return a.est.profit > b.est.profit end
        return (a.rec.n or "") < (b.rec.n or "")
    end)
    applySort("best", data)
    state.bestTotal = total
    return data
end

local function buildData(view)
    view = view or state.tab
    local data = {}
    if view == "log" then
        data = logGroups()
    elseif view == "recipes" then
        local history = ns.Tracker:ByRecipe()
        for _, u in ipairs(ns.Recipes:Known(state.prof)) do
            if matches(u.rec.n) then
                data[#data + 1] = { kind = "recipe", id = u.id, rec = u.rec, out = u.rec.out,
                    est = ns.Recipes:Estimate(u.id), hist = history[u.id] }
            end
        end
        table.sort(data, byProfitThenName)
    elseif view == "rep" then
        local mode = REP_FILTERS[state.repFilter].key
        local profName = state.prof and ns.View().professions[state.prof] and ns.View().professions[state.prof].name
        for _, e in ipairs(ns.Rep:Evaluate()) do
            local show
            if mode == "all" then show = e.status ~= "side"
            elseif mode == "buy" then show = e.status == "buy"
            else show = e.status == "buy" or e.status == "need" end
            if show and profName and ns.RepData.professions[e.prof] ~= profName then show = false end
            if show and not (matches(e.makes) or matches(ns.Rep:FactionName(e.fac))) then show = false end
            if show then
                local rec = e.recipeID and ns.db.recipes[e.recipeID]
                data[#data + 1] = { kind = "rep", e = e, rec = rec, out = rec and rec.out,
                    est = e.recipeID and ns.Recipes:Estimate(e.recipeID) or nil, order = REP_STATUS[e.status] or 9 }
            end
        end
        table.sort(data, function(a, b)
            if a.order ~= b.order then return a.order < b.order end
            if (a.e.skill or 999) ~= (b.e.skill or 999) then return (a.e.skill or 999) < (b.e.skill or 999) end
            return a.e.makes < b.e.makes
        end)
    elseif view == "level" then
        return levelData(data)
    elseif view == "best" then
        return bestData()
    elseif view == "mats" then
        return matsData()
    elseif view == "matrecipes" then
        return matRecipesData()
    elseif view == "gold" then
        local period = ns.Gold.PERIODS[state.goldPeriod].key
        local t = ns.Gold:Totals(ns.View(), period)
        data[#data + 1] = { kind = "gold", total = true, name = "Total", e = t.earned, s = t.spent, net = t.earned - t.spent }
        for _, c in ipairs(ns.Gold.CATEGORIES) do
            local v = t[c.key]
            if v and (v.e > 0 or v.s > 0) and matches(c.label) then
                data[#data + 1] = { kind = "gold", name = c.label, e = v.e, s = v.s, net = v.e - v.s }
            end
        end
        if #data == 1 and data[1].e == 0 and data[1].s == 0 then wipe(data) end
    elseif view == "bags" then
        for _, c in ipairs(ns.Disenchant:ScanBags()) do
            local name, _, _, icon = ns.ItemInfo(c.itemID)
            c.kind, c.name, c.icon, c.out = "bags", name or ("Item " .. c.itemID), icon, c.itemID
            if matches(c.name) then data[#data + 1] = c end
        end
        table.sort(data, function(a, b)
            local va, vb = a[a.best] or 0, b[b.best] or 0
            if va ~= vb then return va > vb end
            return a.name < b.name
        end)
    elseif view == "market" then
        for id in pairs(ns.db.prices.history) do
            local name, _, _, icon = ns.ItemInfo(id)
            name = name or ("Item " .. id)
            if matches(name) then
                local now, avg, change, days = ns.Prices:Trend(id)
                if now then
                    data[#data + 1] = { kind = "market", id = id, out = id, name = name, icon = icon,
                        now = now, avg = avg, change = change, days = days }
                end
            end
        end
        -- default: biggest movers first
        table.sort(data, function(a, b)
            local ca, cb = a.change and math.abs(a.change), b.change and math.abs(b.change)
            if ca and cb and ca ~= cb then return ca > cb end
            if ca and not cb then return true end
            if cb and not ca then return false end
            return a.name < b.name
        end)
    else
        for _, u in ipairs(ns.Recipes:Unlearned(state.prof)) do
            local label = ns.Sources:For(u.rec)
            if matches(u.rec.n) or (u.rec.src and matches(u.rec.src)) or (label and matches(label)) then
                data[#data + 1] = { kind = "unlearned", id = u.id, rec = u.rec, out = u.rec.out,
                    est = ns.Recipes:Estimate(u.id), profName = u.profName, srcLabel = label }
            end
        end
        table.sort(data, byProfitThenName)
    end
    applySort(view, data)
    if view == "gold" then
        for i, it in ipairs(data) do
            if it.total then table.remove(data, i) table.insert(data, 1, it) break end
        end
    end
    if view == "log" then
        -- open groups show each craft underneath
        local out = {}
        for _, it in ipairs(data) do
            out[#out + 1] = it
            if it.kind == "loggroup" and state.expanded[it.key] then
                for _, c in ipairs(it.children) do
                    out[#out + 1] = { kind = "log", e = c, rec = it.rec, out = c.out, child = true }
                end
            end
        end
        data = out
    end
    return data
end
UI.BuildData = buildData

------------------------------------------------------------------------
-- Rows
------------------------------------------------------------------------
local function ago(t, bare)
    local d = time() - (t or 0)
    local s
    if d < 60 then return bare and "moments" or "just now" end
    if d < 3600 then s = math.floor(d / 60) .. "m"
    elseif d < 86400 then s = math.floor(d / 3600) .. "h"
    else s = math.floor(d / 86400) .. "d" end
    return bare and s or (s .. " ago")
end
UI.Ago = ago

local function money(v) return ns.Money(v, false, true) end
local function netText(v)
    if v == nil then return ns.Money(nil) end
    if v < 0 then return ns.Good("+" .. ns.Money(-v, true, true)) end
    return ns.Money(v, false, true)
end

local function setIconBorder(r, quality)
    local qc = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if qc and quality >= 2 then
        r.iconBorder:SetVertexColor(qc.r, qc.g, qc.b, 0.9)
        r.iconBorder:Show()
    else
        r.iconBorder:Hide()
    end
end

-- Detail lines use the whole row width
local function setWide(r, wide)
    if (r.isWide or false) == wide then return end
    r.isWide = wide
    if wide then
        r.c1:ClearAllPoints()
        r.c1:SetPoint("LEFT", r, "LEFT", rowH() + 10, 0)
        r.c1:SetPoint("RIGHT", r, "RIGHT", -8, 0)
    else
        layoutColumns(r, r.c1, r.c2, r.c3, r.c4, rowH() + 10)
    end
end

local GROUP_ICON = {
    ["Leather and hides"] = "Interface\\Icons\\INV_Misc_LeatherScrap_08", ["Cloth"] = "Interface\\Icons\\INV_Fabric_Silk_02",
    ["Herbs"] = "Interface\\Icons\\INV_Misc_Herb_07", ["Ore, stone and gems"] = "Interface\\Icons\\INV_Ore_Mithril_02",
    ["Metal bars"] = "Interface\\Icons\\INV_Ingot_06", ["Elemental"] = "Interface\\Icons\\INV_Elemental_Primal_Fire",
    ["Enchanting"] = "Interface\\Icons\\INV_Enchant_DustDream", ["Fish and meat"] = "Interface\\Icons\\INV_Misc_Fish_02",
    ["Other drops"] = "Interface\\Icons\\INV_Misc_Bag_10", ["Crafted materials"] = "Interface\\Icons\\Trade_BlackSmithing",
    ["Vendor supplies"] = "Interface\\Icons\\INV_Fabric_Linen_02", ["Unknown"] = "Interface\\Icons\\INV_Misc_QuestionMark",
}

local function fillMaterialRow(r, item)
    if item.kind == "matgroup" then
        r.iconBorder:Hide()
        r.icon:SetTexture(GROUP_ICON[item.key] or GROUP_ICON.Unknown)
        r.c1:SetText("|cffd9a441" .. (item.folded and "+ " or "- ") .. item.key .. "|r  |cff9a9a9a" .. item.count .. "|r")
        r.c2:SetText("") r.c3:SetText("") r.c4:SetText("")
        return true
    end
    if item.kind == "matinfo" or item.kind == "mataction" then
        setWide(r, true)
        r.icon:Hide() r.iconBorder:Hide()
        r.c1:SetText("    " .. item.text)
        r.c2:SetText("") r.c3:SetText("") r.c4:SetText("")
        return true
    end
    if item.kind == "mat" or item.kind == "matneed" then
        local name = item.name
        local open = item.kind == "mat" and state.matOpen[item.id]
        if item.kind == "matneed" then
            r.icon:SetSize(rowH() - 8, rowH() - 8)
            name = "    " .. name .. " |cffaaaaaax" .. item.q .. "|r"
            local enough = item.have >= item.q
            r.c2:SetText((enough and ns.GoodHex() or "|cffff9933") .. item.have .. "|r |cff9a9a9a/ " .. item.q .. "|r")
        else
            name = "|cff9a9a9a" .. (open and "- " or "+ ") .. "|r" .. name .. "  |cff9a9a9a" .. #(item.uses or {}) .. " recipe" .. (#(item.uses or {}) == 1 and "" or "s") .. "|r"
            r.c2:SetText(item.have > 0 and ("|cffffffff" .. item.have .. "|r") or "|cff6f6f6fnone|r")
        end
        r.c1:SetText(name)
        r.c3:SetText(ns.Money(item.price, false, true))
        local info = item.info
        r.c4:SetText((HOW_COLOR[info.how] or "|cff9a9a9a") .. info.label .. "|r")
        return true
    end
    if item.kind == "best" then
        local name = item.rec.n or "?"
        if not state.bestProf and item.profName then name = name .. " |cff888888(" .. item.profName .. ")|r" end
        r.c1:SetText(name)
        r.c2:SetText(item.can > 0 and ns.Good("x" .. item.can) or "|cff6f6f6fnone|r")
        r.c3:SetText(ns.Profit(item.est.profit, true))
        r.c4:SetText(item.margin and ((item.margin >= 0.5 and ns.GoodHex() or "|cffffffff") .. math.floor(item.margin * 100 + 0.5) .. "%|r") or "")
        if item.est.stale then r.c3:SetAlpha(0.55) r.c4:SetAlpha(0.55) end
        return true
    end
    if item.kind == "matrec" then
        local open = state.matRecOpen[item.id] or item.autoOpen
        r.c1:SetText("|cffd9a441" .. (open and "- " or "+ ") .. "|r" .. (item.rec.n or "?") .. "  |cff9a9a9a" .. #item.mats .. " materials|r")
        r.c2:SetText(item.can > 0 and ns.Good("make " .. item.can) or "|cff9a9a9amake 0|r")
        r.c3:SetText(ns.Money(item.est and item.est.cost, false, true))
        r.c4:SetText(item.missing == 0 and ns.Good("all here") or ("|cffff9933" .. item.missing .. " missing|r"))
        return true
    end
end

local function fillRow(r, item)
    r.entry = item
    setWide(r, false)
    stripe(r, item.kind == "matinfo" or item.kind == "mataction")
    r.icon:SetSize(rowH() - 4, rowH() - 4)
    local rec = item.rec
    local _, _, quality, icon = nil, nil, nil, nil
    if item.out then _, _, quality, icon = ns.ItemInfo(item.out) end
    r.icon:SetTexture(icon or (rec and rec.icon) or 134400)
    r.icon:Show()
    setIconBorder(r, quality)
    r.c2:SetAlpha(1) r.c3:SetAlpha(1) r.c4:SetAlpha(1)
    local sel = state.selected
    local isSel = sel and canSelect(item) and sel.id == item.id
    r.sel:SetShown(isSel and true or false)
    r.selEdge:SetShown(isSel and true or false)

    if fillMaterialRow(r, item) then
        if item.kind == "mat" or item.kind == "matneed" then setIconBorder(r, item.quality or select(3, ns.ItemInfo(item.id))) end
        r:Show()
        return
    end

    if item.kind == "rep" then
        local e = item.e
        if not rec then
            r.icon:SetTexture(e.isCert and "Interface\\Icons\\INV_Misc_Note_01" or "Interface\\Icons\\INV_Scroll_03")
        end
        local short = ns.Rep:FactionName(e.fac):gsub(" Clan Centaur", ""):gsub("Durotar Supply and Logistics", "Durotar Supply"):gsub("Azeroth Commerce Authority", "Commerce Auth.")
        r.c1:SetText(e.makes .. " |cff888888" .. short .. "|r")
        r.c2:SetText(ns.Rep:StandingText(e.st))
        r.c3:SetText(ns.Rep:CostText(e))
        r.c4:SetText(ns.Rep:StatusText(e))
        r:Show()
        return
    end

    if item.kind == "levelhead" or item.kind == "leveltrain" or item.kind == "levelnote" then
        r.iconBorder:Hide()
        if item.kind == "leveltrain" then
            r.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
            r.c1:SetText(("|cffffd100Train %s|r |cff9a9a9abefore skill %d|r"):format(item.st.rank, item.st.before))
        elseif item.kind == "levelnote" then
            r.icon:Hide()
            r.c1:SetText("|cff9a9a9a" .. item.text .. "|r")
        else
            r.icon:SetTexture(item.section == "shop" and "Interface\\Icons\\INV_Misc_Bag_10"
                or item.section == "route" and "Interface\\Icons\\INV_Misc_Map_01" or "Interface\\Icons\\INV_Misc_Note_02")
            r.c1:SetText("|cffd9a441" .. item.text .. "|r")
        end
        r.c2:SetText("") r.c3:SetText("") r.c4:SetText("")
        r:Show()
        return
    end
    if item.kind == "levelbest" then
        local b = item.b
        r.c1:SetText((ns.Leveling.COLOR[b.diff] or "") .. b.rec.n .. "|r")
        r.c2:SetText(math.floor(b.chance * 100) .. "%")
        r.c3:SetText(netText(b.net))
        r.c4:SetText(netText(b.perPoint))
        r:Show()
        return
    end
    if item.kind == "levelstep" then
        local st = item.st
        local name = ("%d-%d  %s"):format(st.from, st.to, st.name)
        if st.current then name = "|cffffd100> " .. name .. "|r" end
        if not st.known then name = name .. " |cffff9933(learn first)|r" end
        r.c1:SetText(name)
        r.c2:SetText("x" .. st.crafts)
        r.c3:SetText(netText(st.net))
        r.c4:SetText(netText(st.cost))
        r:Show()
        return
    end
    if item.kind == "shop" then
        local s = item.s
        local name = item.name .. "  |cff9a9a9ahave " .. s.have .. " of " .. s.need .. "|r"
        r.c1:SetText(name)
        r.c2:SetText(s.buy > 0 and ("buy " .. s.buy) or ns.Good("done"))
        r.c3:SetText(money(s.unit))
        r.c4:SetText(s.buy > 0 and money(s.cost) or "")
        if s.buy == 0 then r.c3:SetAlpha(0.5) end
        r:Show()
        return
    end

    if item.kind == "gold" then
        r.iconBorder:Hide()
        r.icon:SetTexture(item.total and "Interface\\Icons\\INV_Misc_Coin_01" or "Interface\\Icons\\INV_Misc_Coin_03")
        r.c1:SetText(item.total and ("|cffffd100" .. item.name .. "|r") or item.name)
        r.c2:SetText(item.e > 0 and ns.Good(ns.Money(item.e, true, true)) or ns.Money(nil))
        r.c3:SetText(item.s > 0 and ns.Bad(ns.Money(item.s, true, true)) or ns.Money(nil))
        r.c4:SetText(ns.Profit(item.net, true))
        r:Show()
        return
    end

    if item.kind == "bags" then
        r.icon:SetTexture(item.icon or 134400)
        setIconBorder(r, item.quality)
        local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[item.quality or 1]
        local name = (qc and qc.hex or "|cffffffff") .. item.name .. "|r"
        if item.count and item.count > 1 then name = name .. " |cffaaaaaax" .. item.count .. "|r" end
        name = name .. "  " .. ns.Good(ns.Disenchant.LABEL[item.best])
        r.c1:SetText(name)
        local function cell(k, txt)
            if not item[k] then return txt or ns.Money(nil) end
            local m = ns.Money(item[k], true, true)
            if k == "de" and item.deMissing then m = "~" .. m end
            if k == item.best then return ns.Good(m) end
            return "|cff9a9a9a" .. m .. "|r"
        end
        r.c2:SetText(cell("vendor"))
        r.c3:SetText(cell("ah", item.bound and "|cff777777soulbound|r" or nil))
        r.c4:SetText(cell("de"))
        r:Show()
        return
    end

    if item.kind == "market" then
        r.icon:SetTexture(item.icon or 134400)
        r.c1:SetText(item.name .. " |cff888888(" .. (item.days or 0) .. " days)|r")
        r.c2:SetText(money(item.now))
        r.c3:SetText(money(item.avg))
        r.c4:SetText(ns.Change(item.change))
        r:Show()
        return
    end

    if item.kind == "log" or item.kind == "loggroup" then
        local e = item.e
        local name = e.n or "?"
        if item.kind == "loggroup" then
            local open = state.expanded[item.key]
            name = "|cffd9a441" .. (open and "- " or "+ ") .. "|r" .. name .. " |cffaaaaaax" .. #item.children .. "|r"
        elseif item.child then
            r.icon:Hide()
            name = "      |cff9a9a9a" .. date("%H:%M", e.t or 0) .. "|r  " .. name
        end
        if item.kind ~= "loggroup" and e.qty and e.qty ~= 1 then name = name .. " |cffaaaaaa(" .. e.qty .. " made)|r" end
        r.c1:SetText(name)
        r.c2:SetText(money(e.cost))
        r.c3:SetText(money(e.value))
        r.c4:SetText(ns.Profit(e.profit, true) .. (e.missing and " |cffff9933*|r" or ""))
        r:Show()
        return
    end

    local est = item.est or {}
    local name = rec.n or "?"
    if item.kind == "recipe" and ns.Recipes.currentProfession == rec.prof then
        local n = UI.Craftable(item.id)
        if n and n > 0 then name = name .. " " .. ns.Good("x" .. n) end
    end
    if item.kind == "unlearned" and item.profName and not state.prof then
        name = name .. " |cff888888(" .. item.profName .. ")|r"
    end
    r.c1:SetText(name)
    if item.kind == "unlearned" then
        local label, kind = item.srcLabel, select(2, ns.Sources:For(rec))
        local color = (kind == "unknown") and "|cff777777" or (kind == "rep") and "|cff80c8ff" or "|cffe8e0c0"
        r.c2:SetText(color .. (label or "\226\128\148") .. "|r")
        r.c3:SetText(money(est.cost))
        r.c4:SetText(ns.Profit(est.profit, true))
        if est.stale then r.c3:SetAlpha(0.55) r.c4:SetAlpha(0.55) end
        r:Show()
        return
    end
    r.c2:SetText(money(est.cost))
    local v = est.value
    r.c3:SetText((v and v > 0) and money(v) or (est.valueSource == "service" and "|cff888888service|r" or ns.Money(nil)))
    r.c4:SetText(ns.Profit(est.profit, true))
    -- old auction prices fade, so you can see at a glance which numbers to trust
    if est.stale then r.c2:SetAlpha(0.55) r.c3:SetAlpha(0.55) r.c4:SetAlpha(0.55) end
    r:Show()
end

------------------------------------------------------------------------
-- Refresh
------------------------------------------------------------------------
local HEADERS = {
    log = { "Craft", "Cost", "Value", "Profit / loss" },
    recipes = { "Known recipe", "Cost now", "Value now", "Per craft" },
    rep = { "Reputation recipe", "Needs", "Price", "Status" },
    level = { "Leveling plan", "Chance / count", "Per craft", "Per point / total" },
    gold = { "Where your gold went", "Earned", "Spent", "Net" },
    bags = { "Bag item (best choice highlighted)", "Vendor", "Auction", "Disenchant" },
    market = { "Item (click for chart)", "Now", "7-day avg", "Change" },
    unlearned = { "Recipe you don't know yet", "Learn from", "Cost now", "If learned" },
    mats = { "Material", "You have", "Price each", "How to get" },
    best = { "Recipe", "You can make", "Profit each", "Margin" },
    matrecipes = { "Recipe and its materials", "Have / need", "Price each", "How to get" },
}

function UI:SetHint(txt)
    if not f then return end
    f.hint:SetText(txt or TIPS[state.tab] or "")
end

function UI:PriceHealth()
    if ns.Prices:IsScanning() then return "|cffffd100" .. (ns.Prices.scanStatus or "Scanning the auction house...") .. "|r" end
    local last = ns.db.lastFullScan or 0
    if last == 0 then
        if next(ns.db.prices.ah) then return "|cffffd100Some auction prices; a full scan fills the gaps|r" end
        return "|cffff9933No auction prices yet: scan at the AH|r"
    end
    local age = time() - last
    if age < 86400 then return ns.Good("Prices fresh") .. " |cff9a9a9a(scanned " .. ago(last) .. ")|r" end
    if age < (ns.db.settings.maxPriceAgeDays or 7) * 86400 then return "|cffffd100Prices " .. ago(last, true) .. " old|r" end
    return "|cffff9933Prices " .. ago(last, true) .. " old: rescan at the AH|r"
end

local SEARCH_VIEWS = { "recipes", "unlearned", "mats", "rep", "log", "market", "bags" }

function UI:Refresh(keepData)
    self:UpdateMini()
    if not f or not f:IsShown() or not ns.char then return end
    if state.placeChar ~= ns.char then self:LoadPlace() end
    if not keepData then state.data = buildData() end
    local data = state.data
    local main = MAIN_OF[state.tab]

    for _, b in ipairs(f.mainTabs) do b.selected = (b.main == main) UI:StyleButton(b) end
    -- view switches: only the current area's, right-aligned before the search box
    local prev
    for key, group in pairs(f.segGroups) do
        local show = key == main.key and (#group > 1 or key == "best")
        for i = #group, 1, -1 do
            local b = group[i]
            b:SetShown(show)
            if show then
                b.selected = (b.key and b.key == state.tab) or (b.repIndex and b.repIndex == state.repFilter)
                    or (b.bestIndex and b.bestIndex == state.bestFilter)
                UI:StyleButton(b)
                b:ClearAllPoints()
                if not prev then b:SetPoint("RIGHT", f.search, "LEFT", -10, 0) else b:SetPoint("RIGHT", prev, "LEFT", -2, 0) end
                prev = b
            end
        end
    end
    -- character and filter menus
    local who = ns.View()
    f.charBtn.label:SetText((who == ns.char and "" or "|cffffd100") .. (who.name or "You") .. (who == ns.char and "" or "|r"))
    local showFilter = state.tab ~= "bags" and state.tab ~= "market"
    f.filterBtn:SetShown(showFilter)
    -- Best to make is always about the character you're on
    f.charBtn:SetShown(state.tab ~= "best")
    f.filterBtn:ClearAllPoints()
    if state.tab == "best" then f.filterBtn:SetPoint("TOPLEFT", M, TOOL_Y)
    else f.filterBtn:SetPoint("LEFT", f.charBtn, "RIGHT", 6, 0) end
    if state.tab == "gold" then
        f.filterBtn.label:SetText(ns.Gold.PERIODS[state.goldPeriod].label)
    elseif state.tab == "best" then
        local p = state.bestProf and ns.char.professions[state.bestProf]
        f.filterBtn.label:SetText(profLabel(p, true))
    elseif state.tab == "level" then
        local lp = state.levelProf and who.professions[state.levelProf]
        f.filterBtn.label:SetText(lp and profLabel(lp, true) or "Pick a profession")
    else
        local p = state.prof and who.professions[state.prof]
        f.filterBtn.label:SetText(profLabel(p, true))
    end

    local hd = HEADERS[state.tab] or HEADERS.unlearned
    f.h1:SetText(hd[1]) f.h2:SetText(hd[2]) f.h3:SetText(hd[3]) f.h4:SetText(hd[4])
    local sort = state.sort[state.tab]
    for i, b in ipairs(f.hbtn) do
        local h = b.text
        if sort and sort.col == i and state.tab ~= "level" then
            b.arrow:ClearAllPoints()
            local w = h:GetStringWidth() or 0
            if i == 1 then b.arrow:SetPoint("LEFT", h, "LEFT", w + 5, 0)
            else b.arrow:SetPoint("RIGHT", h, "RIGHT", -(w + 5), 0) end
            if sort.asc then b.arrow:SetTexCoord(0, 1, 0, 1) else b.arrow:SetTexCoord(0, 1, 1, 0) end
            local c = (self.theme or ns.Themes.list.Default).titleColor
            b.arrow:SetVertexColor(c[1], c[2], c[3])
            b.arrow:Show()
        else
            b.arrow:Hide()
        end
    end

    -- the footer's right side shows what matters for the view
    local footRight
    if state.tab == "bags" then
        local total = 0
        for _, it in ipairs(data) do total = total + (it[it.best] or 0) end
        footRight = "Bags at best value: " .. ns.Money(total, false, true)
    elseif state.tab == "level" and state.levelTotal then
        local t = state.levelTotal
        footRight = "To 300: " .. (t < 0 and ns.Good("+" .. ns.Money(-t, true, true)) or ns.Money(t, false, true))
            .. (state.levelComplete and "" or " |cff9a9a9a+?|r")
        if state.shopTotal and state.shopTotal > 0 then footRight = footRight .. "   Shopping: " .. ns.Money(state.shopTotal, false, true) end
    elseif state.tab == "best" and state.bestTotal and state.bestTotal > 0 then
        footRight = "Make all you can: " .. ns.Profit(state.bestTotal, true)
    elseif state.tab == "rep" then
        local fv = ns.Rep.favor
        footRight = "Merchant's Favor: |cffffffff" .. (fv and ns.Rep.FmtNum(fv) or "?") .. "|r"
    end

    local ROWS = UI.ROWS
    local maxOff = math.max(0, #data - ROWS)
    state.offset = math.min(state.offset, maxOff)
    f.scroll:SetMinMaxValues(0, maxOff)
    f.scroll:SetValue(state.offset)
    f.scroll:SetShown(maxOff > 0)

    for i = 1, ROWS do
        local item = data[state.offset + i]
        if item then fillRow(f.rows[i], item) else f.rows[i]:Hide() f.rows[i].entry = nil end
    end

    self:UpdateEmpty(#data == 0)
    self:SetHint(nil)

    -- Footer
    local s, tot = ns.session, who.totals or { crafts = 0, cost = 0, value = 0 }
    if who ~= ns.char then
        f.footer:SetText(("|cffaaaaaa%s|r   All time %s |cff888888(%d)|r"):format(
            who.name or "?", ns.Profit(tot.value - tot.cost, true), tot.crafts))
    else
        f.footer:SetText(("Session %s |cff888888(%d)|r    All time %s |cff888888(%d)|r"):format(
            ns.Profit(s.value - s.cost, true), s.crafts, ns.Profit(tot.value - tot.cost, true), tot.crafts))
    end
    local ahOpen = ns.Prices:IsAHOpen() and not footRight
    f.scanBtn:SetShown(ahOpen)
    f.scanStatus:SetShown(not ahOpen)
    f.scanStatus:SetText(footRight or self:PriceHealth())
    self:UpdateCraftBar()
    self:UpdateGuide()
end

-- Empty list: say why, and offer a way forward
function UI:UpdateEmpty(isEmpty)
    for _, b in ipairs(f.emptyBtns) do b:Hide() end
    if not isEmpty then f.empty:Hide() return end
    local msg
    local view = state.tab
    if state.filter ~= "" then
        msg = ("Nothing called \"%s\" in %s."):format(f.search:GetText() or state.filter, VIEW_LABEL[view] or "this view")
        local n = 0
        for _, v in ipairs(SEARCH_VIEWS) do
            if v ~= view and n < 3 then
                local found = #buildData(v)
                if found > 0 then
                    n = n + 1
                    local b = f.emptyBtns[n]
                    b.label:SetText(("Found %d in %s: %s"):format(found, MAIN_OF[v].label, VIEW_LABEL[v]))
                    b:SetScript("OnClick", function() UI:SetView(v) end)
                    b:Show()
                end
            end
        end
        local b = f.emptyBtns[n + 1]
        b.label:SetText("Clear the search")
        b:SetScript("OnClick", function() f.search:SetText("") f.search:ClearFocus() end)
        b:Show()
    elseif view == "best" then
        if (state.bestFilter or 1) == 2 then
            msg = "Nothing profitable you have the materials for right now.\nTry Most profit to see what's worth gathering for."
        elseif next(ns.db.prices.ah) == nil then
            msg = "I need auction prices to know what sells.\nScan the auction house once and this fills in."
        else
            msg = "Nothing you know makes a profit at today's prices.\nPrices change: scan again later, or check To learn for recipes worth getting."
        end
    elseif view == "log" then
        msg = "No crafts booked yet.\nCraft something and its profit or loss shows up here and in chat."
    elseif next(ns.View().professions) == nil then
        msg = "I don't know your professions yet.\nOpen each of your profession windows once and I'll read your recipes."
    elseif view == "unlearned" then
        msg = "Nothing left to learn here. Nice work!"
    elseif view == "level" then
        msg = "All your professions are at 300, or I haven't seen the one you want yet.\nOpen its window once, then pick it from the menu on the left."
    elseif view == "gold" then
        msg = "No gold has moved in this period yet.\nEverything you earn or spend is tracked from now on, by where it happened."
    elseif view == "bags" then
        msg = "Nothing sellable in your bags right now."
    elseif view == "market" then
        msg = "No price history yet.\nEach time you scan the auction house (or search for an item there), I save today's price for your recipes' materials and products."
    elseif view == "rep" then
        msg = "No reputation recipes match this filter."
        local b = f.emptyBtns[1]
        b.label:SetText("Show everything")
        b:SetScript("OnClick", function() state.repFilter = 3 UI:SavePlace() UI:Refresh() end)
        b:Show()
    else
        msg = "Nothing here yet."
    end
    f.empty:SetText(msg)
    f.empty:Show()
end

------------------------------------------------------------------------
-- Crafting from the ledger: pick a recipe, choose how many, press Craft
------------------------------------------------------------------------
-- How many you can craft right now with what's in your bags. The game's answer comes from
-- GetCraftableCount: recipe info lost its numAvailable field in 10.0, which Forever is built on,
-- so reading it always gave 0 and the Craft buttons never thought you could make anything.
local function craftable(recipeID)
    local T = C_TradeSkillUI
    if not (T and recipeID) then return nil end
    local ok, info = pcall(T.GetRecipeInfo, recipeID)
    if ok and info and info.learned == false then return 0 end
    if T.GetCraftableCount then
        local ok2, n = pcall(T.GetCraftableCount, recipeID)
        if ok2 and type(n) == "number" then return n end
    end
    if ok and info and type(info.numAvailable) == "number" then return info.numAvailable end
    -- last resort: count the materials in your bags ourselves
    local rec = ns.db.recipes[recipeID]
    if not (rec and rec.r and #rec.r > 0) then return nil end
    local n
    for _, r in ipairs(rec.r) do
        local can = math.floor(ns.Bank:Bags(r.id) / math.max(1, r.q))
        n = n and math.min(n, can) or can
    end
    return n
end
UI.Craftable = craftable

-- How many you could make with your bags and bank together
function UI.CraftableWithBank(rec)
    if not (rec and rec.r and #rec.r > 0) then return nil end
    local n
    for _, r in ipairs(rec.r) do
        local can = math.floor(ns.Bank:Have(r.id) / math.max(1, r.q))
        n = n and math.min(n, can) or can
    end
    return n
end

function UI:BuildCraftBar()
    local bar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    bar:SetPoint("BOTTOMLEFT", CLEAR, 11)
    bar:SetPoint("BOTTOMRIGHT", -CLEAR, 11)
    bar:SetHeight(30)
    bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    bar:SetFrameLevel(f:GetFrameLevel() + 10)
    bar.icon = bar:CreateTexture(nil, "ARTWORK")
    bar.icon:SetSize(22, 22) bar.icon:SetPoint("LEFT", 5, 0)
    bar.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    bar.close = button(bar, "x", 22, 22)
    bar.close:SetPoint("RIGHT", -4, 0)
    bar.close:SetScript("OnClick", function() state.selected = nil UI:Refresh(true) end)
    bar.go = button(bar, "Craft", 104, 22)
    bar.go:SetPoint("RIGHT", bar.close, "LEFT", -6, 0)
    bar.go:SetScript("OnClick", function() UI:CraftSelected() end)
    bar.go:HookScript("OnEnter", function(self)
        local sel = state.selected
        if not sel then return end
        local est = ns.Recipes:Estimate(sel.id) or {}
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(sel.rec.n .. " x" .. state.qty, 1, 1, 1)
        GameTooltip:AddDoubleLine("Reagents", est.cost and ns.Money(est.cost * state.qty) or "?", 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Expected profit", est.profit and ns.Profit(est.profit * state.qty) or "?", 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:Show()
    end)
    bar.go:HookScript("OnLeave", function() GameTooltip:Hide() end)
    bar.max = button(bar, "Max", 40, 22)
    bar.max:SetPoint("RIGHT", bar.go, "LEFT", -6, 0)
    bar.max:SetScript("OnClick", function() state.qty = math.max(1, craftable(state.selected.id) or 1) UI:UpdateCraftBar() end)
    bar.plus = button(bar, "+", 22, 22)
    bar.plus:SetPoint("RIGHT", bar.max, "LEFT", -6, 0)
    bar.plus:SetScript("OnClick", function() state.qty = state.qty + (IsShiftKeyDown() and 5 or 1) UI:UpdateCraftBar() end)
    bar.qty = editBox(bar, 40, 22, "1")
    bar.qty:SetPoint("RIGHT", bar.plus, "LEFT", -2, 0)
    bar.qty:SetNumeric(true)
    bar.qty:SetMaxLetters(3)
    bar.qty:SetJustifyH("CENTER")
    bar.qty:SetTextInsets(2, 2, 0, 0)
    bar.qty:SetScript("OnEnterPressed", function(self) self:ClearFocus() UI:CraftSelected() end)
    bar.qty:SetScript("OnEditFocusLost", function(self)
        state.qty = math.max(1, tonumber(self:GetText()) or 1)
        UI:UpdateCraftBar()
    end)
    bar.minus = button(bar, "-", 22, 22)
    bar.minus:SetPoint("RIGHT", bar.qty, "LEFT", -2, 0)
    bar.minus:SetScript("OnClick", function() state.qty = math.max(1, state.qty - (IsShiftKeyDown() and 5 or 1)) UI:UpdateCraftBar() end)
    bar.name = text(bar, 12)
    bar.name:SetPoint("LEFT", bar.icon, "RIGHT", 8, 6)
    bar.name:SetPoint("RIGHT", bar.minus, "LEFT", -8, 0)
    bar.info = text(bar, 10)
    bar.info:SetPoint("LEFT", bar.icon, "RIGHT", 8, -7)
    bar.info:SetPoint("RIGHT", bar.minus, "LEFT", -8, 0)
    bar:Hide()
    f.craftBar = bar
end

function UI:UpdateCraftBar()
    local bar = f and f.craftBar
    if not bar then return end
    local sel = state.selected
    local t = self.theme or ns.Themes.list.Default
    if not sel or not sel.rec then
        bar:Hide()
        f.footer:Show()
        self:PlaceSecureOpen()
        return
    end
    bar:SetBackdropColor(0.02, 0.02, 0.03, 0.94)
    bar:SetBackdropBorderColor(t.border[1], t.border[2], t.border[3], 0.9)
    bar:Show()
    f.footer:Hide() f.scanBtn:Hide() f.scanStatus:Hide()
    local rec = sel.rec
    local who = ns.char.professions[rec.prof]
    local profName = who and who.name or "profession"
    local open = ns.Recipes.currentProfession == rec.prof
    local n = open and craftable(sel.id) or nil
    bar.icon:SetTexture((rec.out and select(4, ns.ItemInfo(rec.out))) or rec.icon or 134400)
    bar.name:SetText(rec.n or "?")
    local withBank = UI.CraftableWithBank(rec)
    local info
    if not rec.out then
        info = "|cff9a9a9aEnchants go onto an item, so they're cast from the " .. profName .. " window.|r"
    elseif not open then
        info = "|cff9a9a9aOpen " .. profName .. " from your spellbook, then press Craft here or in its window.|r"
        if withBank then info = info .. " |cff9a9a9aYou have materials for " .. withBank .. " (bags and bank).|r" end
    elseif n and n > 0 then
        info = ns.Good("You can make " .. n .. " now")
        if withBank and withBank > n then info = info .. " |cff9a9a9a(" .. withBank .. " with your bank)|r" end
    else
        info = ns.Bad("Missing materials")
        if withBank and withBank > 0 then info = info .. " |cff9a9a9a(enough in your bank for " .. withBank .. ")|r" end
    end
    bar.info:SetText(info)
    local maxN = (n and n > 0) and n or 999
    state.qty = math.max(1, math.min(state.qty or 1, maxN))
    if not bar.qty:HasFocus() then bar.qty:SetText(tostring(state.qty)) end
    local canCraft = rec.out and open and n and n > 0
    for _, b in ipairs({ bar.minus, bar.plus, bar.max }) do setDisabled(b, not canCraft) end
    bar.qty:SetShown(rec.out and true or false)
    bar.minus:SetShown(rec.out and true or false) bar.plus:SetShown(rec.out and true or false) bar.max:SetShown(rec.out and true or false)
    if not open then
        -- addons aren't allowed to open a profession window, so just say how
        bar.go.label:SetText("Open " .. profName)
        setDisabled(bar.go, true)
    elseif not rec.out then
        bar.go.label:SetText("Show recipe")
        setDisabled(bar.go, false)
    else
        bar.go.label:SetText("Craft " .. state.qty)
        setDisabled(bar.go, not canCraft)
    end
    self:PlaceSecureOpen()
end

-- (No more invisible "open profession" button: the ledger never puts anything over Blizzard's window.)
function UI:PlaceSecureOpen() end

function UI:CraftSelected()
    local sel = state.selected
    if not sel then return end
    self:Craft({ rec = sel.rec, id = sel.id }, state.qty)
end

-- count: a number, or true for "all you can"
function UI:Craft(item, count)
    local rec, id = item.rec, item.id
    if not (rec and id and C_TradeSkillUI) then return end
    local profName = ns.char.professions[rec.prof] and ns.char.professions[rec.prof].name or "profession"
    local open = ns.Recipes.currentProfession == rec.prof and C_TradeSkillUI.IsTradeSkillReady and C_TradeSkillUI.IsTradeSkillReady()
    if not rec.out then
        -- enchants and the like go onto an item: cast it, then the game asks which item
        if not open then
            ns.Print("Open " .. profName .. " first, then press Enchant.")
        elseif (UI.SelectInBlizzard(id) or true) and pcall(C_TradeSkillUI.CraftRecipe, id, 1, nil, 0, nil, false) then
            ns.Print("Now click the item to put " .. (rec.n or "it") .. " on.")
        else
            ns.Print("The game didn't let the ledger cast " .. (rec.n or "that") .. ".")
        end
        return
    end
    if not open then
        if inCombat() then
            ns.Print("The game doesn't let addons open " .. profName .. " during combat. Try again after the fight.")
        else
            ns.Print("Open " .. profName .. " from your spellbook first, then press Craft.")
        end
        return
    end
    local n = craftable(id) or 0
    if n < 1 then
        ns.Print("You don't have the materials for " .. rec.n .. " in your bags.")
        return
    end
    local qty = (count == true) and n or math.max(1, math.min(tonumber(count) or 1, n))
    local function go() UI:DoCraft(id, qty, rec, profName) end
    -- big batches get a second look
    local est = ns.Recipes:Estimate(id) or {}
    local limit = ns.db.settings.confirmCraft or 0
    if limit > 0 and est.cost and est.cost * qty >= limit and ns.Options and ns.Options.Confirm then
        ns.Options:Confirm(("Craft %d x %s?\n\nMaterials worth about %s.\nExpected %s: %s"):format(
            qty, rec.n, ns.Money(est.cost * qty), (est.profit or 0) >= 0 and "profit" or "loss",
            est.profit and ns.Profit(est.profit * qty) or "unknown"), go)
    else
        go()
    end
end

------------------------------------------------------------------------
-- The craft call itself, the way Skillet does it on Forever:
--   1. select the recipe in Blizzard's (hidden) crafting window first
--   2. CraftRecipe(id, count, no reagent table, recipe level 0, no order, no concentration)
-- Then watch for 2 seconds: if the cast doesn't start, say what the game said instead of nothing.
------------------------------------------------------------------------
local watch -- { id, name, t }

local function selectInBlizzard(id)
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local list = page and page.RecipeList
    local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
    if not (list and ok and info) then return false end
    pcall(function()
        if EventRegistry and EventRegistry.TriggerEvent then
            EventRegistry:TriggerEvent("ProfessionsRecipeListMixin.Event.OnRecipeSelected", info, list)
        end
        if list.SelectRecipe then list:SelectRecipe(info, true) end
    end)
    return true
end
UI.SelectInBlizzard = selectInBlizzard

function UI:DoCraft(id, qty, rec, profName)
    selectInBlizzard(id)
    watch = { id = id, name = rec and rec.n or "that", t = GetTime() }
    local ok, err = pcall(C_TradeSkillUI.CraftRecipe, id, qty, nil, 0, nil, false)
    if not ok then
        watch = nil
        ns.Print("The game refused the craft: " .. tostring(err))
        return
    end
    C_Timer.After(2, function()
        if watch and watch.id == id and GetTime() - watch.t >= 1.5 then
            watch = nil
            ns.Print("The game didn't start crafting " .. (rec and rec.n or "that") .. " and gave no reason. Try once from the "
                .. (profName or "profession") .. " window (Blizzard window button) and tell me if that works.")
        end
    end)
end

-- the cast started: all good
ns.On("UNIT_SPELLCAST_SENT", function(unit) if unit == "player" then watch = nil end end)
ns.On("UNIT_SPELLCAST_START", function(unit) if unit == "player" then watch = nil end end)
-- the game said no (red text): repeat it, tied to the craft
ns.On("UI_ERROR_MESSAGE", function(_, msg)
    if watch and GetTime() - watch.t < 2 and ns.Readable(msg) then
        ns.Print("Couldn't craft " .. watch.name .. ": " .. tostring(msg))
        watch = nil
    end
end)
ns.On("ADDON_ACTION_BLOCKED", function(addon, func)
    if watch and GetTime() - watch.t < 2 then
        ns.Print("The game blocked the ledger from crafting (" .. tostring(func) .. " from " .. tostring(addon) .. ").")
        watch = nil
    end
end)
ns.On("ADDON_ACTION_FORBIDDEN", function(addon, func)
    if watch and GetTime() - watch.t < 2 then
        ns.Print("The game doesn't let addons call " .. tostring(func) .. " (" .. tostring(addon) .. ").")
        watch = nil
    end
end)

------------------------------------------------------------------------
-- Auction house search from the shopping list
------------------------------------------------------------------------
-- Shift-click on any item in the addon, the way the rest of the game does it:
-- typing in chat -> the link goes into your message; auction house open -> search for it there;
-- otherwise -> link it in chat. Returns true if it did something.
function UI:ItemShiftClick(itemID)
    if not itemID then return false end
    local _, link = ns.ItemInfo(itemID)
    local typing = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if typing and link then ChatEdit_InsertLink(link) return true end
    if ns.Prices:IsAHOpen() then self:SearchAH(itemID) return true end
    if link then ChatEdit_InsertLink(link) return true end
    return false
end

function UI:SearchAH(itemID)
    local name = ns.ItemInfo(itemID)
    if not name then
        -- details not loaded yet: search by the item itself, then fill the box once the name arrives
        if ns.Prices:IsAHOpen() and C_AuctionHouse and C_AuctionHouse.SendSearchQuery and C_AuctionHouse.MakeItemKey then
            pcall(C_AuctionHouse.SendSearchQuery, C_AuctionHouse.MakeItemKey(itemID), {}, false)
        end
        C_Timer.After(0.5, function() if ns.ItemInfo(itemID) and ns.Prices:IsAHOpen() then UI:SearchAH(itemID) end end)
        return
    end
    if not ns.Prices:IsAHOpen() then
        ns.Print("Open the auction house, then click " .. name .. " in the shopping list to search for it.")
        return
    end
    local bar = AuctionHouseFrame and AuctionHouseFrame.SearchBar
    local ok = bar and bar.SearchBox and pcall(function()
        bar.SearchBox:SetText(name)
        bar:StartSearch()
    end)
    if not ok and C_AuctionHouse and C_AuctionHouse.SendSearchQuery and C_AuctionHouse.MakeItemKey then
        ok = pcall(C_AuctionHouse.SendSearchQuery, C_AuctionHouse.MakeItemKey(itemID), {}, false)
    end
    if not ok then ns.Print("Search the auction house for: " .. name) end
end

------------------------------------------------------------------------
-- Getting started + help, shown over the list
------------------------------------------------------------------------
function UI:GuideSteps()
    local c = ns.char
    local profs = {}
    for _, p in pairs(c.professions or {}) do profs[#profs + 1] = p.name end
    table.sort(profs)
    return {
        { done = #profs > 0, title = "Open each of your profession windows",
            detail = #profs > 0 and ("Seen so far: " .. table.concat(profs, ", ") .. ". Open any others once too.")
                or "I read your recipes from them. Just open and close each one." },
        { done = (ns.db.lastFullScan or 0) > 0, title = "Scan the auction house",
            detail = "At any auctioneer, press Scan Auction House at the bottom of this window. Takes a few seconds." },
        { done = next(ns.db.prices.vendor) ~= nil, title = "Visit a trade goods vendor",
            detail = "Just open their shop. I note the price of thread, vials and other vendor materials." },
        { done = #(c.log or {}) > 0, title = "Craft something",
            detail = "Its profit or loss shows up in chat and under Money > Crafts." },
    }
end

function UI:BuildGuide()
    local g = CreateFrame("Frame", nil, f, "BackdropTemplate")
    g:SetPoint("TOPLEFT", f.header, "TOPLEFT", -4, 2)
    g:SetPoint("RIGHT", f.header, "RIGHT", SCROLL_W + 10, 0)
    g:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    g:SetFrameLevel(f:GetFrameLevel() + 12)
    g:EnableMouse(true)
    g.title = text(g, 14)
    g.title:SetPoint("TOPLEFT", 16, -12)
    g.progress = text(g, 11, "RIGHT")
    g.progress:SetPoint("TOPRIGHT", -16, -14)
    g.lines = {}
    for i = 1, 4 do
        local l = {}
        l.icon = g:CreateTexture(nil, "ARTWORK")
        l.icon:SetSize(16, 16)
        l.icon:SetPoint("TOPLEFT", 18, -40 - (i - 1) * 34)
        l.title = text(g, 12)
        l.title:SetPoint("TOPLEFT", l.icon, "TOPRIGHT", 8, 1)
        l.detail = text(g, 10)
        l.detail:SetPoint("TOPLEFT", l.title, "BOTTOMLEFT", 0, -3)
        l.detail:SetPoint("RIGHT", g, "RIGHT", -16, 0)
        g.lines[i] = l
    end
    g.keysTitle = text(g, 12)
    g.keysTitle:SetPoint("TOPLEFT", 18, -40 - 4 * 34 - 2)
    g.keysTitle:SetText("Mouse shortcuts")
    g.keys = text(g, 10)
    g.keys:SetPoint("TOPLEFT", g.keysTitle, "BOTTOMLEFT", 0, -5)
    g.keys:SetPoint("RIGHT", g, "RIGHT", -16, 0)
    g.keys:SetWordWrap(true)
    g.keys:SetJustifyV("TOP")
    g.keys:SetSpacing(3)
    g.keys:SetText(table.concat({
        K("Click") .. " a recipe to get it ready to craft, then press Craft at the bottom.",
        K("Ctrl-click") .. " to see gear on your character.   " .. K("Right-click") .. " to set your own price.   " .. K("Shift-click") .. " to link in chat.",
        K("Drag the corner") .. " to resize.   The " .. K("_") .. " button shrinks the ledger to a mini bar.",
    }, "\n"))
    g.hide = button(g, "Got it", 110, 24)
    g.hide:SetPoint("BOTTOMRIGHT", -14, 12)
    g.hide:SetScript("OnClick", function()
        ns.db.guideHidden = true
        state.guideForced = nil
        UI:UpdateGuide()
    end)
    g.note = text(g, 10)
    g.note:SetPoint("BOTTOMLEFT", 16, 18)
    g.note:SetText("|cff9a9a9aOpen this again any time with the ? button at the top.|r")
    g:Hide()
    f.guide = g
end

function UI:StyleGuide()
    local g = f and f.guide
    if not g then return end
    local t = self.theme or ns.Themes.list.Default
    g:SetBackdropColor(0.02, 0.02, 0.03, 0.95)
    g:SetBackdropBorderColor(t.border[1], t.border[2], t.border[3], 0.8)
    setFont(g.title, t.font, 16, "OUTLINE")
    g.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    g.keysTitle:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
end

function UI:ToggleGuide()
    if f.guide:IsShown() then
        state.guideForced = nil
        ns.db.guideHidden = true
    else
        state.guideForced = true
    end
    self:UpdateGuide()
end

function UI:UpdateGuide()
    local g = f and f.guide
    if not g then return end
    local steps = self:GuideSteps()
    local done = 0
    for _, s in ipairs(steps) do if s.done then done = done + 1 end end
    local show = state.guideForced or (not ns.db.guideHidden and done < #steps and ns.View() == ns.char)
    g:SetShown(show and true or false)
    if not show then return end
    g.title:SetText(done == #steps and "You're all set" or "Getting started")
    g.progress:SetText(("|cff9a9a9a%d of %d done|r"):format(done, #steps))
    for i, s in ipairs(steps) do
        local l = g.lines[i]
        l.icon:SetTexture(s.done and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-Waiting")
        l.title:SetText(s.done and ("|cff9a9a9a" .. s.title .. "|r") or s.title)
        l.detail:SetText("|cff9a9a9a" .. s.detail .. "|r")
    end
end

------------------------------------------------------------------------
-- Mini bar
------------------------------------------------------------------------
function UI:BuildMini()
    if self.mini then return end
    local m = CreateFrame("Frame", "ArtisanLedgerMini", UIParent)
    m:SetSize(310, 50)
    m:SetFrameStrata("MEDIUM")
    m:SetClampedToScreen(true)
    m:SetMovable(true)
    m:EnableMouse(true)
    m:RegisterForDrag("LeftButton")
    m:SetScript("OnDragStart", m.StartMoving)
    m:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        ns.cdb.miniPos = { p = p, rp = rp, x = x, y = y }
    end)
    local pos = ns.cdb.miniPos
    if pos and pos.p then m:SetPoint(pos.p, UIParent, pos.rp, pos.x, pos.y) else m:SetPoint("TOP", 0, -120) end
    ns.Skin:Decorate(m, { noArt = true, noCorners = true })
    m.line1 = text(m, 12)
    m.line1:SetPoint("TOPLEFT", 10, -9)
    m.line1:SetPoint("RIGHT", -70, 0)
    m.line2 = text(m, 10)
    m.line2:SetPoint("TOPLEFT", m.line1, "BOTTOMLEFT", 0, -4)
    m.line2:SetPoint("RIGHT", -70, 0)
    m.open = button(m, "Open", 54, 20)
    m.open:SetPoint("TOPRIGHT", -8, -6)
    m.open:SetScript("OnClick", function() UI:HideMini() UI:Toggle() end)
    m.x = button(m, "x", 20, 18)
    m.x:SetPoint("BOTTOMRIGHT", -8, 6)
    m.x:SetScript("OnClick", function() UI:HideMini() end)
    m:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Artisan Ledger mini bar", 1, 1, 1)
        GameTooltip:AddLine("Drag to move. Open brings back the full ledger.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    m:SetScript("OnLeave", function() GameTooltip:Hide() end)
    m:Hide()
    self.mini = m
    self:StyleMini()
end

function UI:StyleMini()
    local m = self.mini
    if not m then return end
    local t = self.theme or ns.Themes.list.Default
    ns.Skin:Apply(m, t, self.themeKey)
    m.line1:SetTextColor(t.text[1], t.text[2], t.text[3])
end

function UI:ShowMini()
    self:BuildMini()
    if f then f:Hide() end
    ns.cdb.miniShown = true
    self.mini:Show()
    self.miniNext = 0
    self:UpdateMini()
end

function UI:HideMini()
    ns.cdb.miniShown = nil
    if self.mini then self.mini:Hide() end
end

function UI:UpdateMini()
    local m = self.mini
    if not (m and m:IsShown() and ns.char) then return end
    local s = ns.session
    local profID = ns.Recipes.currentProfession or state.levelProf
    local p = profID and ns.char.professions[profID]
    if not p then
        for pid, pr in pairs(ns.char.professions) do
            if (pr.skill or 0) < 300 and not ns.Recipes.IsPoisonProfession(pid, pr) then p = pr break end
        end
    end
    m.line1:SetText((p and (p.name .. " " .. (p.skill or "?") .. "/" .. (p.max or "?") .. "   ") or "")
        .. "Session " .. ns.Profit(s.value - s.cost, true) .. " |cff888888(" .. s.crafts .. ")|r")
    -- the next cheap skill-up is worked out at most every few seconds
    local now = GetTime and GetTime() or time()
    if (self.miniNext or 0) <= now then
        self.miniNext = now + 5
        local line = "|cff9a9a9aOpen a profession to see your next cheap skill-up|r"
        if p and (p.skill or 0) < 300 then
            local id
            for k, v in pairs(ns.char.professions) do if v == p then id = k end end
            local best = id and ns.Leveling:BestNow(id, p)
            local b = best and best[1]
            if b then
                line = "Next: " .. (ns.Leveling.COLOR[b.diff] or "") .. b.rec.n .. "|r"
                    .. (b.perPoint and (" |cff9a9a9a" .. ns.Money(b.perPoint, true, true) .. " a point|r") or "")
            end
        elseif p then
            line = ns.Good("Maxed out!")
        end
        self.miniLine2 = line
    end
    m.line2:SetText(self.miniLine2 or "")
end

------------------------------------------------------------------------
-- Farm bar: what you're farming, your rate, and an arrow to the next spot on the loop
------------------------------------------------------------------------
function UI:BuildFarmBar()
    if self.farmBar then return end
    local b = CreateFrame("Frame", "ArtisanLedgerFarm", UIParent)
    b:SetSize(340, 78)
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    b:SetMovable(true)
    b:EnableMouse(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", b.StartMoving)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        ns.cdb.farmPos = { p = p, rp = rp, x = x, y = y }
    end)
    local pos = ns.cdb.farmPos
    if pos and pos.p then b:SetPoint(pos.p, UIParent, pos.rp, pos.x, pos.y) else b:SetPoint("TOP", 0, -180) end
    ns.Skin:Decorate(b, { noArt = true, noCorners = true })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(24, 24) b.icon:SetPoint("TOPLEFT", 10, -10)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.title = text(b, 12) b.title:SetPoint("LEFT", b.icon, "RIGHT", 8, 0) b.title:SetPoint("RIGHT", -64, 0)
    b.rate = text(b, 11) b.rate:SetPoint("TOPLEFT", 10, -40) b.rate:SetPoint("RIGHT", -64, 0)
    b.route = text(b, 10) b.route:SetPoint("TOPLEFT", 10, -56) b.route:SetPoint("RIGHT", -64, 0)
    -- the arrow: points at the next spot, relative to where you face
    b.arrow = b:CreateTexture(nil, "OVERLAY")
    b.arrow:SetTexture("Interface\\AddOns\\ArtisanLedger\\Media\\FX\\arrow")
    b.arrow:SetSize(40, 40)
    b.arrow:SetPoint("TOPRIGHT", -12, -8)
    b.dist = text(b, 10, "CENTER") b.dist:SetPoint("TOP", b.arrow, "BOTTOM", 0, -1)
    local x = -8
    for _, spec in ipairs({
        { "Stop", 44, function() ns.Farm:Stop() UI:Refresh() end, "Stop the run and save its rate" },
        { "Map", 40, function() if ToggleWorldMap then ToggleWorldMap() end end, "Open the world map to see the loop" },
        { "Skip", 40, function() ns.Farm:Next() end, "Head for the spot after this one" },
        { "Replan", 52, function() ns.Farm:Replan() end, "Plan the loop again from where you stand" },
    }) do
        local btn = button(b, spec[1], spec[2], 18)
        btn:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", x - (x == -8 and 0 or 0), 6)
        x = x - spec[2] - 4
        btn:SetScript("OnClick", spec[3])
        btn:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(spec[4], 1, 1, 1)
            GameTooltip:Show()
        end)
        btn:HookScript("OnLeave", function() GameTooltip:Hide() end)
        b["btn" .. spec[1]] = btn
    end
    -- buttons sit along the bottom right, so the text lines stop short of them
    b.btnStop:ClearAllPoints() b.btnStop:SetPoint("BOTTOMRIGHT", -8, 6)
    b.btnMap:ClearAllPoints() b.btnMap:SetPoint("RIGHT", b.btnStop, "LEFT", -4, 0)
    b.btnSkip:ClearAllPoints() b.btnSkip:SetPoint("RIGHT", b.btnMap, "LEFT", -4, 0)
    b.btnReplan:ClearAllPoints() b.btnReplan:SetPoint("RIGHT", b.btnSkip, "LEFT", -4, 0)
    b.route:SetPoint("RIGHT", b.btnReplan, "LEFT", -6, 0)
    local elapsed, slow = 0, 0
    b:SetScript("OnUpdate", function(_, dt)
        elapsed, slow = elapsed + (dt or 0), slow + (dt or 0)
        if elapsed < 0.05 then return end
        elapsed = 0
        if slow > 2 then slow = 0 UI:UpdateFarmBar() else UI:UpdateFarmArrow() end
    end)
    b:Hide()
    self.farmBar = b
    self:StyleFarmBar()
end

function UI:StyleFarmBar()
    local b = self.farmBar
    if not b then return end
    local t = self.theme or ns.Themes.list.Default
    ns.Skin:Apply(b, t, self.themeKey)
    b.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    b.arrow:SetVertexColor(0.35, 1, 0.35)
end

function UI:ShowFarmBar()
    self:BuildFarmBar()
    self.farmBar:Show()
    self:UpdateFarmBar()
end

function UI:HideFarmBar()
    if self.farmBar then self.farmBar:Hide() end
end

function UI:UpdateFarmBar()
    local b = self.farmBar
    local run = ns.Farm:Active()
    if not (b and run) then return end
    local name, _, _, icon = ns.ItemInfo(run.id)
    b.icon:SetTexture(icon or 134400)
    b.title:SetText("Farming " .. (name or "?") .. "  |cff9a9a9a" .. (run.zone or "") .. "|r")
    local perHour, goldHour = ns.Farm:Rate()
    b.rate:SetText(("%s looted   %s an hour   %s an hour"):format(
        "|cffffffff" .. run.count .. "|r", "|cffffffff" .. math.floor(perHour + 0.5) .. "|r", ns.Money(goldHour, false, true)))
    self:UpdateFarmArrow()
end

function UI:UpdateFarmArrow()
    local b = self.farmBar
    if not (b and b:IsShown()) then return end
    local yards, turn, idx, total = ns.Farm:Guide()
    if yards then
        b.arrow:Show()
        b.arrow:SetRotation(turn)
        b.dist:SetText(math.floor(yards + 0.5) .. " yd")
        b.route:SetText(("Loop: spot %d of %d"):format(idx, total))
    else
        b.arrow:Hide()
        b.dist:SetText("")
        if turn == "other map" then
            b.route:SetText("|cff9a9a9aThe loop is on another map. Press Replan here.|r")
        elseif ns.Farm.route then
            b.route:SetText("|cff9a9a9aNo directions inside instances.|r")
        else
            b.route:SetText("|cff9a9a9aGather a couple here and I'll plan a loop.|r")
        end
    end
end

------------------------------------------------------------------------
-- Gear preview (ctrl-click), using the game's own dressing room
------------------------------------------------------------------------
function UI:PreviewItem(item)
    if not item then return nil end
    local id = item.out or (item.e and item.e.out)
    if id then return id end
    -- reputation recipes you haven't scanned yet: find the crafted item by name if the game has it cached
    local name = item.e and item.e.makes
    if name and C_Item and C_Item.GetItemInfoInstant then
        local ok, found = pcall(C_Item.GetItemInfoInstant, name)
        if ok and found then return found end
    end
end

function UI:CanPreview(itemID)
    if not itemID then return false end
    if C_Item and C_Item.IsDressableItemByID then
        local ok, res = pcall(C_Item.IsDressableItemByID, itemID)
        if ok then return res end
    end
    local _, _, _, equipLoc = (C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(itemID)
    return equipLoc ~= nil and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" and equipLoc ~= "INVTYPE_BAG"
end

function UI:Preview(item)
    local id = self:PreviewItem(item)
    if not id then
        ns.Print("I don't know which item this makes yet. Open that profession window once and try again.")
        return
    end
    if not self:CanPreview(id) then
        ns.Print((select(2, ns.ItemInfo(id)) or "That item") .. " isn't something you can wear, so there's nothing to preview.")
        return
    end
    local link = select(2, ns.ItemInfo(id)) or ("item:" .. id)
    if DressUpItemLink then DressUpItemLink(link) elseif DressUpVisual then DressUpVisual(link) end
end

------------------------------------------------------------------------
-- Tooltips
------------------------------------------------------------------------
local NO_PRICE = "|cffff9933no price yet|r"

local SRC_LABEL = {
    ah = "auction", vendor = "vendor", ["vendor (est.)"] = "vendor, estimated", crafted = "if you craft it",
    manual = "your price", none = "",
}

-- The full sum: each material with where its price comes from, the total, what it sells for, the profit
local function addReagentLines(rec, est)
    est = est or (rec and ns.Recipes:Estimate(rec.id or 0))
    local parts = est and est.parts
    if not parts then
        parts = {}
        for _, r in ipairs(rec.r or {}) do
            local unit, src, stale = ns.Recipes:MaterialCost(r.id)
            parts[#parts + 1] = { id = r.id, q = r.q, unit = unit, src = src, stale = stale }
        end
    end
    for _, r in ipairs(parts) do
        local name = ns.ItemInfo(r.id) or ("item " .. r.id)
        local have = ns.Bank:Have(r.id)
        local where = SRC_LABEL[r.src] or r.src or ""
        if r.src == "ah" then
            local _, _, t = ns.Prices:AH(r.id)
            if t then where = where .. ", " .. ago(t) end
        end
        local right = r.unit and (ns.Money(r.unit * r.q) .. " |cff888888" .. where .. (r.stale and ", old" or "") .. "|r") or NO_PRICE
        local left = r.q .. " x " .. name .. " |cff888888(have " .. have .. ")|r"
        GameTooltip:AddDoubleLine(left, right, 0.9, 0.9, 0.9)
    end
end

local function addSumLines(rec, est)
    if not est then return end
    GameTooltip:AddDoubleLine("Materials cost", est.cost and ns.Money(est.cost) or (NO_PRICE .. " |cff888888(some)|r"), 1, 0.82, 0, 1, 1, 1)
    local qty = est.qty or 1
    local what = (qty ~= 1 and (("%g x "):format(qty)) or "") .. "sells for"
    local how = est.valueSource == "ah" and ("auction, after the " .. math.floor((ns.db.settings.ahCut or 0) * 1000 + 0.5) / 10 .. "% cut")
        or est.valueSource == "vendor" and "vendor" or est.valueSource == "vendor (BoP)" and "vendor, it's soulbound"
        or est.valueSource == "manual" and "your price" or est.valueSource
    GameTooltip:AddDoubleLine(what .. (how and (" |cff888888(" .. how .. ")|r") or ""),
        est.value and ns.Money(est.value) or NO_PRICE, 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("Profit per craft", ns.Profit(est.profit), 1, 0.82, 0, 1, 1, 1)
end

-- Say plainly why a number is missing, and how to fix it
local function addMissingHelp(est)
    if not est then return end
    if est.missing then
        GameTooltip:AddLine("Some materials have no price yet. Scan the auction house, or right-click to set your own.", 1, 0.6, 0.2, true)
    end
    if not est.value and est.valueSource ~= "service" then
        GameTooltip:AddLine("No sale price yet for what this makes. Scan the auction house, or right-click to set one.", 1, 0.6, 0.2, true)
    end
    if est.stale then
        GameTooltip:AddLine("Faded numbers use auction prices older than " .. ns.db.settings.maxPriceAgeDays .. " days.", 0.7, 0.7, 0.7, true)
    end
end

function UI:RowTooltip(row, item)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    local rec = item.rec
    if item.kind == "levelhead" or item.kind == "leveltrain" or item.kind == "levelnote" or item.kind == "matgroup" then GameTooltip:Hide() return end
    if item.kind == "mataction" then
        GameTooltip:AddLine("Farm run", 1, 1, 1)
        GameTooltip:AddLine("Counts what you loot of this material, per zone, and works out items and gold per hour.", 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine("Every spot where you gather or skin it is remembered. With two or more spots on your map, I plan the shortest loop, draw it on the world map and point the way with an arrow.", 0.8, 0.8, 0.8, true)
        if _G.GatherMate2 then GameTooltip:AddLine("GatherMate2's known nodes are included.", 0.3, 1, 0.3, true) end
        GameTooltip:Show()
        return
    end
    if item.kind == "matinfo" then
        GameTooltip:AddLine(item.text, 1, 1, 1, true)
        GameTooltip:Show()
        return
    end
    if item.kind == "mat" or item.kind == "matneed" then
        GameTooltip:SetItemByID(item.id)
        GameTooltip:AddLine(" ")
        local info = item.info
        GameTooltip:AddLine("|cffd9a441How to get it|r")
        if info.where then
            GameTooltip:AddLine((HOW_COLOR[info.how] or "") .. info.label .. "|r", 1, 1, 1)
            GameTooltip:AddLine(info.where, 0.9, 0.9, 0.9, true)
            if info.detail and info.detail ~= "" then GameTooltip:AddLine(info.detail, 0.65, 0.65, 0.65, true) end
        else
            GameTooltip:AddLine("No farming data yet. Loot it once and I'll remember where.", 0.65, 0.65, 0.65, true)
        end
        for i = 1, math.min(3, #info.yours) do
            GameTooltip:AddDoubleLine(i == 1 and "You've looted it in" or " ", info.yours[i][1] .. " (" .. info.yours[i][2] .. ")", 0.8, 0.8, 0.8, 1, 1, 1)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("In your bags", ns.Bank:Bags(item.id), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("In your bank", ns.Bank:Known() and ns.Bank:Count(item.id) or "not seen yet", 0.8, 0.8, 0.8, 1, 1, 1)
        local unit, src = ns.Prices:ReagentCost(item.id)
        GameTooltip:AddDoubleLine("Price each" .. (src and (" (" .. src .. ")") or ""), unit and ns.Money(unit) or NO_PRICE, 0.8, 0.8, 0.8)
        if item.uses then
            local names, n = namesOf(item.uses, 8)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Used in " .. n .. " of your recipes", 1, 0.82, 0)
            GameTooltip:AddLine(names, 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
        return
    end
    if item.kind == "shop" then
        local s = item.s
        GameTooltip:SetItemByID(item.id)
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("Needed for the rest of the route", s.need, 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("In your bags", ns.Bank:Bags(item.id), 0.8, 0.8, 0.8, 1, 1, 1)
        local bankT = ns.Bank:Known()
        GameTooltip:AddDoubleLine("In your bank", bankT and ns.Bank:Count(item.id) or "not seen yet", 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("To buy", s.buy, 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Price each" .. (s.src and (" (" .. s.src .. ")") or ""), s.unit and ns.Money(s.unit) or NO_PRICE, 0.8, 0.8, 0.8)
        if not bankT then GameTooltip:AddLine("Visit your bank once so I can count what's in it.", 0.7, 0.7, 0.7, true) end
        GameTooltip:Show()
        return
    end
    if item.kind == "levelbest" or item.kind == "levelstep" then
        if item.out then GameTooltip:SetItemByID(item.out) else GameTooltip:AddLine(rec and rec.n or (item.st and item.st.name) or "?", 1, 1, 1) end
        GameTooltip:AddLine(" ")
        local est = item.b and item.b.est or (item.id and ns.Recipes:Estimate(item.id))
        if rec and rec.r and #rec.r > 0 then GameTooltip:AddLine("Materials", 1, 0.82, 0) addReagentLines(rec, est) GameTooltip:AddLine(" ") end
        addSumLines(rec, est)
        if item.b then
            GameTooltip:AddDoubleLine("Chance of a skill point", math.floor(item.b.chance * 100) .. "%", 0.8, 0.8, 0.8, 1, 1, 1)
        end
        if item.st and not item.st.known then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("You don't know this recipe yet.", 1, 0.6, 0.2)
            if rec then ns.Sources:AddTooltip(GameTooltip, rec) end
        end
        addMissingHelp(est)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Costs subtract what you can sell the results for (you can change this in Options).", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
        return
    end
    if item.kind == "bags" then
        if C_Container and item.bag then GameTooltip:SetBagItem(item.bag, item.slot) else GameTooltip:SetItemByID(item.itemID) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffd9a441Your options|r")
        GameTooltip:AddDoubleLine("Sell to a vendor", item.vendor and ns.Money(item.vendor) or "can't", 0.8, 0.8, 0.8)
        GameTooltip:AddDoubleLine("Sell on the auction house (after cut)",
            item.bound and "soulbound" or (item.ah and ns.Money(item.ah) or NO_PRICE), 0.8, 0.8, 0.8)
        if item.deOutcomes then
            GameTooltip:AddDoubleLine("Disenchant (expected)", ns.Money(item.de), 0.8, 0.8, 0.8)
            for _, o in ipairs(item.deOutcomes) do
                local mat = ns.ItemInfo(o[1]) or ("item " .. o[1])
                local p = ns.Prices:AH(o[1])
                GameTooltip:AddDoubleLine(("   %d%%  %s x%s"):format(math.floor(o[2] * 100 + 0.5), mat, (o[3] % 1 == 0) and o[3] or ("%.1f"):format(o[3])),
                    p and ns.Money(p) .. " each" or NO_PRICE, 0.7, 0.7, 0.7)
            end
            if item.deMissing then GameTooltip:AddLine("~ Some material prices are unknown: scan the AH for a full estimate.", 1, 0.6, 0.2, true) end
            if item.deOutcomes.estimate then GameTooltip:AddLine("Epic shard count is an estimate (Forever hasn't published it).", 0.7, 0.7, 0.7, true) end
            if not ns.Disenchant:IsEnchanter() then GameTooltip:AddLine("You'll need an enchanter to disenchant it.", 0.7, 0.7, 0.7, true) end
        else
            GameTooltip:AddDoubleLine("Disenchant", "not possible", 0.8, 0.8, 0.8)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Best: " .. ns.Disenchant.LABEL[item.best], 0.25, 1, 0.25)
        GameTooltip:Show()
        return
    end
    if item.kind == "market" then
        GameTooltip:SetItemByID(item.id)
        GameTooltip:Show()
        return
    end
    if item.kind == "rep" then
        local e = item.e
        if item.out then GameTooltip:SetItemByID(item.out) else GameTooltip:AddLine(e.makes, 1, 1, 1) end
        GameTooltip:AddLine(e.item, 0.7, 0.7, 0.7)
        ns.Rep:AddTooltip(GameTooltip, e)
        local est = item.est
        if est then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine("Profit per craft if learned", ns.Profit(est.profit), 1, 1, 1)
        end
        GameTooltip:Show()
        return
    end
    if item.kind == "gold" then GameTooltip:Hide() return end
    if item.out then
        GameTooltip:SetItemByID(item.out)
        GameTooltip:AddLine(" ")
    else
        GameTooltip:AddLine(rec and rec.n or (item.e and item.e.n) or "?", 1, 1, 1)
    end
    if item.kind == "loggroup" then
        local e = item.e
        local n = #item.children
        GameTooltip:AddLine(("%d crafts, %s to %s"):format(n, date("%H:%M", e.first or e.t), date("%H:%M", e.t)), 0.7, 0.7, 0.7)
        GameTooltip:AddDoubleLine("Total cost", e.cost and ns.Money(e.cost) or "?", 1, 1, 1)
        GameTooltip:AddDoubleLine("Total value", e.value and ns.Money(e.value) or "?", 1, 1, 1)
        GameTooltip:AddDoubleLine("Total profit / loss", ns.Profit(e.profit), 1, 1, 1)
        if e.profit then GameTooltip:AddDoubleLine("Each, on average", ns.Profit(math.floor(e.profit / n + 0.5)), 0.8, 0.8, 0.8) end
        if e.missing then GameTooltip:AddLine("* Some prices were unknown at craft time.", 1, 0.6, 0.2, true) end
    elseif item.kind == "log" then
        local e = item.e
        GameTooltip:AddLine("Crafted " .. date("%b %d %H:%M", e.t) .. " (" .. ago(e.t) .. ")", 0.7, 0.7, 0.7)
        GameTooltip:AddDoubleLine("Cost at craft time", e.cost and ns.Money(e.cost) or "?", 1, 1, 1)
        GameTooltip:AddDoubleLine("Value" .. (e.src and (" (" .. e.src .. ")") or ""), e.value and ns.Money(e.value) or "?", 1, 1, 1)
        GameTooltip:AddDoubleLine("Profit / loss", ns.Profit(e.profit), 1, 1, 1)
        if e.missing then GameTooltip:AddLine("* Some prices were unknown at craft time, so this is a partial figure.", 1, 0.6, 0.2, true) end
    else
        local est = item.est or (item.id and ns.Recipes:Estimate(item.id)) or {}
        if rec and rec.r and #rec.r > 0 then
            GameTooltip:AddLine("Materials", 1, 0.82, 0)
            addReagentLines(rec, est)
            GameTooltip:AddLine(" ")
        end
        addSumLines(rec, est)
        if item.hist then
            GameTooltip:AddDoubleLine("Your history (" .. item.hist.crafts .. " crafts)", ns.Profit(item.hist.profit), 1, 1, 1)
        end
        if item.kind == "best" then
            if item.can > 0 then GameTooltip:AddDoubleLine("Making all " .. item.can .. " you can", ns.Profit(item.est.profit * item.can), 1, 0.82, 0, 1, 1, 1) end
            local ah = rec.out and ns.db.prices.ah[rec.out]
            if ah and ah.n then
                GameTooltip:AddDoubleLine("On the auction house", ah.n .. " listing" .. (ah.n == 1 and "" or "s") .. " at last look", 0.8, 0.8, 0.8, 1, 1, 1)
                if ah.n <= 2 then GameTooltip:AddLine("Few listings: it may sell slowly, or the price may be a guess by one seller.", 1, 0.6, 0.2, true) end
            end
        end
        if (item.kind == "recipe" or item.kind == "best") and rec then
            local withBank = UI.CraftableWithBank(rec)
            if withBank then GameTooltip:AddDoubleLine("You have materials for", withBank .. " (bags and bank)", 0.8, 0.8, 0.8, 1, 1, 1) end
        end
        if rec and rec.src then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(rec.src, 0.8, 0.8, 0.8, true)
        end
        if item.kind == "unlearned" and rec then
            local repEntry = ns.Rep:Lookup(rec.n)
            if repEntry then ns.Rep:AddTooltip(GameTooltip, repEntry) else ns.Sources:AddTooltip(GameTooltip, rec) end
        end
        addMissingHelp(est)
    end
    GameTooltip:Show()
end

------------------------------------------------------------------------
-- Profession window preview: profit of the selected recipe before you craft
------------------------------------------------------------------------
function UI:StylePreview()
    local t = self.theme or ns.Themes.list.Default
    local p = self.preview
    ns.Skin:Apply(p, t, self.themeKey)
    p.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
end

-- The recipe you click in Blizzard's profession window goes to the side panel
function UI:UpdatePreview(recipeID)
    if recipeID and ns.Side then ns.Side:SetRecipe(recipeID) end
end

function UI:OnLogin()
    self:ApplyTheme()
    if ns.cdb.miniShown then self:ShowMini() end
    -- Recipe selection in the modern profession window
    if EventRegistry and EventRegistry.RegisterCallback then
        pcall(EventRegistry.RegisterCallback, EventRegistry, "ProfessionsRecipeListMixin.Event.OnRecipeSelected",
            function(_, recipeInfo)
                if recipeInfo and recipeInfo.recipeID then UI:UpdatePreview(recipeInfo.recipeID) end
            end, UI)
    end
    ns.On("TRADE_SKILL_SHOW", function()
        -- Backup hook: the schematic form is (re)initialised whenever a recipe is picked
        local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
        if form and form.Init and not UI.formHooked then
            UI.formHooked = true
            hooksecurefunc(form, "Init", function(_, recipeInfo)
                if recipeInfo and recipeInfo.recipeID then UI:UpdatePreview(recipeInfo.recipeID) end
            end)
        end
        C_Timer.After(0.6, function() UI:UpdatePreview() UI:Refresh(true) end)
    end)
    ns.On("TRADE_SKILL_CLOSE", function() UI:Refresh(true) end)
    ns.On("BAG_UPDATE_DELAYED", function()
        if f and f:IsShown() and state.selected then UI:UpdateCraftBar() end
    end)
end

------------------------------------------------------------------------
-- Public
------------------------------------------------------------------------
function UI:Toggle()
    self:Build()
    if f:IsShown() then f:Hide() else
        if self.mini and self.mini:IsShown() then self:HideMini() end
        f:Show()
        self:Refresh()
    end
end

function UI:RestorePosition()
    if not f then return end
    f:ClearAllPoints()
    local pos = ns.cdb.window
    if pos and pos.p then f:SetPoint(pos.p, UIParent, pos.rp, pos.x, pos.y) else f:SetPoint("CENTER") end
    self:PlaceSecureOpen()
end

-- Opened together with a profession window: show its recipes, optionally docked beside it
function UI:OpenForCrafting(profID, dockTo)
    self:Build()
    state.tab, state.prof, state.offset = "recipes", profID, 0
    state.lastView.prof = "recipes"
    if dockTo then
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", dockTo, "TOPRIGHT", 8, 0)
        self.docked = true
    else
        self:RestorePosition()
    end
    if not f:IsShown() then f:Show() end
    self:Refresh()
    self:PlaceSecureOpen()
end

function UI:CloseFromCrafting()
    if f and f:IsShown() then
        self.closingFromCraft = true
        f:Hide()
    end
end

function UI:OnBagsChanged()
    if f and f:IsShown() and state.tab == "bags" then self:Refresh() end
end

function UI:ShowScanButton()
    if f and f:IsShown() then self:Refresh(true) end
end
