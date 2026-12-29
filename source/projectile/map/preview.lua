local love = require("love")
local lg = love.graphics
local Preview = {}

local floor, abs = math.floor, math.abs
local leSize = 14
local maxCachedPreviews = 3
local worldPreviewCache = {}
local previewCamera
local cacheClock = 0

function Preview:configure(config)
	self.mapsave = config.mapsave
	self.camera = config.camera
	self.verts = config.verts
	self.materials = config.materials
end

function Preview:clearCache()
	for name, preview in pairs(worldPreviewCache) do
		if preview.canvas then preview.canvas:release() end
		worldPreviewCache[name] = nil
	end
	cacheClock = 0
end

function Preview:get(name)
	local cached = worldPreviewCache[name]
	if cached then
		cacheClock = cacheClock + 1
		cached.lastUsed = cacheClock
		return cached
	end

	local loaded, tileGrid, _, centerX, centerZ = self.mapsave.loadPreview(self.materials, name, leSize)
	if not loaded or #loaded == 0 then return nil end
	local minX, maxX, minY, maxY, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, tile in ipairs(loaded) do
		for i = 1, 4 do
			local vertex = tile[i]
			minX, maxX = math.min(minX, vertex[1]), math.max(maxX, vertex[1])
			minY, maxY = math.min(minY, vertex[2]), math.max(maxY, vertex[2])
			minZ, maxZ = math.min(minZ, vertex[3]), math.max(maxZ, vertex[3])
		end
	end

	minY = math.min(minY, 0)
	centerX, centerZ = centerX or (minX + maxX) * 0.5, centerZ or (minZ + maxZ) * 0.5
	local centerY = (minY + maxY) * 0.5
	local radiusX = math.max(abs(minX - centerX), abs(maxX - centerX))
	local radiusY = math.max(abs(minY - centerY), abs(maxY - centerY))
	local radiusZ = math.max(abs(minZ - centerZ), abs(maxZ - centerZ))
	local preview = {
		tiles = loaded,
		tileGrid = tileGrid,
		centerX = centerX,
		centerY = centerY,
		centerZ = centerZ,
		radius = math.sqrt(radiusX * radiusX + radiusY * radiusY + radiusZ * radiusZ),
	}
	cacheClock = cacheClock + 1
	preview.lastUsed = cacheClock
	worldPreviewCache[name] = preview

	local cacheCount, oldestName, oldestUsed = 0, nil, math.huge
	for cachedName, entry in pairs(worldPreviewCache) do
		cacheCount = cacheCount + 1
		if cachedName ~= name and entry.lastUsed < oldestUsed then
			oldestName, oldestUsed = cachedName, entry.lastUsed
		end
	end
	if cacheCount > maxCachedPreviews and oldestName then
		local oldest = worldPreviewCache[oldestName]
		if oldest.canvas then oldest.canvas:release() end
		worldPreviewCache[oldestName] = nil
	end

	return preview
end

function Preview:draw(name, x, y, width, height)
	local preview = self:get(name)
	if not preview or #preview.tiles == 0 then return end
	width, height = floor(width), floor(height)
	if not preview.canvas or preview.canvas:getWidth() ~= width or preview.canvas:getHeight() ~= height then
		if preview.canvas then preview.canvas:release() end
		preview.canvas = lg.newCanvas(width, height)
		preview.canvas:setFilter("nearest", "nearest")

		previewCamera = previewCamera or setmetatable({}, {__index = self.camera})
		previewCamera.screenW, previewCamera.screenH = width, height
		local yaw, pitch = math.rad(25), math.rad(-45)
		previewCamera.yaw, previewCamera.pitch, previewCamera.zoom = yaw, pitch, 1.2
		local halfFovV = math.atan(math.tan(math.rad(previewCamera.fov) * 0.5) / previewCamera.zoom)
		local halfFovH = math.atan(math.tan(halfFovV) * width / height)
		local halfFov = math.min(halfFovV, halfFovH)
		local distance = math.max(1, preview.radius / math.sin(halfFov) * 1.1)
		previewCamera.x = preview.centerX - math.sin(yaw) * math.cos(pitch) * distance
		previewCamera.y = preview.centerY - math.sin(pitch) * distance
		previewCamera.z = preview.centerZ - math.cos(yaw) * math.cos(pitch) * distance
		previewCamera:updateProjectionConstants(width, height)

		local quads = self.verts.generate(preview.tiles, previewCamera, 1000000, preview.tileGrid, self.materials)
		local transparent, transparentCount, terrainBatches, terrainBatchCount = self.verts.buildBatches(quads, self.materials.stone)
		lg.push("all")
		lg.setCanvas({preview.canvas, depthstencil = true})
		lg.setScissor(0, 0, width, height)
		lg.clear(0, 0, 0, 0)
		lg.setDepthMode("lequal", true)
		lg.setColor(1, 1, 1, 1)
		for i = 1, terrainBatchCount do self.verts.drawTerrainMesh(terrainBatches[i].mesh) end
		for i = 1, transparentCount do
			if transparent[i].mesh then
				local uv = transparent[i].uvOffset
				self.verts.drawWaterMesh(transparent[i].mesh, uv.u, uv.v)
			end
		end
		lg.setCanvas()
		lg.pop()
	end
	lg.setColor(1, 1, 1, 1)
	lg.draw(preview.canvas, x, y)
end

return Preview