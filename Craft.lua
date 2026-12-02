-- What happens when you open one of your professions. Three choices (Options > Crafting):
--   "replace": the ledger becomes your crafting window. Blizzard's window is hidden the way
--              Skillet does it on Forever: its OnHide script is set aside first, so hiding it
--              doesn't close the profession. Closing the ledger closes the profession, and
--              the "Blizzard window" button brings the normal window back for this visit.
--   "dock":     the ledger panel opens beside Blizzard's window, which is left alone.
--   "separate": nothing opens by itself.
local _, ns = ...
local C = ns.Module("Craft")

local openedByUs = false   -- the side panel was opened because a profession opened
local replacing = false    -- the ledger is standing in for Blizzard's window right now
local allowBlizzard = false -- you asked for Blizzard's window on this visit
local savedOnHide, hidden = nil, false
local closing = false      -- we're closing the profession ourselves

local function host()
    return (ProfessionsFrame and ProfessionsFrame:IsShown() and ProfessionsFrame)
        or (TradeSkillFrame and TradeSkillFrame:IsShown() and TradeSkillFrame)
end

local function mode()
    local m = ns.db.settings.craftMode
    -- "replace" is gone: Forever blocks addons from crafting, so Blizzard's window has to stay
    if m ~= "dock" and m ~= "separate" then m = "dock" end
    return m
end
C.Mode = mode

local function isOwnProfession()
    local T = C_TradeSkillUI
    if not T then return false end
    for _, fn in ipairs({ T.IsTradeSkillLinked, T.IsTradeSkillGuild, T.IsNPCCrafting }) do
        if fn then
            local ok, v = pcall(fn)
            if ok and v then return false end
        end
    end
    return true
end

local function inCombat() return InCombatLockdown and InCombatLockdown() end

------------------------------------------------------------------------
-- Hiding and restoring Blizzard's window
------------------------------------------------------------------------
local function hideBlizzard()
    local pf = ProfessionsFrame
    if not pf or inCombat() then return false end
    if not hidden then
        savedOnHide = pf:GetScript("OnHide")
        pf:SetScript("OnHide", nil) -- so hiding it doesn't close the profession
        hidden = true
    end
    if pf:IsShown() then
        if not pcall(HideUIPanel, pf) then pf:Hide() end
    end
    return true
end

local function restoreBlizzard(show)
    local pf = ProfessionsFrame
    if pf and hidden then
        pf:SetScript("OnHide", savedOnHide)
        hidden, savedOnHide = false, nil
    end
    if show and pf and not pf:IsShown() then pcall(ShowUIPanel, pf) end
end

-- Blizzard shows its window on the same event we hear; hide it again whenever it pops up
local hooked = false
local function hookBlizzard()
    if hooked or not ProfessionsFrame then return end
    hooked = true
    ProfessionsFrame:HookScript("OnShow", function()
        if replacing and not allowBlizzard then C_Timer.After(0, hideBlizzard) end
    end)
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local function openReplace()
    hookBlizzard()
    if not hideBlizzard() then return false end
    replacing = true
    -- the recipe scan tells us which profession this is; open the ledger on it once it's done
    C_Timer.After(0.7, function()
        if not replacing then return end
        hideBlizzard()
        ns.viewChar = nil
        local ok, err = pcall(ns.Ledger.OpenCrafting, ns.Ledger, ns.Recipes.currentProfession)
        if not ok then
            ns.Print("The ledger couldn't open as your crafting window: " .. tostring(err))
            C:UseBlizzard()
        end
    end)
    return true
end

local function openDock()
    C_Timer.After(0.7, function()
        local h = host()
        if not h then return end
        ns.viewChar = nil
        local ok, err = pcall(ns.Side.Open, ns.Side, h)
        if ok then openedByUs = true
        else ns.Print("The ledger panel couldn't open beside your profession window: " .. tostring(err)) end
    end)
end

ns.On("TRADE_SKILL_SHOW", function()
    if not isOwnProfession() then
        -- someone else's recipes (a link, guild): Blizzard's window shows them
        if replacing then C:UseBlizzard() end
        return
    end
    local m = mode()
    if m == "replace" and not allowBlizzard then
        if not openReplace() then openDock() end -- in combat: dock beside it instead
    elseif m == "dock" or (m == "replace" and allowBlizzard) then
        openDock()
    end
end)

ns.On("TRADE_SKILL_CLOSE", function()
    if openedByUs then
        openedByUs = false
        ns.Side:Close()
    end
    restoreBlizzard(false)
    allowBlizzard = false
    if replacing then
        replacing = false
        closing = true
        ns.Ledger:CloseCrafting()
        closing = false
    end
end)

------------------------------------------------------------------------
-- Called by the ledger window
------------------------------------------------------------------------
function C:IsReplacing() return replacing end

-- You closed the ledger while it was your crafting window: close the profession too
function C:OnLedgerHidden()
    if not replacing or closing then return end
    replacing = false
    restoreBlizzard(false)
    if C_TradeSkillUI and C_TradeSkillUI.CloseTradeSkill then pcall(C_TradeSkillUI.CloseTradeSkill) end
end

-- "Blizzard window": put the normal window back for this visit, with the panel beside it
function C:UseBlizzard()
    allowBlizzard = true
    local was = replacing
    replacing = false
    restoreBlizzard(true)
    if was then
        closing = true
        ns.Ledger:CloseCrafting()
        closing = false
        openDock()
    end
end

function C:IsBlizzardHidden() return hidden end
function C:ShowBlizzard() C:UseBlizzard() end
function C:HideBlizzard() if replacing then hideBlizzard() end end

-- 2.2: the ledger replaces the crafting window by default (you asked for it); switch back in Options
function C:OnLogin()
    local s = ns.db.settings
    s.craftModeV22 = true
    if s.craftMode == "replace" or s.craftMode == nil then s.craftMode = "dock" end
end
