local love = require "love"
local lg = love.graphics
local Potteryping_recipes = require("source.hud.recipes.pottery")
local Progression = require("source.progression")
local tweens = require("source.utils.tweens")
local ModAPI = require("source.api.mod")

local Pottery = {}

Pottery.open = false
Pottery.anim = 0
Pottery.timer = 0
Pottery.duration = 0.525
Pottery.bgAlpha = 0
Pottery.gridSize = 25
Pottery.slots = {}
Pottery.craftedItem = nil
Pottery.fragments = {}
Pottery.invBar = lg.newImage("image/ui/bar/inv.png")
Pottery.claySlot = lg.newImage("image/ui/bar/clay.png")
Pottery.clayFragment = lg.newImage("image/ui/bar/clay_fragment.png")
Pottery.outputBar = lg.newImage("image/ui/bar/give.png")
Pottery.recipes = Potteryping_recipes.recipes

function Pottery:spawnFragments(x, y, scale)
    for i = 1, 7 do
        local lifetime = 0.7 + math.random() * 0.3
        local angle = math.random() * math.pi * 2
        local speed = (90 + math.random() * 110) * scale
        self.fragments[#self.fragments + 1] = {
            x = x + (math.random() - 0.5) * 8 * scale,
            y = y + (math.random() - 0.5) * 8 * scale,
            vx = math.cos(angle) * speed,
            vy = math.sin(angle) * speed - 45 * scale,
            gravity = 500 * scale,
            rotation = math.random() * math.pi * 2,
            rotSpeed = (math.random() - 0.5) * 18,
            life = lifetime,
            maxLife = lifetime,
            scale = scale * (0.65 + math.random() * 0.3)
        }
    end
end

function Pottery:animateToOpen(open)
    tweens.cancelProperty(self, "anim")
    tweens.cancelProperty(self, "bgAlpha")
    self.timer = 0
    tweens.to(self, "anim", open and 1 or 0, self.duration, tweens.easeInOutQuad)
    tweens.to(self, "bgAlpha", open and 0.25 or 0, self.duration, tweens.easeInOutQuad)
end

function Pottery:resetGrid()
    for i = 1, 25 do
        self.slots[i] = true
    end
end

function Pottery:toggle()
    self.open = not self.open
    self:animateToOpen(self.open)

    if self.open then
        self:resetGrid()
    end
end

function Pottery:update(dt)
    self.craftedItem = self:checkRecipe()
    for i = #self.fragments, 1, -1 do
        local fragment = self.fragments[i]
        fragment.life = fragment.life - dt
        fragment.vy = fragment.vy + fragment.gravity * dt
        fragment.x = fragment.x + fragment.vx * dt
        fragment.y = fragment.y + fragment.vy * dt
        fragment.rotation = fragment.rotation + fragment.rotSpeed * dt

        if fragment.life <= 0 then
            table.remove(self.fragments, i)
        end
    end
end

function Pottery:draw(inventory, itemTypes)
    if self.anim <= 0 then return end

    local scale = math.min(lg.getWidth()/1000, lg.getHeight()/525)

    lg.setColor(0,0,0, self.bgAlpha)
    lg.rectangle("fill", 0, 0, lg.getWidth(), lg.getHeight())

    local slotW = self.invBar:getWidth() * scale
    local slotH = self.invBar:getHeight() * scale
    local spacing = 4 * scale

    local gridWidth = 5 * slotW + 4 * spacing
    local startX = (lg.getWidth() - gridWidth) / 2
    local startY = lg.getHeight()/2 + 555 * (1 - self.anim) - (gridWidth/2)

    for i = 1, 25 do
        local col = (i - 1) % 5
        local row = math.floor((i - 1) / 5)
        local x = startX + col*(slotW + spacing)
        local y = startY + row*(slotH + spacing)

        lg.setColor(1,1,1,1)
        lg.draw(self.invBar, x, y, 0, scale, scale)
        if self.slots[i] == true then
            lg.draw(self.claySlot, x, y, 0, scale, scale)
        end
    end

    local outputX = startX + gridWidth + spacing * 6
    local outputY = startY + gridWidth / 2 - slotH/2

    lg.draw(self.outputBar, outputX, outputY, 0, scale, scale)

    local outDef = self.craftedItem and itemTypes[self.craftedItem] or nil
    if outDef and outDef.img then
        local itemImg = outDef.img
        local t = tweens.easeInOutQuad(self.anim)
        lg.draw(itemImg, outputX + slotW/2, outputY + slotH/2,0, scale*t, scale*t, itemImg:getWidth()/2, itemImg:getHeight()/2)
    end

    for _, fragment in ipairs(self.fragments) do
        local alpha = fragment.life / fragment.maxLife
        lg.setColor(1, 1, 1, alpha)
        lg.draw(self.clayFragment, fragment.x, fragment.y, fragment.rotation, fragment.scale, fragment.scale, self.clayFragment:getWidth()/2, self.clayFragment:getHeight()/2)
    end
    lg.setColor(1, 1, 1, 1)
end

function Pottery:mousepressed(mx, my, btn, inventory, itemTypes, ItemsModule, countryball)
    if btn ~= 1 or not self.open then return end

    local scale = math.min(lg.getWidth()/1000, lg.getHeight()/525)
    local slotW = self.claySlot:getWidth() * scale
    local slotH = self.claySlot:getHeight() * scale
    local spacing = 4 * scale

    local gridWidth = 5 * slotW + 4 * spacing
    local startX = (lg.getWidth() - gridWidth) / 2
    local startY = lg.getHeight()/2 + 555 * (1 - self.anim) - (gridWidth/2)
    local outputX = startX + gridWidth + spacing * 6
    local outputY = startY + gridWidth / 2 - slotH/2
    if self.craftedItem and
       mx >= outputX and mx <= outputX + slotW and
       my >= outputY and my <= outputY + slotH then

        if inventory:hasFreeSlot() then
            inventory:add(self.craftedItem, 1, itemTypes)
        else
            ItemsModule.dropItem(countryball.x + 0.6, countryball.y + 0.5, countryball.z + 0.1, self.craftedItem, 1)
        end
        Progression:trackItemCrafted(self.craftedItem, itemTypes)
        self:toggle()
        self:resetGrid()
        self.craftedItem = nil
        return
    end
    for i = 1, 25 do
        local col = (i - 1) % 5
        local row = math.floor((i - 1) / 5)
        local x = startX + col*(slotW + spacing)
        local y = startY + row*(slotH + spacing)

        if mx >= x and mx <= x + slotW and
           my >= y and my <= y + slotH then

            if self.slots[i] then
                self:spawnFragments(x + slotW/2, y + slotH/2, scale)
                self.slots[i] = nil
            end
            return
        end
    end
end

function Pottery:checkRecipe()
    local recipes = {}
    for _, recipe in ipairs(self.recipes) do recipes[#recipes + 1] = recipe end
    for _, recipe in ipairs(ModAPI.list("recipe")) do
        if recipe.category == "pottery" then recipes[#recipes + 1] = recipe end
    end
    for _, recipe in ipairs(recipes) do
        local ok = true

        for i = 1, 25 do
            local req = recipe.input[i]
            local slot = self.slots[i]

            if req == true and slot ~= true then ok = false break end
            if req == nil and slot ~= nil then ok = false break end
        end

        if ok then return recipe.output end
    end

    return nil
end

return Pottery