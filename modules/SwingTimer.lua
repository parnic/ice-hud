local L = LibStub("AceLocale-3.0"):GetLocale("IceHUD", false)
local SwingTimer = IceCore_CreateClass(IceBarElement)

-- WoW Forever reports every swing itself, so the bar is driven by the client's own timing.
-- Everywhere else it has to be inferred: the combat log says when a swing landed and
-- UnitAttackSpeed says how long the next one takes.
local nativeSwingTypes = IceHUD.HasNativeSwingTimer and {
	MainHand = Enum.PlayerSwingType.MainHand,
	OffHand = Enum.PlayerSwingType.OffHand,
	Ranged = Enum.PlayerSwingType.Ranged,
} or nil

-- Where isOffHand sits, after the eleven arguments every combat log event starts with.
--
-- SWING_MISSED is a plain suffix event, so its position is fixed: missType, isOffHand.
--
-- SWING_DAMAGE is not. It is an advanced-log event, and MoP inserts seventeen parameters
-- between the base arguments and the payload, so a fixed 21 lands inside that block on 5.x and
-- later rather than on isOffHand. The .toc covers 50504, where this path is the one that runs
-- (no Enum.PlayerSwingType, and the secret environment that rules the combat log out is retail
-- only), and a number read from the advanced block is truthy, so every main-hand swing would
-- have looked like an off-hand one and the bar would never have started there.
--
-- Nothing is inserted AFTER the payload, so for SWING_DAMAGE the last argument is the one
-- position that holds on every flavour.
local LAST_ARGUMENT = true
local offHandArg = {
	SWING_DAMAGE = LAST_ARGUMENT,
	SWING_MISSED = 13,
}

-- Ranged is only offered where the client reports it; nothing in the combat log says when
-- an auto shot went out, and UnitRangedDamage alone cannot tell you where in the cycle you are.
local handNames = {
	MainHand = L["Main Hand"],
	OffHand = L["Off Hand"],
}
if IceHUD.HasNativeSwingTimer then
	handNames.Ranged = L["Ranged"]
end

local STOP_COLOR = {0.90, 0.16, 0.16}
local MOVING_COLOR = {1.00, 0.75, 0.16}
local LINE_COLOR = {1, 1, 1}
local LINE_HEIGHT = 2
local MAX_LAG = 1
local MAX_LATE = 2

-- Constructor --
function SwingTimer.prototype:init(name, defaultHand, defaultOffset, defaultColor)
	SwingTimer.super.prototype.init(self, name or "SwingTimer")

	self.unit = "player"
	self.startTime = nil
	self.duration = nil
	self.defaultHand = defaultHand or "MainHand"
	self.defaultOffset = defaultOffset or 7

	local color = defaultColor or {0.9, 0.6, 0.1}
	self:SetDefaultColor(self.elementName, color[1], color[2], color[3])
end

-- OVERRIDE
function SwingTimer.prototype:Enable(core)
	SwingTimer.super.prototype.Enable(self, core)

	self.unitGUID = UnitGUID(self.unit)

	if IceHUD.HasNativeSwingTimer then
		self:RegisterEvent("PLAYER_SWING", "PlayerSwing")
	else
		self:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED", "CombatLogEvent")
		self:RegisterEvent("UNIT_ATTACK_SPEED", "AttackSpeedChanged")
	end

	if IceHUD.HasNativeSwingTimer then
		self.isMoving = false
		-- nil until the first event, and treated as shooting
		self.autoRepeat = nil
		pcall(self.RegisterEvent, self, "PLAYER_STARTED_MOVING", "MovementChanged")
		pcall(self.RegisterEvent, self, "PLAYER_STOPPED_MOVING", "MovementChanged")
		pcall(self.RegisterEvent, self, "START_AUTOREPEAT_SPELL", "AutoRepeatChanged")
		pcall(self.RegisterEvent, self, "STOP_AUTOREPEAT_SPELL", "AutoRepeatChanged")
	end

	self:Show(false)

	self.frame:SetFrameStrata(IceHUD.IceCore:DetermineStrata(IceElement.defaultStrata))
end

