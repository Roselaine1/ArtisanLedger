-- Options window and item price editor: everything the slash commands do, with the mouse
local _, ns = ...
local O = ns.Module("Options")

local p, editor
local controls = {}          -- things to refresh when settings change
local W = 520

local function S() return ns.db.settings end

------------------------------------------------------------------------
-- Small controls
------------------------------------------------------------------------
local function styledFrame(name, w, h)
    local fr = CreateFrame("Frame", name, UIParent)
    fr:SetSize(w, h)
    fr:SetFrameStrata("DIALOG")
    fr:SetToplevel(true)
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:EnableMouse(true)
    fr:RegisterForDrag("LeftButton")
    fr:SetScript("OnDragStart", fr.StartMoving)
    fr:SetScript("OnDragStop", fr.StopMovingOrSizing)
    ns.Skin:Decorate(fr, { shadeTop = -46, shadeBottom = 14, shadeInset = 14, corner = 52 })
    fr.title = fr:CreateFontString(nil, "OVERLAY")
    fr.title:SetPoint("TOPLEFT", 40, -15)
    local close = ns.UI.Button(fr, "X", 24, 24)
    close:SetPoint("TOPRIGHT", -38, -11)
    close:SetScript("OnClick", function() fr:Hide() end)
    fr.close = close
    fr.headers, fr.checks, fr.sliders = {}, {}, {}
    fr:Hide()
    tinsert(UISpecialFrames, name)
    return fr
end

local function themeFrame(fr, titleText)
    if not fr then return end
    local t = ns.UI.theme or ns.Themes.list.Default
    ns.Skin:Apply(fr, t, ns.UI.themeKey)
    ns.UI.SetFont(fr.title, t.font, math.min(t.titleSize, 18), "OUTLINE")
    fr.title:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    fr.title:SetText(titleText)
    for _, h in ipairs(fr.headers) do h:SetTextColor(t.titleColor[1], t.titleColor[2], t.titleColor[3]) end
    for _, c in ipairs(fr.checks) do
        c:SetBackdropBorderColor(t.border[1], t.border[2], t.border[3], 0.9)
    end
    for _, s in ipairs(fr.sliders) do
        s.thumb:SetColorTexture(t.border[1], t.border[2], t.border[3], 1)
        s.fill:SetColorTexture(t.border[1], t.border[2], t.border[3], 0.35)
    end
end

local function header(fr, label, x, y)
    local h = ns.UI.Text(fr, 13)
    h:SetPoint("TOPLEFT", x, y)
    h:SetText(label)
    fr.headers[#fr.headers + 1] = h
    local line = fr:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.15)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -3)
    line:SetPoint("RIGHT", fr, "RIGHT", -16, 0)
    return h
end

