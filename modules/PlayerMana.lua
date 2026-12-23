local L = LibStub("AceLocale-3.0"):GetLocale("IceHUD", false)
local PlayerMana = IceCore_CreateClass(IceUnitBar)

local IceHUD = _G.IceHUD

local SPELL_POWER_MANA = SPELL_POWER_MANA
local SPELL_POWER_RAGE = SPELL_POWER_RAGE
local SPELL_POWER_FOCUS = SPELL_POWER_FOCUS
local SPELL_POWER_ENERGY = SPELL_POWER_ENERGY
local SPELL_POWER_RUNIC_POWER = SPELL_POWER_RUNIC_POWER
local SPELL_POWER_INSANITY = SPELL_POWER_INSANITY
local SPELL_POWER_FURY = SPELL_POWER_FURY
local SPELL_POWER_MAELSTROM = SPELL_POWER_MAELSTROM
local SPELL_POWER_PAIN = SPELL_POWER_PAIN
local SPELL_POWER_LUNAR_POWER = SPELL_POWER_LUNAR_POWER
if Enum and Enum.PowerType then
	SPELL_POWER_MANA = Enum.PowerType.Mana
	SPELL_POWER_RAGE = Enum.PowerType.Rage
	SPELL_POWER_FOCUS = Enum.PowerType.Focus
	SPELL_POWER_ENERGY = Enum.PowerType.Energy
	SPELL_POWER_RUNIC_POWER = Enum.PowerType.RunicPower
	SPELL_POWER_INSANITY = Enum.PowerType.Insanity
	SPELL_POWER_FURY = Enum.PowerType.Fury
	SPELL_POWER_MAELSTROM = Enum.PowerType.Maelstrom
	SPELL_POWER_PAIN = Enum.PowerType.Pain
	SPELL_POWER_LUNAR_POWER = Enum.PowerType.LunarPower
end

PlayerMana.prototype.manaType = nil
PlayerMana.prototype.tickStart = nil
PlayerMana.prototype.previousEnergy = nil
PlayerMana.prototype.previousMana = nil
PlayerMana.prototype.fiveSecondRuleStart = nil

local FIVE_SECOND_RULE_DURATION = 5
local NATURES_BALANCE_ASTRAL_POWER = 50
local NATURES_BALANCE_SPELL_ID = 202430
local GetSpellPowerCost = C_Spell and C_Spell.GetSpellPowerCost or GetSpellPowerCost

-- Constructor --
function PlayerMana.prototype:init()
	PlayerMana.super.prototype.init(self, "PlayerMana", "player")

	self:SetDefaultColor("PlayerMana", 62, 54, 152)
	self:SetDefaultColor("PlayerFiveSecondRule", 62, 54, 152)
	self:SetDefaultColor("PlayerRage", 171, 59, 59)
	self:SetDefaultColor("PlayerEnergy", 218, 231, 31)
	self:SetDefaultColor("PlayerFocus", 242, 149, 98)
	self:SetDefaultColor("PlayerRunicPower", 62, 54, 152)
	if IceHUD.WowVer >= 70000 then
		self:SetDefaultColor("PlayerInsanity", 150, 50, 255)
		self:SetDefaultColor("PlayerFury", 201, 66, 253)
		self:SetDefaultColor("PlayerMaelstrom", 62, 54, 152)
		self:SetDefaultColor("PlayerPain", 255, 156, 0)
		self:SetDefaultColor("PlayerAstralPower", 77, 133, 230)
	end
end


-- OVERRIDE
function PlayerMana.prototype:GetDefaultSettings()
	local settings = PlayerMana.super.prototype.GetDefaultSettings(self)

	settings["side"] = IceCore.Side.Right
	settings["offset"] = 1
	settings["tickerEnabled"] = true
	settings["tickerAlpha"] = 0.5
	settings["fiveSecondRuleEnabled"] = true
	settings["fiveSecondRuleAlpha"] = 0.9
	settings["upperText"] = "[PercentMP:Round]"
	settings["lowerText"] = "[[[MP:Short:PowerColor] '/' [MaxMP:Short:PowerColor]]:Bracket]"

	return settings
