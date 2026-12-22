local INV = Psalm.Inv

INV.RegisterContainer("citizen_satchel", {
    name = "Гражданская сумка",
    gridW = 6,
    gridH = 4,
    maxWeight = 18,
})

local function item(id, data)
    INV.RegisterItem(id, data)
end

item("bandage", {
    name = "Бинт",
    description = "Стерильный перевязочный материал для остановки кровотечения.",
    itemType = "consumable",
    gridW = 1, gridH = 1, stackSize = 5, weight = 0.1,
    UseFunction = function(ply, item)
        if Psalm.Medicine and Psalm.Medicine.HasInjury(ply, "bleeding") then
            Psalm.Medicine.Treat(ply, "bleeding", 0.75)
            ply:ChatPrint("Вы наложили повязку.")
            return true
        end
        ply:ChatPrint("У вас нет кровотечения.")
        return false
    end,
})
item("medkit", {
    name = "Медицинская сумка",
    description = "Комплект полевого медика с перевязочными материалами.",
    itemType = "container",
    gridW = 2, gridH = 2, stackSize = 1, weight = 2.5,
    container = "citizen_satchel",
})
item("painkillers", {
    name = "Обезболивающее",
    description = "Дешёвые таблетки из гражданского пайка.",
    itemType = "consumable",
    gridW = 1, gridH = 1, stackSize = 10, weight = 0.05,
    UseFunction = function(ply, item)
        if Psalm.Medicine and Psalm.Medicine.HasInjury(ply, "pain") then
            Psalm.Medicine.Treat(ply, "pain", 0.6)
            ply:ChatPrint("Боль приглушена.")
            return true
        end
        ply:ChatPrint("Боль сейчас не требует лечения.")
        return false
    end,
})
item("ration", {
    name = "Гражданский рацион",
    description = "Небольшой пищевой блок под контролем администрации.",
    itemType = "consumable",
    gridW = 1, gridH = 1, stackSize = 5, weight = 0.4,
    UseFunction = function(ply)
        ply:ChatPrint("Вы съели гражданский рацион.")
        return true
    end,
})
item("water_can", {
    name = "Бутылка воды",
    description = "Вода с очистительной станции сектора.",
    itemType = "consumable",
    gridW = 1, gridH = 2, stackSize = 3, weight = 0.6,
    UseFunction = function(ply)
        ply:ChatPrint("Вы выпили воду.")
        return true
    end,
})
item("id_card", {
    name = "Гражданское удостоверение",
    description = "Пластиковая карта с номером гражданина и печатью администрации.",
    itemType = "permanent",
    gridW = 1, gridH = 1, stackSize = 1, weight = 0.05,
})
item("radio_handheld", {
    name = "Портативная рация",
    description = "Служебная рация с ограниченным каналом.",
    itemType = "permanent",
    gridW = 1, gridH = 2, stackSize = 1, weight = 0.7,
})
item("scrap_metal", {
    name = "Металлолом",
    description = "Полезные детали, собранные в промзоне.",
    itemType = "material",
    gridW = 1, gridH = 1, stackSize = 20, weight = 0.8,
})
