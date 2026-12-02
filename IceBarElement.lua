local L = LibStub("AceLocale-3.0"):GetLocale("IceHUD", false)
local DogTag = nil

local IceHUD = _G.IceHUD

IceBarElement = IceCore_CreateClass(IceElement)

IceBarElement.BarTextureWidth = 128

IceBarElement.prototype.barFrame = nil

IceBarElement.prototype.CurrLerpTime = 0
IceBarElement.prototype.LastScale = 1
IceBarElement.prototype.DesiredScale = 1
IceBarElement.prototype.CurrScale = 1
IceBarElement.prototype.Markers = {}
IceBarElement.prototype.IsBarElement = true -- cheating to avoid crawling up the 'super' references looking for this class. see IceCore.lua
IceBarElement.prototype.bTreatEmptyAsFull = false

local lastMarkerPosConfig = 50
local lastMarkerColorConfig = {r=1, b=0, g=0, a=1}
local lastMarkerHeightConfig = 6
local lastEditMarkerConfig = 1

-- Constructor --
function IceBarElement.prototype:init(name, ...)
	IceBarElement.super.prototype.init(self, name, ...)

	if C_CurveUtil then
		self.oocNotFullCurve = C_CurveUtil.CreateCurve()
		self.oocNotFullCurve:SetType(Enum.LuaCurveType.Linear)
		self.oocNotFullCurveBg = C_CurveUtil.CreateCurve()
		self.oocNotFullCurveBg:SetType(Enum.LuaCurveType.Linear)
	end
end



-- 'Public' methods -----------------------------------------------------------

-- OVERRIDE
function IceBarElement.prototype:Enable()
	IceBarElement.super.prototype.Enable(self)

	if IceHUD.CanAccessValue(self.CurrScale) then
		self:ConditionalSetupUpdate()
	end

	if IceHUD.IceCore:ShouldUseDogTags() then
		DogTag = LibStub("LibDogTag-3.0", true)
		if DogTag then
			LibStub("LibDogTag-Unit-3.0", true)
		end
	end

	if self.moduleSettings.myTagVersion < IceHUD.CurrTagVersion then
		local origDefaults = self:GetDefaultSettings()

		self.moduleSettings.upperText = origDefaults["upperText"]
		self.moduleSettings.lowerText = origDefaults["lowerText"]
		self.moduleSettings.myTagVersion = IceHUD.CurrTagVersion
	end

	-- fixup for the old new 'invert' option. (This was here before I got here - Andre)
	if not self.moduleSettings.updatedReverseInverse then
		self.moduleSettings.updatedReverseInverse = true

		if self.moduleSettings.reverse then
			self.moduleSettings.reverse = false
			self.moduleSettings.inverse = "NORMAL"

			self:SetBarFramePoints(self.barFrame)
		end
	end

	-- fixup for the new new 'invert' option
	-- This is the new fixup code... Not sure if I'm doin' it right, or if the old and the new fixups can be merged.
	-- The way I figure it, someone who hasn't updated in like forever might not have had either fixup occur, and yet
	-- people who have been updating frequently will have already had the old fixup occur... DUN DUN DUN.
	-- Also... Setting the module default for moduleSettings.inverse seemed to automatically set all my characters
	-- to that default... So I'm not I can test whether or not my fixup does what I think it does. o.O
	if not self.moduleSettings.updatedInverseExpand then
		self.moduleSettings.updatedInverseExpand = true

		if self.moduleSettings.inverse == true then
			self.moduleSettings.inverse = "INVERSE"
		else
			self.moduleSettings.inverse = "NORMAL"
		end
		self:SetBarFramePoints(self.barFrame)
	end

	self:RegisterFontStrings()

	-- allows frames that show/hide via RegisterUnitWatch to not show text when they shouldn't
	if self.frame:GetScript("OnHide") == nil then
		self.frame:SetScript("OnHide", function()
			if self.moduleSettings.textVisible["upper"] then
				self.frame.bottomUpperText:Hide()
			end
			if self.moduleSettings.textVisible["lower"] then
				self.frame.bottomLowerText:Hide()
			end
			self:OnHide()
		end)
	end
	if self.frame:GetScript("OnShow") == nil then
		self.frame:SetScript("OnShow", function()
			if self.moduleSettings.textVisible["upper"] then
				self.frame.bottomUpperText:Show()
			end
			if self.moduleSettings.textVisible["lower"] then
				self.frame.bottomLowerText:Show()
			end
			self:OnShow()
		end)
	end

	self:Redraw()
end

function IceBarElement.prototype:OnHide()
	IceHUD.IceCore:RequestUpdates(self, nil)
end

function IceBarElement.prototype:OnShow()
	if IceHUD.CanAccessValue(self.CurrScale) and not self:IsFull(self.CurrScale) then
		self:ConditionalSetupUpdate()
	end
end

function IceBarElement.prototype:Disable(core)
	IceBarElement.super.prototype.Disable(self, core)

	IceHUD.IceCore:RequestUpdates(self, nil)

	self:ClearMarkers()
end


function IceBarElement.prototype:RegisterFontStrings()
	if DogTag ~= nil and self.moduleSettings ~= nil and self.moduleSettings.usesDogTagStrings then
		local outline = self:GetDogTagOutline()
		if self.frame.bottomUpperText and self.moduleSettings.upperText then
			DogTag:AddFontString(self.frame.bottomUpperText, self.frame, outline .. self.moduleSettings.upperText, "Unit", { unit = self.unit })
		end
		if self.frame.bottomLowerText and self.moduleSettings.lowerText then
			DogTag:AddFontString(self.frame.bottomLowerText, self.frame, outline .. self.moduleSettings.lowerText, "Unit", {unit = self.unit })
		end
	end
end


-- OVERRIDE
function IceBarElement.prototype:GetDefaultSettings()
	local settings = IceBarElement.super.prototype.GetDefaultSettings(self)

	settings["side"] = IceCore.Side.Left
	settings["offset"] = 1
	settings["scale"] = 1
	-- Notes for myself and future maintainers to help explain the difference between "inverse" and "reverse"
	--   (the tooltips probably should be updated to help clarify, but since 12.0 killed this, maybe not):
	-- Normal  no Reverse: bar fills from bottom to top
	-- Normal  w/ Reverse: bar empties from bottom to top
	-- Inverse no Reverse: bar fills from top to bottom
	-- Inverse w/ Reverse: bar empties from top to bottom
	settings["inverse"] = "NORMAL"
	settings["reverse"] = false
	settings["barFontSize"] = 12
	settings["lockUpperTextAlpha"] = true
	settings["lockLowerTextAlpha"] = false
	settings["textVisible"] = {upper = true, lower = true}
	settings["upperText"] = ''
	settings["lowerText"] = ''
	settings["textVerticalOffset"] = -1
	settings["textHorizontalOffset"] = 0
	settings["shouldAnimate"] = true
	settings["desiredLerpTime"] = 0.2
	settings["barVisible"] = {bg = true, bar = true}
	settings["myTagVersion"] = 2
	settings["widthModifier"] = 0
	settings["usesDogTagStrings"] = true
	settings["barVerticalOffset"] = 0
	settings["barHorizontalOffset"] = 0
	settings["forceJustifyText"] = "NONE"
	settings["shouldUseOverride"] = false
	settings["rotateBar"] = false
	settings["markers"] = {}
	settings["bAllowExpand"] = true
	settings["textVerticalGap"] = 0
	settings["barTextureOverride"] = IceHUD.validBarList[1]
	settings["shouldUseBgOverride"] = false
	settings["barBgTextureOverride"] = IceHUD.validBarList[1]

	return settings
end

