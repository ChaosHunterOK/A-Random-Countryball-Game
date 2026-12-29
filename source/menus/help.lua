local love = require("love")
local lg = love.graphics
local base_width, base_height = 1000, 525
local utils = require("source.utils.utils")
local HelpMenu = {
    text = {
        "Explore the world, gather resources, craft tools, and survive.",
        "Keep an eye on your health and hunger btw.",
        "",
        "CONTROLS",
        "Arrow Keys - Move",
        "Space - Jump",
        "E - Open crafting",
        "1 to 9 - Select an inventory slot",
        "Left click - Use or place the selected item",
        "Right click - Use the selected item",
        "Escape - Close menus or pause",
        "",
        "CAMERA",
        "K - Toggle free camera",
        "Mouse wheel - Zoom the camera",
        "R - Rotate building placement",
        "T - Rotate building yaw",
    },
    scrollOffset = 0,
    visibleRows = 8,
    itemSpacing = 60,
    open = true,
}

function HelpMenu.resize(width, height)
    base_width, base_height = width, height
    HelpMenu.visibleRows = math.max(1, math.floor((height - 120) / HelpMenu.itemSpacing))
    local maxOffset = math.max(0, #HelpMenu.text - HelpMenu.visibleRows)
    HelpMenu.scrollOffset = math.max(0, math.min(maxOffset, HelpMenu.scrollOffset))
end

function HelpMenu.update(dt)
    --Audio.update(dt)
end

function HelpMenu.toggle(guh)
    HelpMenu.open = guh
end

function HelpMenu.scroll(amount)
    local maxOffset = math.max(0, #HelpMenu.text - HelpMenu.visibleRows)
    HelpMenu.scrollOffset = math.max(0, math.min(maxOffset, HelpMenu.scrollOffset + amount))
end

function HelpMenu.wheelmoved(x, y)
    if y ~= 0 then
        HelpMenu.scroll(y > 0 and -1 or 1)
    end
end

function HelpMenu.keypressed(key)
    if key == "down" or key == "pagedown" then
        HelpMenu.scroll(key == "down" and 1 or HelpMenu.visibleRows)
    elseif key == "up" or key == "pageup" then
        HelpMenu.scroll(key == "up" and -1 or -HelpMenu.visibleRows)
    end
end

function HelpMenu.draw()
    utils.drawTextWithBorder("HELP", base_width/2 - 40, 40)
    local startY = 120
    for i, name in ipairs(HelpMenu.text) do
        local drawIndex = i - HelpMenu.scrollOffset
        if drawIndex >= 1 and drawIndex <= HelpMenu.visibleRows then
            local y = startY + (drawIndex - 1) * HelpMenu.itemSpacing
            local text = name

            utils.drawTextWithBorder(text, 50, y, nil, "left")
        end
    end

    local maxOffset = math.max(0, #HelpMenu.text - HelpMenu.visibleRows)
    if maxOffset > 0 then
        local trackX = base_width - 30
        local trackY = startY
        local trackH = HelpMenu.visibleRows * HelpMenu.itemSpacing
        local thumbH = math.max(20, trackH * HelpMenu.visibleRows / #HelpMenu.text)
        local thumbY = trackY + (trackH - thumbH) * (HelpMenu.scrollOffset / maxOffset)

        lg.setColor(0, 0, 0, 0.6)
        lg.rectangle("fill", trackX, trackY, 10, trackH)
        lg.setColor(1, 1, 1, 0.9)
        lg.rectangle("fill", trackX, thumbY, 10, thumbH)
        lg.setColor(1, 1, 1, 1)
    end
end

return HelpMenu