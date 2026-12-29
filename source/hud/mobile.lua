local love = require "love"
local lg = love.graphics

local MobileUI = {
    isMobile = love.system.getOS() == "Android" or love.system.getOS() == "iOS",
}

MobileUI.joy = lg.newImage("image/ui/mobile/joy_thing.png")
MobileUI.button = lg.newImage("image/ui/mobile/button.png")
MobileUI.joy_thing = lg.newImage("image/ui/mobile/joy.png") --realized this was called a knob
MobileUI.jump = lg.newImage("image/ui/mobile/jump.png")
MobileUI.destroy = lg.newImage("image/ui/mobile/destroy.png")
MobileUI.place = lg.newImage("image/ui/mobile/place.png")

local actionImages = {
    destroy = MobileUI.destroy,
    place = MobileUI.place,
    jump = MobileUI.jump,
}
local touches = {}
local joystickId
local joystickX, joystickY = 0, 0
local mouseAction
local mouseJump = false
local destroyTimer = 0
local suppressedPress
local suppressedRelease

local function layout()
    local w, h = lg.getDimensions()
    local size = math.max(54, math.min(84, math.min(w, h) * 0.15))
    local joySize = size * 2.15
    return {
        joyX = joySize * 0.72,
        joyY = h - joySize * 0.82,
        joySize = joySize,
        buttons = {
            {action = "destroy", x = w - size * 1.08, y = h - size * 2.75},
            {action = "place", x = w - size * 2.65, y = h - size * 1.25},
            {action = "jump", x = w - size * 1.08, y = h - size * 1.35, size = size * 1.75},
        },
        buttonSize = size * 1.2,
    }
end

local function actionAt(x, y)
    local positions = layout()
    for _, button in ipairs(positions.buttons) do
        local dx, dy = x - button.x, y - button.y
        local buttonSize = button.size or positions.buttonSize
        if dx * dx + dy * dy <= (buttonSize * 0.68) ^ 2 then
            return button.action
        end
    end
end

function MobileUI.actionAt(x, y)
    if not MobileUI.isMobile then return nil end
    return actionAt(x, y)
end

function MobileUI.isControlAt(x, y)
    if not MobileUI.isMobile then return false end
    local positions = layout()
    local dx, dy = x - positions.joyX, y - positions.joyY
    if dx * dx + dy * dy <= (positions.joySize * 0.62) ^ 2 then
        return true
    end
    return actionAt(x, y) ~= nil
end

function MobileUI.touchpressed(id, x, y)
    if not MobileUI.isMobile then return false end
    local positions = layout()
    local dx, dy = x - positions.joyX, y - positions.joyY
    if not joystickId and dx * dx + dy * dy <= (positions.joySize * 0.62) ^ 2 then
        joystickId = id
        touches[id] = "joystick"
        MobileUI.touchmoved(id, x, y)
        return true
    end

    local action = actionAt(x, y)
    if action then
        touches[id] = action
        if action == "destroy" then destroyTimer = 0 end
        return true, action
    end

    local w, h = lg.getDimensions()
    if x >= w * 0.45 and y < h - positions.buttonSize * 2 then
        touches[id] = "look"
        suppressedPress = {x = x, y = y, untilTime = love.timer.getTime() + 0.25}
        return true
    end
    return false
end

function MobileUI.touchmoved(id, x, y, dx, dy, camera)
    if touches[id] == "joystick" then
        local positions = layout()
        local maxDistance = positions.joySize * 0.34
        local offsetX, offsetY = x - positions.joyX, y - positions.joyY
        local distance = math.sqrt(offsetX * offsetX + offsetY * offsetY)
        if distance > maxDistance then
            local scale = maxDistance / distance
            offsetX, offsetY = offsetX * scale, offsetY * scale
        end
        joystickX, joystickY = offsetX / maxDistance, offsetY / maxDistance
    elseif touches[id] == "look" and camera then
        camera.yaw = camera.yaw - dx * camera.sensitivity
        camera.pitch = math.max(-1.2, math.min(1.2, camera.pitch - dy * camera.sensitivity))
    end