do
	local function getFillOptions(self)
		local values = {
			["NORMAL"] = "Normal",
			["INVERSE"] = "Inverse",
		}
		if self.moduleSettings.bAllowExpand then
			values["EXPAND"] = "Expanding"
		end

		return values
	end

	-- OVERRIDE
	function IceBarElement.prototype:GetOptions()
		local opts = IceBarElement.super.prototype.GetOptions(self)

		opts["headerLookAndFeel"] = {
			type = 'header',
			name = L["Look and Feel"],
			order = 29.9
		}

		self:AddDragMoveOption(opts, 29.91)

		opts["side"] =
		{
			type = 'select',
			name = L["Side"],
			desc = L["Side of the HUD where the bar appears"],
			get = function(info)
				if (self.moduleSettings.side == IceCore.Side.Right) then
					return 2
				else
					return 1
				end
			end,
			set = function(info, value)
				if (value == 2) then
					self.moduleSettings.side = IceCore.Side.Right
				else
					self.moduleSettings.side = IceCore.Side.Left
				end
				self:NotifyBarOverrideChanged()
				self:Redraw()
			end,
			values = { "Left", "Right" },
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 30
		}

		opts["offset"] =
		{
			type = 'range',
			name = L["Offset"],
			desc = L["Offset of the bar"],
			min = -10,
			max = 15,
			step = 1,
			get = function()
				return self.moduleSettings.offset
			end,
			set = function(info, value)
				self.moduleSettings.offset = value
				self:Redraw()
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 30.01
		}

		opts["scale"] =
		{
			type = 'range',
			name = L["Scale"],
			desc = L["Scale of the bar"],
			min = 0.1,
			max = 2,
			step = 0.05,
			isPercent = true,
			get = function()
				return self.moduleSettings.scale
			end,
			set = function(info, value)
				self.moduleSettings.scale = value
				self:Redraw()
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 30.02
		}

		opts["inverse"] =
		{
			type = 'select',
			name = L["Invert bar"],
			desc = L["Controls what it means for the bar to be filled. A normal bar will grow larger as the value grows from 0% to 100%. A reversed bar will shrink as the value grows from 0% to 100%."],
			values = getFillOptions(self),
			get = function()
				return self.moduleSettings.inverse
			end,
			set = function(info, value)
				self.moduleSettings.inverse = value
				self:SetBarFramePoints(self.barFrame)
				self:Redraw()
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 30.03
		}

		opts["reverse"] =
		{
			type = 'toggle',
			name = L["Reverse direction"],
			desc = L["Controls what it means for the bar to be filled. A normal bar will grow larger as the value grows from 0% to 100%. A reversed bar will shrink as the value grows from 0% to 100%."],
			get = function()
				return self.moduleSettings.reverse
			end,
			set = function(info, value)
				self.moduleSettings.reverse = value
				self:SetBarFramePoints(self.barFrame)
				self:Redraw()
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 30.04
		}

		opts["barVisible"] = {
			type = 'toggle',
			name = L["Bar visible"],
			desc = L["Toggle bar visibility"],
			get = function()
				return self.moduleSettings.barVisible['bar']
			end,
			set = function(info, v)
				self.moduleSettings.barVisible['bar'] = v
				self:SetBarVisibility(v)
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 28
		}

		opts["bgVisible"] = {
			type = 'toggle',
			name = L["Bar background visible"],
			desc = L["Toggle bar background visibility"],
			get = function()
				return self.moduleSettings.barVisible['bg']
			end,
			set = function(info, v)
				self.moduleSettings.barVisible['bg'] = v
				if v then
					self.frame.bg:Show()
				else
					self.frame.bg:Hide()
				end
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 29
		}
		if not self.moduleSettings.hideAnimationSettings then
			opts["headerAnimation"] = {
				type = 'header',
				name = L["Animation Settings"],
				order = 110
			}
			opts["shouldAnimate"] =
			{
				type = 'toggle',
				name = L["Animate changes"],
				desc = L["Whether or not to animate the bar falloffs/gains"],
				get = function()
					return self.moduleSettings.shouldAnimate
				end,
				set = function(info, value)
					self.moduleSettings.shouldAnimate = value
					self:Redraw()
				end,
				disabled = function()
					return not self.moduleSettings.enabled or self:ShouldReverseFill()
				end,
				order = 111
			}

			-- in environments where status bars can be smoothly interpolated by the game client, we have no control over the speed
			if not Enum or not Enum.StatusBarInterpolation then
				opts["desiredLerpTime"] =
				{
					type = 'range',
					name = L["Animation Duration"],
					desc = L["How long the animation should take to play"],
					min = 0,
					max = 2,
					step = 0.05,
					get = function()
						return self.moduleSettings.desiredLerpTime
					end,
					set = function(info, value)
						self.moduleSettings.desiredLerpTime = value
					end,
					disabled = function()
						return not self.moduleSettings.enabled or not self.moduleSettings.shouldAnimate
					end,
					order = 112
				}
			end
		end

		opts["widthModifier"] =
		{
			type = 'range',
			name = L["Bar width modifier"],
			desc = L["Make this bar wider or thinner than others"],
			min = -80,
			max = 80,
			step = 1,
			get = function()
				return self.moduleSettings.widthModifier
			end,
			set = function(info, v)
				self.moduleSettings.widthModifier = v
				self:Redraw()
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 30.05
		}

		opts["barVerticalOffset"] =
		{
			type='range',
			name = L["Bar vertical offset"],
			desc = L["Adjust the vertical placement of this bar"],
			min = -600,
			max = 600,
			step = 1,
			get = function()
				return IceHUD:MathRound(self.moduleSettings.barVerticalOffset)
			end,
			set = function(info, v)
				self.moduleSettings.barVerticalOffset = v
				self:Redraw()
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 30.06
		}

		opts["barHorizontalAdjust"] =
		{
			type='range',
			name = L["Bar horizontal adjust"],
			desc = L["This is a per-pixel horizontal adjustment. You should probably use the 'offset' setting above as it is designed to snap bars together. This may be used in the case of a horizontal bar needing to be positioned outside the normal bar locations."],
			min = -600,
			max = 600,
			step = 1,
			get = function()
				return IceHUD:MathRound(self.moduleSettings.barHorizontalOffset)
			end,
			set = function(info, v)
				self.moduleSettings.barHorizontalOffset = v
				self:Redraw()
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			order = 30.06
		}

		opts["shouldUseOverride"] =
		{
			type = 'toggle',
			name = L["Override global texture"],
			desc = L["This will override the global bar texture setting for this bar with the one specified below."],
			get = function()
				return self.moduleSettings.shouldUseOverride
			end,
			set = function(info, value)
				self.moduleSettings.shouldUseOverride = value
				IceHUD:NotifyOptionsChange()

				self:NotifyBarOverrideChanged()
				self:Redraw()
			end,
			disabled = function()
				return not self:IsEnabled()
			end,
			hidden = function()
				return IceHUD.WowForever
			end,
			order = 30.07
		}

		opts["barTextureOverride"] =
		{
			type = 'select',
			name = L["Bar Texture Override"],
			desc = L["This will override the global bar texture setting for this bar."],
			get = function(info)
				return IceHUD:GetSelectValue(info, self.moduleSettings.barTextureOverride)
			end,
			set = function(info, value)
				self.moduleSettings.barTextureOverride = info.option.values[value]
				self:NotifyBarOverrideChanged()
				self:Redraw()
			end,
			disabled = function()
				return not self:IsEnabled() or not self.moduleSettings.shouldUseOverride
			end,
			hidden = function()
				return IceHUD.WowForever
			end,
			values = IceHUD.validBarList,
			order = 30.08
		}

		opts["barTexture"] =
		{
			type = 'select',
			name = L["Texture"],
			get = function()
				if self.moduleSettings.shouldUseOverride and self.moduleSettings.barTextureOverride then
					return self.moduleSettings.barTextureOverride
				end
				return "DEFAULT"
			end,
			set = function(info, value)
				if value == "DEFAULT" then
					self.moduleSettings.shouldUseOverride = false
				else
					self.moduleSettings.shouldUseOverride = true
					self.moduleSettings.barTextureOverride = value
				end
				self:NotifyBarOverrideChanged()
				self:Redraw()
			end,
			disabled = function()
				return not self:IsEnabled()
			end,
			hidden = function()
				return not IceHUD.WowForever
			end,
			values = function()
				local values = { DEFAULT = L["Default"] }
				local list = IceHUD.validBarList
				for i = 1, #list do
					values[list[i]] = list[i]
				end
				return values
			end,
			order = 30.071
		}

		opts["barBgTexture"] =
		{
			type = 'select',
			name = L["Background"],
			get = function()
				if self.moduleSettings.shouldUseBgOverride and self.moduleSettings.barBgTextureOverride then
					return self.moduleSettings.barBgTextureOverride
				end
				return "DEFAULT"
			end,
			set = function(info, value)
				if value == "DEFAULT" then
					self.moduleSettings.shouldUseBgOverride = false
				else
					self.moduleSettings.shouldUseBgOverride = true
					self.moduleSettings.barBgTextureOverride = value
				end
				self:Redraw()
			end,
			disabled = function()
				return not self:IsEnabled()
			end,
			hidden = function()
				return not IceHUD.WowForever
			end,
			values = function()
				local values = { DEFAULT = L["Default"] }
				local list = IceHUD.validBarList
				for i = 1, #list do
					values[list[i]] = list[i]
				end
				return values
			end,
			order = 30.072
		}
		opts["barRotate"] =
		{
			type = 'toggle',
			name = L["Rotate 90 degrees"],
			desc = L["This will rotate this module by 90 degrees to give a horizontal orientation.\n\nWARNING: This feature is brand new and a bit rough around the edges. You will need to greatly adjust the vertical and horizontal offset of this bar plus move the text around in order for it to look correct.\n\nAnd I mean greatly."],
			get = function(info)
				return self.moduleSettings.rotateBar
			end,
			set = function(info, v)
				self.moduleSettings.rotateBar = v
				if v then
					self:RotateHorizontal()
				else
					self:ResetRotation()
				end
				self:Redraw()
			end,
			disabled = function()
				return not self:IsEnabled()
			end,
			order = 30.09
		}
		opts["textSettings"] =
		{
			type = 'group',
			name = "|c"..self.configColor..L["Text Settings"].."|r",
			desc = L["Settings related to texts"],
			order = 32,
			args = {
				fontsize = {
					type = 'range',
					name = L["Bar Font Size"],
					desc = L["Bar Font Size"],
					get = function()
						return self.moduleSettings.barFontSize
					end,
					set = function(info, v)
						self.moduleSettings.barFontSize = v
						self:Redraw()
					end,
					min = 8,
					max = 20,
					step = 1,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					order = 11
				},

				lockUpperFontAlpha = {
					type = "toggle",
					name = L["Lock Upper Text Alpha"],
					desc = L["Locks upper text alpha to 100%"],
					get = function()
						return self.moduleSettings.lockUpperTextAlpha
					end,
					set = function(info, v)
						self.moduleSettings.lockUpperTextAlpha = v
						self:Redraw()
					end,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					order = 13
				},

				lockLowerFontAlpha = {
					type = "toggle",
					name = L["Lock Lower Text Alpha"],
					desc = L["Locks lower text alpha to 100%"],
					get = function()
						return self.moduleSettings.lockLowerTextAlpha
					end,
					set = function(info, v)
						self.moduleSettings.lockLowerTextAlpha = v
						self:Redraw()
					end,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					order = 14
				},

				upperTextVisible = {
					type = 'toggle',
					name = L["Upper text visible"],
					desc = L["Toggle upper text visibility"],
					get = function()
						return self.moduleSettings.textVisible['upper']
					end,
					set = function(info, v)
						self.moduleSettings.textVisible['upper'] = v
						self:Redraw()
					end,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					order = 13.1,
				},

				lowerTextVisible = {
					type = 'toggle',
					name = L["Lower text visible"],
					desc = L["Toggle lower text visibility"],
					get = function()
						return self.moduleSettings.textVisible['lower']
					end,
					set = function(info, v)
						self.moduleSettings.textVisible['lower'] = v
						self:Redraw()
					end,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					order = 14.1,
				},

				upperTextString = {
					type = 'input',
					name = L["Upper Text"],
					desc =
					self.moduleSettings.usesDogTagStrings and L["The upper text to display under this bar (accepts LibDogTag formatting)\n\nSee http://www.wowace.com/wiki/LibDogTag-2.0/ or type /dogtag for tag info.\n\nRemember to press ENTER after filling out this box or it will not save."]
						or L["The upper text to display under this bar.\n\nNOTE: this text block does NOT support DogTags.\n\nRemember to press ENTER/Accept after filling out this box or it will not save."],
					hidden = function()
						return DogTag == nil or not self.moduleSettings.usesDogTagStrings
					end,
					get = function()
						return self.moduleSettings.upperText
					end,
					set = function(info, v)
						if DogTag ~= nil and v ~= '' and v ~= nil then
							v = DogTag:CleanCode(v)
						end

						self.moduleSettings.upperText = strtrim(v)
						self:RegisterFontStrings()
						self:Redraw()
					end,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					multiline = self.moduleSettings.usesDogTagStrings,
					usage = "<upper text to display>",
					order = 13.2,
				},

				lowerTextString = {
					type = 'input',
					name = L["Lower Text"],
					desc =
					self.moduleSettings.usesDogTagStrings and L["The lower text to display under this bar (accepts LibDogTag formatting)\n\nSee http://www.wowace.com/wiki/LibDogTag-2.0/ or type /dogtag for tag info.\n\nRemember to press ENTER after filling out this box or it will not save."]
						or L["The lower text to display under this bar.\n\nNOTE: this text block does NOT support DogTags.\n\nRemember to press ENTER/Accept after filling out this box or it will not save."],
					hidden = function()
						return DogTag == nil or not self.moduleSettings.usesDogTagStrings
					end,
					get = function()
						return self.moduleSettings.lowerText
					end,
					set = function(info, v)
						if DogTag ~= nil and v ~= '' and v ~= nil then
							v = DogTag:CleanCode(v)
						end

						self.moduleSettings.lowerText = strtrim(v)
						self:RegisterFontStrings()
						self:Redraw()
					end,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					multiline = self.moduleSettings.usesDogTagStrings,
					usage = "<lower text to display>",
					order = 14.2,
				},

				forceJustifyText = {
					type = 'select',
					name = L["Force Text Justification"],
					desc = L["This sets the alignment for the text on this bar"],
					get = function(info)
						return self.moduleSettings.forceJustifyText
					end,
					set = function(info, value)
						self.moduleSettings.forceJustifyText = value
						self:Redraw()
					end,
					values = { NONE = "None", LEFT = "Left", CENTER = "Center", RIGHT = "Right" },
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					order = 11.1,
				},

				textVerticalOffset = {
					type = 'range',
					name = L["Text Vertical Offset"],
					desc = L["Offset of the text from the bar vertically (negative is farther below)"],
					min = -450,
					max = 350,
					step = 1,
					get = function()
						return self.moduleSettings.textVerticalOffset
					end,
					set = function(info, v)
						self.moduleSettings.textVerticalOffset = v
						self:Redraw()
					end,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					order = 11.2,
				},

				textHorizontalOffset = {
					type = 'range',
					name = L["Text Horizontal Offset"],
					desc = L["Offset of the text from the bar horizontally"],
					min = -350,
					max = 350,
					step = 1,
					get = function()
						return self.moduleSettings.textHorizontalOffset
					end,
					set = function(info, v)
						self.moduleSettings.textHorizontalOffset = v
						self:Redraw()
					end,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					order = 11.3,
				},

				textVerticalGap = {
					type = 'range',
					name = L["Text Vertical Gap"],
					desc = L["Gap between Upper and Lower text vertically"],
					min = 0,
					max = 10,
					step = 1,
					get = function()
						return self.moduleSettings.textVerticalGap
					end,
					set = function(info, v)
						self.moduleSettings.textVerticalGap = v
						self:Redraw()
					end,
					disabled = function()
						return not self.moduleSettings.enabled
					end,
					order = 11.4,
				},

				textHeader = {
					type = 'header',
					name = L["Upper Text"],
					order = 12,
				},
				textHeader2 = {
					type = 'header',
					name = L["Lower Text"],
					order = 13.999,
				},
			}
		}
		if not self.moduleSettings.bHideMarkerSettings then
			opts["markerSettings"] =
			{
				type = 'group',
				name = "|c"..self.configColor..L["Marker Settings"].."|r",
				desc = L["Create or remove markers at various points along the bar here"],
				order = 32,
				args = {
					markerPos = {
						type = "range",
						min = 0,
						max = 100,
						step = 1,
						name = L["Position (percent)"],
						desc = L["This specifies at what point along the bar this marker should be displayed. Remember to press ENTER when you are done typing.\n\nExample: if you wanted a marker at 40 energy and you have 100 total energy, then this would be 40. If you want it at 40 energy and you have 120 total energy, then this would be 33."],
						get = function()
							return lastMarkerPosConfig
						end,
						set = function(info, v)
							lastMarkerPosConfig = math.floor(v)
						end,
						disabled = function()
							return not self.moduleSettings.enabled
						end,
						order = 20,
					},
					markerColor = {
						type = "color",
						name = L["Color"],
						desc = L["The color this marker should be."],
						width = "half",
						get = function()
							return lastMarkerColorConfig.r, lastMarkerColorConfig.g, lastMarkerColorConfig.b, lastMarkerColorConfig.a
						end,
						set = function(info, r, g, b, a)
							lastMarkerColorConfig = {r=r, g=g, b=b, a=a}
						end,
						disabled = function()
							return not self.moduleSettings.enabled
						end,
						order = 30,
					},
					markerHeight = {
						type = "range",
						min = 1,
						step = 1,
						max = self.settings.barHeight,
						name = L["Height"],
						desc = L["The height of the marker on the bar."],
						get = function()
							return lastMarkerHeightConfig
						end,
						set = function(info, v)
							lastMarkerHeightConfig = v
						end,
						disabled = function()
							return not self.moduleSettings.enabled
						end,
						order = 40,
					},
					createMarker = {
						type = "execute",
						name = L["Create marker"],
						desc = L["Creates a new marker with the chosen settings."],
						width = "full",
						func = function()
							self:AddNewMarker(lastMarkerPosConfig / 100, lastMarkerColorConfig, lastMarkerHeightConfig)
						end,
						disabled = function()
							return not self.moduleSettings.enabled
						end,
						order = 10,
					},
					listMarkers = {
						type = "select",
						name = L["Edit Marker"],
						desc = L["Choose a marker to edit. This will place the marker's settings in the fields above here."],
						values = function()
							local retval = {}
							if self.moduleSettings.markers then
								for i=1, #self.moduleSettings.markers do
									retval[i] = ((self.moduleSettings.markers[i].position) * 100) .. "%"
								end
							end
							return retval
						end,
						get = function(info)
							return lastEditMarkerConfig
						end,
						set = function(info, v)
							lastEditMarkerConfig = v
							lastMarkerPosConfig = (self.moduleSettings.markers[v].position) * 100
							local color = self.moduleSettings.markers[v].color
							lastMarkerColorConfig = {r=color.r, g=color.g, b=color.b, a=color.a}
							lastMarkerHeightConfig = self.moduleSettings.markers[v].height
						end,
						disabled = function()
							return not self.moduleSettings.enabled
						end,
						order = 50,
					},
					editMarker = {
						type = "execute",
						name = L["Update"],
						desc = L["This will update the marker selected in the 'edit marker' box with the values specified."],
						func = function()
							if self.moduleSettings.markers and lastEditMarkerConfig <= #self.moduleSettings.markers then
								self:EditMarker(lastEditMarkerConfig, lastMarkerPosConfig / 100, lastMarkerColorConfig, lastMarkerHeightConfig)
							end
						end,
						disabled = function()
							return not self.moduleSettings.enabled
						end,
						order = 60,
					},
					deleteMarker = {
						type = "execute",
						name = L["Remove"],
						desc = L["This will remove the marker selected in the 'edit marker' box. This action is irreversible."],
						func = function()
							if self.moduleSettings.markers and lastEditMarkerConfig <= #self.moduleSettings.markers then
								self:RemoveMarker(lastEditMarkerConfig)
							end
						end,
						disabled = function()
							return not self.moduleSettings.enabled
						end,
						order = 70,
					},
				}
			}
		end
		return opts
	end
