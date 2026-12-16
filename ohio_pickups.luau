-- Ohio. | МОНЛИТ: названия пикапов + телепорт + избранное + АвтоФарм
-- (банк / сейфы / избранное / система здоровья) + модуль покупок.
-- Настоящее имя пикапа берётся из атрибута itemName.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LP = Players.LocalPlayer

-- после queue_on_teleport скрипт может стартовать ДО прогрузки карты: ждём workspace.Game
if not workspace:FindFirstChild("Game") then
    local waitDeadline = os.clock() + 45
    while not workspace:FindFirstChild("Game") and os.clock() < waitDeadline do
        task.wait(0.25)
    end
    if not workspace:FindFirstChild("Game") then
        warn("[ohio] нет workspace.Game — это не та игра?")
        return
    end
end

---------------------------------------------------------------------------
-- мгновенные ProximityPrompt + радиус 20 через стены — один раз на инжект
-- HoldDuration = 0, MaxActivationDistance >= 20, RequiresLineOfSight = false:
-- промпт можно нажать с 20 студов, не целясь в него и сквозь стены.
---------------------------------------------------------------------------

do
    local genv0 = getgenv()
    local P = genv0.__OhioInstantPrompts
    if type(P) ~= "table" then
        P = {
            active = true,
            originals = setmetatable({}, { __mode = "k" }),
            origRange = setmetatable({}, { __mode = "k" }),
            origLos = setmetatable({}, { __mode = "k" }),
            conns = {},
        }
        genv0.__OhioInstantPrompts = P

        local function updatePrompt(prompt)
            if P.active then
                if P.originals[prompt] == nil then
                    P.originals[prompt] = prompt.HoldDuration
                end
                prompt.HoldDuration = 0
                if P.origRange[prompt] == nil then
                    P.origRange[prompt] = prompt.MaxActivationDistance
                end
                if prompt.MaxActivationDistance < 20 then
                    prompt.MaxActivationDistance = 20
                end
                if P.origLos[prompt] == nil then
                    P.origLos[prompt] = prompt.RequiresLineOfSight
                end
                prompt.RequiresLineOfSight = false
            elseif P.originals[prompt] ~= nil then
                prompt.HoldDuration = P.originals[prompt]
                P.originals[prompt] = nil
                if P.origRange[prompt] ~= nil then
                    prompt.MaxActivationDistance = P.origRange[prompt]
                    P.origRange[prompt] = nil
                end
                if P.origLos[prompt] ~= nil then
                    prompt.RequiresLineOfSight = P.origLos[prompt]
                    P.origLos[prompt] = nil
                end
            end
        end

        P.update = updatePrompt
        P.applyAll = function()
            for _, v in ipairs(workspace:GetDescendants()) do
                if v:IsA("ProximityPrompt") then
                    pcall(updatePrompt, v)
                end
            end
            print("[ohio] Instant Prompts + 20 studs через стены: ON")
        end

        table.insert(P.conns, workspace.DescendantAdded:Connect(function(v)
            if v:IsA("ProximityPrompt") and P.active then
                task.defer(pcall, updatePrompt, v)
            end
        end))

        -- первичный скан в фоне, чтобы не задерживать загрузку меню
        task.spawn(P.applyAll)
    else
        -- повторный инжект в том же клиенте: применяем новые настройки ко всем промптам
        P.active = true
        if P.update then
            task.spawn(P.applyAll)
        end
    end
end

---------------------------------------------------------------------------
-- избранное
---------------------------------------------------------------------------

local FAVORITES = {
    "Money Printer",
    "Rollie",
    "Diamond",
    "Void Gem",
    "Dark Matter Gem",
    "Mustang Key",
    "Cruiser Key",
    "Helicopter Key",
    "Large Present",
    "Diamond Glock",
    "Military Armory Keycard",
    "Treasure Map",
    "Airdrop Marker",
    "Golden Rose",
    "Black Rose",
    "Heart Balloon",
    "Clover Balloon",
    "Ghost Balloon",
    "Blue Candy Cane",
    "Spectral Scythe",
    "Golden Cup",
    "Golden Crown",
}

local function norm(s)
    return string.lower(tostring(s))
end

-- ссылка на этот файл в GitHub (для копируемых лоадстрингов)
local OHIO_LOADSTRING_URL = "https://raw.githubusercontent.com/BapeHik721/scripts/refs/heads/main/ohio_pickups.luau"

---------------------------------------------------------------------------
-- Локализация (русский / английский)
---------------------------------------------------------------------------

local LOC = { lang = "ru" }

-- словарь: русская строка (ключ) -> английский перевод
local EN = {
    -- окно / вкладки / секции
    ["Ohio · Пикапы"] = "Ohio · Pickups",
    ["реальные названия"] = "real names",
    ["Фарм"] = "Farm",
    ["Пикапы"] = "Pickups",
    ["Избранное"] = "Favorites",
    ["АвтоФарм"] = "AutoFarm",
    ["АвтоФарм ServerHop"] = "AutoFarm ServerHop",
    ["Все предметы"] = "All Items",
    ["Телепорт"] = "Teleport",
    ["Телепорты"] = "Teleports",
    ["ПВП"] = "PVP",
    ["ПвП"] = "PvP",
    ["Игрок"] = "Player",
    ["ESP"] = "ESP",
    ["Настройки"] = "Settings",
    ["Сервертаргет"] = "Server Target",
    ["ПлеерСпайп"] = "Player Spy",

    -- Пикапы
    ["Пикапы на земле"] = "Pickups on ground",
    ["Список обновляется сам. Слева у каждой строки — Teleport."] = "The list updates automatically. Each row has Teleport on the left.",
    ["Поиск"] = "Search",
    ["Фильтр по названию"] = "Filter by name",
    ["например: gold"] = "e.g. gold",
    ["Teleport к ближайшему"] = "Teleport to nearest",
    ["Прыжок к самому близкому пикапу"] = "Jump to the closest pickup",
    ["Пикапов не найдено"] = "No pickups found",
    ["Сейчас ничего из списка на земле нет"] = "Nothing from the list is on the ground right now",

    -- Избранное
    ["Авто-сбор избранного"] = "Auto-collect favorites",
    ["Каждые N секунд искать и забирать (E)"] = "Search and grab every N seconds (E)",
    ["Авто-сбор"] = "Auto-collect",
    ["выключен"] = "disabled",
    ["включён"] = "enabled",
    ["Телепорт к предмету"] = "Teleport to item",
    ["Выкл. — собирать только то, что рядом"] = "Off — collect only what is nearby",
    ["Собрать сейчас"] = "Collect now",
    ["Один проход по избранному на земле"] = "One pass over favorites on the ground",
    ["На земле ничего нет"] = "Nothing on the ground",
    ["Забрал"] = "Grabbed",

    -- АвтоФарм
    ["Приоритеты: здоровье → банк → сейфы → деньги → избранное. Переключение циклов автоматическое, телепорты централизованы."] = "Priorities: health → bank → safes → money → favorites. Cycles switch automatically, teleports are centralized.",
    ["Главный выключатель (все циклы)"] = "Master switch (all cycles)",
    ["Банк"] = "Bank",
    ["Деньги, хранилище (TNT), лут"] = "Money, vault (TNT), loot",
    ["Сейфы и сундуки"] = "Safes and chests",
    ["Отмычки покупаются сами"] = "Lockpicks are bought automatically",
    ["Деньги с пола"] = "Money from the floor",
    ["Пачки дороже суммы ниже"] = "Bundles above the amount below",
    ["Мин. сумма пачки"] = "Min. bundle amount",
    ["Собирать пачки дороже этой суммы ($)"] = "Collect bundles above this amount ($)",
    ["Юзать Component Box"] = "Use Component Box",
    ["Сразу открывать подобранные ящики"] = "Open picked-up boxes immediately",
    ["HP для лечения"] = "HP for healing",
    ["Уходим лечиться при HP ниже порога"] = "Go heal when HP is below threshold",
    ["Сбросить исключения"] = "Reset exceptions",
    ["Имена из «can't pick up any more» и недостижимые экземпляры"] = "Names from \"can't pick up any more\" and unreachable instances",

    -- Телепорты
    ["Один клик — и ты у банка, ювелирки или дома (через центральный телепорт)."] = "One click and you are at the bank, jewelry store or home (via the central teleport).",
    ["К хранилищу / кассе банка"] = "To the vault / bank cashier",
    ["Банк не найден"] = "Bank not found",
    ["Ювелирный магазин"] = "Jewelry store",
    ["К двери ювелирки"] = "To the jewelry store door",
    ["Ювелирный магазин (точка внутри)"] = "Jewelry store (inside point)",
    ["Ювелирка не найдена"] = "Jewelry store not found",
    ["Свой дом"] = "My home",
    ["К своему участку (Zone с owner = ты)"] = "To your plot (Zone with owner = you)",
    ["Свой участок не найден"] = "Your plot not found",

    -- ServerHop
    ["Одноцикловый проход: банк → сейфы → избранное на N секунд (таймер на паузе при банке/низком HP) → хоп на сервер, которого не было ≥10 минут. Кнопка ниже копирует лоадстринг с GitHub + конфиг; на новом сервере интерфейс не включается."] = "Single-cycle pass: bank → safes → favorites for N seconds (timer pauses while banking/low HP) → hop to a server not visited for ≥10 minutes. The button below copies the GitHub loadstring + config; the UI is not loaded on the new server.",
    ["Брать: банк"] = "Take: bank",
    ["Вскрытие и деньги банка"] = "Vault cracking and bank money",
    ["Брать: сейфы"] = "Take: safes",
    ["Все сейфы на входе в фазу"] = "All safes present at phase start",
    ["Брать: деньги с пола"] = "Take: floor money",
    ["Пачки дороже «Мин. сумма пачки»"] = "Bundles above \"Min. bundle amount\"",
    ["Брать: избранное"] = "Take: favorites",
    ["Предметы из галочек каталога"] = "Items checked in the catalog",
    ["Время избранного (сек)"] = "Favorites time (sec)",
    ["Активных секунд поиска перед хопом"] = "Active search seconds before hopping",
    ["Мин. отсутствие на сервере"] = "Min. absence on a server",
    ["Хоп только туда, где не был столько минут"] = "Hop only to servers not visited for this many minutes",
    ["Пауза поиска сервера (сек)"] = "Server search pause (sec)",
    ["Если подходящего сервера нет — ждать и повторять"] = "If no suitable server — wait and retry",
    ["Скопировать настройки"] = "Copy settings",
    ["Loadstring с GitHub + конфиг ниже — вставить на новом сервере"] = "GitHub loadstring + config below — paste on the new server",
    ["Буфер недоступен — конфиг в ohio_hop_loader.luau (workspace)"] = "Clipboard unavailable — config saved to ohio_hop_loader.luau (workspace)",
    ["Настройки скопированы в буфер"] = "Settings copied to clipboard",

    -- пустые вкладки
    ["Пусто — заполним позже."] = "Empty — to be filled later.",

    -- каталог
    ["Загрузка каталога…"] = "Loading catalog…",
    ["Полный каталог игры. Галочка = предмет в избранном (подсветка, вкладка «Избранное», подбор автофармом)."] = "Full game catalog. Checkbox = item is favorite (highlight, Favorites tab, AutoFarm pickup).",
    ["например: glock"] = "e.g. glock",

    -- Настройки
    ["Названия в мире"] = "World labels",
    ["Подписи над пикапами"] = "Labels above pickups",
    ["Денежные пачки"] = "Cash bundles",
    ["Показывать CashBundle в списке"] = "Show CashBundle in the list",
    ["Сортировать по дистанции"] = "Sort by distance",
    ["Ближайшие сверху"] = "Closest on top",
    ["Дистанция подписей"] = "Label distance",
    ["0 — показывать всегда"] = "0 — always show",
    ["Интервал авто-сбора"] = "Auto-collect interval",
    ["Секунд между проверками избранного"] = "Seconds between favorites checks",
    ["Вебхук о подборе избранного"] = "Favorite pickup webhook",
    ["Discord-сообщение при успешном подборе"] = "Discord message on successful pickup",
    ["Адрес бота (https://хост/notify) или Discord webhook"] = "Bot address (https://host/notify) or Discord webhook",
    ["Общий секрет с ботом (пусто — без проверки)"] = "Shared bot secret (empty — no check)",
    ["Язык"] = "Language",
    ["Язык интерфейса"] = "Interface language",
    ["Сбросить конфиг"] = "Reset config",
    ["Все настройки и избранное — к значениям по умолчанию"] = "All settings and favorites — to defaults",
    ["Конфиг сброшен к дефолту. Перезапусти скрипт для полного применения."] = "Config reset to defaults. Restart the script for full effect.",
    ["Сохранить конфиг"] = "Save config",
    ["В ohio_config.json (workspace)"] = "To ohio_config.json (workspace)",
    ["Конфиг сохранён"] = "Config saved",
    ["Загрузить конфиг"] = "Load config",
    ["Из ohio_config.json (workspace)"] = "From ohio_config.json (workspace)",
    ["Конфиг загружен. Перезапусти скрипт для полного применения каталога."] = "Config loaded. Restart the script for the catalog to fully apply.",

    -- ПлеерСпайп
    ["Хоп по серверам и проверка игроков из списка. Если никого из указанных нет — следующий сервер. Если найден хотя бы один (при 2+ указанных — даже если остальных нет) — поиск останавливается, статус пишется в консоль и отправляется в вебхук (если включено)."] = "Hops between servers and checks players from the list. If none of the specified players are present — goes to the next server. If at least one is found (with 2+ specified — even if the others are absent) — searching stops, status is printed to the console and a webhook is sent (if enabled).",
    ["Имена игроков"] = "Player names",
    ["Ники через ; (например: a; b)"] = "Names separated by ; (e.g.: a; b)",
    ["ник1; ник2"] = "name1; name2",
    ["Интервал между серверхопами (сек)"] = "Interval between server hops (sec)",
    ["Пауза на сервере перед проверкой игроков и хопом"] = "Time on a server before checking players and hopping",
    ["Уведомлять на вебхук"] = "Notify via webhook",
    ["Отправлять сообщение в Discord при обнаружении игрока"] = "Send a Discord message when a player is detected",
    ["Скопировать лоадстринг"] = "Copy loadstring",
    ["Конфиг + loadstring с GitHub — вставить в executor"] = "Config + GitHub loadstring — paste into the executor",
    ["Впиши хотя бы одного игрока"] = "Enter at least one player name",
    ["Лоадстринг скопирован в буфер"] = "Loadstring copied to clipboard",
    ["Буфер недоступен — конфиг в ohio_spy_loader.luau (workspace)"] = "Clipboard unavailable — config saved to ohio_spy_loader.luau (workspace)",

    -- приветствие
    ["Ohio · Пикапы + АвтоФарм"] = "Ohio · Pickups + AutoFarm",
    ["Монолит загружен. АвтоФарм — вкладка «АвтоФарм»."] = "Monolith loaded. AutoFarm is in the \"AutoFarm\" tab.",
}

local function tr(s)
    if type(s) ~= "string" then return s end
    if LOC.lang == "en" then
        return EN[s] or s
    end
    return s
end

-- выбор строки по текущему языку (для динамических строк с format)
local function L(ru, en)
    if LOC.lang == "en" then return en end
    return ru
end

local function normalizeLang(v)
    v = string.lower(tostring(v or ""))
    if v == "en" or v == "english" or v == "английский" then return "en" end
    return "ru"
end

-- заранее читаем язык из конфига, чтобы окно/вкладки создались сразу на нужном языке
do
    local ok, txt = pcall(readfile, "ohio_config.json")
    if ok and type(txt) == "string" and txt ~= "" then
        local ok2, data = pcall(function()
            return game:GetService("HttpService"):JSONDecode(txt)
        end)
        if ok2 and type(data) == "table" and type(data.cfg) == "table" then
            LOC.lang = normalizeLang(data.cfg.lang)
        end
    end
end

-- реестр элементов UI для перевода на лету
local L10N = {
    elements = {},     -- { el = rayfield-элемент, title = ru, desc = ru }
    paragraphs = {},   -- { handle, title = ru, content = ru }
    tabs = {},         -- { ray = rayTab, ru = ru, last = текущий текст }
    sections = {},     -- { sec = tabSection, ru = ru }
    hooks = {},        -- функции, обновляющие динамические подписи
}

local function addLangHook(fn)
    table.insert(L10N.hooks, fn)
end

local function applyLanguage()
    for _, rec in ipairs(L10N.elements) do
        if rec.el then
            pcall(function() rec.el:SetName(tr(rec.title)) end)
            if rec.desc and rec.desc ~= "" then
                pcall(function() rec.el:SetDescription(tr(rec.desc)) end)
            end
        end
    end
    for _, rec in ipairs(L10N.paragraphs) do
        if rec.handle then
            local t = tr(rec.title)
            local c = tr(rec.content)
            pcall(function() rec.handle:SetTitle(t) end)
            pcall(function() rec.handle:SetContent(c) end)
        end
    end
    for _, rec in ipairs(L10N.tabs) do
        local ray = rec.ray
        if ray then
            local newName = tr(rec.ru)
            pcall(function()
                if ray.topbarItem then
                    for _, d in ipairs(ray.topbarItem:GetDescendants()) do
                        if d:IsA("TextLabel") and (d.Text == rec.last or not rec.last) then
                            d.Text = newName
                        end
                    end
                end
                if ray.tabPage then ray.tabPage.Name = newName end
            end)
            ray.name = newName
            rec.last = newName
        end
    end
    for _, rec in ipairs(L10N.sections) do
        local sec = rec.sec
        if sec then
            local newName = tr(rec.ru)
            pcall(function()
                if sec.title then sec.title.Text = newName end
                sec.name = newName
                if sec.main then sec.main.Name = newName end
            end)
        end
    end
    if L10N.window and L10N.window.ray then
        local w = L10N.window
        pcall(function()
            if w.ray.title then w.ray.title.Text = tr(w.title) end
            if w.ray.subtitle then w.ray.subtitle.Text = tr(w.subtitle) end
        end)
    end
    for _, fn in ipairs(L10N.hooks) do
        pcall(fn)
    end
end

local function fmtStuds(dist)
    if LOC.lang == "en" then
        return string.format("%d studs", dist)
    end
    return string.format("%d студов", dist)
end

-- конфиг серверхопа (ставится сниппетом «Скопировать настройки» ДО вызова загрузчика)
local SERVERHOP_CFG = getgenv().__OhioFarmConfig
if type(SERVERHOP_CFG) ~= "table" then
    SERVERHOP_CFG = nil
end
local HEADLESS = SERVERHOP_CFG ~= nil and SERVERHOP_CFG.headless == true
local SRV_ACTIVE = SERVERHOP_CFG ~= nil and SERVERHOP_CFG.mode == "serverhop"
local srvItemSet
if SRV_ACTIVE and type(SERVERHOP_CFG.items) == "table" then
    srvItemSet = {}
    for _, n in ipairs(SERVERHOP_CFG.items) do
        srvItemSet[norm(tostring(n))] = tostring(n)
    end
end

local favSet = {}
for _, name in ipairs(FAVORITES) do
    favSet[norm(name)] = name
end

local function isFavorite(name)
    if SRV_ACTIVE and srvItemSet then
        return srvItemSet[norm(name)] ~= nil
    end
    return favSet[norm(name)] ~= nil
end

-- Component Box при открытии даёт случайный компонент; наземный промпт у него — «Weapon Parts».
-- Поэтому ящик считаем избранным, если включён сам Component Box, любой его компонент
-- или текст промпта подбора.
local COMPONENT_BOX_CONTENTS = { "Electronics", "Weapon Parts", "Materials", "Scrap", "Explosives" }

