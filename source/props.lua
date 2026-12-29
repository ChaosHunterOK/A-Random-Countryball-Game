local love = require "love"
local lg = love.graphics
local sqrt, max, random, floor, cos, sin, pi = math.sqrt, math.max, math.random, math.floor, math.cos, math.sin, math.pi

local ModAPI = require("source.api.mod")
local camera = require("source.projectile.camera")
local countryball = require("source.countryball")
local ItemsModule = require("source.items")
local utils = require("source.utils.utils")
local Inventory = require("source.hud.inv")
local nightCycle = require("source.projectile.night_cycle")
local Particles = require("source.projectile.particles")
local hitParticleOpts = {
    radius = 0.05,
    speedMin = 0.8,
    speedMax = 1.5,
    upwardBias = 0.15,
    lifetimeMin = 0.20,
    lifetimeMax = 0.45,
    scaleMin = 0.08,
    scaleMax = 0.16,
    alpha = 1
}
local destroyParticleOpts = {
    radius = 0.08,
    speedMin = 1.8,
    speedMax = 3.4,
    upwardBias = 0.35,
    lifetimeMin = 0.40,
    lifetimeMax = 0.90,
    scaleMin = 0.12,
    scaleMax = 0.28,
    alpha = 1
}

local baseIds = {
    "tree", "acacia", "kapok_tree", "rock", "mini_rock", "iron_ore", "bush",
    "wild_potato", "bush_hot", "buttonbush", "barrel_cactus", "bush_cold",
    "porphyry_rock", "mini_porphyry_rock", "dark_rock", "pumice_rock",
    "flint_ore", "amorphous_ore", "native_copper", "dead_sapling",
    "anthracite_ore", "bituminous_ore", "lignite_ore", "ruby_ore",
    "cycad", "arundo", "tulpin", "porcini_mushroom", "balbal", "lily_pad"
}

local im = "image/"
local props = {}
local shakingProps = {}
local treeCutImg = lg.newImage(im.."plants/tree_cut.png")
local occupiedTiles = {}
local nextPropId = 1

local treeStages = {
    { name = "planted", img = im.."planted.png", growTime = 20 },
    { name = "sprout",  img = im.."plants/tree/sprout.png",  growTime = 30 },
    { name = "sapling", img = im.."plants/tree/sapling.png", growTime = 40 }
}

local wildPotatoStages = {
    { name = "planted", img = im.."planted.png", growTime = 20 },
    { name = "sprout",  img = im.."plants/wild_potato/sprout.png", growTime = 30 },
}

