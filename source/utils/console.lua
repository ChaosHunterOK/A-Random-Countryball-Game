local Console = {}

local utils = require("source.utils.utils")

Console.active = false
Console.lines = {}
Console.maxLines = 12
Console.scrollOffset = 0

local lineSpacing = 24

local oldPrint = print

function Console:installGlobalHooks()
    print = function(...)
        local msg = {}
        local args = {...}
        for i = 1, select("#", ...) do
            msg[#msg+1] = tostring(args[i])
        end
        self:log(table.concat(msg, "    "))
        oldPrint(...)
    end

    love.errorhandler = function(msg)
        self:log("ERROR: " .. tostring(msg))
        oldPrint(msg)
        return nil
    end
end

function Console:toggle()
    self.active = not self.active
end

function Console:log(msg)
    table.insert(self.lines, tostring(msg))
    if #self.lines > 200 then
        table.remove(self.lines, 1)
    end
    if self.scrollOffset > 0 then
        self.scrollOffset = self.scrollOffset + 1
    end
    self.scrollOffset = math.min(self.scrollOffset, self:getMaxScroll())
end

function Console:getVisibleLines(height)
    local panelHeight = height * 0.4
    return math.min(self.maxLines, math.max(1, math.floor((panelHeight - 10) / lineSpacing)))
end

function Console:getMaxScroll()
    local _, height = love.graphics.getDimensions()
    return math.max(0, #self.lines - self:getVisibleLines(height))
end

function Console:scroll(amount)
    self.scrollOffset = math.max(0, math.min(self:getMaxScroll(), self.scrollOffset + amount))
end

function Console:wheelmoved(x, y)
    if y ~= 0 then
        self:scroll(y > 0 and 1 or -1)
    end
end

function Console:keypressed(key)
    local visibleLines = self:getVisibleLines(love.graphics.getHeight())
    if key == "up" or key == "pageup" then
        self:scroll(key == "up" and 1 or visibleLines)
    elseif key == "down" or key == "pagedown" then
        self:scroll(key == "down" and -1 or -visibleLines)
    else
        return false
    end
    return true
end

function Console:draw()
    if not self.active then return end

    local lg = love.graphics
    local w, h = lg.getDimensions()

    lg.setColor(0, 0, 0, 0.75)
    lg.rectangle("fill", 0, h * 0.6, w, h * 0.4)

    local visibleLines = self:getVisibleLines(h)
    local maxScroll = math.max(0, #self.lines - visibleLines)
    self.scrollOffset = math.min(self.scrollOffset, maxScroll)
    local start = math.max(1, #self.lines - visibleLines + 1 - self.scrollOffset)
    local finish = math.min(#self.lines, start + visibleLines - 1)
    local y = h * 0.62

    lg.setColor(1, 1, 1, 1)
    for i = start, finish do
        utils.drawSharpText(self.lines[i], 10, y, w - 35, "left")
        y = y + lineSpacing
    end

    if maxScroll > 0 then
        local trackX = w - 18
        local trackY = h * 0.62
        local trackH = h * 0.4 - 20
        local thumbH = math.max(20, trackH * visibleLines / #self.lines)
        local thumbY = trackY + (trackH - thumbH) * (1 - self.scrollOffset / maxScroll)

        lg.setColor(0, 0, 0, 0.6)
        lg.rectangle("fill", trackX, trackY, 8, trackH)
        lg.setColor(1, 1, 1, 0.9)
        lg.rectangle("fill", trackX, thumbY, 8, thumbH)
        lg.setColor(1, 1, 1, 1)
    end
end

return Console