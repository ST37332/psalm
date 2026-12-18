--- Client-side chat hooks: broadcasts typing state to the server as the chatbox opens and closes. Voice mode (the cycle key, its concommand, and the HUD badge) lives in `src/services/voice/cl_mode.lua`.
---@realm client

hook.Add("StartChat", "psalm.chat.typingStart", function()
    Psalm.Net:Start("chat.typing", true)
end)

hook.Add("FinishChat", "psalm.chat.typingFinish", function()
    Psalm.Net:Start("chat.typing", false)
end)