-- OVERRIDE
function SwingTimer.prototype:GetDefaultSettings()
	local settings = SwingTimer.super.prototype.GetDefaultSettings(self)

	settings["enabled"] = false
	settings["side"] = IceCore.Side.Left
	settings["offset"] = self.defaultOffset
	settings["shouldAnimate"] = false
	settings["hideAnimationSettings"] = true
	settings["lowThreshold"] = 0
	settings["usesDogTagStrings"] = false
	settings["bHideMarkerSettings"] = true
	settings["bAllowExpand"] = false
	settings["hand"] = self.defaultHand
	settings["showRemaining"] = true
	settings["huntersOnly"] = false
	settings["showStopZone"] = true
	settings["stopWindow"] = 0.5
	settings["stopUseLag"] = true
	settings["stopMargin"] = 0.05

	return settings
end

-- OVERRIDE
function SwingTimer.prototype:GetOptions()
	local opts = SwingTimer.super.prototype.GetOptions(self)

	opts["lowThreshold"] = nil

	opts["hand"] = {
		type = 'select',
		name = L["Weapon"],
		desc = L["Which weapon's swing to track"],
		values = handNames,
		get = function()
			return self.moduleSettings.hand
		end,
		set = function(info, v)
			self.moduleSettings.hand = v
			self:StopSwing()
		end,
		disabled = function()
			return not self.moduleSettings.enabled
		end,
		order = 21,
	}

	opts["showRemaining"] = {
		type = 'toggle',
		name = L["Show time remaining"],
		desc = L["Whether to print the seconds left until the next swing under the bar."],
		get = function()
			return self.moduleSettings.showRemaining
		end,
		set = function(info, v)
			self.moduleSettings.showRemaining = v
			if not v then
				self:SetBottomText1()
			end
		end,
		disabled = function()
			return not self.moduleSettings.enabled
		end,
		order = 22,
	}

	opts["huntersOnly"] = {
		type = 'toggle',
		name = L["Hunters only"],
		desc = L["Only show this bar on hunters. Useful when several characters share a profile."],
		get = function()
			return self.moduleSettings.huntersOnly
		end,
		set = function(info, v)
			self.moduleSettings.huntersOnly = v
			self:StopSwing()
		end,
		disabled = function()
			return not self.moduleSettings.enabled
		end,
		order = 23,
	}

	if handNames.Ranged then
		local function notRanged()
			return self:TrackedHand() ~= "Ranged"
		end
		local function zoneOff()
			return not self.moduleSettings.enabled or not self.moduleSettings.showStopZone
		end

		opts["showStopZone"] = {
			type = 'toggle',
			name = L["Show when to stop moving"],
			desc = L["Marks the end of the ranged swing, when you have to stand still for the shot to go off in time. Red means stand still, amber means you are moving and delaying the shot."],
			get = function()
				return self.moduleSettings.showStopZone
			end,
			set = function(info, v)
				self.moduleSettings.showStopZone = v
				self:StopSwing()
			end,
			disabled = function()
				return not self.moduleSettings.enabled
			end,
			hidden = notRanged,
			order = 24,
		}

		opts["stopWindow"] = {
			type = 'range',
			name = L["Stand still time"],
			desc = L["Seconds you have to stand still before the shot."],
			min = 0, max = 1, step = 0.05,
			get = function()
				return self.moduleSettings.stopWindow
			end,
			set = function(info, v)
				self.moduleSettings.stopWindow = v
			end,
			disabled = zoneOff,
			hidden = notRanged,
			order = 25,
		}

		opts["stopUseLag"] = {
			type = 'toggle',
			name = L["Add my lag"],
			desc = L["Starts the stand still zone earlier by your world latency, so that the server sees you stop in time."],
			get = function()
				return self.moduleSettings.stopUseLag
			end,
			set = function(info, v)
				self.moduleSettings.stopUseLag = v
			end,
			disabled = zoneOff,
			hidden = notRanged,
			order = 26,
		}

		opts["stopMargin"] = {
			type = 'range',
			name = L["Safety margin"],
			desc = L["Extra seconds added to the stand still zone, to cover small lag spikes."],
			min = 0, max = 0.5, step = 0.01,
			get = function()
				return self.moduleSettings.stopMargin
			end,
			set = function(info, v)
				self.moduleSettings.stopMargin = v
			end,
			disabled = zoneOff,
			hidden = notRanged,
			order = 27,
		}
	end

	return opts
end

-- The bar fills as the next swing recharges, so a full bar is the normal resting state
-- between swings rather than something to fade out.
function SwingTimer.prototype:IsFull(scale)
	return false
end