end


-- OVERRIDE
function PlayerMana.prototype:GetOptions()
	local opts = PlayerMana.super.prototype.GetOptions(self)

if IceHUD.SupportsManaTicker then
	opts["tickerEnabled"] = {
		type = "toggle",
		name = L["Show rogue/cat energy ticker"],
		desc = L["Show rogue/cat energy ticker"],
		get = function()
			return self.moduleSettings.tickerEnabled
		end,
		set = function(info, value)
			self.moduleSettings.tickerEnabled = value
			self:ManaType(nil, self.unit)
		end,
		disabled = function()
			return not self.moduleSettings.enabled
		end,
		order = 51
	}

	opts["tickerAlpha"] =
	{
		type = 'range',
		name = L["Energy Ticker Alpha"],
		desc = L["Energy Ticker Alpha"],
		min = 0.1,
		max = 1,
		step = 0.05,
		get = function()
			return self.moduleSettings.tickerAlpha
		end,
		set = function(info, value)
			self.moduleSettings.tickerAlpha = value
			self:UpdateTickerColor()
		end,
		disabled = function()
			return not self.moduleSettings.enabled
		end,
		order = 52
	}
end

if IceHUD.SupportsFiveSecondRule then
	opts["fiveSecondRuleEnabled"] = {
		type = "toggle",
		name = L["Show mana five second rule timer"],
		desc = L["Shows a ticker on the mana bar counting the 5 seconds after spending mana during which spirit-based mana regeneration is reduced"],
		get = function()
			return self.moduleSettings.fiveSecondRuleEnabled
		end,
		set = function(info, value)
			self.moduleSettings.fiveSecondRuleEnabled = value
			self:ManaType(nil, self.unit)
		end,
		disabled = function()
			return not self.moduleSettings.enabled
		end,
		order = 52.5
	}

	opts["fiveSecondRuleAlpha"] =
	{
		type = 'range',
		name = L["Five second rule timer alpha"],
		desc = L["Five second rule timer alpha"],
		min = 0.1,
		max = 1,
		step = 0.05,
		get = function()
			return self.moduleSettings.fiveSecondRuleAlpha
		end,
		set = function(info, value)
			self.moduleSettings.fiveSecondRuleAlpha = value
			self:UpdateTickerColor()
		end,
		disabled = function()
			return not self.moduleSettings.enabled or not self.moduleSettings.fiveSecondRuleEnabled
		end,
		order = 52.6
	}
end
	opts["scaleManaColor"] = {
		type = "toggle",
		name = L["Color bar by mana %"],
		desc = L["Colors the mana bar from MaxManaColor to MinManaColor based on current mana %"],
		get = function()
			return self.moduleSettings.scaleManaColor
		end,
		set = function(info, value)
			self.moduleSettings.scaleManaColor = value
			self:Redraw()
		end,
		disabled = function()
			return not self.moduleSettings.enabled
		end,
		order = 53
	}

	opts["scaleManaColorForAll"] = {
		type = "toggle",
		name = L["Scale for non-mana users"],
		desc = L["Uses the 'color bar by mana %' setting/colors even for classes that don't use Mana"],
		width = 'double',
		get = function()
			return self.moduleSettings.scaleManaColorForAll
		end,
		set = function(info, value)
			self.moduleSettings.scaleManaColorForAll = value
			self:Redraw()
		end,
		disabled = function()
			return not self.moduleSettings.enabled
		end,
		hidden = function()
			return not self.moduleSettings.scaleManaColor
		end,
		order = 53.1
	}

	if IceHUD.PlayerAltMana then
		IceHUD.PlayerAltMana:HookSwapPositionOptions(opts)
	end

	return opts
end


