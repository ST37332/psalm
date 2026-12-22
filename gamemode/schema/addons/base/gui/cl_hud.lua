if CLIENT then
    hook.Add("HUDPaint", "Psalm.Schema.City17HUD", function()
        local ply = LocalPlayer()
        if not IsValid(ply) then return end
        draw.SimpleText("CITY 17 // TEST SECTOR", "DermaDefaultBold", 24, ScrH() - 48, Color(180, 190, 195))
        draw.SimpleText("HP " .. ply:Health(), "DermaDefault", 24, ScrH() - 30, Color(220, 220, 220))
    end)
end
