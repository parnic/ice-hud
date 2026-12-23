local L = LibStub("AceLocale-3.0"):GetLocale("IceHUD", false)
IceHUD = LibStub("AceAddon-3.0"):NewAddon("IceHUD", "AceConsole-3.0", "AceHook-3.0")

local IceHUD = IceHUD

local SML = LibStub("LibSharedMedia-3.0")
local ACR = LibStub("AceConfigRegistry-3.0")
local ConfigDialog = LibStub("AceConfigDialog-3.0")
local icon = LibStub("LibDBIcon-1.0", true)

local pendingModuleLoads = {}
local bReadyToRegisterModules = false

local LoadAddOn = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn

-- Public callbacks for other addons, e.g. IceHUD.RegisterCallback(myAddon, "AuraCooldownCreated", handler).
--   AuraCooldownCreated(event, cooldown, unit, auraType): a Cooldown on one of IceHUD's aura container
--   buttons was just created. The game locks these buttons once this returns while auras are secret,
--   so this is the one guaranteed chance to style the cooldown (countdown font, hidden numbers, etc).
IceHUD.callbacks = LibStub("CallbackHandler-1.0"):New(IceHUD)

IceHUD.UnpackAuraData = function(auraData)
	if not auraData then
		return nil
	end

	return auraData.name,
		auraData.icon,
		auraData.applications,
		auraData.dispelName,
		auraData.duration,
		auraData.expirationTime,
		auraData.sourceUnit,
		auraData.isStealable,
		auraData.nameplateShowPersonal,
		auraData.spellId,
		auraData.canApplyAura,
		auraData.isBossAura,
		auraData.isFromPlayerOrPlayerPet,
		auraData.nameplateShowAll,
		auraData.timeMod,
		auraData.auraInstanceID,
		IceHUD.CanAccessValue(auraData.points) and unpack(auraData.points) or auraData.points
end

IceHUD.UnitAura = UnitAura
if not IceHUD.UnitAura then
	IceHUD.UnitAura = function(unitToken, index, filter)
		local auraData = C_UnitAuras.GetAuraDataByIndex(unitToken, index, filter)
		if not auraData then
			return nil
		end

		return IceHUD.UnpackAuraData(auraData)
	end
end

IceHUD.GetSpecialization = GetSpecialization
if not IceHUD.GetSpecialization then
	IceHUD.GetSpecialization = GetPrimaryTalentTree
end
if not IceHUD.GetSpecialization and C_SpecializationInfo then
	IceHUD.GetSpecialization = C_SpecializationInfo.GetSpecialization
end

IceHUD.IsSpellInRange = IsSpellInRange
if not IceHUD.IsSpellInRange and C_Spell then
	IceHUD.IsSpellInRange = C_Spell.IsSpellInRange
end

IceHUD.CurrTagVersion = 3
IceHUD.debugging = false

IceHUD.WowVer = select(4, GetBuildInfo())
IceHUD.WowForever = WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18) -- todo:forever: i don't know if WOW_PROJECT_CAMELOT is the final constant for this or if it will change before coming out of beta
IceHUD.WowMain = (not WOW_PROJECT_ID or WOW_PROJECT_ID == WOW_PROJECT_MAINLINE) and not IceHUD.WowForever
if GetClassicExpansionLevel then
	IceHUD.WowClassic = GetClassicExpansionLevel() == 0
	IceHUD.WowClassicBC = GetClassicExpansionLevel() == 1
	IceHUD.WowClassicWrath = GetClassicExpansionLevel() == 2
	IceHUD.WowClassicCataclysm = GetClassicExpansionLevel() == 3
	IceHUD.WowClassicMists = GetClassicExpansionLevel() == 4
else
	IceHUD.WowClassic = WOW_PROJECT_ID and WOW_PROJECT_ID == WOW_PROJECT_CLASSIC
	IceHUD.WowClassicBC = false
	IceHUD.WowClassicWrath = false
	IceHUD.WowClassicCataclysm = false
	IceHUD.WowClassicMists = false
	if WOW_PROJECT_ID and WOW_PROJECT_ID == WOW_PROJECT_BURNING_CRUSADE_CLASSIC then
		if not LE_EXPANSION_LEVEL_CURRENT or LE_EXPANSION_LEVEL_CURRENT == LE_EXPANSION_BURNING_CRUSADE then
			IceHUD.WowClassicBC = true
		elseif LE_EXPANSION_LEVEL_CURRENT == LE_EXPANSION_WRATH_OF_THE_LICH_KING then
			IceHUD.WowClassicWrath = true
		end
	elseif WOW_PROJECT_WRATH_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_WRATH_CLASSIC then
		IceHUD.WowClassicWrath = true
	elseif WOW_PROJECT_CATACLYSM_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_CATACLYSM_CLASSIC then
		IceHUD.WowClassicCataclysm = true
	elseif WOW_PROJECT_MISTS_CLASSIC and WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC then
		IceHUD.WowClassicMists = true
	end
end

local GetSpellInfo = GetSpellInfo
if not GetSpellInfo and C_Spell and C_Spell.GetSpellInfo then
	GetSpellInfo = function(spellID)
		if not spellID then
			return nil
		end

		local spellInfo = C_Spell.GetSpellInfo(spellID)
		if spellInfo then
			return spellInfo.name, nil, spellInfo.iconID, spellInfo.castTime, spellInfo.minRange, spellInfo.maxRange, spellInfo.spellID, spellInfo.originalIconID
		end
	end
end

local GetSpellName = GetSpellInfo
if C_Spell and C_Spell.GetSpellName then
	GetSpellName = C_Spell.GetSpellName
end

