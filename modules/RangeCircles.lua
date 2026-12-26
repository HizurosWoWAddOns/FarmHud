
local addon,ns = ...;
local L = ns.L;
local cos, sin, floor, pi = math.cos, math.sin, math.floor, math.pi;

if ns.IsForever() then
	return
end

--[[
note: could be hide on indoor?

C_Minimap.GetViewRadius()

]]
local maxYards = 40/0.2047; -- calculate from 40 yards to max from percentage value of the heal circle; 195 yards
local hcScale = 0.2047; -- heal circle (40 yards)
local gcScale = {
	0.45, -- gathercircle default size.
	0.60, -- gathercircle increased 1th time (since dragonflight or with tww? i don't saw it while dragonflight).
		  -- (continent id 1978)
	0.80, -- gathercircle increased 2th time.
		  -- (continent id 2274 and higher/later)
}
local gcScaleByMapID = {
	--[2393] = 0.8, -- silvermoon city
	--[2395] = 0.6, -- eversong forest
	--[2437] = 0.6, -- Zul'Aman
	--[2413] = 0.6, -- harandar
	--[2405] = 0.6, -- voidstorm
}
local minimap_size = {
	indoor = {
		-- scale 0, 1.25, 5/3, 2.5, 3.75, 6
		[0]=300, 240, 180, 120, 80, 50,
	},
	outdoor = {
		-- scale 0, 7/6, 1.4, 1,75, 7/3, 3.5
		[0] = 466+2/3, 400, 333+1/3, 266+2/6, 200, 133+1/3,
	},
}

local updateOptions
local module = {
	dbDefaults = {
		-- { <name|string>, <visible|bool>, <color|table>, <scale|int>, <thickness|int>, <lineScale|int>, <onMinimap|bool>
		{"GatherCircle",true,{0,1,0,0.35},false,2,1,true}, -- default circle
		{"HealCircle",true,{0,.7,1,0.35},false,2,1,true}, -- default circle
		{false,true,{1,1,1,0.5},0.5,2,1,false}, -- custom circle
	},
	events = {},
	OnShow = {frame="FarmHudRangeCircles",func="Update"},
	OnHide = {frame="FarmHudRangeCircles",func="Update"},
	Update = {frame="FarmHudRangeCircles",func="Update"},
	OnLoad = nil,
	OnSetScale = nil,
	AddOptions = nil,
}

local function updateZoomRadius()
	local indoors = IsIndoors() and "indoor" or "outdoor"
	local zoom = Minimap:GetZoom()
	local minimapRadius
	if C_Minimap.GetViewRadius then
		minimapRadius = C_Minimap.GetViewRadius()
	else
		minimapRadius = minimap_size[indoors][zoom]
	end
	return minimapRadius
end

local function GetRadiusAndSteps(self)
	-- radius is higher than screen size because the RangeCircles frame is scaled down to 25% to get a smoother line.
	local diameter = FarmHudRangeCircles:GetHeight();
	local radius = diameter/2*self.info.scale;

	-- calculate the number of lines to create the circle
	local Steps = floor(360/2*self.info.scale)
	local s = 48;
	Steps = (Steps<32 and 32) or (Steps<s and s) or floor(Steps/s)*s;
	local step = pi * 2 / Steps;

	return radius, Steps, step;
end

local function CircleUpdateDraw(self,force)
	-- create line pools
	if not self.linePool then
		self.linePool={};
		self.linePoolUnused={};
	end

	if self.info.lineScale==nil then
		self.info.lineScale = 1;
	end
	local radius, Steps, step = GetRadiusAndSteps(self)
	local half_step = step*self.info.lineScale/2;

	-- check to update part of line
	local updateLine,updateThickness,updateColor = force or false,force or false,force or false;
	if self.linePool[1] then
		local line = self.linePool[1];
		if line.info.radius~=radius or line.info.scale~=self.info.scale or line.info.steps~=Steps or line.info.lineScale~=self.info.lineScale then
			updateLine = true;
		end
		if line.info.thickness~=self.info.thickness then
			updateThickness = true;
		end
		local c = self.info.color;
		if line.info.r~=c[1] or line.info.g~=c[2] or line.info.b~=c[3] or line.info.a~=c[4] then
			updateColor = true;
		end
	else
		updateLine,updateThickness,updateColor = true,true,true;
	end

	if not updateLine and not updateThickness and not updateColor and #self.linePool==Steps then
		return;
	end

	-- flag all lines as dirty; used later to hide unused lines
	for i=1, #self.linePool do
		self.linePool[i].dirty=true;
	end

	local c = self.info.color;
	for i=0, Steps-1 do
		local lineIndex = i+1;
		local angle = i*step;
		-- get current line
		local forceUpdate,circleLine = false,self.linePool[lineIndex];
		if not circleLine and #self.linePoolUnused>0 then
			circleLine = tremove(self.linePoolUnused,1);
			tinsert(self.linePool,circleLine);
			forceUpdate = true;
		elseif not circleLine then
			-- create new line
			circleLine = self:CreateLine();
			circleLine.info = {}
			tinsert(self.linePool,circleLine)
			forceUpdate = true;
		end
		-- check line is hidden (created but unused line)
		if circleLine and not circleLine:IsShown() then
			forceUpdate = true;
		end
		-- update circle line position
		if updateLine or forceUpdate then
			circleLine:SetStartPoint("CENTER", self, radius*cos(angle-half_step), radius*sin(angle-half_step));
			circleLine:SetEndPoint(  "CENTER", self, radius*cos(angle+half_step), radius*sin(angle+half_step));
			circleLine:Show();
			circleLine.info.radius = radius;
			circleLine.info.steps = Steps;
			circleLine.info.scale = self.info.scale;
			circleLine.info.lineScale = self.info.lineScale;
		end
		-- update line thickness
		if updateThickness or forceUpdate then
			-- the line is 4 times thicker than visible because the parent frame is scaled down to 25% to get a smoother line.
			circleLine:SetThickness(self.info.thickness)
			circleLine.info.thickness = self.info.thickness;
		end
		-- update color of circle
		if updateColor or forceUpdate then
			circleLine:SetColorTexture(c[1],c[2],c[3],c[4]);
			circleLine.info.r, circleLine.info.g, circleLine.info.b, circleLine.info.a = c[1], c[2], c[3], c[4];
		end
		circleLine.dirty=nil;
	end

	-- hide not used lines
	for i=#self.linePool, 1, -1 do
		local line = self.linePool[i];
		if line.dirty==true then
			line:Hide();
			wipe(line.info)
			line.dirty=nil;
			tinsert(self.linePoolUnused,tremove(self.linePool,i))
		end
	end
end

--[[
function CircleUpdatePos()
	local rotateMiniMap = C_CVar.GetCVarBool("rotateMinimap");
	local facing = rotateMiniMap and GetPlayerFacing() or 0;
	if self.info.facing == facing then
		return;
	end
	local radius, Steps, step = GetRadiusAndSteps(self)
	for i=0, Steps-1 do
		local lineIndex = i+1;
		local angle = i*step-facing;
		-- get current line
		local circleLine = self.linePool[lineIndex];
		local half_step = step*self.info.lineScale/2;
		circleLine:SetStartPoint("CENTER", self, radius*math.cos(angle-half_step), radius*math.sin(angle-half_step));
		circleLine:SetEndPoint(  "CENTER", self, radius*math.cos(angle+half_step), radius*math.sin(angle+half_step));
	end
end
--]]

local function CreateCircleFrame(parent)
	local circle = CreateFrame("Frame",nil,parent)
	circle:SetSize(.1,.1)
	circle:SetPoint("CENTER")
	circle.UpdateDraw = CircleUpdateDraw
	circle.info = {
		label = "dummy",
		steps = 48,
		color = {1,1,1,.3},
		scale = .5,
		lineScale = 1,
		thickness = 1,
	}
	return circle
end

local function UpdateCircle(parent,circleType,index,force)
	local label,scale,show,color,circle,thick,lineScale,onMinimap,_
	if circleType=="default" then
		label,show,color,_,thick,lineScale,onMinimap = unpack(FarmHudDB.defaultCircles[index]);
		if index==1 then
			local currentContinent = ns.GetContinentID() or 0;
			scale = gcScale[1];
			--[[if gcScaleByMapID[currentMap] then -- pre df
				scale = gcScaleByMapID[currentMap];
			else--]] if currentContinent==1978 then -- df
				scale = gcScale[2];
			elseif currentContinent>=2274 and currentContinent<=2393 then -- tww & silvermoon city
				scale = gcScale[3];
			elseif currentContinent>2393 then
				scale = gcScale[2];
			end
		elseif index==2 then
			scale = hcScale;
		end
		if parent.CirclesDefault[index]==nil then
			parent.CirclesDefault[index] = CreateCircleFrame(parent)
		end
		circle = parent.CirclesDefault[index];
	elseif circleType=="custom" then
		label,show,color,scale,thick,lineScale,onMinimap = unpack(FarmHudDB.rangeCircles[index]);
		if parent.CirclesCustom[index]==nil then
			if #parent.CirclesCustomUnused>0 then
				tinsert(parent.CirclesCustom,tremove(parent.CirclesCustomUnused,1));
			else
				parent.CirclesCustom[index] = CreateCircleFrame(parent)
			end
		end
		circle = parent.CirclesCustom[index];
	end
	local cParent = parent.currentParent
	if cParent=="Minimap" and lineScale==1 then
		lineScale=2; -- too small on minimap
	end
	local info = circle.info;
	if not info then
		info = {};
		circle.info = info;
	end
	info.type = circleType;
	info.index = index;
	info.label = label;
	info.scale = scale;
	info.lineScale = lineScale;
	info.color = color;
	info.thickness = thick or 1;
	info.onMinimap = onMinimap;

	circle:UpdateDraw(force);
	circle:SetShown((cParent=="Minimap" and onMinimap) or (cParent=="FarmHud" and show));
	circle.dirty = nil
end

local function opt(info,value,...)
	local key = info[#info];
	local circleType,circleIndex = info[#info-1]:match("^(.+)_(%d+)$"); circleIndex=tonumber(circleIndex);
	local keyIndex = { CircleName=1, CircleShow=2, CircleColor=3, CircleYards=4, CircleLineThickness=5, CircleLineScale=6, CircleMinimap=7 };
	local tbl = FarmHudDB[circleType=="default" and "defaultCircles" or "rangeCircles"];

	if value~=nil then -- set
		if (...) then
			value = {value,...}
		end
		if keyIndex[key]==4 then
			value = value/maxYards; -- yards to scaling for internal use
		end
		tbl[circleIndex][keyIndex[key]] = value;
		updateOptions()
		FarmHudRangeCircles:Update()
		return
	end

	local result = tbl[circleIndex][keyIndex[key]];
	local defCircle = module.dbDefaults[circleType~="default" and 3 or circleIndex];

	if circleType and circleIndex and #tbl[circleIndex]~=#defCircle then
		-- different table size; add missing values
		for i=1, #defCircle do
			if tbl[circleIndex][i]==nil then
				tbl[circleIndex][i] = defCircle[i];
			end
		end
	end

	if keyIndex[key]==4 then
		result = result*maxYards; -- scaling to yards for user expectation
	end
	if type(result)=="table" then
		return unpack(result)
	end

	return result
end

local function func(info)
	local circleType,circleIndex = info[#info-1]:match("^(.+)_(%d+)$"); circleIndex=tonumber(circleIndex);
	if circleType=="circle" and info[#info]=="CircleDelete" and circleIndex and FarmHudDB.rangeCircles[circleIndex] then
		tremove(FarmHudDB.rangeCircles,circleIndex)
	elseif circleType=="default" and info[#info]=="CircleResetColor" then
		FarmHudDB.defaultCircles[circleIndex][3] = CopyTable(module.dbDefaults[circleIndex][3])
	end
	updateOptions();
	FarmHudRangeCircles:Update();
end

local options = {
	rangeCircles = {
		type = "group",
		name = L["RangeCircles"],
		args = {
			welcome = {
				type = "description", fontSize = "large", order = 1,
				name = "|cffffcc00"..L["RangeCirclesWelcome"].."|r"
			},
			desc = {
				type = "description", fontSize = "medium", order = 2,
				name = L["RangeCirclesDesc"]
			},
			defaultCirclesHeader = {
				type="header", order = 3,
				name=DEFAULT, --L["RangeCirclesDefault"]
			},
			gatherCircleInfo = {
				type = "description", fontSize = "medium", order = 4,
				name = function()
					local text,i,br = {},1,true
					while rawget(L,"RangeCircle_GC_Info"..i) do
						local txt = L["RangeCircle_GC_Info"..i]
						if i>1 and br then
							txt = "|n"..txt
						end
						if txt:match(":$") then
							txt = "|cffffcc00"..txt.."|r"
							br = false
						else
							br = true
						end
						tinsert(text,txt)
						i=i+1
					end
					return table.concat(text,"|n")
				end
			},
			defaultCircles = {
				type = "group", order = 5, inline = true,
				name = "",
				get = opt,
				set = opt,
				func = func,
				args = {}
			},
			customCirclesHeader = {
				type="header", order = 6,
				name=CHANNEL_CATEGORY_CUSTOM or VIDEO_QUALITY_LABEL6, --L["RangeCirclesCustom"]
			},
			customCircleInfo = {
				type = "description", fontSize = "medium", order = 7,
				name = L["RangeCircle_CC_Info"]
			},
			add_circle = {
				type = "execute", order = 8,
				name = ADD,
			},
			customCircles = {
				type = "group", order = 9, inline = true,
				name = "",
				get = opt,
				set = opt,
				func = func,
				args = {}
			}
		}
	}
}

local defaultCircleTpl = {
	type = "group", order = 0, inline=true,
	name = "",
	args = {
		CircleShow = {
			type = "toggle", order = 1,
			name = SHOW, desc = L["RangeCircleShowDesc"]
		},
		CircleMinimap = {
			type = "toggle", order = 2,
			name =  MINIMAP_LABEL --[[ L["RangeCircleShowOnMinimap"] ]], desc = L["RangeCircleShowOnMinimapDesc"]
		},
		--
		CircleColor = {
			type = "color", order = 3,
			name = COLOR, desc = L["RangeCircleColorDesc"],
			hasAlpha = true
		},
		CircleResetColor = {
			type = "execute", order = 4,
			name = L["ResetColor"], --desc = L["ResetColorDesc"]
		},
		--
		CircleLineThickness = {
			type = "range", order = 5, width = "double",
			name = L["RangeCircleLineThickness"], desc=L["RangeCircleLineThicknessDesc"],
			min=1, max=15, step=1,
		},
		--
		-- CircleLineScale = {
		-- 	type = "range", order = 6, hidden=true,
		-- 	name = L["RangeCircleLineScale"], desc = L["RangeCircleLineScaleDesc"],
		-- 	min=0.1, max=1, step=0.1, isPercent=true
		-- },
	}
}

local customCircleTpl = {
	type = "group", order = 0, inline=true,
	name = "",
	args = {
		CircleShow = CopyTable(defaultCircleTpl.args.CircleShow), -- order 1
		CircleMinimap = CopyTable(defaultCircleTpl.args.CircleMinimap), -- order 2
		--
		CircleColor = CopyTable(defaultCircleTpl.args.CircleColor), -- order 3
		CircleName = {
			type = "input", order = 4,
			name = NAME, desc = L["RangeCircleNameDesc"]
		},
		--
		CircleLineThickness = CopyTable(defaultCircleTpl.args.CircleLineThickness), -- order 5
		--
		CircleYards = {
			type = "range", order = 6, width = "double",
			name = L["Range"], desc = L["RangeCircleYardsDesc"],
			min=5, max=floor(maxYards), step=1
		},
		--
		--CircleLineScale = CopyTable(defaultCircleTpl.args.CircleLineScale), -- order 7
		--
		hidden_separator = {
			type = "description", order=-2, width="full", fontSize="large",
			name = " "
		},
		--
		CircleDelete = {
			type = "execute", order = -1,
			name = DELETE, desc = L["RangeCircleDeleteDesc"]
		},
	}
}

function updateOptions(oPrefix,oTbl,dbTbl,tpl)
	if not oTbl then
		if #options.rangeCircles.args.defaultCircles==0 then
			if FarmHudDB.defaultCircles==nil then
				ns:debugPrint("defaultCircles nil")
			end
			updateOptions(
				"default",
				options.rangeCircles.args.defaultCircles,
				FarmHudDB.defaultCircles,
				defaultCircleTpl
			)
		end
		if FarmHudDB.rangeCircles==nil then
			ns:debugPrint("rangeCircles nil")
		end
		updateOptions(
			"circle",
			options.rangeCircles.args.customCircles,
			FarmHudDB.rangeCircles,
			customCircleTpl
		)
		return;
	end
	wipe(oTbl.args);
	for i,v in ipairs(dbTbl) do
		oTbl.args[oPrefix.."_"..i] = CopyTable(tpl);
		oTbl.args[oPrefix.."_"..i].name = --[[ oPrefix=="default" and ]] "|cff00aaff"..(L[v[1]] or v[1]).."|r";
		oTbl.args[oPrefix.."_"..i].order = i + (oPrefix=="default" and 0 or 20);
	end
end

function options.rangeCircles.args.add_circle.func(info)
	local n = #FarmHudDB.rangeCircles + 1;
	local tmp = CopyTable(module.dbDefaults[3]); -- custom
	tmp[1] = (SELF_HIGHLIGHT_MODE_CIRCLE or L["Circle"]).." "..n;
	tinsert(FarmHudDB.rangeCircles,tmp)
	updateOptions();
	FarmHudRangeCircles:Update();
end

function module.AddOptions()
	return options
end

function module.events.PLAYER_LOGIN()
	if not FarmHudDB.defaultCircles then
		FarmHudDB.defaultCircles = {}
	end
	if not FarmHudDB.rangeCircles then
		FarmHudDB.rangeCircles = {}
	end
	if not FarmHudDB.defaultCircles[1] then
		FarmHudDB.defaultCircles[1] = CopyTable(module.dbDefaults[1]) -- gather
	end
	if not FarmHudDB.defaultCircles[2] then
		FarmHudDB.defaultCircles[2] = CopyTable(module.dbDefaults[2]) -- heal
	end
	updateOptions()
	hooksecurefunc(FarmHud,"SetScales",function()
		FarmHudRangeCircles:Update()
	end)
	FarmHudRangeCircles:Update();
end

function module.events.PLAYER_ENTERING_WORLD()
	if FarmHud:IsVisible() then
		C_Timer.After(.3,function()
			FarmHudRangeCircles:Update();
		end);
	end
end

function module.events.ZONE_CHANGED(...)
	if not FarmHud.playerIsLoggedIn then return end
	--FarmHudRangeCircles:Update()
	--indoors = false;
	ns:debug("ZONE_CHANGED",...)
end

function module.events.ZONE_CHANGED_INDOORS(...)
	--indoors = true
	ns:debug("ZONE_CHANGED_INDOORS",...)
end

function module.events.MINIMAP_UPDATE_ZOOM()
	--updateZoomRadius()
end

function FarmHudRangeCircles_Update(self,force)
	self.currentParent=FarmHud:IsShown() and "FarmHud" or "Minimap";
	local parentFrame = _G[self.currentParent];
	if self:GetParent()~=parentFrame then
		self:SetParent(parentFrame)
		self:ClearAllPoints();
		self:SetPoint("CENTER")
	end

	local s = min(parentFrame:GetSize());
	if self.lastSize ~= s then
		self:SetSize(s,s);
		self.lastSize = s;
	end
	for i=1, #self.CirclesCustom do
		self.CirclesCustom[i].dirty=true
	end
	for index=1, #FarmHudDB.defaultCircles do
		UpdateCircle(self,"default",index,force)
	end
	for index=1, #FarmHudDB.rangeCircles do
		UpdateCircle(self,"custom",index,force)
	end
	for i=#self.CirclesCustom, 1, -1 do
		if self.CirclesCustom[i].dirty then
			self.CirclesCustom[i]:Hide()
			tinsert(self.CirclesCustomUnused,tremove(self.CirclesCustom,i));
		end
	end
end

function module.OnLoad()
	CreateFrame("Frame","FarmHudRangeCircles")
	FarmHudRangeCircles.lastSize = 0
	FarmHudRangeCircles.CirclesDefault = {}
	FarmHudRangeCircles.CirclesCustom = {};
	FarmHudRangeCircles.CirclesCustomUnused = {}
	FarmHudRangeCircles.Update = FarmHudRangeCircles_Update
end

-- need event on screen size changed...

ns.modules["RangeCircles"] = module;
