local Map = {}

local m = math
local sqrt, floor, sin, cos, max, min, random, abs = m.sqrt, m.floor, m.sin, m.cos, m.max, m.min, m.random, m.abs
local utils = require("source.utils.utils")
local perlin = utils.perlin
local ModAPI = require("source.api.mod")

Map.chunkCfg = {size = 8, radius = 6}
Map.tileGrid = {}
Map.baseplateTiles = {}
Map.heights = {}
Map.mapSeed = os.time()
Map.heightOffset = 0
Map.seedOffsetX = 0
Map.seedOffsetZ = 0

Map.config = {
    islandDensity = 0.0018,
    minIslands = 12,
    maxIslands = 120,
    atollChance = 0.25,
    seaLevel = 1.8,
    volcanoThreshold = 0.88,
    riverWidth = 0.045,
}

local C_SCALE = 0.04
local C_BIOME_SCALE = 0.012
local C_VOLCANO_NOISE_SCALE = 0.025
local C_VOLCANO_H_NOISE = 0.035
local C_CONTINENTALNESS = 0.003
local C_EROSION = 0.010
local C_PEAKS = 0.015
local C_RIVER = 0.004
local C_LAKE = 0.020
local C_VALLEY = 0.008
local C_MOUNTAINS = 0.006
local C_CLIFF = 0.03
local C_PLATEAU = 0.005

Map.biomeToTexture = {
    OceanDeep = "waterDeep",
    OceanShallow = "waterMedium",
    CoralReef = "waterMedium",
    Atoll = "sandNormal",
    Beach = "sandNormal",
    CoralBeach = "sandPinkCoral",
    PebbleBeach = "gravel",
    Marsh = "grassRainforest",
    Desert = "sandNormal",
    GypsumDesert = "sandGypsum",
    GarnetDesert = "sandGarnet",
    OlivineDesert = "sandOlivine",
    Lake = "waterSmall",
    Canyon = "shale",
    Mesa = "shale",
    Plains = "grassNormal",
    Grassland = "grassNormal",
    Forest = "grassNormal",
    Savanna = "grassHot",
    Tundra = "grassCold",
    Rainforest = "grassRainforest",
    Highlands = "stone",
    SnowPeak = "snow",
    Volcanic = "pumice",
    RockyLand = "stone",
    DarkRock = "stone_dark",
    GraniteMountains = "granite",
    GabbroMountains = "gabbro",
    PorphyryRidges = "porphyry",
    RhyoliteHighlands = "rhyolite",
    LimestoneKarst = "limestone",
    Steppe = "grassSteppe"
}

Map.subsurfaceByBiome = {
    OceanDeep = {"sandWet", "sandWet", "stone"},
    OceanShallow = {"sandWet", "sandWet", "stone"},
    CoralReef = {"sandWet", "sandNormal", "stone"},
    Atoll = {"sandNormal", "sandWet", "stone"},
    Beach = {"sandWet", "sandWet", "stone"},
    CoralBeach = {"sandWet", "sandPinkCoral", "limestone"},
    PebbleBeach = {"gravel", "gravel", "stone"},
    Marsh = {"dirt_clay", "dirt_clay", "stone"},
    Desert = {"sandWet", "sandNormal", "stone"},
    GypsumDesert = {"sandWet", "sandGypsum", "stone"},
    GarnetDesert = {"sandWet", "sandGarnet", "stone"},
    OlivineDesert = {"sandWet", "sandOlivine", "stone"},
    Lake = {"dirt_clay", "dirt", "stone"},
    Canyon = {"stone", "shale", "stone"},
    Mesa = {"shale", "stone", "stone_dark"},
    Plains = {"dirt", "dirt", "stone"},
    Grassland = {"dirt", "dirt", "stone"},
    Forest = {"dirt", "dirt_clay", "stone"},
    Savanna = {"dirt", "dirt", "stone"},
    Tundra = {"dirt", "stone", "stone"},
    Rainforest = {"dirt", "dirt_clay", "stone"},
    Highlands = {"stone", "stone"},
    SnowPeak = {"stone", "stone"},
    Volcanic = {"basalt", "basalt", "stone"},
    RockyLand = {"gravel", "stone", "stone_dark"},
    DarkRock = {"stone_dark", "basalt", "stone"},
    GraniteMountains = {"granite", "stone", "stone_dark"},
    GabbroMountains = {"gabbro", "basalt", "stone"},
    PorphyryRidges = {"porphyry", "stone", "stone_dark"},
    RhyoliteHighlands = {"rhyolite", "stone", "basalt"},
    LimestoneKarst = {"limestone", "stone", "stone_dark"},
    Steppe = {"dirt", "dirt", "stone"},
}

