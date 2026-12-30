local love, lg = require("love"), love.graphics

lg.setDefaultFilter("nearest", "nearest")
lg.setFrontFaceWinding("ccw")

local gamestate = "menu"
local m = math
local sqrt, floor, sin, cos, max, min, random, abs, huge = m.sqrt, m.floor, m.sin, m.cos, m.max, m.min, m.random, m.abs, m.huge

local src = "source."
local hud = src.."hud."
local proj = src.."projectile."
local menu = src.."menus."
local utl = src.."utils."

local imgF = "image/"
local matF = "image/materials/"
local lastMouseX, lastMouseY = love.mouse.getPosition()

local camera = require(proj.."camera")
local lib3d = require(proj.."lib3d")
local countryball = require(src.."countryball")
local mobs = require(src.."mobs")
local ItemsModule = require(src.."items")
local Inventory = require(hud.."inv")
local Crafting = require(hud.."craft")
local Knapping = require(hud.."knap")
local Pottery = require(hud.."pottery")
local Firepit = require(hud.."firepit")
local Pitkiln = require(hud.."pitkiln")
local Chest = require(hud.."chest")
local Achievement = require(hud.."achievement")
local Progression = require(src.."progression")
local verts = require(proj.."verts")
local Props = require(src.."props")
local utils = require(utl.."utils")
local tweens = require(utl.."tweens")
local Collision = require(src.."collision")
local OptMenu = require(menu.."options")
local SkinsMenu = require(menu.."skins")
local ModsMenu = require(menu.."mods")
local CreditsMenu = require(menu.."credits")
local HelpMenu = require(menu.."help")
MultiplayerMenu = require(menu.."multiplayer")
local ModAPI = require(src.."api.mod")
local Cursor = require(hud.."cursor")
local MobileUI = require(hud.."mobile")
local healthBar = require(hud.."health_bar")
local hungerBar = require(hud.."hunger_bar")
Mapsave = require(proj.."map.save")
local Particles = require(proj.."particles")
local skyBox = require(proj.."skybox")
local nightCycle = require(proj.."night_cycle")
local Audio = require(src.."audio")
local Console = require(utl.."console")
local Transition = require(utl.."transition")
local Map = require(proj.."map.map")
local Preview = require(proj.."map.preview")
local MultiplayerAPI = require(src.."api.multiplayer")
local Placements = require(proj.."placements")

local visible_idk = {cursor = true, skyBox = false}
local clamp = utils.clamp

