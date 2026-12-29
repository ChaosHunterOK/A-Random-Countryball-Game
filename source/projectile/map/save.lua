local love = require("love")
local json = require("source.utils.dkjson")
local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local jsonOptions = { indent = false }

local fs = love.filesystem
local Mapsave = {}
Mapsave.saveFolder = "mapsave"

local function getFilePath(worldName, fileName)
    local folder = Mapsave.saveFolder .. "/" .. (worldName or "default")
    if not fs.getInfo(folder) then
        fs.createDirectory(folder)
    end
    return folder .. "/" .. fileName
end

local function loadJSON(path)
    if not fs.getInfo(path) then return nil end
    local str = fs.read(path)
    if not str or #str == 0 then return nil end
    local ok, data = pcall(json.decode, str)
    return ok and data or nil
end

local function saveJSON(path, data)
    local ok, encoded = pcall(json.encode, data, jsonOptions)
    if not ok then return false, encoded end
    return fs.write(path, encoded)
end

local function round2(n)
    return type(n) == "number" and floor(n * 100 + 0.5) * 0.01 or n
end

local function isSaveableTile(tile)
    if type(tile) ~= "table" then return false end
    for i = 1, 4 do
        local v = tile[i]
        if type(v) ~= "table" or type(v[1]) ~= "number" or type(v[2]) ~= "number" or type(v[3]) ~= "number" then
            return false
        end
    end
    return true
end

local function buildMaterialLookup(materials)
    local lookup = {}
    if not materials then return lookup end
    for name, img in pairs(materials) do
        if img ~= nil then lookup[img] = name end
    end
    return lookup
end

local function makePalette()
    local list, map = {}, {}
    return list, function(val)
        if val == nil then return nil end
        local idx = map[val]
        if not idx then
            idx = #list + 1
            list[idx] = val
            map[val] = idx
        end
        return idx
    end
end