local defaultPropDefs = {
    {
        img = im.."plants/tree/tree.png", cutImg = im.."plants/tree_cut.png",
        maxHealth = 10, name = "Apple Tree", bestTool = "axe", isTree = true,
        rewards = { {item = "oak_log", count = {3, 7}} },
        extraDrops = { {item = "stick", chance = 0.5}, {item = "apple", chance = 0.1}, {item = "green_apple", chance = 0.1}, {item = "yellow_apple", chance = 0.1} },
        spawnOn = {"grassNormal", "grassCold"}, scale = {1.5, 1.6},
    },
    {
        img = im.."plants/acacia.png", cutImg = im.."plants/tree_cut.png",
        maxHealth = 10, name = "Acacia Tree", bestTool = "axe", isTree = true,
        rewards = { {item = "acacia_log", count = {3, 7}} },
        extraDrops = { {item = "stick", chance = 0.5} },
        spawnOn = {"grassHot"}, scale = {1.7, 1.8},
    },
    {
        name = "Kapok Tree", bestTool = "axe", maxHealth = 15, isTall = true,
        rewards = { {item = "kapok_log", count = {3, 7} } }, spawnOn = {"grassRainforest"},
        extraDrops = { {item = "stick", chance = 0.5}, {item = "kapok", chance = 0.1} },  isTree = true,
        imgBottom = im.."plants/kapok/bottom.png", imgMiddle = im.."plants/kapok/middle.png", imgTop = im.."plants/kapok/top.png", cutImg = im.."plants/tree_cut.png"
    },
    {
        img = im.."rocks/rock.png", maxHealth = 25, name = "Rock", bestTool = "pickaxe", 
        rewards = { {item = "stone", count = {2, 4}} }, spawnOn = {"stone", "granite", "grassNormal"}
    },
    {
        img = im.."rocks/mini_rock.png", maxHealth = 5, name = "Mini Rock", bestTool = "pickaxe", 
        rewards = { {item = "stone", count = {1, 1}} }, spawnOn = {"grassCold", "grassHot", "grassNormal", "grassRainforest", "grassSteppe", "stone"}
    },
    {
        img = im.."ore_type/iron.png", maxHealth = 32, name = "Iron Ore", bestTool = "pickaxe",
        rewards = { {item = "stone", count = {2, 4}}, {item = "iron_raw", count = {1, 3}} }, spawnOn = {"stone", "stone_dark", "granite"}
    },
    {
        img = im.."plants/bush.png", maxHealth = 2, name = "Bush", bestTool = "knife", 
        rewards = { {item = "leaf", count = {3, 6}} }, spawnOn = {"grassNormal"}
    },
    {
        img = im.."plants/wild_potato/wild_potato.png", maxHealth = 2, name = "Wild Potato", bestTool = "knife",
        rewards = { {item = "wild_potato", count = {3, 6}} }, spawnOn = {"grassNormal", "grassSteppe", "grassHot"}
    },
    {
        img = im.."plants/bush_hot.png", maxHealth = 2, name = "Hot Bush", bestTool = "knife", 
        rewards = { {item = "leaf", count = {3, 6}} }, spawnOn = {"grassHot", "sandNormal", "sandGypsum"}
    },
    {
        img = im.."plants/buttonbush.png", maxHealth = 2, name = "Buttonbush", bestTool = "knife", 
        rewards = { {item = "leaf", count = {3, 6}} }, spawnOn = {"grassRainforest"}
    },
    {
        img = im.."plants/cactus/barrel.png", maxHealth = 8, name = "Barrel Cactus", bestTool = "axe", isCactus = true, contactDamage = 1,
        rewards = { {item = "cactus_slice", count = {4, 5}}, {item = "barrel_cactus_fruit", count = {5, 7}} }, spawnOn = {"sandNormal"}
    },
    {
        img = im.."plants/bush_cold.png", maxHealth = 2, name = "Bush Cold", bestTool = "knife", 
        rewards = { {item = "leaf", count = {3, 6}} }, spawnOn = {"grassCold"}
    },
    {
        img = im.."rocks/porphyry_rock.png", maxHealth = 25, name = "Porphyry Rock", bestTool = "pickaxe", 
        rewards = { {item = "porphyry", count = {2, 4}} }, spawnOn = {"stone", "porphyry"}
    },
    {
        img = im.."rocks/mini_porphyry_rock.png", maxHealth = 5, name = "Mini Porphyry Rock", bestTool = "pickaxe", 
        rewards = { {item = "porphyry", count = {1, 1}} }, spawnOn = {"grassNormal", "porphyry"}
    },
    {
        img = im.."rocks/dark_rock.png", maxHealth = 25, name = "Dark Rock", bestTool = "pickaxe", 
        rewards = { {item = "dark_stone", count = {2, 4}} }, spawnOn = {"stone_dark"}
    },
    {
        img = im.."rocks/pumice_rock.png", maxHealth = 25, name = "Pumice Rock", bestTool = "pickaxe", 
        rewards = { {item = "pumice", count = {2, 4}} }, spawnOn = {"pumice", "granite"}
    },
    {
        img = im.."ore_type/flint.png", maxHealth = 32, name = "Flint Ore", bestTool = "pickaxe",
        rewards = { {item = "stone", count = {2, 4}}, {item = "flint", count = {2, 3}} }, spawnOn = {"stone", "grassNormal"}
    },
    {
        img = im.."ore_type/amorphous.png", maxHealth = 34, name = "Amorphous Ore", bestTool = "pickaxe", spawnOn = {"stone", "stone_dark"}
    },
    {
        img = im.."ore_type/copper.png", maxHealth = 6, name = "Native Copper", bestTool = "pickaxe", spawnOn = {"grass"},
        rewards = { {item = "copper", count = {1, 2}} }, radius = 0.5,
    },
    {
        img = im.."plants/dead_sapling.png", maxHealth = 5, name = "Dead Sapling", bestTool = "axe",
        rewards = { {item = "stick", count = {2, 5}}, {item = "oak", count = {0, 2}} }, spawnOn = {"sandNormal", "sandGypsum"}
    },
    {
        img = im.."ore_type/anthracite_coal.png", maxHealth = 30, name = "Anthracite Ore", bestTool = "pickaxe",
        rewards = { {item = "anthracite_coal", count = {2, 6}} }, spawnOn = {"stone", "stone_dark"}
    },
    {
        img = im.."ore_type/bituminous_coal.png", maxHealth = 30, name = "Bituminous Ore", bestTool = "pickaxe",
        rewards = { {item = "bituminous_coal", count = {2, 6}} }, spawnOn = {"stone"}
    },
    {
        img = im.."ore_type/lignite_coal.png", maxHealth = 30, name = "Lignite Ore", bestTool = "pickaxe", 
        rewards = { {item = "lignite_coal", count = {2, 6}} }, spawnOn = {"stone", "dirt"}
    },
    {
        img = im.."ore_type/ruby.png", maxHealth = 35, name = "Ruby Ore", bestTool = "pickaxe",
        rewards = { {item = "stone", count = {2, 4}}, {item = "ruby", count = {1, 3}} }, spawnOn = {"granite", "stone"}
    },
    {
        name = "Cycad", bestTool = "axe", maxHealth = 15, isTall = true,
        rewards = { {item = "stick", count = {2, 5}}, {item = "cycad_leaf", count = {2, 4}} }, spawnOn = {"grassHot", "sandNormal"},
        imgBottom = im.."plants/cycad/bottom.png", imgMiddle = im.."plants/cycad/middle.png", imgTop = im.."plants/cycad/top.png",
    },
    {
        name = "Arundo", bestTool = "knife", maxHealth = 5, isTall = true,
        rewards = { {item = "leaf", count = {2, 4}} }, spawnOn = { "grassNormal" },
        imgBottom = im.."plants/arundo/bottom.png", imgMiddle = im.."plants/arundo/middle.png", imgTop = im.."plants/arundo/top.png",
    },
    {
        img = im.."plants/tulpin.png", maxHealth = 2, name = "Tulpin", bestTool = "knife", spawnOn = {"grassNormal"}
    },
    {
        img = im.."plants/porcini_mushroom.png", maxHealth = 2, name = "Porcini Mushroom", bestTool = "knife",
        rewards = { {item = "porcini_mushroom", count = {1, 1}} }, spawnOn = {"grassNormal"}, scale = {0.6, 0.8}
    },
    {
        img = im.."structures/balbal.png", maxHealth = 25, name = "Balbal", bestTool = "pickaxe",
        rewards = { {item = "stone", count = {3, 5}} }, spawnOn = {"grassSteppe"}
    },
    {
        img = im.."plants/lily_pad.png", maxHealth = 3, weight = 2, name = "Lily Pad", bestTool = "knife",
        rewards = { {item = "lily_pad", count = {1, 1}} }, spawnOn = {"waterSmall", "waterMedium", "waterDeep"},
        surface = true, isWaterSurface = true, scale = {0.8, 1.1}, radius = 0.7, surfaceOffset = 0.08, bobAmount = 0.03,
    },
}