-- Falls back to the main hand so a profile carrying Ranged over from a Forever client
-- still resolves to something this one can track.
function SwingTimer.prototype:TrackedHand()
	local hand = self.moduleSettings.hand
	return handNames[hand] and hand or "MainHand"
end

-- Length of the tracked weapon's swing, for the clients that do not report it per swing.
function SwingTimer.prototype:GetSwingDuration()
	local mainSpeed, offSpeed = UnitAttackSpeed(self.unit)
	local speed = self:TrackedHand() == "OffHand" and offSpeed or mainSpeed
	return speed and speed > 0 and speed or nil
end

function SwingTimer.prototype:IsAllowedForClass()
	return not self.moduleSettings.huntersOnly or select(2, UnitClass("player")) == "HUNTER"
end

function SwingTimer.prototype:UsesStopZone()
	return IceHUD.HasNativeSwingTimer and self.moduleSettings.showStopZone and self:TrackedHand() == "Ranged"
end

function SwingTimer.prototype:MovementChanged(event)
	self.isMoving = event == "PLAYER_STARTED_MOVING"
end

function SwingTimer.prototype:AutoRepeatChanged(event)
	self.autoRepeat = event == "START_AUTOREPEAT_SPELL"
end

-- The swing event arrives half a round trip late and the stop takes the other half to reach the server
function SwingTimer.prototype:GetStopTime()
	local lag = 0
	if self.moduleSettings.stopUseLag then
		local world = select(4, GetNetStats())
		if world and IceHUD.CanAccessValue(world) then
			lag = IceHUD:Clamp(world / 1000, 0, MAX_LAG)
		end
	end

	return self.moduleSettings.stopWindow + lag + self.moduleSettings.stopMargin
end

function SwingTimer.prototype:DrawSegment(segment, from, to, color, alpha)
	if to - from <= 0.001 then
		segment:Hide()
		return
	end

	if self:BarFillReverse() then
		from, to = 1 - to, 1 - from
	end

	local height = self.settings.barHeight
	if self:BarFillInverse() then
		self:SetPlainBarSegment(segment, from, to, -height * from, height * (to - from))
	else
		self:SetPlainBarSegment(segment, 1 - to, 1 - from, height * from, height * (to - from))
	end
	self:SetBarFrameColorRGBA(segment, color[1], color[2], color[3], alpha)
	segment:Show()
end

function SwingTimer.prototype:HideStopZone()
	if self.stopZone then
		self.stopZone:Hide()
		self.stopZoneLit:Hide()
		self.stopLine:Hide()
	end
end

function SwingTimer.prototype:UpdateStopZone(progress)
	local stopAt = self.stopAt
	local color = STOP_COLOR
	if self.isMoving and progress >= stopAt then
		color = MOVING_COLOR
	end

	self:DrawSegment(self.stopZoneLit, stopAt, progress, color, 1)
	self:DrawSegment(self.stopZone, math.max(stopAt, progress), 1, color, 0.35)
	self:DrawSegment(self.stopLine, stopAt, math.min(stopAt + LINE_HEIGHT / self.settings.barHeight, 1), LINE_COLOR, 0.9)
end

function SwingTimer.prototype:StartSwing(duration)
	if not duration or duration <= 0 or not self:IsAllowedForClass() then
		return
	end

	self.startTime = GetTime()
	self.duration = duration
	self.stopAt = self:UsesStopZone() and IceHUD:Clamp(1 - self:GetStopTime() / duration, 0, 1) or nil
	self:HideStopZone()

	self:HideStaleFill()
	self:UpdateBar(0, self.elementName)
	self:Show(true)
	self:ConditionalSetupUpdate()
end

-- Config mode keeps the bar up whether or not a swing is running, and a swing that is still
-- running keeps it up after config mode ends.
function SwingTimer.prototype:ShouldShowBar()
	return self:IsInConfigMode() or self.startTime ~= nil
end

-- Every swing hides the empty bar and shows it again a frame later, and a StatusBar draws the
-- fill it had before being hidden for its first frame back, so keep it invisible until that passes.
function SwingTimer.prototype:HideStaleFill()
	if not self.barFrame.isStatusBar then
		return
	end

	self.barFrame:SetAlpha(0)
	self.revealPending = true
end

function SwingTimer.prototype:RevealFill()
	if not self.revealPending or not self.barFrame:IsShown() then
		return
	end

	self.revealPending = nil
	C_Timer.After(0, function()
		self.barFrame:SetAlpha(1)
	end)
