local AceGUI = LibStub("AceGUI-3.0")
local Type, Version = "IceHUD_UnitPreview", 1
if not AceGUI or (AceGUI:GetWidgetVersion(Type) or 0) >= Version then return end

local methods = {
	OnAcquire = function(self)
		self:SetHeight(220)
		self:SetWidth(400)
		self.pageKey = nil
	end,

	OnRelease = function(self)
		self.pageKey = nil
		if IceHUD_Options and IceHUD_Options.ClearPreview then
			IceHUD_Options.ClearPreview(self)
		end
	end,

	SetText = function(self, text)
		-- Stock AceConfigDialog sets description name before InjectInfo.
		if type(text) == "string" and text ~= "" and text ~= " " then
			self.pageKey = text
		end
	end,

	SetFontObject = function()
	end,

	SetDisabled = function()
	end,

	SetImage = function()
	end,

	SetImageSize = function()
	end,

	SetCustomData = function(self, arg)
		self.pageKey = arg and arg.page
		if IceHUD_Options and IceHUD_Options.PaintPreview then
			IceHUD_Options.PaintPreview(self)
		end
	end,
}

local function Constructor()
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:Hide()
	frame:EnableMouse(false)

	local widget = {
		frame = frame,
		type = Type,
		alignoffset = 0,
	}
	for method, func in pairs(methods) do
		widget[method] = func
	end

	frame:SetScript("OnShow", function()
		if not widget.pageKey then
			local option = widget.GetUserData and widget:GetUserData("option")
			widget.pageKey = option and option.arg and option.arg.page
		end
		if IceHUD_Options and IceHUD_Options.PaintPreview then
			IceHUD_Options.PaintPreview(widget)
		end
	end)

	return AceGUI:RegisterAsWidget(widget)
end

AceGUI:RegisterWidgetType(Type, Constructor, Version)
