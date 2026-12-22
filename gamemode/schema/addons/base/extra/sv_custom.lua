if SERVER then
    hook.Add("PlayerInitialSpawn", "Psalm.Schema.Welcome", function(ply)
        timer.Simple(2, function()
            if IsValid(ply) then
                ply:ChatPrint("Добро пожаловать в City 17. Это тестовая HL2RP схема.")
            end
        end)
    end)
end
