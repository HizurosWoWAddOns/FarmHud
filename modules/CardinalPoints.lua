
local addon,ns = ...;
local L = ns.L;
local sin, cos = math.sin, math.cos;
local cardinalTicker;
local lastBearing, lastScaledRadius;

local points,cp = {"N","NE","E","SE","S","SW","W","NW"},{}
local PARENS_TEMPLATE = PARENS_TEMPLATE
-- FRIENDS_LIST_NOTE_TEMPLATE or INSTANCE_DIFFICULTY_FORMAT or ITEM_MOD_MASTERY_RATING_SPELL or PRODUCT_CHOICE_SUBTEXT or TRANSMOG_EMPTY_SLOT_FORMAT
local module = {
	dbDefaults={
		cardinalpoints_show=true,
		cardinalpoints_color1={1,0.82,0,0.7},
		cardinalpoints_color2={1,0.82,0,0.7},
		cardinalpoints_radius=0.47,
		cardinalpoints_gathercircle_bind = false,
		cardinalpoints_gathercircle_pos = "inside",
		cardinalpoints_gathercircle_distance = 10,
		cardinalpoints_textscale1 = 1.4,
		cardinalpoints_textscale2 = 1.4,
	},
	events = {},
	OnShow = nil,
	OnHide = nil,
	OnLoad = nil,
	OnSetScale = nil,
	AddOptions = nil,
}