end

function IceBarElement.prototype:MoveHintGetOffsets()
	local pos = self:GetBarPositionSettings()
	return pos.barHorizontalOffset, pos.barVerticalOffset
end

function IceBarElement.prototype:MoveHintMouseDown()
	IceBarElement.super.prototype.MoveHintMouseDown(self)

	local pos = self:GetBarPositionSettings()

	if IsMouseButtonDown("MiddleButton") then
		if self.moveHintOrigOffset and self.moveHintOrigSide then
			pos.offset = self.moveHintOrigOffset
			pos.side = self.moveHintOrigSide

			self:Redraw()
			IceHUD:NotifyOptionsChange()
			return
		end
	end

	self.moveHintOrigOffset = pos.offset
	self.moveHintOrigSide = pos.side
end

function IceBarElement.prototype:MoveHintMoveBy(dx, dy)
	local pos = self:GetBarPositionSettings()
	if IsAltKeyDown() then
		self:MoveHintMoveTo(pos.barHorizontalOffset + dx, pos.barVerticalOffset + dy)
		return true
	end

	dy = 0
	local threshold = (self.settings.barProportion * self.settings.barWidth) + self.settings.barSpace
	if abs(dx) < threshold then
		return false
	end

	local increase
	if pos.side == IceCore.Side.Left then
		increase = dx < 0
	else
		increase = dx > 0
	end

	pos.offset = pos.offset + (increase and 1 or -1)
	if pos.offset < -10 then
		if pos.side == IceCore.Side.Left then
			pos.side = IceCore.Side.Right
		else
			pos.side = IceCore.Side.Left
		end

		self:Redraw()
	end
	return true