local isSecretEnv = C_Secrets and C_Secrets.HasSecretRestrictions and C_Secrets.HasSecretRestrictions() or false
IceHUD.IsSecretEnv = function()
	return isSecretEnv
end

IceHUD.IsSecretValue = function(value)
	return issecretvalue and issecretvalue(value)
end

IceHUD.CanAccessSecrets = function()
	return not canaccesssecrets or canaccesssecrets()
end

IceHUD.CanAccessValue = function(value)
	return not canaccessvalue or canaccessvalue(value)
end

IceHUD.UnitHealthColor = function(unit, curve)
	if hasanysecretcaps then
		return curve:Evaluate(UnitHealthPercent(unit, true)):GetRGBA()
	end

	return UnitHealthPercent(unit, true, curve):GetRGBA()
end

IceHUD.UnitPowerColor = function(unit, powerType, curve)
	if hasanysecretcaps then
		return curve:Evaluate(UnitPowerPercent(unit, powerType, true)):GetRGBA()
	end

	return UnitPowerPercent(unit, powerType, true, curve):GetRGBA()
end

IceHUD.AddAlphaPoint = function(curve, x, alpha)
	curve:AddPoint(x, CreateColor(1, 1, 1, alpha))
end

local nonZeroAlphaCurve
-- an alpha for SetAlpha that hides at 0 and is opaque at 1 or more, even when the amount is secret
IceHUD.AmountToAlpha = function(amount)
	if not hasanysecretcaps or IceHUD.CanAccessValue(amount) then
		return amount
	end

	if not nonZeroAlphaCurve then
		nonZeroAlphaCurve = C_CurveUtil.CreateColorCurve()
		nonZeroAlphaCurve:SetType(Enum.LuaCurveType.Linear)
		IceHUD.AddAlphaPoint(nonZeroAlphaCurve, 0, 0)
		IceHUD.AddAlphaPoint(nonZeroAlphaCurve, 1, 1)
	end

	return select(4, nonZeroAlphaCurve:Evaluate(amount):GetRGBA())
end

-- compatibility/feature flags
IceHUD.CanShowTargetCasting = not IceHUD.WowClassic or LibClassicCasterino or (IceHUD.WowClassic and IceHUD.WowVer >= 11500)
IceHUD.GetPlayerAuraBySpellID = _G["C_UnitAuras"] and C_UnitAuras.GetPlayerAuraBySpellID
IceHUD.GetUnitAuraBySpellID = _G["C_UnitAuras"] and C_UnitAuras.GetUnitAuraBySpellID
IceHUD.GetAuraDataBySpellName = _G["C_UnitAuras"] and C_UnitAuras.GetAuraDataBySpellName
IceHUD.ShouldAurasBeSecret = _G["C_Secrets"] and C_Secrets.ShouldAurasBeSecret
-- Aura containers read secret aura data themselves and drive regions we hand them, so
-- they're the only way left to show auras we aren't allowed to enumerate. These globals
-- are published by another addon, so keep checking until they show up.
local canUseAuraContainer = false
IceHUD.CanUseAuraContainer = function()
	if not canUseAuraContainer then
		canUseAuraContainer = _G["CustomAuraContainerGroupDefaultOptions"] ~= nil and _G["AuraContainerSortMethod"] ~= nil
	end

	return canUseAuraContainer
end
IceHUD.SpellFunctionsReturnRank = IceHUD.WowMain and IceHUD.WowVer < 80000
IceHUD.EventExistsPlayerPetChanged = IceHUD.WowMain and IceHUD.WowVer < 80000
IceHUD.EventExistsPetBarChanged = IceHUD.WowMain and IceHUD.WowVer < 80000
IceHUD.EventExistsPlayerComboPoints = IceHUD.WowMain and IceHUD.WowVer < 30000
IceHUD.EventExistsUnitComboPoints = IceHUD.WowMain and IceHUD.WowVer < 70000
IceHUD.EventExistsUnitMaxPower = IceHUD.WowMain and IceHUD.WowVer >= 40000
IceHUD.EventExistsGroupRosterUpdate = IceHUD.WowVer >= 50000 or not IceHUD.WowMain
IceHUD.EventExistsUnitDynamicFlags = IceHUD.WowMain and IceHUD.WowVer < 80000
IceHUD.EventExistsUnitHealthFrequent = (not IceHUD.WowMain and not IceHUD.WowForever) or (IceHUD.WowVer >= 40000 and IceHUD.WowVer < 90000)
IceHUD.PerPowerEventsExist = IceHUD.WowMain and IceHUD.WowVer < 40000
IceHUD.PerTargetComboPoints = IceHUD.WowVer < 60000
IceHUD.CanTrackOtherUnitBuffs = not IceHUD.WowClassic or IceHUD.WowVer >= 11500
IceHUD.CanTrackGCD = not IceHUD.WowClassic or IceHUD.WowVer >= 11500
IceHUD.HasNativeSwingTimer = Enum.PlayerSwingType ~= nil
-- Without the client reporting swings, the only way to know one landed is the combat log,
-- which the secret environment does not hand out.
IceHUD.CanTrackSwings = IceHUD.HasNativeSwingTimer or not IceHUD.IsSecretEnv()
IceHUD.GetSpellInfoReturnsFunnel = IceHUD.WowMain and IceHUD.WowVer < 60000
IceHUD.CanHookDestroyTotem = not IceHUD.WowForever and (IceHUD.WowClassic or IceHUD.WowClassicBC or IceHUD.WowClassicWrath or IceHUD.WowClassicCataclysm or IceHUD.WowClassicMists)
-- Where DestroyTotem is protected, a SecureActionButton with the "destroytotem" action can still cancel totems.
-- Blizzard keeps that action table local, so it can't be detected.
IceHUD.UseSecureTotemButtons = IceHUD.WowForever or IceHUD.WowMain
IceHUD.ShouldUpdateTargetHealthEveryTick = (IceHUD.WowClassic or IceHUD.WowClassicBC) and GetCVarBool("predictedHealth")
IceHUD.UsesUIPanelButtonTemplate = IceHUD.WowVer >= 50000 or not IceHUD.WowMain
IceHUD.EventExistsSpellcastInterruptible = IceHUD.WowVer >= 30200 and not IceHUD.WowClassicWrath
IceHUD.DeathKnightUnholyFrostRunesSwapped = IceHUD.WowVer < 70300 and not IceHUD.WowClassicWrath and not IceHUD.WowClassicCataclysm and not IceHUD.WowClassicMists
IceHUD.SupportsHealPrediction = IceHUD.WowVer >= 40000 or IceHUD.WowClassicWrath or IceHUD.WowForever
IceHUD.UnitGroupRolesReturnsRoleString = IceHUD.WowVer >= 40000 or IceHUD.WowClassicWrath
IceHUD.ShellGameSpellID = 271571
IceHUD.HasShellGame = GetSpellName(IceHUD.ShellGameSpellID)
IceHUD.CatalogingSpellIDs = {366290, 372817, 385025, 385635, 386070, 386504, 400043, 403115}
IceHUD.HasCataloging = GetSpellName(366290)
IceHUD.SupportsAbsorbAmounts = IceHUD.WowVer >= 50200 or IceHUD.WowForever
IceHUD.SupportsManaTicker = not IceHUD.WowForever and (IceHUD.WowVer < 30000 or (IceHUD.WowVer < 70100 and not GetCVarBool("predictedPower") and not IceHUD.WowClassicWrath and not IceHUD.WowClassicMists))
IceHUD.SupportsFiveSecondRule = IceHUD.WowVer < 40000

