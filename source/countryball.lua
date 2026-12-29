local love = require "love"
local lg = love.graphics
local floor, sqrt = math.floor, math.sqrt

local countryball = {
    x = 10, y = 10, z = 10,
    velocityX = 0, velocityZ = 0,
    acceleration = 18, deceleration = 6,
    health = 3,
    maxHealth = 3,
    speed = 4,
    flip = false,
    scale = 1,
    onGround = false,
    jumpPower = 12,
    velocityY = 0,
    gravity = -18,
    frameDuration = 0.12,
    frameTimer = 0,
    frameIndex = 1,
    animation = "idle",
    inWater = false,
    bobTimer = 0,
    hunger = 5,
    maxHunger = 5,
    damageVelocityX = 0,
    damageVelocityZ = 0,
    isDamaged = false,
    damageTimer = 0,
    damageDuration = 1,
    shakeTime = 0,
    shakeDuration = 0.25,
    shakeStrength = 0.25,
    hungerExhaustion = 0,
    hungerDecayRate = 0.02,
    currentAge = "stone_age",
    potteryItemsCrafted = 0,
    copperSmelted = 0,
    remotePlayers = {},
    _syncTimer = 0,
    _syncInterval = 0.05,
    images = {},
    skinCache = {}
}

local waterTextureNames = {
    waterSmall = true,
    waterMedium = true,
    waterDeep = true,
    lava = true,
}

function countryball.getSkinImages(name)
    if not name then name = "countryball" end
    if name == "default" then name = "countryball" end
    if countryball.skinCache[name] then
        return countryball.skinCache[name]
    end

    local builtinPaths = {
        countryball = "image/countryball/senegal/",
        remake = "image/countryball/senegal-remake/",
    }

    local path = "skins/" .. name .. "/"
    local defaultPath = builtinPaths[name] or builtinPaths.countryball
    if not love.filesystem.getInfo(path, "directory") then
        path = defaultPath
    end

    local function tryImage(p, fb)
        if love.filesystem.getInfo(p) then return love.graphics.newImage(p) end
        return love.graphics.newImage(fb)
    end

    local images = {
        idle = {
            tryImage(path.."idle1.png", defaultPath.."idle1.png"),
            tryImage(path.."idle2.png", defaultPath.."idle2.png")
        },
        walk = {
            tryImage(path.."walk1.png", defaultPath.."walk1.png"),
            tryImage(path.."walk2.png", defaultPath.."walk2.png"),
            tryImage(path.."walk3.png", defaultPath.."walk3.png"),
            tryImage(path.."walk4.png", defaultPath.."walk4.png"),
            tryImage(path.."walk5.png", defaultPath.."walk5.png")
        },
        damage = {
            tryImage(path.."damage.png", defaultPath.."damage.png")
        }
    }

    countryball.skinCache[name] = images
    return images
end

function countryball:takeDamage(amount, dirX, dirZ)
    self.health = math.max(0, self.health - amount)
    self.animation = "damage"
    self.isDamaged = true
    self.damageTimer = 0
    self.damageVelocityX = 0.2 * (dirX or 1)
    self.damageVelocityZ = 0.2 * (dirZ or 1)
    self.velocityY = 7
    self.onGround = false
    self.shakeTime = self.shakeDuration
end

