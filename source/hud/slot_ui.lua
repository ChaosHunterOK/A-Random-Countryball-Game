local love = require "love"
local lg = love.graphics
local utils = require("source.utils.utils")
local ModAPI = require("source.api.mod")

local SlotUI = {}
SlotUI.invBar = lg.newImage("image/ui/bar/inv.png")

local baseFuel = {
    stick = 2,
    oak = 5,
    wood_planks = 3,
    log_pile = 8,
    lignite_coal = 5,
    bituminous_coal = 8,
    anthracite_coal = 12,
}

local fuelRegistry = ModAPI.registry("fuel")
for id, duration in pairs(baseFuel) do
    if not fuelRegistry:get(id) then
        fuelRegistry:register(id, {value = duration}, nil)
    end
end

local function getLayout(anim)
    local scale = math.min(lg.getWidth() / 1000, lg.getHeight() / 525)
    local slotW = SlotUI.invBar:getWidth() * scale
    local slotH = SlotUI.invBar:getHeight() * scale
    local spacing = 8 * scale
    local totalWidth = (slotW + spacing) * 2
    local startX = (lg.getWidth() - totalWidth) / 2
    local startY = lg.getHeight() / 2 + 355 * (1 - anim) - 100
    return scale, slotW, slotH, spacing, startX, startY
end

function SlotUI.draw(station, inventory, itemTypes)
    if station.anim <= 0 then return end

    local scale, slotW, slotH, spacing, startX, startY = getLayout(station.anim)
    local mx, my = love.mouse.getPosition()
    station.hoveredItem = nil

    lg.setColor(0, 0, 0, station.bgAlpha)
    lg.rectangle("fill", 0, 0, lg.getWidth(), lg.getHeight())

    for i = 1, 4 do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local x = startX + col * (slotW + spacing)
        local y = startY + row * (slotH + spacing)
        local slot = station.slots[i]

        lg.setColor(1, 1, 1, 1)
        lg.draw(SlotUI.invBar, x, y, 0, scale, scale)

        local itemDef = slot and itemTypes[slot.type]
        if itemDef and itemDef.img then
            local itemImg = itemDef.img
            lg.draw(itemImg, x + (slotW - itemImg:getWidth() * scale) / 2, y + (slotH - itemImg:getHeight() * scale) / 2, 0, scale, scale)
            utils.drawTextWithBorder(slot.count, x + 16 * scale, y + 8 * scale)
        end

        if slot and mx >= x and mx <= x + slotW and my >= y and my <= y + slotH then
            station.hoveredItem = slot.type
        end
    end

    if station.hoveredItem and itemTypes[station.hoveredItem] then
        lg.setColor(0, 0, 0, 0.7)
        local name = string.gsub(station.hoveredItem, "_", " ")
        local w = lg.getFont():getWidth(name) + 10
        local h = lg.getFont():getHeight() + 6
        lg.rectangle("fill", mx + 8, my - h - 8, w, h)
        lg.setColor(1, 1, 1, 1)
        utils.drawTextWithBorder(name, mx + 12, my - h - 4)
    end
end

function SlotUI.mousepressed(station, mx, my, button, inventory, itemTypes)
    station.lastMousePress = nil
    if not station.open then return false end
    if button ~= 1 and button ~= 2 then return false end

    local scale, slotW, slotH, spacing, startX, startY = getLayout(station.anim)
    for i = 1, 4 do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local x = startX + col * (slotW + spacing)
        local y = startY + row * (slotH + spacing)

        if mx >= x and mx <= x + slotW and my >= y and my <= y + slotH then
            station.lastMousePress = {x = mx, y = my, button = button}
            local slot = station.slots[i]
            local heldType = inventory.heldItem

            if not heldType then
                if not slot then return true end
                inventory.heldItem = slot.type
                inventory.heldCount = button == 1 and slot.count or 1
                inventory.heldDurability = slot.durability
                slot.count = slot.count - inventory.heldCount
                if slot.count <= 0 then station.slots[i] = nil end
                return true
            end

            local heldCount = inventory.heldCount or 1
            local heldDef = itemTypes[heldType]
            local stackLimit = (heldDef and heldDef.stack) or 1
            if not slot then
                local count = button == 1 and math.min(heldCount, stackLimit) or 1
                station.slots[i] = {
                    type = heldType,
                    count = count,
                    durability = inventory.heldDurability,
                }
                inventory.heldCount = heldCount - count
            elseif slot.type == heldType then
                local amount = button == 1 and math.min(heldCount, stackLimit - slot.count)
                    or (slot.count < stackLimit and 1 or 0)
                slot.count = slot.count + amount
                inventory.heldCount = heldCount - amount
            elseif button == 1 then
                local incomingDurability = inventory.heldDurability
                inventory.heldItem = slot.type
                inventory.heldCount = slot.count
                inventory.heldDurability = slot.durability
                station.slots[i] = {
                    type = heldType,
                    count = heldCount,
                    durability = incomingDurability,
                }
            end

            if inventory.heldCount <= 0 then
                inventory:clearHeld()
            end
            return true
        end
    end
    return false