local propRegistry = ModAPI.registry("prop")

local function registerDefaultProps()
    for i, t in ipairs(defaultPropDefs) do
        local id = baseIds[i] or ("prop_" .. i)
        if not propRegistry:get(id) then
            propRegistry:register(id, t, "core")
        end
    end
end

registerDefaultProps()

local propTypes = {}
local propIndexById = {}

local function resolveImage(img)
    if type(img) == "string" then return ModAPI.image(img) end
    return img
end

local function finalise(t)
    t.imgObj = resolveImage(t.img)
    t.cutImgObj = resolveImage(t.cutImg) or treeCutImg
    t.imgBottomObj = resolveImage(t.imgBottom)
    t.imgMiddleObj = resolveImage(t.imgMiddle)
    t.imgTopObj = resolveImage(t.imgTop)

    if t.isTall and t.imgBottomObj and t.imgMiddleObj and t.imgTopObj then
        t.w = max(t.imgBottomObj:getWidth(), t.imgMiddleObj:getWidth(), t.imgTopObj:getWidth())
        t.h = t.imgBottomObj:getHeight() + t.imgMiddleObj:getHeight() + t.imgTopObj:getHeight()
    elseif t.imgObj then
        t.w, t.h = t.imgObj:getDimensions()
    end

    local lookup = {}
    if t.spawnOn then
        for _, name in ipairs(t.spawnOn) do lookup[name] = true end
    end
    t.spawnOnSet = lookup
end

local function rebuildPropTypes()
    registerDefaultProps()
    for i = #propTypes, 1, -1 do propTypes[i] = nil end
    for k in pairs(propIndexById) do propIndexById[k] = nil end

    local i = 0
    for id, def in propRegistry:iter() do
        i = i + 1
        finalise(def)
        def.typeId = id
        propTypes[i] = def
        propIndexById[id] = i
    end

    for j = 1, #props do
        local p = props[j]
        if p.typeId and propIndexById[p.typeId] then
            p.typeIndex = propIndexById[p.typeId]
            local t = propTypes[p.typeIndex]
            if t then
                if p.isCut then
                    p.img = t.cutImgObj
                elseif p.type ~= "growingTree" and p.type ~= "growingWildPotato" then
                    p.img = t.imgObj
                end
            end
        end
    end
end

propRegistry:onChange(rebuildPropTypes)
rebuildPropTypes()

local function getPropType(prop)
    if not prop then return nil end
    if prop.typeIndex and propTypes[prop.typeIndex] then
        return propTypes[prop.typeIndex]
    end
    if prop.typeId and propIndexById[prop.typeId] then
        local idx = propIndexById[prop.typeId]
        prop.typeIndex = idx
        return propTypes[idx]
    end
    return nil
end