IceHUD.UnitPowerEvent = "UNIT_POWER_UPDATE"

IceHUD.validBarList = {
	"ArcHUD",
	"Bar",
	"BloodGlaives",
	"CleanCurves",
	"CleanCurvesOut",
	"CleanTank",
	"ColorBar",
	"DHUD",
	"FangRune",
	"GemTank",
	"GlowArc",
	"HiBar",
	"PillTank",
	"RivetBar",
	"RivetBar2",
	"RoundBar",
}

IceHUD.validCustomModules = {Bar="Buff/Debuff watcher", Counter="Buff/Debuff stack counter", CD="Cooldown bar", Health="Health bar", Mana="Mana bar", CounterBar="Stack count bar"}
if IceHUD.IsSecretEnv() then
	IceHUD.validCustomModules.Bar = nil
	IceHUD.validCustomModules.Counter = nil
	IceHUD.validCustomModules.CD = nil
	IceHUD.validCustomModules.CounterBar = nil
end

---@diagnostic disable-next-line: deprecated
IceHUD.IsPlayerSpell = IsPlayerSpell
if not IceHUD.IsPlayerSpell and C_SpellBook then
	IceHUD.IsPlayerSpell = C_SpellBook.IsSpellKnown
end

---@diagnostic disable-next-line: deprecated
IceHUD.IsSpellKnown = IsSpellKnown
if not IceHUD.IsSpellKnown and C_SpellBook then
	IceHUD.IsSpellKnown = C_SpellBook.IsSpellInSpellBook
end

---@diagnostic disable-next-line: deprecated
IceHUD.SendChatMessage = SendChatMessage
if not IceHUD.SendChatMessage and C_ChatInfo then
	IceHUD.SendChatMessage = C_ChatInfo.SendChatMessage
end

IceHUD.GetActiveSpecGroup = GetActiveSpecGroup
if not IceHUD.GetActiveSpecGroup and C_SpecializationInfo then
	IceHUD.GetActiveSpecGroup = C_SpecializationInfo.GetActiveSpecGroup
end

IceHUD.GetSpellCharges = GetSpellCharges
if not IceHUD.GetSpellCharges and C_Spell then
	IceHUD.GetSpellCharges = function(spellID)
		local spellChargeInfo = C_Spell.GetSpellCharges(spellID)
		if spellChargeInfo then
			return spellChargeInfo.currentCharges, spellChargeInfo.maxCharges, spellChargeInfo.cooldownStartTime, spellChargeInfo.cooldownDuration, spellChargeInfo.chargeModRate
		end
	end
end

-- 12.1 deprecated the weapon enchant globals in favor of per-slot C_PaperDollInfo queries. The
-- old ones still exist as shims, but only while the loadDeprecationFallbacks cvar is on, so
-- prefer the replacements wherever they exist.
---@diagnostic disable-next-line: deprecated
IceHUD.GetWeaponEnchantInfo = GetWeaponEnchantInfo
if C_PaperDollInfo and C_PaperDollInfo.GetTemporaryEnchantmentInfo then
	IceHUD.GetWeaponEnchantInfo = function()
		local mainHand = C_PaperDollInfo.GetTemporaryEnchantmentInfo(INVSLOT_MAINHAND)
		local offHand = C_PaperDollInfo.GetTemporaryEnchantmentInfo(INVSLOT_OFFHAND)

		return mainHand ~= nil, mainHand and mainHand.remainingTimeMs, mainHand and mainHand.chargesRemaining, mainHand and mainHand.enchantID,
			offHand ~= nil, offHand and offHand.remainingTimeMs, offHand and offHand.chargesRemaining, offHand and offHand.enchantID
	end
end