local particlesImgs = {
    smoke = {
        lg.newImage(imgF.."particles/smoke/1.png"),
        lg.newImage(imgF.."particles/smoke/2.png"),
        lg.newImage(imgF.."particles/smoke/3.png"),
        lg.newImage(imgF.."particles/smoke/4.png"),
    },
    fire = {
        lg.newImage(imgF.."particles/fire/1.png"),
        lg.newImage(imgF.."particles/fire/2.png"),
        lg.newImage(imgF.."particles/fire/3.png"),
    },
}
local breakHitParticleOpts = {
    radius = 0.05,
    speedMin = 0.2,
    speedMax = 0.5,
    upwardBias = 0.15,
    lifetimeMin = 0.5,
    lifetimeMax = 0.8,
    scaleMin = 0.08,
    scaleMax = 0.16,
    alpha = 1,
    gravity = 2,
    rise = -1,
}
monochromeShader = love.graphics.newShader("shaders/monochrome.glsl")
local breakParticleOpts = {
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

local itemsOnGround, itemTypes, items = ItemsModule.itemsOnGround, ItemsModule.itemTypes, ItemsModule.items

local chunkCfg = Map.chunkCfg
local base_width, base_height = lg.getDimensions()
local renderDistance = chunkCfg.size * chunkCfg.radius
local renderDistanceSq = renderDistance * renderDistance

local bw, bh= 256, 256
local propCount = floor(1250 * (bw * bh) / (550 * 550))

collectgarbage("setpause", 130)
local menuItems = {"Play", "Multiplayer", "Mods", "Skins", "Options", "Credits", "Help", "Quit"}
local selectedIndex, menuX, menuSpacing = 1, 20, base_height / 8
local menuCamX, menuCamZ, menuTargetCamX, menuTargetCamZ = 50, 50, 50, 50

local pauseOpen, pauseProgress = false, 0
Inventory.centered = MobileUI.isMobile
local function mobileControlsActive()
    return MobileUI.isMobile and gamestate == "game" and not pauseOpen
        and not Crafting.open and not Knapping.open and not Pottery.open
        and not Firepit.open and not Pitkiln.open and not Console.active
end

local mobileKeyboard = {
    isDown = function(key)
        return love.keyboard.isDown(key) or MobileUI.isDown(key)
    end
}

worldList = {}
local selectedWorldIndex = 1
local currentWorldName = nil
local worldMapDirty = false

local pauseItems, pauseSelected = {"Resume", "Options", "Leave"}, 1
local pauseSmooth = 10

playerIsDead = false
local gameOverItems, gameOverSelected = {"Respawn", "Main Menu"}, 1
local gameOverAnim = 0
local deathAge = nil
local prevGamestate = nil

local autosaveInterval, autosaveTimer = 30, 0

local titleImage = lg.newImage(imgF.."menu/main/title.png")
local pauseImage = lg.newImage(imgF.."menu/pause/pause.png")

materials = {}

function initializeMaterials()
    local baseMaterials = {
        grassNormal = matF.."grass_type/normal.png",
        grassHot = matF.."grass_type/hot.png",
        grassCold= matF.."grass_type/cold.png",
        grassRainforest= matF.."grass_type/rainforest.png",
        grassSteppe = matF.."grass_type/steppe.png",
        sandNormal = matF.."sand_type/normal.png",
        sandGarnet= matF.."sand_type/garnet.png",
        sandGypsum = matF.."sand_type/gypsum.png",
        sandOlivine = matF.."sand_type/olivine.png",
        sandPinkCoral = matF.."sand_type/pink_coral.png",
        moonSand = matF.."moon_sand.png",
        snow = matF.."snow.png",
        waterSmall = matF.."water_type/type1.png",
        waterMedium = matF.."water_type/type2.png",
        waterDeep = matF.."water_type/type3.png",
        stone = matF.."stone_type/stone.png",
        granite = matF.."stone_type/granite.png",
        gabbro = matF.."stone_type/gabbro.png",
        porphyry = matF.."stone_type/porphyry.png",
        basalt = matF.."stone_type/basalt.png",
        stone_dark = matF.."stone_type/stone_dark.png",
        pumice = matF.."stone_type/pumice.png",
        rhyolite = matF.."stone_type/rhyolite.png",
        shale = matF.."stone_type/shale.png",
        limestone = matF.."stone_type/limestone.png",
        gravel = matF.."gravel.png",
        sandWet = matF.."sand_type/wet.png",
        oak_log = matF.."wood/oak/log.png",
        oak_planks = matF.."wood/oak/plank.png",
        acacia_log = matF.."wood/acacia/log.png",
        acacia_planks = matF.."wood/acacia/plank.png",
        kapok_log = matF.."wood/kapok/log.png",
        kapok_planks = matF.."wood/kapok/plank.png",
        dirt = matF.."dirt.png",
        lava = matF.."lava.png",
        dirt_clay = matF.."dirt_clay.png",
        farmland = matF.."farmland.png",
        dirtWet = matF.."dirtWet.png",
        farmlandWet = matF.."farmlandWet.png",
    }
    for id, path in pairs(baseMaterials) do
        materials[id] = love.graphics.newImage(path)
    end
    for id, def in pairs(ModAPI.materials) do
        if def.path then
            materials[id] = ModAPI.image(def.path) or materials.stone
        end
    end
end

local getTileAt = Map.getTileAt
local getChunkCoord = Map.getChunkCoord
local getSafeSpawnY = Map.getSafeSpawnY
local biomeToTexture = Map.biomeToTexture
local function regenerateMap(w, d, seed)
    Map.regenerateMap(w, d, seed, materials, Placements)
end

function refreshWorldList()
    worldList = {}
    Preview:clearCache()
    local items = love.filesystem.getDirectoryItems(Mapsave.saveFolder)
    for _, name in ipairs(items) do
        local info = love.filesystem.getInfo(Mapsave.saveFolder .. "/" .. name .. "/mapsave.json")
        if info then table.insert(worldList, name) end
    end
    if #worldList == 0 then selectedWorldIndex = 0 else selectedWorldIndex = 1 end
end

local function resetWorldFromMods()
    regenerateMap(bh, bw, Map.mapSeed)
    updateTileMeshes(true)
end

local function saveWorldState(worldName, includeMap)
    if not worldName then return false end

    local saves = {
        {"countryball", function() return Mapsave.saveCountryball(countryball, worldName) end},
        {"inventory", function() return Mapsave.saveInventory(Inventory, worldName) end},
        {"placements", function() return Mapsave.savePlacements(Placements.placed, worldName) end},
        {"props", function() return Mapsave.saveProps(Props.props, worldName) end},
        {"dropped items", function() return Mapsave.saveDroppedItems(itemsOnGround, worldName) end},
        {"mobs", function() return Mapsave.saveMobs(mobs.entities, worldName) end},
        {"progression", function() return Mapsave.saveProgression(Progression:saveState(), worldName) end},
    }
    local success = true
    if includeMap then
        local ok, err = Mapsave.save(Map.baseplateTiles, materials, worldName, {seed = Map.mapSeed})
        if not ok then
            print("Failed to save world map: " .. tostring(err))
            success = false
            worldMapDirty = true
        else
            worldMapDirty = false
        end
    end
    for i = 1, #saves do
        local save = saves[i]
        local ok, err = save[2]()
        if not ok then
            print("Failed to save " .. save[1] .. ": " .. tostring(err))
            success = false
        end
    end
    return success
end

local function loadWorldState(worldName, fallbackPropCount)
    local cbState = Mapsave.loadCountryball(worldName)
    if type(cbState) == "table" then
        local fields = {
            "x", "y", "z", "velocityX", "velocityY", "velocityZ",
            "health", "maxHealth", "hunger", "maxHunger", "hungerExhaustion",
            "onGround", "flip", "currentAge", "potteryItemsCrafted", "copperSmelted",
        }
        for i = 1, #fields do
            local key = fields[i]
            if cbState[key] ~= nil then countryball[key] = cbState[key] end
        end
    else
        local spawnX, spawnZ = floor(bw / 2), floor(bh / 2)
        countryball.x, countryball.z = spawnX, spawnZ
        countryball.y = getSafeSpawnY(spawnX, spawnZ)
        countryball.health, countryball.hunger = countryball.maxHealth, countryball.maxHunger
        countryball.hungerExhaustion = 0
        countryball.velocityX, countryball.velocityY, countryball.velocityZ = 0, 0, 0
        countryball.onGround, countryball.flip = false, false
        countryball.currentAge = "stone_age"
        countryball.potteryItemsCrafted, countryball.copperSmelted = 0, 0
    end
    healthBar.maxHealth = countryball.maxHealth
    healthBar.lastHealth = countryball.health
    healthBar:setHealth(countryball.health)
    hungerBar.maxHunger = countryball.maxHunger
    hungerBar.lastHunger = countryball.hunger
    hungerBar:setHunger(countryball.hunger)

    local invData = Mapsave.loadInventory(worldName)
    Inventory.items = {}
    for i = 1, Inventory.maxSlots do Inventory.items[i] = nil end
    Inventory.selectedSlot = 1
    Inventory:clearHeld()
    if type(invData) == "table" then
        for i = 1, Inventory.maxSlots do
            local slot = invData.items and invData.items[i]
            if type(slot) == "table" and type(slot.type) == "string"
                and type(slot.count) == "number" and slot.count > 0 then
                Inventory.items[i] = {
                    type = slot.type, count = slot.count, durability = slot.durability,
                }
            end
        end
        Inventory.selectedSlot = math.max(1, math.min(Inventory.maxSlots, tonumber(invData.selectedSlot) or 1))
        Inventory.heldItem = type(invData.heldItem) == "string" and invData.heldItem or nil
        Inventory.heldCount = Inventory.heldItem and (tonumber(invData.heldCount) or 0) or 0
        Inventory.heldDurability = Inventory.heldItem and invData.heldDurability or nil
    end

    Placements.placed = Mapsave.loadPlacements(worldName) or {}
    for _, placement in ipairs(Placements.placed) do
        placement.texture = materials[placement.type] or materials.stone
    end

    local savedProps = Mapsave.loadProps(worldName)
    if savedProps then
        Props.loadSavedProps(savedProps)
    else
        Props.clearProps()
        Props.spawnProps(fallbackPropCount or propCount, bw, bh, getTileAt)
    end

    local savedItems = Mapsave.loadDroppedItems(worldName)
    for i = #itemsOnGround, 1, -1 do itemsOnGround[i] = nil end
    if type(savedItems) == "table" then
        for i = 1, #savedItems do
            local item = savedItems[i]
            if type(item) == "table" and type(item.type) == "string"
                and type(item.x) == "number" and type(item.y) == "number" and type(item.z) == "number" then
                itemsOnGround[#itemsOnGround + 1] = {
                    x = item.x, y = item.y, z = item.z, type = item.type,
                    count = item.count or 1, durability = item.durability,
                    velocityY = item.velocityY or 0,
                }
            end
        end
    end

    local savedMobs = Mapsave.loadMobs(worldName)
    if type(savedMobs) == "table" then
        mobs.entities = {}
        mobs.sync()
        for i = 1, #savedMobs do
            local mob = savedMobs[i]
            if type(mob) == "table" and type(mob.type) == "string" and mobs.types[mob.type]
                and type(mob.x) == "number" and type(mob.y) == "number" and type(mob.z) == "number" then
                mobs.entities[#mobs.entities + 1] = mob
            end
        end
    else
        mobs.spawnRandom(bw, bh, getTileAt)
    end

    Progression:resetState()
    local progression = Mapsave.loadProgression(worldName)
    if type(progression) == "table" then Progression:loadState(progression) end
end

function createNewWorld(name)
    local nm = name or ("World_" .. tostring(os.time()))
    Map.mapSeed = love.math.random(1, 2147483646)
    regenerateMap(bh, bw, Map.mapSeed)
    currentWorldName = nm
    --Placements.baseTiles = baseplateTiles
    
    local sx, sz = floor(bw/2), floor(bh/2)
    countryball.x = sx
    countryball.z = sz
    countryball.y = getSafeSpawnY(sx, sz)
    countryball.health = countryball.maxHealth
    countryball.hunger = countryball.maxHunger
    healthBar:setHealth(countryball.health)
    hungerBar:setHunger(countryball.hunger)
    countryball.hungerExhaustion = 0
    countryball.velocityX, countryball.velocityY, countryball.velocityZ = 0, 0, 0
    countryball.onGround, countryball.flip = false, false
    countryball.currentAge = "stone_age"
    countryball.potteryItemsCrafted, countryball.copperSmelted = 0, 0
    
    Inventory.items = {}
    for i = 1, Inventory.maxSlots do Inventory.items[i] = nil end
    Inventory.selectedSlot = 1
    Inventory:clearHeld()
    
    Placements.placed = {}
    Props.clearProps()
    Props.spawnProps(propCount, bw, bh, getTileAt)
    mobs.spawnRandom(bw, bh, getTileAt)
    for i = #itemsOnGround, 1, -1 do itemsOnGround[i] = nil end
    Progression:resetState()
    saveWorldState(nm, true)

    playerIsDead = false
    updateTileMeshes(true)
    gamestate = "game"
end
function loadWorld(name)
    if not name then return end
    local loaded, loadedTileGrid, meta = Mapsave.load(materials, nil, name)
    if loaded then
        Map.baseplateTiles = loaded
        Map.tileGrid = loadedTileGrid
        Map.mapSeed = meta.seed or Map.mapSeed
        worldMapDirty = false
        if not Map.baseplateTiles._tileChunks then
            local tileChunks = {}
            local chunkSize = chunkCfg.size or 4
            for i, tile in ipairs(Map.baseplateTiles) do
                local cx, cz = tile.chunkX, tile.chunkZ
                if cx == nil or cz == nil then
                    cx = floor((tile.x or 0) / chunkSize)
                    cz = floor((tile.z or 0) / chunkSize)
                    tile.chunkX = cx
                    tile.chunkZ = cz
                end
                local ck = tostring(cx) .. ":" .. tostring(cz)
                tileChunks[ck] = tileChunks[ck] or {}
                table.insert(tileChunks[ck], i)
            end
            Map.baseplateTiles._tileChunks = tileChunks
        end
        --Placements.baseTiles = baseplateTiles
        currentWorldName = name
        loadWorldState(name)

        playerIsDead = false
        updateTileMeshes(true)
        gamestate = "game"
    end
end

local function deleteWorld(name)
    if not name then return end
    local folder = Mapsave.saveFolder .. "/" .. name
    local saveFile = folder .. "/mapsave.json"
    if love.filesystem.getInfo(saveFile) then
        love.filesystem.remove(saveFile)
    end
    if love.filesystem.getInfo(folder) then
        pcall(function() love.filesystem.remove(folder) end)
    end
    refreshWorldList()
end

function triggerGameOver()
    playerIsDead = true
    deathAge = Progression:getCurrentAge()
    gameOverSelected = 1
    gameOverAnim = 0
    love.mouse.setVisible(true)
    Transition.startFade(0.6, function()
        gamestate = "gameover"
    end)
end

function respawnPlayer()
    healthBar:setHealth(healthBar.maxHealth)
    hungerBar:setHunger(hungerBar.maxHunger)
    countryball.hunger = hungerBar.maxHunger
    countryball.hungerExhaustion = 0
    countryball.isDamaged = false
    countryball.starveTimer = 0
    countryball.velocityX, countryball.velocityZ, countryball.velocityY = 0, 0, 0

    local sx, sz = floor(bw / 2), floor(bh / 2)
    countryball.x, countryball.z = sx, sz
    countryball.y = getSafeSpawnY(sx, sz)

    playerIsDead = false
    love.mouse.setVisible(false)
    Transition.startFade(0.6, function()
        gamestate = "game"
    end)
end

local dirtTimers = {}
local DIRT_TO_GRASS_TIME = 30
local wetSoilTimers = {}
local WET_SOIL_TIME = 45
local WET_SOIL_RADIUS = 2

local wetSoilNames = {
    dirtWet = true,
    farmlandWet = true,
}
local soilNames = {
    dirt = true,
    dirtWet = true,
    farmland = true,
    farmlandWet = true,
}
local waterNames = {
    waterSmall = true,
    waterMedium = true,
    waterDeep = true,
}

--Placements.baseTiles = baseplateTiles
local preloadedTiles = {}
local preloadedTileCount = 0
local preloadedTerrainBatches = {}
local preloadedTerrainBatchCount = 0

local tilesToRenderPool = {}
local tilesToRenderCount = 0
local chunkKeyCache = {}

local function getChunkKey(cx, cz)
    local row = chunkKeyCache[cx]
    if not row then
        row = {}
        chunkKeyCache[cx] = row
    end
    local key = row[cz]
    if not key then
        key = cx .. ":" .. cz
        row[cz] = key
    end
    return key
end

local MESH_REFRESH = 0.1
local lastView = {time = -1}

local function viewChanged()
    local v = lastView
    return v.time < 0 or love.timer.getTime() - v.time >= MESH_REFRESH
        or abs(camera.x - v.x) > 0.2 or abs(camera.y - v.y) > 0.2 or abs(camera.z - v.z) > 0.2
        or abs(camera.yaw - v.yaw) > 0.04 or abs(camera.pitch - v.pitch) > 0.04
        or camera.zoom ~= v.zoom or gamestate ~= v.state
end

function updateTileMeshes(force)
    if not force and not viewChanged() then return end
    local v = lastView
    v.x, v.y, v.z, v.yaw, v.pitch = camera.x, camera.y, camera.z, camera.yaw, camera.pitch
    v.zoom, v.state, v.time = camera.zoom, gamestate, love.timer.getTime()
    camera:updateProjectionConstants()

    local camChunkX, camChunkZ = getChunkCoord(camera.x), getChunkCoord(camera.z)
    local r = chunkCfg.radius
    local chunkSize = chunkCfg.size or 4
    local chunkCullRadius = chunkSize * 0.75
    tilesToRenderCount = 0
    local tileChunks = Map.baseplateTiles._tileChunks
    local baseplateTiles = Map.baseplateTiles
    for cz = camChunkZ - r, camChunkZ + r do
        for cx = camChunkX - r, camChunkX + r do
            local chunkCenterX = cx * chunkSize + chunkSize * 0.5
            local chunkCenterZ = cz * chunkSize + chunkSize * 0.5
            if camera:isInViewFrustum(chunkCenterX, chunkCenterZ, chunkCullRadius) then
                local tileIndices = tileChunks[getChunkKey(cx, cz)]
                if tileIndices then
                    for i = 1, #tileIndices do
                        tilesToRenderCount = tilesToRenderCount + 1
                        tilesToRenderPool[tilesToRenderCount] = baseplateTiles[tileIndices[i]]
                    end
                end
            end
        end
    end
    for i = tilesToRenderCount + 1, #tilesToRenderPool do
        tilesToRenderPool[i] = nil
    end

    local quads = verts.generate(tilesToRenderPool, camera, renderDistanceSq, Map.tileGrid, materials)
    preloadedTiles, preloadedTileCount, preloadedTerrainBatches, preloadedTerrainBatchCount =
        verts.buildBatches(quads, materials.grass or materials.waterSmall, true)
end

local baseScale = 3
local referenceHalfHeight = 262
local imagePhonkCache = setmetatable({}, { __mode = "k" })
local worldMeshPool, worldMeshDrawCount = {}, 0
local activeWorldShader
local activeWorldTint = {1, 1, 1, 1}
local spriteUVs = {{0, 1}, {1, 1}, {1, 0}, {0, 0}}
local quadUVs = {{0, 0}, {1, 0}, {1, 1}, {0, 1}}

local function getTintChannel(tint, index, key)
    if type(tint) ~= "table" then return 1 end
    local value = tint[index]
    if value == nil then value = tint[key] end
    if type(value) ~= "number" then return 1 end
    return max(0, min(1, value))
end

local function getWorldMesh()
    worldMeshDrawCount = worldMeshDrawCount + 1
    local entry = worldMeshPool[worldMeshDrawCount]
    if not entry then
        entry = {
            mesh = lg.newMesh(verts.VFORMAT, 4, "fan", "dynamic"),
            vertices = {
                {0, 0, 0, 0, 0, 255, 255, 255, 255},
                {0, 0, 0, 0, 0, 255, 255, 255, 255},
                {0, 0, 0, 0, 0, 255, 255, 255, 255},
                {0, 0, 0, 0, 0, 255, 255, 255, 255},
            },
        }
        worldMeshPool[worldMeshDrawCount] = entry
    end
    return entry
end

local function drawWorldQuad(corners, texture, flip, alpha, reverse, uvLayout)
    if not texture then return end
    local entry = getWorldMesh()
    local vertices = entry.vertices
    local uv = uvLayout or quadUVs
    local textureMul = nightCycle.getTextureMultiplier() or {1, 1, 1}
    local red = max(0, min(1, textureMul[1] * activeWorldTint[1]))
    local green = max(0, min(1, textureMul[2] * activeWorldTint[2]))
    local blue = max(0, min(1, textureMul[3] * activeWorldTint[3]))
    local opacity = max(0, min(1, (alpha or 1) * activeWorldTint[4]))

    for i = 1, 4 do
        local sourceIndex = reverse and (5 - i) or i
        local corner, texCoord = corners[sourceIndex], uv[sourceIndex]
        vertices[i][1], vertices[i][2], vertices[i][3] = corner[1], corner[2], corner[3]
        vertices[i][4] = flip and (1 - texCoord[1]) or texCoord[1]
        vertices[i][5] = texCoord[2]
        vertices[i][6], vertices[i][7], vertices[i][8], vertices[i][9] = 255, 255, 255, 255
    end

    entry.mesh:setVertices(vertices)
    entry.mesh:setTexture(texture)
    lg.push("all")
    lg.setDepthMode("lequal", false)
    lg.setColor(red, green, blue, opacity)
    verts.drawTerrainMesh(entry.mesh, activeWorldShader, camera)
    lg.pop()
end

local function drawPlacementFace(placement, faceIndex)
    local corners = placement.corners
    if not corners or not placement.texture then return end
    drawWorldQuad(corners, placement.texture, false, 1, faceIndex == 2)
end


local spriteCorners = {{0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}}

--FIRST TIME IN HISTORY I RECODED THISS (or second)
local function drawWithStencil(objX, objY, objZ, img, flip, scaleX, scaleY, rotation, alpha, yOffset)
    if not img or (alpha and alpha <= 0) then return end

    local objChunkX, objChunkZ = getChunkCoord(objX), getChunkCoord(objZ)
    local camChunkX, camChunkZ = getChunkCoord(camera.x), getChunkCoord(camera.z)
    if (objChunkX - camChunkX) ^ 2 + (objChunkZ - camChunkZ) ^ 2 > chunkCfg.radius ^ 2 then
        return
    end
    if not camera:isInViewFrustum(objX, objZ, 1.0) then return end

    local y = objY + (yOffset or -0.04)
    local _, _, depth = camera:project3D(objX, y, objZ)
    if not depth or depth <= 0 then return end

    local size = imagePhonkCache[img]
    if not size then
        size = {img:getDimensions()}
        imagePhonkCache[img] = size
    end
    local pixelToWorld = (baseScale / 1.25) / referenceHalfHeight
    local halfWidth = size[1] * pixelToWorld * (scaleX or 1) * 0.5
    local height = size[2] * pixelToWorld * (scaleY or 1)
    local rightX, rightZ = camera._cosYaw, -camera._sinYaw
    local upX, upY, upZ = 0, 1, 0
    if rotation and rotation ~= 0 then
        local c, s = math.cos(rotation), math.sin(rotation)
        rightX, rightZ, upX, upY, upZ =
            rightX * c, rightZ * c, -camera._cosYaw * s, c, camera._sinYaw * s
    end
    local corners = spriteCorners
    local c1, c2, c3, c4 = corners[1], corners[2], corners[3], corners[4]
    c1[1], c1[2], c1[3] = objX - rightX * halfWidth, y, objZ - rightZ * halfWidth
    c2[1], c2[2], c2[3] = objX + rightX * halfWidth, y, objZ + rightZ * halfWidth
    c3[1], c3[2], c3[3] = c2[1] + upX * height, y + upY * height, c2[3] + upZ * height
    c4[1], c4[2], c4[3] = c1[1] + upX * height, y + upY * height, c1[3] + upZ * height
    drawWorldQuad(corners, img, flip, alpha or 1, false, spriteUVs)
end

local function isCursorOverInteractive(mx, my)
    mx = mx or love.mouse.getX()
    my = my or love.mouse.getY()
    for _, item in ipairs(itemsOnGround) do
        local sx, sy2, z2 = camera:project3D(item.x, item.y, item.z)
        if sx and z2 > 0 then
            local scale = lib3d.getProjectionScale(z2, 1, 1, 6)
            local img = ItemsModule.getItemImage(item.type)
            if img then
                local w, h = img:getWidth(), img:getHeight()
                local left, top = sx - w/2 * scale, sy2 - h * scale
                local right, bottom = left + w * scale, top + h * scale
                if mx >= left and mx <= right and my >= top and my <= bottom then
                    return true
                end
            end
        end
    end
    if Props and Props.props then
        for _, prop in ipairs(Props.props) do
            local px, py, pz = prop.x or prop.posX or prop.xpos, prop.y or prop.posY or prop.ypos, prop.z or prop.posZ or prop.zpos
            local img = prop.img or prop.image or prop.sprite or prop.texture
            if px and py and pz and img then
                local sx, sy2, z2 = camera:project3D(px, py, pz)
                if sx and z2 > 0 then
                    local w, h = img:getWidth(), img:getHeight()
                    local scale = lib3d.getProjectionScale(z2, camera.hw, camera.zoom, 0.0025 * 3.0)
                    if prop.scale then scale = scale * prop.scale end
                    local left, top = sx - w/2 * scale, sy2 - h * scale
                    local right, bottom = left + w * scale, top + h * scale
                    if mx >= left and mx <= right and my >= top and my <= bottom then
                        return true
                    end
                end
            end
        end
    end
    return false
end

function revealUnderground(tile)
    if tile.textureName and string.find(tile.textureName, "grass") then
        local nextMatName = (math.random() > 0.12) and "dirt" or "dirt_clay"
        tile.texture = materials[nextMatName]
        tile.textureName = nextMatName
        return
    end

    if not tile or not tile.subsurface or #tile.subsurface == 0 then
        tile.texture = materials.stone
        tile.textureName = "stone"
        return
    end

    local nextMatName = table.remove(tile.subsurface, 1)
    if nextMatName and materials[nextMatName] then
        tile.texture = materials[nextMatName]
        tile.textureName = nextMatName
    else
        tile.texture = materials.stone
        tile.textureName = "stone"
    end
end

local function getTileSurfaceHeight(tile)
    return (tile[1][2] + tile[2][2] + tile[3][2] + tile[4][2]) * 0.25
end
function breakTileAt(tileX, tileZ, hitY)
    local col = Map.tileGrid[tileX]
    if not col then return end
    local tile = col[tileZ]
    if not tile then return end

    local surfaceY = getTileSurfaceHeight(tile)
    if hitY and hitY < surfaceY - 0.25 then
        local blockY = floor(hitY)
        if blockY >= 0 then
            tile.dugBlocks = tile.dugBlocks or {}
            tile.dugBlocks[blockY] = true
            worldMapDirty = true
            tile.showSide = true
            updateTileMeshes(true)
            MultiplayerAPI.sendTileBreak(tileX, tileZ, tile.isAir, tile.textureName, tile.height, blockY)
            return
        end
    end

    tile.height = tile.height - 1
    for i = 1, 4 do
        tile[i][2] = tile[i][2] - 1
    end
    for blockY in pairs(tile.dugBlocks or {}) do
        if blockY >= tile.height then tile.dugBlocks[blockY] = nil end
    end
    if tile.dugBlocks and next(tile.dugBlocks) == nil then tile.dugBlocks = nil end
    if tile.height <= 0 then
        tile.isAir = true
        tile.texture = nil
        tile.textureName = nil
        for i = 1, 4 do tile[i][2] = 0 end
        tile.subsurface = nil
    else
        revealUnderground(tile)
    end
    worldMapDirty = true
    tile.showSide = true
    updateTileMeshes(true)
    MultiplayerAPI.sendTileBreak(tileX, tileZ, tile.isAir, tile.textureName, tile.height)
end

function isMouseOnItem(mx, my, item, image, scale, sx, sy2)
    local w, h = image:getWidth(), image:getHeight()
    local halfW, scaledH = (w * scale) * 0.5, h * scale
    local left = sx - halfW
    local top = sy2 - scaledH
    local right = sx + halfW
    local bottom = sy2

    return mx >= left and mx <= right and my >= top and my <= bottom
end

local function getGrassForBiome(tile)
    if not tile or not tile.biome then return materials.grassNormal end
    return materials[biomeToTexture[tile.biome]] or materials.grassNormal
end

local function isSoilNearWater(tile)
    if not tile then return false end
    local cx = floor(tonumber(tile.x) or tile[1][1])
    local cz = floor(tonumber(tile.z) or tile[1][3])
    for dz = -WET_SOIL_RADIUS, WET_SOIL_RADIUS do
        local column = Map.tileGrid[cx]
        if column then
            for dx = -WET_SOIL_RADIUS, WET_SOIL_RADIUS do
                if math.abs(dx) + math.abs(dz) <= WET_SOIL_RADIUS then
                    local neighbor = Map.tileGrid[cx + dx] and Map.tileGrid[cx + dx][cz + dz]
                    if neighbor and waterNames[neighbor.textureName] then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function tillTile(tile)
    if not tile or tile.isAir then return end
    local matName = tile.textureName
    if not matName then return end

    if matName == "grassNormal" or matName == "grassHot" or matName == "grassCold" or matName == "grassRainforest" or matName == "grassSteppe" or matName == "dirt" or matName == "dirtWet" then
        local wet = matName == "dirtWet" or wetSoilTimers[tile] ~= nil or isSoilNearWater(tile)
        local nextName = wet and "farmlandWet" or "farmland"
        tile.texture = materials[nextName]
        tile.textureName = nextName
        if wet then wetSoilTimers[tile] = WET_SOIL_TIME end
        worldMapDirty = true
        updateTileMeshes(true)
    end
end

local function setSoilWet(tile)
    if not tile or tile.isAir then return false end
    local matName = tile.textureName
    local nextName
    if matName == "dirt" then
        nextName = "dirtWet"
    elseif matName == "farmland" then
        nextName = "farmlandWet"
    end
    if not nextName then return false end
    tile.texture = materials[nextName]
    tile.textureName = nextName
    worldMapDirty = true
    return true
end

local function setSoilDry(tile)
    if not tile then return false end
    local matName = tile.textureName
    local nextName
    if matName == "dirtWet" then
        nextName = "dirt"
    elseif matName == "farmlandWet" then
        nextName = "farmland"
    end
    if not nextName then return false end
    tile.texture = materials[nextName]
    tile.textureName = nextName
    worldMapDirty = true
    return true
end

local function scheduleDirt(tile)
    if tile and tile.texture == materials.dirt and tile.biome and not dirtTimers[tile] then
        dirtTimers[tile] = random() * DIRT_TO_GRASS_TIME
    end
end

local SOIL_SCAN_PER_FRAME = 2000
local SOIL_TICK = 0.5
local soilCursor, soilElapsed = 0, 0
local soilWorld

local function updateSoil(dt)
    local meshDirty = false
    local tiles = Map.baseplateTiles
    if tiles ~= soilWorld then
        for tile in pairs(dirtTimers) do dirtTimers[tile] = nil end
        for tile in pairs(wetSoilTimers) do wetSoilTimers[tile] = nil end
        soilWorld, soilCursor = tiles, 0
        collectgarbage("collect")
    end
    local total = #tiles

    for _ = 1, min(SOIL_SCAN_PER_FRAME, total) do
        soilCursor = soilCursor % total + 1
        local tile = tiles[soilCursor]
        local matName = tile.textureName
        if soilNames[matName] then
            if matName == "dirt" and (tile.height == tile.curHeight or (tile.subsurface and tile.subsurface[1] == "dirt")) then
                scheduleDirt(tile)
            end
            if isSoilNearWater(tile) then
                wetSoilTimers[tile] = WET_SOIL_TIME
                if setSoilWet(tile) then meshDirty = true end
            elseif wetSoilNames[matName] and not wetSoilTimers[tile] then
                wetSoilTimers[tile] = WET_SOIL_TIME
            end
        end
    end

    soilElapsed = soilElapsed + dt
    if soilElapsed >= SOIL_TICK then
        for tile, t in pairs(dirtTimers) do
            t = t - soilElapsed
            if t <= 0 then
                tile.texture = getGrassForBiome(tile)
                tile.textureName = biomeToTexture[tile.biome] or "grassNormal"
                dirtTimers[tile] = nil
                meshDirty = true
                worldMapDirty = true
            else
                dirtTimers[tile] = t
            end
        end

        for tile, t in pairs(wetSoilTimers) do
            if not soilNames[tile.textureName] then
                wetSoilTimers[tile] = nil
            elseif isSoilNearWater(tile) then
                wetSoilTimers[tile] = WET_SOIL_TIME
            elseif wetSoilNames[tile.textureName] then
                t = t - soilElapsed
                if t <= 0 then
                    wetSoilTimers[tile] = nil
                    if setSoilDry(tile) then meshDirty = true end
                else
                    wetSoilTimers[tile] = t
                end
            end
        end
        soilElapsed = 0
    end

    if meshDirty then updateTileMeshes(true) end
end

local function damageSelectedItem(amount)
    local slot = Inventory:getSelected()
    if not slot then return end

    local def = itemTypes[slot.type]
    if not def or not def.durability then return end
    if slot.durability == nil then
        slot.durability = def.durability
    end

    slot.durability = slot.durability - (amount or 1)
    if slot.durability <= 0 then
        slot.count = slot.count - 1
        slot.durability = nil

        if slot.count <= 0 then
            Inventory.items[Inventory.selectedSlot] = nil
        end
    end
end

local function activateStation(station)
    local started, ignited = station:process(Inventory, itemTypes)
    if not started then return false end
    if not ignited then return true end

    damageSelectedItem(1)
    local target = station.target
    Particles.spawnFire(particlesImgs.fire, target.x, target.y + 0.25, target.z, 1.8, 0.35)
    for i = 1, 10 do
        Particles.spawnSmoke(particlesImgs.smoke, target.x, target.y + 0.5, target.z)
    end
    return true
end

local function hasCorrectTool(selected, matName)
    if not selected then return false end

    local itemDef = itemTypes[selected.type]
    if not itemDef or not itemDef.toolType then return false end

    local required = Placements.bestTools[matName]
    return required and itemDef.toolType == required
end

local PROP_ACTIVE_DIST_SQ = 36 * 36

function iAmMad(dt)
    for _, placement in ipairs(Placements.placed) do
        if placement.type == "fire_pit" then
            Firepit:updatePlacement(placement, dt, Inventory, itemTypes)
        elseif placement.type == "pit_kiln" then
            Pitkiln:updatePlacement(placement, dt, Inventory, itemTypes)
        end
    end

    autosaveTimer = autosaveTimer + dt
    if autosaveTimer >= autosaveInterval and currentWorldName then
        saveWorldState(currentWorldName, worldMapDirty)
        autosaveTimer = 0
    end
    Inventory:update(dt)
    Crafting:update(dt)
    Pottery:update(dt)
    Props.updateProps(dt)
    Props.updateCactusContact(countryball, dt)

    local cue = Collision.updateEntity
    local placementBlocks = Placements.getCollisionBlocks()
    cue(countryball, dt, Map.tileGrid, placementBlocks)
    for _, t in ipairs(itemsOnGround) do
        cue(t, dt, Map.tileGrid, placementBlocks)
    end
    -- props further away than you can see don't need physics
    local px, pz = countryball.x, countryball.z
    for _, p in ipairs(Props.props) do
        local dx, dz = p.x - px, p.z - pz
        if dx * dx + dz * dz <= PROP_ACTIVE_DIST_SQ then
            cue(p, dt, Map.tileGrid, placementBlocks)
        end
    end
    for _, e in ipairs(mobs.entities) do
        cue(e, dt, Map.tileGrid, placementBlocks)
    end
end

local function performMobileAction(action)
    if action == "craft" then
        love.keypressed("e")
        return
    end
    local x, y = MobileUI.getAim()
    love.mousepressed(x, y, action == "destroy" and 1 or 2)
end

local PANEL_STATES = {options=true, skins=true, mods=true, credits=true, help=true, multiplayer=true}
local WORLD_BUTTONS = {{"Play", "return"}, {"Create", "c"}, {"Delete", "d"}, {"Back", "escape"}}
local deleteArmed = false

local function inRect(px, py, x, y, w, h)
    return px >= x and px <= x + w and py >= y and py <= y + h
end

local function panelOpen()
    return Crafting.open or Knapping.open or Pottery.open or Firepit.open or Pitkiln.open
end

local function handleTap(mx, my)
    if gamestate == "menu" then
        local startY = (base_height - (m.ceil(#menuItems / 2) * 70 - 30)) / 2
        for i = 1, #menuItems do
            local x = menuX + ((i - 1) % 2) * 190
            local y = startY + floor((i - 1) / 2) * 70
            if inRect(mx, my, x, y, 170, 40) then
                selectedIndex = i
                love.keypressed("return")
                return true
            end
        end
    elseif gamestate == "worldselect" then
        if my >= base_height - 50 then
            local button = WORLD_BUTTONS[min(4, floor(mx / (base_width / 4)) + 1)]
            if button[2] == "d" and not deleteArmed then
                deleteArmed = true
            else
                deleteArmed = false
                love.keypressed(button[2])
            end
            return true
        end
        local i = floor((my - 80) / 35) + 1
        if mx <= 370 and worldList[i] then
            selectedWorldIndex, deleteArmed = i, false
            return true
        end
    elseif gamestate == "game" and not Console.active then
        if not pauseOpen then
            if inRect(mx, my, base_width / 2 - 30, 0, 60, 44) then
                love.keypressed("escape")
                return true
            end
        else
            local spacing = menuSpacing * 0.9
            local i = floor((my - base_height * 0.35 + 4) / spacing) + 1
            if pauseItems[i] and abs(mx - base_width / 2) <= 150 then
                pauseSelected = i
                love.keypressed("return")
            end
            return true
        end
    elseif gamestate == "gameover" then
        local spacing = menuSpacing * 0.9
        local i = floor((my - base_height * 0.45 + 4) / spacing) + 1
        if gameOverItems[i] and abs(mx - base_width / 2) <= 150 then
            gameOverSelected = i
            love.keypressed("return")
        end
        return true
    elseif PANEL_STATES[gamestate] and inRect(mx, my, base_width - 90, 5, 80, 34) then
        love.keypressed("escape")
        return true
    end
    return false
end

local function drawTouchButton(text, x, y, w, h)
    lg.setColor(0, 0, 0, 0.75)
    lg.rectangle("fill", x, y, w, h)
    lg.setColor(1, 1, 1, 1)
    lg.printf(text, x, y + (h - lg.getFont():getHeight()) / 2, w, "center")
end

local function drawTouchUI()
    if gamestate == "worldselect" then
        local w = base_width / 4
        for i, button in ipairs(WORLD_BUTTONS) do
            local text = (button[2] == "d" and deleteArmed) and "Sure?" or button[1]
            drawTouchButton(text, (i - 1) * w + 2, base_height - 48, w - 4, 46)
        end
    elseif gamestate == "game" and not pauseOpen and not Console.active then
        drawTouchButton(panelOpen() and "X" or "II", base_width / 2 - 22, 5, 44, 34)
    elseif PANEL_STATES[gamestate] then
        drawTouchButton("Back", base_width - 90, 5, 80, 34)
    end
end

function love.mousepressed(mx, my, button, istouch)
    if MobileUI.isMobile and button == 1 and handleTap(mx, my) then return end
    if istouch and mobileControlsActive() then
        Inventory:mousepressed(mx, my, button, itemTypes)
        return
    end

    Pitkiln.lastMousePress = nil
    Firepit.lastMousePress = nil
    if ModAPI.runHooks("onMousePressed", mx, my, button) then return end
    if gamestate == "options" then
        OptMenu:mousepressed(mx, my, button, camera, chunkCfg, visible_idk)
    end
    if pauseOpen or gamestate ~= "game" then return end

    if Crafting.open then
        Crafting:mousepressed(mx, my, button, Inventory, itemTypes, ItemsModule, countryball)
        Inventory:mousepressed(mx, my, button, itemTypes)
        return
    end

    if Knapping.open then
        Knapping:mousepressed(mx, my, button, Inventory, itemTypes, ItemsModule, countryball)
        return
    end

    if Pottery.open then
        Pottery:mousepressed(mx, my, button, Inventory, itemTypes, ItemsModule, countryball)
        return
    end

    local openStation = Pitkiln.open and Pitkiln or (Firepit.open and Firepit)
    if openStation then
        if openStation:mousepressed(mx, my, button, Inventory, itemTypes) then return end
        if Inventory:mousepressed(mx, my, button, itemTypes) then return end

        local selected = Inventory:getSelected()
        if (button == 2 or MobileUI.isMobile) and selected and selected.type == "firestarter" then
            activateStation(openStation)
        end
        return
    end

    Inventory:mousepressed(mx, my, button, itemTypes)
    local slot = Inventory:getSelected()
    local overInteractive = nil

    if button == 2 then
        local tile = getTileUnderCursor(mx, my)
        local station = tile and (
            tile.type == "pit_kiln" and Pitkiln
            or tile.type == "fire_pit" and Firepit
        )
        if station then
            if slot and slot.type == "firestarter" then
                station:setTarget(tile)
                activateStation(station)
                return
            end
            station:openFor(tile)
            return
        end
    end

    if button == 1 and slot and slot.count >= 2 and not Crafting.open and not Pottery.open and not Knapping.open then
        if slot.type == "stone" then
            overInteractive = isCursorOverInteractive(mx, my)
            if not overInteractive then
                slot.count = slot.count - 1
                Knapping:toggle()
                if slot.count <= 0 then Inventory.items[Inventory.selectedSlot] = nil end
                return
            end
        elseif slot.type == "clay" then
            if overInteractive == nil then overInteractive = isCursorOverInteractive(mx, my) end
            if not overInteractive then
                slot.count = slot.count - 1
                Pottery:toggle()
                if slot.count <= 0 then Inventory.items[Inventory.selectedSlot] = nil end
                return
            end
        end
    end

    if Props and Props.handleMousePressed and Props.handleMousePressed(mx, my) then
        return
    end

    if button == 2 and slot then
        local itemDef = itemTypes[slot.type]
        if itemDef and itemDef.toolType == "hoe" then
            local tile = getTileUnderCursor(mx, my)
            tillTile(tile)
            damageSelectedItem(1)
            return
        elseif slot.type == "firestarter" then
            local tile, cx, cy, cz = getTileUnderCursor(mx, my)
            if tile then
                for i = 1, 10 do
                    Particles.spawnSmoke(particlesImgs.smoke, cx, cy + 0.5, cz)
                end
                damageSelectedItem(1)
            end
            return
        end

        local tile, cx, cy, cz = getTileUnderCursor(mx, my)
        ModAPI.runHooks("onItemUse", slot, tile, cx, cy, cz, button)


        if slot.type == "apple_seed" and tile and Props.plantAppleSeed(tile, cx, cz) then
            MultiplayerAPI.sendPropPlant(cx, cz, "apple")
            slot.count = slot.count - 1
            if slot.count <= 0 then Inventory.items[Inventory.selectedSlot] = nil end
            return
        end

        if slot.type == "wild_potato" and tile and Props.plantWildPotato(tile, cx, cz) then
            MultiplayerAPI.sendPropPlant(cx, cz, "wild_potato")
            slot.count = slot.count - 1
            if slot.count <= 0 then Inventory.items[Inventory.selectedSlot] = nil end
            return
        end

        local itemDef = itemTypes[slot.type]
        if itemDef and itemDef.eatable then
            ModAPI.runHooks("onEntityEat", countryball, itemDef)
            if countryball.hunger < countryball.maxHunger then
                countryball.hunger = min(countryball.hunger + 1, countryball.maxHunger)
                slot.count = slot.count - 1
                if slot.count <= 0 then Inventory.items[Inventory.selectedSlot] = nil end
            end
            return
        end
    end
    for i = #itemsOnGround, 1, -1 do
        local item = itemsOnGround[i]
        local sx, sy2, z2 = camera:project3D(item.x, item.y, item.z)
        if sx and z2 > 0 then
            local scale = (1 / z2) * 6
            local img = ItemsModule.getItemImage(item.type)
            if img and isMouseOnItem(mx, my, item, img, scale, sx, sy2) then
                if Inventory:hasFreeSlot() or Inventory:canAddEvenIfFull(item.type, itemTypes) then
                    Inventory:add(item.type, item.count, itemTypes, item.durability)
                    ItemsModule.removeItem(i)
                    return
                end
            end
        end
    end

    local tile, cx, cy, cz, kind = getTileUnderCursor(mx, my)
    if tile then
        local selected = Inventory:getSelected()
        if button == 1 then
            local matName = (kind == "block") and tile.type or tile.textureName
            local bestTool = Placements.bestTools[matName]
            local multiplier = selected and ItemsModule.getToolMultiplier(selected.type, bestTool) or 0.5

            if kind == "block" then
                local matName = tile.type
                if not matName or Placements.isUnbreakable(matName) then return end

                local br = Placements.currentBreaking
                if br.tile ~= tile or br.blockY ~= nil then
                    br.tile = tile
                    br.blockY = nil
                    br.progress = 0
                    br.max = Placements.getDurability(matName)
                else
                    br.progress = br.progress + multiplier
                    Particles.spawnBurst(tile.texture or materials[matName], tile.x, tile.y + 0.2, tile.z, 3, breakHitParticleOpts)
                    if br.progress >= br.max then
                        ModAPI.runHooks("onBlockBreak", tile, matName)
                        if not Placements.requiresTool[matName] or hasCorrectTool(selected, matName) then
                            if ItemsModule.isKnownItem(matName) then
                                ItemsModule.dropItem(tile.x, tile.y + 1, tile.z, matName, 1, nil, 0)
                            end
                        end

                        Particles.spawnBurst(tile.texture or materials[matName], tile.x, tile.y + 0.2, tile.z, 10, breakParticleOpts)

                        for idx = #Placements.placed, 1, -1 do
                            if Placements.placed[idx] == tile then
                                table.remove(Placements.placed, idx)
                                break
                            end
                        end
                        MultiplayerAPI.sendPlacementBreak(tile.x, tile.y, tile.z)
                        br.tile = nil
                        br.progress = 0
                        damageSelectedItem(1)
                    end
                end
            else
                local matName = tile.textureName
                if not matName or Placements.isUnbreakable(matName) then return end

                local br = Placements.currentBreaking
                local targetBlockY = cy and floor(cy) or nil
                if br.tile ~= tile or br.blockY ~= targetBlockY then
                    br.tile = tile
                    br.blockY = targetBlockY
                    br.progress = 0
                    br.max = Placements.getDurability(matName)
                else
                    br.progress = br.progress + multiplier
                    Particles.spawnBurst(materials[matName], cx, cy + 0.2, cz, 3, breakHitParticleOpts)
                    if br.progress >= br.max then
                        if not Placements.requiresTool[matName] or hasCorrectTool(selected, matName) then
                            if matName == "dirt_clay" then
                                if ItemsModule.isKnownItem("dirt") then ItemsModule.dropItem(cx + 0.5, cy + 1, cz, "dirt", 1, nil, 0) end
                                if ItemsModule.isKnownItem("clay") then ItemsModule.dropItem(cx, cy + 1, cz, "clay", 1, nil, 0) end
                            elseif matName == "dirtWet" then
                                if ItemsModule.isKnownItem("dirt") then ItemsModule.dropItem(cx, cy + 1, cz, "dirt", 1, nil, 0) end
                            elseif ItemsModule.isKnownItem(matName) then
                                ItemsModule.dropItem(cx, cy + 1, cz, matName, 1, nil, 0)
                            end
                        end
                        ModAPI.runHooks("onTileBreak", tile, matName, cx, cy, cz)

                        Particles.spawnBurst(materials[matName], cx, cy - 0.5, cz, 8, breakParticleOpts)

                        breakTileAt(floor(tile[1][1]), floor(tile[1][3]), cy)
                        br.tile = nil
                        br.progress = 0
                        damageSelectedItem(1)
                    end
                end
            end
        elseif button == 2 and selected then
            if itemTypes[selected.type] and itemTypes[selected.type].toolType == "axe" and kind == "block" and tile.type == "oak" then
                tile.type = "wood_planks"
                tile.texture = materials.wood_planks or materials.stone
                tile.textureName = "wood_planks"
                damageSelectedItem(1)
                return
            end
            
            if Placements.isPlaceable(selected.type) then
                local newX, newY, newZ, mode, yaw = Placements.resolvePlacement(cx, cy, cz)

                Placements.place(newX, newY, newZ, selected.type, mode, yaw)
                MultiplayerAPI.sendPlacementPlace(newX, newY, newZ, selected.type)
                slot.count = slot.count - 1
                if slot.count <= 0 then Inventory.items[Inventory.selectedSlot] = nil end
            end
        end
    end
end

function love.mousereleased(mx, my, button)
    if gamestate == "options" then
        OptMenu:mousereleased(mx, my, button)
    end
    if gamestate == "game" then
        local openStation = Pitkiln.open and Pitkiln or (Firepit.open and Firepit)
        Inventory:mousereleased(mx, my, button, ItemsModule, countryball, Crafting.open and Crafting or nil, openStation)
    end
end

local expEase = tweens.expEase

local title = {
    x = base_width + 400,
    y = 30,
    rot = 0,
    scale = 1.2,
    float = 0,
    targetX = base_width - titleImage:getWidth() - 30,
    intro = 0
}

local menuAnim = {}
for i = 1, #menuItems do
    menuAnim[i] = {offset = 0, pulse = 0}
end

local pauseVolume = 0
local fadeSpeed = 2

function love.update(dt)
    local mx, my = love.mouse.getPosition()
    MobileUI.update(dt, mobileControlsActive(), performMobileAction)
    --Audio.update(dt)
    Transition.update(dt)
    Cursor.update(dt)
    tweens.update(dt)
    if ModAPI.applyChanges() then
        print("Mods changed, regenerating world...")
        initializeMaterials()
        resetWorldFromMods()
    end
    updateTileMeshes(gamestate == "worldselect")
    ModAPI.runHooks("update", dt, Map.baseplateTiles, Map.tileGrid)
    Console:installGlobalHooks()
    if visible_idk.cursor then love.mouse.setVisible(false) else love.mouse.setVisible(true) end
    SkinsMenu:update(dt)
    MultiplayerMenu:update(dt)
    if MultiplayerMenu.shouldStartGame == "host" then
        MultiplayerAPI.startHostGame()
    elseif MultiplayerMenu.shouldStartGame == "client" then
        MultiplayerAPI.startClientGame()
    end
    MultiplayerAPI.update(dt)
    if gamestate == "credits" then
        CreditsMenu.update(dt)
        Audio.switchSong("credits")
    elseif gamestate == "options" then
        OptMenu:update(dt, camera, chunkCfg, visible_idk)
        Audio.switchSong("menu")
    end
    if gamestate == "menu" or gamestate == "options" or gamestate == "skins" or gamestate == "mods" or gamestate == "multiplayer" then
        Audio.switchSong("menu")
        local dx = (mx / base_width - 0.5) * 6
        local dz = (my / base_height - 0.5) * 6
        menuTargetCamX = bw / 2 + dx + sin(love.timer.getTime() * 0.4) * 0.2
        menuTargetCamZ = bh / 2 + dz + cos(love.timer.getTime() * 0.4) * 0.2
        menuCamX = expEase(menuCamX, menuTargetCamX, 4, dt)
        menuCamZ = expEase(menuCamZ, menuTargetCamZ, 4, dt)

        camera.x, camera.z = menuCamX, menuCamZ
        local targetY = getTileAt(camera.x, camera.z).height + 2.5
        camera.y = expEase(camera.y, targetY, 4, dt)
        title.intro = min(title.intro + dt * 0.9, 1)
        local overshoot = m.sin(title.intro * m.pi) * 40

        title.x = expEase(title.x,title.targetX - overshoot,6,dt)

        title.scale = expEase(title.scale, 1, 5, dt)
        title.rot = sin(love.timer.getTime() * 0.6) * 0.02
        title.float = sin(love.timer.getTime() * 1.5) * 6
        for i = 1, #menuItems do
            local anim = menuAnim[i]
            local target = (i == selectedIndex) and 16 or 0
            anim.offset = expEase(anim.offset, target, 10, dt)
            anim.pulse = anim.pulse + dt * ((i == selectedIndex) and 6 or 2)
        end

        return
    end
    local pauseSource = Audio.getMusic("pause")
    local mainSource = Audio.getMusic("main")
    if pauseSource then
        if pauseOpen then
            if mainSource and mainSource:isPlaying() then
                mainSource:stop()
            end

            if not pauseSource:isPlaying() then
                pauseSource:setVolume(0)
                pauseSource:play()
            end

            pauseVolume = min(pauseVolume + fadeSpeed * dt, 1)
            pauseSource:setVolume(pauseVolume)
        else
            pauseVolume = 0

            if pauseSource:isPlaying() then
                pauseSource:stop()
            end
        end
    end
    if gamestate == "game" then
        Audio.switchSong("main")
        local target = pauseOpen and 1 or 0
        pauseProgress = pauseProgress + (target - pauseProgress) * (1 - m.exp(-pauseSmooth * dt))
        if pauseProgress < 1e-4 then pauseProgress = 0 end
        if 1 - pauseProgress < 1e-4 then pauseProgress = 1 end
        if not pauseOpen then
            nightCycle.update(dt)
            verts.setTime(nightCycle.time)
            Particles.updateSmoke(dt)
            Particles.updateFire(dt)
            Achievement:update(dt)
            updateSoil(dt)
            local dtSpeed = camera.speed * dt
            local lki = mobileKeyboard.isDown
            if camera.free then
                local forward = camera:getForward()
                local right = camera:getRight()
                if lki("w") then
                    camera.x = camera.x + forward.x * dtSpeed
                    camera.y = camera.y + forward.y * dtSpeed
                    camera.z = camera.z + forward.z * dtSpeed
                end
                if lki("s") then
                    camera.x = camera.x - forward.x * dtSpeed
                    camera.y = camera.y - forward.y * dtSpeed
                    camera.z = camera.z - forward.z * dtSpeed
                end
                if lki("a") then
                    camera.x = camera.x - right.x * dtSpeed
                    camera.z = camera.z - right.z * dtSpeed
                end
                if lki("d") then
                    camera.x = camera.x + right.x * dtSpeed
                    camera.z = camera.z + right.z * dtSpeed
                end
                local dx, dy = mx - lastMouseX, my - lastMouseY
                camera.yaw = camera.yaw - dx * camera.sensitivity
                camera.pitch = camera.pitch - dy * camera.sensitivity
                local sp = 1.2 * dt
                if lki("up") then camera.pitch = camera.pitch - sp end
                if lki("down") then camera.pitch = camera.pitch + sp end
                camera.pitch = clamp(camera.pitch, -1.2, 1.2)
                lastMouseX, lastMouseY = mx, my
            else
                local sy, sp = 1.5 * dt, 1.2 * dt
                if lki("a") then camera.yaw = camera.yaw + sy end
                if lki("d") then camera.yaw = camera.yaw - sy end
                if lki("w") then camera.pitch = camera.pitch - sp end
                if lki("s") then camera.pitch = camera.pitch + sp end
                camera.pitch = clamp(camera.pitch, -1.2, 1.2)
                countryball.update(dt, mobileKeyboard, Map.heights, materials, getTileAt, Placements, camera, healthBar)
                local zoom = camera.zoom
                local d, h = 12 / zoom, 15 / zoom
                local yaw, pitch = camera.yaw, camera.pitch
                local cx = countryball.x - sin(yaw) * d
                local cz = countryball.z - cos(yaw) * d
                local cy = countryball.y - sin(pitch) * h
                local s = clamp(camera.smoothness * dt, 0, 1)
                camera.x = camera.x + (cx - camera.x) * s
                camera.y = camera.y + (cy - camera.y) * s
                camera.z = camera.z + (cz - camera.z) * s
            end
            if countryball.y <= -10 then healthBar:setHealth(0) end
            if mainSource and not mainSource:isPlaying() then mainSource:play() end
            healthBar:update(dt)
            hungerBar:update(dt)
            if healthBar.health <= 0 and not playerIsDead then
                triggerGameOver()
            end
            Knapping:update(dt)
            mobs.update(dt, getTileAt)
            iAmMad(dt)
            countryball.networkSync(MultiplayerMenu, dt)
            countryball.updateRemotePlayers(dt)
        end
    else
        if mainSource and mainSource:isPlaying() then mainSource:stop() end
    end
end

function getTileUnderCursor(mx, my, maxDistance)
    maxDistance = maxDistance or 100
    local rdx, rdy, rdz = camera:getRay(mx, my, camera.hw * 2, camera.hh * 2)

    local px, py, pz = camera.x, camera.y, camera.z
    local Placements = Placements.placed

    local step = 0.05
    local prevTile, prevDiff = nil, nil

    local t = 0
    while t <= maxDistance do
        local wx, wy, wz = px + rdx*t, py + rdy*t, pz + rdz*t

        for i = 1, #Placements do
            local block = Placements[i]
            if abs(wx - block.x) <= 0.5 and abs(wy - block.y) <= 0.5 and abs(wz - block.z) <= 0.5 then
                return block, block.x, block.y, block.z, "block"
            end
        end

        local tile = getTileAt(wx, wz)
        if tile and not tile.isAir then
            local t1, t2, t3, t4 = tile[1], tile[2], tile[3], tile[4]
            local gridX, gridZ = floor(t1[1]), floor(t1[3])
            local fx, fz = wx - gridX, wz - gridZ
            local surfY = lib3d.bilinearInterpolate(t1[2], t2[2], t4[2], t3[2], fx, fz)
            local diff = wy - surfY

            local minY = min(0, t1[2], t2[2], t3[2], t4[2])
            local maxY = max(tile.height or 0, t1[2], t2[2], t3[2], t4[2])
            local hitAABB = false
            local hitT = nil
            if maxY > minY then
                local intersects, tmin = lib3d.rayAABBIntersect(px, py, pz, rdx, rdy, rdz,
                    gridX, minY, gridZ,
                    gridX + 1, maxY, gridZ + 1,
                    maxDistance)
                if intersects and tmin >= 0 and tmin <= maxDistance then
                    hitAABB = true
                    hitT = tmin
                end
            end

            if hitAABB then
                local hx, hy, hz = px + rdx * hitT, py + rdy * hitT, pz + rdz * hitT
                return tile, hx, hy, hz, "terrain"
            end

            if tile == prevTile and prevDiff and ((prevDiff >= 0 and diff <= 0) or (prevDiff <= 0 and diff >= 0)) then
                local denom = prevDiff - diff
                local frac = (denom ~= 0) and (prevDiff / denom) or 0
                local hitT2 = t - step + step * frac
                local hx, hy, hz = px + rdx * hitT2, py + rdy * hitT2, pz + rdz * hitT2
                return tile, hx, hy, hz, "terrain"
            end

            prevTile, prevDiff = tile, diff
        else
            prevTile, prevDiff = nil, nil
        end

        t = t + step
    end
end

skyBox.load()
nightCycle.load()

local renderQueue, renderEntries, renderCount = {}, {}, 0
local waterRun = {}
local singleProp = {}

local function pushEntry(depth, kind, obj)
    renderCount = renderCount + 1
    local entry = renderEntries[renderCount]
    if not entry then
        entry = {}
        renderEntries[renderCount] = entry
    end
    entry.dist, entry.kind, entry.obj = depth, kind, obj
    renderQueue[renderCount] = entry
end

local function addToQueue(obj, kind)
    if not obj then return end
    local sx, _, depth = camera:project3D(obj.x or 0, obj.y or 0, obj.z or 0)
    if sx and depth and depth > 0 then pushEntry(depth, kind, obj) end
end

local function sortByDepth(a, b)
    return a.dist > b.dist
end

function drawTiles(shaderOverride, tint)
    activeWorldShader = shaderOverride
    worldMeshDrawCount = 0
    activeWorldTint[1] = getTintChannel(tint, 1, "r")
    activeWorldTint[2] = getTintChannel(tint, 2, "g")
    activeWorldTint[3] = getTintChannel(tint, 3, "b")
    activeWorldTint[4] = getTintChannel(tint, 4, "a")
    camera:updateProjectionConstants()
    if not shaderOverride then verts.sendCameraUniforms(verts.terrainShader, camera) end
    lg.clear(false, true, false)
    lg.setDepthMode("lequal", true)
    if visible_idk.skyBox then
        lg.setDepthMode("always", false)
        local lightFactor = (nightCycle.getLight and nightCycle.getLight() or 1.0)
        lg.setColor(lightFactor, lightFactor, lightFactor, 1)
        skyBox.draw()
        lg.setColor(1, 1, 1, 1)
        lg.setDepthMode("lequal", true)
    end
    nightCycle.draw(lg.getWidth(), lg.getHeight(), camera)
    lg.setColor(activeWorldTint[1], activeWorldTint[2], activeWorldTint[3], activeWorldTint[4])
    for i = 1, preloadedTerrainBatchCount do
        verts.drawTerrainMesh(preloadedTerrainBatches[i].mesh, shaderOverride, camera)
    end

    renderCount = 0
    local placementEntries = Placements.generate(camera, renderDistanceSq)
    for i = 1, preloadedTileCount do
        local water = preloadedTiles[i]
        if water.isWater then
            local v = water.verts
            local wx = (v[0] + v[3] + v[6] + v[9]) * 0.25
            local wy = (v[1] + v[4] + v[7] + v[10]) * 0.25
            local wz = (v[2] + v[5] + v[8] + v[11]) * 0.25
            local _, _, depth = camera:project3D(wx, wy, wz)
            if depth then
                pushEntry(depth, "water", water)
            end
        end
    end
    for _, p in ipairs(Props.props) do
        local dx, dz = p.x - countryball.x, p.z - countryball.z
        if dx * dx + dz * dz <= 35 * 35 then addToQueue(p, "prop") end
    end
    for _, mob in ipairs(mobs.entities) do addToQueue(mob, "mob") end
    for _, item in ipairs(itemsOnGround) do addToQueue(item, "item") end
    addToQueue(countryball, "player")
    for _, rp in pairs(countryball.remotePlayers) do addToQueue(rp, "remotePlayer") end
    for i = 1, #placementEntries do addToQueue(placementEntries[i], "placement") end

    for i = #renderQueue, renderCount + 1, -1 do renderQueue[i] = nil end
    table.sort(renderQueue, sortByDepth)
    local waterCount = 0
    local function flushWater()
        if waterCount == 0 then return end
        lg.setColor(activeWorldTint[1], activeWorldTint[2], activeWorldTint[3], activeWorldTint[4])
        lg.setDepthMode("lequal", false)
        verts.drawWaterRun(waterRun, waterCount, materials.waterSmall, shaderOverride, camera)
        lg.setDepthMode("lequal", true)
        waterCount = 0
    end

    for _, entry in ipairs(renderQueue) do
        local e = entry.obj
        if entry.kind ~= "water" then flushWater() end
        if entry.kind == "tile" then
            lg.setColor(1, 1, 1, 1)
            lg.draw(e.mesh)
        elseif entry.kind == "terrainBatch" then
            verts.drawTerrainMesh(e.mesh, shaderOverride, camera)
        elseif entry.kind == "water" then
            waterCount = waterCount + 1
            waterRun[waterCount] = e
        elseif entry.kind == "placement" then
            lg.setColor(1, 1, 1, 1)
            for faceIndex = 1, #e.faces do
                drawPlacementFace(e, faceIndex)
            end
        elseif entry.kind == "prop" then
            singleProp[1] = e
            Props.drawProps(singleProp, drawWithStencil, drawWorldQuad)
        elseif entry.kind == "item" then
            local img = ItemsModule.getItemImage(e.type)
            drawWithStencil(e.x, e.y, e.z, img, false)
        elseif entry.kind == "player" then
            e.draw(drawWithStencil, Inventory, ItemsModule, camera)
        elseif entry.kind == "remotePlayer" then
            local skinImages = countryball.getSkinImages(e.skin)
            local img = e.currentFrame or (skinImages.idle and skinImages.idle[1])
            if img then drawWithStencil(e.x, e.y, e.z, img, e.flip) end
        elseif entry.kind == "mob" then
            mobs.draw(drawWithStencil, e)
        end
    end

    flushWater()
    for i = 1, renderCount do renderEntries[i].obj = nil end
    singleProp[1] = nil

    Particles.drawSmoke(drawWithStencil)
    Particles.drawFire(drawWithStencil)

    ModAPI.runHooks("draw")
    lg.setDepthMode("lequal", true)
    lg.setColor(1, 1, 1, 1)
    activeWorldShader = nil
    activeWorldTint[1], activeWorldTint[2], activeWorldTint[3], activeWorldTint[4] = 1, 1, 1, 1
end

local function drawPlacementGhost(cx, cy, cz)
    if pauseOpen or Crafting.open or Knapping.open or Pottery.open then return end

    local slot = Inventory:getSelected()
    if not slot or not Placements.isPlaceable(slot.type) then return end
    if not cx then return end

    local gx, gy, gz, mode, yaw, attached = Placements.resolvePlacement(cx, cy, cz)
    local corners = Placements.getPanelCorners(gx, gy, gz, mode, yaw)

    local pts = {}
    for i = 1, 4 do
        local c = corners[i]
        local sx, sy, sz = camera:project3D(c[1], c[2], c[3])
        if not sx or not sz or sz <= 0 then return end
        pts[#pts + 1] = sx
        pts[#pts + 1] = sy
    end

    if attached then
        lg.setColor(0.3, 1, 0.4, 0.35)
    else
        lg.setColor(1, 1, 1, 0.3)
    end
    lg.polygon("fill", pts)
    lg.setColor(1, 1, 1, 0.8)
    lg.polygon("line", pts)
    lg.setColor(1, 1, 1, 1)
end

function mainGame()
    lg.setDepthMode("lequal", true)
    drawTiles()
    lg.setDepthMode()
    local tile, cx, cy, cz = getTileUnderCursor(
        MobileUI.isMobile and select(1, MobileUI.getAim()) or love.mouse.getX(),
        MobileUI.isMobile and select(2, MobileUI.getAim()) or love.mouse.getY())
    if tile then
        local sx, sy, sz = camera:project3D(cx, cy + 0.05, cz)
        if sx then
            local scale = lib3d.getProjectionScale(sz, camera.hw, camera.zoom, 0.05)
            lg.setColor(1, 0, 0, 0.6)
            lg.circle("line", sx, sy, scale)
            lg.setColor(1, 1, 1, 1)
        end
        drawPlacementGhost(cx, cy, cz)
    end

    healthBar:draw()
    hungerBar:draw()
    Crafting:draw(Inventory, itemTypes, items)
    Knapping:draw(Inventory, itemTypes)
    Pottery:draw(Inventory, itemTypes)
    Firepit:draw(Inventory, itemTypes)
    Pitkiln:draw(Inventory, itemTypes)
    if not Knapping.open and not Pottery.open then
        Inventory:draw(itemTypes)
    end
    Achievement:draw()
    if pauseProgress > 0 then
        local alpha = pauseProgress * 0.9
        lg.setColor(0, 0, 0, 0.5 * alpha)
        lg.rectangle("fill", 0, 0, base_width, base_height)
        lg.draw(pauseImage, base_width - 200, (base_height - pauseImage:getHeight()) / 2)
        local centerX = base_width / 2
        local startY = base_height * 0.35
        local spacing = menuSpacing * 0.9
        for i, text in ipairs(pauseItems) do
            local slideOffset = (1 - pauseProgress) * 80
            local y = startY + (i - 1) * spacing + slideOffset
            local isSelected = (i == pauseSelected)
            local borderColor = {0, 0, 0, alpha}
            local textColor = isSelected and {1, 1, 0, alpha} or {1, 1, 1, alpha}
            utils.drawTextWithBorder(text, centerX / font:getWidth(text), y, base_width, "center", borderColor, textColor)
        end
        lg.setColor(1,1,1,1)
    end
end

local gradientUhh
local function updateScreen(w, h)
    base_width, base_height = w, h
    menuSpacing = base_height / 8
    title.targetX = base_width - titleImage:getWidth() - 30
    OptMenu.resize(w, h)
    SkinsMenu.resize(w, h)
    ModsMenu.resize(w, h)
    CreditsMenu.resize(w, h)
    HelpMenu.resize(w, h)

    local gradientWidth = base_width * 0.5
    gradientUhh = love.graphics.newMesh({
        {0, 0, 0, 0, 0, 0, 0, 1},
        {gradientWidth, 0, 1, 0, 0, 0, 0, 0},
        {gradientWidth, base_height, 1, 1, 0, 0, 0, 0},
        {0, base_height, 0, 1, 0, 0, 0, 1},
    }, "fan")
end

updateScreen(base_width, base_height)

function menuScreen()
    lg.setDepthMode("lequal", true)
    drawTiles()
    lg.setDepthMode()

    lg.setColor(1, 1, 1, 1)
    lg.draw(gradientUhh, 0, 0)

    local maxPerRow = 2
    local buttonWidth = 170
    local buttonHeight = 40
    local spacingX = 20
    local spacingY = 30

    local startX = menuX
    local totalItems = #menuItems
    local totalRows = m.ceil(totalItems / maxPerRow)
    local totalHeight = totalRows * buttonHeight + (totalRows - 1) * spacingY
    local startY = (base_height - totalHeight) / 2

    for i, text in ipairs(menuItems) do
        local col = (i-1) % maxPerRow
        local row = floor((i-1) / maxPerRow)

        local x = startX + col * (buttonWidth + spacingX)
        local y = startY + row * (buttonHeight + spacingY)

        local isSelected = (i == selectedIndex)
        local textColor = isSelected and {1, 1, 0} or {1, 1, 1}
        lg.setColor(0, 0, 0, 0.5)
        lg.rectangle("fill", x, y, buttonWidth, buttonHeight)
        lg.setColor(1, 1, 1)
        utils.drawTextWithBorder(text,x,y + buttonHeight/2 - font:getHeight()/2,buttonWidth,"center",{0, 0, 0},textColor)
    end

    local text = "2026 REBOOT" --DELUXE VARIANT
    utils.drawTextWithBorder(text, base_width - font:getWidth(text) - 10, base_height - 30, base_width)

    lg.push()
    lg.translate(title.x + titleImage:getWidth()/2, title.y + title.float + titleImage:getHeight()/2)
    lg.rotate(title.rot)
    lg.scale(title.scale, title.scale)
    lg.draw(titleImage, -titleImage:getWidth()/2 + 20, -titleImage:getHeight()/2)
    lg.pop()
end

local function worldSelectScreen()
    drawTiles()
    lg.setDepthMode()
    lg.setColor(0, 0, 0, 0.5)
    lg.rectangle("fill", 0, 0, 370, base_height - 50)
    lg.setColor(1, 1, 1)
    utils.drawTextWithBorder("Select World", 50, 30)

    local startY = 80
    local spacing = 35
    if #worldList == 0 then
        utils.drawTextWithBorder("No worlds found.\nPress 'C' to create.", 50, startY)
    else
        for i, name in ipairs(worldList) do
            local isSelected = (i == selectedWorldIndex)
            local yPos = startY + (i - 1) * spacing
            local displayName = isSelected and ("> " .. name) or ("  " .. name)
            local textColor = isSelected and {1, 1, 0} or {0.8, 0.8, 0.8}
            
            utils.drawTextWithBorder(displayName, 45, yPos, base_width, "left", {0, 0, 0}, textColor)
        end
    end
    local previewX, previewY = 405, 65
    local previewWidth, previewHeight = base_width - previewX - 35, base_height - 150
    lg.setColor(0, 0, 0, 0.65)
    lg.rectangle("fill", previewX, previewY, previewWidth, previewHeight)
    lg.setColor(1, 1, 1, 0.9)
    utils.drawTextWithBorder("Map Preview", previewX + 20, previewY + 15)
    if worldList[selectedWorldIndex] then
        Preview:draw(worldList[selectedWorldIndex], previewX + 10, previewY + 55, previewWidth - 20, previewHeight - 65)
    end
    lg.setColor(1, 1, 1, 0.8)
    lg.rectangle("line", previewX + 10, previewY + 55, previewWidth - 20, previewHeight - 65)
    lg.setColor(0, 0, 0, 0.65)
    lg.rectangle("fill", 0, base_height - 50, base_width, 100)
    lg.setColor(1, 1, 1)
    lg.setColor(1, 1, 1, 0.65)
    local footerText = "[Enter] Play  |  [C] Create  |  [D] Delete  |  [Esc] Back"
    utils.drawTextWithBorder(footerText, 20, base_height - 35)
    lg.setColor(1, 1, 1, 1)
end

local function gameOverScreen()
    lg.setColor(0.2, 0.2, 0.2)
    lg.rectangle("fill", 0, 0, base_width, base_height)
    lg.setColor(1, 1, 1, 1)
    lg.setShader(monochromeShader)
    lg.setDepthMode("lequal", true)
    monochromeShader:send("useTerrainProjection", false)
    drawTiles(monochromeShader)
    lg.setDepthMode()
    lg.setShader()

    local dt = love.timer.getDelta() * 1.5
    gameOverAnim = expEase(gameOverAnim, 1, 1, dt)
    local alpha = 0.75 * gameOverAnim

    lg.setColor(0, 0, 0, alpha)
    lg.rectangle("fill", 0, 0, base_width, base_height)
    lg.setColor(1, 1, 1, 1)

    local slideOffset = (1 - gameOverAnim) * 40
    utils.drawTextWithBorder("YOU DIED", 0, base_height * 0.25 + slideOffset, base_width, "center", {0, 0, 0, gameOverAnim}, {0.9, 0.15, 0.15, gameOverAnim})
    if deathAge then
        utils.drawTextWithBorder("Reached: " .. deathAge.name, 0, base_height * 0.25 + 40 + slideOffset, base_width, "center", {0, 0, 0, gameOverAnim}, {1, 1, 1, gameOverAnim})
    end

    local startY = base_height * 0.45
    local spacing = menuSpacing * 0.9
    for i, text in ipairs(gameOverItems) do
        local y = startY + (i - 1) * spacing + slideOffset
        local isSelected = (i == gameOverSelected)
        local textColor = isSelected and {1, 1, 0, gameOverAnim} or {1, 1, 1, gameOverAnim}
        utils.drawTextWithBorder(text, 0, y, base_width, "center", {0, 0, 0, gameOverAnim}, textColor)
    end
end

function love.draw()
    local r, g, b = unpack(nightCycle.getSkyColor())
    lg.clear(r, g, b, 1, true, true)
    if gamestate == "game" then
        mainGame()
    elseif gamestate == "gameover" then
        gameOverScreen()
    elseif gamestate == "menu" then
        menuScreen()
    elseif gamestate == "worldselect" then
        worldSelectScreen()
    elseif gamestate == "options" then
        drawTiles()
        OptMenu:draw()
    elseif gamestate == "mods" then
        drawTiles()
        ModsMenu:draw()
    elseif gamestate == "skins" then
        drawTiles()
        SkinsMenu:draw()
    elseif gamestate == "credits" then
        drawTiles()
        CreditsMenu:draw()
    elseif gamestate == "help" then
        drawTiles()
        HelpMenu:draw()
    elseif gamestate == "multiplayer" then
        drawTiles()
        MultiplayerMenu:draw()
    end
    Transition.draw(base_width, base_height)
    utils.drawTextWithBorder("FPS: "..love.timer.getFPS(), 10, 5)
    Console:draw()
    if visible_idk.cursor then
        Cursor.draw()
    end
    if mobileControlsActive() then
        MobileUI.draw()
    end
    if MobileUI.isMobile then drawTouchUI() end
end
function love.load()
    camera:updateProjectionConstants(love.graphics.getDimensions())
    Console:installGlobalHooks()
    print("i guess bro")
    love.window.setIcon(love.image.newImageData("icon/icon.png"))
    initializeMaterials()
    Preview:configure({mapsave = Mapsave, camera = camera, verts = verts, materials = materials})
    ModAPI.loadAll("mods")
    ModAPI.emit("load")
    local loaded, loadedTileGrid, meta = Mapsave.load(materials)
    if loaded then
        Map.baseplateTiles = loaded
        Map.tileGrid = loadedTileGrid
        Map.mapSeed = meta.seed
        worldMapDirty = false
        currentWorldName = "default"
        if not Map.baseplateTiles._tileChunks then
            local tileChunks = {}
            local chunkSize = chunkCfg.size or 4
            for i, tile in ipairs(Map.baseplateTiles) do
                local cx, cz = tile.chunkX, tile.chunkZ
                if cx == nil or cz == nil then
                    cx = floor((tile.x or 0) / chunkSize)
                    cz = floor((tile.z or 0) / chunkSize)
                    tile.chunkX = cx
                    tile.chunkZ = cz
                end
                local ck = tostring(cx) .. ":" .. tostring(cz)
                tileChunks[ck] = tileChunks[ck] or {}
                table.insert(tileChunks[ck], i)
            end
            Map.baseplateTiles._tileChunks = tileChunks
        end
        loadWorldState(currentWorldName)
    else
        Map.createBaseplate(bw, bh, Map.mapSeed, "normal", materials, Placements)
        Props.clearProps()
        Props.spawnProps(propCount, bw, bh, getTileAt)
        mobs.spawnRandom(bw, bh, getTileAt)
    end
    Cursor.load()
    font = lg.newFont("font/font.ttf", 26)
    lg.setFont(font)
    OptMenu:load(camera, chunkCfg, visible_idk)

    SkinsMenu.load()
    SkinsMenu.applySkin("countryball")
    ModsMenu.load()
    MultiplayerMenu.load()
    MultiplayerAPI.init({
        MultiplayerMenu = MultiplayerMenu,
        Map = Map,
        Placements = Placements,
        Props = Props,
        countryball = countryball,
        Items = ItemsModule,
        NightCycle = nightCycle,
        materials = materials,
        updateTileMeshes = updateTileMeshes,
        refreshWorldList = refreshWorldList,
        loadWorld = loadWorld,
        createNewWorld = createNewWorld,
        getSafeSpawnY = getSafeSpawnY,
        regenerateMap = regenerateMap,
        setGamestate = function(s) gamestate = s end,
        worldList = worldList,
        bw = bw,
        bh = bh,
    })
    Audio.load()

    updateTileMeshes(true)
end

function switchSong(name)
    Audio.switchSong(name)
end

function love.mousemoved(x, y, dx, dy, istouch)
    if istouch and MobileUI.isMobile then return end
    if camera.freeLook then
        camera.yaw = camera.yaw - dx * 0.5 * camera.sensitivity
        camera.pitch = camera.pitch - dy * 0.3 * camera.sensitivity
        if camera.pitch < -1.2 then camera.pitch = -1.2 end
        if camera.pitch > 1.2 then camera.pitch = 1.2 end
    end
end

function love.touchpressed(id, x, y)
    if MobileUI.isMobile and gamestate == "game" and not pauseOpen and not Console.active then
        local slot = Inventory:slotAt(x, y)
        if slot then
            Inventory:selectSlot(slot, itemTypes)
            return
        end
    end
    if not mobileControlsActive() then return end
    local _, action = MobileUI.touchpressed(id, x, y)
    if action and action ~= "jump" then performMobileAction(action) end
end

function love.touchmoved(id, x, y, dx, dy)
    MobileUI.touchmoved(id, x, y, dx, dy, camera)
end

function love.touchreleased(id, x, y)
    MobileUI.touchreleased(id, x, y)
end

function love.wheelmoved(x, y)
    if Console.active then
        Console:wheelmoved(x, y)
        return
    end
    if gamestate == "help" then
        HelpMenu.wheelmoved(x, y)
        return
    end
    camera.zoom = camera.zoom - y * 0.1
    if camera.zoom < 0.5 then camera.zoom = 0.5 end
    if camera.zoom > 2.5 then camera.zoom = 2.5 end
end

function love.keypressed(key)
    ModAPI.runHooks("keypressed", key)
    if Console.active and Console:keypressed(key) then
        return
    end
    if gamestate == "menu" then
        local maxPerRow = 2

        if key == "left" then
            selectedIndex = selectedIndex - 1
            if selectedIndex < 1 then
                selectedIndex = #menuItems
            end
        elseif key == "right" then
            selectedIndex = selectedIndex + 1
            if selectedIndex > #menuItems then
                selectedIndex = 1
            end
        elseif key == "up" then
            selectedIndex = selectedIndex - maxPerRow
            if selectedIndex < 1 then
                local col = (selectedIndex - 1) % maxPerRow
                selectedIndex = #menuItems + col + 1
                if selectedIndex > #menuItems then
                    selectedIndex = #menuItems
                end
            end
        elseif key == "down" then
            selectedIndex = selectedIndex + maxPerRow
            if selectedIndex > #menuItems then
                local col = (selectedIndex - 1) % maxPerRow
                selectedIndex = col + 1
            end
        elseif key == "return" then
            local selected = menuItems[selectedIndex]

            if selected == "Play" then
                refreshWorldList()
                Transition.startFade(0.5, function()
                    gamestate = "worldselect"
                end)
            elseif selected == "Multiplayer" then
                Transition.startFade(0.5, function()
                    gamestate = "multiplayer"
                end)
            elseif selected == "Mods" then
                Transition.startFade(0.5, function()
                    gamestate = "mods"
                end)
            elseif selected == "Skins" then
                Transition.startFade(0.5, function()
                    gamestate = "skins"
                end)
            elseif selected == "Options" then
                Transition.startFade(0.5, function()
                    gamestate = "options"
                end)
            elseif selected == "Credits" then
                Transition.startFade(0.5, function()
                    gamestate = "credits"
                end)
            elseif selected == "Help" then
                Transition.startFade(0.5, function()
                    gamestate = "help"
                end)
            elseif selected == "Quit" then
                love.event.quit()
            end
        end
    elseif gamestate == "worldselect" then
        if key == "up" then
            selectedWorldIndex = selectedWorldIndex - 1
            if selectedWorldIndex < 1 then selectedWorldIndex = #worldList end
        elseif key == "down" then
            selectedWorldIndex = selectedWorldIndex + 1
            if selectedWorldIndex > #worldList then selectedWorldIndex = 1 end
        elseif key == "c" then
            createNewWorld()
        elseif key == "d" then
            if worldList[selectedWorldIndex] then deleteWorld(worldList[selectedWorldIndex]) end
        elseif key == "return" then
            if worldList[selectedWorldIndex] then loadWorld(worldList[selectedWorldIndex]) end
        elseif key == "escape" then
            Transition.startFade(0.5, function()
                gamestate = "menu"
            end)
        end
    elseif gamestate == "game" then
        local openStation = Pitkiln.open and Pitkiln or (Firepit.open and Firepit)
        if openStation then
            if key == "escape" then
                openStation:toggle()
            else
                Inventory:keypressed(key, itemTypes)
            end
            return
        end
        if key == "escape" and Knapping.open then
            Knapping:toggle()
            return
        end
        if key == "escape" and Crafting.open then
            Crafting:toggle()
            return
        end
        if key == "escape" and Pottery.open then
            Pottery:toggle()
            return
        end
        if key == "k" then
            camera.free = not camera.free
            if camera.free then
                lastMouseX, lastMouseY = love.mouse.getPosition()
            end
        end
        if key == "r" then
            Placements.rotateMode()
        end
        if key == "t" then
            Placements.rotateYaw()
        end
        if pauseOpen then
            if key == "up" then
                pauseSelected = pauseSelected - 1
                if pauseSelected < 1 then pauseSelected = #pauseItems end
            elseif key == "down" then
                pauseSelected = pauseSelected + 1
                if pauseSelected > #pauseItems then pauseSelected = 1 end
            elseif key == "return" then
                local choice = pauseItems[pauseSelected]
                if choice == "Resume" then
                    pauseOpen = false
                    love.mouse.setVisible(false)
                elseif choice == "Options" then
                    prevGamestate = "game"
                    gamestate = "options"
                    pauseOpen = false
                    love.mouse.setVisible(false)
                elseif choice == "Leave" then
                    pauseOpen = false
                    love.mouse.setVisible(false)
                    saveWorldState(currentWorldName, true)
                    Transition.startFade(0.5, function()
                        gamestate = "menu"
                    end)
                end
            elseif key == "escape" then
                pauseOpen = not pauseOpen
                if pauseOpen then
                    pauseSelected = 1
                end
            end
            return
        end
        if key == "e" and (Crafting.open or not (Knapping.open or Pottery.open)) then
            Crafting:toggle()
        end
        --if key == "p" and not Knapping.open and not Crafting.open then Pottery:toggle() end
        Inventory:keypressed(key, itemTypes)

        --if key == "q" then healthBar:damageHealth(1) end

        if key == "f5" then
            saveWorldState(currentWorldName, true)
        end

        if key == "escape" then
            pauseOpen = not pauseOpen
            if pauseOpen then
                pauseSelected = 1
            end
        end
    elseif gamestate == "options" then
        local wasInItems = OptMenu.state == "items"
        OptMenu:keypressed(key, camera, chunkCfg, visible_idk)
        if key == "escape" and not wasInItems then
            gamestate = prevGamestate or "menu"
            prevGamestate = nil
        end
    elseif gamestate == "skins" then
        SkinsMenu:keypressed(key)
        if key == "escape" then
            Transition.startFade(0.5, function()
                gamestate = "menu"
            end)
        end
    elseif gamestate == "credits" then
        if key == "escape" then
            CreditsMenu.toggle(false)
            Transition.startFade(0.5, function()
                gamestate = "menu"
            end)
        end
    elseif gamestate == "help" then
        HelpMenu.keypressed(key)
        if key == "escape" then
            HelpMenu.toggle(false)
            Transition.startFade(0.5, function()
                gamestate = "menu"
            end)
        end
    elseif gamestate == "multiplayer" then
        if key == "escape" and not MultiplayerMenu:handlesEscape() then
            Transition.startFade(0.5, function()
                gamestate = "menu"
            end)
        else
            MultiplayerMenu:keypressed(key)
        end
    elseif gamestate == "mods" then
        ModsMenu:keypressed(key)
        if ModsMenu.dirty then
            ModAPI.reloadAll("mods")
            ModsMenu.dirty = false
        end
        if key == "escape" then
            Transition.startFade(0.5, function()
                gamestate = "menu"
            end)
        end
    elseif gamestate == "gameover" then
        if key == "up" or key == "down" then
            gameOverSelected = gameOverSelected == 1 and 2 or 1
        elseif key == "return" then
            local choice = gameOverItems[gameOverSelected]
            if choice == "Respawn" then
                respawnPlayer()
            elseif choice == "Main Menu" then
                healthBar:setHealth(healthBar.maxHealth)
                hungerBar:setHunger(hungerBar.maxHunger)
                if currentWorldName then
                    saveWorldState(currentWorldName, true)
                end
                playerIsDead = false
                Transition.startFade(0.5, function()
                    gamestate = "menu"
                end)
            end
        end
    end
    if key == "f1" then
        Console:toggle()
        return
    end
end

function love.textinput(t)
    if gamestate == "multiplayer" then
        MultiplayerMenu:textinput(t)
    end
end

function love.resize(w, h)
    camera:updateProjectionConstants(w, h)
    updateScreen(w, h)
end

function love.quit()
    MultiplayerMenu:shutdown()
end