function PlayerMana.prototype:Enable(core)
	PlayerMana.super.prototype.Enable(self, core)

	self:CreateTickerFrame()

	if not IceHUD.PerPowerEventsExist then
		self:RegisterEvent(IceHUD.UnitPowerEvent, "UpdateEvent")
		if IceHUD.EventExistsUnitMaxPower then
			self:RegisterEvent("UNIT_MAXPOWER", "UpdateEvent")
		end
	else
		self:RegisterEvent("UNIT_MAXMANA", "UpdateEvent")
		self:RegisterEvent("UNIT_MAXRAGE", "UpdateEvent")
		self:RegisterEvent("UNIT_MAXENERGY", "UpdateEvent")
		self:RegisterEvent("UNIT_MAXRUNIC_POWER", "UpdateEvent")

		self:RegisterEvent("UNIT_MANA", "UpdateEvent")
		self:RegisterEvent("UNIT_RAGE", "UpdateEvent")
		self:RegisterEvent("UNIT_ENERGY", "UpdateEnergy")
		self:RegisterEvent("UNIT_RUNIC_POWER", "UpdateEvent")
	end

	if UnitHasVehicleUI then
		self:RegisterEvent("UNIT_ENTERED_VEHICLE", "EnteringVehicle")
		self:RegisterEvent("UNIT_EXITED_VEHICLE", "ExitingVehicle")
	end
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "EnteringWorld")

	if IceHUD.SupportsFiveSecondRule and GetSpellPowerCost then
		self:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", "FiveSecondRuleSpellCast")
	end

	if not self.CustomOnUpdate then
		self.CustomOnUpdate = function() self:Update(self.unit) end
	end

	self:SetupOnUpdate(true)

	self:RegisterEvent("UNIT_DISPLAYPOWER", "ManaType")
	if IceHUD.WowVer >= 80000 then
		self:RegisterEvent("SPELLS_CHANGED", "TalentsChanged")
	end

	self:ManaType(nil, self.unit)
end

function PlayerMana.prototype:Disable(core)
	PlayerMana.super.prototype.Disable(self, core)

	if IceHUD.PlayerAltMana then
		IceHUD.PlayerAltMana:UpdateInsanitySwap()
	end
end

function PlayerMana.prototype:GetBarPositionSettings()
	if IceHUD.PlayerAltMana and IceHUD.PlayerAltMana:ShouldSwapWithPlayerMana() then
		return IceHUD.PlayerAltMana.moduleSettings
	end

	return PlayerMana.super.prototype.GetBarPositionSettings(self)
end

function PlayerMana.prototype:EnteringWorld()
	self:CheckVehicle()
	self:CheckCombat()
end

function PlayerMana.prototype:CheckVehicle()
	if UnitHasVehicleUI then
		if UnitHasVehicleUI("player") then
			self:EnteringVehicle(nil, "player", true)
		else
			self:ExitingVehicle(nil, "player")
		end
	end
end

function PlayerMana.prototype:SetupOnUpdate(enable)
	if enable then
		IceHUD.IceCore:RequestUpdates(self, self.CustomOnUpdate)
	else
		-- make sure the animation has a chance to finish filling up the bar before we cut it off completely
		if self.CurrScale ~= self.DesiredScale then
			IceHUD.IceCore:RequestUpdates(self, self.MyOnUpdateFunc)
		else
			IceHUD.IceCore:RequestUpdates(self, nil)
		end
	end
end

function PlayerMana.prototype:OnShow()
	if not self:IsFull(self.CurrScale) then
		self:SetupOnUpdate(true)
	end
end

function PlayerMana.prototype:EnteringVehicle(event, unit, arg2)
	if (self.unit == "player") then
		if IceHUD:ShouldSwapToVehicle(unit, arg2) then
			self.unit = "vehicle"
			self:RegisterFontStrings()
		end
		self:ManaType(nil, self.unit)
	end
end


function PlayerMana.prototype:ExitingVehicle(event, unit)
	if (unit == "player") then
		if self.unit == "vehicle" then
			self.unit = "player"
			self:RegisterFontStrings()
		end
		self:ManaType(nil, self.unit)
	end
end


