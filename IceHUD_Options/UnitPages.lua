IceHUD_Options = IceHUD_Options or {}

local L = LibStub("AceLocale-3.0"):GetLocale("IceHUD", false)

local UNIT_PAGES = {
	{
		key = "player",
		name = "Player",
		order = 2,
		modules = {
			{ "PlayerHealth", "Health" },
			{ "PlayerMana", "Mana" },
			{ "PlayerInfo", "Info" },
			{ "CastBar", "Cast" },
			{ "PlayerCC", "CC" },
			{ "PlayerInvuln", "Invuln" },
			{ "PlayerAbsorb", "Absorb" },
			{ "PlayerAlternatePower", "Alt Power" },
			{ "PlayerAltMana", "Alt Mana" },
			{ "GlobalCoolDown", "GCD" },
			{ "SwingTimer", "Swing" },
			{ "Threat", "Threat" },
			{ "RangeCheck", "Range" },
			{ "MirrorBarHandler", "Mirror" },
		},
	},
	{
		key = "target",
		name = "Target",
		order = 3,
		modules = {
			{ "TargetHealth", "Health" },
			{ "TargetMana", "Mana" },
			{ "TargetInfo", "Info" },
			{ "TargetCast", "Cast" },
			{ "TargetCC", "CC" },
			{ "TargetInvuln", "Invuln" },
			{ "TargetAbsorb", "Absorb" },
		},
	},
	{
		key = "focus",
		name = "Focus",
		order = 4,
		modules = {
			{ "FocusHealth", "Health" },
			{ "FocusMana", "Mana" },
			{ "FocusInfo", "Info" },
			{ "FocusCast", "Cast" },
			{ "FocusCC", "CC" },
			{ "FocusAbsorb", "Absorb" },
			{ "FocusThreat", "Threat" },
		},
	},
	{
		key = "pet",
		name = "Pet",
		order = 5,
		modules = {
			{ "PetHealth", "Health" },
			{ "PetMana", "Mana" },
			{ "PetInfo", "Info" },
		},
	},
	{
		key = "tot",
		name = "ToT",
		order = 6,
		modules = {
			{ "TargetOfTarget", "ToT" },
			{ "TargetTargetHealth", "Health" },
			{ "TargetTargetMana", "Mana" },
			{ "TargetTargetCast", "Cast" },
		},
	},
}

local PAGE_FOR_MODULE = {}
local PREVIEW_MODULES = {}