local function smoothstep(edge0, edge1, x)
    local t = max(0, min(1, (x - edge0) / (edge1 - edge0)))
    return t * t * (3 - 2 * t)
end

function Map.buildSubsurface(biomeID, biomeDef)
    local template = (biomeDef and biomeDef.subsurface) or Map.subsurfaceByBiome[biomeID]
    if not template then return {"dirt", "stone"} end
    local out = {}
    for i = 1, #template do out[i] = template[i] end
    return out
end

local function setSeed(seed)
    Map.mapSeed = tonumber(seed) or os.time()
    math.randomseed(Map.mapSeed)
    math.random(); math.random(); math.random()
    Map.seedOffsetX = random(-100000, 100000)
    Map.seedOffsetZ = random(-100000, 100000)
end

function Map.getChunkCoord(v)
    return floor(v / Map.chunkCfg.size)
end

local modBiomeOrder = {}
local function refreshModBiomeOrder()
    local n = 0
    for id in pairs(ModAPI.biomes) do
        n = n + 1
        modBiomeOrder[n] = id
    end
    for i = n + 1, #modBiomeOrder do modBiomeOrder[i] = nil end
    table.sort(modBiomeOrder)
end

function Map.determineBiome(h, t, h2, volc, x, z, isAtoll, isRiverBank, regionNoise)
    regionNoise = regionNoise or 0
    local ctx = {
        height = h,
        temperature = t,
        humidity = h2,
        volcano = volc,
        x = x,
        z = z,
        isAtoll = isAtoll,
        isRiverBank = isRiverBank,
    }

    for i = 1, #modBiomeOrder do
        local id = modBiomeOrder[i]
        local biome = ModAPI.biomes[id]
        if biome and biome.condition(ctx) then return id end
    end

    if volc > 0.92 and h > 6.5 then return "Volcanic" end
    if h > 9.5 then return "SnowPeak" end
    if h < 0.8 then return "OceanDeep" end
    if h < 1.8 then
        if t > 0.25 and h > 1.15 and h2 > 0.45 then return "CoralReef" end
        return "OceanShallow"
    end
    if isAtoll and h < 3.2 then return "Atoll" end
    if h < 2.2 and h2 > 0.6 then return "Lake" end
    if isRiverBank and h < 3.2 and h2 > 0.55 then return "Marsh" end

    if t > 0.5 and h2 < 0.25 then
        if h2 < 0.08 then return "GarnetDesert" end
        if h2 < 0.15 then return "GypsumDesert" end
        if t > 0.7 then return "OlivineDesert" end
        return "Desert"
    end

    if h < 2.3 then
        if h2 < 0.25 then
            if regionNoise < 0 then return "PebbleBeach" end
            return "RockyLand"
        end
        if t > 0.5 and h2 > 0.55 and regionNoise > 0.25 then return "CoralBeach" end
        return "Beach"
    end

    if h > 7.5 and h2 < 0.22 and t > 0.2 then return "Mesa" end
    if h > 6.0 and h2 < 0.2 then return "Canyon" end

    if h >= 7.0 then
        if regionNoise < -0.55 then return "GabbroMountains" end
        if regionNoise < -0.15 then return "GraniteMountains" end
        if regionNoise < 0.2 then return "PorphyryRidges" end
        if regionNoise < 0.55 then return "RhyoliteHighlands" end
        if regionNoise < 0.78 then return "LimestoneKarst" end
        return "Highlands"
    end

    if h < 7.0 then
        if t < -0.2 then return "Tundra" end
        if t > 0.45 and h2 > 0.55 then return "Rainforest" end
        if t <= 0.45 and h2 >= 0.2 and h2 < 0.35 then return "Steppe" end
        if t > 0.25 and h2 < 0.45 then return "Savanna" end
        if h2 > 0.60 then return "Forest" end
        if h2 > 0.35 then return "Grassland" end
        if h2 < 0.2 then
            if regionNoise > 0.45 then return "DarkRock" end
            return "RockyLand"
        end
        return "Plains"
    end

    return "Highlands"