end

function SwingTimer.prototype:StopSwing()
	self.startTime = nil
	self.duration = nil
	self.stopAt = nil
	self:HideStopZone()
	self.revealPending = nil
	self.barFrame:SetAlpha(1)

	-- Hand the label IceCore put under the bar back to it, now that there is no time to show.
	self:SetBottomText1(self:IsInConfigMode() and self.elementName or nil)
	self:Show(self:ShouldShowBar())
	IceHUD.IceCore:RequestUpdates(self, nil)
end

function SwingTimer.prototype:PlayerSwing(event, swingDuration, swingType)
	if swingType ~= nativeSwingTypes[self:TrackedHand()] then
		return
	end

	self:StartSwing(swingDuration)
end

function SwingTimer.prototype:CombatLogEvent()
	local _, subevent, _, sourceGUID = CombatLogGetCurrentEventInfo()
	local argIdx = offHandArg[subevent]
	if not argIdx or sourceGUID ~= self.unitGUID then
		return
	end

	if argIdx == LAST_ARGUMENT then
		argIdx = select("#", CombatLogGetCurrentEventInfo())
	end

	local isOffHand = select(argIdx, CombatLogGetCurrentEventInfo()) and true or false
	if isOffHand ~= (self:TrackedHand() == "OffHand") then
		return
	end

	self:StartSwing(self:GetSwingDuration())
end

-- Haste that lands mid-swing stretches or shrinks what is left of it rather than restarting
-- the swing, so keep the elapsed fraction and re-scale around it.
function SwingTimer.prototype:AttackSpeedChanged(event, unit)
	if unit ~= self.unit or not self.startTime or not self.duration then
		return
	end

	local newDuration = self:GetSwingDuration()
	if not newDuration or newDuration <= 0 then
		return
	end

	local elapsed = GetTime() - self.startTime
	local remaining = (self.duration - elapsed) * (newDuration / self.duration)

	self.duration = newDuration
	self.startTime = GetTime() - (newDuration - remaining)
end

-- OVERRIDE
function SwingTimer.prototype:MyOnUpdate()
	SwingTimer.super.prototype.MyOnUpdate(self)

	if not self.startTime or not self.duration then
		return
	end

	local remaining = self.startTime + self.duration - GetTime()
	local stopAt = self.autoRepeat ~= false and self.stopAt or nil

	-- Moving holds the shot back, so keep the bar full until it goes off
	if remaining <= 0 and not (stopAt and remaining > -MAX_LATE) then
		self:StopSwing()
		return
	end

	local progress = IceHUD:Clamp((self.duration - remaining) / self.duration, 0, 1)
	self:UpdateBar(stopAt and math.min(progress, stopAt) or progress, self.elementName)
	self:RevealFill()

	if stopAt then
		self:UpdateStopZone(progress)
	else
		self:HideStopZone()
	end

	if self.moduleSettings.showRemaining then
		self:SetBottomText1(string.format(remaining > 0 and "%.1f" or "+%.1f", math.abs(remaining)))
	end
end

function SwingTimer.prototype:CreateFrame()
	SwingTimer.super.prototype.CreateFrame(self)

	self:SetBarColorRGBA(self:GetColor(self.elementName, 0.8))

	if IceHUD.HasNativeSwingTimer then
		self.stopZone = self:BarFactory(self.stopZone, IceElement.aboveDefaultStrata, "ARTWORK", "StopZone", true)
		self.stopZoneLit = self:BarFactory(self.stopZoneLit, IceElement.aboveDefaultStrata, "ARTWORK", "StopZoneLit", true)
		self.stopLine = self:BarFactory(self.stopLine, IceElement.aboveDefaultStrata, "OVERLAY", "StopLine", true)
		self:HideStopZone()
	end
end

function SwingTimer.prototype:ToggleMoveHint()
	local enabled = SwingTimer.super.prototype.ToggleMoveHint(self)
	self:ToggleConfigMode(enabled)
	self:Redraw()
end

function SwingTimer.prototype:ToggleConfigMode(enabled)
	self:Show(self:ShouldShowBar())
end

-- Load us up
if IceHUD.CanTrackSwings then
	IceHUD.SwingTimer = SwingTimer:new()
	IceHUD.SwingTimer2 = SwingTimer:new("SwingTimer2", handNames.Ranged and "Ranged" or "OffHand", 8, {0.6, 0.3, 0.9})
end
