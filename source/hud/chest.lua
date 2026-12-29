local love = require "love"
local lg = love.graphics
local utils = require("source.utils.utils")
local tweens = require("source.utils.tweens")
local Audio = require("source.audio")
local ModAPI = require("source.api.mod")
local Chest = {}
Chest.open = false
Chest.anim = 0
Chest.timer = 0
Chest.duration = 0.525
Chest.bgAlpha = 0
Chest.invBar = lg.newImage("image/ui/bar/inv.png")
Chest.outputBar = lg.newImage("image/ui/bar/give.png")
Chest.draggingSlot = nil
Chest.hoveredItem = nil
Chest.slots = {}
Chest.cols = 5
Chest.rows = 3

function Chest:initSlots(cols, rows, existingSlots)
    self.cols = cols or 5
    self.rows = rows or 3
    local count = self.cols * self.rows
    local newSlots= {}
    for i = 1, count do
        newSlots[i] = existingSlots and existingSlots[i] or nil
    end
    self.slots = newSlots
end

Chest:initSlots(Chest.cols, Chest.rows)

function Chest:getLayout(scale)
    local barWidth = self.invBar:getWidth() * scale
    local barHeight = self.invBar:getHeight() * scale
    local spacing = 8 * scale
    local totalWidth = (barWidth + spacing) * self.cols - spacing
    local totalHeight = (barHeight + spacing) * self.rows - spacing

    local startX = (lg.getWidth() - totalWidth) / 2
    local startY = lg.getHeight() / 2 + 355 * (1 - self.anim) - 100 - (totalHeight - (barHeight * 2 + spacing)) / 2

    local outputX = startX + totalWidth + spacing * 2
    local outputY = startY + (totalHeight - barHeight) / 2

    return {
        barWidth = barWidth,
        barHeight = barHeight,
        spacing = spacing,
        totalWidth = totalWidth,
        totalHeight = totalHeight,
        startX = startX,
        startY = startY,
        outputX = outputX,
        outputY = outputY,
    }
end

function Chest:getSlotRect(index, layout)
    local col = (index - 1) % self.cols
    local row = math.floor((index - 1) / self.cols)
    local x = layout.startX + col * (layout.barWidth + layout.spacing)
    local y = layout.startY + row * (layout.barHeight + layout.spacing)
    return x, y, layout.barWidth, layout.barHeight
end

function Chest:getSlotAt(mx, my)
    local scale = math.min(lg.getWidth() / 1000, lg.getHeight() / 525)
    local layout = self:getLayout(scale)
    local count = self.cols * self.rows

    for i = 1, count do
        local x, y, w, h = self:getSlotRect(i, layout)
        if mx >= x and mx <= x + w and my >= y and my <= y + h then
            return i
        end
    end

    if mx >= layout.outputX and mx <= layout.outputX + layout.barWidth
        and my >= layout.outputY and my <= layout.outputY + layout.barHeight then
        return "output"
    end

    return nil
end

function Chest:animateToOpen(open)
    tweens.cancelProperty(self, "anim")
    tweens.cancelProperty(self, "bgAlpha")
    self.timer = 0
    local targetAnim = open and 1 or 0
    local targetAlpha = open and 0.25 or 0
    tweens.to(self, "anim", targetAnim, self.duration, tweens.easeInOutQuad)
    tweens.to(self, "bgAlpha", targetAlpha, self.duration, tweens.easeInOutQuad)
end

