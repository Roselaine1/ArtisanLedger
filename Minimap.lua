-- Minimap button: left-click the ledger, right-click options, drag to move
local _, ns = ...
local MM = ns.Module("Minimap")

local btn

local function settings() return ns.db.settings.minimap end

local function place()
    if not btn then return end
    local angle = math.rad(settings().angle or 200)
    local x, y = math.cos(angle), math.sin(angle)
    local w = (Minimap:GetWidth() / 2) + 5
    local h = (Minimap:GetHeight() / 2) + 5
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape == "SQUARE" then
        -- push out to the edge of a square minimap
        local m = math.max(math.abs(x), math.abs(y))
        x, y = x / m, y / m
    end
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
end

local function onDragUpdate()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    px, py = px / scale, py / scale
    settings().angle = math.deg((math.atan2 or math.atan)(py - my, px - mx)) % 360
    place()
end

local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    local t = ns.UI.theme or ns.Themes.list.Default
    GameTooltip:AddLine(t.title, t.titleColor[1], t.titleColor[2], t.titleColor[3])
    local s, tot = ns.session, ns.char.totals
    GameTooltip:AddDoubleLine("This session (" .. s.crafts .. " crafts)", ns.Profit(s.value - s.cost), 0.9, 0.9, 0.9)
    GameTooltip:AddDoubleLine("All time (" .. tot.crafts .. " crafts)", ns.Profit(tot.value - tot.cost), 0.9, 0.9, 0.9)
    local favor = ns.Rep and ns.Rep:Favor()
    if favor then GameTooltip:AddDoubleLine("Merchant's Favor", tostring(favor), 0.9, 0.9, 0.9, 1, 1, 1) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-click: open the ledger", 0.5, 0.8, 1)
    GameTooltip:AddLine("Right-click: options", 0.5, 0.8, 1)
    if not settings().lock then GameTooltip:AddLine("Drag: move this button", 0.5, 0.8, 1) end
    GameTooltip:Show()
end

function MM:Create()
    if btn or not Minimap then return end
    btn = CreateFrame("Button", "ArtisanLedgerMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)

    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
    btn.icon:SetSize(17, 17)
    btn.icon:SetPoint("TOPLEFT", 7, -6)
    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- race-coloured ring behind the standard border
    btn.ring = btn:CreateTexture(nil, "BORDER")
    btn.ring:SetTexture("Interface\\AddOns\\ArtisanLedger\\Media\\FX\\glow")
    btn.ring:SetBlendMode("ADD")
    btn.ring:SetSize(34, 34)
    btn.ring:SetPoint("CENTER", btn.icon, "CENTER")

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    btn:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then ns.Options:Toggle() else ns.Ledger:Toggle() end
    end)
    btn:SetScript("OnDragStart", function(self)
        if settings().lock then return end
        self:SetScript("OnUpdate", onDragUpdate)
    end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnEnter", tooltip)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- a little pulse when a craft makes a profit
    local ag = btn.ring:CreateAnimationGroup()
    local a1 = ag:CreateAnimation("Alpha") a1:SetFromAlpha(0.4) a1:SetToAlpha(1) a1:SetDuration(0.2) a1:SetOrder(1)
    local a2 = ag:CreateAnimation("Alpha") a2:SetFromAlpha(1) a2:SetToAlpha(0.4) a2:SetDuration(0.6) a2:SetOrder(2)
    btn.pulse = ag

    place()
    self:Update()
end

function MM:Update()
    if not btn then return end
    local t = ns.UI.theme or ns.Themes.list.Default
    btn.ring:SetVertexColor(t.titleColor[1], t.titleColor[2], t.titleColor[3])
    btn.ring:SetAlpha(0.4)
    btn:SetShown(not settings().hide)
    place()
end

function MM:Pulse()
    if btn and btn:IsShown() and btn.pulse then btn.pulse:Stop() btn.pulse:Play() end
end

function MM:OnLogin()
    self:Create()
end