---@diagnostic disable-next-line: deprecated
IceHUD.CancelItemTempEnchantment = CancelItemTempEnchantment
if C_PaperDollInfo and C_PaperDollInfo.CancelTemporaryEnchantment then
	IceHUD.CancelItemTempEnchantment = function(index)
		local slot = ({INVSLOT_MAINHAND, INVSLOT_OFFHAND, INVSLOT_RANGED})[index]
		if slot then
			C_PaperDollInfo.CancelTemporaryEnchantment(slot)
		end
	end
end

--@debug@
IceHUD.optionsLoaded = true
--@end-debug@

local function deepcopy(object)
	local lookup_table = {}
	local function _copy(object)
		if type(object) ~= "table" then
			return object
		elseif lookup_table[object] then
			return lookup_table[object]
		end
		local new_table = {}
		lookup_table[object] = new_table
		for index, value in pairs(object) do
			new_table[_copy(index)] = _copy(value)
		end
		return setmetatable(new_table, getmetatable(object))
	end
	return _copy(object)
end

IceHUD.deepcopy = deepcopy

function IceHUD:removeDefaults(db, defaults, blocker)
	-- remove all metatables from the db, so we don't accidentally create new sub-tables through them
	setmetatable(db, nil)
	-- loop through the defaults and remove their content
	for k,v in pairs(defaults) do
		if type(v) == "table" and type(db[k]) == "table" then
			-- if a blocker was set, dive into it, to allow multi-level defaults
			self:removeDefaults(db[k], v, blocker and blocker[k])
			if next(db[k]) == nil then
				db[k] = nil
			end
		else
			-- check if the current value matches the default, and that its not blocked by another defaults table
			if db[k] == defaults[k] and (not blocker or blocker[k] == nil) then
				db[k] = nil
			end
		end
	end
end

function IceHUD:populateDefaults(db, defaults, blocker)
	-- remove all metatables from the db, so we don't accidentally create new sub-tables through them
	setmetatable(db, nil)
	-- loop through the defaults and add their content
	for k,v in pairs(defaults) do
		if type(v) == "table" and type(db[k]) == "table" then
			-- if a blocker was set, dive into it, to allow multi-level defaults
			self:populateDefaults(db[k], v, blocker and blocker[k])
		else
			-- check if the current value matches the default, and that its not blocked by another defaults table
			if db[k] == nil then
				db[k] = defaults[k]
			end
		end
	end
end

IceHUD.Location = "Interface\\AddOns\\IceHUD"

StaticPopupDialogs["ICEHUD_CUSTOM_BAR_CREATED"] =
{
	text = L["A custom bar has been created and can be configured through Module Settings => MyCustomBar. It is highly recommended that you change the bar name of this module so that it's easier to identify."],
	button1 = OKAY,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 0,
	OnShow = function(self)
		self:SetFrameStrata("TOOLTIP")
	end,
	OnHide = function(self)
		self:SetFrameStrata("DIALOG")
	end,
}

StaticPopupDialogs["ICEHUD_CUSTOM_COUNTER_CREATED"] =
{
	text = L["A custom counter has been created and can be configured through Module Settings => MyCustomCounter. It is highly recommended that you change the bar name of this module so that it's easier to identify."],
	button1 = OKAY,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 0,
	OnShow = function(self)
		self:SetFrameStrata("TOOLTIP")
	end,
	OnHide = function(self)
		self:SetFrameStrata("DIALOG")
	end,
}

StaticPopupDialogs["ICEHUD_CUSTOM_COUNTER_BAR_CREATED"] =
{
	text = L["A custom counter bar has been created and can be configured through Module Settings => MyCustomCounterBar. It is highly recommended that you change the bar name of this module so that it's easier to identify."],
	button1 = OKAY,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 0,
	OnShow = function(self)
		self:SetFrameStrata("TOOLTIP")
	end,
	OnHide = function(self)
		self:SetFrameStrata("DIALOG")
	end,
}

StaticPopupDialogs["ICEHUD_CUSTOM_CD_CREATED"] =
{
	text = L["A custom cooldown bar has been created and can be configured through Module Settings => MyCustomCD. It is highly recommended that you change the bar name of this module so that it's easier to identify."],
	button1 = OKAY,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 0,
	OnShow = function(self)
		self:SetFrameStrata("TOOLTIP")
	end,
	OnHide = function(self)
		self:SetFrameStrata("DIALOG")
	end,
}

StaticPopupDialogs["ICEHUD_CUSTOM_HEALTH_CREATED"] =
{
	text = L["A custom health bar has been created and can be configured through Module Settings => MyCustomHealth. It is highly recommended that you change the bar name of this module so that it's easier to identify."],
	button1 = OKAY,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 0,
	OnShow = function(self)
		self:SetFrameStrata("TOOLTIP")
	end,
	OnHide = function(self)
		self:SetFrameStrata("DIALOG")
	end,
}

StaticPopupDialogs["ICEHUD_CUSTOM_MANA_CREATED"] =
{
	text = L["A custom mana bar has been created and can be configured through Module Settings => MyCustomMana. It is highly recommended that you change the bar name of this module so that it's easier to identify."],
	button1 = OKAY,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 0,
	OnShow = function(self)
		self:SetFrameStrata("TOOLTIP")
	end,
	OnHide = function(self)
		self:SetFrameStrata("DIALOG")
	end,
}

StaticPopupDialogs["ICEHUD_DELETE_CUSTOM_MODULE"] =
{
	text = L["Are you sure you want to delete this module? This will remove all settings associated with it and cannot be un-done."],
	button1 = YES,
	button2 = NO,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 0,
	OnShow = function(self)
		self:SetFrameStrata("TOOLTIP")
	end,
	OnHide = function(self)
		self:SetFrameStrata("DIALOG")
	end,
	OnAccept = function(self)
		IceHUD.IceCore:DeleteDynamicModule(self.data)
		self.data = nil
	end,
}

