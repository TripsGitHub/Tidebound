-- Staff tags in chat: [Owner] and [Moderator] in front of their messages, from the
-- StaffRole attribute the server sets (server/StaffRoles.lua via Admin.lua).
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local TAGS = {
	Owner = '<font color="#FFC83C">[Owner]</font> ',
	Moderator = '<font color="#6EC8FF">[Moderator]</font> ',
}

TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local source = message.TextSource
	local sender = source and Players:GetPlayerByUserId(source.UserId)
	local tag = sender and TAGS[sender:GetAttribute("StaffRole")]
	if not tag then
		return nil
	end
	local props = Instance.new("TextChatMessageProperties")
	props.PrefixText = tag .. message.PrefixText
	return props
end