function PlayerMana.prototype:MyOnUpdate()
	PlayerMana.super.prototype.MyOnUpdate(self)

	if self.CurrScale == self.DesiredScale then
		self:SetupOnUpdate(false)
	end
end


-- OVERRIDE
function PlayerMana.prototype:Redraw()
	PlayerMana.super.prototype.Redraw(self)

	if (self.moduleSettings.enabled) then
		self:CreateTickerFrame()
	end
end

-- CheckCombat is hooked down in IceElement as PLAYER_ENTERING_WORLD, so hijack it for a mana check
function PlayerMana.prototype:CheckCombat()
	PlayerMana.super.prototype.CheckCombat(self)
	self:ManaType(nil, self.unit)
end

function PlayerMana.prototype:ManaType(event, unit)
	if (unit ~= self.unit) then
		return
	end

	local prevManaType = self.manaType
	local powerName
	self.manaType, powerName = UnitPowerType(self.unit)

	if self.tickerFrame then
		local tickFunc
		if self:ShouldShowEnergyTicker() then
			if not self.energyTickerUpdateFunc then
				self.energyTickerUpdateFunc = function() self:EnergyTick() end
			end
			tickFunc = self.energyTickerUpdateFunc
		elseif self:ShouldShowFiveSecondRule() then
			if not self.fiveSecondRuleUpdateFunc then
				self.fiveSecondRuleUpdateFunc = function() self:FiveSecondRuleTick() end
			end
			tickFunc = self.fiveSecondRuleUpdateFunc
		end

		self.tickerFrame:SetScript("OnUpdate", tickFunc)
		if tickFunc then
			self:UpdateTickerColor()
			self.tickerFrame:Show()
		else
			self.tickerFrame:Hide()
		end
	end

	self.bTreatEmptyAsFull = self:TreatEmptyAsFull()

	if self.manaType ~= prevManaType then
		self:Redraw()
	end

	if IceHUD.PlayerAltMana then
		IceHUD.PlayerAltMana:UpdateInsanitySwap()
	end

	self:Update(self.unit, powerName)
end

function PlayerMana.prototype:TreatEmptyAsFull()
	return self.manaType == SPELL_POWER_RAGE or self.manaType == SPELL_POWER_RUNIC_POWER
		or (IceHUD.WowVer >= 70000 and (self.manaType == SPELL_POWER_LUNAR_POWER or self.manaType == SPELL_POWER_INSANITY
		or self.manaType == SPELL_POWER_FURY or self.manaType == SPELL_POWER_PAIN or self.manaType == SPELL_POWER_MAELSTROM))
end

function PlayerMana.prototype:HasNaturesBalance()
	return IceHUD.WowVer >= 80000 and self.manaType == SPELL_POWER_LUNAR_POWER and IceHUD.IsPlayerSpell(NATURES_BALANCE_SPELL_ID)
end

function PlayerMana.prototype:GetMaxAstralPower()
	local maxPower = UnitPowerMax(self.unit, SPELL_POWER_LUNAR_POWER)
	if IceHUD.CanAccessValue(maxPower) and maxPower > 0 then
		return maxPower
	end

	return 100
end

-- slightly under the baseline so that float rounding can't leave a resting bar short of it
function PlayerMana.prototype:GetNaturesBalanceScale(maxPower)
	return (NATURES_BALANCE_ASTRAL_POWER - 0.05) / maxPower
end

function PlayerMana.prototype:IsFull(scale)
	if self:HasNaturesBalance() and IceHUD.CanAccessValue(scale) then
		return scale >= self:GetNaturesBalanceScale(self:GetMaxAstralPower())
	end

	return PlayerMana.super.prototype.IsFull(self, scale)
end