StaticPopupDialogs["ICEHUD_CHANGED_DOGTAG"] = {
	text = L["This option requires the UI to be reloaded. Do you wish to reload it now?"],
	button1 = YES,
	OnShow = function(self)
		self:SetFrameStrata("TOOLTIP")
	end,
	OnHide = function(self)
		self:SetFrameStrata("DIALOG")
	end,
	OnAccept = function()
		ReloadUI()
	end,
	button2 = NO,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 0
}

StaticPopupDialogs["ICEHUD_CHANGED_PROFILE_COMBAT"] = {
	text = L["You have changed IceHUD profiles while in combat. This can cause problems due to Blizzard's secure frame policy. You may need to reload your UI to repair IceHUD."],
	button1 = OKAY,
	OnShow = function(self)
		self:SetFrameStrata("TOOLTIP")
	end,
	OnHide = function(self)
		self:SetFrameStrata("DIALOG")
	end,
	timeout = 0,
	whileDead = 1,
	hideOnEscape = 0
}

function IceHUD:OnInitialize()
	self:SetDebugging(false)
	self:Debug("IceHUD:OnInitialize()")

	self.IceCore = IceCore:new()
	self:RegisterPendingModules()
	self.IceCore:SetupDefaults()
	bReadyToRegisterModules = true

	self.db = LibStub("AceDB-3.0"):New("IceCoreDB", self.IceCore.defaults, true)
	if not self.db or not self.db.global or not self.db.profile then
		print(L["Error: IceHUD database not loaded correctly.  Please exit out of WoW and delete the database file (IceHUD.lua) found in: \\World of Warcraft\\WTF\\Account\\<Account Name>>\\SavedVariables\\"])
		return
	end

	self.db.RegisterCallback(self, "OnProfileShutdown", "PreProfileChanged")
	self.db.RegisterCallback(self, "OnProfileChanged", "PostProfileChanged")
	self.db.RegisterCallback(self, "OnProfileReset", "ProfileReset")
	self.db.RegisterCallback(self, "OnProfileCopied", "ProfileCopied")

	self:NotifyNewDb()

	ConfigDialog:SetDefaultSize("IceHUD", 775, 650)
	self:RegisterChatCommand("icehud", function()
			if not UnitAffectingCombat("player") then
				IceHUD:OpenConfig()
			else
				DEFAULT_CHAT_FRAME:AddMessage(L["|cff8888ffIceHUD|r: Combat lockdown restriction. Leave combat and try again."])
			end
		end)

	-- hack to allow /icehudcl to continue to function by loading the LoD options module and then re-calling the command
	--[===[@non-debug@
	self:RegisterChatCommand("icehudcl", function(arg)
		self:UnregisterChatCommand("icehudcl")
		self:LoadOptions()
		LibStub("AceConfigCmd-3.0"):HandleCommand("icehudcl", "IceHUD", arg)
		end)
	--@end-non-debug@]===]

	self:SyncSettingsVersions()

	self:InitLDB()
	if SML then
		SML.RegisterCallback(self, "LibSharedMedia_Registered", "UpdateMedia")
	end
end


function IceHUD:NotifyNewDb()
	self.IceCore.accountSettings = self.db.global
	self.IceCore.settings = self.db.profile
	self.IceCore:SetModuleDatabases()

	self.IceCore:CheckDisplayUpdateMessage()
end


function IceHUD:NotifyOptionsChange()
	if ACR then
		ACR:NotifyChange("IceHUD")
	end
end

function IceHUD:OnEnable(isFirst)
--	if isFirst then
		self:SetDebugging(self.IceCore:GetDebug())
		self.debugFrame = ChatFrame1
--	end
	self:Debug("IceHUD:OnEnable()")

	if self.db.profile.enable then
		self.IceCore:Enable()
	end

	-- Add dual-spec support
	local LibDualSpec = LibStub('LibDualSpec-1.0', true)
	if LibDualSpec then
		LibDualSpec:EnhanceDatabase(self.db, "IceHUD")
		self.dbEnhanced = true
	end

	if IceHUD_Options then
		IceHUD_Options:OnLoad()
	end
end

-- add settings changes/updates here so that existing users don't lose their settings
function IceHUD:SyncSettingsVersions()
	if not self.IceCore.settings.updatedOocNotFull then
		self.IceCore.settings.updatedOocNotFull = true
		self.IceCore.settings.alphaNotFull = self.IceCore.settings.alphaTarget
		self.IceCore.settings.alphaNotFullbg = self.IceCore.settings.alphaTargetbg
	end
end


function IceHUD:InitLDB()
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)

	if (LDB) then
		local ldbButton = LDB:NewDataObject("IceHUD", {
			type = "launcher",
			text = L["IceHUD"],
			label = L["IceHUD"],
			icon = "Interface\\Icons\\Spell_Frost_Frost",
			OnClick = function(button, msg)
				if not UnitAffectingCombat("player") then
					IceHUD:OpenConfig()
				else
					DEFAULT_CHAT_FRAME:AddMessage(L["|cff8888ffIceHUD|r: Combat lockdown restriction. Leave combat and try again."])
				end
			end,
		})

		if icon then
			icon:Register("IceHUD", ldbButton, self.db.profile.minimap)
		end

		if ldbButton then
			function ldbButton:OnTooltipShow()
				---@diagnostic disable-next-line: undefined-field
				self:AddLine(L["IceHUD"] .. " @project-version@")
				---@diagnostic disable-next-line: undefined-field
				self:AddLine(L["Click to open IceHUD options."], 1, 1, 1)
			end
		end
	end
end