end

local function getFractalNoise(x, z, octaves, persistence, scale)
    local total = 0
    local frequency = scale
    local amplitude = 1
    local maxValue = 0
    for i = 1, octaves do
        total = total + perlin(x * frequency, z * frequency) * amplitude
        maxValue = maxValue + amplitude
        amplitude = amplitude * persistence
        frequency = frequency * 2
    end
    return total / maxValue
end

local function getBiomeNoise(x, z)
    return
        perlin(x * C_BIOME_SCALE, z * C_BIOME_SCALE),
        perlin(x * C_BIOME_SCALE * 0.6, z * C_BIOME_SCALE * 0.6 + 200),
        perlin(x * C_BIOME_SCALE * 1.2 + 400, z * C_BIOME_SCALE * 1.2 + 400),
        perlin(x * C_VOLCANO_NOISE_SCALE + 1000, z * C_VOLCANO_NOISE_SCALE + 1000)
end

local function generateIslands(width, depth)
    local area = max(1, width * depth)
    local count = floor(area * Map.config.islandDensity)
    count = max(Map.config.minIslands, min(Map.config.maxIslands, count))

    local islands = {}
    local padX = min(5, floor(width * 0.1))
    local padZ = min(5, floor(depth * 0.1))

    for i = 1, count do
        local radius = random(3, 11)
        local isAtoll = random() < Map.config.atollChance and radius >= 5
        local chainOffset = (i % 4 == 0) and random(-6, 6) or 0
        local cx = random(padX, max(padX, width - padX))
        local cz = random(padZ, max(padZ, depth - padZ))

        islands[i] = {
            cx = min(width, max(0, cx + chainOffset)),
            cz = min(depth, max(0, cz + chainOffset)),
            radius = radius,
            radiusSq = radius * radius,
            height = isAtoll and random(2, 4) or random(3, 9),
            isAtoll = isAtoll,
            craterRadius = radius * 0.42,
        }
    end
    return islands
end

local function resolveTexture(materials, biomeID, biomeDef, texName)
    if biomeDef and biomeDef.material and materials[biomeDef.material] then
        return biomeDef.material
    end
    if materials[texName] then
        return texName
    end
    if biomeID == "CoralReef" or biomeID == "Atoll" then
        return materials.sandNormal and "sandNormal" or "waterMedium"
    end
    if biomeID == "Marsh" then
        return materials.grassRainforest and "grassRainforest" or "grassNormal"
    end
    if biomeID == "Mesa" then
        return materials.shale and "shale" or "stone"
    end
    return "grassNormal"
end