local function isFavoriteEntry(model, name)
    if isFavorite(name) then
        return true
    end
    if norm(name) == "component box" then
        for _, content in ipairs(COMPONENT_BOX_CONTENTS) do
            if isFavorite(content) then
                return true
            end
        end
    end
    if model then
        local pr = model:FindFirstChildWhichIsA("ProximityPrompt", true)
        if pr and pr.ObjectText ~= "" and isFavorite(pr.ObjectText) then
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- чистим прошлый запуск
---------------------------------------------------------------------------

local genv = getgenv()
if genv.__OhioPickups then
    pcall(function() genv.__OhioPickups:Destroy() end)
    genv.__OhioPickups = nil
end
-- гасим прошлый экземпляр Fluent (иначе его планировщик продолжит работать)
if type(genv.Fluent) == "table" and genv.Fluent.Destroy then
    pcall(function() genv.Fluent:Destroy() end)
end
-- эпоха экземпляра: старый планировщик умирает, как только эпоха сменилась
genv.__OhioFarmEpoch = (genv.__OhioFarmEpoch or 0) + 1
local MY_EPOCH = genv.__OhioFarmEpoch
local hopBootConfig = genv.__OhioServerHopConfig
local spyBootConfig = genv.__OhioPlayerSpyConfig
if type(spyBootConfig) ~= "table" then spyBootConfig = nil end
local SPY_ACTIVE = spyBootConfig ~= nil and spyBootConfig.enabled ~= false
local SPY_HEADLESS = SPY_ACTIVE and spyBootConfig.headless ~= false

-- UI-слой: Rayfield Gen2 (обычный режим) / стаб (ServerHop headless — UI не грузится вообще)
local UI_HEADLESS_BOOT = false
do
    local bootCfg = genv.__OhioServerHopConfig
    if type(bootCfg) == "table" and bootCfg.enabled ~= false and bootCfg.headless ~= false then
        UI_HEADLESS_BOOT = true
    end
    local srvCfg
    pcall(function() srvCfg = SERVERHOP_CFG end)
    if type(srvCfg) == "table" and srvCfg.headless == true then
        UI_HEADLESS_BOOT = true
    end
    if SPY_HEADLESS then
        UI_HEADLESS_BOOT = true
    end
end

local function makeListContainer()
    local sf = Instance.new("ScrollingFrame")
    sf.BackgroundTransparency = 1
    sf.BorderSizePixel = 0
    sf.ScrollBarThickness = 6
    sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sf.CanvasSize = UDim2.new(0, 0, 0, 0)
    sf.ScrollingDirection = Enum.ScrollingDirection.Y
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.Parent = sf
    return sf
end

local function makeStubFluent()
    local F = { Unloaded = false, Options = {} }

    local function stubElement(id, default, cb)
        local el = { Value = default }
        function el:SetValue(v)
            self.Value = v
            if cb then pcall(cb, v) end
        end
        function el:SetDesc() end
        function el:OnChanged(fn) self._changed = fn end
        if id then F.Options[id] = el end
        return el
    end

    local function makeStubTab()
        local tab = {}
        tab.Container = makeListContainer()
        function tab:AddParagraph()
            return { SetContent = function() end, SetTitle = function() end }
        end
        function tab:AddToggle(id, props) return stubElement(id, props.Default, props.Callback) end
        function tab:AddSlider(id, props) return stubElement(id, tonumber(props.Default) or 0, props.Callback) end
        function tab:AddInput(id, props) return stubElement(id, props.Default or "", props.Callback) end
        function tab:AddButton() return {} end
        function tab:AddKeybind(id, props) return stubElement(id, props.Default, props.ChangedCallback) end
        function tab:AddDropdown(id, props) return stubElement(id, props.Default, props.Callback) end
        return tab
    end

    function F:Notify() end
    function F:Destroy() self.Unloaded = true end
    function F:CreateWindow()
        local W = { Minimized = false, TabHolder = Instance.new("Frame"), _tabs = {} }
        function W:AddTab(props)
            local t = makeStubTab()
            table.insert(self._tabs, t)
            return t
        end
        function W:CreateSection() end
        function W:SelectTab() end
        function W:Minimize() self.Minimized = not self.Minimized end
        function W:Destroy() end
        return W
    end
    return F
end