end

function IceBarElement.prototype:MoveHintMoveTo(x, y)
	local pos = self:GetBarPositionSettings()
	pos.barHorizontalOffset = x
	pos.barVerticalOffset = y
end

function IceBarElement.prototype:MoveHintGetTooltip()
	if not self.moveHintTooltip then
		self.moveHintTooltip = "|cffffffff"..self.elementName.."|r\n"..L["|cff9999ffLeft click|r and drag to adjust bar Offset.\n\nHold |cff9999ffAlt/Option|r to adjust Position instead of Offset.\nHold |cff9999ffShift|r to lock vertical position, hold |cff9999ffControl|r to lock horizontal position.\n\n|cff9999ffMiddle click|r to reset to previous position.\n\n|cff9999ffRight click|r to lock in place."]
	end
	return self.moveHintTooltip
end

function IceBarElement.prototype:ShouldReverseFill()
	-- StatusBars take raw values; the fill masks apply reverse/inverse
	if self.barFrame and self.barFrame.isStatusBar then
		return false
	end

	if self:BarFillReverse() then
		return self:BarFillNormal()
	end

	return self:BarFillInverse()
end

function IceBarElement.prototype:SetBarVisibility(visible)
	if visible then
		self.barFrame:Show()
	else
		self.barFrame:Hide()
	end
end

function IceBarElement.prototype:SetBarFramePoints(frame, offset_x, offset_y)
	if frame.isStatusBar and self:LayoutStatusBarFill(frame) then
		return
	end

	local anchor

	frame:ClearAllPoints()
	if self:BarFillInverse() then
		anchor = "TOPLEFT"
	elseif self:BarFillExpand() then
		anchor = "LEFT"
	else
		anchor = "BOTTOMLEFT"
	end

	if self.moduleSettings.rotateBar then
		frame:SetPoint(anchor, self.frame, anchor, offset_y, offset_x)
	else
		frame:SetPoint(anchor, self.frame, anchor, offset_x, offset_y)
	end
end


-- OVERRIDE
function IceBarElement.prototype:Redraw()
	IceBarElement.super.prototype.Redraw(self)
	IceHUD:RefreshOptionsPreview()

	if (not self.moduleSettings.enabled) then
		return
	end

	self.alpha = self.settings.alphaooc
	self:CreateFrame()

	self.frame:SetAlpha(self.alpha)

	self:RepositionMarkers()

	self:UpdateAlphaCurves()
end


function IceBarElement.prototype:UpdateAlphaCurves()
	if not self.oocNotFullCurve then
		return
	end

	local nearlyFullAlpha = self.bTreatEmptyAsFull and 0.00001 or 0.99999
	local fullAlpha = self.bTreatEmptyAsFull and 0.0 or 1.0
	local emptyAlpha = self.bTreatEmptyAsFull and 1.0 or 0.0

	self.oocNotFullCurve:ClearPoints()
	self.oocNotFullCurve:AddPoint(emptyAlpha, self.settings.alphaNotFull)
	self.oocNotFullCurve:AddPoint(nearlyFullAlpha, self.settings.alphaNotFull)
	self.oocNotFullCurve:AddPoint(fullAlpha, self.settings.alphaooc)

	self.oocNotFullCurveBg:ClearPoints()
	self.oocNotFullCurveBg:AddPoint(emptyAlpha, self.settings.alphaNotFullbg)
	self.oocNotFullCurveBg:AddPoint(nearlyFullAlpha, self.settings.alphaNotFullbg)
	self.oocNotFullCurveBg:AddPoint(fullAlpha, self.settings.alphaoocbg)
end


function IceBarElement.prototype:SetPosition(side, offset)
	IceBarElement.prototype.side = side
	IceBarElement.prototype.offset = offset
end


-- 'Protected' methods --------------------------------------------------------

-- OVERRIDE
function IceBarElement.prototype:CreateFrame()
	-- don't call overridden method
	self.alpha = self.settings.alphaooc

	self:CreateBackground()
	self:CreateBar()
	self:CreateTexts()
	if #self.Markers == 0 then
		self:LoadMarkers()
	else
		for i=1, #self.Markers do
			self:UpdateMarker(i)
		end
	end

	self.masterFrame:SetScale(self.moduleSettings.scale)

	if self.moduleSettings.rotateBar then
		self:RotateHorizontal()
	else
		self:ResetRotation()
	end
end

function IceBarElement.prototype:ConditionalSetupUpdate()
	if not self.MyOnUpdateFunc then
		self.MyOnUpdateFunc = function() self:MyOnUpdate() end
	end

	if IceHUD.IceCore:IsUpdateSubscribed(self) then
		return
	end

	if not self.moduleSettings.enabled then
		return
	end

	if self.bManagesOwnUpdateSubscription == nil then
		self.bManagesOwnUpdateSubscription = string.find(self.elementName, "MirrorBar") ~= nil
			or string.find(self.elementName, "PlayerMana") ~= nil
	end

	if not self.bManagesOwnUpdateSubscription then
		IceHUD.IceCore:RequestUpdates(self, self.MyOnUpdateFunc)
	end
end

-- pulled from https://warcraft.wiki.gg/wiki/Applying_affine_transformations_using_SetTexCoord#Simple_rotation_of_square_textures_around_the_center
local s2 = sqrt(2);
local cos, sin, rad = math.cos, math.sin, math.rad;
local function CalculateCorner(angle)
	local r = rad(angle);
	return 0.5 + cos(r) / s2, 0.5 + sin(r) / s2;
end
local function RotateTexture(texture, angle)
	local LRx, LRy = CalculateCorner(angle + 45);
	local LLx, LLy = CalculateCorner(angle + 135);
	local ULx, ULy = CalculateCorner(angle + 225);
	local URx, URy = CalculateCorner(angle - 45);

	texture:SetTexCoord(ULx, ULy, LLx, LLy, URx, URy, LRx, LRy);
end

-- Creates background for the bar
function IceBarElement.prototype:CreateBackground()
	if not self.frame then
		self.frame = CreateFrame("Frame", "IceHUD_"..self.elementName, self.masterFrame)
	end

	self:CreateMoveHintFrame()

	local rotated = self.barFrame and self.barFrame.rotated

	self.frame:SetFrameStrata(IceHUD.IceCore:DetermineStrata(IceElement.belowDefaultStrata))
	local width = self.settings.barWidth + (self.moduleSettings.widthModifier or 0)
	local height = self.settings.barHeight
	if rotated then
		width, height = height, width
	end
	self.frame:SetWidth(width)
	self.frame:SetHeight(height)

	if not self.frame.bg then
		self.frame.bg = self.frame:CreateTexture(nil, "BACKGROUND")
	end

	self.frame.bg:SetTexture(IceElement.TexturePath .. self:GetMyBarBgTextureName() .."BG")
	self.frame.bg:SetBlendMode(self.settings.barBgBlendMode)

	if rotated then
		self.frame.bg:SetAllPoints(self.frame)
		self.frame.bg:SetWidth(self.settings.barHeight)
	else
		self.frame.bg:ClearAllPoints()
		self.frame.bg:SetPoint("BOTTOMLEFT",self.frame,"BOTTOMLEFT")
		self.frame.bg:SetPoint("BOTTOMRIGHT",self.frame,"BOTTOMRIGHT")
		self.frame.bg:SetHeight(self.settings.barHeight)
	end

	if self:GetBarPositionSettings().side == IceCore.Side.Left then
		if rotated then
			RotateTexture(self.frame.bg, 90)
		else
			self.frame.bg:SetTexCoord(1, 0, 0, 1)
		end
	else
		if rotated then
			RotateTexture(self.frame.bg, -90)
		else
			self.frame.bg:SetTexCoord(0, 1, 0, 1)
		end
	end

	self.frame.bg:SetVertexColor(self:GetColor("undef", self.settings.alphabg))

	self.frame:ClearAllPoints()
	self:SetFramePosition()
end


function IceBarElement.prototype:GetBarPositionSettings()
	return self.moduleSettings
end