local function encodeTileV2(tile, texLookup, internTex, internBiome)
    local x = tile.x or tile[1][1]
    local z = tile.z or tile[1][3]
    local texName = texLookup[tile.texture] or tile.textureName or "default"

    local flags = 0
    if tile.isAir then flags = flags + 1 end
    if tile.isLava then flags = flags + 2 end
    if tile.isVolcano then flags = flags + 4 end

    local sub = tile.subsurface
    local subCompact = nil
    if type(sub) == "table" and #sub > 0 then
        subCompact = table.concat(sub, "|")
    end

    local dugBlocks = {}
    for blockY, isDug in pairs(tile.dugBlocks or {}) do
        local numericY = tonumber(blockY)
        if isDug and numericY then dugBlocks[#dugBlocks + 1] = numericY end
    end
    table.sort(dugBlocks)
    local dugCompact = #dugBlocks > 0 and table.concat(dugBlocks, "|") or nil
    return {
        x, z,
        round2(tile[1][2]), round2(tile[2][2]), round2(tile[3][2]), round2(tile[4][2]),
        round2(tile.curHeight or tile.height or 0),
        internTex(texName),
        internBiome(tile.biome),
        flags ~= 0 and flags or nil,
        tile.chunkX,
        tile.chunkZ,
        subCompact,
        dugCompact,
    }
end

local function decodeTileV2(row, paletteTex, paletteBiome, materials, defMat)
    local x, z = row[1], row[2]
    local h1, h2, h3, h4 = row[3], row[4], row[5], row[6]
    local curH = row[7] or 0
    local texName = row[8] and paletteTex[row[8]] or "default"
    local biome = row[9] and paletteBiome[row[9]] or nil
    local flags = row[10] or 0
    local cx, cz = row[11], row[12]
    local subStr = row[13]
    local dugStr = row[14]

    local subsurface
    if subStr then
        subsurface = {}
        for part in subStr:gmatch("[^|]+") do
            subsurface[#subsurface + 1] = part
        end
    end
    local dugBlocks
    if dugStr then
        dugBlocks = {}
        for part in dugStr:gmatch("[^|]+") do
            local blockY = tonumber(part)
            if blockY then dugBlocks[blockY] = true end
        end
    end

    local resolvedTexture = (materials and texName and materials[texName]) or defMat
    local tile = {
        {x, h1, z}, {x + 1, h2, z}, {x + 1, h3, z + 1}, {x, h4, z + 1},
        x = x, z = z, y = curH,
        height = curH,
        curHeight = curH,
        biome = biome,
        subsurface = subsurface,
        chunkX = cx,
        chunkZ = cz,
        textureName = texName,
        texture = resolvedTexture,
        isAir = (flags % 2 >= 1) or nil,
        isLava = (floor(flags / 2) % 2 >= 1) or nil,
        isVolcano = (floor(flags / 4) % 2 >= 1) or nil,
        dugBlocks = dugBlocks,
    }
    tile.collision = { x = x, y = curH, z = z, w = 1, h = 1, d = 1 }
    return tile
end

function Mapsave.save(baseplateTiles, materials, worldName, extra)
    if not baseplateTiles or #baseplateTiles == 0 then
        return false, "No map tiles to save"
    end

    local texLookup = buildMaterialLookup(materials)
    local paletteTex, internTex = makePalette()
    local paletteBiome, internBiome = makePalette()

    local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge

    for i = 1, #baseplateTiles do
        local tile = baseplateTiles[i]
        if isSaveableTile(tile) then
            local x = tile.x or tile[1][1]
            local z = tile.z or tile[1][3]
            local texName = texLookup[tile.texture] or tile.textureName or "default"
            internTex(texName)
            internBiome(tile.biome)
            if x < minX then minX = x end
            if x > maxX then maxX = x end
            if z < minZ then minZ = z end
            if z > maxZ then maxZ = z end
        end
    end

    if minX == math.huge then return false, "No saveable map tiles" end

    local centerX, centerZ
    centerX, centerZ = (minX + maxX) * 0.5, (minZ + maxZ) * 0.5

    local path = getFilePath(worldName, "mapsave.json")
    local file = fs.newFile(path)
    local opened, openErr = file:open("w")
    if not opened then return false, openErr end

    local metaOk, metaEncoded = pcall(json.encode, extra or {}, jsonOptions)
    if not metaOk then file:close(); return false, metaEncoded end
    local texOk, palTexEncoded = pcall(json.encode, paletteTex, jsonOptions)
    if not texOk then file:close(); return false, palTexEncoded end
    local biomeOk, palBiomeEncoded = pcall(json.encode, paletteBiome, jsonOptions)
    if not biomeOk then file:close(); return false, palBiomeEncoded end

    local ok, err = file:write(
        '{"v":2,"palette":{"tex":' .. palTexEncoded .. ',"biome":' .. palBiomeEncoded .. '},"tiles":['
    )
    if not ok then file:close(); return false, err end

    local buf, n, written = {}, 0, 0
    local previewRows = {}
    for i = 1, #baseplateTiles do
        local tile = baseplateTiles[i]
        if isSaveableTile(tile) then
            local row = encodeTileV2(tile, texLookup, internTex, internBiome)
            local encOk, enc = pcall(json.encode, row, jsonOptions)
            if not encOk then file:close(); return false, enc end
            n = n + 1
            buf[n] = (written > 0 and "," or "") .. enc
            written = written + 1
            if abs(row[1] - centerX) <= 8 and abs(row[2] - centerZ) <= 8 then
                previewRows[#previewRows + 1] = row
            end
        end
        if n >= 256 then
            ok, err = file:write(table.concat(buf))
            if not ok then file:close(); return false, err end
            buf, n = {}, 0
        end
    end
    if n > 0 then
        ok, err = file:write(table.concat(buf))
        if not ok then file:close(); return false, err end
    end

    ok, err = file:write('],"meta":' .. metaEncoded .. "}")
    if not ok then file:close(); return false, err end

    local closed, closeErr = file:close()
    if not closed then return false, closeErr end

    if centerX then
        local previewSaved, previewErr = saveJSON(getFilePath(worldName, "preview.json"), {
            v = 2,
            palette = { tex = paletteTex, biome = paletteBiome },
            tiles = previewRows,
            meta = { centerX = centerX, centerZ = centerZ },
        })
        if not previewSaved then
            print("Failed to save map preview: " .. tostring(previewErr))
        end
    end
    return true
end

function Mapsave.load(materials, _baseplateTiles, worldName)
    local data = loadJSON(getFilePath(worldName, "mapsave.json"))
    if not data then return nil end

    local tbl = data.tiles or data
    local meta = data.meta or {}
    local loadedTiles, tileGrid = {}, {}
    local defMat = materials and materials.default

    if data.v == 2 and data.palette then
        local pTex = data.palette.tex or {}
        local pBiome = data.palette.biome or {}
        for i = 1, #tbl do
            local tile = decodeTileV2(tbl[i], pTex, pBiome, materials, defMat)
            loadedTiles[i] = tile
            local gx, gz = floor(tile.x + 0.5), floor(tile.z + 0.5)
            tileGrid[gx] = tileGrid[gx] or {}
            tileGrid[gx][gz] = tile
        end
        return loadedTiles, tileGrid, meta
    end
    for i = 1, #tbl do
        local t = tbl[i]
        local v = t.verts
        if v and v[1] and v[2] and v[3] and v[4] then
            local v1, v2, v3, v4 = v[1], v[2], v[3], v[4]
            local textureName = t.textureName
            local resolvedTexture = (materials and textureName and materials[textureName]) or defMat
            local tile = {
                {v1[1], v1[2], v1[3]}, {v2[1], v2[2], v2[3]},
                {v3[1], v3[2], v3[3]}, {v4[1], v4[2], v4[3]},
                height = t.height or 0, curHeight = t.curHeight or t.height or 0,
                x = t.x or v1[1], y = t.y, z = t.z or v1[3],
                w = t.w, d = t.d, h = t.h,
                biome = t.biome, subsurface = t.subsurface,
                isVolcano = t.isVolcano, depth = t.depth, bed = t.bed,
                chunkX = t.chunkX, chunkZ = t.chunkZ,
                textureName = textureName, texture = resolvedTexture,
                isAir = t.isAir or nil, isLava = t.isLava or nil,
            }
            tile.collision = { x = tile.x, y = tile.y, z = tile.z, w = tile.w, h = tile.h, d = tile.d }
            loadedTiles[#loadedTiles + 1] = tile
            local gx, gz = floor(tile.x + 0.5), floor(tile.z + 0.5)
            tileGrid[gx] = tileGrid[gx] or {}
            tileGrid[gx][gz] = tile
        end
    end
    return loadedTiles, tileGrid, meta
end

function Mapsave.loadPreview(materials, worldName, size)
    local data = loadJSON(getFilePath(worldName, "preview.json"))
    local previewTiles, centerX, centerZ, meta
    local halfSize = type(size) == "number" and size > 0 and size * 0.5 or 8

    if type(data) == "table" and data.v == 2 and type(data.palette) == "table"
        and type(data.tiles) == "table" and #data.tiles > 0 then
        meta = type(data.meta) == "table" and data.meta or {}
        centerX, centerZ = meta.centerX, meta.centerZ
        local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
        for i = 1, #data.tiles do
            local row = data.tiles[i]
            if type(row) == "table" and type(row[1]) == "number" and type(row[2]) == "number" then
                minX, maxX = min(minX, row[1]), max(maxX, row[1])
                minZ, maxZ = min(minZ, row[2]), max(maxZ, row[2])
            end
        end
        if type(centerX) ~= "number" and minX ~= math.huge then centerX = (minX + maxX) * 0.5 end
        if type(centerZ) ~= "number" and minZ ~= math.huge then centerZ = (minZ + maxZ) * 0.5 end

        if type(centerX) == "number" and type(centerZ) == "number" then
            previewTiles = {}
            local paletteTex = data.palette.tex or {}
            local paletteBiome = data.palette.biome or {}
            for i = 1, #data.tiles do
                local row = data.tiles[i]
                if type(row) == "table" and type(row[1]) == "number" and type(row[2]) == "number"
                    and abs(row[1] - centerX) <= halfSize and abs(row[2] - centerZ) <= halfSize then
                    previewTiles[#previewTiles + 1] = decodeTileV2(
                        row, paletteTex, paletteBiome, materials, materials and materials.default
                    )
                end
            end
        end
    end

    if not previewTiles or #previewTiles == 0 then
        local tiles, _, loadedMeta = Mapsave.load(materials, nil, worldName)
        if not tiles or #tiles == 0 then return nil end
        meta = loadedMeta or {}
        local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
        for i = 1, #tiles do
            local tile = tiles[i]
            local x, z = tile.x or tile[1][1], tile.z or tile[1][3]
            minX, maxX = min(minX, x), max(maxX, x)
            minZ, maxZ = min(minZ, z), max(maxZ, z)
        end
        centerX = (minX + maxX) * 0.5
        centerZ = (minZ + maxZ) * 0.5
        previewTiles = {}
        for i = 1, #tiles do
            local tile = tiles[i]
            local x, z = tile.x or tile[1][1], tile.z or tile[1][3]
            if abs(x - centerX) <= halfSize and abs(z - centerZ) <= halfSize then
                previewTiles[#previewTiles + 1] = tile
            end
        end
    end

    local tileGrid = {}
    for i = 1, #previewTiles do
        local tile = previewTiles[i]
        local gx, gz = floor(tile.x + 0.5), floor(tile.z + 0.5)
        tileGrid[gx] = tileGrid[gx] or {}
        tileGrid[gx][gz] = tile
    end
    return previewTiles, tileGrid, meta, centerX, centerZ
end

function Mapsave.saveProps(props, worldName)
    if type(props) ~= "table" then return false end
    local data = {}
    for i = 1, #props do
        local p = props[i]
        data[i] = {
            id = p.id, type = p.type, typeId = p.typeId, typeIndex = p.typeIndex,
            x = round2(p.x), y = round2(p.y), z = round2(p.z),
            health = p.health, maxHealth = p.maxHealth,
            length = p.length, stage = p.stage, growTimer = p.growTimer,
            scale = p.scale, baseY = round2(p.baseY),
            bobTimer = round2(p.bobTimer), bobAmount = p.bobAmount,
            radius = p.radius, surfaceOffset = p.surfaceOffset,
            isWaterSurface = p.isWaterSurface, isCut = p.isCut,
            playerPlaced = p.playerPlaced,
        }
    end
    return saveJSON(getFilePath(worldName, "props.json"), data)
end

Mapsave.loadProps = function(worldName) return loadJSON(getFilePath(worldName, "props.json")) end
Mapsave.saveCountryball = function(state, worldName)
    if type(state) ~= "table" then return false end
    return saveJSON(getFilePath(worldName, "countryball.json"), {
        x = round2(state.x), y = round2(state.y), z = round2(state.z),
        velocityX = round2(state.velocityX), velocityY = round2(state.velocityY),
        velocityZ = round2(state.velocityZ),
        health = state.health, maxHealth = state.maxHealth,
        hunger = state.hunger, maxHunger = state.maxHunger,
        hungerExhaustion = round2(state.hungerExhaustion),
        onGround = state.onGround, flip = state.flip,
        currentAge = state.currentAge,
        potteryItemsCrafted = state.potteryItemsCrafted,
        copperSmelted = state.copperSmelted,
    })
end
Mapsave.loadCountryball = function(worldName) return loadJSON(getFilePath(worldName, "countryball.json")) end

function Mapsave.saveInventory(state, worldName)
    if type(state) ~= "table" or type(state.items) ~= "table" then return false end
    local items = {}
    for i = 1, state.maxSlots or #state.items do
        local slot = state.items[i]
        items[i] = false
        if slot and slot.count > 0 then
            items[i] = { type = slot.type, count = slot.count, durability = slot.durability }
        end
    end
    return saveJSON(getFilePath(worldName, "inventory.json"), {
        items = items, selectedSlot = state.selectedSlot, maxSlots = state.maxSlots,
        heldItem = state.heldItem, heldCount = state.heldCount, heldDurability = state.heldDurability
    })
end

function Mapsave.loadInventory(worldName)
    return loadJSON(getFilePath(worldName, "inventory.json"))
end

function Mapsave.savePlacements(placements, worldName)
    if not placements then
        return false
    end
    local data = {}
    for i = 1, #placements do
        local p = placements[i]
        local stationSlots
        if type(p.stationSlots) == "table" then
            stationSlots = {}
            for slotIndex = 1, 4 do
                local slot = p.stationSlots[slotIndex]
                stationSlots[slotIndex] = slot and {
                    type = slot.type, count = slot.count, durability = slot.durability,
                } or false
            end
        end
        data[i] = {
            x = round2(p.x), y = round2(p.y), z = round2(p.z),
            type = p.type,
            mode = p.mode, yaw = p.yaw,
            stationSlots = stationSlots,
            stationBurning = p.stationBurning,
            stationProgress = round2(p.stationProgress),
            stationDuration = p.stationDuration,
            stationFuelRemaining = round2(p.stationFuelRemaining),
            stationWorkItem = p.stationWorkItem,
        }
    end
    return saveJSON(getFilePath(worldName, "placements.json"), data)
end

function Mapsave.saveDroppedItems(items, worldName)
    if type(items) ~= "table" then return false end
    local data = {}
    for i = 1, #items do
        local item = items[i]
        data[i] = {
            x = round2(item.x), y = round2(item.y), z = round2(item.z),
            type = item.type, count = item.count, durability = item.durability,
            velocityY = round2(item.velocityY),
        }
    end
    return saveJSON(getFilePath(worldName, "dropped-items.json"), data)
end

function Mapsave.loadDroppedItems(worldName)
    return loadJSON(getFilePath(worldName, "dropped-items.json"))
end

function Mapsave.saveMobs(mobs, worldName)
    if type(mobs) ~= "table" then return false end
    local data = {}
    for i = 1, #mobs do
        local mob = mobs[i]
        data[i] = {
            type = mob.type,
            x = round2(mob.x), y = round2(mob.y), z = round2(mob.z),
            health = mob.health,
            targetX = round2(mob.targetX), targetZ = round2(mob.targetZ),
            state = mob.state, timer = round2(mob.timer),
            flip = mob.flip, velocityV = round2(mob.velocityV),
        }
    end
    return saveJSON(getFilePath(worldName, "mobs.json"), data)
end

function Mapsave.loadMobs(worldName)
    return loadJSON(getFilePath(worldName, "mobs.json"))
end

function Mapsave.saveProgression(state, worldName)
    if type(state) ~= "table" then return false end
    return saveJSON(getFilePath(worldName, "progression.json"), state)
end

function Mapsave.loadProgression(worldName)
    return loadJSON(getFilePath(worldName, "progression.json"))
end

function Mapsave.loadPlacements(worldName)
    local data = loadJSON(getFilePath(worldName, "placements.json"))
    if not data then
        --blocks are outdated but they still work ig
        local legacy = loadJSON(getFilePath(worldName, "blocks.json"))
        if not legacy then return nil end
        for i = 1, #legacy do
            legacy[i].mode = legacy[i].mode or "floor"
            legacy[i].yaw = legacy[i].yaw or 0
        end
        return legacy
    end
    return data
end

return Mapsave