local function getFrames(animImages, animName, dt, state)
    if not animImages then return nil end
    local frames = animImages[animName]
    if not frames then return nil end
    if type(frames) ~= "table" then
        return frames
    end

    state.frameTimer = state.frameTimer or 0
    state.frameIndex = state.frameIndex or 1
    local duration = state.frameDuration or 0.12

    state.frameTimer = state.frameTimer + dt
    if state.frameTimer >= duration then
        state.frameTimer = state.frameTimer - duration
        state.frameIndex = (state.frameIndex % #frames) + 1
    end

    return frames[state.frameIndex]
end

function countryball.networkSync(MultiplayerMenu, dt)
    if not MultiplayerMenu or not MultiplayerMenu:isActive() then return end
    countryball._syncTimer = countryball._syncTimer + dt
    if countryball._syncTimer < countryball._syncInterval then return end
    countryball._syncTimer = 0

    local SkinsMenu = require("source.menus.skins")
    local skinName = SkinsMenu and SkinsMenu.loadedSkinName or "default"

    MultiplayerMenu:send({
        id = MultiplayerMenu.localId,
        x = countryball.x,
        y = countryball.y,
        z = countryball.z,
        flip = countryball.flip,
        anim = countryball.animation,
        skin = skinName,
    }, false)
end

function countryball.onNetworkData(data)
    if not data then return end
    if data.sys == "leave" then
        if data.id ~= nil then
            countryball.remotePlayers[data.id] = nil
            countryball.remotePlayers[tostring(data.id)] = nil
            countryball.remotePlayers[tonumber(data.id) or -1] = nil
        end
        return
    end
    if data.id == nil then return end

    local rp = countryball.remotePlayers[data.id]
    if not rp then
        rp = {frameTimer = 0, frameIndex = 1}
        countryball.remotePlayers[data.id] = rp
    end
    --i
    --rp.x, rp.y, rp.z = data.x, data.y, data.z

    --never knew multiplayer would fuck up this shit
    rp.targetX = tonumber(data.x)
    rp.targetY = tonumber(data.y)
    rp.targetZ = tonumber(data.z)
    if rp.targetX and rp.targetY and rp.targetZ then
        if rp.x == nil then rp.x, rp.y, rp.z = rp.targetX, rp.targetY, rp.targetZ end
        if rp.prevX == nil then
            rp.prevX, rp.prevY, rp.prevZ = rp.x, rp.y, rp.z
        else
            rp.prevX, rp.prevY, rp.prevZ = rp.x, rp.y, rp.z
        end
    end
    rp.flip = data.flip or false
    rp.animation = data.anim or "idle"
    rp.skin = data.skin or "default"
    rp.lastUpdate = love.timer.getTime()
end

function countryball.updateRemotePlayers(dt)
    local now = love.timer.getTime()
    for id, rp in pairs(countryball.remotePlayers) do
        if rp.targetX and rp.targetY and rp.targetZ then
            local amount = math.min(1, dt * 12)
            rp.x = rp.x + (rp.targetX - rp.x) * amount
            rp.y = rp.y + (rp.targetY - rp.y) * amount
            rp.z = rp.z + (rp.targetZ - rp.z) * amount
        end
        local skinImages = countryball.getSkinImages(rp.skin)
        rp.currentFrame = getFrames(skinImages, rp.animation, dt, rp)
        if rp.lastUpdate and now - rp.lastUpdate > 10 then
            countryball.remotePlayers[id] = nil
        end
    end
end

function countryball.clearRemotePlayers()
    countryball.remotePlayers = {}
end

function countryball.update(dt, keyboard, heights, materials, getTileAt, Placements, camera, healthBar)
    local dx, dz = 0, 0
    local moveX, moveZ = 0, 0

    local forward = camera:getForward()
    local right = camera:getRight()

    forward.y = 0
    local flen = sqrt(forward.x*forward.x + forward.z*forward.z)
    if flen > 0 then
        forward.x, forward.z = forward.x / flen, forward.z / flen
    end
    right.y = 0
    local rlen = sqrt(right.x*right.x + right.z*right.z)
    if rlen > 0 then
        right.x, right.z = right.x / rlen, right.z / rlen
    end

    local exhaustionIncrease = 0
    exhaustionIncrease = exhaustionIncrease + countryball.hungerDecayRate * dt

    if not countryball.isDamaged then
        if keyboard.isDown("up") then
            moveX = moveX + forward.x
            moveZ = moveZ + forward.z
        end
        if keyboard.isDown("down") then
            moveX = moveX - forward.x
            moveZ = moveZ - forward.z
        end
        if keyboard.isDown("left") then
            moveX = moveX + right.x
            moveZ = moveZ + right.z
            countryball.flip = true
        end
        if keyboard.isDown("right") then
            moveX = moveX - right.x
            moveZ = moveZ - right.z
            countryball.flip = false
        end
        if keyboard.isDown("space") then
            if not countryball.inWater then
                if countryball.onGround then
                    countryball.velocityY = countryball.jumpPower
                    countryball.onGround = false
                end
            end
        end
    end
    local len = sqrt(moveX*moveX + moveZ*moveZ)
    local moving = len > 0

    if not countryball.onGround and countryball.velocityY > 0 then
        exhaustionIncrease = exhaustionIncrease + 0.5 * dt
    end

    local tile
    if getTileAt then
        tile = getTileAt(floor(countryball.x), floor(countryball.z))
    end

    do
        if tile and not tile.isAir then
            local avgY = (tile[1][2] + tile[2][2] + tile[3][2] + tile[4][2]) * 0.25
            local isWaterTile = waterTextureNames[tile.textureName] or false
            countryball.inWater = isWaterTile and countryball.y <= avgY + 0.5
        else
            countryball.inWater = false
        end
    end

    if countryball.inWater then
        countryball.gravity = -6
    else
        countryball.gravity = -18
    end

    local moveSpeed = countryball.speed
    if countryball.inWater then
        moveSpeed = moveSpeed * 0.45
        dx = dx * 0.9
        dz = dz * 0.9
    end

    if moving then
        countryball.animation = "walk"
    elseif countryball.isDamaged then
        countryball.animation = "damage"
        countryball.x = countryball.x + countryball.damageVelocityX
        countryball.z = countryball.z + countryball.damageVelocityZ
        countryball.damageVelocityX = countryball.damageVelocityX * (1 - dt * 6)
        countryball.damageVelocityZ = countryball.damageVelocityZ * (1 - dt * 6)
        countryball.damageTimer = countryball.damageTimer + dt
        if countryball.damageTimer >= countryball.damageDuration and countryball.onGround then
            countryball.isDamaged = false
            countryball.damageVelocityX = 0
            countryball.damageVelocityZ = 0
            countryball.animation = "idle"
        end
    else
        countryball.animation = "idle"
    end

    if moving then
        exhaustionIncrease = exhaustionIncrease + 0.1 * dt
        moveX, moveZ = moveX / len, moveZ / len

        local targetVX = moveX * moveSpeed
        local targetVZ = moveZ * moveSpeed

        local accel = math.min(1, countryball.acceleration * dt)

        countryball.velocityX = countryball.velocityX + (targetVX - countryball.velocityX) * accel
        countryball.velocityZ = countryball.velocityZ + (targetVZ - countryball.velocityZ) * accel
    else
        local friction = math.min(1, countryball.deceleration * dt)

        countryball.velocityX = countryball.velocityX * (1 - friction)
        countryball.velocityZ = countryball.velocityZ * (1 - friction)

        if math.abs(countryball.velocityX) < 0.001 then
            countryball.velocityX = 0
        end
        if math.abs(countryball.velocityZ) < 0.001 then
            countryball.velocityZ = 0
        end
    end

    countryball.x = countryball.x + countryball.velocityX * dt
    countryball.z = countryball.z + countryball.velocityZ * dt

    countryball.hungerExhaustion = countryball.hungerExhaustion + exhaustionIncrease
    if countryball.hungerExhaustion >= 3.0 then
        countryball.hunger = math.max(0, countryball.hunger - 1)
        countryball.hungerExhaustion = 0
    end

    if countryball.hunger <= 0 then
        countryball.starveTimer = (countryball.starveTimer or 0) + dt
        if countryball.starveTimer >= 5 then
            healthBar:damageHealth(1, 0, 0)
            countryball.starveTimer = 0
        end
    end

    if countryball.inWater and tile then
        local surfaceY = tile.height + 0.5
        countryball.bobTimer = (countryball.bobTimer or 0) + dt
        local bob = math.sin(countryball.bobTimer * 2.0) * 0.08
        local targetY = surfaceY + bob
        local pullStrength = 3.0
        local diff = targetY - countryball.y
        countryball.y = countryball.y + diff * math.min(1, pullStrength * dt)
        countryball.velocityY = countryball.velocityY * (1 - math.min(0.9, 3.0 * dt))
    else
        countryball.bobTimer = 0
    end

    if countryball.shakeTime > 0 then
        countryball.shakeTime = countryball.shakeTime - dt
    end
    countryball.currentFrame = getFrames(countryball.images, countryball.animation, dt, countryball)
end

function countryball.draw(drawWithStencil, Inventory, itemModule, camera)
    local img = countryball.currentFrame or (countryball.images.idle and countryball.images.idle[1])
    if not img then return end

    local shakeX, shakeZ = 0, 0
    if countryball.shakeTime > 0 then
        local s = countryball.shakeStrength * (countryball.shakeTime / countryball.shakeDuration)
        shakeX = (math.random() * 2 - 1) * s
        shakeZ = (math.random() * 2 - 1) * s
    end

    local selected = Inventory:getSelected()
    local offsetX = countryball.flip and -0.5 or 0.5
    local itemImg = selected and selected.type and itemModule.getItemImage(selected.type)
    local itemX = countryball.x + offsetX
    local itemY = countryball.y + 0.2
    local itemZ = countryball.z + 0.1

    local itemBehind = false
    if itemImg and camera then
        local _, _, ballDepth = camera:project3D(countryball.x, countryball.y, countryball.z)
        local _, _, itemDepth = camera:project3D(itemX, itemY, itemZ)
        itemBehind = itemDepth and ballDepth and itemDepth > ballDepth
    end

    if itemBehind then
        drawWithStencil(itemX, itemY, itemZ, itemImg, countryball.flip)
    end

    drawWithStencil(countryball.x + shakeX, countryball.y, countryball.z + shakeZ, img, countryball.flip)

    if itemImg and not itemBehind then
        drawWithStencil(itemX, itemY, itemZ, itemImg, countryball.flip)
    end
end

function countryball.viewDraw(x, y, flip, size)
    x = x or 0
    y = y or 0
    flip = flip or 1
    size = size or 1
    local img = countryball.images.idle and countryball.images.idle[1]
    if not img then return end
    lg.draw(img, x, y, 0, flip * size, size)
end

return countryball