local plantableTiles = {grassNormal = true, grassHot = true, grassCold = true, dirt = true, farmland = true}
local CHUNK_SIZE = 5
local CHUNK_RADIUS_SQ = 4 * 4

local function makeSurfaceMesh()
    return lg.newMesh({
        {"VertexPosition", "float", 2},
        {"VertexTexCoord", "float", 2},
        {"VertexColor", "float", 4},
    }, 4, "fan", "dynamic")
end

local function drawSurProp(prop, img, drawWorldQuad)
    if not img then return end
    local scale = prop.scale or 1
    local halfW, halfD = 0.38 * scale, 0.28 * scale
    local topY = prop.y + (prop.surfaceOffset or 0.08)
    local bottomY = topY - 0.03
    local px, pz = prop.x, prop.z

    if drawWorldQuad then
        local corners = {
            {px - halfW, bottomY, pz - halfD},
            {px + halfW, bottomY, pz - halfD},
            {px + halfW, topY, pz + halfD},
            {px - halfW, topY, pz + halfD},
        }
        drawWorldQuad(corners, img)
        drawWorldQuad(corners, img, false, 1, true)
        return
    end

    local x1, y1 = camera:project3D(px - halfW, bottomY, pz - halfD)
    local x2, y2 = camera:project3D(px + halfW, bottomY, pz - halfD)
    local x3, y3 = camera:project3D(px + halfW, topY, pz + halfD)
    local x4, y4 = camera:project3D(px - halfW, topY, pz + halfD)
    if not (x1 and x2 and x3 and x4) then return end

    local textureMul = nightCycle.getTextureMultiplier() or {1, 1, 1}
    local r, g, b = textureMul[1], textureMul[2], textureMul[3]

    prop.mesh = prop.mesh or makeSurfaceMesh()
    local vertices = prop.surfaceVertices or {
        {0, 0, 0, 0, 1, 1, 1, 1}, {0, 0, 1, 0, 1, 1, 1, 1},
        {0, 0, 1, 1, 1, 1, 1, 1}, {0, 0, 0, 1, 1, 1, 1, 1},
    }
    prop.surfaceVertices = vertices

    vertices[1][1], vertices[1][2] = x1, y1
    vertices[2][1], vertices[2][2] = x2, y2
    vertices[3][1], vertices[3][2] = x3, y3
    vertices[4][1], vertices[4][2] = x4, y4
    for i = 1, 4 do vertices[i][5], vertices[i][6], vertices[i][7] = r, g, b end

    prop.mesh:setVertices(vertices)
    prop.mesh:setTexture(img)
    lg.setColor(r, g, b, 1)
    lg.draw(prop.mesh)
    lg.setColor(1, 1, 1, 1)
end

local MIN_CLUSTER_DISTANCE = 1.5
local MAX_CLUSTER_DISTANCE = 4.5
local MIN_PROP_DIST_SQ = 1.25 * 1.25

