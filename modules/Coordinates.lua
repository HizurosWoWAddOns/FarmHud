local addon,ns = ...;
local L = ns.L;
local floor = math.floor;
local coordsTicker;
local cachedMapID, lastX, lastY;
local module = {
	dbDefaults={
		coords_show=true,
		coords_bottom=false,
		coords_color={1,0.82,0,0.7},
		coords_radius=0.51,
		coords_textscale=1.4,
	},
	events = {},
	OnShow = nil,
	OnHide = nil,
	OnLoad = nil,
	OnSetScale = nil,
	AddOptions = nil,
}

local function updateMapID()
	cachedMapID = C_Map.GetBestMapForUnit("player");
end

local function CoordsUpdate_TickerFunc()
	local x,y = 0,0;
	local uiMapID = cachedMapID;
	if not uiMapID then
		uiMapID = C_Map.GetBestMapForUnit("player");
		cachedMapID = uiMapID;
	end
	if uiMapID then
		local obj = C_Map.GetPlayerMapPosition(uiMapID,"player");
		if obj and obj.GetXY then
			x,y = obj:GetXY();
		end
	end
	if x and x~=0 and y~=0 then
		x, y = x*100, y*100;
		local rx, ry = floor(x*100 + 0.5), floor(y*100 + 0.5);
		if rx ~= lastX or ry ~= lastY then
			lastX, lastY = rx, ry;
			FarmHud.TextFrame.coords:SetFormattedText("%.2f, %.2f",x,y);
		end
	elseif lastX ~= false then
		lastX, lastY = false, false;
		FarmHud.TextFrame.coords:SetText("−.−−, −.−−");
	end
end

function module.OnShow()
	if not FarmHudDB.coords_show then
		return
	end
	updateMapID();
	CoordsUpdate_TickerFunc();
	if coordsTicker==nil then
		coordsTicker = C_Timer.NewTicker(0.1,CoordsUpdate_TickerFunc);
	end
	FarmHud.TextFrame.coords:SetTextColor(unpack(FarmHudDB.coords_color));
	FarmHud.TextFrame.coords:SetTextScale(FarmHudDB.coords_textscale)
	FarmHud.TextFrame.coords:Show()
end

function module.OnHide()
	if coordsTicker then
		coordsTicker:Cancel();
		coordsTicker=nil;
	end
	FarmHud.TextFrame.coords:Hide();
end

function module.OnSetScales(enabled)
	FarmHud.TextFrame.coords:SetPoint("CENTER",FarmHud,"CENTER",0,ns.calcDistance(FarmHudDB.coords_radius,FarmHudDB.coords_bottom))
end

function module.OnLoad()
	-- create coords font string
	FarmHud.TextFrame.coords = FarmHud.TextFrame:CreateFontString(nil,"ARTWORK","FarmHudFont")
	FarmHud.TextFrame.coords:Hide()
end

module.events.PLAYER_ENTERING_WORLD = updateMapID;
module.events.ZONE_CHANGED = updateMapID;
module.events.ZONE_CHANGED_INDOORS = updateMapID;
module.events.ZONE_CHANGED_NEW_AREA = updateMapID;
if C_EventUtils and C_EventUtils.IsEventValid and C_EventUtils.IsEventValid("NEW_WMO_CHUNK") then
	module.events.NEW_WMO_CHUNK = updateMapID;
end

local function updateOpts(key)
	if key=="coords_show" then
		if FarmHud:IsShown() then
			module[FarmHudDB.coords_show and "OnShow" or "OnHide"]();
		else
			FarmHud.TextFrame.coords:Hide();
		end
	end
	if (key=="coords_radius") then
		module.OnSetScales(nil)
	end
	if (key=="coords_bottom") then
		module.OnSetScales(nil)
	end
	if key=="coords_textscale" then
		FarmHud.TextFrame.coords:SetTextScale(FarmHudDB.coords_textscale)
	end
	if key=="coords_color" then
		FarmHud.TextFrame.coords:SetTextColor(unpack(FarmHudDB.coords_color));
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

local function resetColor()
	FarmHudDB.coords_color = CopyTable(module.dbDefaults.coords_color)
	updateOpts("coords_color")
end

local options = {
	coords = {
		type = "group", --order = 4,
		name = L["Coords"],
		get = opt, set = opt,
		args = {
			coords_show = {
				type = "toggle", order = 1, width="full",
				name = L["CoordsShow"], desc = L["CoordsShowDesc"]
			},

			positionOptions = {
				type = "group", order=10, inline = true,
				name = L["Position options"],
				args = {
					coords_radius = {
						type = "range", order = 2, width = "double",
						name = L["ChangeRadius"], desc = L["ChangeRadiusDesc"],
						min = 0.1, max = 0.95, step=0.01, isPercent=true
					},
					coords_bottom = {
						type = "toggle", order = 3, width = "double",
						name = L["CoordsBottom"], desc = L["CoordsBottomDesc"]
					},
				}
			},

			textOptions = {
				type = "group", order=20, inline = true,
				name = L["Text options"],
				args = {
					coords_textscale = {
						type = "range", order = 4, width="full",
						name = L["TextScale"], desc = L["TextScaleDesc"],
						min = 1, max = 2.5, step = 0.1, isPercent = true
					},
					coords_color = {
						type = "color", order = 5, hasAlpha = true,
						name = COLOR, desc = L["CoordsColorDesc"]
					},
					coords_resetcolor = {
						type = "execute", order = 6,
						name = L["ResetColor"], desc = L["CoordsColorResetDesc"],
						func = resetColor
					}
				}
			}
		}
	}
}

function module.AddOptions()
	return options
end

ns.modules["Coordinates"] = module;