local function makeRayfieldTab(FluentRef, rayTab, title)
    local tab = { _ray = rayTab }
    tab.Container = makeListContainer()

    local LIST_TITLES = { ["Пикапы"] = true, ["Избранное"] = true, ["АвтоФарм"] = true, ["Все предметы"] = true }
    if LIST_TITLES[title] and rayTab and rayTab.CreateCustom then
        task.defer(function()
            pcall(function()
                rayTab:CreateCustom({
                    name = title, value = 0, flag = "Custom_" .. title, height = 380,
                    render = function(frame)
                        tab.Container.Size = UDim2.fromScale(1, 1)
                        tab.Container.Parent = frame
                    end,
                })
            end)
        end)
    end

    local function registerElement(el, props)
        if props and props.Title and el then
            table.insert(L10N.elements, { el = el, title = props.Title, desc = props.Description })
        end
    end

    function tab:AddParagraph(props)
        local titleLbl, contentLbl
        local handle = {}
        function handle:SetContent(t) if contentLbl then contentLbl.Text = tostring(t) end end
        function handle:SetTitle(t) if titleLbl then titleLbl.Text = tostring(t) end end
        pcall(function()
            rayTab:CreateCustom({
                name = tr(props.Title or "Paragraph"), value = 0, flag = "Para_" .. tostring(props.Title), height = 58,
                render = function(frame)
                    local tl = Instance.new("TextLabel")
                    tl.Size = UDim2.new(1, -16, 0, 18)
                    tl.Position = UDim2.new(0, 8, 0, 4)
                    tl.BackgroundTransparency = 1
                    tl.TextXAlignment = Enum.TextXAlignment.Left
                    tl.Font = Enum.Font.GothamBold
                    tl.TextSize = 14
                    tl.TextColor3 = Color3.fromRGB(235, 235, 240)
                    tl.Text = tr(props.Title or "")
                    tl.Parent = frame
                    titleLbl = tl
                    local cl = Instance.new("TextLabel")
                    cl.Size = UDim2.new(1, -16, 1, -24)
                    cl.Position = UDim2.new(0, 8, 0, 22)
                    cl.BackgroundTransparency = 1
                    cl.TextXAlignment = Enum.TextXAlignment.Left
                    cl.TextYAlignment = Enum.TextYAlignment.Top
                    cl.TextWrapped = true
                    cl.Font = Enum.Font.Gotham
                    cl.TextSize = 12
                    cl.TextColor3 = Color3.fromRGB(180, 180, 190)
                    cl.Text = tr(props.Content or "")
                    cl.Parent = frame
                    contentLbl = cl
                end,
            })
        end)
        if props and props.Title then
            table.insert(L10N.paragraphs, { handle = handle, title = props.Title, content = props.Content or "" })
        end
        return handle
    end

    function tab:AddToggle(id, props)
        local entry = { Value = props.Default == true }
        local el
        el = rayTab:CreateToggle({
            name = tr(props.Title), description = tr(props.Description), value = props.Default == true, flag = id,
            callback = function(v)
                entry.Value = v == true
                if props.Callback then props.Callback(entry.Value) end
            end,
        })
        registerElement(el, props)
        function entry:SetValue(v)
            self.Value = v == true
            if el then pcall(function() el:Set(self.Value) end) end
        end
        function entry:SetDesc(t)
            pcall(function() if el and el.SetDescription then el:SetDescription(t) end end)
        end
        function entry:OnChanged(fn)
            if el and el.OnChanged then el:OnChanged(fn) end
        end
        FluentRef.Options[id] = entry
        return entry
    end

    function tab:AddSlider(id, props)
        local rounding = props.Rounding or 0
        local entry = { Value = tonumber(props.Default) or tonumber(props.Min) or 0 }
        local el = rayTab:CreateSlider({
            name = tr(props.Title), description = tr(props.Description),
            range = { props.Min or 0, props.Max or 100 },
            increment = 10 ^ (-rounding),
            value = entry.Value, flag = id,
            callback = function(v)
                entry.Value = tonumber(v) or entry.Value
                if props.Callback then props.Callback(entry.Value) end
            end,
        })
        registerElement(el, props)
        function entry:SetValue(v)
            local num = tonumber(v)
            if num then
                self.Value = num
                if el then pcall(function() el:Set(num) end) end
            end
        end
        function entry:OnChanged(fn)
            if el and el.OnChanged then el:OnChanged(fn) end
        end
        FluentRef.Options[id] = entry
        return entry
    end

    function tab:AddInput(id, props)
        local entry = { Value = tostring(props.Default or "") }
        local el = rayTab:CreateInput({
            name = tr(props.Title), description = tr(props.Description), placeholder = tr(props.Placeholder),
            value = entry.Value, flag = id,
            callback = function(t)
                entry.Value = tostring(t)
                if props.Callback then props.Callback(entry.Value) end
            end,
        })
        registerElement(el, props)
        -- живое сохранение текста: не ждём потери фокуса/Enter
        if el and el.input then
            pcall(function()
                el.input:GetPropertyChangedSignal("Text"):Connect(function()
                    local txt = tostring(el.input.Text or "")
                    if entry.Value ~= txt then
                        entry.Value = txt
                        if props.Callback then props.Callback(txt) end
                    end
                end)
            end)
        end
        function entry:SetValue(v)
            self.Value = tostring(v or "")
            if el then pcall(function() el:Set(self.Value) end) end
        end
        FluentRef.Options[id] = entry
        return entry
    end

    function tab:AddButton(props)
        local el
        pcall(function()
            el = rayTab:CreateButton({ name = tr(props.Title), description = tr(props.Description), callback = props.Callback })
        end)
        registerElement(el, props)
        return el or {}
    end

    function tab:AddKeybind(id, props)
        local entry = { Value = props.Default }
        local el
        el = rayTab:CreateKeybind({
            name = tr(props.Title), description = tr(props.Description), value = props.Default, hold = false, flag = id,
            callback = function(key)
                if props.Callback then props.Callback(true) end
            end,
            onChanged = function(newKey)
                entry.Value = newKey
                if props.ChangedCallback then props.ChangedCallback(newKey) end
            end,
        })
        registerElement(el, props)
        function entry:SetValue(v)
            self.Value = v
            if el then pcall(function() el:Set(v) end) end
        end
        FluentRef.Options[id] = entry
        return entry
    end

    function tab:AddDropdown(id, props)
        local options = props.Options or {}
        local default = props.Default
        if default == nil then default = options[1] end
        local entry = { Value = default }
        local el
        local okCall = pcall(function()
            el = rayTab:CreateDropdown({
                name = tr(props.Title), description = tr(props.Description),
                options = options, value = default, flag = id,
                callback = function(v)
                    local val = v
                    if type(val) == "table" then val = val[1] or val[#val] end
                    entry.Value = val
                    if props.Callback then props.Callback(val) end
                end,
            })
        end)
        if okCall and el then registerElement(el, props) end
        function entry:SetValue(v)
            self.Value = v
            if el then
                pcall(function() el:Set(v, true) end)
            end
        end
        function entry:OnChanged(fn)
            if el and el.OnChanged then el:OnChanged(fn) end
        end
        FluentRef.Options[id] = entry
        return entry
    end

    return tab
end

local function makeRayfieldFluent()
    local RayfieldLib = loadstring(game:HttpGet("https://sirius.menu/gen2"))()
    local F = { Unloaded = false, Options = {} }
    local rayWin
    function F:Notify(props)
        pcall(function()
            if rayWin then
                rayWin:Notify({ title = tr(props.Title or ""), content = tr(props.Content or "") })
            end
        end)
    end
    function F:Destroy()
        self.Unloaded = true
    end
    function F:CreateWindow(props)
        local winTitle = props.Title or "Ohio"
        local winSubTitle = props.SubTitle or ""
        rayWin = RayfieldLib:CreateWindow({
            name = tr(winTitle),
            subtitle = tr(winSubTitle),
            sidebarLayout = true,
        })
        L10N.window = { ray = rayWin, title = winTitle, subtitle = winSubTitle }
        local W = { Minimized = false, TabHolder = Instance.new("Frame"), _tabs = {}, Options = F.Options, _rayWin = rayWin }
        function W:CreateSection(p)
            local ru = p.name or p.Title or ""
            pcall(function()
                local sec = rayWin:CreateSection({ name = tr(ru) })
                if sec then table.insert(L10N.sections, { sec = sec, ru = ru }) end
            end)
        end
        function W:AddTab(p)
            local rayTab
            local ok = pcall(function()
                rayTab = rayWin:CreateTab({ name = tr(p.Title), icon = p.Icon })
            end)
            if not ok or not rayTab then
                pcall(function() rayTab = rayWin:CreateTab({ name = tr(p.Title) }) end)
            end
            if rayTab then
                table.insert(L10N.tabs, { ray = rayTab, ru = p.Title, last = tr(p.Title) })
            end
            if not rayTab then
                local t = { Container = makeListContainer() }
                function t:AddParagraph() return {} end
                function t:AddToggle() return {} end
                function t:AddSlider() return {} end
                function t:AddInput() return {} end
                function t:AddButton() return {} end
                function t:AddKeybind() return {} end
                function t:AddDropdown() return {} end
                table.insert(self._tabs, t)
                return t
            end
            local t = makeRayfieldTab(F, rayTab, p.Title)
            table.insert(self._tabs, t)
            return t
        end
        function W:SelectTab(n)
            local t = self._tabs[n]
            if t and t._ray then
                pcall(function() t._ray:Select() end)
            end
        end
        function W:Minimize()
            self.Minimized = not self.Minimized
            pcall(function()
                if self.Minimized then
                    rayWin:Hide()
                else
                    rayWin:Show()
                end
            end)
        end
        function W:Destroy()
            F.Unloaded = true
            pcall(function() rayWin:Unload() end)
        end
        return W
    end
    return F
end

local Fluent
if UI_HEADLESS_BOOT then
    Fluent = makeStubFluent()
    print("[ohio] ServerHop headless: UI не загружается")
else
    Fluent = makeRayfieldFluent()
end

local Window = Fluent:CreateWindow({
    Title = "Ohio · Пикапы",
    SubTitle = "реальные названия",
    TabWidth = 150,
    Size = UDim2.fromOffset(640, 500),
    Acrylic = true,
    Theme = "Darker",
    MinimizeKey = Enum.KeyCode.F9, -- внутренняя клавиша Fluent на F9 (None нельзя: KeyCode.None==0 совпадает с кликом мыши); основная — наш RightShift-кейбинд
})

local Tabs = {}
Window:CreateSection({ name = "Фарм" })
Tabs.Pickups = Window:AddTab({ Title = "Пикапы", Icon = "package" })
Tabs.Favorites = Window:AddTab({ Title = "Избранное", Icon = "star" })
Tabs.AutoFarm = Window:AddTab({ Title = "АвтоФарм", Icon = "zap" })
Tabs.ServerHop = Window:AddTab({ Title = "АвтоФарм ServerHop", Icon = "refresh-cw" })
Tabs.AllItems = Window:AddTab({ Title = "Все предметы", Icon = "grid" })
Window:CreateSection({ name = "Телепорт" })
Tabs.Teleports = Window:AddTab({ Title = "Телепорты", Icon = "map-pin" })
Window:CreateSection({ name = "ПВП" })
Tabs.PvP = Window:AddTab({ Title = "ПвП", Icon = "swords" })
Window:CreateSection({ name = "Игрок" })
Tabs.Player = Window:AddTab({ Title = "Игрок", Icon = "user" })
Window:CreateSection({ name = "ESP" })
Tabs.ESP = Window:AddTab({ Title = "ESP", Icon = "eye" })
Window:CreateSection({ name = "Сервертаргет" })
Tabs.PlayerSpy = Window:AddTab({ Title = "ПлеерСпайп", Icon = "crosshair" })
Window:CreateSection({ name = "Настройки" })
Tabs.Settings = Window:AddTab({ Title = "Настройки", Icon = "settings" })

local Options = Fluent.Options

---------------------------------------------------------------------------
-- состояние
---------------------------------------------------------------------------

local cfg = {
    world = true,       -- подписи в мире
    cash = true,        -- денежные пачки в списке
    sort = true,        -- сортировка по дистанции
    maxDist = 250,      -- макс. дистанция подписей в мире (0 = без лимита)
    filter = "",        -- поиск по названию

    autoFav = false,    -- авто-сбор избранного (цикл 4)
    autoTeleport = true,-- телепорт к предмету при авто-сборе
    interval = 1,       -- как часто искать избранное, сек

    farm = false,       -- ГЛАВНЫЙ выключатель автофарма
    farmBank = true,    -- цикл 1: банк
    farmSafe = true,    -- цикл 2: сейфы и сундуки
    farmCash = true,    -- цикл 3: деньги с пола дороже minCash
    minCash = 500,      -- минимальная сумма пачки денег для сбора
    autoUseBoxes = false, -- автоматически юзать подобранные Component Box
    webhook = true,     -- слать Discord-уведомление о подборе избранного
    webhookUrl = "https://YOUR-BOT-HOST/notify", -- адрес бота на хосте (или обычный Discord webhook URL)
    notifySecret = "",  -- общий секрет с ботом (если задан на хосте)
    hopFavSec = 13,     -- секунд поиска избранного в hop-цикле
    hopMinAway = 10,    -- минимум минут отсутствия на сервере для хопа
    hopRetry = 20,      -- пауза поиска сервера (сек)
    hpThreshold = 50,   -- % HP, при котором уходим лечиться
    lang = "ru",        -- язык интерфейса: "ru" / "en"
    spyPlayers = "",    -- ПлеерСпайп: ники через ;
    spyInterval = 10,   -- ПлеерСпайп: интервал между серверхопами (сек)
    spyWebhook = true,  -- ПлеерСпайп: уведомлять на вебхук
}

local allRows = {}      -- [model] = { frame, nameLabel, distLabel }
local favRows = {}      -- [model] = ...
local labels = {}       -- [model] = BillboardGui
local skipUntil = setmetatable({}, { __mode = "k" })

local allParent = Tabs.Pickups.Container
local favParent = Tabs.Favorites.Container
local farmParent = Tabs.AutoFarm.Container

---------------------------------------------------------------------------
-- состояние автофарма (переживает перезагрузку скрипта)
---------------------------------------------------------------------------

local FS = getgenv().__OhioFarmState
if type(FS) ~= "table" then
    FS = {}
    getgenv().__OhioFarmState = FS
end

FS.exceptions = FS.exceptions or {}                                -- [normName]=true — «нельзя подобрать»
FS.doneSafes = FS.doneSafes or setmetatable({}, { __mode = "k" })  -- открытые сейфы
FS.safeCd = FS.safeCd or setmetatable({}, { __mode = "k" })        -- кулдаун сейфов
FS.skipCase = FS.skipCase or setmetatable({}, { __mode = "k" })    -- кулдаун витринных предметов
FS.skipFavForever = FS.skipFavForever or setmetatable({}, { __mode = "k" }) -- этот экземпляр больше не подбирать
FS.skipCash = FS.skipCash or setmetatable({}, { __mode = "k" })    -- кулдаун пачек денег
FS.cooldown = FS.cooldown or {}                                    -- [cycleName] = until
FS.bank = FS.bank or { phase = "cash", presses = 0, lastCash = nil }
FS.stats = FS.stats or { grabbed = 0, safes = 0, vaults = 0, buys = 0, cash = 0 }

-- включённые предметы каталога (persist): синхронизируем с favSet
if FS.userFavs then
    table.clear(favSet)
    for k, v in pairs(FS.userFavs) do
        favSet[k] = v
    end
else
    FS.userFavs = {}
    for k, v in pairs(favSet) do
        FS.userFavs[k] = v
    end
end

---------------------------------------------------------------------------
-- Сохранение конфига в workspace (ohio_config.json): настройки + каталог + исключения
---------------------------------------------------------------------------

local OHIO_CONFIG_FILE = "ohio_config.json"
local lastSavedConfig = ""
local lastPushedConfig = nil
local lastPushedUrl = nil

-- отправка конфига боту (чтобы /get-config работал, когда бот на отдельном хосте)
local function notifyUrlReady()
    return type(cfg.webhookUrl) == "string" and cfg.webhookUrl ~= ""
        and not cfg.webhookUrl:find("YOUR-BOT-HOST", 1, true)
end

local function pushConfigToBot(txt)
    if not notifyUrlReady() then return end
    local url = cfg.webhookUrl
    if type(url) ~= "string" or not url:find("/notify", 1, true) then return end
    local configUrl = url:gsub("/notify$", "/config")
    if configUrl == url then return end
    if txt == lastPushedConfig and configUrl == lastPushedUrl then return end
    lastPushedConfig = txt
    lastPushedUrl = configUrl

    task.spawn(function()
        local reqFn = request or http_request or syn_request
        if type(reqFn) ~= "function" then return end
        local ok, err = pcall(function()
            reqFn({
                Url = configUrl,
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = game:GetService("HttpService"):JSONEncode({
                    config = game:GetService("HttpService"):JSONDecode(txt),
                    secret = cfg.notifySecret,
                }),
            })
        end)
        if not ok then
            lastPushedConfig = nil -- попробуем на следующем сохранении
            warn("[ohio] config push: " .. tostring(err))
        end
    end)
end

-- подтянуть актуальный текст из полей ввода UI (даже если фокус ещё в поле)
local function pullTextInputsFromUI()
    local W = getgenv().__OhioPickups
    local rw = W and W._rayWin
    local controls = rw and rw.controls
    if type(controls) ~= "table" then return end
    local function readInput(flag)
        local c = controls[flag]
        if not c then return nil end
        if c.input and c.input.Text ~= nil then
            return tostring(c.input.Text)
        end
        if c.value ~= nil then
            return tostring(c.value)
        end
        return nil
    end
    local v = readInput("WebhookUrl")
    if v ~= nil then cfg.webhookUrl = v end
    v = readInput("NotifySecret")
    if v ~= nil then cfg.notifySecret = v end
    v = readInput("SpyPlayers")
    if v ~= nil then cfg.spyPlayers = v end
end

local function saveOhioConfig(force)
    pullTextInputsFromUI()
    local data = { cfg = {} }
    for k, v in pairs(cfg) do
        if k ~= "farm" then -- мастер-тумблер не персистим: фарм стартует выключенным
            data.cfg[k] = v
        end
    end
    data.items = {}
    for _, v in pairs(favSet) do
        table.insert(data.items, v)
    end
    table.sort(data.items)
    data.exceptions = {}
    for k in pairs(FS.exceptions) do
        table.insert(data.exceptions, k)
    end
    table.sort(data.exceptions)

    local ok, txt = pcall(function()
        return game:GetService("HttpService"):JSONEncode(data)
    end)
    if not ok or type(txt) ~= "string" then return end
    if txt == lastSavedConfig and not force then return end
    lastSavedConfig = txt
    local okW = pcall(function()
        writefile(OHIO_CONFIG_FILE, txt)
    end)
    if okW then
        pushConfigToBot(txt)
    end
    if okW and force then
        print("[ohio] конфиг сохранён в workspace (" .. OHIO_CONFIG_FILE .. ")")
    end
end

local function loadOhioConfig()
    local ok, txt = pcall(readfile, OHIO_CONFIG_FILE)
    if not ok or type(txt) ~= "string" or txt == "" then return end
    local ok2, data = pcall(function()
        return game:GetService("HttpService"):JSONDecode(txt)
    end)
    if not ok2 or type(data) ~= "table" then return end

    if type(data.cfg) == "table" then
        for k, v in pairs(data.cfg) do
            if k == "interval" then
                cfg.interval = tonumber(v) or cfg.interval
            elseif cfg[k] ~= nil and type(cfg[k]) == type(v) then
                cfg[k] = v
            end
        end
    end
    if type(data.items) == "table" then
        table.clear(favSet)
        table.clear(FS.userFavs)
        for _, nm in ipairs(data.items) do
            if type(nm) == "string" then
                local key = norm(nm)
                favSet[key] = nm
                FS.userFavs[key] = nm
            end
        end
    end
    if type(data.exceptions) == "table" then
        table.clear(FS.exceptions)
        for _, nm in ipairs(data.exceptions) do
            if type(nm) == "string" then
                FS.exceptions[norm(nm)] = true
            end
        end
    end
    -- Notify URL больше не мигрируем: сохраняем ровно то, что ввёл пользователь
    -- (поддерживаются и Discord webhook, и адрес бота на хосте).
    if type(cfg.webhookUrl) ~= "string" then
        cfg.webhookUrl = "https://YOUR-BOT-HOST/notify"
    end
    cfg.lang = normalizeLang(cfg.lang)
    LOC.lang = cfg.lang
    print("[ohio] конфиг загружен из workspace")
end

loadOhioConfig()
cfg.lang = normalizeLang(cfg.lang)
LOC.lang = cfg.lang

task.spawn(function()
    while getgenv().__OhioFarmEpoch == MY_EPOCH do
        task.wait(3)
        saveOhioConfig(false)
    end
end)

FS.favNext = FS.favNext or 0

---------------------------------------------------------------------------
-- ServerHop: конфиг, история серверов (persist в файл), применение
---------------------------------------------------------------------------

local hopMode = false
local HOP_HISTORY_FILE = "ohio_serverhop_history.txt"
local hopHistory = {}

local function saveHopHistory()
    hopHistory[game.JobId] = os.time()
    pcall(function()
        writefile(HOP_HISTORY_FILE, game:GetService("HttpService"):JSONEncode({ servers = hopHistory }))
    end)
end

local function loadHopHistory()
    local ok, txt = pcall(readfile, HOP_HISTORY_FILE)
    if ok and type(txt) == "string" and txt ~= "" then
        local ok2, data = pcall(function()
            return game:GetService("HttpService"):JSONDecode(txt)
        end)
        if ok2 and type(data) == "table" and type(data.servers) == "table" then
            for k, v in pairs(data.servers) do
                if type(k) == "string" then
                    hopHistory[k] = tonumber(v)
                end
            end
        end
    end
end

loadHopHistory()

local function applyHopConfig(t)
    if type(t) ~= "table" then return false end
    hopMode = t.enabled ~= false
    cfg.farm = hopMode
    if t.bank ~= nil then cfg.farmBank = t.bank == true end
    if t.safes ~= nil then cfg.farmSafe = t.safes == true end
    if t.money ~= nil then cfg.farmCash = t.money == true end
    if t.favorites ~= nil then cfg.autoFav = t.favorites == true end
    if t.useBoxes ~= nil then cfg.autoUseBoxes = t.useBoxes == true end
    cfg.hopFavSec = tonumber(t.favSeconds) or cfg.hopFavSec
    cfg.hopMinAway = tonumber(t.minAwayMinutes) or cfg.hopMinAway
    cfg.hopRetry = tonumber(t.retrySeconds) or cfg.hopRetry
    if type(t.items) == "table" then
        table.clear(favSet)
        table.clear(FS.userFavs)
        for _, nm in ipairs(t.items) do
            local key = norm(nm)
            favSet[key] = nm
            FS.userFavs[key] = nm
        end
    end
    if t.headless ~= false then
        pcall(function()
            Window:Destroy()
        end)
    end
    saveHopHistory()
    print("[ohio] ServerHop конфиг применён: favSec=" .. tostring(cfg.hopFavSec) .. " minAway=" .. tostring(cfg.hopMinAway))
    return true
end

---------------------------------------------------------------------------
-- PlayerSpy: конфиг, разбор ников (работает через __OhioPlayerSpyConfig)
---------------------------------------------------------------------------

local spyMode = false
local spyStop = false
local spyCfg = {
    targets = {},        -- { { name = "Nick", key = "nick" }, ... }
    interval = 10,       -- секунд на сервере перед проверкой/хопом
    webhook = true,      -- слать уведомление при обнаружении
    webhookUrl = nil,    -- переопределение Notify URL (иначе из конфига)
    notifySecret = nil,  -- переопределение секрета
    minAwayMinutes = nil,
    retrySeconds = nil,
}

local function parseSpyNames(input)
    local list, seen = {}, {}
    local function add(nm)
        local s = tostring(nm or ""):match("^%s*(.-)%s*$")
        if s ~= "" then
            local key = string.lower(s)
            if not seen[key] then
                seen[key] = true
                table.insert(list, { name = s, key = key })
            end
        end
    end
    if type(input) == "table" then
        for _, v in ipairs(input) do add(v) end
    elseif type(input) == "string" then
        for part in string.gmatch(input, "[^;]+") do add(part) end
    end
    return list
end

local function applySpyConfig(t)
    if type(t) ~= "table" then return false end
    spyMode = t.enabled ~= false
    spyStop = false
    spyCfg.targets = parseSpyNames(t.players)
    spyCfg.interval = math.max(1, tonumber(t.intervalSeconds or t.interval) or 10)
    spyCfg.webhook = t.webhook ~= false
    spyCfg.webhookUrl = (type(t.webhookUrl) == "string" and t.webhookUrl ~= "") and t.webhookUrl or nil
    spyCfg.notifySecret = type(t.notifySecret) == "string" and t.notifySecret or nil
    spyCfg.minAwayMinutes = tonumber(t.minAwayMinutes)
    spyCfg.retrySeconds = tonumber(t.retrySeconds)
    cfg.farm = false
    hopMode = false
    if t.headless ~= false then
        pcall(function() Window:Destroy() end)
    end
    print("[ohio] PlayerSpy конфиг применён: targets=" .. tostring(#spyCfg.targets)
        .. " interval=" .. tostring(spyCfg.interval) .. " webhook=" .. tostring(spyCfg.webhook))
    return true
end

if SPY_ACTIVE and type(spyBootConfig) == "table" then
    applySpyConfig(spyBootConfig)
elseif type(hopBootConfig) == "table" then
    applyHopConfig(hopBootConfig)
else
    -- конфиг мог прийти ниже лоадстринга в скопированном тексте: подождём до 10 с
    task.spawn(function()
        for _ = 1, 40 do
            if hopMode or spyMode or getgenv().__OhioFarmEpoch ~= MY_EPOCH then return end
            local sp = getgenv().__OhioPlayerSpyConfig
            if type(sp) == "table" and sp.enabled ~= false then
                applySpyConfig(sp)
                return
            end
            local c = getgenv().__OhioServerHopConfig
            if type(c) == "table" then
                applyHopConfig(c)
                return
            end
            task.wait(0.25)
        end
    end)
end

---------------------------------------------------------------------------
-- константы автофарма
---------------------------------------------------------------------------

local HEAL_POS = Vector3.new(1870.46, -45.35, -170.91)     -- точка лечения (HP <= порога) и бездействия
local GEM_THROW_POS = Vector3.new(1710.67, 14.58, -725.85)  -- точка броска TNT в ювелирке
local LOWHP_RADIUS = 100    -- радиус подбора избранного у точки лечения
local THROW_DIST = 40       -- throwDist у TNT

local SAFE_FOLDERS = {
    "GoldJewelSafe",
    "JewelSafe",
    "LargeChest",
    "LargeSafe",
    "MediumSafe",
    "SmallChest",
    "SmallSafe",
}

local LOOT_SKIP = {
    BankCash = true,
    VaultDoor = true,
    JewelryCases = true,
    AlarmLightModel = true,
    BankWalls = true,
    BankAlarmTrigger = true,
    BankAlarm = true,
    AlarmLights = true,
}

local LOOT_ROOTS = { "BankRobbery", "GemRobbery" }

local cleanup = {}
local stopped = false
local function onCleanup(fn)
    table.insert(cleanup, fn)
end

local env = getfenv and getfenv(0) or nil
local stateApi = env and env["STATE"] or nil
if type(stateApi) == "table" and type(stateApi.onCleanup) == "function" then
    stateApi.onCleanup(function()
        stopped = true
        for _, fn in ipairs(cleanup) do pcall(fn) end
    end)
end

genv.__OhioPickups = Window

---------------------------------------------------------------------------
-- утилиты
---------------------------------------------------------------------------

local function getEntities()
    local gameFolder = workspace:FindFirstChild("Game")
    return gameFolder and gameFolder:FindFirstChild("Entities") or nil
end

local function pivotPos(model)
    local ok, pos = pcall(function()
        return model:GetPivot().Position
    end)
    return ok and pos or nil
end

local function playerPos()
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then return hrp.Position end
    local cam = workspace.CurrentCamera
    return cam and cam.CFrame.Position or Vector3.zero
end

-- ЕДИНСТВЕННАЯ точка перемещения персонажа: и меню, и автофарм ходят через неё.
local TP = {}

function TP.go(pos, opts)
    opts = opts or {}
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not (char and hrp) then return false end

    local offset = opts.offset or 0
    local up = opts.up ~= nil and opts.up or 2.8
    local face = opts.face

    local dest = Vector3.new(pos.X, pos.Y + up, pos.Z)
    if offset > 0 then
        local flat = Vector3.new(pos.X - hrp.Position.X, 0, pos.Z - hrp.Position.Z)
        local dir = flat.Magnitude > 0.5 and flat.Unit or Vector3.new(0, 0, 1)
        dest = Vector3.new(pos.X - dir.X * offset, pos.Y + up, pos.Z - dir.Z * offset)
        if not face then
            face = Vector3.new(pos.X, dest.Y, pos.Z)
        end
    end

    local cf
    if face then
        cf = CFrame.lookAt(dest, Vector3.new(face.X, dest.Y, face.Z))
    else
        cf = CFrame.new(dest)
    end

    local ok = pcall(function()
        char:PivotTo(cf)
    end)
    if ok and hrp then
        hrp.AssemblyLinearVelocity = Vector3.zero
    end
    return ok
end

local function teleportTo(pos, offset)
    return TP.go(pos, { offset = offset or 4.5 })
end

local function nameColor(entry)
    if entry.favorite then
        return Color3.fromRGB(255, 200, 80)
    end
    if entry.isCash then
        return Color3.fromRGB(110, 220, 120)
    end
    return Color3.fromRGB(235, 235, 240)
end

---------------------------------------------------------------------------
-- строки списков
---------------------------------------------------------------------------

local function makeRow(model)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 34)
    row.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    row.BackgroundTransparency = 0.94
    row.BorderSizePixel = 0
    row.ClipsDescendants = true
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

    local tp = Instance.new("TextButton")
    tp.Name = "Teleport"
    tp.Size = UDim2.fromOffset(58, 22)
    tp.Position = UDim2.fromOffset(8, 6)
    tp.BackgroundColor3 = Color3.fromRGB(0, 120, 215)
    tp.Text = "Teleport"
    tp.TextSize = 11
    tp.Font = Enum.Font.GothamMedium
    tp.TextColor3 = Color3.new(1, 1, 1)
    tp.AutoButtonColor = true
    tp.BorderSizePixel = 0
    tp.Parent = row
    Instance.new("UICorner", tp).CornerRadius = UDim.new(0, 6)

    local nameLbl = Instance.new("TextLabel")
    nameLbl.BackgroundTransparency = 1
    nameLbl.Position = UDim2.fromOffset(76, 0)
    nameLbl.Size = UDim2.new(1, -160, 1, 0)
    nameLbl.Font = Enum.Font.Gotham
    nameLbl.TextSize = 13
    nameLbl.TextColor3 = nameColor({})
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
    nameLbl.Text = ""
    nameLbl.Parent = row

    local distLbl = Instance.new("TextLabel")
    distLbl.AnchorPoint = Vector2.new(1, 0)
    distLbl.Position = UDim2.new(1, -10, 0, 0)
    distLbl.Size = UDim2.fromOffset(72, 34)
    distLbl.BackgroundTransparency = 1
    distLbl.Font = Enum.Font.Gotham
    distLbl.TextSize = 12
    distLbl.TextColor3 = Color3.fromRGB(150, 150, 160)
    distLbl.TextXAlignment = Enum.TextXAlignment.Right
    distLbl.Text = ""
    distLbl.Parent = row

    row.MouseEnter:Connect(function()
        row.BackgroundTransparency = 0.90
    end)
    row.MouseLeave:Connect(function()
        row.BackgroundTransparency = 0.94
    end)

    tp.MouseButton1Click:Connect(function()
        local pos = pivotPos(model)
        if pos and model.Parent then
            teleportTo(pos)
        end
    end)

    return row, nameLbl, distLbl
end

local function updateRows(store, container, list, visibleFn)
    local seen = {}
    local index = 0

    for _, entry in ipairs(list) do
        index += 1
        seen[entry.model] = true

        local r = store[entry.model]
        if not r then
            local frame, nameLbl, distLbl = makeRow(entry.model)
            frame.Parent = container
            r = { frame = frame, nameLabel = nameLbl, distLabel = distLbl }
            store[entry.model] = r
        end

        r.frame.LayoutOrder = 1000 + index
        r.nameLabel.Text = entry.name
        r.nameLabel.TextColor3 = nameColor(entry)
        r.distLabel.Text = fmtStuds(math.floor(entry.dist or 0))
        r.frame.Visible = visibleFn == nil or visibleFn(entry)
    end

    for model, r in pairs(store) do
        if not seen[model] then
            pcall(function() r.frame:Destroy() end)
            store[model] = nil
        end
    end
end

---------------------------------------------------------------------------
-- подписи в мире
---------------------------------------------------------------------------

local function makeLabel(model, entry)
    local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
    if not part then return nil end

    local gui = Instance.new("BillboardGui")
    gui.Name = "OhioPickupName"
    gui.Size = UDim2.fromOffset(200, 40)
    gui.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
    gui.AlwaysOnTop = true
    gui.MaxDistance = cfg.maxDist > 0 and cfg.maxDist or 100000
    gui.Adornee = part
    gui.Parent = part

    local holder = Instance.new("Frame")
    holder.Size = UDim2.fromScale(1, 1)
    holder.BackgroundTransparency = 1
    holder.Parent = gui

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Size = UDim2.new(1, 0, 0, 22)
    title.Font = Enum.Font.GothamMedium
    title.TextSize = 14
    title.TextColor3 = nameColor(entry)
    title.TextStrokeTransparency = 0.4
    title.TextStrokeColor3 = Color3.new(0, 0, 0)
    title.Text = ""
    title.Parent = holder

    local sub = Instance.new("TextLabel")
    sub.BackgroundTransparency = 1
    sub.Position = UDim2.fromOffset(0, 20)
    sub.Size = UDim2.new(1, 0, 0, 16)
    sub.Font = Enum.Font.Gotham
    sub.TextSize = 11
    sub.TextColor3 = Color3.fromRGB(200, 200, 210)
    sub.TextStrokeTransparency = 0.5
    sub.TextStrokeColor3 = Color3.new(0, 0, 0)
    sub.Text = ""
    sub.Parent = holder

    labels[model] = { gui = gui, title = title, sub = sub }
    return labels[model]
end

local function removeStaleLabels(seen)
    for model, entry in pairs(labels) do
        if not seen[model] or not entry.gui.Parent then
            pcall(function() entry.gui:Destroy() end)
            labels[model] = nil
        end
    end
end

---------------------------------------------------------------------------
-- сбор пикапов
---------------------------------------------------------------------------

local function collect()
    local list = {}
    local entities = getEntities()
    if not entities then return list end

    -- Обходим все папки Entities, а не только ItemPickup:
    -- некоторые предметы (сейфы, аирдропы и т.п.) спавнятся в других папках.
    for _, folder in ipairs(entities:GetChildren()) do
        for _, model in ipairs(folder:GetChildren()) do
            local real = model:GetAttribute("itemName")
            if real ~= nil then
                local pos = pivotPos(model)
                if pos then
                    local name = tostring(real)
                    table.insert(list, {
                        model = model,
                        name = name,
                        pos = pos,
                        isCash = false,
                        favorite = isFavoriteEntry(model, name),
                    })
                end
            elseif cfg.cash then
                local value = model:FindFirstChild("Cash")
                if value and value:IsA("IntValue") then
                    local pos = pivotPos(model)
                    if pos then
                        table.insert(list, {
                            model = model,
                            name = "Cash ($" .. tostring(value.Value) .. ")",
                            pos = pos,
                            isCash = true,
                            favorite = false,
                        })
                    end
                end
            end
        end
    end

    return list
end

local function favoritesOnGround()
    local list = {}
    for _, entry in ipairs(collect()) do
        if entry.favorite and not FS.skipFavForever[entry.model] then
            table.insert(list, entry)
        end
    end
    local pp = playerPos()
    for _, entry in ipairs(list) do
        entry.dist = (entry.pos - pp).Magnitude
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    return list
end

---------------------------------------------------------------------------
-- заголовки и пустое состояние
---------------------------------------------------------------------------

local function makeHeader(order, text)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, 0, 0, 26)
    frame.BackgroundTransparency = 1
    frame.LayoutOrder = order

    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.fromScale(1, 1)
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 13
    label.TextColor3 = Color3.fromRGB(225, 225, 235)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Text = text
    label.Parent = frame

    return frame, label
