-- At the mailbox: what your other characters need (their shopping lists) that you're carrying.
-- "Send" fills the mail: recipient, subject, and the stacks from your bags. You press Send.
local _, ns = ...
local MH = ns.Module("MailHelp")

local panel
local ROWS = 8
local MAX_ATTACH = ATTACHMENTS_MAX_SEND or 12

-- { who (name), c (character), id, missing, have (in your bags) }
function MH:Wants()
    local out = {}
    local me = ns.char
    for _, c in ipairs(ns.Alts:Characters()) do
        if c ~= me and c.name and (not c.faction or not me.faction or c.faction == me.faction) then
            for _, n in ipairs(ns.Shopping:NeedsOf(c)) do
                local mine = ns.Bank:Bags(n.id)
                if mine > 0 then
                    out[#out + 1] = { who = c.name, c = c, id = n.id, missing = n.missing, have = mine }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.who ~= b.who then return a.who < b.who end
        return a.id < b.id
    end)
    return out
end

-- Your stacks of an item: { {bag, slot, count} }, smallest first (so we send close to what's needed)
local function stacks(itemID)
    local out = {}
    local C = C_Container
    if not C then return out end
    for bag = 0, (NUM_BAG_SLOTS or 4) + 1 do
        for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
            local info = C.GetContainerItemInfo(bag, slot)
            if info and info.itemID == itemID and not info.isLocked then
                out[#out + 1] = { bag = bag, slot = slot, count = info.stackCount or 1 }
            end
        end
    end
    table.sort(out, function(a, b) return a.count < b.count end)
    return out
end
MH.Stacks = stacks

local function freeAttachment()
    for i = 1, MAX_ATTACH do
        if not (GetSendMailItem and GetSendMailItem(i)) then return i end
    end
end

-- Fill the open mail with what `w.who` needs of `w.id`. Returns how many were attached.
function MH:Fill(w)
    if not (SendMailFrame and ClickSendMailItemButton and C_Container and C_Container.PickupContainerItem) then
        ns.Print("Open the mailbox first.")
        return 0
    end
    if not SendMailFrame:IsShown() and MailFrameTab_OnClick then pcall(MailFrameTab_OnClick, nil, 2) end
    local box = SendMailNameEditBox
    local current = box and box:GetText() or ""
    if current ~= "" and current ~= w.who and freeAttachment() ~= 1 then
        ns.Print("This mail is already going to " .. current .. ". Send it first, then fill one for " .. w.who .. ".")
        return 0
    end
    if box then box:SetText(w.who) end
    if SendMailSubjectEditBox and (SendMailSubjectEditBox:GetText() or "") == "" then
        SendMailSubjectEditBox:SetText("Materials from " .. (ns.char.name or "your alt"))
    end
    local want = math.min(w.missing, w.have)
    local sent = 0
    local left = stacks(w.id)
    while sent < want and #left > 0 do
        -- the smallest stack that covers what's left, else the biggest one (sends close to what's needed)
        local need, pick = want - sent, nil
        for i, st in ipairs(left) do if st.count >= need then pick = i break end end
        pick = pick or #left
        local st = table.remove(left, pick)
        local slot = freeAttachment()
        if not slot then ns.Print("The mail is full (" .. MAX_ATTACH .. " attachments). Send it and fill another.") break end
        C_Container.PickupContainerItem(st.bag, st.slot)
        ClickSendMailItemButton(slot)
        if CursorHasItem and CursorHasItem() then ClearCursor() break end
        sent = sent + st.count
    end
    local name = ns.ItemInfo(w.id) or "items"
    if sent > 0 then
        ns.Print(("Attached %d %s for %s (needs %d). Check the mail and press Send."):format(sent, name, w.who, w.missing))
    end
    return sent
end

------------------------------------------------------------------------
-- The panel beside the mailbox
------------------------------------------------------------------------
local function build()
    if panel then return end
    local T = ns.UI.theme or ns.Themes.list.Default
    panel = CreateFrame("Frame", "ArtisanLedgerMailHelp", UIParent)
    panel:SetSize(330, 60 + ROWS * 26)
    panel:SetFrameStrata("MEDIUM")
    panel:Hide()
    ns.Skin:Apply(panel, T, ns.UI.themeKey)
    panel.title = ns.UI.Text(panel, 14) panel.title:SetPoint("TOPLEFT", 14, -12)
    panel.title:SetText("Your characters need")
    panel.title:SetTextColor(T.titleColor[1], T.titleColor[2], T.titleColor[3])
    panel.close = ns.UI.Button(panel, "X", 22, 20) panel.close:SetPoint("TOPRIGHT", -8, -8) ns.UI:SetKind(panel.close, "ghost")
    panel.close:SetScript("OnClick", function() panel:Hide() MH.dismissed = true end)
    panel.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, panel)
        r:SetSize(306, 24)
        r:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 26)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT") r.hl:SetAllPoints() r.hl:SetColorTexture(1, 1, 1, 0.07)
        r.icon = r:CreateTexture(nil, "ARTWORK") r.icon:SetSize(20, 20) r.icon:SetPoint("LEFT", 2, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.l = ns.UI.Text(r, 12) r.l:SetPoint("LEFT", r.icon, "RIGHT", 6, 0) r.l:SetPoint("RIGHT", -62, 0) r.l:SetWordWrap(false)
        r.send = ns.UI.Button(r, "Send", 54, 20) r.send:SetPoint("RIGHT", 0, 0) ns.UI:SetKind(r.send, "ghost")
        r.send:SetScript("OnClick", function(self) local w = self:GetParent().w if w then MH:Fill(w) end end)
        r:SetScript("OnEnter", function(self)
            local w = self.w
            if not w then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(w.id)
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(w.who .. " still needs", w.missing, 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddDoubleLine("You're carrying", w.have, 0.8, 0.8, 0.8, 1, 1, 1)
            GameTooltip:AddLine("Send fills the mail; you press Send.", 0.5, 0.8, 1, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:SetScript("OnClick", function(self)
            if self.w and IsModifiedClick("CHATLINK") then ns.UI:ItemShiftClick(self.w.id) end
        end)
        panel.rows[i] = r
    end
    panel.more = ns.UI.Text(panel, 11) panel.more:SetPoint("BOTTOMLEFT", 14, 10)
end

function MH:Refresh()
    local host = MailFrame
    if not (host and host:IsShown()) or self.dismissed then if panel then panel:Hide() end return end
    local wants = self:Wants()
    if #wants == 0 then if panel then panel:Hide() end return end
    build()
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 8, 0)
    for i, r in ipairs(panel.rows) do
        local w = wants[i]
        r.w = w
        if w then
            local _, _, _, icon = ns.ItemInfo(w.id)
            if not icon and C_Item and C_Item.GetItemIconByID then icon = C_Item.GetItemIconByID(w.id) end
            r.icon:SetTexture(icon or 134400)
            r.l:SetText("|cff80c8ff" .. w.who .. "|r  " .. (ns.ItemInfo(w.id) or ("item " .. w.id)) ..
                " |cffffd100x" .. math.min(w.missing, w.have) .. "|r" .. (w.have < w.missing and (" |cff9a9a9aof " .. w.missing .. "|r") or ""))
            r:Show()
        else r:Hide() end
    end
    local n = math.min(#wants, ROWS)
    panel:SetHeight(48 + n * 26 + (#wants > ROWS and 18 or 0))
    panel.more:SetText(#wants > ROWS and ("|cff9a9a9a+" .. (#wants - ROWS) .. " more|r") or "")
    panel:Show()
end

ns.On("MAIL_SHOW", function() MH.dismissed = false C_Timer.After(0.3, function() MH:Refresh() end) end)
ns.On("MAIL_CLOSED", function() if panel then panel:Hide() end end)
ns.On("BAG_UPDATE_DELAYED", function() if panel and panel:IsShown() then MH:Refresh() end end)
