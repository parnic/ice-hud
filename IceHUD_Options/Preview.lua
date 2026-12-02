IceHUD_Options = IceHUD_Options or {}

local SAMPLE_FILL = {
	Health = 0.70,
	Mana = 0.85,
	Cast = 0.50,
	Absorb = 0.40,
	Threat = 0.55,
}

local activePreviews = {}

local function SampleFill(name)
	for key, pct in pairs(SAMPLE_FILL) do
		if string.find(name, key, 1, true) then
			return pct
		end
	end
	return 0.65
end

local function PreviewScale()
	local height = IceHUD.IceCore:GetBarHeight()
	if not height or height <= 0 then
		return 0.5
	end
	local scale = 180 / height
	if scale > 0.7 then
		scale = 0.7
	elseif scale < 0.25 then
		scale = 0.25
	end
	return scale
end

local function ResetPool(host)
	if not host or not host.bars then
		return
	end
	for i = 1, #host.bars do
		host.bars[i]:Hide()
	end
	host.used = 0
end

local function AcquireBar(host)
	host.bars = host.bars or {}
	host.used = (host.used or 0) + 1
	local bar = host.bars[host.used]
	if not bar then
		bar = CreateFrame("Frame", nil, host)
		bar:EnableMouse(false)
		bar.bg = bar:CreateTexture(nil, "BACKGROUND")
		bar.bg:SetPoint("BOTTOMLEFT")
		bar.bg:SetPoint("BOTTOMRIGHT")
		bar.fill = bar:CreateTexture(nil, "ARTWORK")
		bar.fill:SetPoint("BOTTOMLEFT")
		bar.fill:SetPoint("BOTTOMRIGHT")
		host.bars[host.used] = bar
	end
	bar:SetParent(host)
	bar:Show()
	return bar
end

local function DrawBar(host, module)
	local settings = module.moduleSettings
	if not settings or not settings.enabled then
		return
	end
	if not module.IsBarElement or not module.GetMyBarTextureName then
		return
	end

	local width = IceHUD.IceCore:GetBarWidth() + (settings.widthModifier or 0)
	local height = IceHUD.IceCore:GetBarHeight()
	local frame = AcquireBar(host)
	frame:SetWidth(width)
	frame:SetHeight(height)
	frame:SetScale(settings.scale or 1)

	local bg = frame.bg
	bg:SetHeight(height)
	bg:SetTexture(IceElement.TexturePath .. module:GetMyBarBgTextureName() .. "BG")
	local bgBlend = IceHUD.IceCore:GetBarBgBlendMode()
	if bgBlend then
		bg:SetBlendMode(bgBlend)
	end
	local side = settings.side
	if side == IceCore.Side.Left then
		bg:SetTexCoord(1, 0, 0, 1)
	else
		bg:SetTexCoord(0, 1, 0, 1)
	end
	local br, bgc, bb = IceHUD.IceCore:GetBackgroundColor()
	bg:SetVertexColor(br or 0.2, bgc or 0.2, bb or 0.2, 0.85)
	if settings.barVisible and settings.barVisible.bg == false then
		bg:Hide()
	else
		bg:Show()
	end

	local fillPct = SampleFill(module.elementName)
	local fill = frame.fill
	fill:SetHeight(height * fillPct)
	fill:SetTexture(module:GetBarTexturePath())
	local blend = IceHUD.IceCore:GetBarBlendMode()
	if blend then
		fill:SetBlendMode(blend)
	end
	local top = 1 - fillPct
	if side == IceCore.Side.Left then
		fill:SetTexCoord(1, 0, top, 1)
	else
		fill:SetTexCoord(0, 1, top, 1)
	end
	local r, g, b = module:GetColor(module.elementName, 1)
	fill:SetVertexColor(r or 0.2, g or 0.7, b or 0.2, 1)
	if settings.barVisible and settings.barVisible.bar == false then
		fill:Hide()
	else
		fill:Show()
	end

	local pos = module.GetBarPositionSettings and module:GetBarPositionSettings() or settings
	local ownPoint = "LEFT"
	if pos.side == ownPoint then
		ownPoint = "RIGHT"
	end
	local offx = (IceHUD.IceCore:GetBarProportion() * IceHUD.IceCore:GetBarWidth() * pos.offset)
		+ (pos.offset * IceHUD.IceCore:GetBarSpace())
	if pos.side == IceCore.Side.Left then
		offx = offx * -1
	end
	offx = offx + (pos.barHorizontalOffset or 0)
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOM"..ownPoint, host, "BOTTOM"..pos.side, offx, pos.barVerticalOffset or 0)
end

function IceHUD_Options.ClearPreview(widget)
	if not widget then
		return
	end
	activePreviews[widget] = nil
	if widget.host then
		ResetPool(widget.host)
		widget.host:Hide()
	end
end

function IceHUD_Options.PaintPreview(widget)
	if not widget or not widget.frame then
		return
	end
	if not IceHUD.WowForever or not IceHUD.IceCore then
		return
	end

	activePreviews[widget] = true
	if not widget.host then
		widget.host = CreateFrame("Frame", nil, widget.frame)
		widget.host:EnableMouse(false)
	end
	local host = widget.host
	host:SetParent(widget.frame)
	host:ClearAllPoints()
	host:SetAllPoints(widget.frame)
	host:Show()
	ResetPool(host)

	local names = IceHUD_Options.GetPreviewModules and IceHUD_Options.GetPreviewModules(widget.pageKey)
	if not names then
		return
	end

	host:SetScale(PreviewScale())

	for i = 1, #names do
		local module = IceHUD.IceCore:GetModuleByName(names[i])
		if module then
			DrawBar(host, module)
		end
	end
end

function IceHUD_Options._FlushPreviews()
	IceHUD_Options._previewPending = nil
	for widget in pairs(activePreviews) do
		if widget.frame and widget.frame:IsShown() then
			IceHUD_Options.PaintPreview(widget)
		else
			activePreviews[widget] = nil
		end
	end
end

function IceHUD_Options.RefreshPreviews()
	if not IceHUD.WowForever then
		return
	end
	if IceHUD_Options._previewPending then
		return
	end
	IceHUD_Options._previewPending = true
	if C_Timer and C_Timer.After then
		C_Timer.After(0, IceHUD_Options._FlushPreviews)
	else
		IceHUD_Options._FlushPreviews()
	end
end
