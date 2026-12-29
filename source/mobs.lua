local love = require "love"
local lg = love.graphics
local random, sqrt, cos, sin, floor = math.random, math.sqrt, math.cos, math.sin, math.floor
local camera = require("source.projectile.camera")
local ModAPI = require("source.api.mod")
local MAX_HEALTH_BAR_DISTANCE = 20

local baseMobDefs = {
    racoon_dog = {
        img = "image/mobs/racoon dog/idle.png",
        speed = 1.5,
        maxHealth = 5,
        wanderRadius = 5,
        spawnWeight = 1,
        spawnBiomes = {
            Forest = true, Grassland = true, Plains = true,
            Rainforest = true, Savanna = true, Tundra = true,
        },
    },
    owl = {
        img = "image/mobs/owl/idle.png",
        speed = 1.2,
        maxHealth = 4,
        wanderRadius = 4,
        spawnWeight = 1,
        spawnBiomes = {
            Forest = true, Highlands = true, Rainforest = true,
            SnowPeak = true, Tundra = true,
        },
    },
}

local mobs = {
    entities = {},
    types = {},
}

local mobRegistry = ModAPI.registry("mob")
local mobRevision = -1

local function registerBaseMobs()
    if not mobRegistry then return end
    for id, def in pairs(baseMobDefs) do
        if not mobRegistry:get(id) then
            local copy = {}
            for k, v in pairs(def) do copy[k] = v end
            mobRegistry:register(id, copy, "core")
        end
    end
end

local function rebuildMobs()
    for k in pairs(mobs.types) do mobs.types[k] = nil end
    if not mobRegistry then return end
    for id, def in pairs(ModAPI.getAll("mob")) do
        local copy = {}
        for k, v in pairs(def) do copy[k] = v end
        if type(copy.img) == "string" then
            local ok, img = pcall(lg.newImage, ModAPI.asset(copy.img))
            copy.img = ok and img or nil
        end
        if copy.img then
            copy.w, copy.h = copy.img:getDimensions()
            mobs.types[id] = copy
        end
    end
    mobRevision = ModAPI.revision("mob")
end

registerBaseMobs()
rebuildMobs()
if mobRegistry then
    mobRegistry:onChange(rebuildMobs)
end

function mobs.sync()
    if not mobRegistry then return end
    if not mobRegistry:get("racoon_dog") or not mobRegistry:get("owl") then
        registerBaseMobs()
    end
    if mobRevision ~= ModAPI.revision("mob") then rebuildMobs() end
end

function mobs.spawn(mType, x, z, getTileAt)
    mobs.sync()
    local t = mobs.types[mType]
    if not t then return end
    
    local tile = getTileAt(x, z)
    if not tile then return end
    local y = tile and tile.height or 0

    table.insert(mobs.entities, {
        type = mType,
        x = x, z = z, y = y,
        health = t.maxHealth,
        targetX = x, targetZ = z,
        state = "idle",
        timer = random(2, 5),
        flip = false,
        velocityV = 0
    })
end

