local tweens = require("source.utils.tweens")
local SlotUI = require("source.hud.slot_ui")
local ModAPI = require("source.api.mod")
local Firepit = {}
Firepit.open = false
Firepit.anim = 0
Firepit.timer = 0
Firepit.duration = 0.525
Firepit.bgAlpha = 0
Firepit.slots = {}
Firepit.hoveredItem = nil

local recipeRegistry = ModAPI.registry("smeltRecipe")
if not recipeRegistry:get("copper_ore") then
    recipeRegistry:register("copper_ore", {
        input = "copper_ore",
        output = "copper_ingot",
        duration = 10,
        station = "fire_pit",
    }, nil)
end

local function getRecipe(itemType)
    for _, recipe in pairs(ModAPI.getAll("smeltRecipe")) do
        if recipe.input == itemType and (not recipe.station or recipe.station == "fire_pit") then
            return recipe
        end
    end
end

function Firepit:animateToOpen(open)
    tweens.cancelProperty(self, "anim")
    tweens.cancelProperty(self, "bgAlpha")
    self.timer = 0
    local targetAnim = open and 1 or 0
    local targetAlpha = open and 0.25 or 0
    tweens.to(self, "anim", targetAnim, self.duration, tweens.easeInOutQuad)
    tweens.to(self, "bgAlpha", targetAlpha, self.duration, tweens.easeInOutQuad)
end

function Firepit:toggle()
    if not self.target then return end
    self.open = not self.open
    self:animateToOpen(self.open)
end

function Firepit:setTarget(placement)
    self.target = placement
    placement.stationSlots = placement.stationSlots or {false, false, false, false}
    self.slots = placement.stationSlots
end

function Firepit:openFor(placement)
    self:setTarget(placement)
    if not self.open then
        self.open = true
        self:animateToOpen(true)
    end
end

function Firepit:draw(inventory, itemTypes)
    SlotUI.draw(self, inventory, itemTypes)
end

function Firepit:mousepressed(mx, my, button, inventory, itemTypes)
    return SlotUI.mousepressed(self, mx, my, button, inventory, itemTypes)
end

function Firepit:process(inventory, itemTypes)
    return SlotUI.ignite(self, itemTypes, getRecipe)
end

function Firepit:updatePlacement(placement, dt, inventory, itemTypes)
    SlotUI.updatePlacement(placement, dt, inventory, itemTypes, getRecipe)
end

return Firepit