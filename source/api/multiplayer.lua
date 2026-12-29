local MultiplayerAPI = {}

local config = {}
local itemSequence = 0
local timeSyncTimer = 0

local function ensureItemId(item)
    if item.id == nil then
        itemSequence = itemSequence + 1
        local playerId = config.MultiplayerMenu and config.MultiplayerMenu.localId or 0
        item.id = tostring(playerId) .. ":" .. tostring(itemSequence)
    end
    return item.id
end

local function copyDroppedItem(item)
    return {
        id = item.id,
        x = item.x, y = item.y, z = item.z,
        type = item.type,
        count = item.count,
        durability = item.durability,
        velocityY = item.velocityY,
    }
end

local function isValidDroppedItem(item)
    return type(item) == "table"
        and type(item.id) == "string"
        and type(item.type) == "string"
        and type(item.x) == "number"
        and type(item.y) == "number"
        and type(item.z) == "number"
end

local function addDroppedItem(item)
    if not config.Items or not isValidDroppedItem(item) then return end
    for _, existing in ipairs(config.Items.itemsOnGround) do
        if existing.id == item.id then return end
    end
    config.Items.itemsOnGround[#config.Items.itemsOnGround + 1] = copyDroppedItem(item)
end

local function replaceDroppedItems(items)
    if not config.Items then return end
    local groundItems = config.Items.itemsOnGround
    for i = #groundItems, 1, -1 do groundItems[i] = nil end
    for _, item in ipairs(items) do
        if isValidDroppedItem(item) then
            groundItems[#groundItems + 1] = copyDroppedItem(item)
        end
    end
end

function MultiplayerAPI.init(cfg)
    config = cfg or {}
    itemSequence = 0
    timeSyncTimer = 0
    if config.Items and config.Items.setSyncHandlers then
        config.Items.setSyncHandlers(MultiplayerAPI.sendItemDrop, MultiplayerAPI.sendItemRemove)
    end
    config.MultiplayerMenu.onReceive = function(data)
        MultiplayerAPI.onNetworkData(data)
    end
    config.MultiplayerMenu.onPeerConnect = function(peer, id)
        if config.MultiplayerMenu.shouldStartGame == "host" then
            config.MultiplayerMenu.pendingSnapshots = config.MultiplayerMenu.pendingSnapshots or {}
            config.MultiplayerMenu.pendingSnapshots[peer] = true
        else
            MultiplayerAPI.sendSnapshot(peer)
        end
    end
    
    config.MultiplayerMenu.onDisconnected = function()
        config.countryball.clearRemotePlayers()
    end
end

function MultiplayerAPI.sendSnapshot(peer)
    if not peer or not config.Map or not config.MultiplayerMenu then return end
    local seed = config.Map.mapSeed
    if seed ~= nil then
        config.MultiplayerMenu.mapSeed = seed
    end

    local placementData = {}
    local placements = config.Placements or config.Blocks
    if placements and placements.placed then
        for i, block in ipairs(placements.placed) do
            placementData[i] = {
                x = block.x, y = block.y, z = block.z,
                mat = block.type or block.mat,
                mode = block.mode,
                yaw = block.yaw,
            }
        end
    end

    local propData = {}
    if config.Props and config.Props.props then
        for i, prop in ipairs(config.Props.props) do
            propData[i] = {
                id = prop.id,
                type = prop.type,
                typeIndex = prop.typeIndex,
                typeId = prop.typeId,
                x = prop.x, y = prop.y, z = prop.z,
                health = prop.health, maxHealth = prop.maxHealth,
                stage = prop.stage, growTimer = prop.growTimer,
                isCut = prop.isCut and 1 or 0,
                scale = prop.scale,
                playerPlaced = prop.playerPlaced,
                length = prop.length,
                baseY = prop.baseY,
                bobTimer = prop.bobTimer,
                bobAmount = prop.bobAmount,
                radius = prop.radius,
                surfaceOffset = prop.surfaceOffset,
                isWaterSurface = prop.isWaterSurface,
            }
        end
    end

    local itemData = {}
    if config.Items and config.Items.itemsOnGround then
        for i, item in ipairs(config.Items.itemsOnGround) do
            ensureItemId(item)
            itemData[i] = copyDroppedItem(item)
        end
    end

    config.MultiplayerMenu:sendToPeer(peer, {
        sys = "snapshot",
        seed = seed,
        placements = placementData,
        props = propData,
        items = itemData,
        nightTime = config.NightCycle and config.NightCycle.time,
    }, true)
end

function MultiplayerAPI.sendItemDrop(item)
    local menu = config.MultiplayerMenu
    if not item or not menu or not menu:isActive() then return end
    ensureItemId(item)
    menu:send({
        sys = "item_drop",
        item = copyDroppedItem(item),
    }, true)
end

function MultiplayerAPI.sendItemRemove(item)
    local menu = config.MultiplayerMenu
    if not item or not item.id or not menu or not menu:isActive() then return end
    menu:send({
        sys = "item_remove",
        itemId = item.id,
    }, true)
end

function MultiplayerAPI.update(dt)
    local menu = config.MultiplayerMenu
    if not menu or not menu.isServer or not menu:isActive() or not config.NightCycle then return end

    timeSyncTimer = timeSyncTimer + dt
    if timeSyncTimer >= 0.5 then
        timeSyncTimer = timeSyncTimer % 0.5
        menu:send({sys = "night_time", time = config.NightCycle.time}, false)
    end
end

function MultiplayerAPI.sendTileBreak(tileX, tileZ, isAir, matName, height, dugBlockY)
    if config.MultiplayerMenu and config.MultiplayerMenu:isActive() then
        config.MultiplayerMenu:send({
            sys = "tile_break", 
            x = tileX, 
            z = tileZ,
            air = isAir and 1 or 0,
            mat = matName or "",
            h = height,
            by = dugBlockY,
        })
    end
end

function MultiplayerAPI.sendPlacementBreak(x, y, z)
    if config.MultiplayerMenu and config.MultiplayerMenu:isActive() then
        config.MultiplayerMenu:send({
            sys = "block_break",
            x = x,
            y = y,
            z = z
        })
    end
end

function MultiplayerAPI.sendPlacementPlace(x, y, z, matType)
    if config.MultiplayerMenu and config.MultiplayerMenu:isActive() then
        config.MultiplayerMenu:send({
            sys = "block_place",
            x = x,
            y = y,
            z = z,
            mat = matType
        })
    end
end

function MultiplayerAPI.sendBlockBreak(x, y, z)
    return MultiplayerAPI.sendPlacementBreak(x, y, z)
end

function MultiplayerAPI.sendBlockPlace(x, y, z, matType)
    return MultiplayerAPI.sendPlacementPlace(x, y, z, matType)
end

function MultiplayerAPI.sendPropPlant(x, z, crop)
    if config.MultiplayerMenu and config.MultiplayerMenu:isActive() then
        config.MultiplayerMenu:send({
            sys = "prop_plant", 
            x = x, 
            z = z,
            crop = crop
        })
    end
end

function MultiplayerAPI.applyNetworkTileBreak(data)
    local col = config.Map.tileGrid[data.x]
    if not col then return end
    local tile = col[data.z]
    if not tile then return end

    if data.by ~= nil then
        tile.dugBlocks = tile.dugBlocks or {}
        tile.dugBlocks[tonumber(data.by) or data.by] = true
        local topY = math.max(tile[1][2], tile[2][2], tile[3][2], tile[4][2])
        for blockY in pairs(tile.dugBlocks) do
            if type(blockY) == "number" and blockY >= topY then
                tile.dugBlocks[blockY] = nil
            end
        end
        if next(tile.dugBlocks) == nil then tile.dugBlocks = nil end
    else
        tile.height = data.h
        for i = 1, 4 do
            tile[i][2] = data.air == 1 and data.h or tile[i][2] - 1
        end
        local topY = math.max(tile[1][2], tile[2][2], tile[3][2], tile[4][2])
        for blockY in pairs(tile.dugBlocks or {}) do
            if blockY >= topY then tile.dugBlocks[blockY] = nil end
        end
        if tile.dugBlocks and next(tile.dugBlocks) == nil then tile.dugBlocks = nil end
    end

    if data.air == 1 and data.by == nil then
        tile.isAir = true
        tile.texture = nil
        tile.textureName = nil
        tile.subsurface = nil
    elseif data.by == nil then
        tile.isAir = false
        local matName = data.mat
        if matName and matName ~= "" and config.materials and config.materials[matName] then
            tile.texture = config.materials[matName]
            tile.textureName = matName
        end
    end
    tile.showSide = true
    if config.updateTileMeshes then
        config.updateTileMeshes(true)
    end
end

function MultiplayerAPI.removePlacementAt(x, y, z)
    local placements = config.Placements or config.Blocks
    if not placements or not placements.placed then return end
    for idx = #placements.placed, 1, -1 do
        local b = placements.placed[idx]
        if b.x == x and b.y == y and b.z == z then
            table.remove(placements.placed, idx)
            break
        end
    end
end

function MultiplayerAPI.removeBlockAt(x, y, z)
    return MultiplayerAPI.removePlacementAt(x, y, z)
end

function MultiplayerAPI.onNetworkData(data)
    if data.sys == "snapshot" then
        if data.seed ~= nil then
            config.MultiplayerMenu.receivedSeed = data.seed
            config.Map.mapSeed = data.seed
        end
        if type(data.nightTime) == "number" and config.NightCycle then
            config.NightCycle.setTime(data.nightTime)
        end
        if type(data.items) == "table" then
            replaceDroppedItems(data.items)
        end
        if data.placements then
            local placements = config.Placements or config.Blocks
            if placements then
                placements.placed = {}
                for _, block in ipairs(data.placements) do
                    placements.place(block.x, block.y, block.z, block.mat, block.mode, block.yaw)
                end
            end
        end
        if data.props and config.Props then
            config.Props.loadSavedProps(data.props)
        end
        if not config.MultiplayerMenu.shouldStartGame then
            config.MultiplayerMenu.shouldStartGame = "client"
        end
    elseif data.sys == "tile_break" then
        MultiplayerAPI.applyNetworkTileBreak(data)
    elseif data.sys == "block_place" then
        local placements = config.Placements or config.Blocks
        if placements then
            placements.place(data.x, data.y, data.z, data.mat)
        end
    elseif data.sys == "block_break" then
        MultiplayerAPI.removePlacementAt(data.x, data.y, data.z)
    elseif data.sys == "prop_hit" then
        if config.Props then
            config.Props.applyNetworkHit(data.id, data.health, data.cut == 1)
        end
    elseif data.sys == "prop_remove" then
        if config.Props then
            config.Props.applyNetworkRemove(data.id)
        end
    elseif data.sys == "prop_plant" then
        if config.Props and config.Map then
            local tile = config.Map.getTileAt(data.x, data.z)
            if tile then
                if data.crop == "wild_potato" then
                    config.Props.plantWildPotato(tile, data.x, data.z)
                else
                    config.Props.plantAppleSeed(tile, data.x, data.z)
                end
            end
        end
    elseif data.sys == "item_drop" then
        addDroppedItem(data.item)
    elseif data.sys == "item_remove" then
        if config.Items and type(data.itemId) == "string" then
            for i = #config.Items.itemsOnGround, 1, -1 do
                if config.Items.itemsOnGround[i].id == data.itemId then
                    table.remove(config.Items.itemsOnGround, i)
                end
            end
        end
    elseif data.sys == "night_time" then
        if config.NightCycle and type(data.time) == "number" then
            config.NightCycle.setTime(data.time)
        end
    else
        if config.countryball then
            config.countryball.onNetworkData(data)
        end
    end
end

function MultiplayerAPI.startClientGame()
    if not config.MultiplayerMenu then return end
    config.MultiplayerMenu.shouldStartGame = nil

    local seed = config.MultiplayerMenu.receivedSeed or os.time()
    config.Map.mapSeed = seed

    if config.regenerateMap then
        config.regenerateMap(config.bw, config.bh, seed)
    end

    local sx, sz = math.floor(config.bw / 2), math.floor(config.bh / 2)

    if config.countryball then
        config.countryball.x = sx
        config.countryball.z = sz
        config.countryball.y = config.getSafeSpawnY(sx, sz)
        config.countryball.health = config.countryball.maxHealth
        config.countryball.hunger = config.countryball.maxHunger
    end

    if config.setGamestate then
        config.setGamestate("game")
    end
end

function MultiplayerAPI.startHostGame()
    if not config.MultiplayerMenu then return end
    config.MultiplayerMenu.shouldStartGame = nil
    
    if config.refreshWorldList then
        config.refreshWorldList()
    end
    
    local mpWorldName = "MP_Host_World"
    local worldExists = false
    if config.worldList then
        for _, name in ipairs(config.worldList) do
            if name == mpWorldName then worldExists = true break end
        end
    end

    if worldExists then
        if config.loadWorld then
            config.loadWorld(mpWorldName)
        end
    else
        if config.createNewWorld then
            config.createNewWorld(mpWorldName)
        end
    end
    
    if config.MultiplayerMenu then
        config.MultiplayerMenu.mapSeed = config.Map.mapSeed
    end

    if config.MultiplayerMenu.pendingSnapshots then
        for peer in pairs(config.MultiplayerMenu.pendingSnapshots) do
            MultiplayerAPI.sendSnapshot(peer)
        end
        config.MultiplayerMenu.pendingSnapshots = nil
    end
end

return MultiplayerAPI