-- OVERRIDE
function PlayerMana.prototype:UpdateAlphaCurves()
	if not self.oocNotFullCurve or not self:HasNaturesBalance() then
		return PlayerMana.super.prototype.UpdateAlphaCurves(self)
	end

	self.alphaCurveMaxPower = self:GetMaxAstralPower()
	local restingScale = self:GetNaturesBalanceScale(self.alphaCurveMaxPower)

	self.oocNotFullCurve:ClearPoints()
	IceHUD.AddAlphaPoint(self.oocNotFullCurve, 0, self.settings.alphaNotFull)
	IceHUD.AddAlphaPoint(self.oocNotFullCurve, restingScale - 0.00001, self.settings.alphaNotFull)
	IceHUD.AddAlphaPoint(self.oocNotFullCurve, restingScale, self.settings.alphaooc)

	self.oocNotFullCurveBg:ClearPoints()
	IceHUD.AddAlphaPoint(self.oocNotFullCurveBg, 0, self.settings.alphaNotFullbg)
	IceHUD.AddAlphaPoint(self.oocNotFullCurveBg, restingScale - 0.00001, self.settings.alphaNotFullbg)
	IceHUD.AddAlphaPoint(self.oocNotFullCurveBg, restingScale, self.settings.alphaoocbg)
end

function PlayerMana.prototype:TalentsChanged()
	self:UpdateAlphaCurves()
	self:Update(self.unit)
end

function PlayerMana.prototype:UpdateEvent(event, unit, powertype)
	self:Update(unit, powertype)
end

function PlayerMana.prototype:Update(unit, powertype)
	if unit and unit ~= self.unit then
		return
	end
	PlayerMana.super.prototype.Update(self)

	if self:HasNaturesBalance() and self.alphaCurveMaxPower ~= self:GetMaxAstralPower() then
		self:UpdateAlphaCurves()
	end

	if powertype == "ENERGY" then
		self:UpdateEnergy(nil, unit)
	end

	self:UpdateFiveSecondRule()

	if self.unit == "vehicle" and (not UnitExists(self.unit) or self.maxMana == 0) then
		self:Show(false)
		return
	else
		self:Show(true)
	end

	-- the user can toggle the predictedPower cvar at any time and the addon will not get notified. handle it.
	if not self.tickerFrame then
		self:CreateTickerFrame()
	end

	if self.tickerFrame and not self:ShouldShowEnergyTicker() and not self:ShouldShowFiveSecondRule() then
		self.tickerFrame:Hide()
	end

	local color = "PlayerMana"
	if not (self.alive) then
		color = "Dead"
	elseif (self.moduleSettings.scaleManaColor and (self.manaType == SPELL_POWER_MANA or self.moduleSettings.scaleManaColorForAll)) then
		color = "ScaledManaColor"
	elseif self.moduleSettings.lowThresholdColor and IceHUD.CanAccessValue(self.manaPercentage) and self.manaPercentage <= self.moduleSettings.lowThreshold then
		color = "ScaledManaColor"
	else
		if (self.manaType == SPELL_POWER_RAGE) then
			color = "PlayerRage"
		elseif (self.manaType == SPELL_POWER_ENERGY) then
			color = "PlayerEnergy"
		elseif (self.manaType == SPELL_POWER_RUNIC_POWER) then
			color = "PlayerRunicPower"
		elseif (self.manaType == SPELL_POWER_FOCUS) then
			color = "PlayerFocus"
		elseif (self.manaType == SPELL_POWER_INSANITY) then
			color = "PlayerInsanity"
		elseif (self.manaType == SPELL_POWER_FURY) then
			color = "PlayerFury"
		elseif (self.manaType == SPELL_POWER_MAELSTROM) then
			color = "PlayerMaelstrom"
		elseif (self.manaType == SPELL_POWER_PAIN) then
			color = "PlayerPain"
		elseif (self.manaType == SPELL_POWER_LUNAR_POWER) then
			color = "PlayerAstralPower"
		end
	end

	self:UpdateBar(self.manaPercentage, color)

	self:ConditionalUpdateFlash()

	if IceHUD.CanAccessValue(self.manaPercentage) then
		if (self.manaPercentage == 1 and not self:TreatEmptyAsFull())
			or (self.manaPercentage == 0 and self:TreatEmptyAsFull()) then
			self:SetupOnUpdate(false)
		else
			self:SetupOnUpdate(true)
		end
	end

	-- hide ticker if rest of the bar is not visible
	if IceHUD.CanAccessValue(self.alpha) and self.alpha == 0 then
		self:UpdateTickerColor(0)
	else
		self:UpdateTickerColor()
	end

	if not IceHUD.IceCore:ShouldUseDogTags() then
		local displayPercentage = self.manaPercentage
		if UnitPowerPercent then
			displayPercentage = UnitPowerPercent(self.unit, self.manaType, true, CurveConstants.ScaleTo100)
		else
			displayPercentage = math.floor(displayPercentage * 100)
		end
		self:SetBottomText1(string.format("%.0f", displayPercentage))


		local amount = self:GetFormattedText(AbbreviateNumbers and AbbreviateNumbers(self.mana) or self.mana, AbbreviateNumbers and AbbreviateNumbers(self.maxMana) or self.maxMana)

		-- druids get a little shorted string to make room for druid mana in forms
		if (self.unitClass == "DRUID" and self.manaType ~= SPELL_POWER_MANA) then
			amount = self:GetFormattedText(AbbreviateNumbers and AbbreviateNumbers(self.mana) or self.mana)
		end
		self:SetBottomText2(amount, color)
	end
