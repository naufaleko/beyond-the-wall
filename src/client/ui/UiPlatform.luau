--!strict

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UiPlatform = {}

function UiPlatform.IsTouch(): boolean
	return UserInputService.TouchEnabled
end

function UiPlatform.IsMobileLayout(lastInputWasTouch: boolean?): boolean
	if not UserInputService.TouchEnabled then
		return false
	end
	local vpWidth = UiPlatform.GetViewportSize().X
	return not UserInputService.KeyboardEnabled or lastInputWasTouch == true or vpWidth <= 920
end

function UiPlatform.GetSafeTopInsetY(): number
	local insetTopLeft = GuiService:GetGuiInset()
	local topInset = math.max(58, insetTopLeft.Y + 12)
	return topInset
end

function UiPlatform.GetViewportSize(): Vector2
	local cam = Workspace.CurrentCamera
	if cam then
		return cam.ViewportSize
	end
	return Vector2.new(1280, 720)
end

function UiPlatform.Select<T>(pcValue: T, mobileValue: T): T
	if UserInputService.TouchEnabled then
		return mobileValue
	end
	return pcValue
end

return UiPlatform