local function CardinalPointsUpdate_TickerFunc()
	local bearing = GetPlayerFacing()

	if not bearing then
		-- zones without access on player facing. mostly in dungeons and raids.
		return
	end

	local scaledRadius;
	local lp = FarmHudDB.cardinalpoints_gathercircle_bind
		and FarmHudRangeCircles
		and FarmHudRangeCircles.CirclesDefault
		and FarmHudRangeCircles.CirclesDefault[1]
		and FarmHudRangeCircles.CirclesDefault[1].linePool;
	if lp and lp[#lp-1] then
		local _,_,radius = lp[#lp-1]:GetEndPoint(); -- gather circle
		local distance = FarmHudDB.cardinalpoints_gathercircle_distance;
		if FarmHudDB.cardinalpoints_gathercircle_pos=="inside" then
			distance = -distance;
		end
		scaledRadius = radius + distance;
	else
		scaledRadius = FarmHud:GetHeight() * 0.5 * FarmHudDB.cardinalpoints_radius;
	end

	if bearing == lastBearing and scaledRadius == lastScaledRadius then
		return;
	end
	lastBearing = bearing;
	lastScaledRadius = scaledRadius;

	local sinB = sin(bearing) * scaledRadius;
	local cosB = cos(bearing) * scaledRadius;
	for i=1, #cp.points do
		local point = cp.points[i];
		point:SetPoint("CENTER", FarmHud, "CENTER", point.sinRot*cosB + point.cosRot*sinB, point.cosRot*cosB - point.sinRot*sinB);
	end
end

function module.OnShow()
	if not FarmHudDB.cardinalpoints_show then
		return
	end
	local c1, c2 = FarmHudDB.cardinalpoints_color1, FarmHudDB.cardinalpoints_color2;
	local s1, s2 = FarmHudDB.cardinalpoints_textscale1, FarmHudDB.cardinalpoints_textscale2;
	for i=1, #cp.points do
		local point = cp.points[i];
		local c = point.NWSE and c1 or c2;
		point:SetTextColor(c[1],c[2],c[3],c[4]);
		point:SetTextScale(point.NWSE and s1 or s2);
	end
	lastBearing, lastScaledRadius = nil, nil;
	CardinalPointsUpdate_TickerFunc();
	if not cardinalTicker then
		cardinalTicker = C_Timer.NewTicker(1/24, CardinalPointsUpdate_TickerFunc);
	end
	cp:Show()
end

function module.OnHide()
	if cardinalTicker then
		cardinalTicker:Cancel();
		cardinalTicker = nil;
	end
	lastBearing, lastScaledRadius = nil, nil;
	cp:Hide()
end

function module.OnSetScales()
	if FarmHud:IsShown() and FarmHudDB.cardinalpoints_show then
		CardinalPointsUpdate_TickerFunc();
	end
end

function module.OnLoad()
	-- create cardinal points
	cp = CreateFrame("Frame",nil,FarmHud)
	FarmHud.CardinalPoints = cp
	cp:SetSize(1,1)
	cp:SetPoint("CENTER")
	cp:Hide();
	cp.points = {}
	for i,pointLetter in ipairs(points)do
		local point = cp:CreateFontString(nil,"ARTWORK","FarmHudFont")
		point.key = pointLetter
		point.NWSE = strlen(pointLetter)==1
		point.rot = (math.pi / 4 * (i-1))
		point.sinRot = sin(point.rot)
		point.cosRot = cos(point.rot)
		point:SetText(L[pointLetter])
		point:Show()
		tinsert(cp.points,point)
	end
end

-- function module.events.PLAYER_LOGIN() end

-- function module.events.PLAYER_LOGIN() end

local function updateVisibility()
	ns:debug("<cp>","<updateVisibility>")
	-- for entering zones with disabled player facing
	if not FarmHud:IsShown() then
		if cardinalTicker then
			module.OnHide()
		end
		return
	end
	local state = FarmHudDB.cardinalpoints_show
	if not GetPlayerFacing() then
		state = false
	end
	module[state and "OnShow" or "OnHide"]();
end

module.events.PLAYER_ENTERING_WORLD = updateVisibility
module.events.ZONE_CHANGED = updateVisibility

local function updateOpts(key)
	if key=="cardinalpoints_show" and FarmHud:IsShown() then
		module[FarmHudDB[key] and "OnShow" or "OnHide"]()
	end
	if key=="cardinalpoints_color1" then
		local r,g,b,a = unpack(FarmHudDB.cardinalpoints_color1)
		for _, point in ipairs(cp.points)do
			if point.NWSE then
				point:SetTextColor(r,g,b,a)
			end
		end
	end
	if key=="cardinalpoints_color2" then
		local r,g,b,a = unpack(FarmHudDB.cardinalpoints_color2)
		for _, point in ipairs(cp.points)do
			if not point.NWSE then
				point:SetTextColor(r,g,b,a)
			end
		end
	end
	if key=="cardinalpoints_textscale1" or key=="cardinalpoints_textscale2" then
		local s1, s2 = FarmHudDB.cardinalpoints_textscale1, FarmHudDB.cardinalpoints_textscale2;
		for i=1, #cp.points do
			local point = cp.points[i];
			point:SetTextScale(point.NWSE and s1 or s2);
		end
	end
end

local function opt(info,value,...)
	local key = info[#info];
	if value~=nil then
		-- set option
		if (...)~=nil then
			value = {value,...}
		end
		FarmHudDB[key] = value
		updateOpts(key)
		return
	end
	-- get option
	if type(FarmHudDB[key])=="table" then
		return unpack(FarmHudDB[key]);
	end
	return FarmHudDB[key]
end

local function resetColor(info)
	local key = info[#info]:gsub("reset","")
	FarmHudDB[key] = CopyTable(module.dbDefaults[key])
	updateOpts(key)
end

local options = {
	cardinalpoints = {
		type = "group", --order = 3,
		name = L["CardinalPoints"],
		get=opt, set=opt,
		args = {
			cardinalpoints_show = {
				type = "toggle", order = 1, width = "double",
				name = L["CardinalPointsShow"], desc = L["CardinalPointsShowDesc"],
			},
			positionOptions = {
				type = "group", order=10, inline = true,
				name = L["Position options"],
				args = {
					cardinalpoints_gathercircle_bind_info = {
						type = "description", order=0, fontSize="medium",
						name=L["CardinalPointsBindingDisabled"],
						hidden = not ns.IsForever()
					},
					cardinalpoints_gathercircle_bind = {
						type = "toggle", order = 1, width = "full",
						name = L["CardinalPointsGatherCircleBind"], desc = L["CardinalPointsGatherCircleBindDesc"],
						disabled = ns.IsForever()
					},
					cardinalpoints_radius = {
						type = "range", order = 2, width = "double",
						name = L["ChangeRadius"], desc = L["ChangeRadiusDesc"],
						min = 0.1, max = 0.95, step=0.01, isPercent=true,
						disabled = function() return FarmHudDB.cardinalpoints_gathercircle_bind; end
					},
					cardinalpoints_gathercircle_pos = {
						type = "select", order = 3,
						name = L["CardinalPointsGatherCirclePos"], desc = L["CardinalPointsGatherCirclePosDesc"],
						values = {
							inside = L["CardinalPointsInside"],
							outside = L["CardinalPointsOutside"]
						},
						disabled = function() return not FarmHudDB.cardinalpoints_gathercircle_bind; end
					},
					cardinalpoints_gathercircle_distance = {
						type = "range", order = 4,
						name = L["CardinalPointsGatherCircleDistance"], desc = L["CardinalPointsGatherCircleDistanceDesc"],
						min = 10, max = 100, step=2,
						disabled = function() return not FarmHudDB.cardinalpoints_gathercircle_bind; end
					},

				}
			},
			textOptions1 = {
				type = "group", order=20, inline = true,
				name = L["Text options"].." "..PARENS_TEMPLATE:format(L["CardinalPointsGroup1"]),
				args = {
					cardinalpoints_textscale1 = {
						type = "range", order = 11, width="full",
						name = L["TextScale"], desc = L["TextScaleDesc"],
						min = 1, max = 2.5, step = 0.1, isPercent = true
					},
					cardinalpoints_color1 = {
						type = "color", order = 12, hasAlpha = true,
						name = COLOR, desc = L["CardinalPointsColorDesc"]:format(L["CardinalPointsGroup1"])
					},
					cardinalpoints_resetcolor1 = {
						type = "execute", order = 13,
						name = L["ResetColor"], desc = L["CardinalPointsColorResetDesc"]:format(L["CardinalPointsGroup1"]),
						func = resetColor
					},
				}
			},
			textOptions2 = {
				type = "group", order=20, inline = true,
				name = L["Text options"].." "..PARENS_TEMPLATE:format(L["CardinalPointsGroup2"]),
				args = {
					cardinalpoints_textscale2 = {
						type = "range", order = 21, width="full",
						name = L["TextScale"], desc = L["TextScaleDesc"],
						min = 1, max = 2.5, step = 0.1, isPercent = true
					},
					cardinalpoints_color2 = {
						type = "color", order = 22, hasAlpha = true,
						name = COLOR, desc = L["CardinalPointsColorDesc"]:format(L["CardinalPointsGroup2"])
					},
					cardinalpoints_resetcolor2 = {
						type = "execute", order = 23,
						name = L["ResetColor"], desc = L["CardinalPointsColorResetDesc"]:format(L["CardinalPointsGroup2"]),
						func = resetColor
					}
				}
			}
		}
	},
}

function module.AddOptions()
	if ns.IsForever() then
		FarmHudDB.cardinalpoints_gathercircle_bind=false
	end
	return options
end

ns.modules["CardinalPoints"] = module;