end


-- OVERRIDE
function PlayerMana.prototype:UpdateBar(scale, color)
	self.noFlash = (self.manaType ~= SPELL_POWER_MANA)

	PlayerMana.super.prototype.UpdateBar(self, scale, color)
end


function PlayerMana.prototype:UpdateEnergy(event, unit)
	if (unit and (unit ~= self.unit)) then
		return
	end

	if IceHUD.SupportsManaTicker and
		((not (self.previousEnergy) or (self.previousEnergy < UnitPower(self.unit, self.manaType))) and
		(self.moduleSettings.tickerEnabled) and self.manaType == SPELL_POWER_ENERGY) then
			self.tickStart = GetTime()
			self.tickerFrame:Show()
	end

	self.previousEnergy = UnitPower(self.unit, self.manaType)
	if IceHUD.WowVer < 40000 then
		self:Update(unit)
	end
end


function PlayerMana.prototype:EnergyTick()
	if not IceHUD.SupportsManaTicker then
		return
	end

	if not self.tickStart or not self.alive then
		self.tickerFrame:Hide()
		return
	end

	local now = GetTime()
	local elapsed = now - self.tickStart

	if (elapsed > 2) then
		self.tickStart = now
	end

	local pos = elapsed / 2
	local y = pos * (self.settings.barHeight-2)

	self.tickerFrame.spark:SetTexCoord(0, 1, 1-pos-0.01, 1-pos)
	self.tickerFrame.spark:SetHeight(self.settings.barHeight * 0.01)

	self.tickerFrame:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", 0, y)
end


function PlayerMana.prototype:ShouldShowEnergyTicker()
	return IceHUD.SupportsManaTicker and self.moduleSettings.tickerEnabled and self.manaType == SPELL_POWER_ENERGY
end


function PlayerMana.prototype:ShouldTrackFiveSecondRule()
	return IceHUD.SupportsFiveSecondRule and self.moduleSettings.fiveSecondRuleEnabled and self.unit == "player"
end


function PlayerMana.prototype:ShouldShowFiveSecondRule()
	return self:ShouldTrackFiveSecondRule() and self.manaType == SPELL_POWER_MANA
end


function PlayerMana.prototype:UpdateTickerColor(alpha)
	if not self.tickerFrame then
		return
	end

	if self.manaType == SPELL_POWER_MANA then
		self.tickerFrame.spark:SetVertexColor(self:GetColor("PlayerFiveSecondRule", alpha or self.moduleSettings.fiveSecondRuleAlpha))
	else
		self.tickerFrame.spark:SetVertexColor(self:GetColor("PlayerEnergy", alpha or self.moduleSettings.tickerAlpha))
	end
end