function Chest:draw(inventory, itemTypes, items)
    if self.anim <= 0 then return end
    if not self.slots or #self.slots < self.cols * self.rows then
        self:initSlots(self.cols, self.rows, self.slots)
    end

    local scale = math.min(lg.getWidth() / 1000, lg.getHeight() / 525)
    local layout = self:getLayout(scale)
    self.hoveredItem = nil

    lg.setColor(0, 0, 0, self.bgAlpha)
    lg.rectangle("fill", 0, 0, lg.getWidth(), lg.getHeight())

    local mx, my = love.mouse.getPosition()
    local count = self.cols * self.rows

    for i = 1, count do
        local x, y, barWidth, barHeight = self:getSlotRect(i, layout)
        local slot = self.slots[i]

        lg.setColor(1, 1, 1, 1)
        lg.draw(self.invBar, x, y, 0, scale, scale)

        local slotDef = slot and slot.type and itemTypes[slot.type] or nil
        if slotDef and slotDef.img then
            local itemImg = slotDef.img
            local iw, ih = itemImg:getWidth(), itemImg:getHeight()
            lg.draw(itemImg, x + (barWidth - iw * scale) / 2, y + (barHeight - ih * scale) / 2, 0, scale, scale)
            lg.setColor(1, 1, 1, 1)
            utils.drawTextWithBorder(tostring(slot.count or 1), x + 16 * scale, y + 8 * scale)

            if slot.durability and slotDef.durability then
                local maxDur = slotDef.durability
                local ratio = math.max(0, math.min(1, slot.durability / maxDur))

                local barW = barWidth - 12 * scale
                local barH = 6 * scale
                local bx = x + 6 * scale
                local by = y + barHeight - barH - 6 * scale

                lg.setColor(0, 0, 0, 1)
                lg.rectangle("fill", bx, by, barW, barH)
                lg.setColor(1 - ratio, ratio, 0)
                lg.rectangle("fill", bx + 1 * scale, by + 1 * scale, (barW - 2 * scale) * ratio, barH - 2 * scale)
                lg.setColor(1, 1, 1, 1)
            end
        end

        if mx >= x and mx <= x + barWidth and my >= y and my <= y + barHeight and slot then
            self.hoveredItem = slot.type
        end
    end
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.outputBar, layout.outputX, layout.outputY, 0, scale, scale)

    if self.craftedItem then
        local itemImg = items[self.craftedItem.type]
        if itemImg then
            local iw, ih = itemImg:getWidth(), itemImg:getHeight()
            lg.draw(itemImg, layout.outputX + layout.barWidth / 2, layout.outputY + layout.barHeight / 2, 0, scale, scale, iw / 2, ih / 2)
            utils.drawTextWithBorder(tostring(self.craftedItem.count or 1), layout.outputX + 12 * scale, layout.outputY + 8 * scale)
        end
    end
    if self.draggingSlot then
        local slot
        if type(self.draggingSlot) == "number" and self.slots[self.draggingSlot] then
            slot = self.slots[self.draggingSlot]
        elseif inventory and inventory.heldItem then
            slot = {
                type = inventory.heldItem,
                count = inventory.heldCount or 1,
                durability = inventory.heldDurability or (itemTypes[inventory.heldItem] and itemTypes[inventory.heldItem].durability)
            }
        end

        if slot and slot.type then
            local itemImg = itemTypes[slot.type] and itemTypes[slot.type].img
            if itemImg then
                lg.setColor(1, 1, 1, 1)
                lg.draw(itemImg, mx - 16 * scale, my - 16 * scale, 0, scale, scale)
                utils.drawTextWithBorder(tostring(slot.count or 1), mx + 10 * scale, my + 10 * scale)
            end
        end
    end
    if self.hoveredItem and itemTypes[self.hoveredItem] then
        lg.setColor(0, 0, 0, 0.7)
        local name = string.gsub(self.hoveredItem, "_", " ")
        local w = lg.getFont():getWidth(name) + 10
        local h = lg.getFont():getHeight() + 6
        lg.rectangle("fill", mx + 8, my - h - 8, w, h)
        lg.setColor(1, 1, 1, 1)
        utils.drawTextWithBorder(name, mx + 12, my - h - 4)
    end
end

function Chest:toggle()
    self.open = not self.open
    self:animateToOpen(self.open)
end

function Chest:mousepressed(mx, my, button, inventory, itemTypes)
    if not self.open or self.anim <= 0 then return end

    local scale = math.min(lg.getWidth() / 1000, lg.getHeight() / 525)
    local layout = self:getLayout(scale)
    local hit = self:getSlotAt(mx, my)
    if not hit or hit == "output" then return end

    local slot = self.slots[hit]
    local heldDef = inventory.heldItem and itemTypes[inventory.heldItem]
    local stackLimit = (heldDef and heldDef.stack) or 1

    if slot and not inventory.heldItem then
        if button == 1 then
            inventory.heldItem = slot.type
            inventory.heldCount = slot.count
            inventory.heldDurability = slot.durability
            self.slots[hit] = nil
        elseif button == 2 then
            local half = math.ceil(slot.count / 2)
            inventory.heldItem = slot.type
            inventory.heldCount = half
            inventory.heldDurability = slot.durability
            slot.count = slot.count - half
            if slot.count <= 0 then self.slots[hit] = nil end
        end
    elseif inventory.heldItem then
        if not slot then
            local take = (button == 2) and 1 or inventory.heldCount
            self.slots[hit] = {
                type = inventory.heldItem,
                count = take,
                durability = inventory.heldDurability
            }
            inventory.heldCount = inventory.heldCount - take
            if inventory.heldCount <= 0 then
                inventory:clearHeld()
            end
        elseif slot.type == inventory.heldItem and slot.count < stackLimit then
            local take = (button == 2) and 1 or math.min(inventory.heldCount, stackLimit - slot.count)
            slot.count = slot.count + take
            inventory.heldCount = inventory.heldCount - take
            if inventory.heldCount <= 0 then
                inventory:clearHeld()
            end
        elseif button == 1 then
            local prev = {
                type = slot.type,
                count = slot.count,
                durability = slot.durability
            }
            self.slots[hit] = {
                type = inventory.heldItem,
                count = inventory.heldCount,
                durability = inventory.heldDurability
            }
            inventory.heldItem = prev.type
            inventory.heldCount = prev.count
            inventory.heldDurability = prev.durability
        end
    end
end

return Chest