function mobs.spawnRandom(mapWidth, mapDepth, getTileAt, count)
    mobs.sync()
    mobs.entities = {}
    count = count or random(60, 66)

    local spawned, attempts = 0, 0
    local minDistanceSq = 8 * 8
    local maxAttempts = count * 80
    while spawned < count and attempts < maxAttempts do
        attempts = attempts + 1
        local x = random() * (mapWidth - 1)
        local z = random() * (mapDepth - 1)
        local tile = getTileAt(x, z)
        local eligible, totalWeight = {}, 0

        if tile and tile.biome then
            for name, cfg in pairs(mobs.types) do
                if cfg.spawnBiomes[tile.biome] then
                    totalWeight = totalWeight + cfg.spawnWeight
                    eligible[#eligible + 1] = {name = name, weight = cfg.spawnWeight}
                end
            end
        end

        if totalWeight > 0 then
            local tooClose = false
            for i = 1, #mobs.entities do
                local mob = mobs.entities[i]
                local dx, dz = x - mob.x, z - mob.z
                if dx * dx + dz * dz < minDistanceSq then
                    tooClose = true
                    break
                end
            end

            if not tooClose then
                local roll, selectedType = random() * totalWeight, eligible[#eligible].name
                for i = 1, #eligible do
                    roll = roll - eligible[i].weight
                    if roll <= 0 then
                        selectedType = eligible[i].name
                        break
                    end
                end
                mobs.spawn(selectedType, x, z, getTileAt)
                spawned = spawned + 1
            end
        end
    end
    return spawned
end

function mobs.update(dt, getTileAt)
    mobs.sync()
    for i = #mobs.entities, 1, -1 do
        local m = mobs.entities[i]
        local cfg = mobs.types[m.type]
        m.timer = m.timer - dt
        if m.timer <= 0 then
            if m.state == "idle" then
                m.state = "wander"
                m.targetX = m.x + random(-cfg.wanderRadius, cfg.wanderRadius)
                m.targetZ = m.z + random(-cfg.wanderRadius, cfg.wanderRadius)
                m.timer = random(3, 7)
            else
                m.state = "idle"
                m.timer = random(2, 4)
            end
        end
        if m.state == "wander" then
            local dx = m.targetX - m.x
            local dz = m.targetZ - m.z
            local dist = sqrt(dx*dx + dz*dz)

            if dist > 0.2 then
                local stepX = (dx / dist) * cfg.speed * dt
                local stepZ = (dz / dist) * cfg.speed * dt
                m.x = m.x + stepX
                m.z = m.z + stepZ
                m.flip = (stepX < 0)
            else
                m.state = "idle"
            end
        end
        local tile = getTileAt(m.x, m.z)
        if tile then
            local targetY = tile.height
            m.y = m.y + (targetY - m.y) * 5 * dt
        end
    end
end

local function drawMob(m, drawWithStencil)
    local cfg = mobs.types[m.type]
    if not cfg then return end
    drawWithStencil(m.x, m.y, m.z, cfg.img, m.flip)
    local sx, sy, sz = camera:project3D(m.x, m.y + 0.8, m.z)
    local dx, dy, dz = m.x - camera.x, m.y + 0.8 - camera.y, m.z - camera.z
    local distance = sqrt(dx * dx + dy * dy + dz * dz)
    if sx and sy and sz > 0 and distance <= MAX_HEALTH_BAR_DISTANCE then
        local barScale = (1 / sz) * 6
        local barW, barH = 40 * barScale, 6 * barScale
        local maxHealth = cfg.maxHealth or 1
        local healthRatio = math.max(0, math.min(1, (m.health or 0) / maxHealth))
        local bx = sx - barW * 0.5
        local by = sy - barH * 0.5

        lg.push("all")
        lg.setDepthMode("always", false)
        lg.setColor(0, 0, 0, 1)
        lg.rectangle("fill", bx, by, barW, barH)
        lg.setColor(1 - healthRatio, healthRatio, 0)
        lg.rectangle("fill", bx + barScale, by + barScale, (barW - 2 * barScale) * healthRatio, barH - 2 * barScale)
        lg.pop()
    end
end

function mobs.draw(drawWithStencil, onlyMob)
    mobs.sync()
    if onlyMob then
        drawMob(onlyMob, drawWithStencil)
        return
    end
    for _, mob in ipairs(mobs.entities) do
        drawMob(mob, drawWithStencil)
    end
end

function mobs.handleHit(mx, my, damage, ItemsModule)
    mobs.sync()
    for i = #mobs.entities, 1, -1 do
        local m = mobs.entities[i]
        local cfg = mobs.types[m.type]
        local sx, sy, sz = camera:project3D(m.x, m.y, m.z)
        
        if sx and sz > 0 then
            local scale = (camera.hw / sz) * (camera.zoom * 0.0025) * 3.0
            local w, h = cfg.w * scale, cfg.h * scale
            
            if mx >= sx - w/2 and mx <= sx + w/2 and my >= sy - h and my <= sy then
                m.health = m.health - damage
                m.timer = 0.5
                m.state = "idle"
                
                if m.health <= 0 then
                    for _, rw in ipairs(cfg.rewards or {}) do
                        local amt = random(rw.count[1], rw.count[2])
                        for j = 1, amt do
                            ItemsModule.dropItem(m.x, m.y + 0.5, m.z, rw.item)
                        end
                    end
                    table.remove(mobs.entities, i)
                end
                return true
            end
        end
    end
    return false
end

return mobs