end

local allHeader, allHeaderText = makeHeader(900, L("Найдено: 0", "Found: 0"))
allHeader.Parent = allParent

local favHeader, favHeaderText = makeHeader(900, L("Избранное на земле: 0", "Favorites on ground: 0"))
favHeader.Parent = favParent

local favEmpty = Instance.new("TextLabel")
favEmpty.Size = UDim2.new(1, 0, 0, 22)
favEmpty.BackgroundTransparency = 1
favEmpty.LayoutOrder = 950
favEmpty.Font = Enum.Font.Gotham
favEmpty.TextSize = 12
favEmpty.TextColor3 = Color3.fromRGB(150, 150, 160)
favEmpty.TextXAlignment = Enum.TextXAlignment.Left
favEmpty.Text = tr("Сейчас ничего из списка на земле нет")
favEmpty.Visible = false
favEmpty.Parent = favParent

---------------------------------------------------------------------------
-- обновление списков
---------------------------------------------------------------------------

local refreshing = false
local lastAll, lastFav = -1, -1

local function refresh()
    if refreshing then return end
    refreshing = true

    local ok, err = pcall(function()
        local list = collect()
        local pp = playerPos()

        for _, entry in ipairs(list) do
            entry.dist = (entry.pos - pp).Magnitude
        end

        if cfg.sort then
            table.sort(list, function(a, b) return a.dist < b.dist end)
        end

        local needle = cfg.filter ~= "" and norm(cfg.filter) or nil

        updateRows(allRows, allParent, list, function(entry)
            return needle == nil or string.find(norm(entry.name), needle, 1, true) ~= nil
        end)

        local favList = {}
        for _, entry in ipairs(list) do
            if entry.favorite then
                table.insert(favList, entry)
            end
        end
        if not cfg.sort then
            table.sort(favList, function(a, b) return a.dist < b.dist end)
        end
        updateRows(favRows, favParent, favList, nil)

        local seen = {}
        for _, entry in ipairs(list) do
            seen[entry.model] = true
            if cfg.world and entry.dist <= (cfg.maxDist > 0 and cfg.maxDist or math.huge) then
                local lbl = labels[entry.model]
                if not lbl or not lbl.gui.Parent then
                    lbl = makeLabel(entry.model, entry)
                end
                if lbl then
                    lbl.title.Text = entry.name
                    lbl.title.TextColor3 = nameColor(entry)
                    lbl.sub.Text = fmtStuds(math.floor(entry.dist))
                    if entry.favorite then
                        lbl.sub.Text = "★ " .. lbl.sub.Text
                    end
                end
            end
        end
        removeStaleLabels(seen)

        if #list ~= lastAll then
            lastAll = #list
            allHeaderText.Text = string.format(L("Найдено: %d", "Found: %d"), #list)
        end
        if #favList ~= lastFav then
            lastFav = #favList
            favHeaderText.Text = string.format(L("Избранное на земле: %d", "Favorites on ground: %d"), #favList)
            favEmpty.Visible = #favList == 0
        end
    end)

    refreshing = false
    if not ok then
        warn("[ohio] refresh: " .. tostring(err))
    end
end

addLangHook(function()
    if lastAll >= 0 then
        allHeaderText.Text = string.format(L("Найдено: %d", "Found: %d"), lastAll)
    else
        allHeaderText.Text = L("Найдено: 0", "Found: 0")
    end
    if lastFav >= 0 then
        favHeaderText.Text = string.format(L("Избранное на земле: %d", "Favorites on ground: %d"), lastFav)
    else
        favHeaderText.Text = L("Избранное на земле: 0", "Favorites on ground: 0")
    end
    favEmpty.Text = tr("Сейчас ничего из списка на земле нет")
end)

---------------------------------------------------------------------------
-- авто-сбор избранного (цикл 4)
---------------------------------------------------------------------------

local grabBusy = false

local firePrompt -- форвард: определена ниже, grabEntry вызывается раньше по коду

local function grabEntry(entry, force)
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and hrp and hum.Health > 0) then return false end
    if entry.model.Parent == nil then return true end

    local okPos, pos = pcall(function()
        return entry.model:GetPivot().Position
    end)
    if not okPos or not pos then return false end

    if cfg.autoTeleport or force then
        teleportTo(pos, 3.2)
        task.wait(0.25)
        char = LP.Character
        hum = char and char:FindFirstChildOfClass("Humanoid")
        hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and hrp and hum.Health > 0) then return false end
    end

    local prompt = entry.model:FindFirstChildWhichIsA("ProximityPrompt", true)
    if not prompt then return false end

    local okDist, dist = pcall(function()
        return (entry.model:GetPivot().Position - hrp.Position).Magnitude
    end)
    if not okDist or not dist then return false end

    local maxDist = prompt.MaxActivationDistance
    if maxDist <= 0 then maxDist = 8 end
    if dist > maxDist + 0.5 then return false end

    -- спамим E до 5 секунд: предмет либо подберётся, либо этот экземпляр
    -- находится в недоступной локации — тогда больше его не трогаем вообще
    local deadline = os.clock() + 5
    while os.clock() < deadline do
        if stopped then return false end
        if entry.model.Parent == nil then return true end
        local pr = entry.model:FindFirstChildWhichIsA("ProximityPrompt", true)
        if pr then
            firePrompt(pr)
        end
        task.wait(0.15)
    end

    if entry.model.Parent == nil then return true end

    FS.skipFavForever[entry.model] = true
    print("[ohio] не подобрался за 5 c — пропускаю этот экземпляр навсегда: " .. entry.name)
    return false
end

local function runPass(list)
    if grabBusy then return 0 end
    grabBusy = true

    local grabbed = 0
    for _, entry in ipairs(list) do
        if stopped then break end
        if entry.model.Parent == nil then continue end
        local ok, done = pcall(grabEntry, entry)
        if ok and done then
            grabbed += 1
            if not Fluent.Unloaded then
                Fluent:Notify({
                    Title = "Забрал",
                    Content = entry.name,
                    Duration = 1.5,
                })
            end
        else
            skipUntil[entry.model] = os.clock() + 8
        end
        task.wait(0.5)
    end

    grabBusy = false
    return grabbed
end

---------------------------------------------------------------------------
-- АВТОФАРМ: общие утилиты
---------------------------------------------------------------------------

local function charHum()
    local c = LP.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end

local function alive()
    local h = charHum()
    return h ~= nil and h.Health > 0 and LP.Character:FindFirstChild("HumanoidRootPart") ~= nil
end

local function dead()
    return not alive()
end

local function healthLow()
    local h = charHum()
    if not h or h.MaxHealth <= 0 then return false end
    return h.Health <= h.MaxHealth * (cfg.hpThreshold / 100)
end

-- Ожидание с проверками остановки/смерти/низкого HP.
local function waitFor(pred, timeout, interval, abort)
    local deadline = os.clock() + (timeout or 5)
    interval = interval or 0.25
    while os.clock() < deadline do
        if stopped then return false end
        if abort and abort() then return false end
        local ok, res = pcall(pred)
        if ok and res then return true end
        task.wait(interval)
    end
    return false
end

-- избранное для фарма: земля (Entities) + лут банка/ювелирки
local ownsSameKeycard -- форвард: определена после countOwned (дубли кейкардов не собираем)
local function scanLootRoots(list)
    for _, rootName in ipairs(LOOT_ROOTS) do
        local root = workspace:FindFirstChild(rootName)
        if root then
            -- ограниченный обход: root -> папки -> модели (глубина 3)
            for _, lvl1 in ipairs(root:GetChildren()) do
                if not LOOT_SKIP[lvl1.Name] then
                    local candidates = {}
                    if lvl1:IsA("Model") then
                        table.insert(candidates, lvl1)
                    end
                    for _, lvl2 in ipairs(lvl1:GetChildren()) do
                        if lvl2:IsA("Model") then
                            table.insert(candidates, lvl2)
                        end
                    end
                    for _, model in ipairs(candidates) do
                        local n = model:GetAttribute("itemName")
                        if n and not LOOT_SKIP[model.Name] then
                            local name = tostring(n)
                            if isFavoriteEntry(model, name) and not (ownsSameKeycard and ownsSameKeycard(name)) then
                                local pos = pivotPos(model)
                                if pos then
                                    table.insert(list, { model = model, name = name, pos = pos })
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

local function collectFavorites()
    local list = {}
    local entities = getEntities()
    if entities then
        for _, folder in ipairs(entities:GetChildren()) do
            for _, model in ipairs(folder:GetChildren()) do
                local n = model:GetAttribute("itemName")
                if n then
                    local name = tostring(n)
                    if isFavoriteEntry(model, name) and not FS.exceptions[norm(name)] and not FS.skipFavForever[model] and not (ownsSameKeycard and ownsSameKeycard(name)) then
                        local pos = pivotPos(model)
                        if pos then
                            table.insert(list, { model = model, name = name, pos = pos })
                        end
                    end
                end
            end
        end
    end
    scanLootRoots(list)
    return list
end

---------------------------------------------------------------------------
-- АВТОФАРМ: инвентарь и покупки (модуль по архитектуре tnt-dyn-buyer)
---------------------------------------------------------------------------

local rs = game:GetService("ReplicatedStorage")
local Signal = require(rs.devv.client.Helpers.remotes.Signal)
local inv = require(rs.devv).load("v3item").inventory
local state = require(rs.devv).load("state")

local function money()
    local ok, m = pcall(function()
        return state.data.money
    end)
    return ok and m or -1
end

local function countOwned(itemName)
    local total = 0
    for _, it in pairs(inv.items) do
        if it.name == itemName then
            local ammo = 1
            pcall(function()
                ammo = it.ammoManager and it.ammoManager.ammo or 1
            end)
            total += (tonumber(ammo) or 1)
        end
    end
    return total
end

-- дубли именно Keycard не собираем: такой же тип уже в инвентаре
ownsSameKeycard = function(name)
    local n = norm(name)
    if not n:find("keycard", 1, true) then return false end
    return countOwned(name) > 0
end

local Buyer = { busy = false }

-- Рецепт покупки consumable (проверен в игре):
--   * встать строго перед витриной: позиция витрины - 5 студда (навстречу), Y + 2.8;
--   * attemptPurchase      — купить сам предмет (false, если уже есть);
--   * attemptPurchaseAmmo  — докупить 1 шт (false, если maxAmmo);
--   * факт покупки = только ответ сервера (r == true), клиентский кэш врёт.
function Buyer.ensure(itemName, want)
    if Buyer.busy then
        return false, "buy busy"
    end
    Buyer.busy = true

    local ok, res = pcall(function()
        local bought = 0
        local fails = 0
        if countOwned(itemName) >= want then
            return true, "have"
        end

        local r0 = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
        if not r0 then return false, "no char" end

        local disp
        for _, c in ipairs(workspace.ItemsOnSale:GetChildren()) do
            if c.Name == itemName then
                local d = (r0.Position - c:GetPivot().Position).Magnitude
                if not disp or d < (r0.Position - disp:GetPivot().Position).Magnitude then
                    disp = c
                end
            end
        end
        if not disp then
            return false, "no display"
        end

        local cost = 200
        pcall(function()
            local idx = rs.devv.shared.Indicies.v3items.bin
            for _, cat in ipairs(idx:GetChildren()) do
                local it = cat:FindFirstChild(itemName)
                if it then
                    local data = require(it)
                    cost = data.ammoPurchaseCost or data.cost or 200
                end
            end
        end)

        -- (0,3,5) строго перед витриной
        local dispPos = disp:GetPivot().Position
        local flat = Vector3.new(dispPos.X - r0.Position.X, 0, dispPos.Z - r0.Position.Z)
        local dir = flat.Magnitude > 0.5 and flat.Unit or Vector3.new(0, 0, 1)
        TP.go(Vector3.new(dispPos.X - dir.X * 5, dispPos.Y + 2.8, dispPos.Z - dir.Z * 5), {
            face = Vector3.new(dispPos.X, dispPos.Y + 2.8, dispPos.Z),
        })
        task.wait(0.4)

        -- сам предмет, если ещё не куплен
        if countOwned(itemName) == 0 then
            local before = money()
            local rok, r1 = pcall(function()
                return Signal.InvokeServer("attemptPurchase", itemName, false, nil)
            end)
            if rok and r1 == true then
                bought += 1
                FS.stats.buys += 1
                task.wait(0.5)
            elseif before - money() >= cost then
                -- деньги списались, а ответ странный — считаем купленным
                bought += 1
                FS.stats.buys += 1
                task.wait(0.5)
            else
                fails += 1
                task.wait(0.4)
            end
        end

        -- докупка
        local spins = 0
        while bought < want and fails < 4 and spins < want * 3 + 4 do
            spins += 1
            local rok, r2, guid = pcall(function()
                return Signal.InvokeServer("attemptPurchaseAmmo", itemName, false, nil)
            end)
            if rok and r2 == true then
                bought += 1
                fails = 0
                FS.stats.buys += 1
                pcall(function()
                    local it = guid and inv.get(guid)
                    if it and it.ammoManager then
                        it.ammoManager:setAmmo(it.ammoManager.ammo + 1)
                    end
                end)
                task.wait(0.3)
            else
                fails += 1
                task.wait(0.3)
            end
        end

        return bought > 0, string.format("bought %d/%d", bought, want)
    end)

    Buyer.busy = false
    if not ok then
        warn("[ohio] buyer: " .. tostring(res))
        return false, tostring(res)
    end
    return res
end