-- blizzard interface options
local blizOptionsPanel = CreateFrame("FRAME", "IceHUDConfigPanel", UIParent)
blizOptionsPanel.name = "IceHUD"
blizOptionsPanel.button = CreateFrame("BUTTON", "IceHUDOpenConfigButton", blizOptionsPanel, IceHUD.UsesUIPanelButtonTemplate and "UIPanelButtonTemplate" or "UIPanelButtonTemplate2")
blizOptionsPanel.button:SetText("Open IceHUD configuration")
blizOptionsPanel.button:SetWidth(240)
blizOptionsPanel.button:SetHeight(30)
blizOptionsPanel.button:SetScript("OnClick", function(self) HideUIPanel(InterfaceOptionsFrame) HideUIPanel(GameMenuFrame) IceHUD:OpenConfig() end)
blizOptionsPanel.button:SetPoint('TOPLEFT', blizOptionsPanel, 'TOPLEFT', 20, -20)
if InterfaceOptions_AddCategory then
	InterfaceOptions_AddCategory(blizOptionsPanel)
elseif Settings then
	local category = Settings.RegisterCanvasLayoutCategory(blizOptionsPanel, "IceHUD")
	Settings.RegisterAddOnCategory(category)
end

function IceHUD:OpenConfig()
	if not ConfigDialog then return end

	if not self:LoadOptions() then
		return
	end

	if ConfigDialog.OpenFrames["IceHUD"] ~= nil then
		ConfigDialog:Close("IceHUD")
	else
		ConfigDialog:Open("IceHUD")
	end
end

function IceHUD:LoadOptions()
	if not self.optionsLoaded then
		local loaded, reason = LoadAddOn("IceHUD_Options")
		if not loaded then
			print("Failed to load options module. Reason: " .. reason)
			return false
		else
			self.optionsLoaded = true
		end
	end

	return true
end

function IceHUD:Debug(...)
	if self.debugging then
		local msg = ""
		for n=1,select('#', ...) do
			msg = msg .. tostring(select(n, ...)) .. " "
		end
		if self.debugFrame then
			self.debugFrame:AddMessage(msg)
		else
			print(msg)
		end
	end
end

function IceHUD:SetDebugging(bIsDebugging)
	self.debugging = bIsDebugging
end

-- rounding stuff
function IceHUD:MathRound(num, idp)
	if not num then
		return nil
	end

	local mult = 10^(idp or 0)
	return math.floor(num  * mult + 0.5) / mult
end

-- 12.1 made index- and slot-based aura lookups raise a Lua error for addons whenever auras
-- are secret (combat, encounters, mythic+, rated pvp). Anything that can be looked up by
-- spell ID or name should be, instead.
function IceHUD:CanIterateAuras()
	return not IceHUD.ShouldAurasBeSecret or not IceHUD.ShouldAurasBeSecret()
end

-- Auras with unreadable timing can't be rendered, and substituting zero would draw an
-- empty bar as though the aura had expired, so callers get nil and skip them.
function IceHUD:GetAuraRemaining(aura)
	if not IceHUD.CanAccessValue(aura) or not aura then
		return nil
	end

	if not IceHUD.CanAccessValue(aura.duration) or not IceHUD.CanAccessValue(aura.expirationTime) then
		return nil
	end

	return aura.expirationTime - GetTime()
end

-- A present aura whose stack count is secret counts as one so callers don't read it
-- as absent.
function IceHUD:GetAuraApplications(aura)
	if not IceHUD.CanAccessValue(aura) or not aura then
		return 0
	end

	if not IceHUD.CanAccessValue(aura.applications) then
		return 1
	end

	return aura.applications
end

-- Spell ID lookups can't be filtered by caster, so this stands in for the old
-- sourceUnit == "player" test. It also matches pet-cast auras, which that did not.
function IceHUD:IsAuraFromPlayer(aura)
	return not IceHUD.CanAccessValue(aura.isFromPlayerOrPlayerPet) or aura.isFromPlayerOrPlayerPet
end

-- Unit comparisons are secret on addon-restricted maps (12.1+), and compound tokens such as
-- "targettarget" are always secret there, so an unreadable answer counts as "different units".
function IceHUD:IsSameUnit(unit1, unit2)
	local isSame = UnitIsUnit(unit1, unit2)
	return IceHUD.CanAccessValue(isSame) and isSame or false
end

-- A unit's assigned role is secret while its identity is restricted (12.1+), and a secret string
-- can't be compared against a role name, so no role is reported rather than a wrong one.
function IceHUD:GetUnitRoles(unit)
	if not UnitGroupRolesAssigned then
		return false, false, false
	end

	if not IceHUD.UnitGroupRolesReturnsRoleString then
		return UnitGroupRolesAssigned(unit)
	end

	local role = UnitGroupRolesAssigned(unit)
	if not IceHUD.CanAccessValue(role) then
		return false, false, false
	end

	return role == "TANK", role == "HEALER", role == "DAMAGER"
end

function IceHUD:GetBuffCount(unit, ability, onlyMine, matchByName)
	return IceHUD:GetAuraCount("HELPFUL", unit, ability, onlyMine, matchByName)
end

function IceHUD:GetDebuffCount(unit, ability, onlyMine, matchByName)
	return IceHUD:GetAuraCount("HARMFUL", unit, ability, onlyMine, matchByName)
end