function IceBarElement.prototype:SetFramePosition()
	local pos = self:GetBarPositionSettings()
	local ownPoint = "LEFT"
	if pos.side == ownPoint then
		ownPoint = "RIGHT"
	end

	-- ofxx = (bar width) + (extra space in between the bars)
	local offx = (self.settings.barProportion * self.settings.barWidth * pos.offset)
		+ (pos.offset * self.settings.barSpace)
	if pos.side == IceCore.Side.Left then
		offx = offx * -1
	end
	offx = offx + (pos.barHorizontalOffset or 0)

	self.frame:SetPoint("BOTTOM"..ownPoint, self.parent, "BOTTOM"..pos.side, offx, pos.barVerticalOffset)
end


-- Creates the actual bar
function IceBarElement.prototype:CreateBar()
	local isNew = not self.barFrame
	self.barFrame = self:BarFactory(self.barFrame, IceElement.defaultStrata, "ARTWORK", "Bar")
	if isNew and self.barFrame.isStatusBar then
		self:SetBarFramePoints(self.barFrame)
	end

	self:SetBarCoord(self.barFrame)

	local texture = self:GetBarTexture()
	if texture then
		texture:SetBlendMode(self.settings.barBlendMode)
	end
	self:SetScale(self.CurrScale, true)
	self:UpdateBar(1, "undef")
end

function IceBarElement.prototype:GetBarTexture()
	return self:GetBarFrameTexture(self.barFrame)
end

function IceBarElement.prototype:GetBarFrameTexture(frame)
	local texture
	if not frame then
		return texture
	end

	if frame.texture then
		return frame.texture
	end

	if frame.isStatusBar then
		texture = frame:GetStatusBarTexture()
	else
		texture = frame.bar
	end

	return texture
end

function IceBarElement.prototype:SetBarColorRGBA(r, g, b, a)
	self:SetBarFrameColorRGBA(self.barFrame, r, g, b, a)
end

function IceBarElement.prototype:SetBarFrameColorRGBA(frame, r, g, b, a)
	local texture = self:GetBarFrameTexture(frame)
	if not texture then
		return
	end

	texture:SetVertexColor(r, g, b, a)
end

local FILL_MASK_TEXTURE = "Interface\\Buttons\\WHITE8X8"
-- a StatusBar fill that rounds to 0px stops updating its rect, so drivers keep at least this much fill
local FILL_PAD = 2
local OPPOSITE_EDGE = { TOP = "BOTTOM", BOTTOM = "TOP", LEFT = "RIGHT", RIGHT = "LEFT" }
local EDGE_OUTWARD = { TOP = {0, 1}, BOTTOM = {0, -1}, LEFT = {-1, 0}, RIGHT = {1, 0} }

local function ApplyStatusBarRange(bar)
	local minValue, maxValue = bar.rangeMin, bar.rangeMax
	if bar.fillPad and IceHUD.CanAccessValue(minValue) and IceHUD.CanAccessValue(maxValue) then
		minValue = minValue - (maxValue - minValue) * bar.fillPad
	end

	bar.baseSetMinMaxValues(bar, minValue, maxValue)
	if bar.fillDriver2 then
		bar.fillDriver2:SetMinMaxValues(minValue, maxValue)
	end
end

local function InstallStatusBarForwarding(bar)
	bar.baseSetMinMaxValues = bar.SetMinMaxValues
	bar.SetMinMaxValues = function(self, minValue, maxValue)
		self.rangeMin, self.rangeMax = minValue, maxValue
		ApplyStatusBarRange(self)
	end

	local baseSetValue = bar.SetValue
	bar.SetValue = function(self, ...)
		baseSetValue(self, ...)
		if self.fillDriver2 then
			self.fillDriver2:SetValue(...)
		end
	end

	local baseSetTimerDuration = bar.SetTimerDuration
	if baseSetTimerDuration then
		bar.SetTimerDuration = function(self, ...)
			baseSetTimerDuration(self, ...)
			if self.fillDriver2 then
				self.fillDriver2:SetTimerDuration(...)
			end
		end
	end
end

local function CreateFillDriver(parent)
	local driver = CreateFrame("StatusBar", nil, parent)
	driver:SetStatusBarTexture(FILL_MASK_TEXTURE)
	driver:GetStatusBarTexture():SetAlpha(0)
	return driver
end

-- Returns a barFrame
function IceBarElement.prototype:BarFactory(barFrame, frameStrata, textureLayer, nameSuffix, nonStatusFrameBar)
	if not IceHUD.IsSecretEnv() then
		nonStatusFrameBar = true
	end

	if not (barFrame) then
		if nonStatusFrameBar then
			barFrame = CreateFrame("Frame", "IceHUD_"..self.elementName.."_"..(nameSuffix or "Bar"), self.frame)
		else
			barFrame = CreateFrame("StatusBar", "IceHUD_"..self.elementName.."_"..(nameSuffix or "Bar"), self.frame)
			barFrame.isStatusBar = true
			InstallStatusBarForwarding(barFrame)
			barFrame:SetMinMaxValues(0, 1)
			barFrame:SetOrientation("VERTICAL")
		end
	end

	barFrame:SetFrameStrata(IceHUD.IceCore:DetermineStrata(frameStrata and frameStrata or IceElement.defaultStrata))
	local width = self.settings.barWidth + (self.moduleSettings.widthModifier or 0)
	local height = self.settings.barHeight
	if barFrame.rotated then
		width, height = height, width
	end
	barFrame:SetWidth(width)
	barFrame:SetHeight(height)

	local layer = textureLayer and textureLayer or "ARTWORK"
	if barFrame.isStatusBar then
		if not barFrame.fillTexture then
			barFrame.fillTexture = barFrame:CreateTexture(nil, layer)
			barFrame:SetStatusBarTexture(barFrame.fillTexture)
			barFrame.texture = barFrame.fillTexture
		end
		barFrame.fillTexture:SetTexture(self:GetBarTexturePath())
		barFrame.fillLayer = layer
		if barFrame.fillVisual then
			barFrame.fillVisual.texture:SetTexture(self:GetBarTexturePath())
		end
	else
		if not barFrame.texture then
			barFrame.texture = barFrame:CreateTexture(nil, layer)
		end
		barFrame.texture:SetTexture(self:GetBarTexturePath())
		barFrame.texture:SetAllPoints(barFrame)
	end
	self:SetBarFramePoints(barFrame)

	return barFrame
end

-- main bar values are raw, so reverse shows the unfilled part; other frames' callers pre-reverse
function IceBarElement.prototype:GetStatusBarFillLayout(frame)
	local expand = self:BarFillExpand() and true or false
	local inverse = self:BarFillInverse() and true or false
	local reverse = self:BarFillReverse() and true or false

	if frame == self.barFrame then
		return expand, inverse, reverse
	end

	local flip = IceHUD:xor(reverse and not frame.fillOverrideReverse, frame.fillTop) and true or false
	return expand, inverse ~= flip, false
end

