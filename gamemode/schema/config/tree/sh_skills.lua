Psalm.Tree.RegisterPoints({
    id = "skill_point",
    name = "Очки навыков",
    color = Color(220, 170, 60),
})

Psalm.Tree.RegisterTree({
    id = "skills",
    name = "Навыки",
    color = Color(80, 200, 80),
    points = "skill_point",
    startingPoints = 1,
    order = 1,
})

local function medicineEffect(key, value)
    return function(ply)
        if not Psalm.Medicine then return end
        local modifiers = ply.PsMedicineModifiers or {}
        local current = modifiers[key]
        if current == nil then
            modifiers[key] = value
        elseif key == "fractureThreshold" then
            modifiers[key] = math.max(current, value)
        elseif key == "bleedRate" or key == "bleedChance" then
            modifiers[key] = math.min(current, value)
        end
        ply.PsMedicineModifiers = modifiers
    end
end

local function register(branch, data)
    data.branch = branch
    Psalm.Tree.RegisterNode(data)
end

Psalm.Tree.RegisterBranch({tree = "skills", id = "medicine", name = "Медицина", color = Color(205, 75, 75), order = 1})
register("medicine", {id = "medicine_root", name = "Первая помощь", default = true, description = "Базовая подготовка по перевязке и стабилизации пострадавшего.", effects = {"Открывает медицинскую ветку"}})
register("medicine", {id = "medicine_diagnosis", name = "Первичный осмотр", prerequisites = {"medicine_root"}, cost = 1, description = "Распознавание кровотечения, боли и переломов.", OnReceipt = function(ply) ply.PsMedicineDiagnosis = true end, OnRestore = function(ply) ply.PsMedicineDiagnosis = true end, effects = {"Доступ к диагностике"}})
register("medicine", {id = "medicine_bandaging", name = "Техника перевязки", prerequisites = {"medicine_diagnosis"}, cost = 1, description = "Плотная перевязка ран уменьшает потерю крови.", OnReceipt = medicineEffect("bleedRate", 0.05), OnRestore = medicineEffect("bleedRate", 0.05), effects = {"Кровотечение слабее"}})
register("medicine", {id = "medicine_triage", name = "Сортировка пострадавших", prerequisites = {"medicine_diagnosis"}, cost = 1, description = "Выбор приоритетов лечения в условиях массовых травм.", OnReceipt = medicineEffect("bleedChance", 0.2), OnRestore = medicineEffect("bleedChance", 0.2), effects = {"Меньше тяжёлых осложнений"}})
register("medicine", {id = "medicine_trauma", name = "Травматология", prerequisites = {"medicine_bandaging"}, cost = 1, description = "Шины и стабилизация повреждённых конечностей.", OnReceipt = medicineEffect("fractureThreshold", 45), OnRestore = medicineEffect("fractureThreshold", 45), effects = {"Переломы возникают реже"}})
register("medicine", {id = "medicine_surgery", name = "Полевое хирургическое дело", prerequisites = {"medicine_trauma", "medicine_triage"}, cost = 2, description = "Продвинутое лечение тяжёлых ран в оборудованном пункте.", OnReceipt = medicineEffect("bleedRate", 0.025), OnRestore = medicineEffect("bleedRate", 0.025), effects = {"Сильное снижение кровопотери"}})

Psalm.Tree.RegisterBranch({tree = "skills", id = "survival", name = "Выживание", color = Color(100, 160, 90), order = 2})
register("survival", {id = "survival_root", name = "Городская смекалка", default = true, description = "Знание безопасных маршрутов и базовых правил выживания.", effects = {"Открывает ветку выживания"}})
register("survival", {id = "survival_scavenge", name = "Поиск припасов", prerequisites = {"survival_root"}, cost = 1, description = "Поиск полезных вещей среди городского мусора.", effects = {"Подготовка к scavenging системе"}})
register("survival", {id = "survival_craft", name = "Ремонт и сборка", prerequisites = {"survival_scavenge"}, cost = 1, description = "Использование металлолома для простого ремонта.", effects = {"Подготовка к crafting системе"}})

Psalm.Tree.RegisterBranch({tree = "skills", id = "social", name = "Социальные навыки", color = Color(90, 130, 200), order = 3})
register("social", {id = "social_root", name = "Уличные связи", default = true, description = "Умение находить общий язык с жителями сектора.", effects = {"Открывает социальную ветку"}})
register("social", {id = "social_negotiation", name = "Переговоры", prerequisites = {"social_root"}, cost = 1, description = "Спокойный разговор помогает получать информацию и услуги.", effects = {"Подготовка к системе репутации"}})