function IceHUD:GetAuraCount(auraType, unit, ability, onlyMine, matchByName)
	if not unit or not ability then
		return 0, nil
	end

	if unit == "main hand weapon" or unit == "off hand weapon" then
		local hasMainHandEnchant, mainHandExpiration, mainHandCharges, mainHandEnchantID, hasOffHandEnchant, offHandExpiration, offHandCharges, offHandEnchantID
			= IceHUD.GetWeaponEnchantInfo()

		if unit == "main hand weapon" and hasMainHandEnchant then
			return mainHandCharges, nil
		elseif unit == "off hand weapon" and hasOffHandEnchant then
			return offHandCharges, nil
		end

		return 0, nil
	end

	local filter = auraType..(onlyMine and "|PLAYER" or "")
	local spellID = tonumber(ability)

	-- Support for Spell IDs
	if spellID and IceHUD.GetUnitAuraBySpellID then
		local aura = IceHUD.GetUnitAuraBySpellID(unit, spellID)
		return IceHUD:GetAuraApplications(aura), nil
	elseif spellID and IceHUD.GetPlayerAuraBySpellID then
		local aura = C_UnitAuras.GetPlayerAuraBySpellID(ability)
		if aura ~= nil then
			return aura.applications, nil
		else
			return 0, nil
		end
	end

	-- An exact name hit avoids iterating, which the scan below can't do while auras
	-- are secret. Misses still fall through so partial names keep working out of combat.
	if matchByName and IceHUD.GetAuraDataBySpellName then
		local aura = IceHUD.GetAuraDataBySpellName(unit, ability, filter)
		if IceHUD.CanAccessValue(aura) and aura then
			return IceHUD:GetAuraApplications(aura), nil
		end
	end

	if not IceHUD:CanIterateAuras() then
		return 0, nil
	end

	local i = 1
	local name, _, texture, applications
	if IceHUD.SpellFunctionsReturnRank then
		name, _, texture, applications = IceHUD.UnitAura(unit, i, filter)
	else
		name, texture, applications = IceHUD.UnitAura(unit, i, filter)
	end
	while name and texture do
		if (not matchByName and string.match(texture:upper(), ability:upper()))
			or (matchByName and string.match(name:upper(), ability:upper())) then
			return applications, i
		end

		i = i + 1
		if IceHUD.SpellFunctionsReturnRank then
			name, _, texture, applications = IceHUD.UnitAura(unit, i, filter)
		else
			name, texture, applications = IceHUD.UnitAura(unit, i, filter)
		end
	end

	return 0, nil
end

do
	local retval = {}

	-- The filter is unused here: a spell ID already implies helpful/harmful, and no
	-- caller asks for the other filter flags.
	local function HasBuffsBySpellID(unit, spellIDs, filter)
		for i=1, #spellIDs do
			local aura = IceHUD.GetUnitAuraBySpellID(unit, spellIDs[i])
			if not IceHUD.CanAccessValue(aura) or not aura then
				retval[i] = false
			elseif not IceHUD.CanAccessValue(aura.applications) or aura.applications == 0 then
				retval[i] = true
			else
				retval[i] = aura.applications
			end
		end

		return retval
	end

	local function HasBuffsByIndex(unit, spellIDs, filter)
		for i=1, #spellIDs do
			retval[i] = false
		end

		local i = 1
		local name, _, texture, applications, _, _, _, _, _, _, auraID
		if IceHUD.SpellFunctionsReturnRank then
			name, _, texture, applications, _, _, _, _, _, _, auraID = IceHUD.UnitAura(unit, i, filter)
		else
			name, texture, applications, _, _, _, _, _, _, auraID = IceHUD.UnitAura(unit, i, filter)
		end

		if not IceHUD.CanAccessValue(auraID) then
			return retval
		end

		while name do
			for j=1, #spellIDs do
				if IceHUD.CanAccessValue(auraID) and spellIDs[j] == auraID then
					retval[j] = applications == 0 and true or applications
					break
				end
			end

			i = i + 1
			if IceHUD.SpellFunctionsReturnRank then
				name, _, texture, applications, _, _, _, _, _, _, auraID = IceHUD.UnitAura(unit, i, filter)
			else
				name, texture, applications, _, _, _, _, _, _, auraID = IceHUD.UnitAura(unit, i, filter)
			end
		end

		return retval
	end

	-- Index-based aura lookups hard error for addons while auras are secret (12.1+),
	-- so query each spell ID directly wherever that API exists.
	function IceHUD:HasBuffs(unit, spellIDs, filter)
		if IceHUD.GetUnitAuraBySpellID then
			return HasBuffsBySpellID(unit, spellIDs, filter)
		end

		return HasBuffsByIndex(unit, spellIDs, filter)
	end

	function IceHUD:HasDebuffs(unit, spellIDs, filter)
		return IceHUD:HasBuffs(unit, spellIDs, filter and filter.."|HARMFUL" or "HARMFUL")
	end

	function IceHUD:HasAnyBuff(unit, spellIDs, filter)
		local buffs = IceHUD:HasBuffs(unit, spellIDs, filter)

		for i=1, #buffs do
			if buffs[i] then
				return true
			end
		end

		return false
	end

	function IceHUD:HasAnyDebuff(unit, spellIDs, filter)
		local debuffs = IceHUD:HasDebuffs(unit, spellIDs, filter)

		for i=1, #debuffs do
			if debuffs[i] then
				return true
			end
		end

		return false
	end
end

function IceHUD:OnDisable()
	IceHUD.IceCore:Disable()
end

function IceHUD:PreProfileChanged(db)
	if UnitAffectingCombat("player") then
		StaticPopup_Show("ICEHUD_CHANGED_PROFILE_COMBAT")
	end
	self.IceCore:Disable()
end

function IceHUD:PostProfileChanged(db, newProfile)
	self:NotifyNewDb()
	if self.db.profile.enable then
		self.IceCore:Enable()
	end
end

function IceHUD:ProfileReset()
	ReloadUI()
end
function IceHUD:ProfileCopied()
	ReloadUI()
end