---------------------------------------------------------------------------
-- АВТОФАРМ: список исключений (тост «can't pick up any more of the X»)
---------------------------------------------------------------------------

-- ВАЖНО: Signal.LinkSignal здесь использовать НЕЛЬЗЯ — он переименовывает ремоут,
-- а это ломает создание Instance в этом потоке (Capability Plugin). Подключаемся напрямую:
-- ищем makeToast-remote по совпадению функции-обработчика игры.
do
    local toastConn
    local okHook, errHook = pcall(function()
        local toastFn = require(rs.devv).load("makeToast")
        if type(toastFn) ~= "function" then return end
        local remoteStorage = rs.devv:WaitForChild("remoteStorage", 5)
        if not remoteStorage or not getconnections then return end
        local found
        for _, child in ipairs(remoteStorage:GetChildren()) do
            if child:IsA("RemoteEvent") then
                local conns = getconnections(child.OnClientEvent)
                for _, c in ipairs(conns) do
                    if c.Function == toastFn then
                        found = child
                        break
                    end
                end
            end
            if found then break end
        end
        if not found then return end
        toastConn = found.OnClientEvent:Connect(function(text)
            if type(text) ~= "string" then return end
            local item = text:match("pick up any more of the%s+(.+)$")
                or text:match("any more of the%s+(.+)$")
            if item then
                item = item:gsub("%s+$", "")
                if not FS.exceptions[norm(item)] then
                    FS.exceptions[norm(item)] = true
                    print("[ohio] исключение: больше не подбираю «" .. item .. "»")
                end
            end
        end)
    end)
    if not okHook then
        warn("[ohio] хук тостов не установлен: " .. tostring(errHook))
    end
    if toastConn then
        onCleanup(function()
            pcall(function() toastConn:Disconnect() end)
        end)
    end
end

---------------------------------------------------------------------------
-- АВТОФАРМ: промпты (нажатие E)
---------------------------------------------------------------------------

firePrompt = function(prompt)
    if not prompt then return false end
    local ok = pcall(function()
        fireproximityprompt(prompt)
    end)
    if not ok then
        pcall(function()
            prompt:InputHoldBegin()
            if (prompt.HoldDuration or 0) > 0 then
                task.wait(prompt.HoldDuration)
            end
            prompt:InputHoldEnd()
        end)
    end
    return true
end

---------------------------------------------------------------------------
-- АВТОФАРМ: TNT (закупка и бросок)
---------------------------------------------------------------------------

local function getTntItem()
    for _, it in pairs(inv.items) do
        if it.name == "TNT" then
            local ammo = 0
            pcall(function()
                ammo = it.ammoManager and it.ammoManager.ammo or 0
            end)
            if (tonumber(ammo) or 0) > 0 then
                return it
            end
        end
    end
    return nil
end

local function ensureTNT()
    if countOwned("TNT") < 1 then
        print("[ohio] закупаю динамит...")
        Buyer.ensure("TNT", 5)
    end
    return getTntItem() ~= nil
end

-- Бросок TNT по математике клиента Throwable/ParabolicBeamHandler
local function throwTNTAt(target)
    local it = getTntItem()
    if not it then return false end
    local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not r then return false end

    local hand = LP.Character:FindFirstChild("RightHand")
    local origin = hand and hand.Position or (r.Position + Vector3.new(0, -1, 0))

    local grav = Vector3.new(0, -workspace.Gravity, 0)
    local delta = origin - target
    local d = math.clamp(delta.Magnitude, 0, THROW_DIST)
    local t = d / THROW_DIST * 0.5
    if t <= 0.01 then return false end

    local land = -(delta.Unit * d) + origin
    local vel = (land - origin - grav * 0.5 * t * t) / t

    pcall(function()
        Signal.FireServer("equip", it.guid)
    end)
    pcall(function()
        it.ammoManager:UseAmmo(1)
    end)
    local ok = pcall(function()
        Signal.FireServer("throwItem", it.guid, vel, land)
    end)
    print(string.format("[ohio] TNT брошен (d=%.0f), money=%d", d, money()))
    task.wait(0.3)
    return ok
end

---------------------------------------------------------------------------
-- АВТОФАРМ: взлом хранилища (банк / ювелирка)
---------------------------------------------------------------------------

-- Сначала промпт «Crack Vault», если недоступен — бросок TNT.
local function crackVaultDoor(door, maxTries)
    local tries = 0
    maxTries = maxTries or 3
    while tries < maxTries do
        tries += 1
        if stopped or dead() or healthLow() then return false end
        if door.Parent == nil then return true end

        if not ensureTNT() then
            task.wait(2)
            continue
        end

        local pos = pivotPos(door)
        if not pos then return door.Parent == nil end

        local prompt = door:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and prompt.Enabled then
            TP.go(pos, { offset = 6 })
            firePrompt(prompt)
            if waitFor(function()
                return door.Parent == nil
            end, 12, 0.5, healthLow) then
                FS.stats.vaults += 1
                return true
            end
        end

        -- запасной путь: бросок TNT в дверь
        if not alive() then return false end
        TP.go(pos, { offset = 12 })
        throwTNTAt(pos)
        if waitFor(function()
            return door.Parent == nil
        end, 10, 0.5, healthLow) then
            FS.stats.vaults += 1
            return true
        end
    end
    return door.Parent == nil
end

---------------------------------------------------------------------------
-- Цикл 1: Bank Robbery
---------------------------------------------------------------------------

local function bankDoor()
    local br = workspace:FindFirstChild("BankRobbery")
    return br and br:FindFirstChild("VaultDoor") or nil
end

local function bankCash()
    local br = workspace:FindFirstChild("BankRobbery")
    return br and br:FindFirstChild("BankCash") or nil
end

local function bankLootFavorites()
    local list = {}
    local br = workspace:FindFirstChild("BankRobbery")
    if not br then return list end
    for _, entry in ipairs(collectFavorites()) do
        if entry.model:IsDescendantOf(br) then
            table.insert(list, entry)
        end
    end
    table.sort(list, function(a, b)
        return (a.pos - playerPos()).Magnitude < (b.pos - playerPos()).Magnitude
    end)
    return list
end

local function bankAvailable()
    if (FS.cooldown.bank or 0) > os.clock() then return false end
    local br = workspace:FindFirstChild("BankRobbery")
    if not br then return false end
    if bankCash() then return true end
    if bankDoor() then return true end
    return #bankLootFavorites() > 0
end

local function bankStep()
    local br = workspace:FindFirstChild("BankRobbery")
    if not br then
        FS.bank.phase = "cash"
        return
    end

    -- ПРИОРИТЕТ: закрытое хранилище открываем ПЕРВЫМ (покупка TNT + взлом),
    -- деньги из банка собираем только после открытия
    local door = bankDoor()
    if door then
        FS.bank.phase = "vault"
        if not ensureTNT() then
            print("[ohio] банк: нет TNT — не могу открыть хранилище")
            FS.cooldown.bank = os.clock() + 15
            return
        end
        print("[ohio] банк: взламываю хранилище")
        local opened = crackVaultDoor(door, 3)
        if not opened and door.Parent ~= nil then
            FS.cooldown.bank = os.clock() + 60
        end
        FS.bank.phase = "loot"
        return
    end

    -- фаза 1: деньги
    local cash = bankCash()
    if cash then
        FS.bank.phase = "cash"
        local prompt = cash:FindFirstChild("ProximityPrompt", true)
        local main = cash:FindFirstChild("Main") or cash
        if prompt and prompt.Enabled then
            local pos = pivotPos(main) or pivotPos(cash)
            if pos and alive() then
                TP.go(pos, { offset = 5 })
                task.wait(0.5) -- дать персонажу осесть: сервер иначе отклоняет нажатие
                firePrompt(prompt)
                FS.stats.cash += 1
                task.wait(0.65) -- клиентский кулдаун 0.5с
            end
        else
            -- промпта нет / выключен — считаем безуспешные тики
            FS.bank.presses += 1
            if FS.bank.presses > 10 then
                FS.cooldown.bank = os.clock() + 20
                FS.bank.presses = 0
            end
        end
        local bc = LP:GetAttribute("bankCash")
        if bc == nil then bc = 1 end -- атрибут ещё не синхронизирован — ориентируемся на модель
        if bc <= 0 or cash.Parent == nil then
            FS.bank.phase = "vault"
            FS.bank.presses = 0
            FS.bank.lastCash = nil
        else
            -- есть прогресс (деньги убывают) — счётчик сбрасывается
            if FS.bank.lastCash == nil or bc < FS.bank.lastCash then
                FS.bank.presses = 0
            end
            FS.bank.lastCash = bc
            FS.bank.presses += 1
            if FS.bank.presses > 10 then
                -- сервер не отдаёт деньги — пауза
                FS.cooldown.bank = os.clock() + 30
                FS.bank.presses = 0
            end
        end
        return
    end

    -- фаза 3: избранное внутри банка
    local loot = bankLootFavorites()
    if #loot > 0 then
        FS.bank.phase = "loot"
        local entry = loot[1]
        if grabEntry(entry, true) then
            FS.stats.grabbed += 1
            print("[ohio] банк: забрал " .. entry.name)
            notifyFavoritePickup(entry.name)
        else
            skipUntil[entry.model] = os.clock() + 8
        end
        return
    end

    FS.bank.phase = "cash"
end

---------------------------------------------------------------------------
-- Цикл 3: Safe Robbery (сейфы и сундуки)
---------------------------------------------------------------------------

local function eachSafe(fn)
    local entities = getEntities()
    if not entities then return end
    for _, name in ipairs(SAFE_FOLDERS) do
        local folder = entities:FindFirstChild(name)
        if folder then
            for _, model in ipairs(folder:GetChildren()) do
                local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
                if prompt then
                    fn(model, prompt)
                end
            end
        end
    end
end

local function safeCandidates()
    local out = {}
    eachSafe(function(model, prompt)
        if not FS.doneSafes[model]
            and (FS.safeCd[model] or 0) <= os.clock()
            and prompt.Enabled ~= false then
            local pos = pivotPos(model)
            if pos then
                table.insert(out, { model = model, prompt = prompt, pos = pos })
            end
        end
    end)
    table.sort(out, function(a, b)
        return (a.pos - playerPos()).Magnitude < (b.pos - playerPos()).Magnitude
    end)
    return out
end

local function safeAvailable()
    return #safeCandidates() > 0
end

local function safeStep()
    local candidates = safeCandidates()
    if #candidates == 0 then return end

    local entry = candidates[1]
    if not alive() then return end

    -- отмычки: покупаем одну, если ни одной нет
    if countOwned("Lockpick") < 1 then
        print("[ohio] нет отмычек — покупаю")
        Buyer.ensure("Lockpick", 1)
        if countOwned("Lockpick") < 1 then
            FS.safeCd[entry.model] = os.clock() + 30
            return
        end
    end

    -- целимся в часть с промптом (пивот модели может быть далеко от двери)
    local function promptPos(prompt)
        local parent = prompt.Parent
        if parent and parent:IsA("BasePart") then
            return parent.Position
        end
        if parent then
            local ok, pos = pcall(function()
                return parent:GetPivot().Position
            end)
            if ok then return pos end
        end
        return entry.pos
    end

    local function safeDone()
        if entry.model.Parent == nil then return true end
        local pr = entry.model:FindFirstChildWhichIsA("ProximityPrompt", true)
        return pr == nil or pr.Enabled == false
    end

    local done = false
    do
        -- спамим E, пока сейф не откроется (фаза не закончена)
        local target = promptPos(entry.prompt)
        TP.go(target, { offset = 3, face = target })
        task.wait(0.2)
        local deadline = os.clock() + 15
        while os.clock() < deadline do
            if stopped or dead() or healthLow() then break end
            if entry.model.Parent == nil then
                done = true
                break
            end
            local pr = entry.model:FindFirstChildWhichIsA("ProximityPrompt", true)
            if not pr or pr.Enabled == false then
                done = true
                break
            end
            firePrompt(pr)
            task.wait(0.15)
        end
        if not done and safeDone() then
            done = true
        end
    end

    if done then
        FS.doneSafes[entry.model] = true
        FS.stats.safes += 1
        print("[ohio] сейф/сундук открыт: " .. entry.model.Name)
    else
        -- не удалось подтвердить — откладываем, но не блокируем навсегда
        FS.safeCd[entry.model] = os.clock() + 120
    end
end

---------------------------------------------------------------------------
-- Система здоровья (абсолютный приоритет)
---------------------------------------------------------------------------

local function lowHpFavorites()
    local out = {}
    for _, entry in ipairs(collectFavorites()) do
        if (entry.pos - HEAL_POS).Magnitude <= LOWHP_RADIUS then
            table.insert(out, entry)
        end
    end
    table.sort(out, function(a, b)
        return (a.pos - HEAL_POS).Magnitude < (b.pos - HEAL_POS).Magnitude
    end)
    return out
end

local function healthStep()
    if not alive() then
        task.wait(1)
        return
    end

    TP.go(HEAL_POS, { up = 0 })
    task.wait(0.2)

    local list = lowHpFavorites()
    if #list > 0 then
        local entry = list[1]
        if (skipUntil[entry.model] or 0) <= os.clock() then
            if grabEntry(entry, true) then
                FS.stats.grabbed += 1
                print("[ohio] (низкий HP) забрал " .. entry.name)
                notifyFavoritePickup(entry.name)
            else
                skipUntil[entry.model] = os.clock() + 8
            end
            -- возвращаемся на точку лечения
            TP.go(HEAL_POS, { up = 0 })
        end
    end
    task.wait(1)
end

---------------------------------------------------------------------------
-- Цикл 4: деньги с пола (пачки дороже суммы из настроек)
---------------------------------------------------------------------------

local function cashAmount(model)
    local best
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("IntValue") then
            if not best or d.Value > best then
                best = d.Value
            end
        end
    end
    return best
end

local function moneyCandidates()
    local out = {}
    local entities = getEntities()
    local folder = entities and entities:FindFirstChild("CashBundle")
    if not folder then return out end
    for _, model in ipairs(folder:GetChildren()) do
        if (FS.skipCash[model] or 0) <= os.clock() then
            local amt = cashAmount(model)
            if amt and amt > cfg.minCash then
                local pos = pivotPos(model)
                if pos then
                    table.insert(out, { model = model, amount = amt, pos = pos })
                end
            end
        end
    end
    -- сначала самые крупные пачки
    table.sort(out, function(a, b) return a.amount > b.amount end)
    return out
end

local function moneyAvailable()
    return #moneyCandidates() > 0
end

local function moneyStep()
    local candidates = moneyCandidates()
    if #candidates == 0 then return end
    local entry = candidates[1]
    if not alive() then return end

    local got = false
    for attempt = 1, 3 do
        if stopped or dead() or healthLow() then break end
        if entry.model.Parent == nil then
            got = true
            break
        end
        local pos = pivotPos(entry.model)
        if not pos then break end

        -- телепорт прямо на пачку: подбор касанием (TouchInterest у Main)
        TP.go(pos, { up = 0.8 })
        task.wait(0.4)
        -- небольшое движение по пачке, чтобы касание зарегистрировалось
        local jiggle = {
            Vector3.new(1.5, 0, 0),
            Vector3.new(-1.5, 0, 1.5),
            Vector3.new(0, 0, -1.5),
            Vector3.new(1.5, 0, 1.5),
        }
        for _, off in ipairs(jiggle) do
            if stopped or dead() or healthLow() then break end
            if entry.model.Parent == nil then break end
            TP.go(pos + off, { up = 0.8 })
            task.wait(0.35)
        end
        if entry.model.Parent == nil then
            got = true
            break
        end

        -- запасной вариант: клик по ClickDetector
        local cd = entry.model:FindFirstChildWhichIsA("ClickDetector", true)
        if cd and getconnections then
            for _, conn in ipairs(getconnections(cd.MouseClick)) do
                pcall(function() conn:Fire(LP) end)
            end
            task.wait(0.4)
        end
        if entry.model.Parent == nil then
            got = true
            break
        end
    end

    if got then
        FS.stats.money = (FS.stats.money or 0) + 1
        print(string.format("[ohio] пачка подобрана: $%d", entry.amount))
    else
        FS.skipCash[entry.model] = os.clock() + 30
    end
end

---------------------------------------------------------------------------
-- Цикл 5: избранные предметы (в планировщике)
---------------------------------------------------------------------------

local function favAvailable()
    if grabBusy then return false end
    if os.clock() < FS.favNext then return false end
    for _, entry in ipairs(collectFavorites()) do
        if (skipUntil[entry.model] or 0) <= os.clock() then
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Discord-вебхук: успешный подбор избранного предмета
---------------------------------------------------------------------------

-- Полный список оружия из категории Gun (v3items) + дополнительные «пушки»
local GUN_NAMES = {
    ["ak-47"] = true, ["ar-15"] = true, ["as val"] = true, ["aug"] = true, ["awp"] = true,
    ["acid gun"] = true, ["barrett m107"] = true, ["blue paintball gun"] = true, ["deagle"] = true,
    ["double barrel"] = true, ["dragunov"] = true, ["fn fal"] = true, ["fire extinguisher"] = true,
    ["flamethrower"] = true, ["glock"] = true, ["glock 18"] = true, ["green paintball gun"] = true,
    ["heart crossbow"] = true, ["m1 garand"] = true, ["m1911"] = true, ["m249 saw"] = true,
    ["m4a1"] = true, ["mp7"] = true, ["minigun"] = true, ["mossberg"] = true, ["nuke launcher"] = true,
    ["orange paintball gun"] = true, ["p90"] = true, ["pepper spray"] = true,
    ["purple paintball gun"] = true, ["python"] = true, ["rpg"] = true, ["rpk"] = true,
    ["raygun"] = true, ["red paintball gun"] = true, ["spas-12"] = true, ["saiga 12"] = true,
    ["scar l"] = true, ["snowball launcher"] = true, ["stagecoach"] = true, ["taser gun"] = true,
    ["tommy gun"] = true, ["usp 45"] = true, ["uzi"] = true,
    -- вне категории Gun, но тоже оружие
    ["money gun"] = true, ["gravity gun"] = true, ["sawn off"] = true,
}

-- Слова-подсказки для оружия (ловит скины/варианты вроде Diamond Glock)
local GUN_WORDS = {
    "gun", "rifle", "pistol", "shotgun", "smg", "rpg", "launcher", "taser",
    "flamethrower", "minigun", "sniper", "revolver", "carbine", "crossbow",
    "paintball", "deagle", "glock", "m1911", "m4a1", "ak-47", "ar-15", "fn fal",
    "scar l", "saiga", "dragunov", "barrett", "mossberg", "spas-12", "m1 garand",
    "sawn off", "double barrel", "raygun", "tommy", "uzi", "mp7", "mp5", "p90",
    "aug", "awp", "as val", "rpk", "usp 45", "m249", "pepper spray", "snowball launcher",
}

-- Все камни/гемы (ювелирка): эмоджи 💎
local GEM_WORDS = {
    "amethyst", "emerald", "ruby", "sapphire", "topaz", "diamond",
    "void gem", "dark matter gem", "pearl necklace", "gem", "crystal",
}

local function favoriteEmoji(name)
    local n = norm(name)
    local function has(s)
        return n:find(s, 1, true) ~= nil
    end
    if has("scythe") then return "⛏️" end
    if has("candy cane") then return "🍭" end
    if has("balloon") then return "🎈" end
    if has("kunai") then return "🗡️" end
    if has("umbrella") then return "☂️" end
    if has("rose") then return "🌹" end
    if has("suitcase nuke") or has("nuke") then return "☢️" end
    if has("airdrop") or has("airstrike") or has("santa signal") or has("signal") then return "🧨" end
    if has("money printer") then return "🖨️" end
    if has("crown") then return "👑" end
    if has("cup") then return "🍷" end
    if has("treasure map") then return "🗺️" end
    if has("keycard") then return "💳" end
    if has("rollie") then return "💍" end
    if has("watch") and not has("night vision") then return "⌚" end
    if has("key") then return "🔑" end
    -- оружие проверяем до гемов, чтобы «Diamond Glock» был 🔫, а не 💎
    if GUN_NAMES[n] then return "🔫" end
    for _, g in ipairs(GUN_WORDS) do
        if has(g) then return "🔫" end
    end
    for _, g in ipairs(GEM_WORDS) do
        if has(g) then return "💎" end
    end
    if has("ring") then return "💍" end
    return "❔"
end

local webhookBusy = false
local webhookPending = nil

local function dispatchWebhook(content)
    if not cfg.webhook then return end
    if not notifyUrlReady() then return end
    if webhookBusy then
        webhookPending = content
        return
    end
    webhookBusy = true
    task.spawn(function()
        local HttpService = game:GetService("HttpService")
        local function send(msg)
            local payload = { content = msg }
            if cfg.notifySecret and cfg.notifySecret ~= "" then
                payload.secret = cfg.notifySecret
            end
            local body = HttpService:JSONEncode(payload)
            local reqFn = request or http_request or syn_request
            if type(reqFn) == "function" then
                local ok, res = pcall(function()
                    return reqFn({
                        Url = cfg.webhookUrl, Method = "POST",
                        Headers = { ["Content-Type"] = "application/json" },
                        Body = body,
                    })
                end)
                if ok and res and (res.StatusCode == 200 or res.StatusCode == 204) then
                    return
                end
                warn("[ohio] webhook request fail: " .. tostring(res and res.StatusCode or res))
                return
            end
            local ok, err = pcall(function()
                HttpService:PostAsync(cfg.webhookUrl, body, Enum.HttpContentType.ApplicationJson)
            end)
            if not ok then
                warn("[ohio] webhook: " .. tostring(err))
            end
        end
        send(content)
        task.wait(1)
        while webhookPending do
            local pending = webhookPending
            webhookPending = nil
            send(pending)
            task.wait(1)
        end
        webhookBusy = false
    end)
end

local function notifyFavoritePickup(itemName)
    if not cfg.webhook then return end
    local farmType = hopMode and "serverhop" or "default"
    local content = string.format(
        "🚨 %s detected! %s\n======================\n👤 Player: %s\n⌛ Time: <t:%d:R>\n🆔 JobID: %s\n🔄 Farm type: %s",
        tostring(itemName), favoriteEmoji(itemName), LP.Name, os.time(), game.JobId, farmType
    )
    dispatchWebhook(content)
end

local function favStep()
    local list = collectFavorites()
    table.sort(list, function(a, b)
        return (a.pos - playerPos()).Magnitude < (b.pos - playerPos()).Magnitude
    end)
    for _, entry in ipairs(list) do
        if (skipUntil[entry.model] or 0) <= os.clock() then
            if grabEntry(entry) then
                FS.stats.grabbed += 1
                notifyFavoritePickup(entry.name)
                if not Fluent.Unloaded then
                    Fluent:Notify({
                        Title = "Забрал",
                        Content = entry.name,
                        Duration = 1.5,
                    })
                end
            else
                skipUntil[entry.model] = os.clock() + 8
            end
            FS.favNext = os.clock() + math.max(0.1, cfg.interval)
            return
        end
    end
end

---------------------------------------------------------------------------
-- Авто-использование Component Box (логика игрового Consumable itemFunc)
---------------------------------------------------------------------------

local function useOneComponentBox()
    local guid
    for _, it in pairs(inv.items) do
        -- наземный Component Box даёт компонентный расходник (Electronics/Weapon Parts/…):
        -- именно consumableType="Component Box" объединяет их в «ящики»
        if (it.name == "Component Box" or it.consumableType == "Component Box") and it.guid then
            guid = it.guid
            break
        end
    end
    if not guid then return false end

    -- экипируем в руку: без этого сервер не засчитает использование
    pcall(function()
        inv.setEquipped(guid)
    end)
    task.wait(0.6)

    -- ЛКМ по центру экрана: CAS itemLMB (End) дёргает игровой itemFunc Component Box
    pcall(function()
        local VIM = game:GetService("VirtualInputManager")
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
        local x, y = vp.X / 2, vp.Y / 2
        VIM:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait(0.08)
        VIM:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
    task.wait(0.6)

    -- если клик не дошёл (окно не в фокусе) — сервер уже видит экипировку, добьём прямым вызовом
    if inv.items[guid] then
        pcall(function()
            Signal.FireServer("useConsumable", guid)
        end)
        task.wait(0.25)
        pcall(function()
            Signal.FireServer("removeItem", guid)
        end)
        pcall(function()
            inv.remove(guid)
        end)
        pcall(function()
            inv.unequipAll()
        end)
    end
    print("[ohio] Component Box экипирован и использован (ЛКМ)")
    return true
end

---------------------------------------------------------------------------
-- Планировщик: приоритеты здоровье -> банк -> сейфы -> деньги -> боксы -> избранное
---------------------------------------------------------------------------

local CYCLES = {
    { name = "bank", key = "farmBank", check = bankAvailable, step = bankStep },
    { name = "safe", key = "farmSafe", check = safeAvailable, step = safeStep },
    { name = "money", key = "farmCash", check = moneyAvailable, step = moneyStep },
}

---------------------------------------------------------------------------
-- ServerHop: одноцикловый проход и прыжок на новый сервер
---------------------------------------------------------------------------

local hopBlacklist = {}

local function fetchHopCandidates()
    local out = {}
    local cursor = ""
    for _ = 1, 3 do
        local url = string.format(
            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
            game.PlaceId,
            cursor ~= "" and ("&cursor=" .. cursor) or ""
        )
        local ok, body = pcall(function()
            return game:HttpGet(url)
        end)
        if not ok or type(body) ~= "string" then break end
        local ok2, data = pcall(function()
            return game:GetService("HttpService"):JSONDecode(body)
        end)
        if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then break end
        for _, s in ipairs(data.data) do
            local id = s.id
            if type(id) == "string" and id ~= game.JobId
                and (tonumber(s.playing) or 0) < (tonumber(s.maxPlayers) or 0) then
                table.insert(out, id)
            end
        end
        cursor = data.nextPageCursor
        if type(cursor) ~= "string" or cursor == "" then break end
    end
    return out
end

local function pickHopServer(minAwayMinutes)
    local now = os.time()
    local awayMin = tonumber(minAwayMinutes) or tonumber(cfg.hopMinAway) or 10
    local minAway = math.max(0, awayMin) * 60
    for _, id in ipairs(fetchHopCandidates()) do
        local last = hopHistory[id]
        local black = hopBlacklist[id] or 0
        if os.clock() >= black and (not last or (now - last) >= minAway) then
            return id
        end
    end
    return nil
end

local function doServerHop()
    saveHopHistory()
    while not stopped and hopMode and getgenv().__OhioFarmEpoch == MY_EPOCH do
        local id = pickHopServer()
        if id then
            print("[ohio] hop -> " .. id)
            local ok, err = pcall(function()
                game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, id, LP)
            end)
            if ok then
                return true -- телепорт пошёл; на новом сервере скрипт стартует заново
            end
            warn("[ohio] hop fail: " .. tostring(err))
            hopBlacklist[id] = os.clock() + 300 -- не пробуем тот же сервер 5 минут
        end
        task.wait(math.max(5, cfg.hopRetry or 20))
    end
    return false
end

-- после хопа на новом сервере: настоящее движение WASD, пока не спадёт спавн-щит (ForceField)
local function hopWaitSpawnShield()
    local VIM = game:GetService("VirtualInputManager")
    local function key(code, down)
        pcall(function()
            VIM:SendKeyEvent(down, code, false, game)
        end)
    end
    local function releaseAll()
        key(Enum.KeyCode.W, false)
        key(Enum.KeyCode.A, false)
        key(Enum.KeyCode.S, false)
        key(Enum.KeyCode.D, false)
    end

    local seq = { Enum.KeyCode.W, Enum.KeyCode.S, Enum.KeyCode.A, Enum.KeyCode.D }
    local idx = 1
    local deadline = os.clock() + 30
    local announced = false
    while os.clock() < deadline do
        if stopped or not hopMode or getgenv().__OhioFarmEpoch ~= MY_EPOCH then
            releaseAll()
            return
        end
        local c = LP.Character
        local humC = c and c:FindFirstChildOfClass("Humanoid")
        if not (c and humC and humC.Health > 0) then
            task.wait(0.5)
            continue
        end
        if not c:FindFirstChildOfClass("ForceField") then
            releaseAll()
            return
        end
        if not announced then
            announced = true
            print("[ohio] hop: спавн-щит активен — двигаюсь на WASD до его снятия")
        end
        local code = seq[idx]
        idx = idx % #seq + 1
        key(code, true)
        task.wait(0.6)
        key(code, false)
        task.wait(0.1)
    end
    releaseAll()
end

local function hopDrainBank()
    local guard = 0
    while not stopped and bankAvailable() and guard < 300 do
        guard += 1
        if dead() then
            task.wait(1)
        elseif healthLow() then
            healthStep()
        else
            local ok, err = pcall(bankStep)
            if not ok then warn("[ohio] hop bank: " .. tostring(err)) end
        end
        task.wait(0.25)
    end
end

local function hopSafesPhase()
    -- бюджет попыток от числа сейфов на входе: новые сейфы после фазы не открываем
    local budget = (#safeCandidates() + 2) * 3
    local attempts = 0
    while attempts < budget and not stopped and safeAvailable() do
        attempts += 1
        if dead() then
            task.wait(1)
        elseif healthLow() then
            healthStep()
        else
            local ok, err = pcall(safeStep)
            if not ok then warn("[ohio] hop safe: " .. tostring(err)) end
        end
        task.wait(0.25)
    end
end

local function hopFavoritesPhase()
    if not cfg.autoFav then return end
    local target = math.max(0, cfg.hopFavSec or 13)
    local elapsed = 0
    while elapsed < target and not stopped and hopMode do
        if dead() then
            task.wait(1)
        elseif healthLow() then
            -- пауза таймера: лечимся, время избранного не идёт
            healthStep()
            task.wait(0.5)
        elseif cfg.farmBank and bankAvailable() then
            -- банк отрегенился: лутаем его, таймер избранного на паузе
            hopDrainBank()
        elseif cfg.autoUseBoxes and useOneComponentBox() then
            task.wait(0.25)
        else
            local t0 = os.clock()
            if favAvailable() then
                local ok, err = pcall(favStep)
                if not ok then warn("[ohio] hop fav: " .. tostring(err)) end
            else
                task.wait(0.5)
            end
            elapsed += os.clock() - t0
        end
    end
end

task.spawn(function()
    while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
        if not hopMode then
            task.wait(0.5)
            continue
        end
        saveHopHistory()
        hopWaitSpawnShield()
        print("[ohio] hop-цикл: банк")
        if cfg.farmBank then hopDrainBank() end
        -- сразу после 1 этапа: шаг назад на 1 стад
        do
            local c = LP.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            if r then
                local look = r.CFrame.LookVector
                local flat = Vector3.new(look.X, 0, look.Z)
                if flat.Magnitude > 0.1 then
                    flat = flat.Unit
                    TP.go(Vector3.new(r.Position.X - flat.X, r.Position.Y, r.Position.Z - flat.Z), { up = 0 })
                end
            end
        end
        print("[ohio] hop-цикл: сейфы")
        if cfg.farmSafe then hopSafesPhase() end
        print("[ohio] hop-цикл: избранное на " .. tostring(cfg.hopFavSec) .. " c")
        hopFavoritesPhase()
        print("[ohio] hop-цикл: прыжок на новый сервер")
        doServerHop()
        task.wait(2)
    end
end)

---------------------------------------------------------------------------
-- PlayerSpy: серверхоп по серверам и поиск заданных игроков
---------------------------------------------------------------------------

local function buildSpyLoaderLines()
    local names = {}
    for _, tg in ipairs(spyCfg.targets) do
        table.insert(names, string.format("%q", tg.name))
    end
    local url = spyCfg.webhookUrl or cfg.webhookUrl or ""
    local secret = spyCfg.notifySecret
    if secret == nil then secret = cfg.notifySecret or "" end
    return {
        "getgenv().__OhioPlayerSpyConfig = {",
        "  enabled = true, headless = true,",
        "  players = {" .. table.concat(names, ", ") .. "},",
        string.format("  intervalSeconds = %d, webhook = %s,",
            math.floor(tonumber(spyCfg.interval) or 10), tostring(spyCfg.webhook == true)),
        string.format("  minAwayMinutes = %d, retrySeconds = %d,",
            math.floor(tonumber(spyCfg.minAwayMinutes) or tonumber(cfg.hopMinAway) or 10),
            math.floor(tonumber(spyCfg.retrySeconds) or tonumber(cfg.hopRetry) or 20)),
        string.format("  webhookUrl = %q, notifySecret = %q,",
            tostring(url), tostring(secret)),
        "}",
        string.format("loadstring(game:HttpGet(%q))()", OHIO_LOADSTRING_URL),
    }
end

local function queueLoadstringOnTeleport(text)
    local fns, seen = {}, {}
    local function add(fn)
        if type(fn) == "function" and not seen[fn] then
            seen[fn] = true
            table.insert(fns, fn)
        end
    end
    pcall(function() add(queue_on_teleport) end)
    pcall(function() add(queueonteleport) end)
    pcall(function() add(getgenv().queue_on_teleport) end)
    pcall(function() add(getgenv().queueonteleport) end)
    pcall(function()
        if type(syn) == "table" then add(syn.queue_on_teleport) end
    end)
    for _, fn in ipairs(fns) do
        local ok = pcall(fn, text)
        if ok then return true end
    end
    return false
end

local function spyShouldRun()
    return spyMode and not spyStop and not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH
end

local function spyWaitCharacter(timeout)
    local deadline = os.clock() + (timeout or 20)
    while spyShouldRun() and os.clock() < deadline do
        local c = LP.Character
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        if c and hum and hum.Health > 0 then return true end
        task.wait(0.25)
    end
    return false
end

local function spyWebhookTarget()
    local url = spyCfg.webhookUrl or cfg.webhookUrl
    if type(url) ~= "string" or url == "" or url:find("YOUR-BOT-HOST", 1, true) then
        return nil
    end
    local secret = spyCfg.notifySecret
    if secret == nil then secret = cfg.notifySecret end
    return url, secret
end

local function spySendWebhook(plr)
    if not spyCfg.webhook then return false end
    local url, secret = spyWebhookTarget()
    if not url then
        warn("[ohio] spy webhook: URL не задан (Notify URL)")
        return false
    end
    local content = string.format(
        "💢 Target detected!\n======================\n👤 Bot UserName: %s\n🤡 Target UserName: %s\n🖥️ Target DisplayName: %s\n🎮Target RobloxProfile: [%s](https://www.roblox.com/users/%d/profile)\n⌛ Time: <t:%d:R>\n🆔 JobID: %s",
        plr.Name, LP.Name, plr.Name, plr.DisplayName, plr.Name, plr.UserId, os.time(), game.JobId
    )
    local reqFn = request or http_request or syn_request
    if type(reqFn) ~= "function" then
        warn("[ohio] spy webhook: request() недоступен")
        return false
    end
    local payload = { content = content }
    if type(secret) == "string" and secret ~= "" then
        payload.secret = secret
    end
    local body = game:GetService("HttpService"):JSONEncode(payload)
    local ok, res = pcall(function()
        return reqFn({
            Url = url, Method = "POST",
            Headers = { ["Content-Type"] = "application/json" },
            Body = body,
        })
    end)
    local code = ok and res and tonumber(res.StatusCode) or nil
    if code == 200 or code == 204 or (ok and res and res.Success == true and code == nil) then
        print("[ohio] spy webhook отправлен: " .. tostring(plr.Name) .. " (HTTP " .. tostring(code) .. ")")
        return true
    end
    warn("[ohio] spy webhook fail: HTTP " .. tostring(code) .. " " .. tostring(ok and (res and res.Body) or res))
    return false
end

local function spyHopNext()
    saveHopHistory()
    local retry = math.max(5, tonumber(spyCfg.retrySeconds) or tonumber(cfg.hopRetry) or 20)
    local minAway = tonumber(spyCfg.minAwayMinutes) or tonumber(cfg.hopMinAway) or 10
    while spyShouldRun() do
        local id = pickHopServer(minAway)
        if id then
            print("[ohio] spy hop -> " .. id)
            local queued = queueLoadstringOnTeleport(table.concat(buildSpyLoaderLines(), "\n"))
            if not queued then
                print("[ohio] spy: queue_on_teleport недоступен — на новом сервере запусти конфиг+лоадстринг вручную")
            end
            local ok, err = pcall(function()
                game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, id, LP)
            end)
            if ok then
                return true
            end
            warn("[ohio] spy hop fail: " .. tostring(err))
            hopBlacklist[id] = os.clock() + 300
        end
        task.wait(retry)
    end
    return false
end

if spyMode then
    task.spawn(function()
        if #spyCfg.targets == 0 then
            warn("[ohio] PlayerSpy: не указаны игроки (players)")
            return
        end
        local names = {}
        for _, tg in ipairs(spyCfg.targets) do table.insert(names, tg.name) end
        print("[ohio] PlayerSpy: старт | цели: " .. table.concat(names, "; ")
            .. " | интервал " .. tostring(spyCfg.interval) .. " c | webhook " .. tostring(spyCfg.webhook))

        -- ждём прогрузку игры, персонажа и интервал, чтобы список игроков успел заполниться
        local loadDeadline = os.clock() + 30
        while spyShouldRun() and os.clock() < loadDeadline and not game:IsLoaded() do
            task.wait(0.25)
        end
        if not spyShouldRun() then return end
        spyWaitCharacter(30)
        if not spyShouldRun() then return end

        local waitUntil = os.clock() + math.max(1, tonumber(spyCfg.interval) or 10)
        while spyShouldRun() and os.clock() < waitUntil do
            task.wait(0.25)
        end
        if not spyShouldRun() then return end

        local found, foundKeys = {}, {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP then
                local key = string.lower(plr.Name)
                for _, tg in ipairs(spyCfg.targets) do
                    if tg.key == key and not foundKeys[key] then
                        foundKeys[key] = true
                        table.insert(found, plr)
                        break
                    end
                end
            end
        end

        if #found > 0 then
            spyStop = true
            local namesFound = {}
            for _, plr in ipairs(found) do table.insert(namesFound, plr.Name) end
            print("[ohio] PlayerSpy: НАЙДЕНЫ " .. table.concat(namesFound, ", ")
                .. " | JobID=" .. game.JobId .. " — поиск остановлен")
            for i, plr in ipairs(found) do
                print(string.format("[ohio] PlayerSpy: %s detected! DisplayName=%s UserId=%d Profile=https://www.roblox.com/users/%d/profile",
                    plr.Name, plr.DisplayName, plr.UserId, plr.UserId))
                if spyCfg.webhook then
                    spySendWebhook(plr)
                    if i < #found then task.wait(1) end
                end
            end
            return
        end

        print("[ohio] PlayerSpy: заданных игроков нет — хоп на следующий сервер")
        spyHopNext()
    end)
end

task.spawn(function()
    print("[ohio] автофарм готов (вкл. — вкладка «АвтоФарм»)")
    while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
        local did = false
        local ok, err = pcall(function()
            if not cfg.farm or Fluent.Unloaded then return end
            if hopMode then return end -- в hop-режиме работает только hop-стейт-машина
            if dead() then
                task.wait(1)
                return
            end

            -- 0. здоровье — абсолютный приоритет
            if healthLow() then
                healthStep()
                did = true
                return
            end

            -- 1: юзать подобранные Component Box (сразу, чтобы не голодали за сейфами)
            if cfg.autoUseBoxes and useOneComponentBox() then
                did = true
                return
            end

            -- 2..4: банк -> сейфы -> деньги
            for _, cyc in ipairs(CYCLES) do
                if cfg[cyc.key] and cyc.check() then
                    cyc.step()
                    did = true
                    return
                end
            end

            -- 6: избранное
            if cfg.autoFav and favAvailable() then
                favStep()
                did = true
                return
            end

            -- бездействие: сначала докупаем TNT до 5, потом сидим на точке лечения
            -- (деньги / избранное / сейф / банк появятся — телепортнёмся туда,
            --  после выполнения вернёмся сюда же следующим тиком)
            if countOwned("TNT") < 5 and os.clock() >= (FS.tntIdleNext or 0) then
                FS.tntIdleNext = os.clock() + 60
                print("[ohio] бездействие: докупаю TNT до 5")
                Buyer.ensure("TNT", 5)
            elseif (playerPos() - HEAL_POS).Magnitude > 10 then
                TP.go(HEAL_POS, { up = 0 })
            end
        end)

        if not ok then
            warn("[ohio] ошибка цикла: " .. tostring(err))
            task.wait(1)
        end

        task.wait(did and 0.25 or 0.5)
    end
end)

-- при остановке вернуть промптам исходные настройки
onCleanup(function()
    local P = getgenv().__OhioInstantPrompts
    if P then
        P.active = false
        for prompt, dur in pairs(P.originals) do
            pcall(function()
                prompt.HoldDuration = dur
            end)
            P.originals[prompt] = nil
        end
        if P.origRange then
            for prompt, d in pairs(P.origRange) do
                pcall(function()
                    prompt.MaxActivationDistance = d
                end)
                P.origRange[prompt] = nil
            end
        end
        if P.origLos then
            for prompt, d in pairs(P.origLos) do
                pcall(function()
                    prompt.RequiresLineOfSight = d
                end)
                P.origLos[prompt] = nil
            end
        end
        for _, c in ipairs(P.conns) do
            pcall(function() c:Disconnect() end)
        end
        getgenv().__OhioInstantPrompts = nil
    end
end)

-- снапшот после загрузки конфига/лоадера, но до создания UI (тумблеры при создании
-- вызывают колбэки с дефолтами и перезаписывают cfg)
local cfgSnapshot = {}
for k, v in pairs(cfg) do
    cfgSnapshot[k] = v
end

---------------------------------------------------------------------------
-- UI: Пикапы
---------------------------------------------------------------------------

Tabs.Pickups:AddParagraph({
    Title = "Пикапы на земле",
    Content = "Список обновляется сам. Слева у каждой строки — Teleport.",
})

Tabs.Pickups:AddInput("PickupFilter", {
    Title = "Поиск",
    Description = "Фильтр по названию",
    Placeholder = "например: gold",
    Default = "",
    Finished = false,
    Callback = function(value)
        cfg.filter = tostring(value or "")
    end,
})

Tabs.Pickups:AddButton({
    Title = "Teleport к ближайшему",
    Description = "Прыжок к самому близкому пикапу",
    Callback = function()
        local list = collect()
        local pp = playerPos()
        local best, bestDist = nil, math.huge
        for _, entry in ipairs(list) do
            local d = (entry.pos - pp).Magnitude
            if d < bestDist then
                best, bestDist = entry, d
            end
        end
        if best then
            teleportTo(best.pos)
            Fluent:Notify({ Title = "Teleport", Content = best.name, Duration = 2 })
        else
            Fluent:Notify({ Title = "Teleport", Content = "Пикапов не найдено", Duration = 2 })
        end
    end,
})

---------------------------------------------------------------------------
-- UI: Избранное
---------------------------------------------------------------------------

local favPara = Tabs.Favorites:AddParagraph({
    Title = "Избранное",
    Content = string.format(L(
        "Следим за %d предметами — здесь только они. Интервал проверки — в «Настройках».",
        "Tracking %d items — only they are shown here. Check interval is in Settings."), #FAVORITES),
})
-- содержимое обновляется динамически (refreshCatalogHeader), не трогаем статичным переводом
table.remove(L10N.paragraphs)

Tabs.Favorites:AddToggle("AutoFav", {
    Title = "Авто-сбор избранного",
    Description = "Каждые N секунд искать и забирать (E)",
    Default = false,
    Callback = function(state)
        cfg.autoFav = state
        Fluent:Notify({
            Title = "Авто-сбор",
            Content = state and string.format(L("включён, проверка каждые %s c", "enabled, checking every %s s"), tostring(cfg.interval)) or tr("выключен"),
            Duration = 2,
        })
    end,
})

Tabs.Favorites:AddToggle("AutoFavTeleport", {
    Title = "Телепорт к предмету",
    Description = "Выкл. — собирать только то, что рядом",
    Default = true,
    Callback = function(state)
        cfg.autoTeleport = state
    end,
})

Tabs.Favorites:AddButton({
    Title = "Собрать сейчас",
    Description = "Один проход по избранному на земле",
    Callback = function()
        task.spawn(function()
            local list = favoritesOnGround()
            if #list == 0 then
                Fluent:Notify({ Title = "Избранное", Content = "На земле ничего нет", Duration = 2 })
                return
            end
            runPass(list)
        end)
    end,
})

---------------------------------------------------------------------------
-- UI: АвтоФарм
---------------------------------------------------------------------------

Tabs.AutoFarm:AddParagraph({
    Title = "АвтоФарм",
    Content = "Приоритеты: здоровье → банк → сейфы → деньги → избранное. Переключение циклов автоматическое, телепорты централизованы.",
})

-- живой статус (своим лейблом — обновляется каждую секунду)
local farmStatusFrame = Instance.new("Frame")
farmStatusFrame.Size = UDim2.new(1, 0, 0, 78)
farmStatusFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
farmStatusFrame.BackgroundTransparency = 0.93
farmStatusFrame.BorderSizePixel = 0
farmStatusFrame.LayoutOrder = 880
Instance.new("UICorner", farmStatusFrame).CornerRadius = UDim.new(0, 8)
farmStatusFrame.Parent = farmParent

local farmStatus = Instance.new("TextLabel")
farmStatus.BackgroundTransparency = 1
farmStatus.Size = UDim2.new(1, -16, 1, -8)
farmStatus.Position = UDim2.fromOffset(10, 4)
farmStatus.Font = Enum.Font.Gotham
farmStatus.TextSize = 12
farmStatus.TextColor3 = Color3.fromRGB(225, 225, 235)
farmStatus.TextXAlignment = Enum.TextXAlignment.Left
farmStatus.TextYAlignment = Enum.TextYAlignment.Top
farmStatus.TextWrapped = true
farmStatus.Text = L("АвтоФарм: выкл", "AutoFarm: off")
farmStatus.Parent = farmStatusFrame

Tabs.AutoFarm:AddToggle("FarmMaster", {
    Title = "АвтоФарм",
    Description = "Главный выключатель (все циклы)",
    Default = false,
    Callback = function(state)
        cfg.farm = state
        if state then
            -- при включении АвтоФарма сам включается тумблер избранного
            cfg.autoFav = true
            local favToggle = Options and Options.AutoFav
            if favToggle and favToggle.SetValue then
                pcall(function() favToggle:SetValue(true) end)
            end
        end
        Fluent:Notify({
            Title = "АвтоФарм",
            Content = state and "включён" or "выключен",
            Duration = 2,
        })
    end,
})

Tabs.AutoFarm:AddToggle("FarmBank", {
    Title = "Банк",
    Description = "Деньги, хранилище (TNT), лут",
    Default = true,
    Callback = function(state)
        cfg.farmBank = state
    end,
})

Tabs.AutoFarm:AddToggle("FarmSafe", {
    Title = "Сейфы и сундуки",
    Description = "Отмычки покупаются сами",
    Default = true,
    Callback = function(state)
        cfg.farmSafe = state
    end,
})

Tabs.AutoFarm:AddToggle("FarmCash", {
    Title = "Деньги с пола",
    Description = "Пачки дороже суммы ниже",
    Default = true,
    Callback = function(state)
        cfg.farmCash = state
    end,
})

Tabs.AutoFarm:AddSlider("MinCash", {
    Title = "Мин. сумма пачки",
    Description = "Собирать пачки дороже этой суммы ($)",
    Min = 0,
    Max = 10000,
    Default = 500,
    Rounding = 0,
    Callback = function(value)
        cfg.minCash = value
    end,
})

Tabs.AutoFarm:AddToggle("AutoUseBoxes", {
    Title = "Юзать Component Box",
    Description = "Сразу открывать подобранные ящики",
    Default = false,
    Callback = function(state)
        cfg.autoUseBoxes = state
    end,
})

Tabs.AutoFarm:AddSlider("FarmHP", {
    Title = "HP для лечения",
    Description = "Уходим лечиться при HP ниже порога",
    Min = 10,
    Max = 90,
    Default = 50,
    Rounding = 0,
    Callback = function(value)
        cfg.hpThreshold = value
    end,
})

Tabs.AutoFarm:AddButton({
    Title = "Сбросить исключения",
    Description = "Имена из «can't pick up any more» и недостижимые экземпляры",
    Callback = function()
        local n = 0
        for _ in pairs(FS.exceptions) do
            n += 1
        end
        table.clear(FS.exceptions)
        local m = 0
        if FS.skipFavForever then
            for _ in pairs(FS.skipFavForever) do
                m += 1
            end
            table.clear(FS.skipFavForever)
        end
        Fluent:Notify({
            Title = "АвтоФарм",
            Content = string.format(L("Сброшено: имён %d, экземпляров %d", "Reset: %d names, %d instances"), n, m),
            Duration = 2,
        })
    end,
})

task.spawn(function()
    while not stopped do
        task.wait(1)
        if Fluent.Unloaded then break end
        local s = FS.stats
        local exc = 0
        for _ in pairs(FS.exceptions) do
            exc += 1
        end
        local h = charHum()
        local phaseText = cfg.farm and (healthLow() and L("лечение", "healing") or (FS.bank.phase or "—")) or "—"
        farmStatus.Text = table.concat({
            cfg.farm and L("АвтоФарм: ВКЛ", "AutoFarm: ON") or L("АвтоФарм: выкл", "AutoFarm: off"),
            string.format(
                L(
                    "Забрано: %d | Сейфов: %d | Хранилищ: %d | Банк: %d | Покупок: %d | Пачек: %d",
                    "Grabbed: %d | Safes: %d | Vaults: %d | Bank: %d | Purchases: %d | Bundles: %d"
                ),
                s.grabbed, s.safes, s.vaults, s.cash, s.buys, s.money or 0
            ),
            string.format(
                L("Исключений: %d | HP: %s | фаза: %s", "Exceptions: %d | HP: %s | phase: %s"),
                exc,
                h and string.format("%.0f/%.0f", h.Health, h.MaxHealth) or "—",
                phaseText
            ),
        }, "\n")
    end
end)

---------------------------------------------------------------------------
-- UI: Телепорты
---------------------------------------------------------------------------

local function tpToInstance(inst, offset)
    if not inst then return false end
    local pos
    if inst:IsA("BasePart") then
        pos = inst.Position
    else
        pos = pivotPos(inst)
    end
    if not pos then return false end
    TP.go(pos, { offset = offset or 6, face = pos })
    return true
end

Tabs.Teleports:AddParagraph({
    Title = "Телепорты",
    Content = "Один клик — и ты у банка, ювелирки или дома (через центральный телепорт).",
})

Tabs.Teleports:AddButton({
    Title = "Банк",
    Description = "К хранилищу / кассе банка",
    Callback = function()
        local br = workspace:FindFirstChild("BankRobbery")
        local cash = br and br:FindFirstChild("BankCash")
        local main = cash and cash:FindFirstChild("Main")
        local door = br and br:FindFirstChild("VaultDoor")
        local walls = br and br:FindFirstChild("BankWalls")
        local target = main or door or walls or br
        if tpToInstance(target, 6) then
            Fluent:Notify({ Title = "Телепорт", Content = "Банк", Duration = 1.5 })
        else
            Fluent:Notify({ Title = "Телепорт", Content = "Банк не найден", Duration = 2 })
        end
    end,
})

Tabs.Teleports:AddButton({
    Title = "Ювелирный магазин",
    Description = "К двери ювелирки",
    Callback = function()
        local g = workspace:FindFirstChild("GemRobbery")
        local door = g and g:FindFirstChild("VaultDoor")
        if door and tpToInstance(door, 10) then
            Fluent:Notify({ Title = "Телепорт", Content = "Ювелирный магазин", Duration = 1.5 })
        elseif TP.go(GEM_THROW_POS, { up = 0 }) then
            Fluent:Notify({ Title = "Телепорт", Content = "Ювелирный магазин (точка внутри)", Duration = 1.5 })
        else
            Fluent:Notify({ Title = "Телепорт", Content = "Ювелирка не найдена", Duration = 2 })
        end
    end,
})

Tabs.Teleports:AddButton({
    Title = "Свой дом",
    Description = "К своему участку (Zone с owner = ты)",
    Callback = function()
        local plots = workspace:FindFirstChild("HousingPlots")
        local myZone
        if plots then
            for _, zone in ipairs(plots:GetChildren()) do
                if zone:GetAttribute("owner") == LP.UserId then
                    myZone = zone
                    break
                end
            end
        end
        local sign = myZone and myZone:FindFirstChild("Sign")
        local target = sign or myZone
        local pos
        if target then
            if target:IsA("BasePart") then
                pos = target.Position
            else
                pos = pivotPos(target)
                if not pos then
                    local part = target:FindFirstChildWhichIsA("BasePart", true)
                    pos = part and part.Position or nil
                end
            end
        end
        if pos then
            TP.go(pos, { offset = 6, face = pos })
            Fluent:Notify({ Title = "Телепорт", Content = L("Дом (", "Home (") .. (myZone and myZone.Name or "?") .. ")", Duration = 1.5 })
        else
            Fluent:Notify({ Title = "Телепорт", Content = "Свой участок не найден", Duration = 2 })
        end
    end,
})

---------------------------------------------------------------------------
-- UI: АвтоФарм ServerHop
---------------------------------------------------------------------------

local hopUi = {
    bank = cfg.farmBank,
    safes = cfg.farmSafe,
    money = cfg.farmCash,
    favorites = cfg.autoFav,
}

Tabs.ServerHop:AddParagraph({
    Title = "АвтоФарм ServerHop",
    Content = "Одноцикловый проход: банк → сейфы → избранное на N секунд (таймер на паузе при банке/низком HP) → хоп на сервер, которого не было ≥10 минут. Кнопка ниже копирует лоадстринг с GitHub + конфиг; на новом сервере интерфейс не включается.",
})

Tabs.ServerHop:AddToggle("HopBank", {
    Title = "Брать: банк",
    Description = "Вскрытие и деньги банка",
    Default = hopUi.bank,
    Callback = function(state)
        hopUi.bank = state
        cfg.farmBank = state
    end,
})

Tabs.ServerHop:AddToggle("HopSafe", {
    Title = "Брать: сейфы",
    Description = "Все сейфы на входе в фазу",
    Default = hopUi.safes,
    Callback = function(state)
        hopUi.safes = state
        cfg.farmSafe = state
    end,
})

Tabs.ServerHop:AddToggle("HopMoney", {
    Title = "Брать: деньги с пола",
    Description = "Пачки дороже «Мин. сумма пачки»",
    Default = hopUi.money,
    Callback = function(state)
        hopUi.money = state
        cfg.farmCash = state
    end,
})

Tabs.ServerHop:AddToggle("HopFavorites", {
    Title = "Брать: избранное",
    Description = "Предметы из галочек каталога",
    Default = hopUi.favorites,
    Callback = function(state)
        hopUi.favorites = state
        cfg.autoFav = state
    end,
})

Tabs.ServerHop:AddSlider("HopFavSec", {
    Title = "Время избранного (сек)",
    Description = "Активных секунд поиска перед хопом",
    Min = 5,
    Max = 120,
    Default = cfg.hopFavSec,
    Rounding = 0,
    Callback = function(value)
        cfg.hopFavSec = value
    end,
})

Tabs.ServerHop:AddSlider("HopMinAway", {
    Title = "Мин. отсутствие на сервере",
    Description = "Хоп только туда, где не был столько минут",
    Min = 0,
    Max = 60,
    Default = cfg.hopMinAway,
    Rounding = 0,
    Callback = function(value)
        cfg.hopMinAway = value
    end,
})

Tabs.ServerHop:AddSlider("HopRetry", {
    Title = "Пауза поиска сервера (сек)",
    Description = "Если подходящего сервера нет — ждать и повторять",
    Min = 10,
    Max = 300,
    Default = cfg.hopRetry,
    Rounding = 0,
    Callback = function(value)
        cfg.hopRetry = value
    end,
})

-- ЗАПОЛНИТЕ свой GitHub: raw-ссылка на ohio_pickups.luau (в репозитории)
local HOP_LOADSTRING_URL = "https://raw.githubusercontent.com/BapeHik721/scripts/refs/heads/main/ohio_pickups.luau"

local function buildHopCopyText()
    local items = {}
    for _, v in pairs(favSet) do
        table.insert(items, v)
    end
    table.sort(items, function(a, b) return string.lower(a) < string.lower(b) end)
    local itemStrs = {}
    for _, nm in ipairs(items) do
        table.insert(itemStrs, string.format("%q", nm))
    end
    local lines = {
        "getgenv().__OhioServerHopConfig = {",
        "  enabled = true, headless = true,",
        string.format(
            "  bank = %s, safes = %s, money = %s, favorites = %s, useBoxes = %s,",
            tostring(hopUi.bank == true), tostring(hopUi.safes == true),
            tostring(hopUi.money == true), tostring(hopUi.favorites == true), tostring(cfg.autoUseBoxes == true)
        ),
        string.format(
            "  favSeconds = %d, minAwayMinutes = %d, retrySeconds = %d,",
            math.floor(cfg.hopFavSec or 13), math.floor(cfg.hopMinAway or 10), math.floor(cfg.hopRetry or 20)
        ),
        "  items = {" .. table.concat(itemStrs, ", ") .. "},",
        "}",
        string.format("loadstring(game:HttpGet(%q))()", HOP_LOADSTRING_URL),
    }
    return table.concat(lines, "\n")
end

Tabs.ServerHop:AddButton({
    Title = "Скопировать настройки",
    Description = "Loadstring с GitHub + конфиг ниже — вставить на новом сервере",
    Callback = function()
        local text = buildHopCopyText()
        local ok = false
        pcall(function()
            if type(setclipboard) == "function" then
                setclipboard(text)
                ok = true
            end
        end)
        if not ok then
            pcall(function()
                writefile("ohio_hop_loader.luau", text)
            end)
            Fluent:Notify({ Title = "ServerHop", Content = "Буфер недоступен — конфиг в ohio_hop_loader.luau (workspace)", Duration = 3 })
        else
            Fluent:Notify({ Title = "ServerHop", Content = "Настройки скопированы в буфер", Duration = 2 })
        end
        print("[ohio] hop-конфиг (" .. #text .. " байт): " .. text:sub(1, 120) .. "…")
    end,
})

---------------------------------------------------------------------------
-- UI: ПвП / Игрок / ESP (пока пустые)
---------------------------------------------------------------------------

Tabs.PvP:AddParagraph({
    Title = "ПвП",
    Content = "Пусто — заполним позже.",
})

Tabs.Player:AddParagraph({
    Title = "Игрок",
    Content = "Пусто — заполним позже.",
})

Tabs.ESP:AddParagraph({
    Title = "ESP",
    Content = "Пусто — заполним позже.",
})

---------------------------------------------------------------------------
-- UI: Все предметы (каталог с чекбоксами и превью)
---------------------------------------------------------------------------

local catalogParent = Tabs.AllItems.Container
local catalogRows = {}
local catalogFilter = ""
local catalogTotal = 0

local function favEnabledCount()
    local n = 0
    for _ in pairs(favSet) do
        n += 1
    end
    return n
end

local catalogHeaderFrame, catalogHeaderText = makeHeader(900, tr("Загрузка каталога…"))
catalogHeaderFrame.Parent = catalogParent

local function refreshCatalogHeader()
    if catalogTotal > 0 then
        catalogHeaderText.Text = string.format(
            L("Всего: %d • включено в избранное: %d", "Total: %d • favorites enabled: %d"),
            catalogTotal, favEnabledCount()
        )
    else
        catalogHeaderText.Text = tr("Загрузка каталога…")
    end
    if favPara and favPara.SetContent then
        pcall(function() favPara:SetTitle(tr("Избранное")) end)
        pcall(function()
            favPara:SetContent(string.format(
                L(
                    "Следим за %d предметами — здесь только они. Интервал проверки — в «Настройках».",
                    "Tracking %d items — only they are shown here. Check interval is in Settings."
                ),
                favEnabledCount()
            ))
        end)
    end
end

addLangHook(refreshCatalogHeader)

local function applyCatalogFilter()
    for _, row in pairs(catalogRows) do
        row.frame.Visible = catalogFilter == ""
            or string.find(norm(row.item.name), catalogFilter, 1, true) ~= nil
    end
end

Tabs.AllItems:AddParagraph({
    Title = "Все предметы",
    Content = "Полный каталог игры. Галочка = предмет в избранном (подсветка, вкладка «Избранное», подбор автофармом).",
})

Tabs.AllItems:AddInput("CatalogFilter", {
    Title = "Поиск",
    Description = "Фильтр по названию",
    Placeholder = "например: glock",
    Default = "",
    Finished = false,
    Callback = function(value)
        catalogFilter = norm(tostring(value or ""))
        applyCatalogFilter()
    end,
})

local function makePreview(parent, displayModel)
    local function placeholder()
        local ph = Instance.new("TextLabel")
        ph.BackgroundTransparency = 1
        ph.Size = UDim2.fromOffset(30, 30)
        ph.Position = UDim2.fromOffset(36, 4)
        ph.Font = Enum.Font.GothamMedium
        ph.TextSize = 14
        ph.TextColor3 = Color3.fromRGB(120, 120, 130)
        ph.Text = "?"
        ph.Parent = parent
    end

    if not displayModel then
        placeholder()
        return
    end

    local ok = pcall(function()
        local vp = Instance.new("ViewportFrame")
        vp.Size = UDim2.fromOffset(30, 30)
        vp.Position = UDim2.fromOffset(36, 4)
        vp.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
        vp.BackgroundTransparency = 0.2
        vp.Ambient = Color3.fromRGB(180, 180, 190)
        vp.LightColor = Color3.fromRGB(255, 255, 255)
        vp.LightDirection = Vector3.new(-1, -1, -1)
        Instance.new("UICorner", vp).CornerRadius = UDim.new(0, 6)
        vp.Parent = parent

        local wm = Instance.new("WorldModel")
        wm.Parent = vp

        local clone = displayModel:Clone()
        for _, d in ipairs(clone:GetDescendants()) do
            if d:IsA("Script") or d:IsA("LocalScript") then
                d:Destroy()
            elseif d:IsA("BasePart") then
                d.CanCollide = false
                d.CanQuery = false
            end
        end
        clone.Parent = wm

        local cf, size = clone:GetBoundingBox()
        local cam = Instance.new("Camera")
        cam.FieldOfView = 50
        local dist = math.max(size.Magnitude * 1.4, 4)
        local dir = Vector3.new(1, 0.6, 1.4).Unit
        cam.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
        cam.Parent = vp
        vp.CurrentCamera = cam
    end)
    if not ok then
        placeholder()
    end
end

local function makeCatalogRow(item, displayModel, order)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 38)
    row.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    row.BackgroundTransparency = 0.94
    row.BorderSizePixel = 0
    row.LayoutOrder = order
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

    local nameLbl = Instance.new("TextLabel")
    nameLbl.BackgroundTransparency = 1
    nameLbl.Position = UDim2.fromOffset(72, 0)
    nameLbl.Size = UDim2.new(1, -170, 1, 0)
    nameLbl.Font = Enum.Font.Gotham
    nameLbl.TextSize = 13
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
    nameLbl.Text = item.name
    nameLbl.Parent = row

    local catLbl = Instance.new("TextLabel")
    catLbl.AnchorPoint = Vector2.new(1, 0)
    catLbl.Position = UDim2.new(1, -10, 0, 0)
    catLbl.Size = UDim2.fromOffset(96, 38)
    catLbl.BackgroundTransparency = 1
    catLbl.Font = Enum.Font.Gotham
    catLbl.TextSize = 11
    catLbl.TextColor3 = Color3.fromRGB(140, 140, 150)
    catLbl.TextXAlignment = Enum.TextXAlignment.Right
    catLbl.Text = item.category
    catLbl.Parent = row

    local check = Instance.new("TextButton")
    check.Size = UDim2.fromOffset(22, 22)
    check.Position = UDim2.fromOffset(8, 8)
    check.Font = Enum.Font.GothamMedium
    check.TextSize = 13
    check.TextColor3 = Color3.new(1, 1, 1)
    check.BorderSizePixel = 0
    check.AutoButtonColor = true
    check.Parent = row
    Instance.new("UICorner", check).CornerRadius = UDim.new(0, 6)

    local function paint()
        local on = favSet[item.key] ~= nil
        check.Text = on and "✓" or ""
        check.BackgroundColor3 = on and Color3.fromRGB(0, 170, 80) or Color3.fromRGB(70, 70, 80)
        nameLbl.TextColor3 = on and Color3.fromRGB(255, 200, 80) or Color3.fromRGB(190, 190, 200)
    end

    check.MouseButton1Click:Connect(function()
        if favSet[item.key] then
            favSet[item.key] = nil
            FS.userFavs[item.key] = nil
        else
            favSet[item.key] = item.name
            FS.userFavs[item.key] = item.name
        end
        paint()
        refreshCatalogHeader()
    end)

    makePreview(row, displayModel)
    row.Parent = catalogParent
    catalogRows[item.key] = { frame = row, item = item }
    paint()
end

task.spawn(function()
    local ok, err = pcall(function()
        local idx = rs.devv.shared.Indicies.v3items.bin
        -- превью-модельки берём из ReplicatedStorage.Models.Items (витрины — фолбэк)
        local dispMap = {}
        local rsItems = rs.Models and rs.Models:FindFirstChild("Items")
        if rsItems then
            for _, c in ipairs(rsItems:GetChildren()) do
                dispMap[norm(c.Name)] = c
            end
        end
        local ios = workspace:FindFirstChild("ItemsOnSale")
        if ios then
            for _, c in ipairs(ios:GetChildren()) do
                local key = norm(c.Name)
                if not dispMap[key] then
                    dispMap[key] = c
                end
            end
        end

        local items, seen = {}, {}
        for _, cat in ipairs(idx:GetChildren()) do
            for _, mod in ipairs(cat:GetChildren()) do
                local key = norm(mod.Name)
                if not seen[key] then
                    seen[key] = true
                    table.insert(items, { name = mod.Name, category = cat.Name, key = key })
                end
            end
        end
        -- избранное, которого нет в индексе предметов (скины пикапов и т.п.)
        for key, dispName in pairs(favSet) do
            if not seen[key] then
                seen[key] = true
                table.insert(items, { name = dispName, category = "Pickup", key = key })
            end
        end
        table.sort(items, function(a, b) return norm(a.name) < norm(b.name) end)

        catalogTotal = #items
        for i, item in ipairs(items) do
            if stopped then return end
            makeCatalogRow(item, dispMap[item.key], 1000 + i)
            if i % 15 == 0 then
                task.wait()
            end
        end
        refreshCatalogHeader()
        applyCatalogFilter()
        print("[ohio] каталог предметов: " .. #items)
    end)
    if not ok then
        warn("[ohio] каталог: " .. tostring(err))
    end
end)

---------------------------------------------------------------------------
-- UI: Сервертаргет / ПлеерСпайп
---------------------------------------------------------------------------

Tabs.PlayerSpy:AddParagraph({
    Title = "ПлеерСпайп",
    Content = "Хоп по серверам и проверка игроков из списка. Если никого из указанных нет — следующий сервер. Если найден хотя бы один (при 2+ указанных — даже если остальных нет) — поиск останавливается, статус пишется в консоль и отправляется в вебхук (если включено).",
})

Tabs.PlayerSpy:AddInput("SpyPlayers", {
    Title = "Имена игроков",
    Description = "Ники через ; (например: a; b)",
    Placeholder = "ник1; ник2",
    Default = cfg.spyPlayers,
    Finished = true,
    Callback = function(value)
        cfg.spyPlayers = tostring(value or "")
    end,
})

Tabs.PlayerSpy:AddSlider("SpyInterval", {
    Title = "Интервал между серверхопами (сек)",
    Description = "Пауза на сервере перед проверкой игроков и хопом",
    Min = 1,
    Max = 120,
    Default = cfg.spyInterval,
    Rounding = 0,
    Callback = function(value)
        cfg.spyInterval = value
    end,
})

Tabs.PlayerSpy:AddToggle("SpyWebhook", {
    Title = "Уведомлять на вебхук",
    Description = "Отправлять сообщение в Discord при обнаружении игрока",
    Default = cfg.spyWebhook,
    Callback = function(state)
        cfg.spyWebhook = state
    end,
})

Tabs.PlayerSpy:AddButton({
    Title = "Скопировать лоадстринг",
    Description = "Конфиг + loadstring с GitHub — вставить в executor",
    Callback = function()
        local targets = parseSpyNames(cfg.spyPlayers or "")
        if #targets == 0 then
            Fluent:Notify({ Title = "ПлеерСпайп", Content = tr("Впиши хотя бы одного игрока"), Duration = 2 })
            return
        end
        local names = {}
        for _, tg in ipairs(targets) do
            table.insert(names, string.format("%q", tg.name))
        end
        local lines = {
            "getgenv().__OhioPlayerSpyConfig = {",
            "  enabled = true, headless = true,",
            "  players = {" .. table.concat(names, ", ") .. "},",
            string.format("  intervalSeconds = %d, webhook = %s,",
                math.floor(tonumber(cfg.spyInterval) or 10), tostring(cfg.spyWebhook == true)),
            string.format("  minAwayMinutes = %d, retrySeconds = %d,",
                math.floor(tonumber(cfg.hopMinAway) or 10), math.floor(tonumber(cfg.hopRetry) or 20)),
            string.format("  webhookUrl = %q, notifySecret = %q,",
                tostring(cfg.webhookUrl or ""), tostring(cfg.notifySecret or "")),
            "}",
            string.format("loadstring(game:HttpGet(%q))()", OHIO_LOADSTRING_URL),
        }
        local text = table.concat(lines, "\n")
        local ok = false
        pcall(function()
            if type(setclipboard) == "function" then
                setclipboard(text)
                ok = true
            end
        end)
        if not ok then
            pcall(function()
                writefile("ohio_spy_loader.luau", text)
            end)
            Fluent:Notify({
                Title = "ПлеерСпайп",
                Content = tr("Буфер недоступен — конфиг в ohio_spy_loader.luau (workspace)"),
                Duration = 3,
            })
        else
            Fluent:Notify({
                Title = "ПлеерСпайп",
                Content = tr("Лоадстринг скопирован в буфер"),
                Duration = 2,
            })
        end
        print("[ohio] spy-конфиг (" .. #text .. " байт): " .. text:sub(1, 120) .. "…")
    end,
})

---------------------------------------------------------------------------
-- UI: Настройки
---------------------------------------------------------------------------

Tabs.Settings:AddDropdown("Language", {
    Title = "Язык",
    Description = "Язык интерфейса",
    Options = { "Русский", "English" },
    Default = (cfg.lang == "en") and "English" or "Русский",
    Callback = function(v)
        local nl = (v == "English") and "en" or "ru"
        if nl == cfg.lang then return end
        cfg.lang = nl
        LOC.lang = nl
        applyLanguage()
        pcall(function() saveOhioConfig(true) end)
    end,
})

Tabs.Settings:AddToggle("ShowWorld", {
    Title = "Названия в мире",
    Description = "Подписи над пикапами",
    Default = true,
    Callback = function(state)
        cfg.world = state
        if not state then
            for model, entry in pairs(labels) do
                pcall(function() entry.gui:Destroy() end)
                labels[model] = nil
            end
        end
    end,
})

Tabs.Settings:AddToggle("ShowCash", {
    Title = "Денежные пачки",
    Description = "Показывать CashBundle в списке",
    Default = true,
    Callback = function(state)
        cfg.cash = state
    end,
})

Tabs.Settings:AddToggle("SortDistance", {
    Title = "Сортировать по дистанции",
    Description = "Ближайшие сверху",
    Default = true,
    Callback = function(state)
        cfg.sort = state
    end,
})

Tabs.Settings:AddSlider("MaxDist", {
    Title = "Дистанция подписей",
    Description = "0 — показывать всегда",
    Min = 0,
    Max = 1000,
    Default = 250,
    Rounding = 0,
    Callback = function(value)
        cfg.maxDist = value
        for _, entry in pairs(labels) do
            entry.gui.MaxDistance = value > 0 and value or 100000
        end
    end,
})

local function updateAutoFavDesc(v)
    local toggle = Options and Options.AutoFav
    if toggle and toggle.SetDesc then
        toggle:SetDesc(string.format(L("Каждые %s c искать и забирать (E)", "Search and grab every %s s (E)"), tostring(v)))
    end
end

Tabs.Settings:AddSlider("FavInterval", {
    Title = "Интервал авто-сбора",
    Description = "Секунд между проверками избранного",
    Min = 0.25,
    Max = 15,
    Default = 1,
    Rounding = 2,
    Callback = function(value)
        cfg.interval = value
        updateAutoFavDesc(value)
    end,
})

addLangHook(function()
    updateAutoFavDesc(cfg.interval or 1)
end)

---------------------------------------------------------------------------
-- Настройки: интерфейс, клавиша меню, сброс конфига
---------------------------------------------------------------------------

Tabs.Settings:AddToggle("WebhookEnabled", {
    Title = "Вебхук о подборе избранного",
    Description = "Discord-сообщение при успешном подборе",
    Default = cfg.webhook,
    Callback = function(state)
        cfg.webhook = state
    end,
})

Tabs.Settings:AddInput("WebhookUrl", {
    Title = "Notify URL",
    Description = "Адрес бота (https://хост/notify) или Discord webhook",
    Placeholder = "https://YOUR-BOT-HOST/notify",
    Default = cfg.webhookUrl,
    Finished = true,
    Callback = function(value)
        cfg.webhookUrl = tostring(value or "")
    end,
})

Tabs.Settings:AddInput("NotifySecret", {
    Title = "Notify secret",
    Description = "Общий секрет с ботом (пусто — без проверки)",
    Placeholder = "secret",
    Default = cfg.notifySecret,
    Finished = true,
    Callback = function(value)
        cfg.notifySecret = tostring(value or "")
    end,
})

Tabs.Settings:AddButton({
    Title = "Сбросить конфиг",
    Description = "Все настройки и избранное — к значениям по умолчанию",
    Callback = function()
        cfg.world = true
        cfg.cash = true
        cfg.sort = true
        cfg.maxDist = 250
        cfg.filter = ""
        cfg.autoFav = false
        cfg.autoTeleport = true
        cfg.interval = 1
        cfg.farmBank = true
        cfg.farmSafe = true
        cfg.farmCash = true
        cfg.minCash = 500
        cfg.autoUseBoxes = false
        cfg.hopFavSec = 13
        cfg.hopMinAway = 10
        cfg.hopRetry = 20
        cfg.hpThreshold = 50
        cfg.spyPlayers = ""
        cfg.spyInterval = 10
        cfg.spyWebhook = true
        cfg.lang = "ru"
        LOC.lang = "ru"

        table.clear(favSet)
        for _, nm in ipairs(FAVORITES) do
            favSet[norm(nm)] = nm
        end
        table.clear(FS.userFavs)
        for k, v in pairs(favSet) do
            FS.userFavs[k] = v
        end
        table.clear(FS.exceptions)

        local function syncReset(key, val)
            local o = Options and Options[key]
            if o and o.SetValue then
                pcall(function() o:SetValue(val) end)
            end
        end
        syncReset("ShowWorld", true)
        syncReset("ShowCash", true)
        syncReset("SortDistance", true)
        syncReset("AutoFav", false)
        syncReset("AutoFavTeleport", true)
        syncReset("FarmBank", true)
        syncReset("FarmSafe", true)
        syncReset("FarmCash", true)
        syncReset("AutoUseBoxes", false)
        syncReset("HopBank", true)
        syncReset("HopSafe", true)
        syncReset("HopMoney", true)
        syncReset("MaxDist", 250)
        syncReset("FavInterval", 1)
        syncReset("MinCash", 500)
        syncReset("FarmHP", 50)
        syncReset("HopFavSec", 13)
        syncReset("HopMinAway", 10)
        syncReset("HopRetry", 20)
        syncReset("SpyPlayers", "")
        syncReset("SpyInterval", 10)
        syncReset("SpyWebhook", true)
        syncReset("Language", "Русский")
        applyLanguage()

        pcall(function() saveOhioConfig(true) end)
        Fluent:Notify({ Title = "Настройки", Content = "Конфиг сброшен к дефолту. Перезапусти скрипт для полного применения.", Duration = 3 })
    end,
})

Tabs.Settings:AddButton({
    Title = "Сохранить конфиг",
    Description = "В ohio_config.json (workspace)",
    Callback = function()
        pcall(function() saveOhioConfig(true) end)
        Fluent:Notify({ Title = "Настройки", Content = "Конфиг сохранён", Duration = 2 })
    end,
})

Tabs.Settings:AddButton({
    Title = "Загрузить конфиг",
    Description = "Из ohio_config.json (workspace)",
    Callback = function()
        loadOhioConfig()
        local function syncLoad(key, val)
            local o = Options and Options[key]
            if o and o.SetValue then
                pcall(function() o:SetValue(val) end)
            end
        end
        syncLoad("ShowWorld", cfg.world)
        syncLoad("ShowCash", cfg.cash)
        syncLoad("SortDistance", cfg.sort)
        syncLoad("AutoFav", cfg.autoFav)
        syncLoad("AutoFavTeleport", cfg.autoTeleport)
        syncLoad("FarmBank", cfg.farmBank)
        syncLoad("FarmSafe", cfg.farmSafe)
        syncLoad("FarmCash", cfg.farmCash)
        syncLoad("AutoUseBoxes", cfg.autoUseBoxes)
        syncLoad("HopBank", cfg.farmBank)
        syncLoad("HopSafe", cfg.farmSafe)
        syncLoad("HopMoney", cfg.farmCash)
        syncLoad("MaxDist", cfg.maxDist)
        syncLoad("FavInterval", cfg.interval)
        syncLoad("MinCash", cfg.minCash)
        syncLoad("FarmHP", cfg.hpThreshold)
        syncLoad("HopFavSec", cfg.hopFavSec)
        syncLoad("HopMinAway", cfg.hopMinAway)
        syncLoad("HopRetry", cfg.hopRetry)
        syncLoad("SpyPlayers", cfg.spyPlayers)
        syncLoad("SpyInterval", cfg.spyInterval)
        syncLoad("SpyWebhook", cfg.spyWebhook)
        syncLoad("WebhookEnabled", cfg.webhook)
        syncLoad("WebhookUrl", cfg.webhookUrl)
        syncLoad("NotifySecret", cfg.notifySecret)
        syncLoad("Language", (cfg.lang == "en") and "English" or "Русский")
        applyLanguage()
        Fluent:Notify({ Title = "Настройки", Content = "Конфиг загружен. Перезапусти скрипт для полного применения каталога.", Duration = 3 })
    end,
})

---------------------------------------------------------------------------
-- Синхронизация UI со значениями из конфига (если загружен)
---------------------------------------------------------------------------

do
    local src = cfgSnapshot or cfg
    local function syncOpt(key, val)
        local o = Options and Options[key]
        if o and o.SetValue then
            pcall(function() o:SetValue(val) end)
        end
    end
    syncOpt("ShowWorld", src.world)
    syncOpt("ShowCash", src.cash)
    syncOpt("SortDistance", src.sort)
    syncOpt("AutoFavTeleport", src.autoTeleport)
    syncOpt("FarmBank", src.farmBank)
    syncOpt("FarmSafe", src.farmSafe)
    syncOpt("FarmCash", src.farmCash)
    syncOpt("AutoUseBoxes", src.autoUseBoxes)
    syncOpt("HopBank", src.farmBank)
    syncOpt("HopSafe", src.farmSafe)
    syncOpt("HopMoney", src.farmCash)
    syncOpt("MaxDist", src.maxDist)
    syncOpt("FavInterval", src.interval)
    syncOpt("MinCash", src.minCash)
    syncOpt("FarmHP", src.hpThreshold)
    syncOpt("HopFavSec", src.hopFavSec)
    syncOpt("HopMinAway", src.hopMinAway)
    syncOpt("HopRetry", src.hopRetry)
    syncOpt("SpyPlayers", src.spyPlayers)
    syncOpt("SpyInterval", src.spyInterval)
    syncOpt("SpyWebhook", src.spyWebhook)
    syncOpt("WebhookEnabled", src.webhook)
    syncOpt("WebhookUrl", src.webhookUrl)
    syncOpt("NotifySecret", src.notifySecret)
    syncOpt("Language", (src.lang == "en") and "English" or "Русский")
end

---------------------------------------------------------------------------
-- цикл обновления
---------------------------------------------------------------------------

refresh()

local acc = 0
local conn
conn = RunService.Heartbeat:Connect(function(dt)
    if Fluent.Unloaded then
        conn:Disconnect()
        for model, entry in pairs(labels) do
            pcall(function() entry.gui:Destroy() end)
            labels[model] = nil
        end
        return
    end

    acc += dt
    if acc < 0.4 then return end
    acc = 0
    refresh()
end)

onCleanup(function()
    conn:Disconnect()
    for model, entry in pairs(labels) do
        pcall(function() entry.gui:Destroy() end)
        labels[model] = nil
    end
end)

onCleanup(function()
    pcall(function() Fluent:Destroy() end)
end)

applyLanguage()
Window:SelectTab(1)

Fluent:Notify({
    Title = "Ohio · Пикапы + АвтоФарм",
    Content = "Монолит загружен. АвтоФарм — вкладка «АвтоФарм».",
    Duration = 5,
})

