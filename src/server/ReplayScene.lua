-- Keep scene payloads out of the case queue and its atomic decision updates.
local Scene={}
local http=game:GetService("HttpService")
local codec=game:GetService("EncodingService")
local algo=Enum.CompressionAlgorithm.Zstd
local archive=not game:GetService("RunService"):IsStudio() and game:GetService("MemoryStoreService"):GetHashMap("ReviewScene1")
local V=Vector3.new
local function color(c)
	return c:ToHex()
end
local function position(f) return V(f[2],f[3],f[4]) end

local function witnesses(frames,start,others)
	local tracks={}
	for source,s in others do
		local points,nearest={},math.huge
		local j=1
		for i,f in frames do
			local t=start+f[1]-s.joined
			while s.frames[j+1] and s.frames[j+1][1]<=t+0.11 do j+=1 end
			local g=s.frames[j]
			if g and math.abs(g[1]-t)<0.12 then
				local d=(position(f)-position(g)).Magnitude
				if d<=72 then
					nearest=math.min(nearest,d)
					table.insert(points,{i,g[2],g[3],g[4],g[15],g[7],g[13],j})
				end
			end
		end
		if #points>0 then table.insert(tracks,{name=s.name,uid=s.uid,points=points,d=nearest,source=source}) end
	end
	table.sort(tracks,function(a,b) return a.d<b.d end)
	while #tracks>6 do table.remove(tracks) end
	return tracks
end

-- Sample actual terrain including cave roofs. Merge contiguous vertical spans.
local function terrain(scene,base,seen)
	local low=base-V(24,20,24)
	local mats,fill=workspace.Terrain:ReadVoxels(Region3.new(low,base+V(24,16,24)),4)
	for x=1,12 do
		for z=1,12 do
			local bottom,material
			for y=1,10 do
				local pos=low+V(x-1,y-1,z-1)*4
				local m=if y<=9 and not seen[pos] and fill[x][y][z]>0.12 then mats[x][y][z] else nil
				if m~=material then
					if material then
						local h=pos.Y-bottom-4+4*fill[x][y-1][z]
						local key=material.Name
						scene.colors[key]=scene.colors[key] or color(if key=="Water" then workspace.Terrain.WaterColor else workspace.Terrain:GetMaterialColor(material))
						table.insert(scene.ground,{pos.X+2,bottom+h/2,pos.Z+2,h,key})
						if #scene.ground>=1500 then scene.partial=true return end
					end
					bottom,material=pos.Y,m
				end
				if m then seen[pos]=true end
			end
		end
	end
end
local function round(n) return math.round(n*100)/100 end
function Scene.capture(frames,start,others)
	local scene={tracks=witnesses(frames,start,others),parts={},ground={},colors={}}
	local seen,found,centers={},{},{}
	local params=OverlapParams.new()
	params.MaxParts=400
	for i=#frames,1,-1 do
		local pos=position(frames[i])
		local near=false
		for _,c in centers do if (pos-c).Magnitude<19 then near=true break end end
		if near then continue end
		if #centers>=14 then scene.partial=true break end
		local center=(pos/4):Floor()*4
		table.insert(centers,center)
		if #scene.ground<1500 then terrain(scene,center,seen) end
		local parts=workspace:GetPartBoundsInBox(CFrame.new(center),V(48,36,48),params)
		if #parts==400 then scene.partial=true end
		for _,p in parts do
			if not p.Anchored or p.Transparency>=1 or p:IsA("Terrain") then continue end
			local model=p:FindFirstAncestorOfClass("Model")
			if model and model:FindFirstChildOfClass("Humanoid") then continue end
			local d=(p:GetClosestPointOnSurface(pos)-pos).Magnitude
			found[p]=math.min(found[p] or math.huge,d)
		end
	end
	local ordered={}
	for p in found do table.insert(ordered,p) end
	table.sort(ordered,function(a,b) return found[a]<found[b] end)
	for i,p in ordered do
		if i>320 then scene.partial=true break end
		local x,y,z=p.CFrame:ToOrientation()
		local a,b=p.Position,p.Size
		local shape=if p:IsA("Part") then p.Shape.Name elseif p:IsA("WedgePart") then "Wedge" else "Block"
		table.insert(scene.parts,{round(a.X),round(a.Y),round(a.Z),round(b.X),round(b.Y),round(b.Z),
			round(x),round(y),round(z),color(p.Color),p.Material.Name,shape,round(p.Transparency)})
	end
	return scene
end

-- Compressed ASCII chunks leave room for MemoryStore serialization overhead.
function Scene.save(c,scene,ttl)
	local data=buffer.tostring(codec:Base64Encode(codec:CompressBuffer(buffer.fromstring(http:JSONEncode(scene)),algo)))
	local count=math.ceil(#data/28000)
	if count>6 then return end
	for i=1,count do archive:SetAsync(c.id.."/"..i,data:sub((i-1)*28000+1,i*28000),ttl) end
	c.sceneChunks=count
end
function Scene.read(c)
	if not c.sceneChunks then return end
	local chunks={}
	for i=1,c.sceneChunks do
		chunks[i]=archive:GetAsync(c.id.."/"..i)
		if not chunks[i] then return end
	end
	return http:JSONDecode(buffer.tostring(codec:DecompressBuffer(codec:Base64Decode(buffer.fromstring(table.concat(chunks))),algo)))
end
return Scene