local function spawnProps(num, mapWidth, mapDepth, getTileAt)
    registerDefaultProps()
    if #propTypes == 0 then rebuildPropTypes() end
    local spawned, attempts = 0, 0
    local maxAttempts = num * 100
    local totalWeight = 0
    for _, t in ipairs(propTypes) do totalWeight = totalWeight + (t.weight or 10) end
    if totalWeight <= 0 or #propTypes == 0 then return end

    local grid = {}
    local function gridInsert(x, z)
        local gx, gz = floor(x / 2), floor(z / 2)
        grid[gx] = grid[gx] or {}
        grid[gx][gz] = grid[gx][gz] or {}
        table.insert(grid[gx][gz], {x = x, z = z})
    end
    
    local function isTooCloseFast(x, z)
        local gx, gz = floor(x / 2), floor(z / 2)
        for dx = -1, 1 do
            local col = grid[gx + dx]
            if col then
                for dz = -1, 1 do
                    local cell = col[gz + dz]
                    if cell then
                        for i = 1, #cell do
                            local p = cell[i]
                            local rx, rz = p.x - x, p.z - z
                            if rx * rx + rz * rz < MIN_PROP_DIST_SQ then return true end
                        end
                    end
                end
            end
        end
        return false
    end

    while spawned < num and attempts < maxAttempts do
        attempts = attempts + 1
        local x, z = random() * (mapWidth - 1), random() * (mapDepth - 1)
        local tile = getTileAt(x, z)
        if not tile or not tile.textureName then goto continue end
        
        local roll = random() * totalWeight
        local currentSum, idx, t = 0, 1, propTypes[1]
        for i, prop in ipairs(propTypes) do
            currentSum = currentSum + (prop.weight or 10)
            if roll <= currentSum then idx = i; t = prop; break end
        end

        if not t.spawnOnSet or not t.spawnOnSet[tile.textureName] then goto continue end
        local clusterSize = (random() < 0.5) and random(3, 8) or 1

        for i = 1, clusterSize do
            if spawned >= num then break end
            local px, pz = x, z
            if i > 1 then
                local angle = random() * pi * 2
                local dist = MIN_CLUSTER_DISTANCE + random() * (MAX_CLUSTER_DISTANCE - MIN_CLUSTER_DISTANCE)
                px, pz = x + cos(angle) * dist, z + sin(angle) * dist
            end

            if px >= 0 and pz >= 0 and px < mapWidth and pz < mapDepth then
                local ptile = getTileAt(px, pz)
                if ptile and ptile.textureName and t.spawnOnSet and t.spawnOnSet[ptile.textureName] and not isTooCloseFast(px, pz) then
                    local propScale = t.scale and (t.scale[1] + random() * (t.scale[2] - t.scale[1])) or 1
                    local baseY = ptile.height + (t.isWaterSurface and 0.04 or 0)
                    local prop = {
                        id = nextPropId, typeIndex = idx, typeId = t.typeId,
                        x = px, z = pz, y = baseY, baseY = baseY,
                        health = t.maxHealth, maxHealth = t.maxHealth,
                        shakeTimer = 0, shakeOffsetX = 0, shakeOffsetY = 0,
                        length = t.isTall and random(5, 15) or nil,
                        scale = propScale, bobTimer = random() * pi * 2,
                        bobAmount = t.bobAmount or 0, radius = t.radius or 0.75,
                        surfaceOffset = t.surfaceOffset or 0, isWaterSurface = t.isWaterSurface,
                        img = t.imgObj
                    }
                    nextPropId = nextPropId + 1
                    gridInsert(px, pz)
                    props[#props + 1] = prop
                    spawned = spawned + 1
                    ModAPI.emit("onPropSpawn", prop)
                end
            end
        end
        ::continue::
    end
end

local function plantCrop(tile, x, z, growingType, stages)
    if not tile or not tile.textureName then return false end
    if ModAPI.runHooks("onPlantSeed", tile, x, z) == true then return true end
    if not plantableTiles[tile.textureName] then return false end

    local key = utils.tileKey(x, z)
    if occupiedTiles[key] then return false end
    occupiedTiles[key] = true

    local stageImg = resolveImage(stages[1].img)
    local prop = {
        id = nextPropId, type = growingType, stage = 1, growTimer = stages[1].growTime,
        x = floor(x) + 0.5, z = floor(z) + 0.5, y = tile.height, img = stageImg,
        playerPlaced = true,
    }
    props[#props + 1] = prop
    nextPropId = nextPropId + 1
    return true
end

local function plantAppleSeed(tile, x, z)
    return plantCrop(tile, x, z, "growingTree", treeStages)
end

local function plantWildPotato(tile, x, z)
    return plantCrop(tile, x, z, "growingWildPotato", wildPotatoStages)
end

local function clearProps()
    for i = #props, 1, -1 do props[i] = nil end
    occupiedTiles = {}
    nextPropId = 1
end

local function loadSavedProps(savedProps)
    clearProps()
    if type(savedProps) ~= "table" then return end

    for i = 1, #savedProps do
        local p = savedProps[i]
        if p.type == "growingTree" or p.type == "growingWildPotato" then
            local stages = (p.type == "growingWildPotato") and wildPotatoStages or treeStages
            local stage = p.stage or 1
            local stageData = stages[stage]
            local prop = {
                id = p.id or nextPropId, type = p.type, stage = stage,
                growTimer = p.growTimer or (stageData and stageData.growTime or 0),
                x = p.x, y = p.y, z = p.z, img = stageData and resolveImage(stageData.img), scale = p.scale or 1,
                playerPlaced = p.playerPlaced,
            }
            nextPropId = max(nextPropId, prop.id + 1)
            props[#props + 1] = prop
            if prop.x and prop.z then occupiedTiles[utils.tileKey(prop.x, prop.z)] = true end
        else
            local idx = (p.typeId and propIndexById[p.typeId]) or p.typeIndex
            local t = propTypes[idx]
            if t then
                local prop = {
                    id = p.id or nextPropId, typeIndex = idx, typeId = t.typeId,
                    x = p.x, y = p.y, z = p.z, health = p.health or t.maxHealth, maxHealth = p.maxHealth or t.maxHealth,
                    shakeTimer = p.shakeTimer or 0, shakeOffsetX = p.shakeOffsetX or 0, shakeOffsetY = p.shakeOffsetY or 0,
                    length = p.length, isCut = p.isCut == true or p.isCut == 1, scale = p.scale or 1, baseY = p.baseY or p.y,
                    bobTimer = p.bobTimer or 0, bobAmount = p.bobAmount or 0, radius = p.radius or 0.75,
                    surfaceOffset = p.surfaceOffset or 0, isWaterSurface = p.isWaterSurface,
                    playerPlaced = p.playerPlaced,
                    img = (p.isCut == true or p.isCut == 1) and t.cutImgObj or t.imgObj,
                }
                nextPropId = max(nextPropId, prop.id + 1)
                props[#props + 1] = prop
                if prop.x and prop.z then occupiedTiles[utils.tileKey(prop.x, prop.z)] = true end
            end
        end
    end
end

local function updateProps(dt)
    for i = #props, 1, -1 do
        local p = props[i]
        local t = getPropType(p)
        if t and t.onUpdate then t.onUpdate(p, dt) end
        ModAPI.emit("onPropUpdate", p, dt)

        if p.isWaterSurface then
            p.bobTimer = (p.bobTimer or 0) + dt * 1.4
            p.y = (p.baseY or p.y) + sin(p.bobTimer) * (p.bobAmount or 0.03)
        elseif p.type == "growingTree" or p.type == "growingWildPotato" then
            p.growTimer = p.growTimer - dt
            if p.growTimer <= 0 then
                local nextStage = p.stage + 1
                local stages = (p.type == "growingWildPotato") and wildPotatoStages or treeStages
                local stageData = stages[nextStage]
                if stageData then
                    p.stage = nextStage
                    p.img = resolveImage(stageData.img)
                    p.growTimer = stageData.growTime
                else
                    local finalType = (p.type == "growingWildPotato") and "wild_potato" or "tree"
                    local finalDef = propRegistry:get(finalType) or propTypes[1]
                    local finalIdx = (finalDef and finalDef.id and propIndexById[finalDef.id]) or 1
                    props[i] = {
                        id = p.id, typeIndex = finalIdx, typeId = finalDef and finalDef.id or finalType,
                        x = p.x, z = p.z, y = p.y,
                        health = finalDef and finalDef.maxHealth or 10,
                        maxHealth = finalDef and finalDef.maxHealth or 10,
                        shakeTimer = 0, shakeOffsetX = 0, shakeOffsetY = 0,
                        img = finalDef and finalDef.imgObj or treeCutImg, playerPlaced = p.playerPlaced,
                    }
                end
            end
        end
    end

    for i = #shakingProps, 1, -1 do
        local prop = shakingProps[i]
        local timer = prop.shakeTimer - dt
        prop.shakeTimer = timer

        if timer <= 0 then
            prop.shakeOffsetX, prop.shakeOffsetY = 0, 0
            table.remove(shakingProps, i)
        else
            local intensity = 6
            prop.shakeOffsetX = (random() - 0.5) * intensity
            prop.shakeOffsetY = (random() - 0.5) * intensity
        end
    end
end

local MAX_RENDER_DIST_SQ = 35 * 35

local function drawProps(propList, drawWithStencil, drawWorldQuad)
    local cx, cz = countryball.x, countryball.z
    local pixelToWorldY = 0.0075
    local camChunkX = floor(camera.x / CHUNK_SIZE)
    local camChunkZ = floor(camera.z / CHUNK_SIZE)

    for i = 1, #propList do
        local prop = propList[i]
        local dx, dz = prop.x - cx, prop.z - cz
        local distSq = dx * dx + dz * dz
        local propChunkX, propChunkZ = floor(prop.x / CHUNK_SIZE), floor(prop.z / CHUNK_SIZE)

        if distSq <= MAX_RENDER_DIST_SQ and
            (propChunkX - camChunkX) ^ 2 + (propChunkZ - camChunkZ) ^ 2 <= CHUNK_RADIUS_SQ then
            local t = getPropType(prop)
            local pScale = prop.scale or 1

            if t and t.customDraw then
                t.customDraw(prop, drawWithStencil)
            elseif prop.type == "growingTree" or prop.type == "growingWildPotato" then
                drawWithStencil(prop.x, prop.y - 0.04, prop.z, prop.img, false, pScale, pScale)
            elseif t and t.surface then
                drawSurProp(prop, prop.img or t.imgObj, drawWorldQuad)
            elseif t then
                if t.isTall then
                    drawWithStencil(prop.x, prop.y - 0.04, prop.z, t.imgBottomObj, false, pScale, pScale)
                    local currentYOffset = 0.04
                    local bottomH = t.imgBottomObj and t.imgBottomObj:getHeight() or 16
                    local middleH = t.imgMiddleObj and t.imgMiddleObj:getHeight() or 16
                    local topH = t.imgTopObj and t.imgTopObj:getHeight() or 16

                    for layer = 1, (prop.length or 1) do
                        local yShift = (bottomH + (layer - 1) * middleH) * pixelToWorldY
                        drawWithStencil(prop.x, prop.y - currentYOffset + yShift, prop.z, t.imgMiddleObj, false, pScale, pScale)
                    end
                    local topShift = (bottomH + (prop.length or 1) * middleH) * pixelToWorldY
                    drawWithStencil(prop.x, prop.y - currentYOffset + topShift, prop.z, t.imgTopObj, false, pScale, pScale)
                else
                    drawWithStencil(prop.x, prop.y - 0.04, prop.z, prop.img or t.imgObj, false, pScale, pScale)
                end
            end

            if distSq < 9 then
                local topY
                if t and t.isTall then
                    local bottomH = t.imgBottomObj and t.imgBottomObj:getHeight() or 16
                    local middleH = t.imgMiddleObj and t.imgMiddleObj:getHeight() or 16
                    local topH = t.imgTopObj and t.imgTopObj:getHeight() or 16
                    topY = prop.y + (bottomH + (middleH * (prop.length or 0)) + topH) * pixelToWorldY * pScale
                elseif t then
                    topY = prop.y + (t.h or 0) * pixelToWorldY * pScale
                end

                if topY and prop.type ~= "growingTree" and prop.type ~= "growingWildPotato" then
                    local sx, sy, z = camera:project3D(prop.x, topY, prop.z)
                    if sx and sy and z > 0 then
                        local barScale = (1 / z) * 6
                        local barW, barH = 40 * barScale, 6 * barScale
                        local healthRatio = (prop.health / (prop.maxHealth or (t and t.maxHealth) or 10)) or 1
                        local bx = sx - barW * 0.5 + (prop.shakeOffsetX or 0) * barScale
                        local by = sy - 4 * barScale + (prop.shakeOffsetY or 0) * barScale

                            lg.push("all")
                            lg.setDepthMode("always", false)
                        lg.setColor(0, 0, 0, 1)
                        lg.rectangle("fill", bx, by, barW, barH)
                        lg.setColor(1 - healthRatio, healthRatio, 0)
                        lg.rectangle("fill", bx + barScale, by + barScale, (barW - 2 * barScale) * healthRatio, barH - 2 * barScale)
                            lg.pop()
                    end
                end
            end
        end
    end
    lg.setColor(1, 1, 1)
end

local function damageContactEntity(entity, prop, dt)
    local t = getPropType(prop)
    if not entity or not prop or not t or not t.contactDamage then return false end

    entity.cactusDamageCooldown = math.max(0, (entity.cactusDamageCooldown or 0) - (dt or 0))
    if entity.cactusDamageCooldown > 0 then return false end

    local entityHalfWidth, entityHalfDepth = (entity.w or 1) * 0.5, (entity.d or 1) * 0.5
    local radius = prop.radius or t.radius or 0.75
    local dx, dz = entity.x - prop.x, entity.z - prop.z
    local horizontalRange = radius + max(entityHalfWidth, entityHalfDepth)
    if dx * dx + dz * dz > horizontalRange * horizontalRange then return false end

    local height = max(1, (t.h or 0) * 0.0075)
    local entityBottom, entityTop = entity.y or 0, (entity.y or 0) + (entity.h or 1)
    if entityTop <= prop.y or entityBottom >= prop.y + height then return false end

    if ModAPI.runHooks("onPropContact", entity, prop, dt) == true then return true end
    if t.onContact and t.onContact(prop, entity, dt) == true then return true end

    local len = sqrt(dx * dx + dz * dz)
    local dirX, dirZ = (len > 0) and (dx / len) or 1, (len > 0) and (dz / len) or 0
    entity:takeDamage(t.contactDamage, dirX, dirZ)
    entity.cactusDamageCooldown = 1
    return true
end

local function handleMousePressed(mx, my)
    local cx, cz = countryball.x, countryball.z
    local selected = Inventory:getSelected()

    for i = #props, 1, -1 do
        local prop = props[i]
        local t = getPropType(prop)
        if t then
            local dx, dz = prop.x - cx, prop.z - cz
            if dx * dx + dz * dz < 9 then
                local sx, sy, z = camera:project3D(prop.x, prop.y, prop.z)
                if sx and z > 0 then
                    local propHeight = t.h or 1
                    if t.isTall and prop.length and t.imgBottomObj and t.imgMiddleObj and t.imgTopObj then
                        propHeight = t.imgBottomObj:getHeight() + (t.imgMiddleObj:getHeight() * prop.length) + t.imgTopObj:getHeight()
                    end
                    local scale = (1 / z) * 6 * (prop.scale or 1)
                    local w, h = (t.w or 1) * scale, propHeight * scale

                    if mx >= sx - w / 2 and mx <= sx + w / 2 and my >= sy - h and my <= sy then
                        if t.contactDamage and not selected then
                            damageContactEntity(countryball, prop, 0)
                        end

                        local multiplier = selected and ItemsModule.getToolMultiplier(selected.type, t.bestTool) or 1
                        local damage = multiplier

                        if ModAPI.runHooks("onPropHit", prop, damage, selected) == true then return true end
                        if t.onHit and t.onHit(prop, countryball, selected, damage) == true then return true end

                        prop.health = prop.health - damage
                        local debrisImg = prop.img or t.imgObj or t.imgBottomObj
                        Particles.spawnBurst(debrisImg, prop.x, prop.y + 0.5, prop.z, 3, t.hitParticleOpts or hitParticleOpts)

                        if prop.shakeTimer <= 0 then
                            prop.shakeTimer = 0.07
                            shakingProps[#shakingProps + 1] = prop
                        end

                        if t.extraDrops then
                            for _, drop in ipairs(t.extraDrops) do
                                if random() < (drop.chance or 1) then
                                    ItemsModule.dropItem(prop.x, prop.y + 0.75, prop.z, drop.item)
                                end
                            end
                        end

                        local wasRemoved = false
                        if prop.health <= 0 then
                            ModAPI.runHooks("onPropBreak", prop, countryball)
                            if t.onBreak then t.onBreak(prop, countryball) end

                            if t.isTree and not prop.isCut then
                                prop.isCut = true
                                prop.img = t.cutImgObj
                                prop.health = 5
                                prop.maxHealth = 5
                            else
                                local rewards = t.rewards or {}
                                local HookedRewards = ModAPI.runFilter("onPropRewards", rewards, prop) or rewards
                                for r = 1, #HookedRewards do
                                    local rewardData = HookedRewards[r]
                                    local amt = random(rewardData.count[1], rewardData.count[2])
                                    for _ = 1, amt do
                                        ItemsModule.dropItem(prop.x + (random() - 0.5) * 0.5, prop.y + 0.8,
                                            prop.z + (random() - 0.5) * 0.5, rewardData.item)
                                    end
                                end
                                Particles.spawnBurst(debrisImg, prop.x, prop.y + 0.5, prop.z, 10, t.destroyParticleOpts or destroyParticleOpts)
                                table.remove(props, i)
                                if prop.x and prop.z then occupiedTiles[utils.tileKey(prop.x, prop.z)] = nil end
                                wasRemoved = true
                            end
                        end

                        if prop.id and MultiplayerMenu and MultiplayerMenu.isActive and MultiplayerMenu:isActive() then
                            if wasRemoved then
                                MultiplayerMenu:send({sys = "prop_remove", id = prop.id})
                            else
                                MultiplayerMenu:send({
                                    sys = "prop_hit", id = prop.id,
                                    health = prop.health, cut = prop.isCut and 1 or 0,
                                })
                            end
                        end
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function updateCactusContact(entity, dt)
    if not entity then return false end
    entity.cactusDamageCooldown = math.max(0, (entity.cactusDamageCooldown or 0) - (dt or 0))
    for i = 1, #props do
        if damageContactEntity(entity, props[i], dt) then return true end
    end
    return false
end

local function findPropById(id)
    for i = 1, #props do
        if props[i].id == id then return props[i], i end
    end
    return nil
end

local function applyNetworkHit(id, health, cut)
    local prop = findPropById(id)
    if not prop then return end
    prop.health = health
    local t = getPropType(prop)
    if cut and t then
        prop.isCut = true
        prop.img = t.cutImgObj
    end
    if prop.shakeTimer <= 0 then
        prop.shakeTimer = 0.07
        shakingProps[#shakingProps + 1] = prop
    end

    local debrisImg = prop.img or (t and (t.imgObj or t.imgBottomObj))
    Particles.spawnBurst(debrisImg, prop.x, prop.y + 0.5, prop.z, 3, (t and t.hitParticleOpts) or hitParticleOpts)
end

local function applyNetworkRemove(id)
    local prop, i = findPropById(id)
    if not prop then return end

    local t = getPropType(prop)
    local debrisImg = prop.img or (t and (t.imgObj or t.imgBottomObj))
    Particles.spawnBurst(debrisImg, prop.x, prop.y + 0.5, prop.z, 10, (t and t.destroyParticleOpts) or destroyParticleOpts)
    table.remove(props, i)
    if prop.x and prop.z then occupiedTiles[utils.tileKey(prop.x, prop.z)] = nil end
end

return {
    spawnProps = spawnProps,
    updateProps = updateProps,
    drawProps = drawProps,
    handleMousePressed = handleMousePressed,
    updateCactusContact = updateCactusContact,
    plantAppleSeed = plantAppleSeed,
    plantWildPotato = plantWildPotato,
    loadSavedProps = loadSavedProps,
    clearProps = clearProps,
    applyNetworkHit = applyNetworkHit,
    applyNetworkRemove = applyNetworkRemove,
    props = props,
    treeStages = treeStages,
    wildPotatoStages = wildPotatoStages,
    plantableTiles = plantableTiles,
}