local function checkbox(fr, label, x, y, get, set, tip)
    local c = CreateFrame("Button", nil, fr, "BackdropTemplate")
    c:SetSize(18, 18)
    c:SetPoint("TOPLEFT", x, y)
    c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    c:SetBackdropColor(0, 0, 0, 0.6)
    c.check = c:CreateTexture(nil, "OVERLAY")
    c.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    c.check:SetPoint("CENTER") c.check:SetSize(22, 22)
    c.label = ns.UI.Text(c, 12)
    c.label:SetPoint("LEFT", c, "RIGHT", 8, 0)
    c.label:SetText(label)
    c:SetHitRectInsets(0, -260, 0, 0)
    c.refresh = function() c.check:SetShown(get() and true or false) end
    c:SetScript("OnClick", function() set(not get()) c.refresh() end)
    if tip then
        c:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:AddLine(label, 1, 1, 1)
            GameTooltip:AddLine(tip, 0.8, 0.8, 0.8, true) GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    fr.checks[#fr.checks + 1] = c
    controls[#controls + 1] = c
    return c
end

local function slider(fr, label, x, y, minV, maxV, step, get, set, fmt)
    local s = CreateFrame("Slider", nil, fr)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(220, 12)
    s:SetPoint("TOPLEFT", x, y - 16)
    s.track = s:CreateTexture(nil, "BACKGROUND")
    s.track:SetAllPoints() s.track:SetColorTexture(0, 0, 0, 0.6)
    s.fill = s:CreateTexture(nil, "ARTWORK")
    s.fill:SetPoint("TOPLEFT") s.fill:SetPoint("BOTTOMLEFT")
    s.fill:SetPoint("RIGHT", s, "LEFT", 1, 0)
    s.thumb = s:CreateTexture(nil, "OVERLAY")
    s.thumb:SetSize(10, 16)
    s:SetThumbTexture(s.thumb)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s:EnableMouseWheel(true)
    s.label = ns.UI.Text(fr, 12)
    s.label:SetPoint("BOTTOMLEFT", s, "TOPLEFT", 0, 4)
    s.label:SetText(label)
    s.value = ns.UI.Text(fr, 12)
    s.value:SetPoint("LEFT", s, "RIGHT", 10, 0)
    local function updateFill(v)
        local frac = (v - minV) / (maxV - minV)
        s.fill:SetPoint("RIGHT", s, "LEFT", math.max(1, 220 * frac), 0)
    end
    local busy = false
    s.refresh = function()
        busy = true
        s:SetValue(get())
        s.value:SetText(fmt(get()))
        updateFill(get())
        busy = false
    end
    s:SetScript("OnValueChanged", function(_, v)
        if busy then return end
        v = math.floor(v / step + 0.5) * step
        set(v)
        s.value:SetText(fmt(v))
        updateFill(v)
    end)
    s:SetScript("OnMouseWheel", function(_, d)
        local v = math.max(minV, math.min(maxV, get() + d * step))
        s:SetValue(v)
    end)
    fr.sliders[#fr.sliders + 1] = s
    controls[#controls + 1] = s
    return s
end

-- A row of mutually exclusive buttons
local function choices(fr, items, x, y, perRow, w, get, set)
    local group = {}
    for i, it in ipairs(items) do
        local b = ns.UI.Button(fr, it.label, w, 20)
        local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
        b:SetPoint("TOPLEFT", x + col * (w + 6), y - row * 24)
        b:SetScript("OnClick", function() set(it.value) for _, o in ipairs(group) do o.refresh() end end)
        b.refresh = function() b.selected = (get() == it.value) ns.UI:StyleButton(b) end
        group[#group + 1] = b
        controls[#controls + 1] = b
    end
    return group, math.ceil(#items / perRow) * 24
end

------------------------------------------------------------------------
-- Options window
------------------------------------------------------------------------
-- Our own confirmation dialog. (Writing to Blizzard's StaticPopupDialogs table taints it and can get
-- the addon blamed for "blocked" actions elsewhere in the UI, so we never touch it.)
local confirm
function O:Confirm(message, onAccept)
    if not confirm then
        confirm = styledFrame("ArtisanLedgerConfirm", 340, 150)
        confirm:SetFrameStrata("FULLSCREEN_DIALOG")
        confirm:SetPoint("CENTER", 0, 120)
        confirm.msg = ns.UI.Text(confirm, 12, "CENTER")
        confirm.msg:SetPoint("TOP", 0, -56)
        confirm.msg:SetWidth(300)
        confirm.msg:SetWordWrap(true)
        confirm.yes = ns.UI.Button(confirm, "Yes", 110, 24)
        confirm.yes:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -6, 18)
        confirm.no = ns.UI.Button(confirm, "No", 110, 24)
        confirm.no:SetPoint("BOTTOMLEFT", confirm, "BOTTOM", 6, 18)
        confirm.no:SetScript("OnClick", function() confirm:Hide() end)
    end
    themeFrame(confirm, "Are you sure?")
    confirm.msg:SetText(message)
    confirm.yes:SetScript("OnClick", function() confirm:Hide() onAccept() end)
    confirm:Show()
end

local function resetLog()
    wipe(ns.char.log)
    ns.char.totals = { crafts = 0, cost = 0, value = 0 }
    ns.session.crafts, ns.session.cost, ns.session.value = 0, 0, 0
    ns.UI:Refresh()
end

local function resetPrices()
    wipe(ns.db.prices.ah) wipe(ns.db.prices.vendor)
    ns.db.lastFullScan = 0
    ns.UI:Refresh()
end

-- Sections: one page shows at a time, chosen with the buttons under the title
local PAGES = {
    { key = "look", label = "Look and feel" },
    { key = "craft", label = "Crafting" },
    { key = "data", label = "Prices and data" },
}
local pageFrames, pageButtons = {}, {}
local currentPage = "look"

function O:ShowPage(key)
    currentPage = key
    for k, fr in pairs(pageFrames) do fr:SetShown(k == key) end
    for _, b in ipairs(pageButtons) do b.selected = (b.key == key) ns.UI:StyleButton(b) end
    if p and pageFrames[key] then p:SetHeight(pageFrames[key].height + 104) end
end

local function hint(fr, txt, x, y, w)
    local h = ns.UI.Text(fr, 10)
    h:SetPoint("TOPLEFT", x, y)
    h:SetWidth(w or 460)
    h:SetWordWrap(true)
    h:SetJustifyH("LEFT")
    h:SetText("|cff9a9a9a" .. txt .. "|r")
    return h
end

function O:Build()
    if p then return end
    p = styledFrame("ArtisanLedgerOptions", W, 420)
    p:SetPoint("CENTER", 0, 40)
    local GAP = 16

    local bx = 22
    for i, pg in ipairs(PAGES) do
        local b = ns.UI.Button(p, pg.label, 150, 24)
        b:SetPoint("TOPLEFT", bx + (i - 1) * 156, -50)
        b.key = pg.key
        b:SetScript("OnClick", function() O:ShowPage(pg.key) end)
        pageButtons[#pageButtons + 1] = b
    end

    local function page(key)
        local fr = CreateFrame("Frame", nil, p)
        fr:SetPoint("TOPLEFT", 0, -84)
        fr:SetPoint("RIGHT")
        fr:SetHeight(10)
        fr.headers, fr.checks, fr.sliders = p.headers, p.checks, p.sliders
        pageFrames[key] = fr
        return fr
    end

    ---------------------------------------------------------------- look and feel
    local pg = page("look")
    local x, y = 22, -10
    header(pg, "Window style", x, y) y = y - 28
    local themeItems = { { label = "Auto (my race)", value = false } }
    for _, k in ipairs(ns.Themes.order) do
        themeItems[#themeItems + 1] = { label = (ns.Themes.list[k].label:gsub("Skyborne ", "Sky. ")), value = k }
    end
    local _, used = choices(pg, themeItems, x, y, 4, 112,
        function() return S().themeOverride or false end,
        function(v) S().themeOverride = v or nil ns.UI:ApplyTheme() end)
    y = y - used - 8

    local function row(label, items, w, get, set)
        local l = ns.UI.Text(pg, 12)
        l:SetPoint("TOPLEFT", x, y - 4)
        l:SetText(label)
        choices(pg, items, x + 120, y, #items, w, get, set)
        y = y - 30
    end
    row("Animations", { { label = "Full", value = "full" }, { label = "Low", value = "low" }, { label = "Off", value = "off" } }, 80,
        function() return S().anim or "full" end,
        function(v) S().anim = v ns.UI:ApplyTheme() end)
    row("Text size", { { label = "Small", value = 0.9 }, { label = "Normal", value = 1 }, { label = "Large", value = 1.15 }, { label = "Larger", value = 1.3 } }, 80,
        function() return S().textSize or 1 end,
        function(v) S().textSize = v ns.UI:ApplyTheme() end)
    row("Gains and losses", { { label = "Green / red", value = false }, { label = "Blue / orange", value = true } }, 124,
        function() return S().colorblind and true or false end,
        function(v) S().colorblind = v ns.UI:Refresh() end)
    row("Money", { { label = "Coin icons", value = true }, { label = "g s c letters", value = false } }, 124,
        function() return S().coinIcons ~= false end,
        function(v) S().coinIcons = v ns.UI:Refresh() end)
    y = y - 6
    slider(pg, "Ledger window scale", x, y, 0.7, 1.4, 0.05,
        function() return S().uiScale or 1 end,
        function(v) S().uiScale = v ns.UI:ApplyTheme() end,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end)
    hint(pg, "You can also drag the ledger's bottom-right corner to make it bigger.", x + 300, y - 12, 160)
    y = y - 40 - GAP

    header(pg, "Minimap button", x, y) y = y - 30
    checkbox(pg, "Show the minimap button", x, y,
        function() return not S().minimap.hide end,
        function(v) S().minimap.hide = not v ns.Minimap:Update() end,
        "If you hide it, you can still open the ledger from the game's Options > AddOns list, or the addon list button by the minimap.")
    checkbox(pg, "Lock its position", x + 290, y,
        function() return S().minimap.lock end,
        function(v) S().minimap.lock = v end)
    y = y - 30
    pg.height = -y

    ---------------------------------------------------------------- crafting
    pg = page("craft")
    x, y = 22, -10
    header(pg, "Crafting window", x, y) y = y - 28
    choices(pg, { { label = "Open beside it", value = "dock" }, { label = "Don't open it", value = "separate" } }, x, y, 2, 160,
        function() return ns.Craft.Mode() end,
        function(v) S().craftMode = v end)
    y = y - 28
    hint(pg, "Open beside it: the ledger panel docks next to Blizzard's crafting window. Craft buttons in the ledger select the recipe there; you press Create.", x, y)
    y = y - 30 - GAP

    header(pg, "Profit and leveling", x, y) y = y - 30
    checkbox(pg, "Show profit or loss in chat after every craft", x, y,
        function() return S().chatReport end, function(v) S().chatReport = v end)
    y = y - 28
    checkbox(pg, "Show how many each of your characters has on item tooltips", x, y,
        function() return S().altTooltip ~= false end,
        function(v) S().altTooltip = v end,
        "Counts come from each character's bags and bank, saved the last time you played them.")
    y = y - 28
    checkbox(pg, "Leveling plan: subtract what you can sell crafts for", x, y,
        function() return S().levelCountResale ~= false end,
        function(v) S().levelCountResale = v ns.UI:Refresh() end,
        "On: a craft's cost is its materials minus what the result sells for (AH after cut, or vendor). Off: just the materials.")
    y = y - 28 - GAP

    header(pg, "Loot alerts", x, y) y = y - 30
    checkbox(pg, "Show what new green-or-better items are worth", x, y,
        function() return S().lootAlerts ~= false end,
        function(v) S().lootAlerts = v end,
        "When you loot a green-or-better item (or get one as a quest reward), a popup shows its vendor, auction and disenchant value, with the best one highlighted. Items that only move into your bags, like gear you take off, the bank, mail or purchases, never trigger it.")
    y = y - 24
    hint(pg, "Click an alert to dismiss it. Shift-drag one to move where they appear.", x + 26, y)
    local resetToasts = ns.UI.Button(pg, "Reset position", 110, 20)
    resetToasts:SetPoint("TOPLEFT", x + 360, y + 4)
    resetToasts:SetScript("OnClick", function() S().toastPos = nil end)
    y = y - 22
    pg.height = -y

    ---------------------------------------------------------------- prices and data
    pg = page("data")
    x, y = 22, -10
    header(pg, "Auction prices", x, y) y = y - 34
    slider(pg, "Auction house cut", x, y, 0, 15, 0.5,
        function() return (S().ahCut or 0.05) * 100 end,
        function(v) S().ahCut = v / 100 ns.PricesChanged() ns.UI:Refresh() end,
        function(v) return (v % 1 == 0 and tostring(math.floor(v)) or tostring(v)) .. "%" end)
    y = y - 46
    slider(pg, "Fade auction prices older than", x, y, 1, 30, 1,
        function() return S().maxPriceAgeDays or 7 end,
        function(v) S().maxPriceAgeDays = v ns.UI:Refresh() end,
        function(v) return math.floor(v) .. (v == 1 and " day" or " days") end)
    y = y - 40 - GAP

    header(pg, "Prices and data", x, y) y = y - 32
    local BW = 150
    local priceBtn = ns.UI.Button(pg, "Edit my item prices...", BW, 24)
    priceBtn:SetPoint("TOPLEFT", x, y)
    priceBtn:SetScript("OnClick", function() O:OpenEditor() end)
    p.scanBtn = ns.UI.Button(pg, "Scan auction house", BW, 24)
    p.scanBtn:SetPoint("TOPLEFT", x + BW + 10, y)
    p.scanBtn:SetScript("OnClick", function() ns.Prices:StartFullScan() O:Refresh() end)
    p.scanInfo = ns.UI.Text(pg, 10, "LEFT")
    p.scanInfo:SetPoint("LEFT", p.scanBtn, "RIGHT", 10, 0)
    p.scanInfo:SetWidth(140)
    p.scanInfo:SetWordWrap(true)
    y = y - 30
    checkbox(pg, "Scan when the auction house opens (shares scans with StealthCombatUI)", x, y,
        function() return S().autoScan ~= false end, function(v) S().autoScan = v end,
        "One full scan every 15 minutes, never while the Sell tab is open. If StealthCombatUI is installed, both addons read the same scan, so neither uses up the other's allowance.")
    y = y - 30
    checkbox(pg, "Find deals in each scan (under vendor price, or cheap materials)", x, y,
        function() return S().deals ~= false end, function(v) S().deals = v end,
        "After each scan: anything listed for less than a vendor pays, vendor materials listed under the vendor's price, and materials your recipes use well under their usual price (the limits below). They go in the shopper; Buy, or the \"Buy next deal\" key (Key Bindings > AddOns > Artisan Ledger), grabs them. The live price is checked first, and nothing is bought above the deal's limit.")
    y = y - 34
    local pct = function(v) return math.floor(v) .. "%" end
    slider(pg, "Vendor deals: pay at most (of what vendors pay)", x, y, 50, 99, 1,
        function() return S().dealVendorPct or 95 end, function(v) S().dealVendorPct = v end, pct)
    slider(pg, "Cheap materials: at most (of usual price)", x + 270, y, 30, 95, 5,
        function() return S().dealCheapPct or 70 end, function(v) S().dealCheapPct = v end, pct)
    y = y - 46
    slider(pg, "Gear to disenchant: at most (of its average value)", x, y, 40, 95, 5,
        function() return S().dealDEPct or 80 end, function(v) S().dealDEPct = v end, pct)
    y = y - 46
    local resetLogBtn = ns.UI.Button(pg, "Clear craft history...", BW, 24)
    resetLogBtn:SetPoint("TOPLEFT", x, y)
    resetLogBtn:SetScript("OnClick", function()
        O:Confirm("Clear this character's craft history and totals?\nYour prices are kept.", resetLog)
    end)
    local resetPricesBtn = ns.UI.Button(pg, "Forget recorded prices...", BW, 24)
    resetPricesBtn:SetPoint("TOPLEFT", x + BW + 10, y)
    resetPricesBtn:SetScript("OnClick", function()
        O:Confirm("Forget every recorded auction and vendor price?\nYour own prices are kept.", resetPrices)
    end)
    y = y - 34 - GAP

    header(pg, "Help", x, y) y = y - 32
    local guideBtn = ns.UI.Button(pg, "Show getting started", BW, 24)
    guideBtn:SetPoint("TOPLEFT", x, y)
    guideBtn:SetScript("OnClick", function()
        ns.db.guideHidden = nil
        if not (ArtisanLedgerFrame and ArtisanLedgerFrame:IsShown()) then ns.UI:Toggle() end
        ns.UI.state.guideForced = true
        ns.UI:UpdateGuide()
    end)
    local openLedger = ns.UI.Button(pg, "Open the ledger", BW, 24)
    openLedger:SetPoint("TOPLEFT", x + BW + 10, y)
    openLedger:SetScript("OnClick", function() ns.Ledger:Toggle() end)
    y = y - 30
    pg.height = -y

    p:SetScript("OnShow", function() O:Refresh() end)
    self:ShowPage(currentPage)
    self:ApplyTheme()
end

function O:Refresh()
    for _, c in ipairs(controls) do if c.refresh then c.refresh() end end
    if p then
        local ok, why = ns.Prices:CanFullScan()
        p.scanBtn:SetAlpha(ok and 1 or 0.45)
        p.scanInfo:SetText("|cff9a9a9a" .. (ok and "Ready to scan" or (why or "")) .. "|r")
    end
    if editor and editor:IsShown() then O:RefreshEditor() end
end

function O:ApplyTheme()
    themeFrame(p, "Artisan Ledger Options")
    themeFrame(editor, "My Item Prices")
    for _, c in ipairs(controls) do if c.refresh then c.refresh() end end
end

function O:Toggle()
    self:Build()
    if p:IsShown() then p:Hide() else p:Show() end
end

------------------------------------------------------------------------
-- Price editor
------------------------------------------------------------------------
local EROWS = 8
local target          -- { kind = "item", id = itemID } or { kind = "service", id = recipeID }
local listOffset = 0

local function targetKey() return target and (target.kind == "service" and -target.id or target.id) end

local function moneyBox(parent, suffix, x, y, maxLetters)
    local e = ns.UI.EditBox(parent, 56, 24, "0")
    e:SetPoint("TOPLEFT", x, y)
    e:SetNumeric(true)
    e:SetMaxLetters(maxLetters)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function() O:SavePrice() end)
    local l = ns.UI.Text(parent, 12)
    l:SetPoint("LEFT", e, "RIGHT", 4, 0)
    l:SetText(suffix)
    return e
end

local function setTarget(t)
    target = t
    local cur = ns.db.prices.manual[targetKey() or 0]
    local g = cur and math.floor(cur / 10000) or 0
    local s = cur and math.floor((cur % 10000) / 100) or 0
    local c = cur and cur % 100 or 0
    editor.g:SetText(cur and tostring(g) or "")
    editor.s:SetText(cur and tostring(s) or "")
    editor.c:SetText(cur and tostring(c) or "")
    O:RefreshEditor()
end

local function acceptCursor()
    local kind, itemID = GetCursorInfo()
    if kind == "item" and itemID then
        ClearCursor()
        setTarget({ kind = "item", id = itemID })
        return true
    end
end

function O:BuildEditor()
    if editor then return end
    editor = styledFrame("ArtisanLedgerPrices", 380, 470)
    editor:SetPoint("CENTER", -200, 0)
    local x, y = 18, -50

    local slot = CreateFrame("Button", nil, editor, "BackdropTemplate")
    slot:SetSize(40, 40)
    slot:SetPoint("TOPLEFT", x, y)
    slot:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    slot:SetBackdropColor(0, 0, 0, 0.6)
    slot:SetBackdropBorderColor(1, 1, 1, 0.4)
    slot.icon = slot:CreateTexture(nil, "ARTWORK")
    slot.icon:SetPoint("TOPLEFT", 2, -2) slot.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    slot:RegisterForClicks("LeftButtonUp")
    slot:SetScript("OnReceiveDrag", acceptCursor)
    slot:SetScript("OnClick", acceptCursor)
    slot:SetScript("OnEnter", function(self)
        if target and target.kind == "item" then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetItemByID(target.id) GameTooltip:Show()
        end
    end)
    slot:SetScript("OnLeave", function() GameTooltip:Hide() end)
    editor.slot = slot

    editor.name = ns.UI.Text(editor, 13)
    editor.name:SetPoint("TOPLEFT", slot, "TOPRIGHT", 10, -2)
    editor.name:SetWidth(290)
    editor.info = ns.UI.Text(editor, 11)
    editor.info:SetPoint("TOPLEFT", editor.name, "BOTTOMLEFT", 0, -4)
    editor.info:SetWidth(290)
    editor.info:SetWordWrap(true)
    y = y - 60

    local label = ns.UI.Text(editor, 12)
    label:SetPoint("TOPLEFT", x, y)
    label:SetText("My price:")
    editor.g = moneyBox(editor, "|cffffd100g|r", x + 76, y + 3, 6)
    editor.s = moneyBox(editor, "|cffc7c7cfs|r", x + 146, y + 3, 2)
    editor.c = moneyBox(editor, "|cffeda55fc|r", x + 216, y + 3, 2)
    y = y - 30

    local save = ns.UI.Button(editor, "Save", 100, 22)
    save:SetPoint("TOPLEFT", x, y)
    save:SetScript("OnClick", function() O:SavePrice() end)
    local clear = ns.UI.Button(editor, "Use market price", 140, 22)
    clear:SetPoint("LEFT", save, "RIGHT", 8, 0)
    clear:SetScript("OnClick", function()
        if targetKey() then ns.db.prices.manual[targetKey()] = nil ns.PricesChanged() setTarget(target) ns.UI:Refresh() end
    end)
    y = y - 40

    header(editor, "All my prices", x, y)
    y = y - 22
    editor.rows = {}
    for i = 1, EROWS do
        local r = CreateFrame("Button", nil, editor)
        r:SetSize(344, 22)
        r:SetPoint("TOPLEFT", x, y - (i - 1) * 24)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT") r.hl:SetAllPoints() r.hl:SetColorTexture(1, 1, 1, 0.08)
        r.icon = r:CreateTexture(nil, "ARTWORK") r.icon:SetSize(18, 18) r.icon:SetPoint("LEFT", 2, 0)
        r.name = ns.UI.Text(r, 11) r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0) r.name:SetWidth(170)
        r.value = ns.UI.Text(r, 11, "RIGHT") r.value:SetPoint("RIGHT", -70, 0) r.value:SetWidth(90)
        r.del = ns.UI.Button(r, "Remove", 60, 18)
        r.del:SetPoint("RIGHT", 0, 0)
        r.del:SetScript("OnClick", function()
            ns.db.prices.manual[r.key] = nil
            ns.PricesChanged()
            if r.key == targetKey() then setTarget(target) end
            O:RefreshEditor() ns.UI:Refresh()
        end)
        r:SetScript("OnClick", function()
            if r.key > 0 then setTarget({ kind = "item", id = r.key }) else setTarget({ kind = "service", id = -r.key }) end
        end)
        editor.rows[i] = r
    end
    editor:EnableMouseWheel(true)
    editor:SetScript("OnMouseWheel", function(_, d)
        listOffset = math.max(0, listOffset - d)
        O:RefreshEditor()
    end)
    editor.empty = ns.UI.Text(editor, 11)
    editor.empty:SetPoint("TOPLEFT", x, y - 4)
    editor.empty:SetText("|cff888888None yet. Your own prices always win over auction and vendor prices.|r")

    local hint = ns.UI.Text(editor, 10)
    hint:SetPoint("BOTTOMLEFT", 16, 14)
    hint:SetWidth(340)
    hint:SetWordWrap(true)
    hint:SetText("|cffaaaaaaDrag an item from your bags onto the slot, or right-click any row in the ledger. " ..
        "Enchants and other crafts that make no item can be valued here too: right-click them in the Craft Log.|r")

    editor:SetScript("OnShow", function() O:RefreshEditor() end)
    themeFrame(editor, "My Item Prices")
end

function O:RefreshEditor()
    if not editor then return end
    -- target display
    if not target then
        editor.slot.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        editor.name:SetText("|cffaaaaaaDrop an item here|r")
        editor.info:SetText("")
    elseif target.kind == "item" then
        local name, link, _, icon = ns.ItemInfo(target.id)
        editor.slot.icon:SetTexture(icon or 134400)
        editor.name:SetText(link or name or ("Item " .. target.id))
        local ah, stale = ns.Prices:AH(target.id)
        local vendor = ns.Prices:VendorBuy(target.id)
        local sell = select(5, ns.ItemInfo(target.id))
        editor.info:SetText(("|cffaaaaaaAuction: %s%s   Vendor sells: %s   Sells to vendor: %s|r"):format(
            ah and ns.Money(ah) or "-", stale and " (old)" or "", vendor and ns.Money(vendor) or "-",
            (sell and sell > 0) and ns.Money(sell) or "-"))
    else
        local rec = ns.db.recipes[target.id]
        editor.slot.icon:SetTexture(rec and rec.icon or 134400)
        editor.name:SetText((rec and rec.n or "Recipe " .. target.id) .. " |cff888888(service)|r")
        editor.info:SetText("|cffaaaaaaThis craft makes no item. Enter what it's worth to you, e.g. what you charge for it.|r")
    end

    -- list
    local keys = {}
    for k in pairs(ns.db.prices.manual) do keys[#keys + 1] = k end
    local function label(k)
        if k > 0 then return (ns.ItemInfo(k)) or ("Item " .. k) end
        local rec = ns.db.recipes[-k]
        return (rec and rec.n or ("Recipe " .. -k)) .. " (service)"
    end
    table.sort(keys, function(a, b) return label(a) < label(b) end)
    listOffset = math.min(listOffset, math.max(0, #keys - EROWS))
    for i = 1, EROWS do
        local r, k = editor.rows[i], keys[listOffset + i]
        if k then
            r.key = k
            local icon = k > 0 and select(4, ns.ItemInfo(k)) or (ns.db.recipes[-k] and ns.db.recipes[-k].icon)
            r.icon:SetTexture(icon or 134400)
            r.name:SetText(label(k))
            r.value:SetText(ns.Money(ns.db.prices.manual[k]))
            r:Show()
        else
            r:Hide()
        end
    end
    editor.empty:SetShown(#keys == 0)
end

function O:SavePrice()
    if not target then return end
    local g = tonumber(editor.g:GetText()) or 0
    local s = tonumber(editor.s:GetText()) or 0
    local c = tonumber(editor.c:GetText()) or 0
    local total = g * 10000 + math.min(s, 99) * 100 + math.min(c, 99)
    ns.db.prices.manual[targetKey()] = total
    ns.PricesChanged()
    for _, e in ipairs({ editor.g, editor.s, editor.c }) do e:ClearFocus() end
    O:RefreshEditor()
    ns.UI:Refresh()
end

function O:OpenEditor(t)
    self:BuildEditor()
    editor:Show()
    if t then setTarget(t) else O:RefreshEditor() end
end

-- Right-click on a ledger row
function O:EditPriceFor(entry)
    local out = entry.out or (entry.e and entry.e.out)
    if out then return self:OpenEditor({ kind = "item", id = out }) end
    local id = entry.id or (entry.e and (entry.e.recipeID or entry.e.id))
    if id and ns.db.recipes[id] then return self:OpenEditor({ kind = "service", id = id }) end
end

------------------------------------------------------------------------
-- The game's own AddOns settings list + the addon compartment
------------------------------------------------------------------------
function O:OnLogin()
    local canvas = CreateFrame("Frame")
    canvas.name = "Artisan Ledger"
    local t = canvas:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    t:SetPoint("TOPLEFT", 16, -16)
    t:SetText("Artisan Ledger")
    local d = canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
    d:SetWidth(520) d:SetJustifyH("LEFT")
    d:SetText("Profit tracking, unlearned and reputation recipes. Everything is set up in its own window:")
    local b1 = CreateFrame("Button", nil, canvas, "UIPanelButtonTemplate")
    b1:SetSize(180, 24) b1:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -12)
    b1:SetText("Open the ledger")
    b1:SetScript("OnClick", function() ns.Ledger:Toggle() end)
    local b2 = CreateFrame("Button", nil, canvas, "UIPanelButtonTemplate")
    b2:SetSize(180, 24) b2:SetPoint("LEFT", b1, "RIGHT", 10, 0)
    b2:SetText("Open options")
    b2:SetScript("OnClick", function() O:Toggle() end)
    local b3 = CreateFrame("Button", nil, canvas, "UIPanelButtonTemplate")
    b3:SetSize(180, 24) b3:SetPoint("TOPLEFT", b1, "BOTTOMLEFT", 0, -8)
    b3:SetText("Show minimap button")
    b3:SetScript("OnClick", function() S().minimap.hide = false ns.Minimap:Update() O:Refresh() end)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local cat = Settings.RegisterCanvasLayoutCategory(canvas, "Artisan Ledger")
        Settings.RegisterAddOnCategory(cat)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(canvas)
    end
end

-- Addon compartment (the addon list button by the minimap), declared in the .toc
function ArtisanLedger_OnAddonCompartmentClick(_, button)
    if button == "RightButton" then O:Toggle() else ns.Ledger:Toggle() end
end

ns.On("AUCTION_HOUSE_SHOW", function() C_Timer.After(0.1, function() O:Refresh() end) end)
ns.On("AUCTION_HOUSE_CLOSED", function() O:Refresh() end)