end

local function findFuel(station, inputIndex)
    for i = 1, 4 do
        local slot = station.slots[i]
        if i ~= inputIndex and slot and slot.count > 0 then
            local fuel = ModAPI.get("fuel", slot.type)
            if fuel and type(fuel.value) == "number" and fuel.value > 0 then
                return slot, i, fuel.value
            end
        end
    end
end

local function findInput(station, getRecipe)
    for i = 1, 4 do
        local slot = station.slots[i]
        if slot and slot.count > 0 then
            local recipe = getRecipe(slot.type)
            if recipe then return slot, i, recipe end
        end
    end
end

local function outputCount(recipe)
    if type(recipe.output) == "table" then
        return recipe.output.count or 1
    end
    return recipe.outputCount or 1
end

local function outputType(recipe)
    if type(recipe.output) == "table" then
        return recipe.output.type
    end
    return recipe.output
end

local function canFitOutput(inventory, itemType, count, itemTypes)
    if type(itemType) ~= "string" or type(count) ~= "number"
        or count < 1 or count % 1 ~= 0 then
        return false
    end
    local stackLimit = (itemTypes[itemType] and itemTypes[itemType].stack) or 1
    local capacity = 0
    for i = 1, inventory.maxSlots do
        local slot = inventory.items[i]
        if not slot then
            capacity = capacity + stackLimit
        elseif slot.type == itemType then
            capacity = capacity + stackLimit - slot.count
        end
    end
    return capacity >= count
end

function SlotUI.ignite(station, itemTypes, getRecipe)
    local target = station.target
    if not target then return false end
    if target.stationBurning then return true, false end

    local inputSlot, inputIndex, recipe = findInput(station, getRecipe)
    if not inputSlot or not recipe then return false end
    local fuelRemaining = target.stationFuelRemaining
    if type(fuelRemaining) ~= "number" or fuelRemaining ~= fuelRemaining then
        fuelRemaining = 0
        target.stationFuelRemaining = 0
    end
    if fuelRemaining <= 0 then
        local fuelSlot = findFuel(station, inputIndex)
        if not fuelSlot then return false end
    end
    target.stationBurning = true
    return true, true
end

function SlotUI.updatePlacement(placement, dt, inventory, itemTypes, getRecipe)
    if not placement.stationBurning then return end

    local remaining = dt
    while remaining > 0 and placement.stationBurning do
        local station = {slots = placement.stationSlots or {}}
        local inputSlot, inputIndex, recipe = findInput(station, getRecipe)
        if not inputSlot or not recipe then
            placement.stationBurning = false
            placement.stationProgress = 0
            placement.stationDuration = nil
            placement.stationWorkItem = nil
            break
        end

        local resultType = outputType(recipe)
        local resultCount = outputCount(recipe)
        if not canFitOutput(inventory, resultType, resultCount, itemTypes) then
            placement.stationBurning = false
            break
        end

        local duration = recipe.duration or 6
        if type(duration) ~= "number" or duration <= 0 or duration ~= duration then duration = 6 end
        if placement.stationDuration ~= duration or placement.stationWorkItem ~= inputSlot.type then
            placement.stationProgress = 0
            placement.stationDuration = duration
            placement.stationWorkItem = inputSlot.type
        end
        if type(placement.stationProgress) ~= "number" or placement.stationProgress ~= placement.stationProgress then
            placement.stationProgress = 0
        end
        if type(placement.stationFuelRemaining) ~= "number"
            or placement.stationFuelRemaining ~= placement.stationFuelRemaining then
            placement.stationFuelRemaining = 0
        end

        if placement.stationFuelRemaining <= 0 then
            local fuelSlot, fuelIndex, fuelDuration = findFuel(station, inputIndex)
            if not fuelSlot then
                placement.stationBurning = false
                break
            end
            fuelSlot.count = fuelSlot.count - 1
            if fuelSlot.count <= 0 then placement.stationSlots[fuelIndex] = nil end
            placement.stationFuelRemaining = fuelDuration
        end

        local workTime = math.min(remaining, placement.stationFuelRemaining,
            duration - placement.stationProgress)
        placement.stationProgress = placement.stationProgress + workTime
        placement.stationFuelRemaining = placement.stationFuelRemaining - workTime
        remaining = remaining - workTime

        if placement.stationProgress >= duration then
            if not inventory:add(resultType, resultCount, itemTypes) then
                placement.stationBurning = false
                break
            end
            inputSlot.count = inputSlot.count - 1
            if inputSlot.count <= 0 then placement.stationSlots[inputIndex] = nil end
            placement.stationProgress = 0
            placement.stationDuration = nil
            placement.stationWorkItem = nil
        end
    end
end

return SlotUI
