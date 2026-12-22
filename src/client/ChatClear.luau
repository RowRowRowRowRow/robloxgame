--!strict
-- Keeps the top-centre UI (vote panel, HUD scoreboard) and the chat window (top-left) apart:
-- shrinkChat() makes the chat window a little smaller, and place() keeps a block centred at the
-- top, scaling it down so it fits between the chat and an equal margin on the right.

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local MARGIN = 10 -- gap kept between a block and the chat window / screen edge
local MIN_SCALE = 0.5 -- smallest a block shrinks to
local CHAT_WIDTH, CHAT_HEIGHT = 0.8, 0.85 -- chat window size relative to Roblox's default

local Screen = require(script.Parent.Screen)

local ChatClear = {}

local function isTextChat(): boolean
	return TextChatService.ChatVersion == Enum.ChatVersion.TextChatService
end

-- Shrinks the chat window once it exists. Legacy chat is resized through SetCore, which only
-- works after the chat scripts have registered it, so that retries for a while.
function ChatClear.shrinkChat()
	task.spawn(function()
		if isTextChat() then
			local window = TextChatService:WaitForChild("ChatWindowConfiguration", 10) :: ChatWindowConfiguration?
			if window then
				window.WidthScale = CHAT_WIDTH
				window.HeightScale = CHAT_HEIGHT
			end
			return
		end
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local chat = playerGui:WaitForChild("Chat", 30)
		local frame = chat and chat:WaitForChild("Frame", 10)
		if not frame or not frame:IsA("GuiObject") then
			return
		end
		task.wait(1) -- let the chat scripts apply their default size first
		local size = frame.Size
		local target = UDim2.new(
			size.X.Scale * CHAT_WIDTH,
			math.floor(size.X.Offset * CHAT_WIDTH),
			size.Y.Scale * CHAT_HEIGHT,
			math.floor(size.Y.Offset * CHAT_HEIGHT)
		)
		for _ = 1, 20 do
			if pcall(StarterGui.SetCore, StarterGui, "ChatWindowSize", target) then
				return
			end
			task.wait(0.5)
		end
	end)
end

-- Bottom-right corner of the visible chat window (legacy chat or TextChatService), in the
-- coordinates of a ScreenGui with the default GUI inset, or nil when no chat is showing.
function ChatClear.corner(playerGui: Instance): Vector2?
	if isTextChat() then
		local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		-- Hidden (it starts that way on phones) the window has no size, but the input bar still reports the place it
		-- would take: that kept every panel and the score 41 px off the top for a chat nobody could see.
		if not window or not window.Enabled or window.AbsoluteSize.X < 1 then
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

-- Centres `block` (AnchorPoint 0.5, 0; `width` px wide at scale 1) `top` px from the top of `gui`
-- (a ScreenGui with IgnoreGuiInset off) and sets `scale` so it clears the chat window.
function ChatClear.place(gui: ScreenGui, block: GuiObject, scale: UIScale, width: number, top: number)
	local screen = Screen.size(gui)
	local room = screen.X - 2 * MARGIN
	local chat = ChatClear.corner(gui.Parent :: Instance)
	if chat and chat.Y > top then
		room = screen.X - 2 * (chat.X + MARGIN)
	end
	block.Position = UDim2.new(0.5, 0, 0, top)
	scale.Scale = math.clamp(room / width, MIN_SCALE, Screen.scale())
end

return ChatClear
