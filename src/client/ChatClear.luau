--!strict
-- Keeps top-centred UI clear of the chat window (top-left). If a centred block would overlap the
-- chat, it moves right of the chat, shrinking to fit, or drops below it when even that won't fit.
-- Used by the vote panel and the HUD's score/timer/hint block.

local TextChatService = game:GetService("TextChatService")

local MARGIN = 8 -- gap kept between the block and the chat window / screen edge
local MIN_SCALE = 0.75 -- smallest a block shrinks to fit beside the chat

local ChatClear = {}

-- Bottom-right corner of the visible chat window (legacy chat or TextChatService), in the
-- coordinates of a ScreenGui with the default GUI inset, or nil when no chat is showing.
function ChatClear.corner(playerGui: Instance): Vector2?
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		if not window or not window.Enabled then
			return nil
		end
		local corner = window.AbsolutePosition + window.AbsoluteSize
		local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
		if bar and bar.Enabled then
			corner = corner:Max(bar.AbsolutePosition + bar.AbsoluteSize)
		end
		return if corner.X > 0 and corner.Y > 0 then corner else nil
	end
	local chat = playerGui:FindFirstChild("Chat")
	local frame = chat and chat:FindFirstChild("Frame")
	if not chat or not chat:IsA("ScreenGui") or not chat.Enabled or not frame or not frame:IsA("GuiObject") or not frame.Visible then
		return nil
	end
	return frame.AbsolutePosition + frame.AbsoluteSize
end

-- Positions `block` (AnchorPoint 0.5, 0; `width` px wide at scale 1, `top` px from the top when
-- centred) inside `gui` (a ScreenGui with IgnoreGuiInset off) and sets `scale` to fit.
function ChatClear.place(gui: ScreenGui, block: GuiObject, scale: UIScale, width: number, top: number)
	local screen = gui.AbsoluteSize
	local chat = ChatClear.corner(gui.Parent :: Instance)
	local x, y, s = screen.X / 2, top, 1
	if chat and (screen.X - width) / 2 < chat.X + MARGIN then
		local room = screen.X - chat.X - 2 * MARGIN
		if room >= width * MIN_SCALE then
			s = math.min(1, room / width)
			x = chat.X + MARGIN + width * s / 2
		else
			y = chat.Y + MARGIN
			s = math.clamp((screen.X - 2 * MARGIN) / width, 0.5, 1)
		end
	end
	block.Position = UDim2.fromOffset(x, y)
	scale.Scale = s
end

return ChatClear