function IceHUD:Clamp(value, min, max)
	if value < min then
		value = min
	elseif value > max then
		value = max
	elseif value ~= value or not (value >= min and value <= max) then -- check for nan...
		value = min
	end

	return value
end

function IceHUD:ShouldSwapToVehicle(...)
	local arg1, arg2 = ...

	if (arg1 == "player") then
		if (arg2) then
			return true
		end
	end

	if (UnitHasVehicleUI("player")) then
		return true
	end
end

function IceHUD:xor(val1, val2)
	return val1 and not val2 or val2 and not val1
end

function IceHUD:GetSelectValue(info, val)
	for k,v in pairs(info.option.values) do
		if v == val then
			return k
		end
	end

	return 1
end

function IceHUD:Register(element)
	assert(element, "Trying to register a nil module")
	if not bReadyToRegisterModules then
		pendingModuleLoads[#pendingModuleLoads+1] = element
	else
		self.IceCore:Register(element)
	end
end

function IceHUD:RegisterPendingModules()
	for i=1, #pendingModuleLoads do
		self.IceCore:Register(pendingModuleLoads[i])
	end
	pendingModuleLoads = {}
end

function IceHUD:UpdateMedia(event, mediatype, key)
	if not self.db.profile or not self.IceCore.enabled then
		return
	end

	if mediatype == "font" then
		if key == self.db.profile.fontFamily then
			IceHUD.IceCore:SetFontFamily(key)
		end
	elseif mediatype == "statusbar" then
		if self.TargetOfTarget and self.TargetOfTarget.moduleSettings.enabled and key == self.TargetOfTarget.moduleSettings.texture then
			self.TargetOfTarget:Redraw()
		end
	end
end

function IceHUD:CreateCustomModuleAndNotify(moduleKey, settings)
	local newMod = nil
	local popupMsg
	if moduleKey == "Bar" then -- custom bar
		newMod = IceCustomBar:new()
		popupMsg = "ICEHUD_CUSTOM_BAR_CREATED"
	elseif moduleKey == "Counter" then -- custom counter
		newMod = IceCustomCount:new()
		popupMsg = "ICEHUD_CUSTOM_COUNTER_CREATED"
	elseif moduleKey == "CounterBar" then -- custom counter bar
		newMod = IceCustomCounterBar:new()
		popupMsg = "ICEHUD_CUSTOM_COUNTER_BAR_CREATED"
	elseif moduleKey == "CD" then -- cooldown bar
		newMod = IceCustomCDBar:new()
		popupMsg = "ICEHUD_CUSTOM_CD_CREATED"
	elseif moduleKey == "Health" then -- custom health bar
		newMod = IceCustomHealth:new()
		popupMsg = "ICEHUD_CUSTOM_HEALTH_CREATED"
	elseif moduleKey == "Mana" then -- custom mana bar
		newMod = IceCustomMana:new()
		popupMsg = "ICEHUD_CUSTOM_MANA_CREATED"
	end

	if newMod ~= nil then
		IceHUD.IceCore:AddNewDynamicModule(newMod, settings)
		ConfigDialog:SelectGroup("IceHUD", "modules", newMod.elementName)
		StaticPopup_Show(popupMsg)
	end
end

local function CheckLFGMode(mode)
	return (mode ~= nil and mode ~= "abandonedInDungeon" and mode ~= "queued")
end

function IceHUD:GetIsInLFGGroup()
	if not GetLFGMode then
		return false
	end

	local mode, submode
	if LE_LFG_CATEGORY_LFD then
		mode, submode = GetLFGMode(LE_LFG_CATEGORY_LFD)
	else
		mode, submode = GetLFGMode()
	end
	local IsInLFGGroup = CheckLFGMode(mode)

	if not LE_LFG_CATEGORY_LFD then
		return IsInLFGGroup
	end

	if not IsInLFGGroup then
		mode, submode = GetLFGMode(LE_LFG_CATEGORY_RF)
		IsInLFGGroup = CheckLFGMode(mode)
	end
	if not IsInLFGGroup then
		mode, submode = GetLFGMode(LE_LFG_CATEGORY_SCENARIO)
		IsInLFGGroup = CheckLFGMode(mode)
	end
	if not IsInLFGGroup then
		mode, submode = GetLFGMode(LE_LFG_CATEGORY_LFR)
		IsInLFGGroup = CheckLFGMode(mode)
	end

	return IsInLFGGroup
end

function IceHUD:OutOfCombatWrapper(func)
	return function(...)
		return IceHUD:RunOnLeaveCombat(func, ...)
	end
end

do
	local in_combat = false
	local in_lockdown = false
	local actions_to_perform = {}
	local pool = setmetatable({}, {__mode='k'})
	function IceHUD:PLAYER_REGEN_ENABLED()
		in_combat = false
		in_lockdown = false
		for i, t in ipairs(actions_to_perform) do
			t.f(unpack(t, 1, t.n))
			actions_to_perform[i] = nil
			wipe(t)
			pool[t] = true
		end
	end
	function IceHUD:PLAYER_REGEN_DISABLED()
		in_combat = true
	end
	function IceHUD:RunOnLeaveCombat(func, ...)
		if not in_combat then
			-- out of combat, call right away and return
			func(...)
			return
		end
		if not in_lockdown then
			in_lockdown = InCombatLockdown() -- still in PLAYER_REGEN_DISABLED
			if not in_lockdown then
				func(...)
				return
			end
		end
		local t = next(pool) or {}
		pool[t] = nil

		t.f = func
		local n = select('#', ...)
		t.n = n
		for i = 1, n do
			t[i] = select(i, ...)
		end
		actions_to_perform[#actions_to_perform+1] = t
	end
end