function PlayerMana.prototype:UpdateFiveSecondRule()
	if not self:ShouldTrackFiveSecondRule() then
		self.previousMana = nil
		return
	end

	local mana = UnitPower(self.unit, SPELL_POWER_MANA)
	if not IceHUD.CanAccessValue(mana) then
		self.previousMana = nil
		return
	end

	if self.previousMana and mana < self.previousMana then
		self:StartFiveSecondRule()
	end

	self.previousMana = mana
end


-- mana is secret on some clients, so fall back to watching for casts that cost mana
function PlayerMana.prototype:FiveSecondRuleSpellCast(event, unit, castGuid, spellId)
	if unit ~= "player" or not self:ShouldTrackFiveSecondRule() then
		return
	end

	if IceHUD.CanAccessValue(UnitPower("player", SPELL_POWER_MANA)) then
		return
	end

	if self:SpellCostsMana(spellId) then
		self:StartFiveSecondRule()
	end
end


function PlayerMana.prototype:SpellCostsMana(spellId)
	if not spellId or not IceHUD.CanAccessValue(spellId) then
		return false
	end

	local costs = GetSpellPowerCost(spellId)
	if not costs then
		return false
	end

	for _, cost in ipairs(costs) do
		if IceHUD.CanAccessValue(cost.type) and cost.type == SPELL_POWER_MANA
			and IceHUD.CanAccessValue(cost.cost) and IceHUD.CanAccessValue(cost.costPerSec)
			and ((cost.cost or 0) > 0 or (cost.costPerSec or 0) > 0) then
			return true
		end
	end

	return false
end


function PlayerMana.prototype:StartFiveSecondRule()
	self.fiveSecondRuleStart = GetTime()
	if self.tickerFrame and self:ShouldShowFiveSecondRule() then
		self.tickerFrame:Show()
	end
end


function PlayerMana.prototype:FiveSecondRuleTick()
	if not self.fiveSecondRuleStart or not self.alive then
		self.tickerFrame:Hide()
		return
	end

	local elapsed = GetTime() - self.fiveSecondRuleStart
	if elapsed >= FIVE_SECOND_RULE_DURATION then
		self.fiveSecondRuleStart = nil
		self.tickerFrame:Hide()
		return
	end

	local pos = elapsed / FIVE_SECOND_RULE_DURATION
	local y = pos * (self.settings.barHeight-2)

	self.tickerFrame.spark:SetTexCoord(0, 1, 1-pos-0.01, 1-pos)
	self.tickerFrame.spark:SetHeight(self.settings.barHeight * 0.01)

	self.tickerFrame:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", 0, y)
end


function PlayerMana.prototype:CreateTickerFrame()
	if not IceHUD.SupportsManaTicker and not IceHUD.SupportsFiveSecondRule then
		return
	end

	if not (self.tickerFrame) then
		self.tickerFrame = CreateFrame("Frame", nil, self.barFrame)
	end

	self.tickerFrame:SetFrameStrata(IceHUD.IceCore:DetermineStrata(IceElement.belowDefaultStrata))
	self.tickerFrame:SetWidth(self.settings.barWidth)
	self.tickerFrame:SetHeight(self.settings.barHeight)

	if not (self.tickerFrame.spark) then
		self.tickerFrame.spark = self.tickerFrame:CreateTexture(nil, "BACKGROUND")
		self.tickerFrame:Hide()
	end

	self.tickerFrame.spark:SetTexture(self:GetBarTexturePath())
	self.tickerFrame.spark:SetBlendMode("ADD")
	self.tickerFrame.spark:ClearAllPoints()
	self.tickerFrame.spark:SetPoint("BOTTOMLEFT",self.tickerFrame,"BOTTOMLEFT")
	self.tickerFrame.spark:SetPoint("BOTTOMRIGHT",self.tickerFrame,"BOTTOMRIGHT")
	self.tickerFrame.spark:SetHeight(0)

	self:UpdateTickerColor()

	self.tickerFrame:ClearAllPoints()
	self.tickerFrame:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", 0, 0)
end

function PlayerMana.prototype:IsPowerBar()
	return self.manaType
end

-- Load us up
IceHUD.PlayerMana = PlayerMana:new()
