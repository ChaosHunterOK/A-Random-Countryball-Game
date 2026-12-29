local tweens = require("source.utils.tweens")
local SlotUI = require("source.hud.slot_ui")
local ModAPI = require("source.api.mod")
local Pitkiln = {}
Pitkiln.open = false
Pitkiln.anim = 0
Pitkiln.timer = 0
Pitkiln.duration = 0.525
Pitkiln.bgAlpha = 0
Pitkiln.slots = {}
Pitkiln.hoveredItem = nil

local recipes = {
    clay_bowl = {"bowl", 7},
    clay_pot = {"pot", 10},
    clay_brick = {"brick", 7},
    clay_furnace_brick = {"furnace_brick", 10},
    clay_plate = {"plate", 7},
    clay_cup = {"cup", 6},
    clay_jar = {"jar", 8},
}
local recipeRegistry = ModAPI.registry("firingRecipe")
for input, result in pairs(recipes) do
    local id = "fire_" .. input
    if not recipeRegistry:get(id) then
        recipeRegistry:register(id, {
            input = input,
            output = result[1],
            duration = result[2],
            station = "pit_kiln",
        }, nil)
    end
end

local function getRecipe(itemType)
    for _, recipe in pairs(ModAPI.getAll("firingRecipe")) do
        if recipe.input == itemType and (not recipe.station or recipe.station == "pit_kiln") then
            return recipe
        end
    end
end

function Pitkiln:animateToOpen(open)
    tweens.cancelProperty(self, "anim")
    tweens.cancelProperty(self, "bgAlpha")
    self.timer = 0
    local targetAnim = open and 1 or 0
    local targetAlpha = open and 0.25 or 0
    tweens.to(self, "anim", targetAnim, self.duration, tweens.easeInOutQuad)
    tweens.to(self, "bgAlpha", targetAlpha, self.duration, tweens.easeInOutQuad)
end

function Pitkiln:toggle()
    if not self.target then return end
    self.open = not self.open
    self:animateToOpen(self.open)
end

function Pitkiln:setTarget(placement)
    self.target = placement
    placement.stationSlots = placement.stationSlots or {false, false, false, false}
    self.slots = placement.stationSlots
end

function Pitkiln:openFor(placement)
    self:setTarget(placement)
    if not self.open then
        self.open = true
        self:animateToOpen(true)
    end
end

function Pitkiln:draw(inventory, itemTypes)
    SlotUI.draw(self, inventory, itemTypes)
end

function Pitkiln:mousepressed(mx, my, button, inventory, itemTypes)
    return SlotUI.mousepressed(self, mx, my, button, inventory, itemTypes)
end

function Pitkiln:process(inventory, itemTypes)
    return SlotUI.ignite(self, itemTypes, getRecipe)
end

function Pitkiln:updatePlacement(placement, dt, inventory, itemTypes)
    SlotUI.updatePlacement(placement, dt, inventory, itemTypes, getRecipe)
end

return Pitkiln