function Map.createBaseplate(width, depth, seed, formatType, materials, Placements)
    formatType = formatType or "normal"
    materials = materials or {}
    setSeed(seed)
    refreshModBiomeOrder()

    local ox, oz = Map.seedOffsetX, Map.seedOffsetZ
    local nx, nz = width + 1, depth + 1
    local totalPoints = nx * nz
    local heights_buf = {}
    local atollMask_buf = {}
    local riverBank_buf = {}

    local function h_index(x, z) return x * nz + z end
    local function set_h(x, z, v) heights_buf[h_index(x, z)] = v end
    local function get_h(x, z)
        if x < 0 or x >= nx or z < 0 or z >= nz then return 0 end
        return heights_buf[h_index(x, z)]
    end

    if formatType == "flat" then
        for z = 0, depth do
            for x = 0, width do
                local idx = h_index(x, z)
                heights_buf[idx] = 2 + Map.heightOffset
                atollMask_buf[idx] = 0
                riverBank_buf[idx] = 0
            end
        end
    else
        local islands = generateIslands(width, depth)
        local volcanoes = {}
        local vCount = max(1, floor((width * depth) / 14000))
        for i = 1, vCount do
            volcanoes[i] = {
                x = random(floor(width * 0.15), floor(width * 0.85)),
                z = random(floor(depth * 0.15), floor(depth * 0.85)),
                radius = random(10, 22),
                height = random(10, 18),
            }
        end

        for z = 0, depth do
            for x = 0, width do
                local pIdx = h_index(x, z)
                local base = getFractalNoise(x + ox, z + oz, 3, 0.5, C_SCALE) * 8
                local continentalness = getFractalNoise(x + ox, z + oz, 4, 0.55, C_CONTINENTALNESS)
                local erosion = getFractalNoise(x + ox + 2000, z + oz + 2000, 4, 0.5, C_EROSION)
                local peaks = getFractalNoise(x + ox + 4000, z + oz + 4000, 5, 0.45, C_PEAKS)
                local valley = getFractalNoise(x + ox + 6000, z + oz + 6000, 3, 0.5, C_VALLEY)

                local dx, dz = (x / max(1, width)) - 0.5, (z / max(1, depth)) - 0.5
                local dist = sqrt(dx * dx + dz * dz) * 2
                local mask = max(0, 1.2 - dist ^ 1.5)
                local h = (base - 2) * mask
                local isAtoll = 0
                for i = 1, #islands do
                    local isl = islands[i]
                    local ix, iz = x - isl.cx, z - isl.cz
                    local distSq = ix * ix + iz * iz
                    if distSq < isl.radiusSq then
                        local d = sqrt(distSq)
                        local t = 1 - (d / isl.radius)
                        if isl.isAtoll then
                            local rim = sin(min(1, d / isl.radius) * m.pi)
                            h = max(h, Map.config.seaLevel - 0.6 + isl.height * (rim ^ 1.6))
                            if rim > 0.35 then isAtoll = 1 end
                        else
                            h = h + isl.height * (t ^ 1.25)
                        end
                    end
                end
                atollMask_buf[pIdx] = isAtoll
                local volcanoNoise = perlin((x + ox) * C_VOLCANO_H_NOISE, (z + oz) * C_VOLCANO_H_NOISE)
                if volcanoNoise > 0.95 then
                    h = h + 6 + (volcanoNoise - 0.95) * 10
                end
                for i = 1, #volcanoes do
                    local v = volcanoes[i]
                    local d = sqrt((x - v.x) ^ 2 + (z - v.z) ^ 2)
                    if d < v.radius then
                        local norm = d / v.radius
                        local cone = (1 - smoothstep(0, 1, norm)) * v.height
                        local crater = (1 - smoothstep(0, 0.22, norm)) * (v.height * 0.45)
                        h = h + max(0, cone - crater)
                    end
                end
                local river = abs(getFractalNoise(x + ox + 9000, z + oz + 9000, 4, 0.5, C_RIVER))
                local isRiverBank = 0
                if river < Map.config.riverWidth then
                    local factor = 1 - (river / Map.config.riverWidth)
                    h = h - (4.2 * factor)
                    if river > Map.config.riverWidth * 0.65 then
                        isRiverBank = 1
                    end
                end
                riverBank_buf[pIdx] = isRiverBank
                local lakeNoise = getFractalNoise(x + ox + 12000, z + oz + 12000, 3, 0.5, C_LAKE)
                if lakeNoise > 0.68 and erosion > 0.65 and continentalness > 0.45 then
                    h = min(h, 1.6)
                end
                local mountainNoise = getFractalNoise(x + ox + 15000, z + oz + 15000, 5, 0.5, C_MOUNTAINS)
                if mountainNoise > 0.45 then
                    local strength = ((mountainNoise - 0.45) / 0.55) ^ 2
                    h = h + strength * 18 + max(0, peaks) * 3.5 * strength
                end
                local cliff = perlin((x + ox) * C_CLIFF + 900, (z + oz) * C_CLIFF + 900)
                if cliff > 0.7 then
                    h = floor(h + 0.5)
                end
                local plateau = getFractalNoise(x + ox + 18000, z + oz + 18000, 4, 0.5, C_PLATEAU)
                if plateau > 0.65 then
                    h = floor(max(h, 10))
                end

                h = h + Map.heightOffset + (valley * 0.6)
                local ctx = {x = x, z = z, height = h}
                for _, layer in ipairs(ModAPI.terrainLayers) do
                    layer(ctx)
                end
                heights_buf[pIdx] = ctx.height
            end
        end
    end

    Map.baseplateTiles = {}
    Map.tileGrid = {}
    local tileChunks = {}
    local idx = 1

    for z = 0, depth - 1 do
        for x = 0, width - 1 do
            Map.tileGrid[x] = Map.tileGrid[x] or {}

            local h1, h2 = get_h(x, z), get_h(x + 1, z)
            local h3, h4 = get_h(x + 1, z + 1), get_h(x, z + 1)
            local avgH = (h1 + h2 + h3 + h4) * 0.25

            local isAtoll = (atollMask_buf[h_index(x, z)] == 1)
            local isRiverBank = (riverBank_buf[h_index(x, z)] == 1)

            local regionNoise, tNoise, hNoise, vNoise = getBiomeNoise(x + ox, z + oz)
            local biomeID = Map.determineBiome(avgH, tNoise, hNoise, vNoise, x, z, isAtoll, isRiverBank, regionNoise)
            local biomeDef = ModAPI.biomes[biomeID]

            local texName = resolveTexture(materials, biomeID, biomeDef, Map.biomeToTexture[biomeID] or "grassNormal")
            local detailNoise = perlin((x + ox) * 0.4, (z + oz) * 0.4)
            if biomeID == "Beach" and detailNoise > 0.4 and materials.gravel then
                texName = "gravel"
            end

            local isLava = false
            if biomeID == "Volcanic" and vNoise > 0.965 then
                isLava = true
                if materials.lava then texName = "lava" end
            end

            local tile = {
                {x, h1, z}, {x + 1, h2, z}, {x + 1, h3, z + 1}, {x, h4, z + 1},
                x = x, z = z, y = avgH, height = avgH, curHeight = avgH,
                biome = biomeID,
                isAtoll = isAtoll,
                isRiverBank = isRiverBank,
                textureName = texName,
                texture = nil,
                chunkX = Map.getChunkCoord(x),
                chunkZ = Map.getChunkCoord(z),
                needsMesh = true,
                isLava = isLava,
                subsurface = Map.buildSubsurface(biomeID, biomeDef),
            }
            tile.texture = materials[tile.textureName] or materials.grassNormal

            Map.baseplateTiles[idx] = tile
            Map.tileGrid[x][z] = tile
            local ck = tile.chunkX .. ":" .. tile.chunkZ
            tileChunks[ck] = tileChunks[ck] or {}
            table.insert(tileChunks[ck], idx)
            ModAPI.runHooks("onTileGenerate", tile)

            idx = idx + 1
        end
    end
    Map.baseplateTiles._tileChunks = tileChunks
    if Placements then Placements.baseTiles = Map.baseplateTiles end
    Map.heights = {}
end

function Map.getTileAt(x, z)
    x, z = floor(x), floor(z)
    if x < 0 or z < 0 then return nil end
    local col = Map.tileGrid[x]
    return col and col[z]
end

function Map.getSafeSpawnY(x, z)
    local tile = Map.getTileAt(x, z)
    if not tile then return 5 end
    return (tile.curHeight or tile.height or 0) + 1.5
end

function Map.regenerateMap(w, d, seed, materials, Placements)
    setSeed(seed)
    Map.createBaseplate(w, d, seed, "normal", materials, Placements)
end

return Map