end

function MobileUI.touchreleased(id)
    if touches[id] == "joystick" then
        joystickId = nil
        joystickX, joystickY = 0, 0
    end
    touches[id] = nil
end

function MobileUI.isDown(key)
    if key == "space" then
        if mouseJump then return true end
        for _, action in pairs(touches) do
            if action == "jump" then return true end
        end
    elseif touches[joystickId] == "joystick" then
        if key == "up" then return joystickY < -0.25 end
        if key == "down" then return joystickY > 0.25 end
        if key == "left" then return joystickX < -0.25 end
        if key == "right" then return joystickX > 0.25 end
    end
    return false
end

function MobileUI.noteAction(x, y)
    suppressedPress = {x = x, y = y, untilTime = love.timer.getTime() + 0.25}
end

function MobileUI.consumeSuppressedPress(x, y)
    if suppressedPress and love.timer.getTime() <= suppressedPress.untilTime
        and math.abs(suppressedPress.x - x) < 2
        and math.abs(suppressedPress.y - y) < 2 then
        suppressedPress = nil
        suppressedRelease = {x = x, y = y, untilTime = love.timer.getTime() + 1}
        return true
    end
    return false
end

function MobileUI.consumeSuppressedRelease(x, y)
    if suppressedRelease and love.timer.getTime() <= suppressedRelease.untilTime
        and math.abs(suppressedRelease.x - x) < 2
        and math.abs(suppressedRelease.y - y) < 2 then
        suppressedRelease = nil
        return true
    end
    return false
end

function MobileUI.setMouseAction(action)
    mouseAction = action
    if action == "destroy" then destroyTimer = 0 end
end

function MobileUI.setMouseJump(isDown)
    mouseJump = isDown
end

function MobileUI.releaseMouseControls()
    mouseAction, mouseJump = nil, false
end

function MobileUI.update(dt, enabled, dispatchAction)
    if not enabled then
        for id in pairs(touches) do MobileUI.touchreleased(id) end
        MobileUI.releaseMouseControls()
        return
    end

    local destroying = mouseAction == "destroy"
    if not destroying then
        for _, action in pairs(touches) do
            if action == "destroy" then
                destroying = true
                break
            end
        end
    end
    if destroying then
        destroyTimer = destroyTimer + dt
        if destroyTimer >= 0.2 then
            destroyTimer = 0
            dispatchAction("destroy")
        end
    end
end

function MobileUI.draw()
    if not MobileUI.isMobile then return end
    local positions = layout()
    lg.push("all")
    lg.setColor(1, 1, 1, 0.72)
    lg.draw(MobileUI.joy, positions.joyX, positions.joyY, 0, positions.joySize / MobileUI.joy:getWidth(), positions.joySize / MobileUI.joy:getHeight(), MobileUI.joy:getWidth() * 0.5, MobileUI.joy:getHeight() * 0.5)
    local knobSize = positions.joySize * 0.3
    local knobX = positions.joyX + joystickX * positions.joySize * 0.34
    local knobY = positions.joyY + joystickY * positions.joySize * 0.34
    lg.draw(MobileUI.joy_thing, knobX, knobY, 0, knobSize / MobileUI.joy_thing:getWidth(), knobSize / MobileUI.joy_thing:getHeight(), MobileUI.joy_thing:getWidth() * 0.5, MobileUI.joy_thing:getHeight() * 0.5)

    for _, button in ipairs(positions.buttons) do
        local size = button.size or positions.buttonSize
        lg.draw(MobileUI.button, button.x, button.y, 0, size / MobileUI.button:getWidth(), size / MobileUI.button:getHeight(), MobileUI.button:getWidth() * 0.5, MobileUI.button:getHeight() * 0.5)
        local icon = actionImages[button.action]
        local iconSize = size * 0.4
        lg.draw(icon, button.x, button.y, 0, iconSize / icon:getWidth(), iconSize / icon:getHeight(), icon:getWidth() * 0.5, icon:getHeight() * 0.5)
    end
    lg.pop()
end

return MobileUI
