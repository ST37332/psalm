include("shared.lua")

function ENT:Draw()
    self:DrawModel()
    local definition = Psalm and Psalm.Items and Psalm.Items[self:GetItemID()]
    local name = definition and definition.name or self:GetItemID()
    if not name or name == "" then return end
    local pos = self:GetPos() + Vector(0, 0, 16)
    local ang = LocalPlayer():EyeAngles()
    ang:RotateAroundAxis(ang:Forward(), 90)
    ang:RotateAroundAxis(ang:Right(), 90)
    cam.Start3D2D(pos, Angle(0, ang.y, 90), 0.08)
        draw.SimpleTextOutlined(name, "DermaDefaultBold", 0, 0, color_white, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, color_black)
    cam.End3D2D()
end
