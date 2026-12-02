-- The ledger opens beside your profession window. That's all: it never hides, moves, resizes or
-- closes Blizzard's window, and never puts anything on top of it. The two stay independent:
-- closing the ledger leaves your profession open, and you craft in Blizzard's window as normal.
local _, ns = ...
local C = ns.Module("Craft")

local openedByUs = false -- the ledger was opened because a profession opened

local function host()
    return (ProfessionsFrame and ProfessionsFrame:IsShown() and ProfessionsFrame)
        or (TradeSkillFrame and TradeSkillFrame:IsShown() and TradeSkillFrame)
end

-- "dock": open beside the profession window. "separate": don't open it automatically.
local function mode()
    local m = ns.db.settings.craftMode
    if m == "replace" then m = "dock" ns.db.settings.craftMode = "dock" end -- the old replace mode is gone
    return m or "dock"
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

ns.On("TRADE_SKILL_SHOW", function()
    if mode() ~= "dock" or not isOwnProfession() then return end
    -- wait for the recipe scan (it tells us which profession this is), then dock beside the window
    C_Timer.After(0.7, function()
        local h = host()
        if not h then return end
        ns.viewChar = nil
        local ok, err = pcall(ns.Side.Open, ns.Side, h)
        if ok then openedByUs = true
        else ns.Print("The ledger panel couldn't open beside your profession window: " .. tostring(err)) end
    end)
end)

ns.On("TRADE_SKILL_CLOSE", function()
    if openedByUs then
        openedByUs = false
        ns.Side:Close()
    end
end)

-- Kept so older calls do nothing: the ledger no longer changes Blizzard's window in any way
function C:IsBlizzardHidden() return false end
function C:ShowBlizzard() end
function C:HideBlizzard() end
function C:OnLedgerHidden() end