-- StatusBar texcoords are wrong under reverse fills, so those use the bar as a hidden driver for a mask
function IceBarElement.prototype:LayoutStatusBarFill(frame)
	local expand, fromEnd, complement = self:GetStatusBarFillLayout(frame)
	frame.fillMasked = expand or fromEnd or complement

	if not frame.fillMasked then
		frame:SetReverseFill(false)
		frame.fillTexture:SetAlpha(1)
		frame.texture = frame.fillTexture
		if frame.fillVisual then
			frame.fillVisual:Hide()
			frame.fillDriver2:Hide()
		end
		if frame.fillPad then
			frame.fillPad = nil
			ApplyStatusBarRange(frame)
		end
		return false
	end

	local rotated = frame.rotated and true or false
	local startEdge = rotated and "LEFT" or "BOTTOM"
	local endEdge = rotated and "RIGHT" or "TOP"
	local length = self.settings.barHeight
	if expand then
		length = length / 2
	end
	local thickness = self.settings.barWidth + (self.moduleSettings.widthModifier or 0)
	local bounds = self.frame

	if not frame.fillVisual then
		local visual = CreateFrame("StatusBar", nil, frame)
		visual:SetMinMaxValues(0, 1)
		visual:SetValue(1)
		visual.texture = visual:CreateTexture(nil, frame.fillLayer)
		visual:SetStatusBarTexture(visual.texture)
		visual.mask = visual:CreateMaskTexture()
		-- NEAREST keeps the mask edge hard; linear filtering fades it into the clamped black border
		visual.mask:SetTexture(FILL_MASK_TEXTURE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE", "NEAREST")
		visual.mask:SetSnapToPixelGrid(false)
		visual.mask:SetTexelSnappingBias(0)
		visual.texture:AddMaskTexture(visual.mask)
		frame.fillVisual = visual

		frame.fillDriver2 = CreateFillDriver(frame)
	end

	local visual = frame.fillVisual
	local driver2 = frame.fillDriver2
	local orientation = rotated and "HORIZONTAL" or "VERTICAL"

	visual:SetOrientation(orientation)
	visual:SetRotatesTexture(rotated)
	visual:ClearAllPoints()
	visual:SetAllPoints(bounds)
	visual.texture:SetTexture(self:GetBarTexturePath())
	visual:Show()

	frame.fillTexture:SetAlpha(0)
	frame.texture = visual.texture

	local function placeDriver(driver, originEdge, boundsPoint)
		local outward = EDGE_OUTWARD[originEdge]
		driver:SetOrientation(orientation)
		driver:SetReverseFill(originEdge == endEdge)
		if rotated then
			driver:SetSize(length + FILL_PAD, thickness)
		else
			driver:SetSize(thickness, length + FILL_PAD)
		end
		driver:ClearAllPoints()
		driver:SetPoint(originEdge, bounds, boundsPoint, outward[1] * FILL_PAD, outward[2] * FILL_PAD)
		return driver:GetStatusBarTexture(), OPPOSITE_EDGE[originEdge]
	end

	local lowRegion, lowEdge, highRegion, highEdge
	if expand then
		driver2:Show()
		if complement then
			highRegion, highEdge = placeDriver(frame, endEdge, endEdge)
			lowRegion, lowEdge = placeDriver(driver2, startEdge, startEdge)
		else
			highRegion, highEdge = placeDriver(frame, startEdge, "CENTER")
			lowRegion, lowEdge = placeDriver(driver2, endEdge, "CENTER")
		end
	else
		driver2:Hide()
		local fillRegion, fillEdge = placeDriver(frame, fromEnd and endEdge or startEdge, fromEnd and endEdge or startEdge)
		if fromEnd == complement then
			lowRegion, lowEdge, highRegion, highEdge = bounds, startEdge, fillRegion, fillEdge
		else
			lowRegion, lowEdge, highRegion, highEdge = fillRegion, fillEdge, bounds, endEdge
		end
	end

	visual.mask:ClearAllPoints()
	visual.mask:SetPoint("BOTTOMLEFT", lowRegion, rotated and ("BOTTOM"..lowEdge) or (lowEdge.."LEFT"))
	visual.mask:SetPoint("TOPRIGHT", highRegion, rotated and ("TOP"..highEdge) or (highEdge.."RIGHT"))

	local pad = FILL_PAD / length
	if frame.fillPad ~= pad then
		frame.fillPad = pad
		ApplyStatusBarRange(frame)
	end
	if expand then
		driver2:SetValue(frame:GetValue())
	end

	return true
end

function IceBarElement.prototype:GetBarTexturePath()
	return IceElement.TexturePath .. self:GetMyBarTextureName() .. (self:GetBarPositionSettings().side == IceCore.Side.Left and "-flipped" or "")
end

function IceBarElement.prototype:GetMyBarTextureName()
	if self.moduleSettings.shouldUseOverride and self.moduleSettings.barTextureOverride then
		return self.moduleSettings.barTextureOverride
	else
		return self.settings.barTexture
	end
end

function IceBarElement.prototype:GetMyBarBgTextureName()
	if self.moduleSettings.shouldUseBgOverride and self.moduleSettings.barBgTextureOverride then
		return self.moduleSettings.barBgTextureOverride
	end
	return self:GetMyBarTextureName()
end


function IceBarElement.prototype:CreateTexts()
	if not self.textFrame then
		self.textFrame = CreateFrame("Frame", "IceHUD_"..self.elementName.."_Text", self.masterFrame)
		self.textFrame:SetFrameStrata(IceHUD.IceCore:DetermineStrata(IceElement.aboveDefaultStrata))
	end
	self.frame.bottomUpperText = self:FontFactory(self.moduleSettings.barFontSize, self.textFrame, self.frame.bottomUpperText)
	self.frame.bottomLowerText = self:FontFactory(self.moduleSettings.barFontSize, self.textFrame, self.frame.bottomLowerText)

-- Parnic - commented these out so that they conform to whatever width the string is set to
--	self.frame.bottomUpperText:SetWidth(80)
--	self.frame.bottomLowerText:SetWidth(120)

	self.frame.bottomUpperText:SetHeight(14)
	self.frame.bottomLowerText:SetHeight(14)

	local pos = self:GetBarPositionSettings()
	local ownPoint = pos.side
	if (pos.offset > 1) then
		ownPoint = self:Flip(ownPoint)
	end

	local justify = "RIGHT"
	if ((pos.side == "LEFT" and pos.offset <= 1) or
		(pos.side == "RIGHT" and pos.offset > 1))
	then
		justify = "LEFT"
	end

	if self.moduleSettings.forceJustifyText and self.moduleSettings.forceJustifyText ~= "NONE" then
		ownPoint = self.moduleSettings.forceJustifyText
		justify = self.moduleSettings.forceJustifyText
	end

	self.frame.bottomUpperText:SetJustifyH(justify)
	self.frame.bottomLowerText:SetJustifyH(justify)


	local parentPoint = self:Flip(pos.side)


	local offx = 0
	-- adjust offset for bars where text is aligned to the outer side
	if (pos.offset <= 1) then
		offx = self.settings.barProportion * self.settings.barWidth - offx
	end


	if (pos.side == IceCore.Side.Left) then
		offx = offx * -1
	end

	self.frame.bottomUpperText:ClearAllPoints()
	self.frame.bottomLowerText:ClearAllPoints()

	if self.moduleSettings.textHorizontalOffset ~= nil then
		offx = offx + self.moduleSettings.textHorizontalOffset
	end

	local offy = 0
	if self.moduleSettings.textVerticalOffset ~= nil then
		offy = self.moduleSettings.textVerticalOffset
	end

	local offgap = 0
	if self.moduleSettings.textVerticalGap ~= nil then
		offgap = self.moduleSettings.textVerticalGap
	end

	local textAnchor = ownPoint == "CENTER" and "TOP" or ("TOP" .. ownPoint)

	self.frame.bottomUpperText:SetPoint(textAnchor, self.frame, "BOTTOM"..parentPoint, offx, offy)
	self.frame.bottomLowerText:SetPoint(textAnchor, self.frame, "BOTTOM"..parentPoint, offx, offy - (14 + offgap))

	if (self.moduleSettings.textVisible["upper"]) then
		self.frame.bottomUpperText:Show()
	else
		self.frame.bottomUpperText:Hide()
	end

	if (self.moduleSettings.textVisible["lower"]) then
		self.frame.bottomLowerText:Show()
	else
		self.frame.bottomLowerText:Hide()
	end
end


function IceBarElement.prototype:Flip(side)
	if (side == IceCore.Side.Left) then
		return IceCore.Side.Right
	else
		return IceCore.Side.Left
	end
end

function IceBarElement.prototype:BarFillNormal()
	return self.moduleSettings.inverse == "NORMAL"
end

function IceBarElement.prototype:BarFillExpand()
	return self.moduleSettings.inverse == "EXPAND"
end

function IceBarElement.prototype:BarFillReverse()
	return self.moduleSettings.reverse
end

function IceBarElement.prototype:BarFillInverse()
	return self.moduleSettings.inverse == "INVERSE"
end

-- Rokiyo: bar is the only required argument, scale & top are optional
function IceBarElement.prototype:SetBarCoord(barFrame, scale, top, overrideReverse)
	local interp
	if Enum and Enum.StatusBarInterpolation then
		interp = (self.moduleSettings.shouldAnimate and not self:ShouldReverseFill()) and Enum.StatusBarInterpolation.ExponentialEaseOut or Enum.StatusBarInterpolation.Immediate
	end

	if barFrame.isStatusBar and barFrame ~= self.barFrame then
		top = top and true or false
		overrideReverse = overrideReverse and true or false
		if barFrame.fillTop ~= top or barFrame.fillOverrideReverse ~= overrideReverse then
			barFrame.fillTop = top
			barFrame.fillOverrideReverse = overrideReverse
			self:SetBarFramePoints(barFrame)
		end
	end

	if not IceHUD.CanAccessValue(scale) then
		barFrame:SetValue(scale, interp)
		return
	end

	if not scale then scale = 0 end
	scale = IceHUD:Clamp(scale, 0, 1)

	-- masked fills are padded so an empty fill stays correct, and timer-driven bars leave scale stale
	local shownScale = barFrame.fillMasked and 1 or scale

	if self.moduleSettings.barVisible['bar'] and shownScale == 0 then
		barFrame:Hide()
	end

	if barFrame.SetValue then
		barFrame:SetValue(scale, interp)

		if self.moduleSettings.barVisible['bar'] and shownScale > 0 then
			barFrame:Show()
		end
		return
	end

	local min_y, max_y
	local offset_y = 0

	local reverse = self:BarFillReverse()
	if overrideReverse then
		reverse = false
	end

	if IceHUD:xor(reverse, top) then
		if self:BarFillInverse() then
			min_y = 1 - scale
			max_y = 1
			offset_y = 0 - (self.settings.barHeight * (1 - scale))
		elseif self:BarFillExpand() then
			min_y = 0.5 - (scale * 0.5)
			max_y = 0.5 + (scale * 0.5)
		else
			min_y = 0
			max_y = scale
			offset_y = (self.settings.barHeight * (1 - scale))
		end
	else
		if self:BarFillInverse() then
			min_y = 0
			max_y = scale
		elseif self:BarFillExpand() then
			min_y = 0.5 - (scale * 0.5)
			max_y = 0.5 + (scale * 0.5)
		else
			min_y = 1-scale
			max_y = 1
		end
	end

	self:SetPlainBarSegment(barFrame, min_y, max_y, offset_y, self.settings.barHeight * scale)
	self.ActualScale = scale

	if self.moduleSettings.barVisible['bar'] and scale > 0 then
		barFrame:Show()
	end
end

local RotatedAnchor = { BOTTOMLEFT = "TOPLEFT", TOPLEFT = "TOPRIGHT", LEFT = "TOP" }

-- a rotated StatusBar leaves plain frames vertical, so lay them out along the rotated axis ourselves
function IceBarElement.prototype:SetPlainBarSegment(barFrame, minY, maxY, offsetY, length)
	local texture = self:GetBarFrameTexture(barFrame)
	if not self.barFrame.rotated then
		texture:SetTexCoord(0, 1, minY, maxY)
		self:SetBarFramePoints(barFrame, 0, offsetY)
		barFrame:SetHeight(length)
		return
	end

	local anchor
	if self:BarFillInverse() then
		anchor = "TOPLEFT"
	elseif self:BarFillExpand() then
		anchor = "LEFT"
	else
		anchor = "BOTTOMLEFT"
	end
	anchor = RotatedAnchor[anchor]

	texture:SetTexCoord(0, maxY, 1, maxY, 0, minY, 1, minY)
	barFrame:ClearAllPoints()
	barFrame:SetPoint(anchor, self.frame, anchor, offsetY or 0, 0)
	barFrame:SetWidth(length)
	barFrame:SetHeight(self.settings.barWidth + (self.moduleSettings.widthModifier or 0))
end

function IceBarElement.prototype:SetScale(inScale, force, skipLerp)
	if not IceHUD.CanAccessValue(inScale) or not IceHUD.CanAccessValue(self.CurrScale) then
		self.CurrScale = inScale
		self:SetBarCoord(self.barFrame, self.CurrScale)
		return
	end

	local oldScale = self.ActualScale

	if not skipLerp then
		self.CurrScale = self:LerpScale(inScale)
	else
		self.CurrScale = inScale
	end
	self.CurrScale = IceHUD:Clamp(self.CurrScale, 0, 1)

	if force or oldScale ~= self.CurrScale then
		local scale = self.CurrScale
		if self:BarFillReverse() and not self.barFrame.isStatusBar then
			scale = 1 - scale
		end

		self:SetBarCoord(self.barFrame, scale)
	end

	if IceHUD.CanAccessValue(self.CurrScale) and IceHUD.CanAccessValue(inScale) then
		if not self:IsFull(self.CurrScale) or not self:IsFull(inScale) then
			self:ConditionalSetupUpdate()
		else
			if self.CurrScale == self.DesiredScale then
				IceHUD.IceCore:RequestUpdates(self, nil)
			end
		end
	end
end


function IceBarElement.prototype:LerpScale(scale)
	if not self.moduleSettings.shouldAnimate then
		return scale
	end

	local now = GetTime()

	if self.CurrLerpTime < self.moduleSettings.desiredLerpTime then
		self.CurrLerpTime = self.CurrLerpTime + (now - (self.lastLerpTime or now))
	end

	self.lastLerpTime = now

	if self.CurrLerpTime > self.moduleSettings.desiredLerpTime then
		self.CurrLerpTime = self.moduleSettings.desiredLerpTime
	elseif self.CurrLerpTime < self.moduleSettings.desiredLerpTime then
		return self.LastScale + ((self.DesiredScale - self.LastScale) * (self.CurrLerpTime / self.moduleSettings.desiredLerpTime))
	end

	return scale
end

function IceBarElement.prototype:IsHealthBar()
	return false
end

function IceBarElement.prototype:IsPowerBar()
	return nil
end

function IceBarElement.prototype:UpdateAlpha(scale)
	local useTargetAlpha = self.target and not self:AlphaPassThroughTarget()
	local useNotFullAlpha = self:UseTargetAlpha(scale)
	if self.combat then
		self.alpha = self.settings.alphaic
		self.backgroundAlpha = self.settings.alphaicbg
	elseif useTargetAlpha then
		self.alpha = self.settings.alphaTarget
		self.backgroundAlpha = self.settings.alphaTargetbg
	elseif useNotFullAlpha == nil and self.unit and self.oocNotFullCurve then
		local curveAlpha, curveBgalpha

		if self:IsHealthBar() and UnitHealthPercent then
			curveAlpha = UnitHealthPercent(self.unit, true, self.oocNotFullCurve)
			curveBgalpha = UnitHealthPercent(self.unit, true, self.oocNotFullCurveBg)
		end
		local powerType = self:IsPowerBar()
		if powerType and UnitPowerPercent then
			curveAlpha = UnitPowerPercent(self.unit, powerType, true, self.oocNotFullCurve)
			curveBgalpha = UnitPowerPercent(self.unit, powerType, true, self.oocNotFullCurveBg)
		end

		if curveAlpha then
			self.alpha = curveAlpha
		end
		if curveBgalpha then
			self.backgroundAlpha = curveBgalpha
		end
	elseif useNotFullAlpha then
		self.alpha = self.settings.alphaNotFull
		self.backgroundAlpha = self.settings.alphaNotFullbg
	else
		self.alpha = self.settings.alphaooc
		self.backgroundAlpha = self.settings.alphaoocbg
	end

	-- post-process override for the bar alpha to be 1 (ignoring BG alpha for now)
	if self.moduleSettings.alwaysFullAlpha or self:IsInConfigMode() then
		self.alpha = 1
	end
end

function IceBarElement.prototype:ApplyColor(color)
	local r, g, b = self.settings.backgroundColor.r, self.settings.backgroundColor.g, self.settings.backgroundColor.b
	if self.settings.backgroundToggle then
		r, g, b = self:GetColor(color)
	end

	self.frame.bg:SetVertexColor(r, g, b, self.backgroundAlpha)
	self:SetBarColorRGBA(self:GetColor(color))
	if self.moduleSettings.markers then
		for i=1, #self.Markers do
			local markerColor = self.moduleSettings.markers[i].color
			self.Markers[i].texture:SetVertexColor(markerColor.r, markerColor.g, markerColor.b, self.alpha)
		end
	end
end

function IceBarElement.prototype:UpdateBar(scale, color)
	self.frame:SetAlpha(1)
	self:UpdateAlpha(scale)

	self:ApplyColor(color)

	if not IceHUD.CanAccessValue(scale) or not IceHUD.CanAccessValue(self.DesiredScale) then
		self.DesiredScale = scale
	elseif self.DesiredScale ~= scale then
		self.DesiredScale = scale
		self.CurrLerpTime = 0
		self.lastLerpTime = GetTime()
		self.LastScale = self.CurrScale
	end

	self:SetScale(self.DesiredScale)

	if not self.moduleSettings.barVisible['bg'] then
		self.frame.bg:Hide()
	else
		self.frame.bg:Show()
	end

	local shouldShowBar = self.moduleSettings.barVisible['bar']
	local renderedScale = self.CurrScale
	if IceHUD.CanAccessValue(renderedScale) and self:BarFillReverse() then
		renderedScale = 1 - renderedScale
	end

	-- Keep a zero-height texture bar hidden until SetBarCoord() has applied
	-- its first positive geometry. Secret StatusBars remain visible so they
	-- can receive values that Lua isn't allowed to inspect.
	if shouldShowBar
		and not self.barFrame.fillMasked
		and IceHUD.CanAccessValue(renderedScale)
		and renderedScale == 0 then
		shouldShowBar = false
	end

	self:SetBarVisibility(shouldShowBar)

	if DogTag ~= nil and self.moduleSettings.usesDogTagStrings then
		DogTag:UpdateAllForFrame(self.frame)
	end

	self:SetTextAlpha()
end


function IceBarElement.prototype:UseTargetAlpha(scale)
	if not IceHUD.CanAccessValue(scale) then
		return nil
	end

	return not self:IsFull(scale)
end

function IceBarElement.prototype:IsFull(scale)
	if not IceHUD.CanAccessValue(scale) then
		return false
	end

	if self.reverse then
		scale = 1 - scale
	end

	if not self.bTreatEmptyAsFull then
		return scale and scale == 1
	else
		return scale and scale == 0
	end
end


-- Bottom line 1
function IceBarElement.prototype:SetBottomText1(text, color)
	if not (self.moduleSettings.textVisible["upper"]) then
		return
	end

	if not (color) then
		color = "Text"
	end

	local alpha = self.alpha

	if IceHUD.CanAccessValue(self.alpha) and self.alpha > 0 then
		-- boost text alpha a bit to make it easier to see
		alpha = self.alpha + 0.1

		if (alpha > 1) then
			alpha = 1
		end
	end

	if self.moduleSettings.lockUpperTextAlpha and (not IceHUD.CanAccessValue(self.alpha) or self.alpha > 0) then
		alpha = 1
	end

	if not self.textColorOverride then
		self.frame.bottomUpperText:SetTextColor(self:GetColor(color, alpha))
	end
	self.frame.bottomUpperText:SetText(text)
	self.frame.bottomUpperText:SetWidth(0)
end


-- Bottom line 2
function IceBarElement.prototype:SetBottomText2(text, color, alpha)
	if not (self.moduleSettings.textVisible["lower"]) then
		return
	end

	if not (color) then
		color = "Text"
	end
	if not (alpha) then
		-- boost text alpha a bit to make it easier to see
		if IceHUD.CanAccessValue(self.alpha) and self.alpha > 0 then
			alpha = self.alpha + 0.1

			if (alpha > 1) then
				alpha = 1
			end
		end
	end

	if self.moduleSettings.lockLowerTextAlpha and (not IceHUD.CanAccessValue(self.alpha) or self.alpha > 0) then
		alpha = 1
	end

	if not self.textColorOverride then
		self.frame.bottomLowerText:SetTextColor(self:GetColor(color, alpha))
	end
	self.frame.bottomLowerText:SetText(text)
	self.frame.bottomLowerText:SetWidth(0)
end

function IceBarElement.prototype:SetCustomTextColor(fontInstance, colorTable)
	if not fontInstance or not colorTable or type(colorTable) ~= "table" then
		return
	end

	fontInstance:SetTextColor(colorTable.r, colorTable.g, colorTable.b)
end

function IceBarElement.prototype:SetTextAlpha()
	local textAlpha
	if IceHUD.CanAccessValue(self.alpha) then
		textAlpha = math.min(self.alpha > 0 and self.alpha + 0.1 or 0, 1)
	else
		textAlpha = self.alpha
	end

	local forceUpperFullAlpha = self.moduleSettings.lockUpperTextAlpha and (not IceHUD.CanAccessValue(textAlpha) or textAlpha > 0)
	local forceLowerFullAlpha = self.moduleSettings.lockLowerTextAlpha and (not IceHUD.CanAccessValue(textAlpha) or textAlpha > 0)

	if self.frame.bottomUpperText then
		self.frame.bottomUpperText:SetAlpha(forceUpperFullAlpha and 1 or textAlpha)
	end
	if self.frame.bottomLowerText then
		self.frame.bottomLowerText:SetAlpha(forceLowerFullAlpha and 1 or textAlpha)
	end
end


function IceBarElement.prototype:GetFormattedText(value1, value2)
	local color = "ffcccccc"

	local bLeft = ""
	local bRight = ""

	if (self.moduleSettings.brackets) then
		bLeft = "["
		bRight = "]"
	end


	if not (value2) then
		return string.format("|c%s%s|r%s|c%s%s|r", color, bLeft, value1, color, bRight)
	end
	return string.format("|c%s%s|r%s|c%s/|r%s|c%s%s|r", color, bLeft, value1, color, value2, color, bRight)
end

function IceBarElement.prototype:SetScaledColor(colorVar, percent, maxColor, minColor)
	colorVar.r = ((maxColor.r - minColor.r) * percent) + minColor.r
	colorVar.g = ((maxColor.g - minColor.g) * percent) + minColor.g
	colorVar.b = ((maxColor.b - minColor.b) * percent) + minColor.b
end

function IceBarElement.prototype:Round(num)
	if AbbreviateNumbers then
		return AbbreviateNumbers(num)
	end

	if (num > 1000000) then
		return IceHUD:MathRound(num/1000000, 1) .. "M"
	end
	if (num > 1000) then
		return IceHUD:MathRound(num/1000, 1) .. "k"
	end
	return num
end

-- To be overridden
function IceBarElement.prototype:Update()
end

function IceBarElement.prototype:MyOnUpdate()
	self:SetScale(self.DesiredScale)
end

function IceBarElement.prototype:RotateHorizontal()
	if self.barFrame.isStatusBar then
		if not self.barFrame.rotated then
			self.barFrame:SetRotatesTexture(true)
			self.barFrame:SetOrientation("HORIZONTAL")
			self.barFrame.rotated = true
			self:SetBarFramePoints(self.barFrame)
			self:RepositionMarkers()
		end
	else
		self:RotateFrame(self.frame)
	end
end

function IceBarElement.prototype:ResetRotation()
	if self.frame.anim then
		self.frame.anim:Stop()
	end
	---@diagnostic disable-next-line: undefined-field
	if self.frame.bg.anim then
		---@diagnostic disable-next-line: undefined-field
		self.frame.bg.anim:Stop()
	end
	if self.barFrame.anim then
		self.barFrame.anim:Stop()
	end
	for i=1, #self.Markers do
		self.Markers[i]:Show()
	end

	if self.barFrame.rotated then
		self.barFrame:SetRotatesTexture(false)
		self.barFrame:SetOrientation("VERTICAL")
		self.barFrame.rotated = false
		self:SetBarFramePoints(self.barFrame)
		for i=1, #self.Markers do
			self:UpdateMarker(i)
		end
		self:RepositionMarkers()
	end
end

function IceBarElement.prototype:RotateFrame(frame)
	if not frame then
		return
	end

	if frame.anim == nil then
		local grp = frame:CreateAnimationGroup()
		local rot = grp:CreateAnimation("Rotation")
		rot:SetStartDelay(0)
		rot:SetEndDelay(5)
		rot:SetOrder(1)
		rot:SetDuration(0.001)
		rot:SetDegrees(-90)
		grp.rot = rot
		frame.anim = grp
	end

	local anchorPoint
	if self:BarFillInverse() then
		anchorPoint = "TOPLEFT"
	elseif self:BarFillExpand() then
		anchorPoint = "LEFT"
	else
		anchorPoint = "BOTTOMLEFT"
	end

	frame.anim.rot:SetOrigin(anchorPoint, 0, 0)
	frame.anim.rot:SetScript("OnUpdate", function(anim) if anim:GetProgress() >= 1 then anim:Pause() anim:SetScript("OnUpdate", nil) end end)
	frame.anim:Play()
end

function IceBarElement.prototype:NotifyBarOverrideChanged()
	for i=1, #self.Markers do
		self.Markers[i].texture:SetTexture(self:GetBarTexturePath())
	end
end

function IceBarElement.prototype:RepositionMarkers()
	for idx=1,#self.Markers do
		self:PositionMarker(idx, self.moduleSettings.markers[idx].position)
	end
end

function IceBarElement.prototype:ClearMarkers()
	for idx=#self.Markers,1,-1 do
		self:RemoveMarker(idx, true)
	end
end

function IceBarElement.prototype:AddNewMarker(inPosition, inColor, inHeight)
	if not self.moduleSettings.markers then
		self.moduleSettings.markers = {}
	end

	local idx = #self.moduleSettings.markers + 1
	self.moduleSettings.markers[idx] = {
		position = inPosition,
		color = {r=inColor.r, g=inColor.g, b=inColor.b, a=1},
		height = inHeight,
	}
	self:CreateMarker(idx)
end

function IceBarElement.prototype:EditMarker(idx, inPosition, inColor, inHeight)
	assert(idx > 0 and #self.Markers >= idx and self.Markers[idx] and self.Markers[idx].texture and #self.moduleSettings.markers >= idx,
		"Bad marker passed to EditMarker. idx="..idx..", #Markers="..#self.Markers..", #settings.markers="..#self.moduleSettings.markers)
	self.moduleSettings.markers[idx] = {
		position = inPosition,
		color = {r=inColor.r, g=inColor.g, b=inColor.b, a=1},
		height = inHeight,
	}
	self:CreateMarker(idx)
end

function IceBarElement.prototype:RemoveMarker(idx, bSkipSettings)
	assert(idx > 0 and #self.Markers >= idx and self.Markers[idx] and self.Markers[idx].texture and #self.moduleSettings.markers >= idx,
		"Bad marker passed to RemoveMarker. idx="..idx..", #Markers="..#self.Markers..", #settings.markers="..#self.moduleSettings.markers)
	self.Markers[idx]:Hide()
	table.remove(self.Markers, idx)
	if lastEditMarkerConfig > #self.Markers then
		lastEditMarkerConfig = math.max(#self.Markers, 1)
	end
	if not bSkipSettings then
		table.remove(self.moduleSettings.markers, idx)
	end
end

function IceBarElement.prototype:CreateMarker(idx)
	if self.Markers[idx] ~= nil then
		self.Markers[idx]:Hide()
		self.Markers[idx].texture = nil
		self.Markers[idx] = nil
	end

	self.Markers[idx] = self:BarFactory(self.Markers[idx], "MEDIUM", "OVERLAY", "Marker"..idx, true)

	local color = self.moduleSettings.markers[idx].color
	self:SetBarFrameColorRGBA(self.Markers[idx], color.r, color.g, color.b, self.alpha)

	self:UpdateMarker(idx)
	self:PositionMarker(idx, self.moduleSettings.markers[idx].position)
end

function IceBarElement.prototype:UpdateMarker(idx)
	assert(idx > 0 and #self.Markers >= idx and self.Markers[idx] and self.Markers[idx].texture and #self.moduleSettings.markers >= idx,
		"Bad marker passed to UpdateMarker. idx="..idx..", #Markers="..#self.Markers..", #settings.markers="..#self.moduleSettings.markers)
	self.Markers[idx]:SetWidth(self.settings.barWidth + (self.moduleSettings.widthModifier or 0))
	self.Markers[idx]:SetHeight(self.moduleSettings.markers[idx].height)
	if self.barFrame.rotated then
		self:PositionMarker(idx, self.moduleSettings.markers[idx].position)
	end
end

function IceBarElement.prototype:PositionMarker(idx, pos)
	assert(idx > 0 and #self.Markers >= idx and self.Markers[idx] and self.Markers[idx].texture and #self.moduleSettings.markers >= idx,
		"Bad marker passed to PositionMarker. idx="..idx..", #Markers="..#self.Markers..", #settings.markers="..#self.moduleSettings.markers)

	local min_y, max_y, offset_y
	local heightScale = (self.moduleSettings.markers[idx].height / self.settings.barHeight)

	if self:BarFillInverse() then
		offset_y = 0 - (self.settings.barHeight * pos)
		min_y = IceHUD:Clamp(pos, 0, 1)
		max_y = IceHUD:Clamp(pos+heightScale, 0, 1)
	elseif self:BarFillExpand() then
		pos = pos + ((1-pos) * 0.5)
		heightScale = heightScale * 0.5
		offset_y = self.settings.barHeight * (pos - 0.5)
		min_y = IceHUD:Clamp(1-pos-(heightScale), 0, 1)
		max_y = IceHUD:Clamp(1-pos+(heightScale), 0, 1)
	else
		offset_y = (self.settings.barHeight * pos)
		min_y = IceHUD:Clamp(1-pos-heightScale, 0, 1)
		max_y = IceHUD:Clamp(1-pos, 0, 1)
	end

	self:SetPlainBarSegment(self.Markers[idx], min_y, max_y, offset_y, self.moduleSettings.markers[idx].height)
	self.Markers[idx].texture:Show()
end

function IceBarElement.prototype:LoadMarkers()
	self.Markers = {}

	if not self.moduleSettings.markers then
		return
	end

	for i=1, #self.moduleSettings.markers do
		self:CreateMarker(i)
	end
end
