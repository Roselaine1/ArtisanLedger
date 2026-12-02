-- Remembers what's in each character's bank, so shopping lists and craft counts can include it
local _, ns = ...
local Bank = ns.Module("Bank")

-- Every container that isn't one of your bags: bank, bank bags, reagent bank, character bank tabs
local function bankBagIDs()
    local ids, seen = {}, {}
    local function add(id)
        if id and not seen[id] and not (id >= 0 and id <= 5) then seen[id] = true ids[#ids + 1] = id end
    end
    if Enum and Enum.BagIndex then
        for k, v in pairs(Enum.BagIndex) do
            if type(v) == "number" and not tostring(k):find("Account") and not tostring(k):find("Keyring") then add(v) end
        end
    end
    add(-1) add(-3)
    for id = 6, 12 do add(id) end
    return ids
end

function Bank:Scan()
    if not (C_Container and ns.char) then return end
    local counts = {}
    for _, bag in ipairs(bankBagIDs()) do
        local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
        if ok and n and n > 0 then
            for slot = 1, n do
                local ok2, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
                if ok2 and info and info.itemID then counts[info.itemID] = (counts[info.itemID] or 0) + (info.stackCount or 1) end
            end
        end
    end
    ns.char.bank = { items = counts, t = time() }
end

function Bank:Count(itemID, who)
    local b = (who or ns.char) and (who or ns.char).bank
    return b and b.items and b.items[itemID] or 0
end

function Bank:Known(who)
    local b = (who or ns.char) and (who or ns.char).bank
    return b and b.t
end

-- In your bags (including the reagent bag) right now
function Bank:Bags(itemID)
    if C_Item and C_Item.GetItemCount then
        local ok, n = pcall(C_Item.GetItemCount, itemID, false, false, true)
        if ok and n then return n end
    end
    return GetItemCount and GetItemCount(itemID) or 0
end

function Bank:Have(itemID)
    return self:Bags(itemID) + self:Count(itemID)
end

ns.On("BANKFRAME_OPENED", function() Bank.isOpen = true Bank:Scan() end)
ns.On("BAG_UPDATE_DELAYED", function() if Bank.isOpen then Bank:Scan() end end)
ns.On("BANKFRAME_CLOSED", function() if Bank.isOpen then Bank:Scan() end Bank.isOpen = false end)