for i = 1, #UNIT_PAGES do
	local page = UNIT_PAGES[i]
	local names = {}
	for j = 1, #page.modules do
		local modName = page.modules[j][1]
		PAGE_FOR_MODULE[modName] = page.key
		names[#names + 1] = modName
	end
	PREVIEW_MODULES[page.key] = names
end

local function Loc(key)
	if L[key] then
		return L[key]
	end
	return key
end

local function StripDesc(opts)
	if type(opts) ~= "table" then
		return
	end
	for _, opt in pairs(opts) do
		if type(opt) == "table" then
			opt.desc = nil
			if opt.args then
				StripDesc(opt.args)
			end
		end
	end
end

local function WrapModuleOptions(module, label)
	local opts = module:GetOptions()
	StripDesc(opts)
	if opts.enabled then
		opts.enabled.name = Loc("Enable")
		opts.enabled.desc = nil
	end
	return {
		type = "group",
		name = Loc(label),
		inline = true,
		order = module.moduleSettings and 10 or 10,
		args = opts,
	}
end

local function PreviewOpt(pageKey)
	return {
		type = "description",
		name = pageKey,
		dialogControl = "IceHUD_UnitPreview",
		width = "full",
		order = 1,
		arg = { page = pageKey },
	}
end

function IceHUD_Options:GetPageForModule(elementName)
	if PAGE_FOR_MODULE[elementName] then
		return PAGE_FOR_MODULE[elementName]
	end
	local module = IceHUD.IceCore and IceHUD.IceCore:GetModuleByName(elementName)
	if module and module.moduleSettings and module.moduleSettings.customBarType then
		return "custom"
	end
	return "class"
end

function IceHUD_Options.GetPreviewModules(pageKey)
	if pageKey == "class" then
		local names = {}
		local elements = IceHUD.IceCore.elements
		for i = 1, #elements do
			local name = elements[i]:GetElementName()
			if IceHUD_Options:GetPageForModule(name) == "class" and elements[i].IsBarElement then
				names[#names + 1] = name
				if #names >= 4 then
					break
				end
			end
		end
		return names
	end
	return PREVIEW_MODULES[pageKey]
end

function IceHUD_Options:ApplyForeverLayout()
	if not IceHUD.WowForever then
		return
	end

	local options = self.options
	local assigned = {}

	for i = 1, #UNIT_PAGES do
		local page = UNIT_PAGES[i]
		local args = {
			preview = PreviewOpt(page.key),
		}
		local order = 10
		for j = 1, #page.modules do
			local modName, label = page.modules[j][1], page.modules[j][2]
			local module = IceHUD.IceCore:GetModuleByName(modName)
			if module then
				local group = WrapModuleOptions(module, label)
				group.order = order
				order = order + 1
				args[modName] = group
				assigned[modName] = true
			end
		end
		options.args[page.key] = {
			type = "group",
			name = Loc(page.name),
			order = page.order,
			args = args,
		}
	end

	local classArgs = {
		preview = PreviewOpt("class"),
	}
	local classOrder = 10
	local customArgs = {}
	if options.args.customModuleSelect then
		local selectCopy = {}
		for k, v in pairs(options.args.customModuleSelect) do
			selectCopy[k] = v
		end
		selectCopy.order = 1
		selectCopy.hidden = nil
		customArgs.customModuleSelect = selectCopy
	end
	if options.args.customModuleCreate then
		local createCopy = {}
		for k, v in pairs(options.args.customModuleCreate) do
			createCopy[k] = v
		end
		createCopy.order = 2
		createCopy.hidden = nil
		customArgs.customModuleCreate = createCopy
	end

	local elements = IceHUD.IceCore.elements
	for i = 1, #elements do
		local module = elements[i]
		local name = module:GetElementName()
		if not assigned[name] then
			if module.moduleSettings and module.moduleSettings.customBarType then
				local group = WrapModuleOptions(module, name)
				group.inline = false
				group.order = 20 + i
				customArgs[name] = group
			else
				local group = WrapModuleOptions(module, name)
				group.order = classOrder
				classOrder = classOrder + 1
				classArgs[name] = group
			end
		end
	end

	options.args.class = {
		type = "group",
		name = Loc("Class"),
		order = 7,
		args = classArgs,
	}
	options.args.custom = {
		type = "group",
		name = Loc("Custom"),
		order = 8,
		args = customArgs,
	}

	if options.args.modules then
		options.args.modules.hidden = true
	end
	if options.args.customModuleSelect then
		options.args.customModuleSelect.hidden = true
	end
	if options.args.customModuleCreate then
		options.args.customModuleCreate.hidden = true
	end
	if options.args.positioningSettings then
		options.args.positioningSettings.name = Loc("Position")
		options.args.positioningSettings.desc = nil
	end
	if options.args.barSettings then
		options.args.barSettings.name = Loc("Bars")
		options.args.barSettings.desc = nil
		local moduleOpts = options.args.modules and options.args.modules.args
		if moduleOpts and moduleOpts.bbbGlobalTextSettings then
			moduleOpts.bbbGlobalTextSettings.desc = nil
			options.args.barSettings.args.textAppearance = moduleOpts.bbbGlobalTextSettings
		end
	end
	if options.args.alphaSettings then
		options.args.alphaSettings.desc = nil
	end
	if options.args.colors then
		options.args.colors.desc = nil
	end
	if options.args.faq then
		options.args.faq.order = 90
	end
end
