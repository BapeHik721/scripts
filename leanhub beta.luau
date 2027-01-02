-- LeanHub (Ohio). | Pickup names + teleport + favorites + AutoFarm
-- (банк / сейфы / избранное / система здоровья) + модуль покупок.
-- Настоящее имя пикапа берётся из атрибута itemName.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LP = Players.LocalPlayer

-- Auto Execute в Real запускает скрипт сразу после входа в игровую сессию:
-- Players.LocalPlayer и workspace.Game в этот момент могут быть ещё nil.
-- Ждём оба, иначе LP остаётся nil и скрипт падает на инициализации (без функций).
if not LP or not workspace:FindFirstChild("Game") then
    local bootDeadline = os.clock() + 60
    while (not LP or not workspace:FindFirstChild("Game")) and os.clock() < bootDeadline do
        task.wait(0.25)
        LP = LP or Players.LocalPlayer
    end
    if not LP then
        warn("[LeanHub] LocalPlayer не появился — запуск прерван")
        return
    end
    if not workspace:FindFirstChild("Game") then
        warn("[LeanHub] нет workspace.Game — это не та игра?")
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
    end
    P.originals = type(P.originals) == "table" and P.originals or setmetatable({}, { __mode = "k" })
    P.origRange = type(P.origRange) == "table" and P.origRange or setmetatable({}, { __mode = "k" })
    P.origLos = type(P.origLos) == "table" and P.origLos or setmetatable({}, { __mode = "k" })
    if type(P.conns) == "table" then
        for _, c in ipairs(P.conns) do
            pcall(function() c:Disconnect() end)
        end
    end
    P.conns = {}

    local function updatePrompt(prompt)
        if P.active then
            if P.originals[prompt] == nil then
                P.originals[prompt] = prompt.HoldDuration
            end
            -- ВАЖНО: HoldDuration не зануляем — сервер проверяет реальное время
            -- удержания; возвращаем исходное значение (в т.ч. после старого патча).
            if P.originals[prompt] ~= nil then
                prompt.HoldDuration = P.originals[prompt]
            end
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
        print("[LeanHub] Prompt range + 20 studs через стены: ON (HoldDuration сохранён)")
    end

    P.active = true
    table.insert(P.conns, workspace.DescendantAdded:Connect(function(v)
        if v:IsA("ProximityPrompt") and P.active then
            task.defer(pcall, updatePrompt, v)
        end
    end))

    -- первичный скан в фоне, чтобы не задерживать загрузку меню
    task.spawn(P.applyAll)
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
local OHIO_LOADSTRING_URL = "https://raw.githubusercontent.com/BapeHik721/scripts/refs/heads/main/leanhub%20beta.luau"

---------------------------------------------------------------------------
-- Локализация (русский / английский)
---------------------------------------------------------------------------

local LOC = { lang = "en" }

-- словарь: русская строка (ключ) -> английский перевод
local EN = {
    -- окно / вкладки / секции
    ["LeanHub"] = "LeanHub",
    ["Пикапы · АвтоФарм"] = "Pickups · AutoFarm",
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
    ["Квесты"] = "Quests",
    ["Christmas Event"] = "Christmas Event",
    ["Активные квесты из меню Christmas Event: название, прогресс, награда и статус (готово к получению / таймер). Читаются из атрибутов игрока Q1–Q3 и определений christmasQuests, обновляются автоматически."] = "Active quests from the Christmas Event menu: title, progress, reward and status (claimable / timer). Read from player attributes Q1–Q3 and christmasQuests definitions, updated automatically.",
    ["Core"] = "Core",
    ["IxaHub Core"] = "IxaHub Core",
    ["Включить IxaHub Core"] = "Enable IxaHub Core",
    ["Встроенное ядро IxaHub (по умолчанию включено)"] = "Built-in IxaHub core (enabled by default)",
    ["Ядро IxaHub интегрировано в скрипт. Управление — тумблером ниже."] = "IxaHub core is integrated into the script. Controlled by the toggle below.",
    ["Рождественский режим"] = "Christmas mode",
    ["Автовыполнение активных квестов Christmas Event"] = "Auto-complete active Christmas Event quests",
    ["Мин. печеньки"] = "Min. gingerbread",
    ["С какого количества печенек собирать их на полу (🍪)"] = "From what amount of gingerbread to collect them from the floor (🍪)",
    ["Забрать награды за выполненные квесты Christmas Event"] = "Claim rewards for completed Christmas Event quests",
    ["Нет выполненных квестов для сбора"] = "No completed quests to collect",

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
    ["Сундуки"] = "Chests",
    ["Только сундуки (LargeChest/SmallChest); сейфы отключены"] = "Chests only (LargeChest/SmallChest); safes are disabled",
    ["Авто-покупка Gem Cabinet"] = "Auto-buy Gem Cabinet",
    ["Покупать Gem Cabinet при накоплении $ и ставить дома (как Santa Hat)"] = "Buy Gem Cabinet as money accumulates and place it at home (like Santa Hat)",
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
    ["Разные серверы (реестр)"] = "Separate servers (registry)",
    ["Клиенты LeanHub записывают свой сервер в общий реестр workspace и автоматически уходят на свободный сервер, если оказались на одном сервере с другим клиентом"] = "LeanHub clients record their server in the shared workspace registry and automatically hop to a free server if they land on the same server as another client",
    ["Не фармить, если аккаунты фермы в друзьях"] = "Don't farm if farm accounts are friends",
    ["Проверяет друзей (GetFriendsAsync). Если другой аккаунт LeanHub у тебя в друзьях — AutoFarm/ServerHop останавливается и пишется предупреждение в лог, пока дружбу не удалят в Roblox"] = "Checks friends (GetFriendsAsync). If another LeanHub account is your friend, AutoFarm/ServerHop pauses and logs a warning until you unfriend them in Roblox",
    ["Проверить друзей фермы"] = "Check farm friends",
    ["Проверить, есть ли среди друзей другие аккаунты LeanHub (результат в логе и уведомлении)"] = "Check whether other LeanHub accounts are among your friends (result in log and notification)",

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
    ["Дилер (Black Market)"] = "Dealer (Black Market)",
    ["К NPC-дилеру скупщика под картой"] = "To the Black Market dealer NPC under the map",
    ["Дилер не найден"] = "Dealer not found",

    -- Legit / MapInfo
    ["Легитные функции: информация на игровой карте — избранные предметы и все игроки сервера."] = "Legit features: in-game map info — favorite items and all server players.",
    ["Избранное на карте"] = "Favorites on map",
    ["Показывать иконки/модели избранных предметов на игровой карте в их точках"] = "Show icons/models of favorite items on the in-game map at their positions",
    ["Игроки на карте (Players)"] = "Players on map (Players)",
    ["Кнопка Players рядом с Friends / Clan / Locations — показывает всех игроков сервера"] = "Players button next to Friends / Clan / Locations — shows all server players",

    -- ServerHop
    ["Одноцикловый проход: банк → сейфы → избранное на N секунд (таймер на паузе при банке/низком HP) → хоп на сервер, которого не было ≥10 минут. Кнопка ниже копирует лоадстринг с GitHub + конфиг; на новом сервере интерфейс не включается."] = "Single-cycle pass: bank → safes → favorites for N seconds (timer pauses while banking/low HP) → hop to a server not visited for ≥10 minutes. The button below copies the GitHub loadstring + config; the UI is not loaded on the new server.",
    ["Брать: банк"] = "Take: bank",
    ["Вскрытие и деньги банка"] = "Vault cracking and bank money",
    ["Брать: сундуки"] = "Take: chests",
    ["Сундуки на входе в фазу"] = "Chests present at phase start",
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
    ["Только избранное в подписях"] = "Favorites only in world labels",
    ["Подписи в мире только над избранными предметами"] = "Show world labels only above favorite items",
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
    ["Скрипт загружен."] = "Loaded.",

    -- ServerHop Christmas
    ["Одноцикловый проход: банк → сейфы → избранное на N секунд → Christmas-режим (если включён) → хоп на сервер, которого не было ≥10 минут. Кнопка ниже копирует лоадстринг с GitHub + конфиг; на новом сервере интерфейс не включается."] = "Single-cycle pass: bank → safes → favorites for N seconds → Christmas mode (if enabled) → hop to a server not visited for ≥10 minutes. The button below copies the GitHub loadstring + config; the UI is not loaded on the new server.",
    ["Ломать подарки, выполнять квесты Christmas Event и собирать награды на каждом сервере"] = "Break presents, complete Christmas Event quests and collect rewards on each server",
    ["Время Christmas (сек)"] = "Christmas time (sec)",
    ["Сколько максимум секунд в проходе выполнять Christmas-действия"] = "Max seconds per pass to perform Christmas actions",
    ["Выход при встрече админа"] = "Exit on staff encounter",
    ["Если в игре есть игрок из стаффа группы — отправить вебхук и выйти из игры"] = "If a group staff member is in the server — send a webhook and leave the game",
    ["ServerHop вместо выхода"] = "ServerHop instead of leaving",
    ["При встрече со стаффом не выходить из игры, а отправить вебхук и перейти на другой сервер (ServerHop)"] = "When meeting staff, do not leave the game — send a webhook and hop to another server (ServerHop)",
    ["Вебхук для тредов (только Discord)"] = "Thread webhook (Discord only)",
    ["Покупка Gem Cabinet"] = "Buy Gem Cabinet",
    ["К витрине Gem Cabinet в магазине мебели (FurnitureOnSale)"] = "To the Gem Cabinet display in the furniture store (FurnitureOnSale)",
    ["Gem Cabinet не найден"] = "Gem Cabinet not found",
    ["Минимальное потребление ресурсов"] = "Minimum resource usage",
    ["Отключает 3D-прорисовку, убирает текстуры/тени/эффекты/постобработку, FPS до 15 и минимальное качество — меньше CPU/GPU/RAM"] = "Disables 3D rendering, removes textures/shadows/effects/post-processing, caps FPS at 15 and sets minimum quality — less CPU/GPU/RAM",
    ["Оставляет картинку, но делает её мыльной/размытой: убирает текстуры/тени/эффекты, FPS до 15 и минимальное качество — меньше CPU/GPU/RAM"] = "Keeps the picture visible but makes it very blurry/soft: removes textures/shadows/effects, caps FPS at 15 and sets minimum quality — less CPU/GPU/RAM",
    ["Убирает все текстуры и материалы (SmoothPlastic), отключает тени/эффекты/постобработку, минимальное качество и FPS до 15 — меньше CPU/GPU/RAM, без размытия"] = "Removes all textures and materials (SmoothPlastic), disables shadows/effects/post-processing, minimum quality and FPS cap 15 — less CPU/GPU/RAM, no blur",
    ["Отдельный Discord-вебхук (https://discord.com/api/webhooks/...) — сообщения уходят в треды по thread_id; если пусто — используется обычный вебхук"] = "Separate Discord webhook (https://discord.com/api/webhooks/...) — messages are routed to threads via thread_id; if empty, the normal webhook is used",
    ["Stealth-режим (антидетект)"] = "Stealth mode (anti-detection)",
    ["Случайные задержки и человекоподобный темп действий, чтобы снижать риск срабатывания античита"] = "Randomized human-like delays to reduce anti-cheat detection risk",
    ["Авто-прыжок при посадке"] = "Auto-jump when seated",
    ["Если персонаж садится — сразу прыгает и перестаёт сидеть"] = "If the character sits down — immediately jumps and stops sitting",

    -- Вебхуки
    ["Вебхуки"] = "Webhooks",
    ["ID ролей и тредов"] = "Role and thread IDs",
    ["Введите ID ролей и тредов Discord. Пустое поле — роль не пингуется / сообщение уходит в обычный вебхук. Всё сохраняется в ohio_config.json."] = "Enter Discord role and thread IDs. Empty field — no role ping / message goes to the normal webhook. Everything is saved to ohio_config.json.",
    ["например: 123456789012345678"] = "e.g. 123456789012345678",
    ["Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук"] = "Enter Discord thread ID (number). Empty — message goes to the normal webhook",
    ["Введите ID роли Discord (число). Пусто — без пинга"] = "Enter Discord role ID (number). Empty — no ping",
    ["ID треда — Top Items"] = "Thread ID — Top Items",
    ["ID треда — Fav Gems"] = "Thread ID — Fav Gems",
    ["ID треда — Non-trash"] = "Thread ID — Non-trash",
    ["ID треда — Boxes"] = "Thread ID — Boxes",
    ["ID треда — Trash"] = "Thread ID — Trash",
    ["ID треда — Legendary"] = "Thread ID — Legendary",
    ["ID треда — Staff"] = "Thread ID — Staff",
    ["ID треда — PlayerSpy"] = "Thread ID — PlayerSpy",
    ["ID треда — Kick/Ban"] = "Thread ID — Kick/Ban",
    ["ID роли — Top Items"] = "Role ID — Top Items",
    ["ID роли — Fav Gems"] = "Role ID — Fav Gems",
    ["ID роли — Non-trash"] = "Role ID — Non-trash",
    ["ID роли — Boxes"] = "Role ID — Boxes",
    ["ID роли — Trash"] = "Role ID — Trash",
    ["ID роли — Legendary"] = "Role ID — Legendary",
    ["ID роли — Staff"] = "Role ID — Staff",
    ["ID роли — Kick/Ban"] = "Role ID — Kick/Ban",
    ["ID роли — Ban/Kick (пинг бана)"] = "Role ID — Ban/Kick (ban ping)",
    ["Введите ID роли Discord (число). Пинг добавляется к сообщению кика, если в тексте есть ban/banned. Пусто — без пинга"] = "Enter the Discord role ID (number). The ping is added to the kick message when its text contains ban/banned. Empty — no ping",
    ["Авто-аирдропы"] = "Auto airdrops",
    ["Ищет активные аирдропы и лутает их; все Airdrop Marker и Santa Signal бросает под ноги"] = "Finds active airdrops and loots them; throws every Airdrop Marker and Santa Signal at your feet",
    ["Авто-продажа дилеру"] = "Auto sell to dealer",
    ["Продаёт дилеру (Black Market) предметы с ценой продажи, кроме постоянного избранного; при лимите дилера удаляет их"] = "Sells items with a sell price to the Black Market dealer unless they are permanent favorites; discards them when the dealer hits the limit / runs out of money",
    ["Авто-открытие кейсов"] = "Auto open cases",
    ["Покупает и сразу открывает выбранные кейсы за $, не тратя резерв"] = "Buys and immediately opens selected $ cases without touching your reserve",
    ["Резерв денег"] = "Money reserve",
    ["Не покупать кейсы, если после покупки останется меньше этой суммы ($)"] = "Do not buy a case if it would leave less than this amount ($)",
    ["Какие кейсы покупать"] = "Cases to buy",
    ["Выберите один или несколько кейсов за $ (не пряники)"] = "Select one or more $ cases (not gingerbread)",
    ["Кейсы не выбраны"] = "No cases selected",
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
    if v == "ru" or v == "russian" or v == "русский" then return "ru" end
    return "en"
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

-- Рождественский режим: временное избранное для квестов «гемы» и «кольца».
-- favSet при этом не меняется — временные галочки живут только в памяти.
local XMAS_TEMP_FAV = { gems = false, rings = false }

-- Квесты Christmas «Rob Gems» / «Rob Rings» засчитывают только настоящие
-- гемы (subtype=gem) и кольца (6 именованных Ring-предметов).
-- Временное рождественское избранное берёт их из наземных ItemPickup
-- (промпт Grab), а не из витрин GemRobbery.
local XMAS_GEM_NAMES = {}
for _, nm in ipairs({
    "Amethyst", "Anti Matter Gem", "Dark Matter Gem", "Diamond", "Emerald",
    "Ruby", "Sapphire", "Topaz", "Void Gem",
}) do
    XMAS_GEM_NAMES[norm(nm)] = true
end

local XMAS_RING_NAMES = {}
for _, nm in ipairs({
    "Amethyst Ring", "Diamond Ring", "Emerald Ring", "Ruby Ring", "Sapphire Ring", "Topaz Ring",
}) do
    XMAS_RING_NAMES[norm(nm)] = true
end

local function isChristmasGemName(name)
    if not XMAS_TEMP_FAV.gems then return false end
    return XMAS_GEM_NAMES[norm(name)] == true
end

local function isChristmasRingName(name)
    if not XMAS_TEMP_FAV.rings then return false end
    return XMAS_RING_NAMES[norm(name)] == true
end

local function isChristmasTempFavorite(name, model)
    -- Временное рождественское избранное действует только на ItemPickup
    -- (промпт Grab, hold=0): подбор таких гемов/колец увеличивает счётчик
    -- квестов gems/rings. Витрины GemRobbery временно не лутаем — оттуда
    -- берём только постоянные избранные предметы (через InputHoldBegin).
    if not model then return false end
    local gameFolder = workspace:FindFirstChild("Game")
    local entities = gameFolder and gameFolder:FindFirstChild("Entities")
    local pickups = entities and entities:FindFirstChild("ItemPickup")
    if not (pickups and model:IsDescendantOf(pickups)) then return false end
    return isChristmasGemName(name) or isChristmasRingName(name)
end

-- предмет был добавлен в избранное временно (его нужно выбросить после подбора)
local function isChristmasTempOnly(name, model)
    if favSet[norm(name)] ~= nil then return false end
    return isChristmasTempFavorite(name, model)
end

local function isFavorite(name)
    if SRV_ACTIVE and srvItemSet then
        return srvItemSet[norm(name)] ~= nil
    end
    local key = norm(name)
    return favSet[key] ~= nil
end

-- Component Box при открытии даёт случайный компонент; наземный промпт у него — «Weapon Parts».
-- Поэтому ящик считаем избранным, если включён сам Component Box, любой его компонент
-- или текст промпта подбора.
local COMPONENT_BOX_CONTENTS = { "Electronics", "Weapon Parts", "Materials", "Scrap", "Explosives" }

local function isFavoriteEntry(model, name)
    if isFavorite(name) then
        return true
    end
    if model and isChristmasTempFavorite(name, model) then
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
-- снимаем Heartbeat-pin со ВСЕХ прошлых экземпляров stealth (после reload они
-- могли остаться и дёргать персонажа обратно, ломая телепорты/покупки)
do
    local pins = genv.__OhioStealthPins
    if type(pins) == "table" then
        for _, old in ipairs(pins) do
            if type(old) == "table" and type(old.unpin) == "function" then
                pcall(old.unpin)
            end
        end
        table.clear(pins)
    end
    local oldFs = genv.__OhioFarmState
    if type(oldFs) == "table" and type(oldFs.stealth) == "table"
        and type(oldFs.stealth.unpin) == "function" then
        pcall(oldFs.stealth.unpin)
    end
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
        function el:SetVisible() end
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

    local LIST_TITLES = { ["Пикапы"] = true, ["Избранное"] = true, ["АвтоФарм"] = true, ["Все предметы"] = true, ["Квесты"] = true }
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
        function entry:SetVisible(v)
            pcall(function() if el and el.SetVisible then el:SetVisible(v == true) end end)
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
        function entry:SetVisible(v)
            if el and el.SetVisible then
                pcall(function() el:SetVisible(v == true) end)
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
        -- живое сохранение текста: Rayfield Gen2 держит TextBox внутри el.box
        -- (не в el.input), поэтому ищем его и там, и там.
        local tb
        if el then
            if typeof(el.input) == "Instance" and el.input:IsA("TextBox") then
                tb = el.input
            end
            if not tb then
                local okBox, box = pcall(function() return el.box end)
                if okBox and typeof(box) == "Instance" then
                    tb = box:FindFirstChildWhichIsA("TextBox", true)
                end
            end
        end
        if tb then
            entry._textbox = tb
            pcall(function()
                tb:GetPropertyChangedSignal("Text"):Connect(function()
                    local txt = tostring(tb.Text or "")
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
        local multi = props.MultiSelect == true or props.multiSelect == true or props.MultipleOptions == true
        local default = props.Default
        if default == nil then
            default = multi and {} or options[1]
        elseif multi then
            if type(default) ~= "table" then default = { default } end
        elseif type(default) == "table" then
            default = default[1]
        end
        local entry = { Value = multi and table.clone(default) or default, Multi = multi }
        local el
        local okCall = pcall(function()
            el = rayTab:CreateDropdown({
                name = tr(props.Title), description = tr(props.Description),
                options = options, value = default, flag = id,
                multiSelect = multi,
                placeholder = props.Placeholder and tr(props.Placeholder) or nil,
                callback = function(v)
                    if multi then
                        local val = type(v) == "table" and table.clone(v) or {}
                        entry.Value = val
                        if props.Callback then props.Callback(val) end
                    else
                        local val = type(v) == "table" and (v[1] or v[#v]) or v
                        entry.Value = val
                        if props.Callback then props.Callback(val) end
                    end
                end,
            })
        end)
        if okCall and el then registerElement(el, props) end
        function entry:SetValue(v)
            local val = v
            if multi then
                if type(val) ~= "table" then val = val ~= nil and { val } or {} end
                self.Value = table.clone(val)
            else
                if type(val) == "table" then val = val[1] end
                self.Value = val
            end
            if el then
                pcall(function() el:Set(val, true) end)
            end
        end
        function entry:Refresh(opts)
            if el and el.Refresh then
                pcall(function() el:Refresh(opts or options) end)
            end
        end
        function entry:SetVisible(v)
            if el and el.SetVisible then pcall(function() el:SetVisible(v == true) end) end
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
        local winTitle = props.Title or "LeanHub"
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
    print("[LeanHub] ServerHop headless: UI не загружается")
else
    Fluent = makeRayfieldFluent()
end

-- makeRayfieldFluent() тянет UI-библиотеку через HttpGet и может надолго
-- приостановить загрузку. Если за это время успел стартовать новый экземпляр
-- скрипта (эпоха сменилась), старый обязан выйти сейчас, иначе он перезапишет
-- общий FS (включая FS.staffHop/staffHopEpoch) и сломает ServerHop у нового.
if getgenv().__OhioFarmEpoch ~= MY_EPOCH then
    return
end

local Window = Fluent:CreateWindow({
    Title = "LeanHub",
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
Window:CreateSection({ name = "Legit" })
Tabs.MapInfo = Window:AddTab({ Title = "MapInfo", Icon = "map" })
Window:CreateSection({ name = "Телепорт" })
Tabs.Teleports = Window:AddTab({ Title = "Телепорты", Icon = "map-pin" })
Window:CreateSection({ name = "Сервертаргет" })
Tabs.PlayerSpy = Window:AddTab({ Title = "ПлеерСпайп", Icon = "crosshair" })
Window:CreateSection({ name = "Christmas Event" })
Tabs.Christmas = Window:AddTab({ Title = "Квесты", Icon = "gift" })
Window:CreateSection({ name = "Настройки" })
Tabs.Settings = Window:AddTab({ Title = "Настройки", Icon = "settings" })
Window:CreateSection({ name = "Вебхуки" })
Tabs.Webhooks = Window:AddTab({ Title = "Вебхуки", Icon = "webhook" })

local Options = Fluent.Options

---------------------------------------------------------------------------
-- состояние
---------------------------------------------------------------------------

local cfg = {
    world = false,      -- подписи в мире (выключены по умолчанию)
    worldOnlyFav = false, -- подписи в мире только для избранных предметов
    mapInfo = false,    -- Legit: избранные предметы на игровой карте
    mapPlayers = false, -- Legit: кнопка Players на игровой карте (все игроки сервера)
    cash = true,        -- денежные пачки в списке
    sort = true,        -- сортировка по дистанции
    maxDist = 250,      -- макс. дистанция подписей в мире (0 = без лимита)
    filter = "",        -- поиск по названию

    autoFav = false,    -- авто-сбор избранного (цикл 4)
    independentFavorites = true, -- независимый цикл избранных: постоянное избранное подбирается сразу, прерывая текущий цикл
    autoStoreGems = true, -- авто-складывание постоянных избранных гемов/колец в Gem Cabinet
    autoGemCabinet = true, -- авто-покупка Gem Cabinet при накоплении $ и установка дома
    autoTeleport = true,-- телепорт к предмету при авто-сборе
    interval = 1,       -- как часто искать избранное, сек

    farm = false,       -- ГЛАВНЫЙ выключатель автофарма
    separateServers = false, -- разводить клиенты LeanHub по разным серверам через общий реестр workspace (включается в настройках)
    blockFarmOnFriends = true, -- не фармить, если аккаунт в друзьях с другими аккаунтами фермы (проверка GetFriendsAsync)
    farmBank = true,    -- цикл 1: банк
    farmJewelry = true, -- цикл: ювелирка (rubbles TNT + любимые гемы из витрин)
    farmSafe = true,    -- цикл 2: сейфы и сундуки
    farmCash = true,    -- цикл 3: деньги с пола дороже minCash
    farmTreasureMap = true, -- авто-лут Treasure Map: взять в руку и мгновенно выкопать все клады
    minCash = 500,      -- минимальная сумма пачки денег для сбора
    autoUseBoxes = false, -- автоматически юзать подобранные Component Box
    webhook = true,     -- слать Discord-уведомление о подборе избранного
    webhookUrl = "https://YOUR-BOT-HOST/notify", -- адрес бота на хосте (или обычный Discord webhook URL)
    notifySecret = "",  -- общий секрет с ботом (если задан на хосте)
    threadWebhookUrl = "", -- отдельный Discord webhook для отправки сообщений в треды по thread_id
    exitOnStaff = false, -- выход из игры + вебхук при встрече игрока из стаффа группы
    staffServerHop = false, -- при встрече со стаффом: ServerHop на другой сервер вместо выхода из игры
    stealthMode = true, -- антидетект: случайные задержки вместо ровных интервалов
    stealthFarm = true, -- скрытный автофарм: действия под картой под целью или из сейф-зоны
    jumpEnabled = true, -- авто-прыжок при посадке: если персонаж сел — сразу встаёт
    lowResource = false, -- минимальное потребление ресурсов: 3D-рендер off, текстуры убраны, FPS 15
    -- Discord ID ролей и тредов (пусто = не использовать; задаются во вкладке «Вебхуки»)
    roleBoxes = "",
    roleFavGems = "",
    roleNonTrash = "",
    roleTopItems = "",
    roleTrash = "",
    roleLegendary = "",
    roleStaff = "",
    roleKick = "",
    roleBanKick = "",
    threadTopItems = "",
    threadFavGems = "",
    threadNonTrash = "",
    threadBoxes = "",
    threadTrash = "",
    threadLegendary = "",
    threadStaff = "",
    threadPlayerSpy = "",
    threadKick = "",
    hopFavSec = 13,     -- секунд поиска избранного в hop-цикле
    hopChristmasSec = 20, -- секунд выполнения Christmas-действий в hop-цикле
    hopMinAway = 10,    -- минимум минут отсутствия на сервере для хопа
    hopRetry = 20,      -- пауза поиска сервера (сек)
    hpThreshold = 50,   -- % HP, при котором уходим лечиться
    lang = "en",        -- язык интерфейса: "en" / "ru"
    spyPlayers = "",    -- ПлеерСпайп: ники через ;
    spyInterval = 10,   -- ПлеерСпайп: интервал между серверхопами (сек)
    spyWebhook = true,  -- ПлеерСпайп: уведомлять на вебхук
    christmasMode = false, -- Рождественский режим: авто-выполнение квестов Christmas Event
    autoAirdrop = false,   -- авто-аирдропы: лутать активные аирдропы + бросать Airdrop Marker/Santa Signal под ноги
    autoSellDealer = false, -- авто-продажа дилеру (Black Market) предметов с sellPrice, кроме постоянного избранного
    autoCases = false,     -- авто-покупка и открытие выбранных кейсов за $
    autoCasesReserve = 30000, -- сколько денег оставлять неприкосновенным при покупке кейсов
    autoCasesPick = { Series4Heavy = true }, -- какие кейсы покупать (ключи skins.cases)
    minGingerbread = 100,  -- минимальное количество печенек с полу для сбора (в рождественском режиме)
    coreEnabled = true,  -- IxaHub Core включён по умолчанию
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
FS.skipFavForever = FS.skipFavForever or setmetatable({}, { __mode = "k" })
FS.favFailCount = FS.favFailCount or setmetatable({}, { __mode = "k" }) -- счётчик неудач подбора (backoff)
FS.doorCd = FS.doorCd or setmetatable({}, { __mode = "k" }) -- кулдаун keycard-дверей
FS.skipCash = FS.skipCash or setmetatable({}, { __mode = "k" })    -- кулдаун пачек денег
FS.cooldown = FS.cooldown or {}                                    -- [cycleName] = until
FS.treasureCooldown = FS.treasureCooldown or {}                    -- [guid] = until (Treasure Map)
FS.bank = FS.bank or { phase = "cash", presses = 0, lastCash = nil }
FS.stats = FS.stats or { grabbed = 0, safes = 0, vaults = 0, buys = 0, cash = 0 }
FS.stats.treasure = FS.stats.treasure or 0
FS.staffHopActive = false
-- Человекоподобная задержка для антидетекта (Stealth-режим)
FS.jitter = function(base, spread)
    if cfg.stealthMode == false then return base end
    return base + math.random() * (spread or (base * 0.35))
end
FS.jewelrySkip = FS.jewelrySkip or setmetatable({}, { __mode = "k" })
FS.jewelryBlown = FS.jewelryBlown or setmetatable({}, { __mode = "k" })
FS.jewelryRubble = FS.jewelryRubble or { last = nil, tries = 0 }

-- Общий признак «гем/ценность» по названию (для приоритета лута и Gem Cabinet)
do
    local GEM_HINTS = {
        "gem", "diamond", "ruby", "emerald", "sapphire", "topaz", "amethyst",
        "ring", "crown", "cup", "rollie", "gold", "necklace", "crystal", "valuable", "watch",
    }
    function FS.isGemLikeName(name)
        local n = string.lower(tostring(name or ""))
        for _, w in ipairs(GEM_HINTS) do
            if n:find(w, 1, true) then return true end
        end
        return false
    end
end

---------------------------------------------------------------------------
-- DEBUG LOG: постоянный файл ohio_debug.log (только дописывается, не чистится)
-- Каждая строка: [дата время] [аккаунт(UserId)] [job8] [TAG] сообщение
---------------------------------------------------------------------------
do
    local DEBUG_LOG_FILE = "ohio_debug.log"
    local accountTag = tostring(LP.Name) .. "(" .. tostring(LP.UserId) .. ")"
    local jobTag = string.sub(tostring(game.JobId or ""), 1, 8)
    local HttpService = game:GetService("HttpService")

    local function encodeVal(v)
        local t = type(v)
        if t == "string" then return v end
        if t == "number" or t == "boolean" or t == "nil" then return tostring(v) end
        if t == "table" then
            local ok, enc = pcall(function() return HttpService:JSONEncode(v) end)
            if ok and type(enc) == "string" then return enc end
        end
        local ok, s = pcall(tostring, v)
        return ok and s or ("<" .. t .. ">")
    end

    local RECENT_LOG_LIMIT = 400
    if type(FS.recentLogs) ~= "table" then FS.recentLogs = {} end

    function FS.dbg(tag, ...)
        local parts = {}
        local n = select("#", ...)
        for i = 1, n do
            parts[#parts + 1] = encodeVal(select(i, ...))
        end
        local line = string.format("[%s] [%s] [%s] [%s] %s\n",
            os.date("%Y-%m-%d %H:%M:%S"), accountTag, jobTag, tostring(tag or "INFO"), table.concat(parts, " "))
        pcall(function() appendfile(DEBUG_LOG_FILE, line) end)
        local buf = FS.recentLogs
        if type(buf) ~= "table" then
            buf = {}
            FS.recentLogs = buf
        end
        buf[#buf + 1] = string.sub(line, 1, -2)
        if #buf > RECENT_LOG_LIMIT then
            table.remove(buf, 1)
        end
        return line
    end

    -- Дамп последних строк лога в ohio_debug.log (для разбора банов/киков).
    -- Пишем напрямую в файл, без FS.dbg, чтобы не зациклиться.
    function FS.dumpRecentLogs(reason)
        local buf = FS.recentLogs
        if type(buf) ~= "table" or #buf == 0 then return end
        local out = {
            string.format("[%s] [%s] [%s] [DUMP] === recent_logs reason=%s count=%d ===\n",
                os.date("%Y-%m-%d %H:%M:%S"), accountTag, jobTag, tostring(reason or ""), #buf),
        }
        for _, ln in ipairs(buf) do
            out[#out + 1] = ln
            out[#out + 1] = "\n"
        end
        out[#out + 1] = string.format("[%s] [%s] [%s] [DUMP] === end recent_logs ===\n",
            os.date("%Y-%m-%d %H:%M:%S"), accountTag, jobTag)
        pcall(function() appendfile(DEBUG_LOG_FILE, table.concat(out)) end)
    end

    function FS.dbgMoney()
        local ok, m = pcall(function()
            local rsLocal = game:GetService("ReplicatedStorage")
            local st = require(rsLocal.devv).load("state")
            return st and st.data and st.data.money
        end)
        return ok and m ~= nil and tostring(m) or "?"
    end

    function FS.dbgPos()
        local c = LP.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        if not h then return "nochar" end
        return string.format("%.1f,%.1f,%.1f", h.Position.X, h.Position.Y, h.Position.Z)
    end

    function FS.dbgHP()
        local c = LP.Character
        local h = c and c:FindFirstChildOfClass("Humanoid")
        if not h then return "?" end
        return string.format("%.0f/%.0f", h.Health, h.MaxHealth)
    end

    function FS.dbgContext()
        return "money=" .. FS.dbgMoney()
            .. " gb=" .. tostring(LP:GetAttribute("gingerbread"))
            .. " bankCash=" .. tostring(LP:GetAttribute("bankCash"))
            .. " hp=" .. FS.dbgHP()
            .. " pos=" .. FS.dbgPos()
    end

    function FS.dbgInvSummary()
        local ok, invMod = pcall(function()
            local rsLocal = game:GetService("ReplicatedStorage")
            return require(rsLocal.devv).load("v3item").inventory
        end)
        if not ok or type(invMod) ~= "table" or type(invMod.items) ~= "table" then return "inv=?" end
        local list = {}
        for g, it in pairs(invMod.items) do
            local ammo = ""
            pcall(function()
                if it.ammoManager and it.ammoManager.ammo ~= nil then ammo = "[" .. tostring(it.ammoManager.ammo) .. "]" end
            end)
            list[#list + 1] = tostring(it.name or "?") .. ammo .. (it.equipped and "*" or "")
        end
        table.sort(list)
        return "inv=" .. table.concat(list, ",")
    end

    FS.dbgLogFile = DEBUG_LOG_FILE
    FS.dbg("SESSION", "START",
        "account=" .. accountTag,
        "display=" .. tostring(LP.DisplayName),
        "place=" .. tostring(game.PlaceId),
        "job=" .. tostring(game.JobId),
        "ctx=" .. FS.dbgContext())

    -- Перехват системных сообщений Roblox (модерация/кик/дисконнект/античит),
    -- чтобы в логе остался полный текст, даже если игра не показала его в GUI.
    if FS.logMsgConn ~= nil then
        pcall(function() FS.logMsgConn:Disconnect() end)
        FS.logMsgConn = nil
    end
    pcall(function()
        local LogService = game:GetService("LogService")
        local lastMsg, lastAt = nil, 0
        FS.logMsgConn = LogService.MessageOut:Connect(function(message, messageType)
            local s = tostring(message or "")
            if s == "" then return end
            local low = string.lower(s)
            if low:find("ban", 1, true) or low:find("kick", 1, true)
                or low:find("moderat", 1, true) or low:find("disconnect", 1, true)
                or low:find("exploit", 1, true) or low:find("cheat", 1, true)
                or low:find("not authorized", 1, true) then
                local now = os.clock()
                if s == lastMsg and now - (lastAt or 0) < 3 then return end
                lastMsg, lastAt = s, now
                pcall(FS.dbg, "ROBLOX", "MessageOut", "type=", tostring(messageType),
                    "raw=", string.format("%q", s))
            end
        end)
    end)
end

---------------------------------------------------------------------------
-- Минимальное потребление ресурсов (Настройки → «Минимальное потребление»)
-- Отключает 3D-рендер, убирает текстуры/тени/эффекты/постобработку,
-- ставит минимальное качество графики и FPS-кап. Всё обратимо.
---------------------------------------------------------------------------
do
    local LR = {
        active = false,
        saved = {},
        conn = nil,
    }

    local function saveSet(obj, prop, val)
        local okOld, old = pcall(function() return obj[prop] end)
        if not okOld then return false end
        if old == val then return false end
        LR.saved[#LR.saved + 1] = { obj = obj, prop = prop, val = old }
        local okSet = pcall(function() obj[prop] = val end)
        if not okSet then
            table.remove(LR.saved)
            return false
        end
        return true
    end

    local function strip(d)
        if not d then return end
        pcall(function()
            if d:IsA("BasePart") then
                saveSet(d, "Material", Enum.Material.SmoothPlastic)
                saveSet(d, "Reflectance", 0)
                pcall(function() saveSet(d, "MaterialVariant", "") end)
            end
            if d:IsA("Decal") or d:IsA("Texture") then
                saveSet(d, "Texture", "")
            elseif d:IsA("SurfaceAppearance") then
                saveSet(d, "ColorMap", "")
                saveSet(d, "NormalMap", "")
                saveSet(d, "MetalnessMap", "")
                saveSet(d, "RoughnessMap", "")
            elseif d:IsA("SpecialMesh") then
                saveSet(d, "TextureId", "")
            elseif d:IsA("MeshPart") then
                saveSet(d, "TextureID", "")
                saveSet(d, "Reflectance", 0)
            elseif d:IsA("ParticleEmitter") then
                saveSet(d, "Enabled", false)
                saveSet(d, "Texture", "")
            elseif d:IsA("Trail") or d:IsA("Beam") or d:IsA("Fire") or d:IsA("Smoke")
                or d:IsA("Sparkles") or d:IsA("Highlight") then
                saveSet(d, "Enabled", false)
            elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
                saveSet(d, "Enabled", false)
                saveSet(d, "Shadows", false)
            elseif d:IsA("PostEffect") then
                saveSet(d, "Enabled", false)
            end
        end)
    end

    local function setCap(n)
        pcall(function()
            local cap = (type(setfpscap) == "function" and setfpscap)
                or (type(set_fps_cap) == "function" and set_fps_cap)
            if type(cap) == "function" then cap(n) end
        end)
    end

    local function restoreAll()
        if LR.conn then
            pcall(function() LR.conn:Disconnect() end)
            LR.conn = nil
        end
        for i = #LR.saved, 1, -1 do
            local e = LR.saved[i]
            pcall(function() e.obj[e.prop] = e.val end)
        end
        LR.saved = {}
    end

    function LR.apply(on)
        on = on == true
        if LR.active == on then return end
        local RunService = game:GetService("RunService")
        local Lighting = game:GetService("Lighting")

        if on then
            LR.active = true
            LR.saved = {}
            setCap(15)

            pcall(function()
                local s = settings and settings()
                if s and s.Rendering then
                    LR.prevQuality = s.Rendering.QualityLevel
                    LR.hasQuality = true
                    s.Rendering.QualityLevel = Enum.QualityLevel.Level01
                end
            end)

            saveSet(Lighting, "GlobalShadows", false)
            saveSet(Lighting, "EnvironmentDiffuseScale", 0)
            saveSet(Lighting, "EnvironmentSpecularScale", 0)

            local terrain = workspace:FindFirstChildOfClass("Terrain")
            if terrain then
                pcall(function() saveSet(terrain, "WaterWaveSize", 0) end)
                pcall(function() saveSet(terrain, "WaterWaveSpeed", 0) end)
                pcall(function() saveSet(terrain, "WaterReflectance", 0) end)
                pcall(function() saveSet(terrain, "WaterTransparency", 1) end)
            end

            for _, d in ipairs(Lighting:GetChildren()) do
                if d:IsA("PostEffect") then
                    saveSet(d, "Enabled", false)
                elseif d:IsA("Atmosphere") then
                    saveSet(d, "Density", 0)
                elseif d:IsA("Sky") then
                    saveSet(d, "StarCount", 0)
                    saveSet(d, "SunAngularSize", 0)
                    saveSet(d, "MoonAngularSize", 0)
                    saveSet(d, "SunTextureId", "")
                    saveSet(d, "MoonTextureId", "")
                elseif d:IsA("Clouds") then
                    saveSet(d, "Coverage", 0)
                    saveSet(d, "Density", 0)
                end
            end

            for _, d in ipairs(workspace:GetDescendants()) do
                strip(d)
            end
            LR.conn = workspace.DescendantAdded:Connect(function(d)
                if LR.active then strip(d) end
            end)

            -- 3D-картинка остаётся видимой, но без текстур/материалов/эффектов (без размытия)
            pcall(function() RunService:Set3dRenderingEnabled(true) end)
            FS.dbg("LOW_RES", "ENABLED", "saved=", #LR.saved, "materials=removed", "blur=none", "ctx=", FS.dbgContext())
        else
            pcall(function() RunService:Set3dRenderingEnabled(true) end)
            restoreAll()
            if LR.hasQuality then
                pcall(function()
                    local s = settings and settings()
                    if s and s.Rendering and LR.prevQuality then
                        s.Rendering.QualityLevel = LR.prevQuality
                    end
                end)
                LR.hasQuality = false
                LR.prevQuality = nil
            end
            setCap(60)
            LR.active = false
            FS.dbg("LOW_RES", "DISABLED", "ctx=", FS.dbgContext())
        end
    end

    FS.lowResource = LR
end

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
    local url = type(cfg.webhookUrl) == "string" and cfg.webhookUrl or ""
    url = url:match("^%s*(.-)%s*$") or ""
    return url ~= "" and not url:find("YOUR-BOT-HOST", 1, true)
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
            warn("[LeanHub] config push: " .. tostring(err))
        end
    end)
end

-- подтянуть актуальный текст из полей ввода UI (даже если фокус ещё в поле)
local function pullTextInputsFromUI()
    local W = getgenv().__OhioPickups
    local rw = W and W._rayWin
    local controls = rw and rw.controls
    local function textOfInput(c)
        if c == nil then return nil end
        if typeof(c) == "Instance" then
            if c:IsA("TextBox") then return tostring(c.Text or "") end
            local tb = c:FindFirstChildWhichIsA("TextBox", true)
            if tb then return tostring(tb.Text or "") end
            return nil
        end
        if type(c) ~= "table" then return nil end
        for _, key in ipairs({ "input", "textbox", "TextBox", "inputBox" }) do
            local tb = c[key]
            if typeof(tb) == "Instance" and tb:IsA("TextBox") then
                return tostring(tb.Text or "")
            end
        end
        local box = c.box
        if typeof(box) == "Instance" then
            local tb = box:FindFirstChildWhichIsA("TextBox", true)
            if tb then return tostring(tb.Text or "") end
        end
        if typeof(c) == "Instance" and c:IsA("TextBox") then
            return tostring(c.Text or "")
        end
        if c.value ~= nil then return tostring(c.value) end
        return nil
    end
    local function readInput(flag)
        local c = type(controls) == "table" and controls[flag] or nil
        if c ~= nil then
            local txt = textOfInput(c)
            if txt ~= nil then return txt end
        end
        local o = Options and Options[flag]
        if o then
            if typeof(o._textbox) == "Instance" and o._textbox:IsA("TextBox") then
                return tostring(o._textbox.Text or "")
            end
            if o.Value ~= nil then return tostring(o.Value) end
        end
        return nil
    end
    local v = readInput("WebhookUrl")
    if v ~= nil then
        cfg.webhookUrl = tostring(v):match("^%s*(.-)%s*$") or ""
    end
    v = readInput("ThreadWebhookUrl")
    if v ~= nil then
        cfg.threadWebhookUrl = tostring(v):match("^%s*(.-)%s*$") or ""
    end
    v = readInput("NotifySecret")
    if v ~= nil then cfg.notifySecret = v end
    v = readInput("SpyPlayers")
    if v ~= nil then cfg.spyPlayers = v end
    v = readInput("PickupFilter")
    if v ~= nil then cfg.filter = tostring(v) end
    -- ID ролей и тредов из вкладки «Вебхуки»
    for _, key in ipairs({
        "ThreadTopItems", "ThreadFavGems", "ThreadNonTrash", "ThreadBoxes",
        "ThreadTrash", "ThreadLegendary", "ThreadStaff", "ThreadPlayerSpy", "ThreadKick",
        "RoleTopItems", "RoleFavGems", "RoleNonTrash", "RoleBoxes",
        "RoleTrash", "RoleLegendary", "RoleStaff", "RoleKick", "RoleBanKick",
    }) do
        local idv = readInput(key)
        if idv ~= nil then
            local cfgKey = key:sub(1, 1):lower() .. key:sub(2)
            cfg[cfgKey] = tostring(idv):match("^%s*(.-)%s*$") or ""
        end
    end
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
        print("[LeanHub] конфиг сохранён в workspace (" .. OHIO_CONFIG_FILE .. ")")
    end
end

-- Отложенное сохранение после изменения текстовых полей (вебхук/секрет):
-- не пишем файл на каждую букву, но и не ждём 3-секундный автосейв.
local scheduleConfigSave
do
    local pending = false
    scheduleConfigSave = function(delay)
        if pending then return end
        pending = true
        task.delay(delay or 0.35, function()
            pending = false
            pcall(saveOhioConfig, false)
        end)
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
    cfg.webhookUrl = tostring(cfg.webhookUrl):match("^%s*(.-)%s*$") or ""
    if type(cfg.threadWebhookUrl) ~= "string" then
        cfg.threadWebhookUrl = ""
    end
    cfg.threadWebhookUrl = tostring(cfg.threadWebhookUrl):match("^%s*(.-)%s*$") or ""
    cfg.lang = normalizeLang(cfg.lang)
    LOC.lang = cfg.lang
    print("[LeanHub] конфиг загружен из workspace")
    if FS and FS.dbg then
        FS.dbg("CONFIG", "loaded", "lang=", tostring(cfg.lang), "stealthFarm=", tostring(cfg.stealthFarm),
            "christmasMode=", tostring(cfg.christmasMode), "farmBank=", tostring(cfg.farmBank),
            "farmJewelry=", tostring(cfg.farmJewelry), "farmSafe=", tostring(cfg.farmSafe),
            "farmCash=", tostring(cfg.farmCash), "autoFav=", tostring(cfg.autoFav))
    end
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

-- Читаем файл истории с диска и объединяем с локальной таблицей.
-- Файл общий для всех клиентов Real, поэтому благодаря merge каждый аккаунт
-- видит сервера, которые недавно посетили остальные, а не только свои.
local function mergeHopHistoryFromFile()
    local ok, txt = pcall(readfile, HOP_HISTORY_FILE)
    if ok and type(txt) == "string" and txt ~= "" then
        local ok2, data = pcall(function()
            return game:GetService("HttpService"):JSONDecode(txt)
        end)
        if ok2 and type(data) == "table" and type(data.servers) == "table" then
            for k, v in pairs(data.servers) do
                if type(k) == "string" then
                    local ts = tonumber(v)
                    if ts and (hopHistory[k] == nil or ts > hopHistory[k]) then
                        hopHistory[k] = ts
                    end
                end
            end
        end
    end
end

local function saveHopHistory()
    mergeHopHistoryFromFile()
    hopHistory[game.JobId] = os.time()
    local cutoff = os.time() - 7 * 86400
    for k, ts in pairs(hopHistory) do
        if type(ts) ~= "number" or ts < cutoff then hopHistory[k] = nil end
    end
    pcall(function()
        writefile(HOP_HISTORY_FILE, game:GetService("HttpService"):JSONEncode({ servers = hopHistory }))
    end)
end

mergeHopHistoryFromFile()

local function applyHopConfig(t)
    if type(t) ~= "table" then return false end
    hopMode = t.enabled ~= false
    cfg.farm = hopMode
    if t.bank ~= nil then cfg.farmBank = t.bank == true end
    if t.safes ~= nil then cfg.farmSafe = t.safes == true end
    if t.money ~= nil then cfg.farmCash = t.money == true end
    if t.favorites ~= nil then cfg.autoFav = t.favorites == true end
    if t.useBoxes ~= nil then cfg.autoUseBoxes = t.useBoxes == true end
    if t.jewelry ~= nil then cfg.farmJewelry = t.jewelry == true end
    if t.treasure ~= nil then cfg.farmTreasureMap = t.treasure == true end
    if t.storeGems ~= nil then cfg.autoStoreGems = t.storeGems == true end
    if t.gemCabinet ~= nil then cfg.autoGemCabinet = t.gemCabinet == true end
    if t.airdrop ~= nil then cfg.autoAirdrop = t.airdrop == true end
    if t.sellDealer ~= nil then cfg.autoSellDealer = t.sellDealer == true end
    if t.blockFarmOnFriends ~= nil then cfg.blockFarmOnFriends = t.blockFarmOnFriends == true end
    if t.autoCases ~= nil then cfg.autoCases = t.autoCases == true end
    if t.autoCasesReserve ~= nil then
        cfg.autoCasesReserve = tonumber(t.autoCasesReserve) or cfg.autoCasesReserve
    end
    if t.christmas ~= nil then
        cfg.christmasMode = t.christmas == true
    elseif t.christmasMode ~= nil then
        cfg.christmasMode = t.christmasMode == true
    end
    cfg.hopChristmasSec = tonumber(t.christmasSeconds) or tonumber(t.christmasSec) or cfg.hopChristmasSec
    if t.minGingerbread ~= nil then
        cfg.minGingerbread = tonumber(t.minGingerbread) or cfg.minGingerbread
    end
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
    print("[LeanHub] ServerHop конфиг применён: favSec=" .. tostring(cfg.hopFavSec) .. " minAway=" .. tostring(cfg.hopMinAway))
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
    print("[LeanHub] PlayerSpy конфиг применён: targets=" .. tostring(#spyCfg.targets)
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

local HEAL_POS = Vector3.new(1484, -9, 830)     -- точка лечения (HP <= порога) и бездействия
local GEM_THROW_POS = Vector3.new(1710.67, 14.58, -725.85)  -- точка броска TNT в ювелирке
local LOWHP_RADIUS = 100    -- радиус подбора избранного у точки лечения
local THROW_DIST = 40       -- throwDist у TNT

-- Только сундуки (hold=0). Сейфы (hold=4: GoldJewelSafe/JewelSafe/SmallSafe/
-- MediumSafe/LargeSafe) убраны из автофарма.
local SAFE_FOLDERS = {
    "LargeChest",
    "SmallChest",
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

-- применить сохранённый режим минимального потребления ресурсов сразу при инжекте
if cfg.lowResource and FS.lowResource then
    task.defer(function()
        if not stopped and cfg.lowResource then
            FS.lowResource.apply(true)
        end
    end)
end
onCleanup(function()
    if FS.lowResource then
        pcall(function() FS.lowResource.apply(false) end)
    end
end)

-- Анти-АФК: сразу при инжекте отключаем стандартные Idled-соединения и
-- эмулируем клик при Idled, чтобы Roblox не кикнул за бездействие
do
    local antiAfkConn
    if getconnections then
        pcall(function()
            for _, c in ipairs(getconnections(LP.Idled)) do
                pcall(function() c:Disable() end)
                pcall(function() c:Disconnect() end)
            end
        end)
    end
    antiAfkConn = LP.Idled:Connect(function()
        if FS and FS.dbg then
            FS.dbg("ANTIAFK", "Idled triggered -> virtual click")
        end
        pcall(function()
            local VIM = game:GetService("VirtualInputManager")
            VIM:SendMouseButtonEvent(0, 0, 0, true, game, 0)
            task.wait(0.05)
            VIM:SendMouseButtonEvent(0, 0, 0, false, game, 0)
        end)
    end)
    onCleanup(function()
        pcall(function()
            if antiAfkConn then antiAfkConn:Disconnect() end
        end)
    end)
end

---------------------------------------------------------------------------
-- Защита от дружбы между аккаунтами фермы.
-- Скрипт никогда не добавляет в друзья. Через executor нельзя авторизованно
-- вызвать web-API Roblox и удалить друзей, поэтому:
--   1) собираем ID всех аккаунтов, на которых запускался LeanHub
--      (ohio_account_<id>.json и ohio_bot_<id>.json в workspace);
--   2) через GetFriendsAsync проверяем, не в друзьях ли они у текущего аккаунта;
--   3) если дружба есть и включён блок — останавливаем AutoFarm/ServerHop
--      и пишем подробности в debug-лог, пока друзей не удалят вручную.
-- Проверка повторяется периодически (пока заблокировано — чаще), чтобы
-- разблокироваться автоматически после удаления друзей.
---------------------------------------------------------------------------
do
    local ACCOUNT_PREFIX = "ohio_account_"
    local ACCOUNT_SUFFIX = ".json"
    local BOT_PREFIX = "ohio_bot_"
    local BOT_SUFFIX = ".json"
    local HttpService = game:GetService("HttpService")
    local myId = tostring(LP.UserId)
    local myName = tostring(LP.Name or "")

    local function readJsonFile(base)
        local ok, txt = pcall(readfile, base)
        if not ok or type(txt) ~= "string" or txt == "" then return nil end
        local ok2, d = pcall(function() return HttpService:JSONDecode(txt) end)
        if ok2 and type(d) == "table" then return d end
        return nil
    end

    local function writeMyAccountFile()
        pcall(function()
            writefile(ACCOUNT_PREFIX .. myId .. ACCOUNT_SUFFIX, HttpService:JSONEncode({
                userId = tonumber(LP.UserId) or 0,
                name = myName,
                updatedAt = os.time(),
            }))
        end)
    end
    writeMyAccountFile()

    local function collectKnownAccounts()
        local known, count = {}, 0
        local okList, files = pcall(listfiles, "")
        if okList and type(files) == "table" then
            local seen = {}
            for _, entry in ipairs(files) do
                local base = tostring(entry):match("([^/\\]+)$") or tostring(entry)
                if not seen[base] then
                    seen[base] = true
                    local isAcc = base:sub(1, #ACCOUNT_PREFIX) == ACCOUNT_PREFIX
                        and base:sub(-#ACCOUNT_SUFFIX) == ACCOUNT_SUFFIX
                    local isBot = base:sub(1, #BOT_PREFIX) == BOT_PREFIX
                        and base:sub(-#BOT_SUFFIX) == BOT_SUFFIX
                    if isAcc or isBot then
                        local d = readJsonFile(base)
                        if d then
                            local uid = tostring(tonumber(d.userId) or "")
                            if uid == "" then
                                local startIdx = isAcc and (#ACCOUNT_PREFIX + 1) or (#BOT_PREFIX + 1)
                                local suffixLen = isAcc and #ACCOUNT_SUFFIX or #BOT_SUFFIX
                                uid = tostring(tonumber(base:sub(startIdx, #base - suffixLen)) or "")
                            end
                            if uid ~= "" and uid ~= myId and not known[uid] then
                                known[uid] = tostring(d.name or uid)
                                count += 1
                            end
                        end
                    end
                end
            end
        end
        return known, count
    end

    local function sendFriendBlockedWebhook(mutual)
        local url = tostring(cfg.webhookUrl or ""):match("^%s*(.-)%s*$") or ""
        if url == "" or url:find("YOUR-BOT-HOST", 1, true) then return end
        local msg = string.format(
            "⛔ LeanHub: фарм остановлен — аккаунт %s в друзьях с аккаунтами фермы: %s. Удали друзей в Roblox.",
            myName, table.concat(mutual, ", "))
        local body
        local okBody, enc = pcall(function()
            if url:find("/api/webhooks/", 1, true) and type(FS.discordWebhookPayload) == "function" then
                return HttpService:JSONEncode(FS.discordWebhookPayload(msg, false, 0xE74C3C))
            end
            local payload = { content = msg }
            if type(cfg.notifySecret) == "string" and cfg.notifySecret ~= "" then
                payload.secret = cfg.notifySecret
            end
            return HttpService:JSONEncode(payload)
        end)
        if okBody then body = enc else return end
        task.spawn(function()
            pcall(function()
                local reqFn = request or http_request
                if type(reqFn) == "function" then
                    reqFn({
                        Url = url, Method = "POST",
                        Headers = { ["Content-Type"] = "application/json" },
                        Body = body,
                    })
                else
                    HttpService:PostAsync(url, body, Enum.HttpContentType.ApplicationJson)
                end
            end)
        end)
    end

    function FS.refreshFarmFriends(reason)
        if FS.friendCheckRunning and FS.friendCheckStartedAt
            and (os.clock() - FS.friendCheckStartedAt) > 60 then
            FS.friendCheckRunning = false -- зависший старый вызов не должен блокировать проверки навсегда
        end
        if FS.friendCheckRunning then return false end
        FS.friendCheckRunning = true
        FS.friendCheckStartedAt = os.clock()
        local okRun, runErr = pcall(function()
            local known, knownCount = collectKnownAccounts()
            if FS.dbg then
                pcall(FS.dbg, "FRIENDS", "check start", "reason=", tostring(reason or ""),
                    "knownAccounts=", tostring(knownCount))
            end
            local PlayersSvc = game:GetService("Players")
            local okF, page = pcall(function() return PlayersSvc:GetFriendsAsync(LP.UserId) end)
            if not okF or not page then
                okF, page = pcall(function() return LP:GetFriendsAsync() end)
            end
            if not okF or not page then
                FS.friendsCheckError = tostring(page)
                if FS.dbg then
                    pcall(FS.dbg, "FRIENDS", "check unavailable", "err=", tostring(page))
                end
                return
            end
            local friends = {}
            local pages = 0
            while page and pages < 100 do
                pages += 1
                local okP, items = pcall(function() return page:GetCurrentPage() end)
                if not okP or type(items) ~= "table" then break end
                for _, item in ipairs(items) do
                    local uid = item and (item.Id or item.UserId)
                    if uid then
                        friends[tostring(uid)] = tostring(item.Username or item.DisplayName or uid)
                    end
                end
                local finished = true
                pcall(function() finished = page.IsFinished end)
                if finished then break end
                local okN = pcall(function() page:AdvanceToNextPageAsync() end)
                if not okN then break end
                task.wait(0.1)
            end

            local totalFriends = 0
            for _ in pairs(friends) do totalFriends += 1 end
            local mutual = {}
            for uid, name in pairs(friends) do
                if known[uid] then
                    mutual[#mutual + 1] = name .. "(" .. uid .. ")"
                end
            end
            table.sort(mutual)
            FS.friendMutual = mutual
            FS.friendsTotal = totalFriends
            FS.friendsCheckError = nil
            local guardOn = cfg.blockFarmOnFriends ~= false
            local wasBlocked = FS.friendsBlocked == true
            if #mutual > 0 then
                local mutualStr = table.concat(mutual, ", ")
                local msg = "[LeanHub] ВНИМАНИЕ: аккаунт в друзьях с другими аккаунтами фермы: "
                    .. mutualStr .. ". Удали их из друзей вручную в Roblox (Friends -> Remove Friend)."
                warn(msg)
                print(msg)
                if FS.dbg then
                    pcall(FS.dbg, "FRIENDS", "WARNING mutual farm friends",
                        "count=", tostring(#mutual), "friends=", mutualStr,
                        "friendsTotal=", tostring(totalFriends), "knownAccounts=", tostring(knownCount),
                        "guard=", tostring(guardOn))
                end
                if guardOn then
                    FS.friendsBlocked = true
                    if not wasBlocked then
                        if FS.dbg then
                            pcall(FS.dbg, "FRIENDS", "FARM BLOCKED BY FRIENDS",
                                "reason=", tostring(reason or ""), "friends=", mutualStr,
                                "farm=", tostring(cfg.farm), "hopMode=", tostring(hopMode))
                        end
                        if not hopMode and cfg.farm == true then
                            cfg.farm = false
                            local fm = Options and Options.FarmMaster
                            if fm and fm.SetValue then
                                task.spawn(function()
                                    pcall(function() fm:SetValue(false) end)
                                end)
                            end
                        end
                        pcall(function()
                            Fluent:Notify({
                                Title = "LeanHub: друзья фермы",
                                Content = L(
                                    "Фарм остановлен: аккаунт в друзьях с " .. mutualStr .. ". Удали друзей в Roblox.",
                                    "Farm paused: account is friends with " .. mutualStr .. ". Unfriend them in Roblox."
                                ),
                                Duration = 8,
                            })
                        end)
                        task.spawn(sendFriendBlockedWebhook, mutual)
                    end
                else
                    FS.friendsBlocked = false
                end
            else
                if FS.dbg then
                    pcall(FS.dbg, "FRIENDS", "ok: no mutual farm friends",
                        "friendsTotal=", tostring(totalFriends), "knownAccounts=", tostring(knownCount),
                        "guard=", tostring(guardOn))
                end
                if wasBlocked then
                    FS.friendsBlocked = false
                    if FS.dbg then
                        pcall(FS.dbg, "FRIENDS", "FARM UNBLOCKED", "reason=", tostring(reason or ""))
                    end
                    pcall(function()
                        Fluent:Notify({
                            Title = "LeanHub: друзья фермы",
                            Content = L(
                                "Среди друзей больше нет аккаунтов фермы — можно снова включать AutoFarm.",
                                "No farm accounts left in friends — you can enable AutoFarm again."
                            ),
                            Duration = 6,
                        })
                    end)
                elseif FS.friendsBlocked and not guardOn then
                    FS.friendsBlocked = false
                end
            end
        end)
        if not okRun then
            if FS.dbg then
                pcall(FS.dbg, "FRIENDS", "check error",
                    "reason=", tostring(reason or ""), "err=", tostring(runErr))
            end
        end
        FS.friendsCheckDone = true
        FS.friendCheckRunning = false
        return true
    end

    function FS.isFarmBlockedByFriends()
        return cfg.blockFarmOnFriends ~= false and FS.friendsBlocked == true
    end

    function FS.isFriendsCheckPending()
        if cfg.blockFarmOnFriends == false then return false end
        if FS.friendsCheckDone == true then return false end
        -- Если GetFriendsAsync завис (сеть/API Roblox), не держим фарм вечно:
        -- после 15 секунд ожидания считаем проверку незавершённой, но не блокирующей.
        if FS.friendCheckRunning and FS.friendCheckStartedAt
            and (os.clock() - FS.friendCheckStartedAt) > 15 then
            return false
        end
        return true
    end

    FS.friendsCheckDone = nil
    FS.friendCheckRunning = false
    task.spawn(function()
        task.wait(2)
        if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH then return end
        writeMyAccountFile()
        FS.refreshFarmFriends("startup")
        while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
            local delaySec = (cfg.blockFarmOnFriends ~= false and FS.friendsBlocked == true) and 90 or 300
            local deadline = os.clock() + delaySec
            while os.clock() < deadline do
                if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH then return end
                task.wait(1)
            end
            if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH then return end
            writeMyAccountFile()
            FS.refreshFarmFriends(FS.friendsBlocked and "recheck-blocked" or "periodic")
        end
    end)
    onCleanup(function()
        FS.friendCheckRunning = false
    end)
end

-- Авто-вставание: если персонаж сел (стул/лавка/транспорт/кресло) — сразу прыгаем,
-- чтобы перестать сидеть (проверяем каждый кадр)
task.spawn(function()
    while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
        if cfg.jumpEnabled ~= false then
            local char = LP.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health > 0 then
                local seated = hum.Sit or hum.SeatPart ~= nil
                    or hum:GetState() == Enum.HumanoidStateType.Seated
                if seated then
                    pcall(function()
                        hum.Sit = false
                        hum.Jump = true
                        hum:ChangeState(Enum.HumanoidStateType.Jumping)
                    end)
                end
            end
        end
        RunService.Heartbeat:Wait()
    end
end)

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
    if FS.stealth and FS.stealth.isPinned() then
        FS.stealth.unpin()
    end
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

-- Скрытный автофарм: персонаж прячется под картой прямо под целью (или сидит в
-- сейф-зоне HEAL_POS) и удерживается там, чтобы другие игроки его почти не видели.
-- Удержание через Heartbeat (Anchored игра сбрасывает, а CFrame каждый кадр держит).
do
    local S = {
        pinCF = nil,
        conn = nil,
        depth = 5,
    }

    function S.isEnabled()
        return cfg.stealthFarm ~= false
    end

    function S.pin(cf)
        S.pinCF = cf
        if not S.conn then
            S.conn = RunService.Heartbeat:Connect(function()
                local target = S.pinCF
                if not target then return end
                local c = LP.Character
                local h = c and c:FindFirstChild("HumanoidRootPart")
                if h then
                    h.AssemblyLinearVelocity = Vector3.zero
                    h.AssemblyAngularVelocity = Vector3.zero
                    h.CFrame = target
                end
            end)
        end
    end

    function S.unpin()
        S.pinCF = nil
        if S.conn then
            S.conn:Disconnect()
            S.conn = nil
        end
    end

    function S.hideAt(pos, depth)
        if not pos then return nil end
        local d = depth or S.depth
        local cf = CFrame.new(pos.X, pos.Y - d, pos.Z)
        local c = LP.Character
        if c then
            pcall(function() c:PivotTo(cf) end)
            local h = c:FindFirstChild("HumanoidRootPart")
            if h then
                h.AssemblyLinearVelocity = Vector3.zero
                h.AssemblyAngularVelocity = Vector3.zero
            end
        end
        S.pin(cf)
        return cf
    end

    -- Заморозка в открытом воздухе (вне геометрии), чтобы взрыв TNT не задел
    -- и не сдул персонажа в бездну. hideAt(...) мог положить его внутрь
    -- тротуара/стены — физика выталкивала вниз под карту.
    function S.freezeAirSafe(pos, minUp, maxUp)
        if not pos then return nil end
        local lo = tonumber(minUp) or 31
        local hi = tonumber(maxUp) or 37
        local chosen = nil
        local h = lo
        while h <= hi do
            local cand = Vector3.new(pos.X, pos.Y + h, pos.Z)
            local blocked = false
            local okHits, hits = pcall(function()
                return workspace:GetPartBoundsInBox(
                    CFrame.new(cand + Vector3.new(0, 1.2, 0)), Vector3.new(3.2, 6.4, 3.2))
            end)
            if okHits and type(hits) == "table" then
                for _, part in ipairs(hits) do
                    if part:IsA("BasePart") and part.CanCollide and part.CanQuery then
                        blocked = true
                        break
                    end
                end
            end
            if not blocked then
                chosen = cand
                break
            end
            h += 3
        end
        if not chosen then chosen = Vector3.new(pos.X, pos.Y + hi, pos.Z) end
        local cf = CFrame.new(chosen)
        local c = LP.Character
        if c then
            pcall(function() c:PivotTo(cf) end)
            local hr = c:FindFirstChild("HumanoidRootPart")
            if hr then
                hr.AssemblyLinearVelocity = Vector3.zero
                hr.AssemblyAngularVelocity = Vector3.zero
            end
        end
        S.pin(cf)
        return cf
    end

    function S.safeZone()
        S.unpin()
        local c = LP.Character
        if not c then return end
        local h = c:FindFirstChild("HumanoidRootPart")
        if not h then return end
        if (h.Position - HEAL_POS).Magnitude > 8 then
            pcall(function() c:PivotTo(CFrame.new(HEAL_POS)) end)
            h.AssemblyLinearVelocity = Vector3.zero
            h.AssemblyAngularVelocity = Vector3.zero
        end
    end

    function S.isPinned()
        return S.pinCF ~= nil
    end

    function S.isAtSafeZone()
        local c = LP.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        return h ~= nil and (h.Position - HEAL_POS).Magnitude <= 12
    end

    FS.stealth = S
    do
        local reg = getgenv().__OhioStealthPins
        if type(reg) ~= "table" then
            reg = {}
            getgenv().__OhioStealthPins = reg
        end
        table.insert(reg, S)
    end
    onCleanup(function()
        S.unpin()
    end)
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
        if entry.favorite and (skipUntil[entry.model] or 0) <= os.clock() then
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
            local showLabel = cfg.world
                and (not cfg.worldOnlyFav or entry.favorite)
                and entry.dist <= (cfg.maxDist > 0 and cfg.maxDist or math.huge)
            if showLabel then
                seen[entry.model] = true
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
        warn("[LeanHub] refresh: " .. tostring(err))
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
-- Legit: MapInfo (избранное на игровой карте) + кнопка Players на карте
---------------------------------------------------------------------------

FS.mapInfoState = FS.mapInfoState or {
    favFrames = {},
    playerFrames = {},
    container = nil,
    playersToggle = nil,
    displayMap = nil,
    playerTemplate = nil,
    playerIcon = nil,
    warned = false,
}

function FS.setupMapInfo()
    local M = FS.mapInfoState
    local rs = game:GetService("ReplicatedStorage")

    local function clearFavFrames()
        for model, rec in pairs(M.favFrames) do
            if rec and rec.frame then
                pcall(function() rec.frame:Destroy() end)
            end
            M.favFrames[model] = nil
        end
    end

    local function clearPlayerFrames()
        for uid, rec in pairs(M.playerFrames) do
            if rec and rec.frame then
                pcall(function() rec.frame:Destroy() end)
            end
            M.playerFrames[uid] = nil
        end
    end

    local function clearAll()
        clearFavFrames()
        clearPlayerFrames()
        if M.container then
            pcall(function() M.container:Destroy() end)
            M.container = nil
        end
    end

    local function getDisplayMap()
        if type(M.displayMap) == "table" then return M.displayMap end
        local map = {}
        local models = rs:FindFirstChild("Models")
        local items = models and models:FindFirstChild("Items")
        if items then
            for _, c in ipairs(items:GetChildren()) do
                local k = norm(c.Name)
                if map[k] == nil then map[k] = c end
            end
        end
        local ios = workspace:FindFirstChild("ItemsOnSale")
        if ios then
            for _, c in ipairs(ios:GetChildren()) do
                local k = norm(c.Name)
                if map[k] == nil then map[k] = c end
            end
        end
        M.displayMap = map
        return map
    end

    local function markerColor(name)
        local n = norm(name)
        if FS.isGemLikeName(name) then return Color3.fromRGB(255, 200, 60) end
        if n:find("present", 1, true) or n:find("box", 1, true) or n:find("lucky block", 1, true) then
            return Color3.fromRGB(190, 120, 255)
        end
        if n:find("key", 1, true) then return Color3.fromRGB(80, 200, 255) end
        if n:find("map", 1, true) or n:find("marker", 1, true) then return Color3.fromRGB(100, 230, 150) end
        if n:find("gun", 1, true) or n:find("glock", 1, true) or n:find("rpg", 1, true)
            or n:find("rifle", 1, true) or n:find("sniper", 1, true) then
            return Color3.fromRGB(255, 110, 110)
        end
        return Color3.fromRGB(255, 170, 80)
    end

    local function makeFavMarker(entry, displayMap)
        local col = markerColor(entry.name)
        local frame = Instance.new("Frame")
        frame.Name = "LHFavMap"
        frame.AnchorPoint = Vector2.new(0.5, 0.5)
        frame.Size = UDim2.fromOffset(34, 34)
        frame.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
        frame.BackgroundTransparency = 0.08
        frame.BorderSizePixel = 0
        frame.Active = true
        frame.ZIndex = 8
        Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
        local stroke = Instance.new("UIStroke")
        stroke.Color = col
        stroke.Thickness = 2.5
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Parent = frame

        local vp = Instance.new("ViewportFrame")
        vp.Name = "Preview"
        vp.AnchorPoint = Vector2.new(0.5, 0.5)
        vp.Position = UDim2.fromScale(0.5, 0.5)
        vp.Size = UDim2.new(1, -6, 1, -6)
        vp.BackgroundTransparency = 1
        vp.Ambient = Color3.fromRGB(220, 220, 230)
        vp.LightColor = Color3.new(1, 1, 1)
        vp.LightDirection = Vector3.new(-1, -1, -1)
        vp.ZIndex = 9
        vp.Parent = frame

        local label = Instance.new("TextLabel")
        label.Name = "ItemLabel"
        label.AnchorPoint = Vector2.new(0.5, 0)
        label.Position = UDim2.new(0.5, 0, 1, 2)
        label.Size = UDim2.fromOffset(150, 18)
        label.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
        label.BackgroundTransparency = 0.15
        label.BorderSizePixel = 0
        label.Font = Enum.Font.GothamMedium
        label.TextSize = 11
        label.TextColor3 = col
        label.Text = tostring(entry.name)
        label.Visible = false
        label.ZIndex = 12
        label.Parent = frame
        Instance.new("UICorner", label).CornerRadius = UDim.new(0, 4)

        local template = displayMap[norm(entry.name)]
        if not template and entry.model and entry.model:IsA("Model") then
            template = entry.model
        end
        local rendered = false
        if template then
            pcall(function()
                local clone = template:Clone()
                for _, d in ipairs(clone:GetDescendants()) do
                    if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript")
                        or d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
                        d:Destroy()
                    elseif d:IsA("BasePart") then
                        d.Anchored = true
                        d.CanCollide = false
                        d.CanQuery = false
                        d.CanTouch = false
                    elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then
                        pcall(function() d.Enabled = false end)
                    end
                end
                if clone:IsA("Model") then
                    local wm = Instance.new("WorldModel")
                    wm.Parent = vp
                    clone.Parent = wm
                    local cf, size = clone:GetBoundingBox()
                    local cam = Instance.new("Camera")
                    cam.FieldOfView = 45
                    local dist = math.max(size.Magnitude * 1.25, 2)
                    cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(1, 0.6, 1.3).Unit * dist, cf.Position)
                    cam.Parent = vp
                    vp.CurrentCamera = cam
                    rendered = true
                end
            end)
        end
        if not rendered then
            local short = tostring(entry.name)
            if #short > 3 then short = string.sub(short, 1, 3) end
            local txt = Instance.new("TextLabel")
            txt.AnchorPoint = Vector2.new(0.5, 0.5)
            txt.Position = UDim2.fromScale(0.5, 0.5)
            txt.Size = UDim2.fromScale(1, 1)
            txt.BackgroundTransparency = 1
            txt.Font = Enum.Font.GothamBold
            txt.TextSize = 12
            txt.TextColor3 = col
            txt.Text = short
            txt.ZIndex = 10
            txt.Parent = frame
        end

        frame.MouseEnter:Connect(function() label.Visible = true end)
        frame.MouseLeave:Connect(function() label.Visible = false end)
        frame.Parent = M.container
        return frame
    end

    local iconFn = M.playerIcon
    if type(iconFn) ~= "function" then
        local ok, fn = pcall(function()
            return require(rs.devv).load("playerIcon")
        end)
        if ok and type(fn) == "function" then
            iconFn = fn
            M.playerIcon = fn
        end
    end

    local function ensureMapUi()
        local pg = LP:FindFirstChild("PlayerGui")
        local mapGui = pg and pg:FindFirstChild("Map")
        if not mapGui then return nil end
        local holder = mapGui:FindFirstChild("Holder")
        local mapFrame = holder and holder:FindFirstChild("Map")
        local world = mapFrame and mapFrame:FindFirstChild("World")
        local panel = world and world:FindFirstChild("Map")
        if not (holder and world and panel) then return nil end
        local markers = panel:FindFirstChild("Markers")
        if not markers then return nil end

        if not M.container or M.container.Parent ~= markers then
            local old = markers:FindFirstChild("LeanHubMapInfo")
            if old then pcall(function() old:Destroy() end) end
            if M.container then pcall(function() M.container:Destroy() end) end
            local c = Instance.new("Frame")
            c.Name = "LeanHubMapInfo"
            c.Size = UDim2.fromScale(1, 1)
            c.BackgroundTransparency = 1
            c.BorderSizePixel = 0
            c.ClipsDescendants = false
            c.ZIndex = 7
            c.Parent = markers
            M.container = c
            clearFavFrames()
            clearPlayerFrames()
        end

        local toggles = panel:FindFirstChild("Toggles")
        if toggles and (not M.playersToggle or M.playersToggle.Parent ~= toggles) then
            M.playersToggle = nil
            local oldToggle = toggles:FindFirstChild("players")
            if oldToggle then pcall(function() oldToggle:Destroy() end) end
            local friends = toggles:FindFirstChild("friends")
            if friends then
                local t = friends:Clone()
                t.Name = "players"
                t:SetAttribute("LeanHubMap", true)
                t.LayoutOrder = 100
                t.Size = UDim2.new(0, 110, 1, 0)
                local lbl = t:FindFirstChild("Label")
                if lbl then
                    lbl.Text = "Players"
                    lbl.Size = UDim2.new(0, 120, 1, 0)
                end
                local btn = t:FindFirstChild("Button")
                if btn and btn:IsA("GuiButton") then
                    btn.Activated:Connect(function()
                        cfg.mapPlayers = not cfg.mapPlayers
                        pcall(function()
                            local opt = Options and Options.MapPlayers
                            if opt and opt.SetValue then opt:SetValue(cfg.mapPlayers) end
                        end)
                        scheduleConfigSave(0.35)
                    end)
                end
                t.Parent = toggles
                M.playersToggle = t
            end
        end
        if M.playersToggle then
            local sel = M.playersToggle:FindFirstChild("Selected")
            if sel then
                sel.BackgroundTransparency = cfg.mapPlayers and 0 or 1
            end
        end
        return mapGui, holder, world
    end

    task.spawn(function()
        while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
            local open = false
            local ok, err = pcall(function()
                local mapGui, holder, world = ensureMapUi()
                if not mapGui then return end
                if holder.Visible ~= true then return end
                open = true
                local wx = world.Size.X.Offset
                local wz = world.Size.Y.Offset
                if wx <= 0 then wx = 1000 end
                if wz <= 0 then wz = 1000 end
                local mapScale = math.max(wx / 2522, wz / 3338)
                local function project(pos)
                    return UDim2.new(0.5, (pos.X - 976) * mapScale, 0.5, (pos.Z + 602) * mapScale)
                end

                if cfg.mapInfo then
                    local displayMap = getDisplayMap()
                    local seen = {}
                    for _, entry in ipairs(collect()) do
                        if entry.favorite then
                            local rec = M.favFrames[entry.model]
                            if not rec or not rec.frame or not rec.frame.Parent then
                                local frame = makeFavMarker(entry, displayMap)
                                rec = { frame = frame }
                                M.favFrames[entry.model] = rec
                            end
                            rec.frame.Position = project(entry.pos)
                            rec.frame.Visible = true
                            seen[entry.model] = true
                        end
                    end
                    for model, rec in pairs(M.favFrames) do
                        if not seen[model] then
                            if rec and rec.frame then pcall(function() rec.frame:Destroy() end) end
                            M.favFrames[model] = nil
                        end
                    end
                else
                    clearFavFrames()
                end

                if cfg.mapPlayers then
                    local seenP = {}
                    local template = M.playerTemplate
                    if not (template and template.Parent) then
                        local guis = rs:FindFirstChild("Guis")
                        local markerFolder = guis and guis:FindFirstChild("Markers")
                        template = markerFolder and markerFolder:FindFirstChild("player")
                        M.playerTemplate = template
                    end
                    if template then
                        for _, plr in ipairs(Players:GetPlayers()) do
                            if plr ~= LP then
                                local char = plr.Character
                                local part = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
                                if part then
                                    local uid = plr.UserId
                                    local rec = M.playerFrames[uid]
                                    if not rec or not rec.frame or not rec.frame.Parent then
                                        local frame = template:Clone()
                                        frame.Name = "LHPlayer_" .. tostring(uid)
                                        frame.Visible = true
                                        local img
                                        if iconFn then
                                            local iok, res = pcall(iconFn, uid)
                                            if iok and type(res) == "string" and res ~= "" then img = res end
                                        end
                                        if not img then
                                            img = "https://www.roblox.com/headshot-thumbnail/image?userId=" .. tostring(uid)
                                                .. "&width=150&height=150&format=png"
                                        end
                                        pcall(function() frame.Image = img end)
                                        local un = frame:FindFirstChild("Username")
                                        if un then
                                            un.Text = plr.DisplayName
                                            un.Visible = false
                                            frame.MouseEnter:Connect(function() un.Visible = true end)
                                            frame.MouseLeave:Connect(function() un.Visible = false end)
                                        end
                                        frame.Parent = M.container
                                        rec = { frame = frame }
                                        M.playerFrames[uid] = rec
                                    end
                                    rec.frame.AnchorPoint = Vector2.new(0.5, 0.5)
                                    rec.frame.Position = project(part.Position)
                                    rec.frame.Visible = true
                                    rec.frame.ZIndex = 10
                                    seenP[uid] = true
                                end
                            end
                        end
                    end
                    for uid, rec in pairs(M.playerFrames) do
                        if not seenP[uid] then
                            if rec and rec.frame then pcall(function() rec.frame:Destroy() end) end
                            M.playerFrames[uid] = nil
                        end
                    end
                else
                    clearPlayerFrames()
                end
            end)
            if not ok and not M.warned then
                M.warned = true
                warn("[LeanHub] mapinfo: " .. tostring(err))
            end
            if not open then
                clearFavFrames()
                clearPlayerFrames()
            end
            task.wait(open and 0.06 or 0.25)
        end
        clearAll()
        if M.playersToggle then
            pcall(function() M.playersToggle:Destroy() end)
            M.playersToggle = nil
        end
    end)

    onCleanup(function()
        clearAll()
        if M.playersToggle then
            pcall(function() M.playersToggle:Destroy() end)
            M.playersToggle = nil
        end
    end)
end

---------------------------------------------------------------------------
-- авто-сбор избранного (цикл 4)
---------------------------------------------------------------------------

local grabBusy = false

local firePrompt -- форвард: определена ниже, grabEntry вызывается раньше по коду
local inv -- форвард: определяется ниже (модуль инвентаря)
local discardTempPickup -- форвард: удаление временно подобранного гема/кольца

do
    -- Предмет за закрытой keycard-дверью (militaryArmory/policeArmory) или в
    -- невзорванном банке: не таймаутим и не блэклистим — ждём, пока скрипт
    -- откроет дверь/взорвёт хранилище (openKeycardDoorsStep / bankStep).
    function FS.favLockedAreaReason(model)
        if not model or not model.Parent then return nil end
        local br = workspace:FindFirstChild("BankRobbery")
        if br and br:FindFirstChild("VaultDoor") and model:IsDescendantOf(br) then
            return "bank"
        end
        local okPos, pos = pcall(function()
            return model:GetPivot().Position
        end)
        if not okPos or not pos then return nil end
        local CS = game:GetService("CollectionService")
        local okDoors, doors = pcall(function()
            return CS:GetTagged("Door")
        end)
        if not okDoors or type(doors) ~= "table" then return nil end
        for _, door in ipairs(doors) do
            local kc = door:GetAttribute("keycardName")
            if (kc == "militaryArmory" or kc == "policeArmory")
                and door:GetAttribute("isOpen") ~= true then
                local zoneName = (kc == "militaryArmory") and "MilitaryRobbery" or "ArmoryRobbery"
                local zone = workspace:FindFirstChild(zoneName)
                if zone and model:IsDescendantOf(zone) then
                    return kc
                end
                local part = door.PrimaryPart or door:FindFirstChild("Base")
                    or door:FindFirstChildWhichIsA("BasePart", true)
                local dp = (part and part.Position) or pivotPos(door)
                if dp then
                    local radius = (kc == "militaryArmory") and 80 or 70
                    if (pos - dp).Magnitude <= radius then
                        return kc
                    end
                end
            end
        end
        return nil
    end
end

-- Подбор позиции для подбора предмета с реальной линией видимости.
-- Скрытный режим ставит персонажа на 5 студов ниже предмета; для предметов
-- на полках/в витринах/за перекрытием сервер отклоняет prompt, поэтому
-- ищем ближайшую безопасную точку рядом с предметом с прямой видимостью.
FS.findPickupStandPos = function(model, pos, prompt)
    local target = (type(FS._promptWorldPosSafe) == "function" and FS._promptWorldPosSafe(prompt)) or pos
    if not target then return nil end
    local ch = LP.Character
    local hrp0 = ch and ch:FindFirstChild("HumanoidRootPart")
    local head0 = ch and ch:FindFirstChild("Head")
    local headOffset = Vector3.new(0, 1.4, 0)
    if hrp0 and head0 then
        local off = head0.Position - hrp0.Position
        if off.Magnitude > 0.5 and off.Magnitude < 4 then headOffset = off end
    end
    local exclude = {}
    if ch then table.insert(exclude, ch) end
    if model then table.insert(exclude, model) end
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.FilterDescendantsInstances = exclude
    pcall(function() rp.RespectCanCollide = true end)
    local under = pos - Vector3.new(0, 5, 0)

    -- Если из скрытой позиции под предметом луч до промпта не перекрыт,
    -- остаёмся под картой (не палимся). Меняем позицию только когда
    -- перекрытие реально мешает серверу принять PromptTriggered.
    do
        local eye = under + headOffset
        local d = target - eye
        if d.Magnitude < 0.05 or workspace:Raycast(eye, d, rp) == nil then
            return nil
        end
    end

    local function withinRange(hrp)
        local eye = hrp + headOffset
        local d = target - eye
        local dm = d.Magnitude
        if dm < 0.15 or dm > 5.4 then return false end
        return true
    end
    local function losClear(hrp)
        local eye = hrp + headOffset
        local d = target - eye
        if d.Magnitude < 0.05 then return true end
        local hit = workspace:Raycast(eye, d, rp)
        return hit == nil
    end
    local function insideSolid(hrp)
        local hits = workspace:GetPartBoundsInBox(
            CFrame.new(hrp + Vector3.new(0, 0.4, 0)), Vector3.new(1.8, 3.2, 1.8))
        for _, part in ipairs(hits) do
            if part:IsA("BasePart") and part.CanCollide and part.CanQuery then
                return true
            end
        end
        return false
    end
    local function tryCandidate(hrp)
        if not hrp then return nil end
        if (hrp - under).Magnitude < 1 then return nil end
        if not withinRange(hrp) then return nil end
        if insideSolid(hrp) then return nil end
        if losClear(hrp) then return hrp end
        return nil
    end

    local angles = { 0, 45, 90, 135, 180, 225, 270, 315 }
    -- 1) нормальная позиция на полу рядом с предметом
    for _, r in ipairs({ 2.5, 3.5, 4.5 }) do
        for _, ang in ipairs(angles) do
            local a = math.rad(ang)
            local ox, oz = math.cos(a) * r, math.sin(a) * r
            local origin = Vector3.new(target.X + ox, target.Y + 1.2, target.Z + oz)
            local hit = workspace:Raycast(origin, Vector3.new(0, -12, 0), rp)
            if hit and hit.Normal.Y > 0.5 then
                local ok = tryCandidate(hit.Position + Vector3.new(0, 3.0, 0))
                if ok then return ok end
            end
        end
    end
    -- 2) позиция рядом на высоте предмета (полка/верх этажа/витрина)
    for _, r in ipairs({ 2.5, 3.5, 4.2 }) do
        for _, dy in ipairs({ -1, 0, -2, 1 }) do
            for _, ang in ipairs(angles) do
                local a = math.rad(ang)
                local cand = Vector3.new(
                    target.X + math.cos(a) * r, target.Y + dy, target.Z + math.sin(a) * r)
                local ok = tryCandidate(cand)
                if ok then return ok end
            end
        end
    end
    return nil
end

FS.movePinnedTo = function(hrpPos)
    if not hrpPos then return false end
    local ch = LP.Character
    if not ch then return false end
    local cf = CFrame.new(hrpPos)
    local ok = pcall(function() ch:PivotTo(cf) end)
    if not ok then return false end
    local h = ch:FindFirstChild("HumanoidRootPart")
    if h then
        h.AssemblyLinearVelocity = Vector3.zero
        h.AssemblyAngularVelocity = Vector3.zero
    end
    if FS.stealth and FS.stealth.isEnabled() and FS.stealth.pin then
        FS.stealth.pin(cf)
    else
        pcall(function() TP.go(hrpPos, { up = 0 }) end)
    end
    return true
end

local function grabEntry(entry, force)
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not (hum and hrp and hum.Health > 0) then return false end
    if entry.model.Parent == nil then return true end

    local lockedArea = FS.favLockedAreaReason and FS.favLockedAreaReason(entry.model) or nil
    if lockedArea then
        skipUntil[entry.model] = math.max(skipUntil[entry.model] or 0, os.clock() + 2)
        if FS.dbg then
            FS.favWaitLog = FS.favWaitLog or setmetatable({}, { __mode = "k" })
            if (FS.favWaitLog[entry.model] or 0) <= os.clock() then
                FS.favWaitLog[entry.model] = os.clock() + 15
                pcall(FS.dbg, "GRAB", "WAIT locked area", "item=", entry.name,
                    "area=", lockedArea, "model=", tostring(entry.model.Name),
                    "ctx=", FS.dbgContext())
            end
        end
        return false
    end

    local tempOnly = isChristmasTempOnly(entry.name, entry.model)
    local beforeGuids
    if tempOnly and inv and inv.items then
        beforeGuids = {}
        local key = norm(entry.name)
        for guid, it in pairs(inv.items) do
            if norm(it.name) == key then beforeGuids[guid] = true end
        end
    end
    local function finishPickup()
        if tempOnly and discardTempPickup then
            task.wait(0.15)
            for _ = 1, 10 do
                if discardTempPickup(entry.name, beforeGuids) then break end
                task.wait(0.1)
            end
        end
        FS.dbg("GRAB", "OK", "item=", entry.name, "model=", tostring(entry.model.Name),
            "force=", tostring(force), "ctx=", FS.dbgContext())
        return true
    end

    local okPos, pos = pcall(function()
        return entry.model:GetPivot().Position
    end)
    if not okPos or not pos then
        FS.dbg("GRAB", "FAIL no pivot", "item=", entry.name, "model=", tostring(entry.model.Name))
        return false
    end
    FS.dbg("GRAB", "start", "item=", entry.name, "model=", tostring(entry.model.Name),
        "pos=", string.format("%.1f,%.1f,%.1f", pos.X, pos.Y, pos.Z),
        "force=", tostring(force), "ctx=", FS.dbgContext(), FS.dbgInvSummary())

    if FS.stealth and FS.stealth.isEnabled() then
        FS.stealth.hideAt(pos, 5)
        task.wait(0.55)
        char = LP.Character
        hum = char and char:FindFirstChildOfClass("Humanoid")
        hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and hrp and hum.Health > 0) then
            FS.stealth.unpin()
            return false
        end
    elseif cfg.autoTeleport or force then
        teleportTo(pos, 3.2)
        task.wait(0.25)
        char = LP.Character
        hum = char and char:FindFirstChildOfClass("Humanoid")
        hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not (hum and hrp and hum.Health > 0) then return false end
    end

    local prompt = entry.model:FindFirstChildWhichIsA("ProximityPrompt", true)
    if not prompt then
        FS.dbg("GRAB", "FAIL no prompt", "item=", entry.name, "model=", tostring(entry.model.Name), "ctx=", FS.dbgContext())
        return false
    end

    local okDist, dist = pcall(function()
        return (entry.model:GetPivot().Position - hrp.Position).Magnitude
    end)
    if not okDist or not dist then
        FS.dbg("GRAB", "FAIL distance calc", "item=", entry.name, "ctx=", FS.dbgContext())
        return false
    end

    local maxDist = prompt.MaxActivationDistance
    if maxDist <= 0 then maxDist = 8 end
    if dist > maxDist + 0.5 then
        FS.dbg("GRAB", "FAIL too far", "item=", entry.name, "dist=", string.format("%.1f", dist),
            "maxDist=", tostring(maxDist), "ctx=", FS.dbgContext())
        return false
    end

    -- спамим E до 5 секунд: предмет либо подберётся, либо этот экземпляр
    -- находится в недоступной локации — тогда больше его не трогаем вообще
    local deadline = os.clock() + 5
    local loopStart = os.clock()
    local movedFallback = false
    while os.clock() < deadline do
        if stopped then return false end
        if entry.model.Parent == nil then return finishPickup() end
        local pr = entry.model:FindFirstChildWhichIsA("ProximityPrompt", true)
        if pr then
            firePrompt(pr)
            if entry.model.Parent == nil then return finishPickup() end
            if not movedFallback and os.clock() - loopStart >= 0.9 then
                movedFallback = true
                local fb = FS.findPickupStandPos(entry.model, pos, pr)
                if fb then
                    FS.movePinnedTo(fb)
                    FS.dbg("GRAB", "reposition LOS", "item=", entry.name,
                        "model=", tostring(entry.model.Name),
                        "hrp=", string.format("%.1f,%.1f,%.1f", fb.X, fb.Y, fb.Z),
                        "ctx=", FS.dbgContext())
                    task.wait(0.12)
                end
            end
        end
        task.wait(0.15)
    end

    if entry.model.Parent == nil then return finishPickup() end

    local lockedNow = FS.favLockedAreaReason and FS.favLockedAreaReason(entry.model) or nil
    if lockedNow then
        skipUntil[entry.model] = os.clock() + 2
        if FS.dbg then
            FS.favWaitLog = FS.favWaitLog or setmetatable({}, { __mode = "k" })
            if (FS.favWaitLog[entry.model] or 0) <= os.clock() then
                FS.favWaitLog[entry.model] = os.clock() + 15
                pcall(FS.dbg, "GRAB", "timeout in locked area -> wait", "item=", entry.name,
                    "area=", lockedNow, "model=", tostring(entry.model.Name),
                    "ctx=", FS.dbgContext())
            end
        end
        return false
    end

    local fails = (FS.favFailCount[entry.model] or 0) + 1
    FS.favFailCount[entry.model] = fails
    local isTop = type(FS.isTopPingItem) == "function" and FS.isTopPingItem(entry.name) == true
    -- Рождественские гемы/кольца — временный квестовый лут: не заносим их
    -- в постоянный чёрный список и пробуем снова быстрее (например, если
    -- предмет стал доступен после открытия двери/витрины).
    local isTempGem = XMAS_GEM_NAMES[norm(entry.name)] == true
        or XMAS_RING_NAMES[norm(entry.name)] == true
    if fails >= 3 and not isTop and not isTempGem then
        local key = norm(entry.name)
        if not FS.exceptions[key] then
            FS.exceptions[key] = true
            print("[LeanHub] в чёрный список (3 неудачных попытки): " .. tostring(entry.name))
            if FS.dbg then
                pcall(FS.dbg, "GRAB", "BLACKLIST", "item=", entry.name,
                    "model=", tostring(entry.model.Name), "fails=", fails,
                    "ctx=", FS.dbgContext())
            end
            if type(scheduleConfigSave) == "function" then
                pcall(scheduleConfigSave, 0.35)
            end
        end
        skipUntil[entry.model] = os.clock() + 600
        return false
    end
    local retrySec = isTempGem and 25 or 600
    skipUntil[entry.model] = os.clock() + retrySec
    if isTempGem then
        print(string.format("[LeanHub] не подобрался за 5 c — повторю через 25 c: %s", entry.name))
    else
        print(string.format("[LeanHub] не подобрался за 5 c — повторю через 10 мин: %s", entry.name))
    end
    FS.dbg("GRAB", "FAIL timeout", "item=", entry.name, "model=", tostring(entry.model.Name),
        "dist=", string.format("%.1f", dist), "maxDist=", tostring(maxDist),
        "promptEn=", tostring(prompt.Enabled), "fails=", fails,
        "hold=", tostring(prompt.HoldDuration), "act=", tostring(prompt.ActionText),
        "topPing=", tostring(isTop), "retryIn=", retrySec,
        "ctx=", FS.dbgContext())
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
            skipUntil[entry.model] = math.max(skipUntil[entry.model] or 0, os.clock() + 8)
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
-- permanentOnly = true: только постоянное избранное (без временного рождественского)
local ownsSameKeycard -- оставлено для совместимости (дубли keycard больше не фильтруем)
local function scanLootRoots(list, permanentOnly, includeSkipped)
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
                            local fav = isFavoriteEntry(model, name)
                            if fav and permanentOnly and isChristmasTempOnly(name, model) then
                                fav = false
                            end
                            if fav and (includeSkipped or (skipUntil[model] or 0) <= os.clock())
                                and not (ownsSameKeycard and ownsSameKeycard(name)) then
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

local function collectFavorites(permanentOnly, includeSkipped)
    local list = {}
    local entities = getEntities()
    if entities then
        for _, folder in ipairs(entities:GetChildren()) do
            for _, model in ipairs(folder:GetChildren()) do
                local n = model:GetAttribute("itemName")
                if n then
                    local name = tostring(n)
                    local fav = isFavoriteEntry(model, name)
                    if fav and permanentOnly and isChristmasTempOnly(name, model) then
                        fav = false
                    end
                    if fav and not FS.exceptions[norm(name)]
                        and (includeSkipped or (skipUntil[model] or 0) <= os.clock())
                        and not (ownsSameKeycard and ownsSameKeycard(name)) then
                        local pos = pivotPos(model)
                        if pos then
                            table.insert(list, { model = model, name = name, pos = pos })
                        end
                    end
                end
            end
        end
    end
    scanLootRoots(list, permanentOnly, includeSkipped)
    return list
end

---------------------------------------------------------------------------
-- АВТОФАРМ: инвентарь и покупки (модуль по архитектуре tnt-dyn-buyer)
---------------------------------------------------------------------------

local rs = game:GetService("ReplicatedStorage")
local Signal = require(rs.devv.client.Helpers.remotes.Signal)
inv = require(rs.devv).load("v3item").inventory
local state = require(rs.devv).load("state")

do
    -- Прямая экипировка предмета в обход ограничения хотбара:
    -- inv.setEquipped() не экипирует предметы с ordered > numSlots
    -- (например, Fists/Keycard в рюкзаке), а item:SetEquipped(true)
    -- штатно запускает Holdable-контроллер и шлёт серверу equip.
    function FS.equipItemDirect(guid, item)
        if not guid or not inv or not inv.items then return nil end
        item = item or inv.items[guid]
        if not item then return nil end
        if item.equipped then return item end
        pcall(function() inv.unequipAll() end)
        task.wait(0.12)
        item = inv.items[guid]
        if not item then return nil end
        if not item.equipped and type(item.SetEquipped) == "function" then
            pcall(function() item:SetEquipped(true) end)
        end
        local deadline = os.clock() + 0.8
        while os.clock() < deadline and not stopped do
            item = inv.items[guid]
            if not item then return nil end
            if item.equipped then return item end
            task.wait(0.03)
        end
        return inv.items[guid] or item
    end

    -- Реворк инвентаря (v3item, новая система Backpack/ItemAction):
    -- кнопка "Use"/"Throw" (InventoryGestures.bindItemUse) для Consumable вызывает
    -- itemFuncs[consumableType](controller, "use", Enum.UserInputState.End, input),
    -- а для Throwable — parabolicBeam:SetOrigin/SetTarget/SetDistance/Step + controller:throw(character.RightHand).
    -- Используем тот же путь: Present открывается через openPresent(guid, stackAmmo),
    -- Throwable бросается через parabolicBeam + controller.throw (штатный throwItem).
    local consumableFuncs = {}
    local consumableFuncsFolder = nil

    local function getConsumableFunc(consumableType)
        if type(consumableType) ~= "string" or consumableType == "" then return nil end
        local cached = consumableFuncs[consumableType]
        if cached ~= nil then
            if cached == false then return nil end
            return cached
        end
        if not consumableFuncsFolder then
            pcall(function()
                consumableFuncsFolder = rs.devv.client.Objects.v3item.bin.Consumable.modules.controller.modules.itemFuncs
            end)
        end
        local mod = consumableFuncsFolder and consumableFuncsFolder:FindFirstChild(consumableType)
        if not mod then
            consumableFuncs[consumableType] = false
            return nil
        end
        local ok, fn = pcall(require, mod)
        if ok and type(fn) == "function" then
            consumableFuncs[consumableType] = fn
            return fn
        end
        consumableFuncs[consumableType] = false
        return nil
    end

    local function activeController(guid, needBeam)
        local item = inv.items and inv.items[guid]
        if not item or not item.equipped then return nil end
        local ctrl = item.controller
        if not ctrl or ctrl.item ~= item or ctrl._itemLifecycle == nil then return nil end
        if needBeam and not ctrl.parabolicBeam then return nil end
        return item, ctrl
    end

    local function equipForAction(guid, needBeam)
        local item = inv.items and inv.items[guid]
        if not item or item.isStashed then return nil end
        local wasEquipped = item.equipped == true
        if not wasEquipped then
            pcall(function() inv.setEquipped(guid) end)
        end
        local deadline = os.clock() + 1.6
        while os.clock() < deadline and not stopped do
            local it, ctrl = activeController(guid, needBeam)
            if it then
                if not wasEquipped then task.wait(0.12) end
                return it, ctrl
            end
            if not inv.items[guid] then return nil end
            task.wait(0.03)
        end
        -- прямой fallback (как в FS.equipItemDirect)
        pcall(function() inv.unequipAll() end)
        task.wait(0.1)
        item = inv.items[guid]
        if not item or item.isStashed then return nil end
        if not item.equipped and type(item.SetEquipped) == "function" then
            pcall(function() item:SetEquipped(true) end)
        end
        deadline = os.clock() + 1.2
        while os.clock() < deadline and not stopped do
            local it, ctrl = activeController(guid, needBeam)
            if it then
                task.wait(0.12)
                return it, ctrl
            end
            if not inv.items[guid] then return nil end
            task.wait(0.03)
        end
        return nil
    end

    function FS.useItemViaUseButton(guid)
        local item = inv.items and inv.items[guid]
        if not item then return false, "no item", nil end
        if item.type ~= "Consumable" then
            return false, "not Consumable (type=" .. tostring(item.type) .. ")", nil
        end
        local consumableType = item.consumableType
        local fn = getConsumableFunc(consumableType)
        if not fn then
            return false, "no itemFunc for " .. tostring(consumableType), nil
        end
        local it, ctrl = equipForAction(guid, false)
        if not it or not ctrl then
            return false, "equip failed", nil
        end
        local beforeAmmo = tonumber(it.ammoManager and it.ammoManager.ammo) or 1
        local ok, err = pcall(fn, ctrl, "use", Enum.UserInputState.End, nil)
        if not ok then
            return false, tostring(err), { consumableType = consumableType, ammoBefore = beforeAmmo }
        end
        return true, nil, { consumableType = consumableType, ammoBefore = beforeAmmo, equipped = true }
    end

    function FS.throwItemViaUseButton(guid, targetPos)
        local item = inv.items and inv.items[guid]
        if not item then return false, "no item", nil end
        if item.type ~= "Throwable" then
            return false, "not Throwable (type=" .. tostring(item.type) .. ")", nil
        end
        local ammoBefore = tonumber(item.ammoManager and item.ammoManager.ammo) or 0
        if ammoBefore < 1 then
            return false, "ammo=0", { ammoBefore = ammoBefore, ammoAfter = ammoBefore }
        end
        local char = LP.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hand = char and char:FindFirstChild("RightHand")
        if not hrp or not hand then
            return false, "no character/RightHand", { ammoBefore = ammoBefore, ammoAfter = ammoBefore }
        end
        local it, ctrl = equipForAction(guid, true)
        if not it or not ctrl then
            return false, "equip failed", { ammoBefore = ammoBefore, ammoAfter = ammoBefore }
        end
        char = LP.Character
        hrp = char and char:FindFirstChild("HumanoidRootPart")
        hand = char and char:FindFirstChild("RightHand")
        if not hrp or not hand then
            return false, "character lost", { ammoBefore = ammoBefore, ammoAfter = ammoBefore, equipped = true }
        end
        local origin = hand.Position
        local target = targetPos or hrp.Position
        if (origin - target).Magnitude < 0.05 then
            target = target + Vector3.new(0, -0.5, 0)
        end
        local throwDist = tonumber(ctrl.baseItem and ctrl.baseItem.throwDist) or THROW_DIST or 40
        if throwDist <= 0 then throwDist = 40 end
        local info = {
            ammoBefore = ammoBefore,
            ammoAfter = ammoBefore,
            origin = origin,
            target = target,
            throwDist = throwDist,
            equipped = true,
        }
        local pb = ctrl.parabolicBeam
        local okBeam, beamErr = pcall(function()
            pb:SetOrigin(origin)
            pb:SetTarget(target)
            pb:SetDistance(throwDist)
            pb:Step()
        end)
        if not okBeam then
            return false, "parabolicBeam: " .. tostring(beamErr), info
        end
        -- Throwable-контроллер хранит модуль throw как функцию (a1=self, instance=hand):
        -- вызывать нужно ТОЛЬКО как метод `ctrl:throw(hand)`. Вызов `ctrl.throw(hand)`
        -- передаёт RightHand в a1 -> ошибка `_itemLifecycle is not a valid member of RightHand`.
        local okThrow, throwErr = pcall(function()
            ctrl:throw(hand)
        end)
        if not okThrow then
            return false, "throw: " .. tostring(throwErr), info
        end
        local removed = false
        local deadline = os.clock() + 0.8
        while os.clock() < deadline and not stopped do
            local cur = inv.items[guid]
            if not cur then
                removed = true
                info.ammoAfter = 0
                break
            end
            local a = tonumber(cur.ammoManager and cur.ammoManager.ammo)
            if a then info.ammoAfter = a end
            if info.ammoAfter < ammoBefore then break end
            task.wait(0.03)
        end
        info.removed = removed
        if not (removed or info.ammoAfter < ammoBefore) then
            return false, "no ammo change", info
        end
        return true, nil, info
    end
end

local function money()
    local ok, m = pcall(function()
        return state.data.money
    end)
    return ok and m or -1
end

---------------------------------------------------------------------------
-- Авто-аренда дома при инжекте: если своего дома нет — арендует ближайший
-- свободный участок за $300 сразу, как только хватает денег.
---------------------------------------------------------------------------

do
    local RENT_COST = 300
    local function findMyHouseZone()
        local plots = workspace:FindFirstChild("HousingPlots")
        if not plots then return nil end
        for _, zone in ipairs(plots:GetChildren()) do
            if zone:GetAttribute("owner") == LP.UserId then return zone end
        end
        return nil
    end
    local function findNearestFreeZoneForRent()
        local plots = workspace:FindFirstChild("HousingPlots")
        if not plots then return nil end
        local from = playerPos()
        local best, bestDist, bestPos
        for _, zone in ipairs(plots:GetChildren()) do
            local owner = zone:GetAttribute("owner")
            if owner == nil or owner == 0 or owner == false or owner == "" then
                local sign = zone:FindFirstChild("Sign")
                local pos
                if sign then
                    if sign:IsA("BasePart") then
                        pos = sign.Position
                    else
                        local pp = sign.PrimaryPart or sign:FindFirstChildWhichIsA("BasePart", true)
                        pos = pp and pp.Position or pivotPos(sign)
                    end
                end
                pos = pos or pivotPos(zone)
                if pos then
                    local d = (pos - from).Magnitude
                    if not bestDist or d < bestDist then
                        best, bestDist, bestPos = zone, d, pos
                    end
                end
            end
        end
        return best, bestPos
    end

    FS.autoRentHouseStep = function()
        -- В ServerHop-режиме тоже арендуем дом на сервере (нужен Gem Cabinet),
        -- вызов идёт из hop-цикла; spy-режим по-прежнему не трогаем.
        if spyMode or SPY_ACTIVE then return false end

        -- Повторяем клиентскую часть игрового triggerSign после аренды:
        -- без ClientHouse.house = zone BuildDetection не считает дом своим,
        -- а меню/стройка работают не полностью («дом не заклаймился»).
        local function syncClientHouse(zone)
            local ok = pcall(function()
                local ch = require(game:GetService("ReplicatedStorage").devv.client.Handlers.ClientHouse)
                if type(ch) ~= "table" then return false end
                local changed = ch.house ~= zone
                ch.house = zone
                if ch.UpdateData then
                    ch:UpdateData()
                end
                if changed and ch.Permissions and ch.Permissions.resetPermissions then
                    ch.Permissions:resetPermissions("house")
                end
                return true
            end)
            return ok == true
        end

        local myHouse = findMyHouseZone()
        if myHouse then
            if syncClientHouse(myHouse) then
                return true
            end
            FS.houseRentCd = os.clock() + 1.5
            return false
        end
        if (FS.houseRentCd or 0) > os.clock() then return false end
        local m = money()
        if m < RENT_COST then
            -- денег пока нет — проверим снова чуть позже (первая возможность)
            FS.houseRentCd = os.clock() + 1.5
            return false
        end
        local zone, standPos = findNearestFreeZoneForRent()
        if not zone then
            FS.houseRentCd = os.clock() + 5
            return false
        end
        local char = LP.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not (char and hrp and standPos) then
            FS.houseRentCd = os.clock() + 1.5
            return false
        end
        local origCF = hrp.CFrame

        -- скрытно: под картой под стойкой аренды (Sign) перед вызовом rentHouse
        if FS.stealth and FS.stealth.isEnabled() then
            FS.stealth.hideAt(standPos, 5)
            task.wait(0.5)
        else
            TP.go(standPos, { offset = 3, face = standPos, up = 0.8 })
            task.wait(0.35)
        end
        if stopped or dead() then
            if cfg.farm and FS.stealth and FS.stealth.isEnabled() then
                FS.stealth.safeZone()
            else
                pcall(function()
                    local c2 = LP.Character
                    if c2 == char and c2 and c2.Parent then
                        c2:PivotTo(origCF)
                    end
                end)
            end
            return false
        end

        local ok, res = pcall(function()
            return Signal.InvokeServer("rentHouse", zone)
        end)
        task.wait(0.2)

        -- возвращаемся в сейф-зону только при включённом AutoFarm; без него
        -- возвращаемся на исходную позицию (потом task перейдёт к Gem Cabinet/магазину)
        if cfg.farm and FS.stealth and FS.stealth.isEnabled() then
            FS.stealth.safeZone()
        else
            pcall(function()
                local c2 = LP.Character
                local h2 = c2 and c2:FindFirstChild("HumanoidRootPart")
                if c2 == char and c2 and c2.Parent and h2 then
                    c2:PivotTo(origCF)
                    h2.AssemblyLinearVelocity = Vector3.zero
                end
            end)
        end

        if ok and res then
            syncClientHouse(zone)
            FS.houseRentCd = 0
            print(string.format("[LeanHub] дом арендован: %s ($%d)", zone.Name, RENT_COST))
            FS.dbg("HOUSE_RENT", "rented", "zone=", tostring(zone.Name), "cost=", RENT_COST,
                "ctx=", FS.dbgContext())
            pcall(function()
                if not Fluent.Unloaded then
                    Fluent:Notify({ Title = "Дом", Content = "Арендован " .. zone.Name .. " (-$" .. RENT_COST .. ")", Duration = 2.5 })
                end
            end)
            return true
        end
        print("[LeanHub] не удалось арендовать дом (" .. tostring(zone.Name) .. "): " .. tostring(res))
        FS.dbg("HOUSE_RENT", "FAILED", "zone=", tostring(zone.Name), "res=", tostring(res),
            "ctx=", FS.dbgContext())
        FS.houseRentCd = os.clock() + 8
        return false
    end

    task.spawn(function()
        -- аренда только через 2 секунды после входа на сервер
        task.wait(2)
        while not stopped do
            if not hopMode and not spyMode and not SPY_ACTIVE then
                local done = false
                pcall(function()
                    done = FS.autoRentHouseStep()
                end)
                if done then
                    if not cfg.farm and type(FS.goToGemCabinetOrShop) == "function" then
                        pcall(FS.goToGemCabinetOrShop)
                    end
                    break
                end
            end
            task.wait(1.5)
        end
    end)
end

-- удалить из инвентаря только что подобранный временный гем/кольцо
discardTempPickup = function(name, beforeGuids)
    if not inv or not inv.items then return nil end
    local key = norm(name)
    for guid, it in pairs(inv.items) do
        if norm(it.name) == key and not (beforeGuids and beforeGuids[guid]) then
            pcall(function()
                Signal.FireServer("removeItem", guid, true)
            end)
            pcall(function()
                inv.remove(guid)
            end)
            print("[LeanHub] временный предмет выброшен: " .. tostring(name))
            return guid
        end
    end
    return nil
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

-- дубли именно Keycard не собираем: такой же keycard уже в инвентаре.
-- Ключи (Helicopter Key, Cruiser Key и т.п. — keyfob) сюда не попадают.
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
    FS.dbg("BUYER", "start", "item=", tostring(itemName), "want=", tostring(want),
        "owned=", tostring(countOwned(itemName)), "ctx=", FS.dbgContext(), FS.dbgInvSummary())

    local ok, res = pcall(function()
        local ownedBefore = countOwned(itemName)
        if ownedBefore >= want then
            return true, "have"
        end
        local bought = ownedBefore
        local need = want - ownedBefore
        local fails = 0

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
        FS.dbg("BUYER", "display", "item=", tostring(itemName), "cost=", tostring(cost),
            "disp=", string.format("%.1f,%.1f,%.1f", dispPos.X, dispPos.Y, dispPos.Z),
            "ctx=", FS.dbgContext())
        if FS.stealth and FS.stealth.isEnabled() then
            -- скрытно: под картой прямо под витриной (сервер принимает покупку с 5-6 студов)
            FS.stealth.hideAt(dispPos, 5)
            task.wait(0.55)
        else
            local flat = Vector3.new(dispPos.X - r0.Position.X, 0, dispPos.Z - r0.Position.Z)
            local dir = flat.Magnitude > 0.5 and flat.Unit or Vector3.new(0, 0, 1)
            TP.go(Vector3.new(dispPos.X - dir.X * 5, dispPos.Y + 2.8, dispPos.Z - dir.Z * 5), {
                face = Vector3.new(dispPos.X, dispPos.Y + 2.8, dispPos.Z),
            })
            task.wait(0.4)
        end

        -- сам предмет, если ещё не куплен
        if countOwned(itemName) == 0 then
            local before = money()
            local rok, r1 = pcall(function()
                return Signal.InvokeServer("attemptPurchase", itemName, false, nil)
            end)
            if rok and r1 == true then
                bought += 1
                FS.stats.buys += 1
                FS.dbg("BUYER", "attemptPurchase ok", "item=", tostring(itemName),
                    "moneyBefore=", tostring(before), "moneyAfter=", FS.dbgMoney())
                task.wait(0.5)
            elseif before - money() >= cost then
                -- деньги списались, а ответ странный — считаем купленным
                bought += 1
                FS.stats.buys += 1
                FS.dbg("BUYER", "attemptPurchase weird reply but money deducted", "item=", tostring(itemName),
                    "reply=", tostring(r1), "moneyBefore=", tostring(before), "moneyAfter=", FS.dbgMoney())
                task.wait(0.5)
            else
                fails += 1
                FS.dbg("BUYER", "attemptPurchase FAILED", "item=", tostring(itemName),
                    "ok=", tostring(rok), "reply=", tostring(r1),
                    "moneyBefore=", tostring(before), "moneyAfter=", FS.dbgMoney())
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
                FS.dbg("BUYER", "attemptPurchaseAmmo ok", "item=", tostring(itemName),
                    "guid=", tostring(guid), "bought=", bought, "money=", FS.dbgMoney())
                pcall(function()
                    local it = guid and inv.get(guid)
                    if it and it.ammoManager then
                        it.ammoManager:setAmmo(it.ammoManager.ammo + 1)
                    end
                end)
                task.wait(0.3)
            else
                fails += 1
                FS.dbg("BUYER", "attemptPurchaseAmmo FAILED", "item=", tostring(itemName),
                    "ok=", tostring(rok), "reply=", tostring(r2), "fails=", fails,
                    "bought=", bought, "money=", FS.dbgMoney())
                task.wait(0.3)
            end
        end

        return bought > ownedBefore, string.format("bought %d/%d", math.max(0, bought - ownedBefore), need)
    end)

    Buyer.busy = false
    if FS.stealth and FS.stealth.isEnabled() then
        FS.stealth.safeZone()
    end
    if not ok then
        warn("[LeanHub] buyer: " .. tostring(res))
        FS.dbg("BUYER", "ERROR", "item=", tostring(itemName), "err=", tostring(res), "ctx=", FS.dbgContext())
        return false, tostring(res)
    end
    FS.dbg("BUYER", "done", "item=", tostring(itemName), "want=", tostring(want),
        "pcallOk=", tostring(ok), "result=", tostring(res),
        "owned=", tostring(countOwned(itemName)), "ctx=", FS.dbgContext(), FS.dbgInvSummary())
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
            FS.lastToastText = text
            FS.lastToastAt = os.clock()
            local stolen = text:match("^You stole the (.+)!$")
            if stolen and FS.dbg then
                FS.dbg("STEAL", "toast", "item=", stolen, "ctx=", FS.dbgContext())
            end
            local item = text:match("pick up any more of the%s+(.+)$")
                or text:match("any more of the%s+(.+)$")
            if item then
                item = item:gsub("%s+$", "")
                if not FS.exceptions[norm(item)] then
                    FS.exceptions[norm(item)] = true
                    print("[LeanHub] исключение: больше не подбираю «" .. item .. "»")
                end
            end
        end)
    end)
    if not okHook then
        warn("[LeanHub] хук тостов не установлен: " .. tostring(errHook))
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

-- Позиция промпта для наведения камеры при hold>0.
FS._promptWorldPosSafe = function(prompt)
    local parent = prompt and prompt.Parent
    if not parent then return nil end
    if parent:IsA("BasePart") then return parent.Position end
    if parent:IsA("Attachment") then return parent.WorldPosition end
    local ok, pos = pcall(function()
        return parent:GetPivot().Position
    end)
    return ok and pos or nil
end

-- Временно переводит камеру в Scriptable и наводит на цель, чтобы движок
-- гарантированно показал промпт (PromptShown) даже в скрытном режиме.
FS._aimPromptCamera = function(targetPos)
    local cam = workspace.CurrentCamera
    if not cam then return nil end
    local prev = cam.CameraType
    if targetPos then
        local ch = LP.Character
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        local camPos = cam.CFrame.Position
        if hrp then
            local to = targetPos - (hrp.Position + Vector3.new(0, 1.5, 0))
            if to.Magnitude > 0.1 then
                camPos = hrp.Position - to.Unit * 5 + Vector3.new(0, 1.5, 0)
            end
        end
        pcall(function() cam.CameraType = Enum.CameraType.Scriptable end)
        pcall(function() cam.CFrame = CFrame.lookAt(camPos, targetPos) end)
    end
    return prev or Enum.CameraType.Custom
end

FS._restorePromptCamera = function(prev)
    pcall(function()
        local cam = workspace.CurrentCamera
        if cam then cam.CameraType = prev or Enum.CameraType.Custom end
    end)
end

firePrompt = function(prompt, opts)
    if not prompt then return false end
    opts = opts or {}
    local hold = tonumber(prompt.HoldDuration) or 0
    if hold > 0 then
        -- Новый фикс Ohio: fireproximityprompt на hold>0 сервер отклоняет.
        -- Рабочий обход: InputHoldBegin + ожидание полного HoldDuration
        -- (движок сам шлёт Triggered по завершении удержания).
        if prompt.Enabled == false then return false end
        local targetPos = FS._promptWorldPosSafe(prompt)
        local prevCam = FS._aimPromptCamera(targetPos)
        local wasEnabled = prompt.Enabled
        pcall(function() prompt.Enabled = false end)
        task.wait(0.06)
        pcall(function() prompt.Enabled = true end)
        task.wait(0.14)
        local ok = pcall(function() prompt:InputHoldBegin() end)
        local aborted = false
        if ok then
            local deadline = os.clock() + hold + (tonumber(opts.extraWait) or 0.3)
            while os.clock() < deadline do
                if opts.abort and opts.abort() then
                    aborted = true
                    break
                end
                task.wait(0.05)
            end
            if aborted then
                pcall(function() prompt:InputHoldEnd() end)
            end
        end
        if prompt.Parent and wasEnabled == false then
            pcall(function() prompt.Enabled = false end)
        end
        FS._restorePromptCamera(prevCam)
        return ok and not aborted
    end
    local ok = pcall(function()
        fireproximityprompt(prompt)
    end)
    if not ok then
        pcall(function()
            prompt:InputHoldBegin()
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
        print("[LeanHub] закупаю динамит...")
        Buyer.ensure("TNT", 5)
    end
    return getTntItem() ~= nil
end

-- Бросок TNT через штатный Throwable-контроллер (Use/Throw API реворкнутого инвентаря)
local function throwTNTAt(target)
    local it = getTntItem()
    if not it then
        FS.dbg("TNT", "throw aborted: no TNT in inventory cache", "target=",
            string.format("%.1f,%.1f,%.1f", target.X, target.Y, target.Z),
            "ctx=", FS.dbgContext(), FS.dbgInvSummary())
        return false
    end
    local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not r then
        FS.dbg("TNT", "throw aborted: no character root", "ctx=", FS.dbgContext())
        return false
    end

    local guid = it.guid
    local ok, err, info = FS.throwItemViaUseButton(guid, target)
    info = info or {}
    local origin = info.origin
    local throwDist = tonumber(info.throwDist) or THROW_DIST or 40
    local d = 0
    if origin then
        d = math.min((origin - target).Magnitude, throwDist)
    end
    local ammoBefore = tostring(info.ammoBefore or "?")
    local ammoAfter = tostring(info.ammoAfter or "?")

    FS.dbg("TNT", "throw", "ok=", tostring(ok), "used=", tostring(ok), "guid=", tostring(guid),
        "ammo=", ammoBefore .. "->" .. ammoAfter, "eq=", tostring(info.equipped == true),
        "d=", string.format("%.1f", d),
        "origin=", origin and string.format("%.1f,%.1f,%.1f", origin.X, origin.Y, origin.Z) or "?",
        "target=", string.format("%.1f,%.1f,%.1f", target.X, target.Y, target.Z),
        "err=", tostring(err), "ctx=", FS.dbgContext())
    if ok then
        print(string.format("[LeanHub] TNT брошен (d=%.0f), money=%d", d, money()))
    else
        print(string.format("[LeanHub] TNT НЕ брошен (d=%.0f, err=%s)", d, tostring(err)))
    end
    task.wait(FS.jitter(0.32, 0.2))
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
        if FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then
            if door.Parent == nil then return true end
        end

        if not ensureTNT() then
            FS.dbg("BANK_VAULT", "no TNT after ensureTNT — wait", "try=", tries, "ctx=", FS.dbgContext())
            task.wait(2)
            continue
        end

        local pos = pivotPos(door)
        if not pos then return door.Parent == nil end

        local prompt = door:FindFirstChildWhichIsA("ProximityPrompt", true)
        if prompt and prompt.Enabled then
            if FS.stealth and FS.stealth.isEnabled() then
                FS.stealth.hideAt(pos, 5)
                task.wait(0.55)
            else
                TP.go(pos, { offset = 6 })
            end
            FS.dbg("BANK_VAULT", "prompt try", "try=", tries,
                "door=", string.format("%.1f,%.1f,%.1f", pos.X, pos.Y, pos.Z),
                "ctx=", FS.dbgContext(), FS.dbgInvSummary())
            firePrompt(prompt)
            -- не прерываем ожидание по healthLow: взрыв TNT сам снимает 20 HP,
            -- а дверь может открыться в том же/следующем кадре
            if waitFor(function()
                return door.Parent == nil
            end, 12, 0.5) then
                FS.stats.vaults += 1
                FS.dbg("BANK_VAULT", "OPENED by prompt", "try=", tries, "ctx=", FS.dbgContext())
                return true
            end
        end

        -- запасной путь: бросок TNT в дверь
        if not alive() then return false end
        if FS.stealth and FS.stealth.isEnabled() then
            -- старая проверенная точка броска под картой (TNT летит в дверь)
            FS.stealth.hideAt(pos, 14)
            task.wait(0.5)
        else
            TP.go(pos, { offset = 12 })
            -- TNT только после 0.5 с после ТП; удерживаем позицию, чтобы персонаж не съехал
            local holdUntil = os.clock() + 0.5
            while os.clock() < holdUntil and not stopped do
                TP.go(pos, { offset = 12 })
                task.wait(0.05)
            end
        end
        if stopped or dead() or healthLow() then return false end
        FS.dbg("BANK_VAULT", "TNT try", "try=", tries,
            "door=", string.format("%.1f,%.1f,%.1f", pos.X, pos.Y, pos.Z),
            "ctx=", FS.dbgContext(), FS.dbgInvSummary())
        local thrown = throwTNTAt(pos)
        if thrown and FS.stealth and FS.stealth.isEnabled() and FS.stealth.freezeAirSafe then
            -- TNT уже выпущен сервером: уходим в открытый воздух далеко от взрыва
            -- (60+ студов от двери), замораживаемся там, чтобы взрыв не задел
            -- и не сдул персонажа в бездну. Ждём чуть-чуть, чтобы сервер успел
            -- принять throwItem со старой позиции руки.
            task.wait(0.45)
            if stopped or dead() then return false end
            FS.stealth.freezeAirSafe(pos, 60, 66)
            task.wait(0.15)
        end
        -- ждём исчезновения двери даже при просевшем HP (взрыв TNT мог задеть игрока)
        if waitFor(function()
            return door.Parent == nil
        end, 10, 0.5) then
            FS.stats.vaults += 1
            FS.dbg("BANK_VAULT", "OPENED by TNT", "try=", tries, "ctx=", FS.dbgContext())
            return true
        end
    end
    FS.dbg("BANK_VAULT", "FAILED all tries", "maxTries=", maxTries,
        "doorStill=", tostring(door.Parent ~= nil), "ctx=", FS.dbgContext())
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

local function bankLootFavorites(includeSkipped)
    local list = {}
    local br = workspace:FindFirstChild("BankRobbery")
    if not br then return list end
    for _, entry in ipairs(collectFavorites(nil, includeSkipped)) do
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
    local br = workspace:FindFirstChild("BankRobbery")
    if not br then return false end
    -- хранилище уже открыто (дверь исчезла), деньги есть — лутаем сразу, игнорируя кулдаун
    if bankCash() and bankDoor() == nil then return true end
    if (FS.cooldown.bank or 0) > os.clock() then return false end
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
        FS.dbg("BANK", "vault detected", "doorPos=", tostring(pivotPos(door)),
            "bankCashAttr=", tostring(LP:GetAttribute("bankCash")),
            "ctx=", FS.dbgContext(), FS.dbgInvSummary())
        if not ensureTNT() then
            print("[LeanHub] банк: нет TNT — не могу открыть хранилище")
            FS.dbg("BANK", "no TNT — cannot crack vault", "ctx=", FS.dbgContext(), FS.dbgInvSummary())
            FS.cooldown.bank = os.clock() + 15
            return
        end
        print("[LeanHub] банк: взламываю хранилище")
        local opened = crackVaultDoor(door, 3)
        if not opened and door.Parent ~= nil then
            FS.cooldown.bank = os.clock() + 20
        end
        FS.dbg("BANK", "vault crack result", "opened=", tostring(opened),
            "doorStill=", tostring(door.Parent ~= nil), "ctx=", FS.dbgContext())
        FS.bank.phase = "loot"
        return
    end

    -- ПРИОРИТЕТ после взрыва банка: сначала избранные гемы/предметы внутри банка
    -- (лутаем по очереди), и только когда их не осталось — собираем деньги.
    local loot = bankLootFavorites()
    if #loot > 0 then
        FS.bank.phase = "loot"
        -- избранные гемы/ценности первыми, остальное избранное — следом
        table.sort(loot, function(a, b)
            local ga, gb = FS.isGemLikeName(a.name) and 0 or 1, FS.isGemLikeName(b.name) and 0 or 1
            if ga ~= gb then return ga < gb end
            return (a.pos - playerPos()).Magnitude < (b.pos - playerPos()).Magnitude
        end)
        local entry = loot[1]
        FS.dbg("BANK_LOOT", "prioritized favorite before cash", "item=", entry.name,
            "remaining=", #loot, "bankCash=", tostring(LP:GetAttribute("bankCash")),
            "ctx=", FS.dbgContext())
        if grabEntry(entry, true) then
            FS.stats.grabbed += 1
            print("[LeanHub] банк: забрал " .. entry.name)
            FS.dbg("BANK_LOOT", "grabbed", "item=", entry.name, "ctx=", FS.dbgContext())
            notifyFavoritePickup(entry.name)
        else
            FS.dbg("BANK_LOOT", "grab FAILED", "item=", entry.name, "ctx=", FS.dbgContext())
            skipUntil[entry.model] = math.max(skipUntil[entry.model] or 0, os.clock() + 8)
        end
        return
    end

    -- если избранный гем в банке есть, но временно в skipUntil — ждём его, деньги не лутаем раньше
    local rawLoot = bankLootFavorites(true)
    if #rawLoot > 0 then
        local e = rawLoot[1]
        if not FS.bankGemWaitLog or os.clock() >= FS.bankGemWaitLog then
            FS.bankGemWaitLog = os.clock() + 3
            FS.dbg("BANK_LOOT", "waiting skipped favorite gem before cash", "item=", e.name,
                "skipLeft=", string.format("%.1f", math.max(0, (skipUntil[e.model] or 0) - os.clock())),
                "ctx=", FS.dbgContext())
        end
        return
    end

    -- фаза 1: деньги (E спамим прямо в цикле: без повторных телепортов каждый тик)
    local cash = bankCash()
    if cash then
        FS.bank.phase = "cash"
        local prompt = cash:FindFirstChild("ProximityPrompt", true)
        local main = cash:FindFirstChild("Main") or cash
        if prompt and prompt.Enabled then
            local pos = pivotPos(main) or pivotPos(cash)
            if pos and alive() then
                local stealthFallback = false
                if FS.stealth and FS.stealth.isEnabled() then
                    -- 7 студов под деньгами: сервер принимает кассу только с этой позиции;
                    -- если пин не сработал — сразу видимый заход, из сейв-зоны не лутаем
                    local pinCF = FS.stealth.hideAt(pos, 7)
                    task.wait(0.55)
                    local cNow = LP.Character
                    local hNow = cNow and cNow:FindFirstChild("HumanoidRootPart")
                    local pinned = FS.stealth.isPinned == nil or FS.stealth.isPinned() == true
                    local hiddenOk = pinCF ~= nil and hNow ~= nil and pinned
                    if hiddenOk then
                        local dxz = Vector3.new(hNow.Position.X - pos.X, 0, hNow.Position.Z - pos.Z).Magnitude
                        local dy = math.abs(hNow.Position.Y - (pos.Y - 7))
                        hiddenOk = dxz <= 5 and dy <= 5
                    end
                    if not hiddenOk then
                        stealthFallback = true
                        if FS.stealth.unpin then pcall(FS.stealth.unpin) end
                        TP.go(pos, { offset = 5 })
                        task.wait(0.3)
                        FS.dbg("BANK_CASH", "hideAt(7) failed -> visible", "ctx=", FS.dbgContext())
                    end
                else
                    TP.go(pos, { offset = 5 })
                    task.wait(0.25) -- дать персонажу осесть: сервер иначе отклоняет нажатие
                end
                local lastBc = tonumber(LP:GetAttribute("bankCash")) or -1
                local startBc = lastBc
                local noProgress = 0
                local deadline = os.clock() + 25
                FS.dbg("BANK_CASH", "start", "bankCash=", tostring(lastBc),
                    "money=", FS.dbgMoney(),
                    "pos=", string.format("%.1f,%.1f,%.1f", pos.X, pos.Y, pos.Z),
                    "ctx=", FS.dbgContext())
                while os.clock() < deadline and not stopped and alive() and not healthLow() do
                    if FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then return end
                    local curCash = bankCash()
                    if not curCash or curCash.Parent == nil then break end
                    local curPrompt = curCash:FindFirstChild("ProximityPrompt", true)
                    if not curPrompt or not curPrompt.Enabled then break end
                    local bcRaw = LP:GetAttribute("bankCash")
                    local bcNow = tonumber(bcRaw)
                    if bcRaw ~= nil and bcNow ~= nil and bcNow <= 0 then break end
                    firePrompt(curPrompt)
                    FS.stats.cash += 1
                    task.wait(FS.jitter(0.53, 0.18)) -- клиентский кулдаун 0.5 с + джиттер
                    local bcRaw2 = LP:GetAttribute("bankCash")
                    local bcAfter = tonumber(bcRaw2)
                    if bcRaw2 ~= nil and bcAfter ~= nil then
                        if lastBc >= 0 and bcAfter < lastBc then
                            noProgress = 0
                            FS.dbg("BANK_CASH", "stolen", "before=", lastBc, "after=", bcAfter,
                                "amount=", lastBc - bcAfter, "money=", FS.dbgMoney(),
                                "ctx=", FS.dbgContext())
                        elseif lastBc >= 0 and bcAfter == lastBc then
                            noProgress += 1
                        end
                        lastBc = bcAfter
                        if bcAfter <= 0 then break end
                    else
                        noProgress += 1
                    end
                    -- если сервер не отдаёт деньги из-под карты — временно встаём у кассы
                    if noProgress >= 2 and not stealthFallback and FS.stealth and FS.stealth.isEnabled()
                        and bankCash() ~= nil then
                        stealthFallback = true
                        print("[LeanHub] банк: под картой сервер не отдаёт кассу — встаю у кассы")
                        FS.dbg("BANK_CASH", "auto-fix: stealth rejected, visible fallback",
                            "bankCash=", tostring(lastBc), "ctx=", FS.dbgContext())
                        if FS.stealth and FS.stealth.unpin then pcall(FS.stealth.unpin) end
                        TP.go(pos, { offset = 5 })
                        task.wait(0.3)
                        noProgress = 0
                    end
                    if noProgress >= 4 then break end
                end
                local bcRaw = LP:GetAttribute("bankCash")
                local bc = tonumber(bcRaw)
                FS.dbg("BANK_CASH", "finish", "start=", tostring(startBc), "end=", tostring(bcRaw),
                    "stolenTotal=", (startBc >= 0 and bc ~= nil) and tostring(startBc - bc) or "?",
                    "fallback=", tostring(stealthFallback), "money=", FS.dbgMoney(),
                    "ctx=", FS.dbgContext())
                if (bcRaw ~= nil and bc ~= nil and bc <= 0) or bankCash() == nil then
                    FS.bank.phase = "vault"
                    FS.bank.presses = 0
                    FS.bank.lastCash = nil
                elseif noProgress >= 4 then
                    -- сервер не отдаёт деньги — пауза
                    FS.cooldown.bank = os.clock() + 30
                    FS.bank.presses = 0
                    FS.bank.lastCash = nil
                else
                    FS.bank.lastCash = lastBc >= 0 and lastBc or nil
                end
                return
            end
        else
            -- промпта нет / выключен — считаем безуспешные тики
            FS.bank.presses += 1
            if FS.bank.presses == 1 or FS.bank.presses > 10 then
                FS.dbg("BANK_CASH", "prompt missing/disabled", "presses=", FS.bank.presses,
                    "prompt=", tostring(prompt ~= nil), "promptEn=", tostring(prompt and prompt.Enabled),
                    "ctx=", FS.dbgContext())
            end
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
    FS.safeFailCount = FS.safeFailCount or setmetatable({}, { __mode = "k" })
    local modelName = tostring(entry.model.Name)
    local failCount = FS.safeFailCount[entry.model] or 0

    -- Сундуки "Crack Chest" требуют отмычку: покупаем одну, если ни одной нет.
    if countOwned("Lockpick") < 1 then
        print("[LeanHub] нет отмычек — покупаю")
        FS.dbg("SAFE", "no lockpick, buying", "chest=", modelName, "ctx=", FS.dbgContext())
        Buyer.ensure("Lockpick", 1)
        if countOwned("Lockpick") < 1 then
            FS.safeCd[entry.model] = os.clock() + 20
            FS.dbg("SAFE", "buy lockpick FAILED", "chest=", modelName,
                "ctx=", FS.dbgContext(), FS.dbgInvSummary())
            return
        end
    end

    -- Берём отмычку в руку (промпт «Requires Lockpick»).
    if inv and inv.items then
        for g, it in pairs(inv.items) do
            if it and it.name == "Lockpick" then
                if not it.equipped then
                    pcall(function() inv.setEquipped(g) end)
                    task.wait(0.25)
                end
                break
            end
        end
    end

    -- целимся в часть с промптом (пивот модели может быть далеко от двери)
    local function promptPos(prompt)
        local parent = prompt.Parent
        if parent and parent:IsA("BasePart") then
            return parent.Position
        end
        if parent and parent:IsA("Attachment") then
            return parent.WorldPosition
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

    local target = promptPos(entry.prompt)
    -- Скрытно пробуем недолго; если сервер не принял промпт из-под карты
    -- (сейф не открылся), сразу же пробуем видимый способ вплотную к сейфу,
    -- не откладывая на 8-20 секунд. Со 2-й попытки сразу visible.
    local visibleFirst = failCount >= 1
    local waitAfter = visibleFirst and 0.25 or 0.55

    FS.dbg("SAFE", "attempt", "safe=", modelName, "fail=", failCount,
        "strategy=", visibleFirst and "visible_fallback" or "stealth_under",
        "target=", string.format("%.1f,%.1f,%.1f", target.X, target.Y, target.Z),
        "lockpicks=", countOwned("Lockpick"),
        "promptEn=", tostring(entry.prompt and entry.prompt.Enabled),
        "ctx=", FS.dbgContext())

    local done = false
    local fired = 0
    local usedVisible = visibleFirst
    local interrupted = false

    local function fireLoop(seconds)
        local deadline = os.clock() + seconds
        while os.clock() < deadline do
            if stopped or dead() or healthLow() then break end
            if FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then
                interrupted = true
                break
            end
            if entry.model.Parent == nil then return true end
            local pr = entry.model:FindFirstChildWhichIsA("ProximityPrompt", true)
            if not pr or pr.Enabled == false then return true end
            firePrompt(pr)
            fired += 1
            task.wait(0.15)
        end
        if safeDone() then return true end
        return false
    end

    local function placeVisible()
        if FS.stealth and FS.stealth.isPinned() then FS.stealth.unpin() end
        -- Ближе к сейфу и без смещения вверх: гарантированно в радиусе
        -- оригинального серверного ProximityPrompt.
        TP.go(target, { offset = 2, up = 1.5, face = target })
        task.wait(0.3)
    end

    if visibleFirst then
        usedVisible = true
        placeVisible()
        done = fireLoop(12)
    else
        if FS.stealth and FS.stealth.isEnabled() then
            FS.stealth.hideAt(target, 5)
            task.wait(waitAfter)
        else
            TP.go(target, { offset = 2, up = 1.5, face = target })
            task.wait(0.2)
        end
        -- Короткая скрытная попытка: не жжём 8 секунд, если сервер не принимает
        done = fireLoop(2.8)
        if not done and not interrupted and not stopped and not dead() and not healthLow() then
            usedVisible = true
            FS.dbg("SAFE", "stealth no effect -> visible fallback", "safe=", modelName,
                "fired=", fired, "ctx=", FS.dbgContext())
            placeVisible()
            done = fireLoop(12)
        end
    end

    if interrupted then
        FS.dbg("SAFE", "interrupted by urgent favorites", "safe=", modelName, "fired=", fired)
        return
    end

    if done then
        FS.doneSafes[entry.model] = true
        FS.stats.safes += 1
        FS.safeFailCount[entry.model] = nil
        print("[LeanHub] сундук открыт: " .. modelName)
        FS.dbg("SAFE", "OPENED", "safe=", modelName, "failsBefore=", failCount,
            "strategy=", usedVisible and "visible_fallback" or "stealth_under",
            "fired=", fired, "ctx=", FS.dbgContext())
    else
        local fails = failCount + 1
        FS.safeFailCount[entry.model] = fails
        local retry = fails == 1 and 8 or (fails == 2 and 20 or 45)
        FS.safeCd[entry.model] = os.clock() + retry
        local dist = "?"
        pcall(function()
            local c = LP.Character
            local h = c and c:FindFirstChild("HumanoidRootPart")
            if h then dist = string.format("%.1f", (h.Position - target).Magnitude) end
        end)
        FS.dbg("SAFE", "FAILED", "safe=", modelName, "fails=", fails, "retryIn=", retry,
            "strategy=", usedVisible and "visible_fallback" or "stealth_under",
            "fired=", fired, "dist=", dist,
            "promptEn=", tostring(entry.prompt and entry.prompt.Enabled),
            "modelParent=", tostring(entry.model.Parent ~= nil),
            "ctx=", FS.dbgContext())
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
                print("[LeanHub] (низкий HP) забрал " .. entry.name)
                notifyFavoritePickup(entry.name)
            else
                skipUntil[entry.model] = math.max(skipUntil[entry.model] or 0, os.clock() + 8)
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
            local v = tonumber(d.Value) or 0
            if v > 0 and (not best or v > best) then
                best = v
            end
        end
    end
    return best
end

local function moneyCandidates(kind)
    kind = kind or "all"
    -- CashBillboard от игры:
    --  * локальные деньги (MakeLocalCash: ATM/принтер) — MoneyLabel.Text = "$1234"
    --  * печеньки (EventGingerbread) — MoneyLabel.Text = "1234" (без $)
    local function cashBillboardInfo(model)
        -- Игровые BillboardGui/TextLabel внутри CashBundle имеют случайные имена
        -- (иногда CashBillboard/MoneyLabel, иногда GUID-имена) — ищем любой
        -- BillboardGui кроме нашей подписи OhioPickupName.
        local billboard, label
        for _, d in ipairs(model:GetDescendants()) do
            if d:IsA("BillboardGui") and d.Name ~= "OhioPickupName" then
                local lbl = d:FindFirstChildWhichIsA("TextLabel", true)
                if lbl and tostring(lbl.Text or "") ~= "" then
                    billboard, label = d, lbl
                    break
                end
            end
        end
        if not billboard or not label then return nil, nil end
        local txt = tostring(label.Text or "")
        if txt == "" then return nil, nil end
        local digits = txt:gsub("[^%d]", "")
        local num = tonumber(digits)
        if not num or num <= 0 then return nil, nil end
        if txt:match("^%s*%$") then
            return "cash", num
        end
        return "gingerbread", num
    end

    local out = {}
    local entities = getEntities()
    local folder = entities and entities:FindFirstChild("CashBundle")
    if not folder then return out end
    for _, model in ipairs(folder:GetChildren()) do
        if (FS.skipCash[model] or 0) <= os.clock() then
            -- локальные деньги/печенья (есть игровой CashBillboard) собирает
            -- отдельный параллельный поток; здесь только серверные пачки
            local billKind = cashBillboardInfo(model)
            if not billKind then
                local amt = cashAmount(model)
                if amt and (kind == "all" or kind == "cash") and amt > cfg.minCash then
                    local pos = pivotPos(model)
                    if pos then
                        table.insert(out, {
                            model = model,
                            amount = amt,
                            pos = pos,
                            isGingerbread = false,
                            isLocal = false,
                        })
                    end
                end
            end
        end
    end
    -- сначала самые крупные
    table.sort(out, function(a, b) return a.amount > b.amount end)
    return out
end

local function moneyAvailable(kind)
    return #moneyCandidates(kind or "all") > 0
end

local function moneyStep(kind)
    local function pullCashModelToPlayer(model)
        local char = LP.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return false end
        local cf = hrp.CFrame
        local ok = pcall(function()
            if model:IsA("BasePart") then
                model.CFrame = cf
                model.AssemblyLinearVelocity = Vector3.zero
                model.AssemblyAngularVelocity = Vector3.zero
            elseif model:IsA("Model") then
                model:PivotTo(cf)
                local pp = model.PrimaryPart or model:FindFirstChild("Main", true) or model:FindFirstChildWhichIsA("BasePart", true)
                if pp then
                    pp.AssemblyLinearVelocity = Vector3.zero
                    pp.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end)
        return ok
    end

    local function cashModelGone(model)
        return model.Parent == nil or not model:IsDescendantOf(game)
    end

    local function collectCashModel(entry)
        local model = entry.model
        local char = LP.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return false end
        local origPos = entry.pos or pivotPos(model)
        if not origPos then return false end
        local cd = model:FindFirstChildWhichIsA("ClickDetector", true)

        if entry.isLocal then
            -- клиентские деньги (MakeLocalCash) / печеньки (EventGingerbread):
            -- переносим модель прямо в игрока, Touched/ClickDetector сами подберут
            pullCashModelToPlayer(model)
            local deadline = os.clock() + 0.9
            while os.clock() < deadline and not stopped do
                if cashModelGone(model) then return true end
                task.wait(0.06)
            end
            local part = model:IsA("BasePart") and model
                or (model.PrimaryPart or model:FindFirstChild("Main", true) or model:FindFirstChildWhichIsA("BasePart", true))
            for _ = 1, 3 do
                if cashModelGone(model) then return true end
                if cd and getconnections then
                    for _, conn in ipairs(getconnections(cd.MouseClick)) do
                        pcall(function() conn:Fire(LP) end)
                    end
                end
                if part and hrp and type(firetouchinterest) == "function" then
                    pcall(function() firetouchinterest(part, hrp, true) end)
                    task.wait(0.05)
                    pcall(function() firetouchinterest(part, hrp, false) end)
                end
                local unt = os.clock() + 0.3
                while os.clock() < unt and not stopped do
                    if cashModelGone(model) then return true end
                    task.wait(0.05)
                end
            end
            return cashModelGone(model)
        end

        -- серверные пачки (дроп / мир): в скрытном режиме — под картой под пачкой,
        -- клик по ClickDetector; иначе как раньше — телепорт к пачке и jiggle.
        if FS.stealth and FS.stealth.isEnabled() then
            FS.stealth.hideAt(origPos, 5)
            task.wait(0.55)
            if cashModelGone(model) then return true end
            local cdS = model:FindFirstChildWhichIsA("ClickDetector", true)
            for _ = 1, 3 do
                if stopped or dead() or healthLow() then break end
                if FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then
                    return cashModelGone(model)
                end
                if cashModelGone(model) then return true end
                if cdS then
                    pcall(function() fireclickdetector(cdS) end)
                end
                local deadlineS = os.clock() + 0.45
                while os.clock() < deadlineS and not stopped do
                    if cashModelGone(model) then return true end
                    task.wait(0.06)
                end
            end
            return cashModelGone(model)
        end
        TP.go(origPos, { up = 0.8 })
        task.wait(0.4)
        if cashModelGone(model) then return true end
        local jiggle = {
            Vector3.new(1.5, 0, 0),
            Vector3.new(-1.5, 0, 1.5),
            Vector3.new(0, 0, -1.5),
            Vector3.new(1.5, 0, 1.5),
        }
        for _, off in ipairs(jiggle) do
            if stopped or dead() or healthLow() then break end
            if FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then
                return cashModelGone(model)
            end
            if cashModelGone(model) then return true end
            TP.go(origPos + off, { up = 0.8 })
            task.wait(0.35)
        end
        if cashModelGone(model) then return true end
        -- клик по ClickDetector, пока игрок рядом с пачкой
        if cd then
            pcall(function() fireclickdetector(cd) end)
        end
        if cd and getconnections then
            for _, conn in ipairs(getconnections(cd.MouseClick)) do
                pcall(function() conn:Fire(LP) end)
            end
        end
        local deadline = os.clock() + 0.5
        while os.clock() < deadline and not stopped do
            if cashModelGone(model) then return true end
            task.wait(0.06)
        end
        return cashModelGone(model)
    end

    local candidates = moneyCandidates(kind or "all")
    if #candidates == 0 then return end
    local entry = candidates[1]
    if not alive() then return end

    local got = false
    for attempt = 1, 3 do
        if stopped or dead() or healthLow() then break end
        if FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then return end
        if cashModelGone(entry.model) then
            got = true
            break
        end
        if collectCashModel(entry) then
            got = true
            break
        end
    end

    if got then
        if entry.isGingerbread then
            FS.stats.gingerbread = (FS.stats.gingerbread or 0) + 1
            print(string.format("[LeanHub] печенька подобрана: %d 🍪", entry.amount))
            FS.dbg("CASH_SERVER", "gingerbread picked", "amount=", entry.amount,
                "ctx=", FS.dbgContext())
        else
            FS.stats.money = (FS.stats.money or 0) + 1
            print(string.format("[LeanHub] пачка подобрана: $%d", entry.amount))
            FS.dbg("CASH_SERVER", "cash picked", "amount=", entry.amount,
                "ctx=", FS.dbgContext())
        end
    else
        FS.skipCash[entry.model] = os.clock() + (entry.isGingerbread and 5 or 30)
        FS.dbg("CASH_SERVER", "pick FAILED", "amount=", entry.amount,
            "isGingerbread=", tostring(entry.isGingerbread), "ctx=", FS.dbgContext())
    end
end

---------------------------------------------------------------------------
-- Параллельный сбор локальных денег/печенек (клиентские CashBundle):
-- работает в своём потоке независимо от текущего цикла АвтоФарма.
---------------------------------------------------------------------------

task.spawn(function()
    local function localBillInfo(model)
        if model:FindFirstChildWhichIsA("IntValue", true) then return nil, nil end
        local label
        for _, d in ipairs(model:GetDescendants()) do
            if d:IsA("BillboardGui") and d.Name ~= "OhioPickupName" then
                local lbl = d:FindFirstChildWhichIsA("TextLabel", true)
                if lbl and tostring(lbl.Text or "") ~= "" then
                    label = lbl
                    break
                end
            end
        end
        if not label then return nil, nil end
        local txt = tostring(label.Text or "")
        local digits = txt:gsub("[^%d]", "")
        local num = tonumber(digits)
        if not num or num <= 0 then return nil, nil end
        if txt:match("^%s*%$") then return "cash", num end
        return "gingerbread", num
    end

    local function localModelGone(model)
        return model.Parent == nil or not model:IsDescendantOf(game)
    end

    local function collectLocalCashModel(model)
        local char = LP.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return false end
        local cf = hrp.CFrame
        pcall(function()
            if model:IsA("BasePart") then
                model.CFrame = cf
                model.AssemblyLinearVelocity = Vector3.zero
                model.AssemblyAngularVelocity = Vector3.zero
            elseif model:IsA("Model") then
                model:PivotTo(cf)
                local p = model.PrimaryPart or model:FindFirstChild("Main", true) or model:FindFirstChildWhichIsA("BasePart", true)
                if p then
                    p.AssemblyLinearVelocity = Vector3.zero
                    p.AssemblyAngularVelocity = Vector3.zero
                end
            end
        end)
        local deadline = os.clock() + 0.45
        while os.clock() < deadline and not stopped do
            if localModelGone(model) then return true end
            task.wait(0.03)
        end
        local cd = model:FindFirstChildWhichIsA("ClickDetector", true)
        local part = model:IsA("BasePart") and model
            or (model.PrimaryPart or model:FindFirstChild("Main", true) or model:FindFirstChildWhichIsA("BasePart", true))
        for _ = 1, 2 do
            if localModelGone(model) then return true end
            if cd and getconnections then
                for _, conn in ipairs(getconnections(cd.MouseClick)) do
                    pcall(function() conn:Fire(LP) end)
                end
            end
            if part and hrp and type(firetouchinterest) == "function" then
                pcall(function() firetouchinterest(part, hrp, true) end)
                task.wait(0.03)
                pcall(function() firetouchinterest(part, hrp, false) end)
            end
            local unt = os.clock() + 0.2
            while os.clock() < unt and not stopped do
                if localModelGone(model) then return true end
                task.wait(0.03)
            end
        end
        return localModelGone(model)
    end

    while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
        local ok, err = pcall(function()
            if not cfg.farm or spyMode or (hopMode and not cfg.christmasMode) then return end
            local ents = getEntities()
            local folder = ents and ents:FindFirstChild("CashBundle")
            if not folder then return end
            for _, model in ipairs(folder:GetChildren()) do
                if stopped then break end
                if (FS.skipCash[model] or 0) <= os.clock() then
                    local kind, amt = localBillInfo(model)
                    if kind then
                        local eligible
                        if kind == "gingerbread" then
                            eligible = cfg.christmasMode and amt >= (tonumber(cfg.minGingerbread) or 0)
                        else
                            eligible = cfg.farmCash and amt > (tonumber(cfg.minCash) or 0)
                        end
                        if eligible then
                            if collectLocalCashModel(model) then
                                if kind == "gingerbread" then
                                    FS.stats.gingerbread = (FS.stats.gingerbread or 0) + 1
                                    print(string.format("[LeanHub] печенька подобрана: %d 🍪", amt))
                                    FS.dbg("CASH_LOCAL", "gingerbread picked", "amount=", amt,
                                        "ctx=", FS.dbgContext())
                                else
                                    FS.stats.money = (FS.stats.money or 0) + 1
                                    print(string.format("[LeanHub] пачка подобрана: $%d", amt))
                                    FS.dbg("CASH_LOCAL", "cash picked", "amount=", amt,
                                        "ctx=", FS.dbgContext())
                                end
                            else
                                FS.skipCash[model] = os.clock() + 2
                                FS.dbg("CASH_LOCAL", "pick FAILED", "kind=", kind, "amount=", amt,
                                    "ctx=", FS.dbgContext())
                            end
                        end
                    end
                end
            end
        end)
        if not ok then
            warn("[LeanHub] локальный сбор: " .. tostring(err))
            FS.dbg("ERROR", "local cash collector", "err=", tostring(err), "ctx=", FS.dbgContext())
        end
        task.wait(0.12)
    end
end)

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
    if has("rollie") or has("ring") then return "💍" end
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
    return "❔"
end

-- Discord-роли для пингов в вебхуке (скрыты в конце сообщения за ||...||).
-- Всё в do-блоке, чтобы не раздувать лимит локальных регистров main-чанка.
local favoriteWebhookPingSuffix
do
    local function cfgId(key)
        local v = cfg[key]
        if type(v) ~= "string" then return "" end
        return v:match("^%s*(.-)%s*$") or ""
    end

    local SPECIAL_ITEMS = {}
    for _, nm in ipairs({
        "Anti Matter Gem", "Bat Balloon", "Black Rose", "Blue Candy Cane", "Bunny Balloon",
        "Clover Balloon", "Dark Blue Saber", "Dark Matter Gem", "Dark Saber",
        "Diamond Banana Peel", "Diamond Glock", "Dollar Balloon", "Ghost Balloon",
        "Gold Clover Balloon", "Gold Crown", "Gold Cup", "Golden Crown", "Golden Cup",
        "Golden Rose", "Heart Balloon", "Kunai", "Nuke Launcher", "Rainbow Umbrella",
        "Skull Balloon", "Snowflake Balloon", "Spectral Scythe", "Spirit Kunai",
        "Suitcase Nuke", "Umbrella", "White Saber",
    }) do
        SPECIAL_ITEMS[norm(nm)] = true
    end

    FS.isTopPingItem = function(itemName)
        return SPECIAL_ITEMS[norm(itemName)] == true
    end

    local function findInventoryItemByName(name)
        if not inv or not inv.items then return nil end
        local n = norm(name)
        for _, it in pairs(inv.items) do
            if it and it.name and norm(it.name) == n then return it end
        end
        return nil
    end

    local function isAutoOpenBoxName(name)
        local n = norm(name)
        if n:find("component box", 1, true) or n:find("lucky block", 1, true)
            or n:find("present", 1, true) or n:find("gift", 1, true) then
            return true
        end
        local it = findInventoryItemByName(name)
        if it then
            if it.name == "Component Box" or it.consumableType == "Component Box"
                or it.consumableType == "Present" then
                return true
            end
        end
        return false
    end

    local function isGemOrValuableName(name)
        local n = norm(name)
        local it = findInventoryItemByName(name)
        if it and (it.subtype == "gem" or it.subtype == "valuable") then
            return true
        end
        -- оружие/скины с «Diamond» в названии — не гемы
        if GUN_NAMES[n] then return false end
        for _, g in ipairs(GUN_WORDS) do
            if n:find(g, 1, true) then return false end
        end
        if n == "diamond banana peel" then return false end
        if n:find("ring", 1, true) then return true end
        if XMAS_GEM_NAMES[n] or XMAS_RING_NAMES[n] then return true end
        if n == "golden cup" or n == "golden crown" then return true end
        for _, g in ipairs(GEM_WORDS) do
            if n:find(g, 1, true) then return true end
        end
        return false
    end

    favoriteWebhookPingSuffix = function(itemName)
        local n = norm(itemName)
        local mentions = {}
        local function add(id)
            if type(id) ~= "string" then return end
            id = id:match("^%s*(.-)%s*$") or ""
            if id ~= "" then
                mentions[#mentions + 1] = "<@&" .. id .. ">"
            end
        end
        local function finish()
            if #mentions == 0 then return "" end
            return "\n||" .. table.concat(mentions, " ") .. "||"
        end

        -- Временные рождественские избранные (не лежат в постоянном избранном):
        -- только Trash_ping, без Fav_gems/Non-trash и остальных.
        -- Проверяем и по имени (XMAS_GEM_NAMES/XMAS_RING_NAMES), т.к. флажок
        -- XMAS_TEMP_FAV мог сброситься между подбором и отправкой вебхука —
        -- например, Gold Bar из квеста «Rob 15 Gems».
        local inPermanentFavs = favSet[n] ~= nil
        local tempByName = XMAS_GEM_NAMES[n] == true or XMAS_RING_NAMES[n] == true
            or n:sub(-4) == "ring" or n:find(" ring", 1, true) ~= nil
        if isChristmasTempOnly(itemName) or (not inPermanentFavs and tempByName) then
            add(cfg.roleTrash)
            return finish(), false, cfgId("threadTrash"), 0x808080 -- trash: серый
        end

        -- Боксы автооткрытия (Component Box / Present / Lucky Block): только @Boxes.
        if isAutoOpenBoxName(itemName) then
            add(cfg.roleBoxes)
            return finish(), false, cfgId("threadBoxes"), 0x9B59B6 -- boxes: фиолетовый
        end

        -- Постоянное (не временное) избранное: @Fav_gems_ping для гемов/ценностей,
        -- @Non-trash_ping для всего избранного, отдельный пинг для особого списка.
        -- @Trash_ping сюда не добавляется.
        local isGemFav = isGemOrValuableName(itemName)
        if isGemFav then add(cfg.roleFavGems) end
        add(cfg.roleNonTrash)
        local isSpecial = SPECIAL_ITEMS[n] == true
        if isSpecial then add(cfg.roleTopItems) end
        -- Приоритет тредов: top → fav gems → non-trash → boxes → trash
        local threadId
        if isSpecial then
            threadId = cfgId("threadTopItems")
        elseif isGemFav then
            threadId = cfgId("threadFavGems")
        else
            threadId = cfgId("threadNonTrash")
        end
        local color
        if isSpecial then
            color = 0xFF0000      -- Top Items: красный
        elseif isGemFav then
            color = 0xFF69B4      -- Fav Gems: розовый
        else
            color = 0x8B4513      -- Non-trash: коричневый
        end
        return finish(), isSpecial, threadId, color
    end
end

function FS.discordWebhookPayload(content, tts, color)
    local text = tostring(content or "")
    local display, ping = text:match("^(.-)\n(||[^\n]+||)%s*$")
    if not display then
        display = text
        ping = nil
    end
    local payload = {
        embeds = { {
            description = display,
            color = tonumber(color) or 15844367,
        } },
        allowed_mentions = { parse = { "roles" } },
    }
    if ping and ping ~= "" then
        payload.content = ping
    end
    if tts == true then
        payload.tts = true
    end
    return payload
end

function FS.kickAlertContent(message, reason)
    local msg = tostring(message or "")
    msg = msg:gsub("[\r\n]+", " "):match("^%s*(.-)%s*$") or ""
    if msg == "" then
        local rn = tostring(reason or "")
        if rn ~= "" and rn ~= "Unknown" and rn ~= "ErrorMessage" then
            msg = "Unknown (" .. rn .. ")"
        else
            msg = "Unknown"
        end
    end
    local content = string.format(
        "🚨 Account Has Been Kicked\n======================\n👤 Player: %s\n⌛ Time: <t:%d:R>\n🆔 JobID: %s\n📝 Kick Message: %s",
        tostring(LP.Name), os.time(), tostring(game.JobId), msg
    )
    local pings = {}
    local function addPing(id)
        local s = tostring(id or ""):match("^%s*(.-)%s*$") or ""
        if s ~= "" then
            pings[#pings + 1] = "<@&" .. s .. ">"
        end
    end
    addPing(cfg.roleKick)
    local lower = string.lower(msg)
    local isBan = lower:find("ban", 1, true) ~= nil
        or lower:find("бан", 1, true) ~= nil
        or lower:find("блокиров", 1, true) ~= nil
    if isBan then
        addPing(cfg.roleBanKick)
    end
    if #pings > 0 then
        content = content .. "\n||" .. table.concat(pings, " ") .. "||"
    end
    return content, isBan
end

function FS.isTeleportFailureMessage(message)
    local low = string.lower(tostring(message or ""))
    if low == "" then return false end
    if low:find("teleport failed", 1, true) then return true end
    if low:find("teleportation failed", 1, true) then return true end
    if low:find("failed to teleport", 1, true) then return true end
    if low:find("teleport error", 1, true) then return true end
    if low:find("unknown exception", 1, true) and low:find("teleport", 1, true) then return true end
    return false
end

function FS.sendKickAlert(message, reason)
    if FS.suppressKickAlert then return false end
    -- Ошибка телепорта (например, "Teleport Failed: Unknown exception.") —
    -- это не кик/бан аккаунта, не шлём ложный алерт.
    if FS.isTeleportFailureMessage(message) then
        if FS.dbg then
            pcall(FS.dbg, "KICK", "ignored teleport failure alert",
                "message=", tostring(message), "reason=", tostring(reason))
        end
        return false
    end
    local now = os.clock()
    if FS.kickAlertSent and now - (FS.kickAlertAt or 0) < 10 then return false end
    FS.kickAlertSent = true
    FS.kickAlertAt = now
    local content, isBan = FS.kickAlertContent(message, reason)
    local fullMessage = tostring(message or "")
    local playerNames = {}
    pcall(function()
        for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
            playerNames[#playerNames + 1] = tostring(p.Name) .. "(" .. tostring(p.UserId) .. ")"
        end
    end)
    if FS.dbg then
        local statsJson = "?"
        pcall(function()
            statsJson = tostring(game:GetService("HttpService"):JSONEncode(FS.stats or {}))
        end)
        pcall(FS.dbg, "KICK", "DETAIL",
            "reason=", tostring(reason), "isBan=", tostring(isBan),
            "player=", tostring(LP.Name), "userId=", tostring(LP.UserId),
            "placeId=", tostring(game.PlaceId), "job=", tostring(game.JobId),
            "epoch=", tostring(getgenv().__OhioFarmEpoch),
            "hopMode=", tostring(hopMode), "farm=", tostring(cfg.farm),
            "farmFriendGuard=", tostring(cfg.blockFarmOnFriends ~= false),
            "farmBlockedByFriends=", tostring(FS.isFarmBlockedByFriends and FS.isFarmBlockedByFriends() or false),
            "mutualFriends=", table.concat(FS.friendMutual or {}, ";"),
            "messageRaw=", string.format("%q", fullMessage),
            "players=", table.concat(playerNames, ","),
            "stats=", statsJson,
            "ctx=", FS.dbgContext(), FS.dbgInvSummary())
    end
    if FS.dumpRecentLogs then
        pcall(FS.dumpRecentLogs, "kick reason=" .. tostring(reason))
    end
    local url = tostring(cfg.webhookUrl or ""):match("^%s*(.-)%s*$") or ""
    local threadUrl = tostring(cfg.threadWebhookUrl or ""):match("^%s*(.-)%s*$") or ""
    local kickThread = tostring(cfg.threadKick or ""):match("^%s*(.-)%s*$") or ""
    if kickThread ~= "" and threadUrl:match("^https?://[%w%.%-:]+/api/webhooks/%d+/[%w_%-]+") then
        local sep = threadUrl:find("?", 1, true) and "&" or "?"
        url = threadUrl .. sep .. "thread_id=" .. kickThread
    end
    if url == "" or url:find("YOUR-BOT-HOST", 1, true) then
        FS.dbg("KICK", "no webhook url", "message=", tostring(message), "reason=", tostring(reason))
        return false
    end
    local HttpService = game:GetService("HttpService")
    local payload
    if url:find("/api/webhooks/", 1, true) then
        payload = FS.discordWebhookPayload(content, false, 0xFF0000) -- kick/ban: красный
    else
        payload = { content = content }
        if cfg.notifySecret and cfg.notifySecret ~= "" then
            payload.secret = cfg.notifySecret
        end
    end
    local body = HttpService:JSONEncode(payload)
    local reqFn = request or http_request or syn_request
    if type(reqFn) == "function" then
        pcall(function()
            reqFn({
                Url = url, Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = body,
            })
        end)
    else
        pcall(function()
            HttpService:PostAsync(url, body, Enum.HttpContentType.ApplicationJson)
        end)
    end
    FS.dbg("KICK", "alert", "player=", tostring(LP.Name), "reason=", tostring(reason),
        "message=", tostring(message), "thread=", kickThread, "isBan=", tostring(isBan))
    return true
end

do
    FS.kickAlertSent = false
    FS.kickAlertAt = 0
    FS.kickPendingMessage = ""
    FS.kickPendingAt = 0
    FS.suppressKickAlert = false
    local PlayersSvc = game:GetService("Players")
    local GuiSvc = game:GetService("GuiService")
    local connError, connRemoving

    pcall(function()
        connError = GuiSvc.ErrorMessageChanged:Connect(function()
            local ok, err = pcall(function() return GuiSvc:GetErrorMessage() end)
            if ok and type(err) == "string" and err ~= "" then
                if FS.isTeleportFailureMessage(err) then
                    -- Не считаем ошибку телепорта киком и не оставляем её в pending
                    FS.kickPendingMessage = ""
                    FS.kickPendingAt = 0
                    if FS.dbg then
                        pcall(FS.dbg, "KICK", "ignored teleport failure ErrorMessage", "message=", err)
                    end
                    return
                end
                FS.kickPendingMessage = err
                FS.kickPendingAt = os.clock()
                if FS.dbg then
                    pcall(FS.dbg, "KICK", "ErrorMessageChanged",
                        "messageRaw=", string.format("%q", tostring(err)),
                        "ctx=", FS.dbgContext(), FS.dbgInvSummary())
                end
                FS.sendKickAlert(err, "ErrorMessage")
            end
        end)
    end)

    pcall(function()
        connRemoving = PlayersSvc.PlayerRemoving:Connect(function(plr, reason)
            if plr ~= LP then return end
            local reasonName = type(reason) == "EnumItem" and reason.Name or tostring(reason or "Unknown")
            local err = ""
            pcall(function() err = tostring(GuiSvc:GetErrorMessage() or "") end)
            local pending = FS.kickPendingMessage or ""
            if pending ~= "" and os.clock() - (FS.kickPendingAt or 0) > 20 then
                pending = ""
            end
            local msg = pending ~= "" and pending or err
            if FS.dbg then
                pcall(FS.dbg, "KICK", "PlayerRemoving",
                    "reasonName=", tostring(reasonName), "reasonRaw=", string.format("%q", tostring(reason)),
                    "errRaw=", string.format("%q", tostring(err)),
                    "pendingRaw=", string.format("%q", tostring(pending)),
                    "hopMode=", tostring(hopMode), "farm=", tostring(cfg.farm),
                    "farmBlockedByFriends=", tostring(FS.isFarmBlockedByFriends and FS.isFarmBlockedByFriends() or false),
                    "ctx=", FS.dbgContext(), FS.dbgInvSummary())
            end
            if not FS.isTeleportFailureMessage(msg) then
                if reasonName == "CreatorKick" or reasonName == "PlatformKick" or msg ~= "" then
                    FS.sendKickAlert(msg, reasonName)
                end
            end
        end)
    end)

    if type(FS.rawKick) ~= "function" then
        FS.rawKick = LP.Kick
    end
    if type(hookfunction) == "function" then
        pcall(function()
            local oldKick
            oldKick = hookfunction(LP.Kick, function(self, message, ...)
                if self == LP then
                    pcall(FS.sendKickAlert, message, "Kick")
                end
                return oldKick(self, message, ...)
            end)
            FS.kickOldFunction = oldKick
        end)
    end

    onCleanup(function()
        if connError then pcall(function() connError:Disconnect() end) end
        if connRemoving then pcall(function() connRemoving:Disconnect() end) end
        if FS.kickOldFunction then
            pcall(function()
                if type(restorefunction) == "function" then
                    restorefunction(FS.kickOldFunction)
                elseif type(hookfunction) == "function" then
                    hookfunction(LP.Kick, FS.kickOldFunction)
                end
            end)
            FS.kickOldFunction = nil
        end
    end)
end

local webhookBusy = false
local webhookQueue = {}

local function dispatchWebhook(content, tts, threadId, color)
    local threadUrl = tostring(cfg.threadWebhookUrl or ""):match("^%s*(.-)%s*$") or ""
    local threadReady = threadUrl:match("^https?://[%w%.%-:]+/api/webhooks/%d+/[%w_%-]+") ~= nil
    local useThread = threadReady and type(threadId) == "string" and threadId ~= ""
    if not cfg.webhook and not useThread then return end
    local url
    if useThread then
        local sep = threadUrl:find("?", 1, true) and "&" or "?"
        url = threadUrl .. sep .. "thread_id=" .. threadId
    else
        if not cfg.webhook then return end
        if not notifyUrlReady() then return end
        url = tostring(cfg.webhookUrl or ""):match("^%s*(.-)%s*$") or ""
    end
    local entry = { content = content, tts = tts == true, url = url, color = color }
    FS.dbg("WEBHOOK", "queue", "tts=", tostring(tts == true), "threadId=", tostring(threadId),
        "color=", tostring(color), "useThread=", tostring(useThread),
        "content=", string.sub(tostring(content), 1, 500))
    if webhookBusy then
        table.insert(webhookQueue, entry)
        return
    end
    webhookBusy = true
    task.spawn(function()
        local HttpService = game:GetService("HttpService")
        local function send(msg, useTts, targetUrl, embedColor)
            local payload
            if targetUrl:find("/api/webhooks/", 1, true) then
                payload = FS.discordWebhookPayload(msg, useTts, embedColor)
            else
                payload = {
                    content = msg,
                    allowed_mentions = { parse = { "roles" } },
                }
                if useTts then
                    payload.tts = true
                end
                if cfg.notifySecret and cfg.notifySecret ~= "" then
                    payload.secret = cfg.notifySecret
                end
            end
            local body = HttpService:JSONEncode(payload)
            local reqFn = request or http_request or syn_request
            if type(reqFn) == "function" then
                local ok, res = pcall(function()
                    return reqFn({
                        Url = targetUrl, Method = "POST",
                        Headers = { ["Content-Type"] = "application/json" },
                        Body = body,
                    })
                end)
                if ok and res and (res.StatusCode == 200 or res.StatusCode == 204) then
                    FS.dbg("WEBHOOK", "sent ok", "status=", tostring(res.StatusCode), "tts=", tostring(useTts))
                    return
                end
                warn("[LeanHub] webhook request fail: " .. tostring(res and res.StatusCode or res))
                FS.dbg("WEBHOOK", "send FAILED", "status=", tostring(res and res.StatusCode or res))
                return
            end
            local ok, err = pcall(function()
                HttpService:PostAsync(targetUrl, body, Enum.HttpContentType.ApplicationJson)
            end)
            if not ok then
                warn("[LeanHub] webhook: " .. tostring(err))
                FS.dbg("WEBHOOK", "send ERROR", "err=", tostring(err))
            else
                FS.dbg("WEBHOOK", "sent ok (PostAsync)", "tts=", tostring(useTts))
            end
        end
        send(entry.content, entry.tts, entry.url, entry.color)
        task.wait(1)
        while #webhookQueue > 0 do
            local nextEntry = table.remove(webhookQueue, 1)
            send(nextEntry.content, nextEntry.tts, nextEntry.url, nextEntry.color)
            task.wait(1)
        end
        webhookBusy = false
    end)
end

local function notifyFavoritePickup(itemName)
    local suffix, isSpecial, threadId, color = favoriteWebhookPingSuffix(itemName)
    local threadUrl = tostring(cfg.threadWebhookUrl or ""):match("^%s*(.-)%s*$") or ""
    local threadReady = threadUrl:match("^https?://[%w%.%-:]+/api/webhooks/%d+/[%w_%-]+") ~= nil
    if not cfg.webhook and not threadReady then return end
    local farmType = hopMode and "serverhop" or "default"
    local content = string.format(
        "🚨 %s detected! %s\n======================\n👤 Player: %s\n⌛ Time: <t:%d:R>\n🆔 JobID: %s\n🔄 Farm type: %s",
        tostring(itemName), favoriteEmoji(itemName), LP.Name, os.time(), game.JobId, farmType
    )
    content = content .. suffix
    FS.dbg("FAV_PICKUP", "notify", "item=", tostring(itemName), "farmType=", farmType,
        "isSpecial=", tostring(isSpecial), "threadId=", tostring(threadId),
        "color=", tostring(color), "suffix=", tostring(suffix), "ctx=", FS.dbgContext())
    -- предметы из особого списка: всё сообщение отправляется как TTS (/tts)
    dispatchWebhook(content, isSpecial == true, threadId, color)
end

---------------------------------------------------------------------------
-- Вебхук при выпадении ЛЮБОГО легендарного скина из кейса.
-- Перехватываем Signal.InvokeServer("openCase", caseName): ловит и ручное
-- открытие через игровое меню кейсов, и авто-открытие скриптом.
---------------------------------------------------------------------------
if Signal._leanhubOrigInvoke then
    -- перезагрузка скрипта: возвращаем оригинал перед новой обёрткой
    Signal.InvokeServer = Signal._leanhubOrigInvoke
    Signal._leanhubOrigInvoke = nil
    Signal._leanhubCaseHook = nil
end
Signal._leanhubOrigInvoke = Signal.InvokeServer
Signal._leanhubCaseHook = true
Signal._leanhubHandleCaseDrop = function(caseName, success, info)
    if not (success and type(info) == "table") then return end
    local skinName = info.skinName
    if type(skinName) ~= "string" or skinName == "" then return end
    local skinsMod = Signal._leanhubSkins
    if not skinsMod then
        local ok, mod = pcall(function()
            return require(rs.devv).load("skins")
        end)
        if ok and type(mod) == "table" then
            skinsMod = mod
            Signal._leanhubSkins = mod
        end
    end
    if not skinsMod then return end
    local skinData = skinsMod.skinData and skinsMod.skinData[skinName]
    if type(skinData) ~= "table" or skinData.rarity ~= "Legendary" then return end

    local displayCaseName = tostring(caseName or "?")
    local caseData = skinsMod.cases and skinsMod.cases[displayCaseName]
    if type(caseData) == "table" and caseData.displayName then
        displayCaseName = tostring(caseData.displayName)
    end
    local skinDisplay = tostring(skinData.displayName or skinName)
    local weaponName = tostring(info.itemName or "?")
    local content = string.format(
        "🥳 Congratulations!\n==================\n👤 Player: %s got a legendary skin!\n🪄 Skin Type: %s\n🔫 Weapon: %s\n⌛ Time: <t:%d:R>\n💼 Case: %s",
        LP.Name, skinDisplay, weaponName, os.time(), displayCaseName
    )
    local legRole = tostring(cfg.roleLegendary or ""):match("^%s*(.-)%s*$") or ""
    if legRole ~= "" then
        content = content .. "\n||<@&" .. legRole .. ">||"
    end
    local legThread = tostring(cfg.threadLegendary or ""):match("^%s*(.-)%s*$") or ""
    dispatchWebhook(content, false, legThread ~= "" and legThread or nil, 0xFF8000) -- legendary: оранжевый
    print(string.format("[LeanHub] выпал легендарный скин: %s — %s (%s)",
        skinDisplay, weaponName, displayCaseName))
    FS.dbg("LEGENDARY_DROP", "case=", displayCaseName, "skin=", skinDisplay,
        "weapon=", weaponName, "skinKey=", tostring(skinName), "ctx=", FS.dbgContext())
end
Signal.InvokeServer = function(method, ...)
    if method ~= "openCase" then
        return Signal._leanhubOrigInvoke(method, ...)
    end
    local caseName = ...
    local moneyBefore = FS.dbgMoney()
    local gbBefore = tostring(LP:GetAttribute("gingerbread"))
    local results = table.pack(Signal._leanhubOrigInvoke(method, ...))
    FS.dbg("CASE_OPEN", "case=", tostring(caseName), "success=", tostring(results[1]),
        "info=", results[2], "moneyBefore=", moneyBefore, "moneyAfter=", FS.dbgMoney(),
        "gbBefore=", gbBefore, "gbAfter=", tostring(LP:GetAttribute("gingerbread")),
        "ctx=", FS.dbgContext())
    pcall(Signal._leanhubHandleCaseDrop, caseName, results[1], results[2])
    return table.unpack(results, 1, results.n)
end
onCleanup(function()
    FS.dbg("SESSION", "STOP", "ctx=", FS.dbgContext())
    if Signal._leanhubOrigInvoke then
        Signal.InvokeServer = Signal._leanhubOrigInvoke
        Signal._leanhubOrigInvoke = nil
        Signal._leanhubCaseHook = nil
    end
end)

---------------------------------------------------------------------------
-- Выход при встрече админа (Settings → Exit on staff encounter).
-- Список: игроки группы 4856485 с ролью выше Member (высшая роль).
-- При обнаружении: вебхук и немедленный выход из игры.
---------------------------------------------------------------------------
FS.staffAlertContent = function(plr, role)
    local profile = "https://www.roblox.com/users/" .. tostring(plr.UserId) .. "/profile"
    local content = string.format(
        "👩‍⚖️ Staff detected!\n==================\n👤 Player: %s\n🕵️‍♂️ Staff Name: %s\n⚙️ Staff UserID: %s\n🎖️ Staff Role: %s\n🔗 Staff Profile: %s\n⌛ Time: <t:%d:R>\n🆔 JobID: %s",
        LP.Name, tostring(plr.Name), tostring(plr.UserId), tostring(role),
        profile, os.time(), game.JobId
    )
    local staffPing = tostring(cfg.roleStaff or ""):match("^%s*(.-)%s*$") or ""
    if staffPing ~= "" then
        content = content .. "\n||<@&" .. staffPing .. ">||"
    end
    return content
end

task.spawn(function()
    local raw = [[
Group Holder|9447206578|DevvGamesRblx
Owner|38476745|CodyDevv
Owner|277861465|JustDevv
Owner|63233311|SirBrayden
Developer|3848368098|DanDDev
Developer|5866099|Pravada
Community Manager|29734938|sRubyDevv
Contributor|521093933|daagaars
Contributor|27669062|honeydewloon
Contributor|1683200043|ohiosnipermenace
Contributor|228626753|perqosuette
Contributor|365246708|Thomy3DA
Head Admin|10815234335|DevvGamesBot
Head Admin|7696695022|Suponjibobu00
Head Admin|3561336433|Trigon_LordOfMadness
Game Admin|2006587404|AngonCore
Game Admin|82794169|Borgaboos
Game Admin|479801227|Cinnam0n_i
Game Admin|4220990928|Dauber_Wolf
Game Admin|1023076371|DavyDevv
Game Admin|479538904|DjaOKLM
Game Admin|4121670020|fakest_real1ty
Game Admin|3577163470|FEARLESS4654
Game Admin|2258197912|IAmPz6q
Game Admin|1632782032|iamyoda002
Game Admin|1669401868|Jedi_dogy12
Game Admin|4231411397|Kehcdc1
Game Admin|2416220475|L1N_darkson
Game Admin|1649381149|Lada_sedan007
Game Admin|153650149|LightKorzo
Game Admin|160997128|meepmeep7549
Game Admin|5001595851|MidnightVeyl
Game Admin|3748379179|NotCreox
Game Admin|1255010943|nugfedc
Game Admin|7238642094|Svriila
Game Admin|9019147981|ToMegaTherion11
Game Admin|3020604153|yffgi11
Game Admin|4120001888|Yozlwen
Game Admin|8564987698|zOrangeMonke
Game Admin|12135442028|zyrox_cww
Support Staff|1794407680|Gamerkindboy
Support Staff|3567848285|mv89p4r42zb
Translator|2320154884|HagAlicy
Translator|540782586|N_itwit
Testers|1863438|122500
Testers|2066775178|BabooCN
Testers|45189905|Bertox
Testers|2297788854|Bogdanpro55555
Testers|50549672|cjchurcher
Testers|877913393|creanytip
Testers|36063951|DarkmanBree
Testers|189754438|DialRat
Testers|69617126|dirtpee
Testers|423987117|eliteoutlook
Testers|1135364023|Etra2104
Testers|114199774|fishesn
Testers|3659308968|Fwoggyzs
Testers|1138886949|HagahZet
Testers|62399951|hairclipman
Testers|2672685308|HamsandwichfaceXbox
Testers|1626734224|internetghost7
Testers|34479200|JamesO1818
Testers|1731545725|jomv3t
Testers|2262399462|JugglingJerboa
Testers|6127709844|k9b369n
Testers|441862822|kamren3898
Testers|1239572649|lightfishyy
Testers|5551575460|loathefuI
Testers|58915186|LonerVIII
Testers|2310769576|luvvvvyyz
Testers|2063975623|Mischiefing
Testers|59486528|ObStactionD3stroy3r
Testers|56642702|OfyDevv
Testers|427721782|R8LESS
Testers|8280315127|RespawnButton
Testers|120323902|slayer05555
Testers|93345674|TintinCat
Testers|3849706546|ToastHasGoodAim
Testers|871021233|Whlsp_er
Testers|75369809|WiggleJ1ggle
Testers|909464686|WiseeVlad
Testers|1631519347|wo7ful
Testers|347144301|Woffling
Testers|338568271|xgss
Testers|1564781850|xTr3kko
Testers|2415301185|xxBIRKETRExx
Testers|132717362|ZDMD
Content Creator|542754003|1axelet
Content Creator|2552583833|4RETLESS
Content Creator|4298977039|CALEBXD3DKRP
Content Creator|4068433379|citarastarude
Content Creator|4006752601|diIlon_latham
Content Creator|613012627|epickiller6662
Content Creator|2625295610|face_pro2289
Content Creator|144864338|fugegammerr
Content Creator|1415004301|fulllytay
Content Creator|1130593532|Geltow
Content Creator|1041257909|ImTooned
Content Creator|814858700|iTn0i
Content Creator|38861982|itsAviridis
Content Creator|471285858|ItzVision489z
Content Creator|207935432|JoaoMaluco2
Content Creator|2642405803|Kingicey24k
Content Creator|5343643076|lnkyPinkyP0nky
Content Creator|4338203981|Maks1mGamesRoblox
Content Creator|10847310195|marshmello06323
Content Creator|8574268478|Natashaaaxv
Content Creator|529403678|Neat_zo
Content Creator|1617034032|omnikzone
Content Creator|8546225649|on5Fpsaoutoparry
Content Creator|3454213971|Plays_WItV
Content Creator|4574321763|RaineBl0x
Content Creator|1828826341|RealGrumpyy
Content Creator|4811230880|Revndetta
Content Creator|4879557277|roblox_user_4879557277
Content Creator|5322227160|RudeRow
Content Creator|1642570476|RydersRandom
Content Creator|4401674680|ShazysLive
Content Creator|560263328|SirWally1234
Content Creator|143089009|Talan451
Content Creator|4675492669|teoradio11
Content Creator|750513710|ThejokerJT
Content Creator|9543922685|TheKiller47070
Content Creator|2882580573|x2lqr
Content Creator|2406878288|xXYORUXx07
]]
    local byId, byName = {}, {}
    for role, id, name in raw:gmatch("([^|\r\n]+)|([^|\r\n]+)|([^\r\n]+)") do
        role = role:match("^%s*(.-)%s*$")
        id = id:match("^%s*(.-)%s*$")
        name = name:match("^%s*(.-)%s*$")
        if id ~= "" and role ~= "" then
            byId[id] = { role = role, name = name }
            if name ~= "" then
                byName[string.lower(name)] = { role = role, name = name }
            end
        end
    end

    local alerted = false
    local players = game:GetService("Players")
    local me = players.LocalPlayer

    local function handleStaff(plr)
        if alerted or not cfg.exitOnStaff or plr == nil or plr == me then return end
        local info = byId[tostring(plr.UserId)] or byName[string.lower(plr.Name)]
        if not info then return end
        alerted = true

        local content = FS.staffAlertContent(plr, info.role)
        local url = tostring(cfg.webhookUrl or ""):match("^%s*(.-)%s*$") or ""
        local threadUrl = tostring(cfg.threadWebhookUrl or ""):match("^%s*(.-)%s*$") or ""
        local staffThread = tostring(cfg.threadStaff or ""):match("^%s*(.-)%s*$") or ""
        if staffThread ~= "" and threadUrl:match("^https?://[%w%.%-:]+/api/webhooks/%d+/[%w_%-]+") then
            local sep = threadUrl:find("?", 1, true) and "&" or "?"
            url = threadUrl .. sep .. "thread_id=" .. staffThread
        end

        local body
        if url ~= "" and not url:find("YOUR-BOT-HOST", 1, true) then
            local HttpService = game:GetService("HttpService")
            local payload
            if url:find("/api/webhooks/", 1, true) then
                payload = FS.discordWebhookPayload(content, false, 0xF1C40F) -- staff: жёлтый
            else
                payload = { content = content }
                if cfg.notifySecret and cfg.notifySecret ~= "" then
                    payload.secret = cfg.notifySecret
                end
            end
            body = HttpService:JSONEncode(payload)
        end

        local function sendStaffWebhook()
            if not body then return end
            local HttpService = game:GetService("HttpService")
            local reqFn = request or http_request or syn_request
            if type(reqFn) == "function" then
                pcall(function()
                    reqFn({
                        Url = url, Method = "POST",
                        Headers = { ["Content-Type"] = "application/json" },
                        Body = body,
                    })
                end)
            else
                pcall(function()
                    HttpService:PostAsync(url, body, Enum.HttpContentType.ApplicationJson)
                end)
            end
        end

        local function selfKickNow()
            FS.suppressKickAlert = true
            local raw = FS.kickOldFunction or FS.rawKick
            if type(raw) == "function" then
                local ok = pcall(raw, me, "Staff detected")
                if ok then return true end
            end
            return pcall(function() me:Kick("Staff detected") end)
        end
        task.spawn(sendStaffWebhook)
        local useHop = cfg.staffServerHop == true
        pcall(function()
            print("[LeanHub] STAFF DETECTED: " .. tostring(plr.Name)
                .. " (" .. tostring(info.role) .. ") — "
                .. (useHop and "serverhop вместо выхода, вебхук в фоне" or "выхожу сразу, вебхук в фоне"))
        end)
        local plist = {}
        for _, p in ipairs(players:GetPlayers()) do
            plist[#plist + 1] = tostring(p.Name) .. "(" .. tostring(p.UserId) .. ")"
        end
        pcall(FS.dbg, "STAFF", "DETECTED", "name=", tostring(plr.Name),
            "userId=", tostring(plr.UserId), "role=", tostring(info.role),
            "mode=", useHop and "serverhop" or "leave",
            "placeId=", tostring(game.PlaceId), "job=", tostring(game.JobId),
            "hopMode=", tostring(hopMode), "farm=", tostring(cfg.farm),
            "players=", table.concat(plist, ","),
            "ctx=", FS.dbgContext(), FS.dbgInvSummary())
        if FS.dumpRecentLogs then
            pcall(FS.dumpRecentLogs, "staff detected " .. tostring(plr.Name))
        end

        if useHop then
            -- Берём только staffHop, принадлежащий ЭТОМУ экземпляру (эпохе):
            -- после двойного релоада в FS мог остаться старый closure с чужим
            -- MY_EPOCH, у которого isAlive() == false и который молча возвращал
            -- true («хоп будто бы прошёл») без реального телепорта.
            local hopFn = nil
            -- Ждём инициализацию реестра/FS.staffHop (при телепорте стафф может
            -- обнаружиться ещё до прогрузки персонажа, когда скрипт только стартовал).
            local waitFn = os.clock() + 30
            while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH and os.clock() < waitFn do
                if type(FS.staffHop) == "function" and FS.staffHopEpoch == MY_EPOCH then
                    hopFn = FS.staffHop
                    break
                end
                task.wait(0.05)
            end
            local okHop, hopRes = false, false
            if hopFn then
                okHop, hopRes = pcall(hopFn, plr, info.role)
            end
            FS.staffHopActive = false
            if okHop and hopRes == true then
                return
            end
            if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH then
                return
            end
            warn("[LeanHub] STAFF: serverhop не сработал — выхожу из игры")
            pcall(FS.dbg, "STAFF", "HOPFAIL", "ok=", tostring(okHop), "res=", tostring(hopRes),
                "ctx=", FS.dbgContext())
        end

        FS.suppressKickAlert = true -- это наш штатный выход, не кик
        -- Self-kick is strictly local to THIS Roblox client (LocalPlayer:Kick).
        -- Never call game:Shutdown() or write any shared flag here, so other
        -- running instances/accounts keep farming unaffected.
        -- Сначала выходим из сервера (Kick), потом крашим игру.
        selfKickNow()
        pcall(FS.dbg, "STAFF", "CRASH", "Shutdown after kick",
            "stillParent=", tostring(me.Parent ~= nil), "ctx=", FS.dbgContext())
        pcall(function() game:Shutdown() end)
        task.spawn(function()
            task.wait(0.05)
            pcall(function() game:Shutdown() end)
        end)
    end

    local addedConn
    pcall(function()
        addedConn = players.PlayerAdded:Connect(function(plr)
            handleStaff(plr)
        end)
    end)
    onCleanup(function()
        if addedConn then pcall(function() addedConn:Disconnect() end) end
    end)
    for _, plr in ipairs(players:GetPlayers()) do
        pcall(handleStaff, plr)
    end

    while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
        if cfg.exitOnStaff and not alerted then
            local ok, err = pcall(function()
                for _, plr in ipairs(players:GetPlayers()) do
                    handleStaff(plr)
                    if alerted then break end
                end
            end)
            if not ok then
                warn("[LeanHub] staff watch: " .. tostring(err))
            end
        end
        task.wait(0.2)
    end
end)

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
                skipUntil[entry.model] = math.max(skipUntil[entry.model] or 0, os.clock() + 8)
            end
            FS.favNext = os.clock() + math.max(0.1, cfg.interval)
            return
        end
    end
end

---------------------------------------------------------------------------
-- Независимый цикл избранных: любой постоянный (не временный) избранный
-- подбирается сразу, прерывая текущий цикл; затем автофарм идёт дальше.
---------------------------------------------------------------------------

do
    local urgentBusy = false
    FS.serviceUrgentFavorites = function()
        if urgentBusy then return false end
        if not cfg.farm or not cfg.independentFavorites then return false end
        urgentBusy = true
        local pickedAny = false
        local guard = 0
        while not stopped and guard < 25 do
            guard += 1
            if healthLow and healthLow() then break end
            local char = LP.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if not (hum and hum.Health > 0) then break end
            local pp = playerPos()
            local bestEntry, bestDist, bestIsGem
            local brFolder = workspace:FindFirstChild("BankRobbery")
            local bankLocked = brFolder ~= nil and brFolder:FindFirstChild("VaultDoor") ~= nil
            for _, entry in ipairs(collectFavorites(true)) do
                if (skipUntil[entry.model] or 0) <= os.clock() then
                    -- пока хранилище банка закрыто — не лезем к избранному внутри банка,
                    -- сначала банк должен взорвать хранилище; после взрыва лутаем гемы до денег
                    local inLockedBank = bankLocked and brFolder and entry.model:IsDescendantOf(brFolder)
                    if not inLockedBank then
                        local isGem = FS.isGemLikeName(entry.name)
                        local d = (entry.pos - pp).Magnitude
                        if not bestEntry
                            or (isGem and not bestIsGem)
                            or (isGem == bestIsGem and d < bestDist) then
                            bestEntry = entry
                            bestDist = d
                            bestIsGem = isGem
                        end
                    end
                end
            end
            if not bestEntry then break end
            local ok, done = pcall(grabEntry, bestEntry, true)
            if ok and done then
                FS.stats.grabbed += 1
                print("[LeanHub] независимое избранное: забрал " .. bestEntry.name)
                FS.dbg("URGENT_FAV", "grabbed", "item=", bestEntry.name, "ctx=", FS.dbgContext())
                notifyFavoritePickup(bestEntry.name)
                if not Fluent.Unloaded then
                    pcall(function()
                        Fluent:Notify({
                            Title = "Избранное",
                            Content = bestEntry.name,
                            Duration = 1.5,
                        })
                    end)
                end
                pickedAny = true
                FS.favFailCount[bestEntry.model] = nil
            else
                -- backoff уже выставлен в grabEntry; не уменьшаем его
                skipUntil[bestEntry.model] = math.max(skipUntil[bestEntry.model] or 0, os.clock() + 5)
            end
            task.wait(0.05)
        end
        urgentBusy = false
        return pickedAny
    end
end

---------------------------------------------------------------------------
-- Keycard-двери: если дверь закрыта/заперта и есть подходящий keycard —
-- тратим его тапом/свайпом карты по двери (customAction swipe), без E/Interact.
---------------------------------------------------------------------------

do
    local CollectionService = game:GetService("CollectionService")
    local doorBusy = false

    local function findKeycardForTarget(target)
        if type(target) ~= "string" or target == "" then return nil end
        local stashedGuid, stashedItem
        for guid, it in pairs(inv.items) do
            if it and it.keyTarget == target
                and (it.holdableType == "Keycard" or it.subtype == "keycard") then
                if not it.isStashed then
                    return guid, it, nil
                end
                if not stashedGuid then
                    stashedGuid = guid
                    stashedItem = it
                end
            end
        end
        return nil, nil, stashedGuid, stashedItem
    end

    local function doorPos(door)
        local base = door:FindFirstChild("Base")
        if base and base:IsA("BasePart") then return base.Position end
        return pivotPos(door)
    end

    local function nearestActionableKeycardDoor()
        local now = os.clock()
        local from = playerPos()
        local best, bestDist
        for _, door in ipairs(CollectionService:GetTagged("Door")) do
            -- только закрытые и запертые keycard-двери; открытые/разблокированные не трогаем
            -- (никакого нажатия E/Interact)
            if door and door.Parent
                and door:GetAttribute("isOpen") ~= true
                and door:GetAttribute("locked") == true
                and (FS.doorCd[door] or 0) <= now then
                local target = door:GetAttribute("keycardName")
                if type(target) == "string" and target ~= "" then
                    local kg, _, skg = findKeycardForTarget(target)
                    if kg ~= nil or skg ~= nil then
                        local pos = doorPos(door)
                        if pos then
                            local d = (pos - from).Magnitude
                            if not bestDist or d < bestDist then
                                best, bestDist = door, d
                            end
                        end
                    end
                end
            end
        end
        return best
    end

    -- быстрая проверка для прерывания других циклов (без свайпа/телепорта)
    FS.hasActionableKeycardDoor = function()
        if doorBusy then return false end
        return nearestActionableKeycardDoor() ~= nil
    end

    FS.openKeycardDoorsStep = function()
        if doorBusy then return false end
        if stopped or dead() then return false end
        local door = nearestActionableKeycardDoor()
        if not door then return false end
        local pos = doorPos(door)
        if not pos then return false end

        doorBusy = true
        local target = door:GetAttribute("keycardName")
        local kg, kitem, skg = findKeycardForTarget(target)
        if not kg and skg then
            -- keycard лежит в шкафчике — достаём
            pcall(function() Signal.InvokeServer("stashItem", skg, true) end)
            local deadline = os.clock() + 1.2
            while os.clock() < deadline and not stopped do
                local cur = inv.items[skg]
                if cur and cur.isStashed == false then
                    kg, kitem = skg, cur
                    break
                end
                task.wait(0.05)
            end
        end
        if not kg or not inv.items[kg] then
            doorBusy = false
            return false
        end

        -- встаём под дверью (скрытно) и ждём синхронизацию позиции
        if FS.stealth and FS.stealth.isEnabled() then
            FS.stealth.hideAt(pos, 5)
            task.wait(0.55)
        else
            TP.go(pos, { offset = 4, face = pos })
            task.wait(0.5)
        end
        if stopped or dead() or healthLow() then
            doorBusy = false
            return false
        end

        -- берём keycard в руку (игровой Keycard onInput требует экипировку)
        pcall(function() inv.setEquipped(kg) end)
        local eqDeadline = os.clock() + 0.8
        while os.clock() < eqDeadline and not stopped do
            local cur = inv.items[kg]
            if not cur then break end
            if cur.equipped then break end
            task.wait(0.04)
        end
        kitem = inv.items[kg]
        if not kitem then
            doorBusy = false
            return false
        end
        if not kitem.equipped then
            -- keycard лежит в рюкзаке вне хотбара (ordered > numSlots):
            -- inv.setEquipped() такие предметы не экипирует — жмём SetEquipped(true) напрямую
            if FS.dbg then
                pcall(FS.dbg, "KEYCARD", "hotbar bypass direct equip", "target=", tostring(target),
                    "guid=", tostring(kg),
                    "slot=", tostring(inv.orderedByGUID and inv.orderedByGUID[kg]),
                    "numSlots=", tostring(inv.numSlots), "ctx=", FS.dbgContext())
            end
            pcall(function() inv.unequipAll() end)
            task.wait(0.15)
            kitem = inv.items[kg]
            if kitem and not kitem.equipped and type(kitem.SetEquipped) == "function" then
                pcall(function() kitem:SetEquipped(true) end)
            end
            local directDeadline = os.clock() + 0.8
            while os.clock() < directDeadline and not stopped do
                kitem = inv.items[kg]
                if not kitem then break end
                if kitem.equipped then break end
                task.wait(0.04)
            end
            task.wait(0.15)
        end
        kitem = inv.items[kg]
        if not kitem then
            doorBusy = false
            return false
        end
        if not kitem.equipped then
            FS.doorCd[door] = os.clock() + 10
            doorBusy = false
            print("[LeanHub] не удалось экипировать keycard: " .. tostring(target)
                .. " (слот " .. tostring(inv.orderedByGUID and inv.orderedByGUID[kg]) .. ")")
            if FS.dbg then
                pcall(FS.dbg, "KEYCARD", "equip FAILED", "target=", tostring(target),
                    "guid=", tostring(kg),
                    "slot=", tostring(inv.orderedByGUID and inv.orderedByGUID[kg]),
                    "numSlots=", tostring(inv.numSlots), "ctx=", FS.dbgContext())
            end
            return false
        end

        -- просто тап/свайп картой по двери; E/Interact не нажимаем
        local ok, res = pcall(function()
            return Signal.InvokeServer("customAction", kg, "swipe")
        end)
        if not (ok and res) then
            FS.doorCd[door] = os.clock() + 10
            doorBusy = false
            if FS.dbg then
                pcall(FS.dbg, "KEYCARD", "swipe rejected", "target=", tostring(target),
                    "ok=", tostring(ok), "res=", tostring(res),
                    "equipped=", tostring(kitem and kitem.equipped), "ctx=", FS.dbgContext())
            end
            return false
        end

        -- ждём снятия замка / расхода keycard
        local unlockDeadline = os.clock() + 2.0
        while os.clock() < unlockDeadline and not stopped do
            if door.Parent == nil or door:GetAttribute("locked") ~= true then break end
            task.wait(0.05)
        end
        if door.Parent ~= nil and door:GetAttribute("locked") == true then
            FS.doorCd[door] = os.clock() + 10
            doorBusy = false
            if FS.dbg then
                pcall(FS.dbg, "KEYCARD", "swipe accepted but door still locked", "target=", tostring(target),
                    "ctx=", FS.dbgContext())
            end
            return false
        end
        FS.doorCd[door] = os.clock() + 2
        print("[LeanHub] keycard использован на двери: " .. tostring(target))
        FS.dbg("KEYCARD_DOOR", "opened", "target=", tostring(target),
            "door=", string.format("%.1f,%.1f,%.1f", pos.X, pos.Y, pos.Z), "ctx=", FS.dbgContext())
        doorBusy = false
        return true
    end
end

---------------------------------------------------------------------------
-- Авто-складывание гемов/колец в Gem Cabinet дома.
-- Работает ТОЛЬКО на постоянные (не временные) избранные гемы/кольца.
-- Если в доме нет Gem Cabinet или все кабинеты заполнены — повтор через 15 с.
---------------------------------------------------------------------------

do
    local GEM_STORE_RETRY = 15

    local function isPermanentFavoriteGemItem(it)
        if not it or not it.name or not it.guid then return false end
        if it.isStashed then return false end
        -- В Gem Cabinet можно класть любые ценности (subtype valuable):
        -- кольца, Gold/Golden Cup, Gold/Golden Crown, Rollie и т.п.
        local isGem = (it.subtype == "gem")
        local isValuable = (it.subtype == "valuable")
        if not (isGem or isValuable) then return false end
        if not isFavorite(it.name) then return false end
        if isChristmasTempOnly(it.name) then return false end
        return true
    end

    local function findInventoryFavoriteGems()
        local list = {}
        for guid, it in pairs(inv.items) do
            if isPermanentFavoriteGemItem(it) then
                table.insert(list, { guid = guid, item = it, name = it.name })
            end
        end
        table.sort(list, function(a, b)
            return tostring(a.name) < tostring(b.name)
        end)
        return list
    end

    local function findMyHouseZoneForGems()
        local plots = workspace:FindFirstChild("HousingPlots")
        if not plots then return nil end
        for _, zone in ipairs(plots:GetChildren()) do
            if zone:GetAttribute("owner") == LP.UserId then return zone end
        end
        return nil
    end

    local function findHouseFurnitureFolder(zone)
        local bestFolder, bestCount = nil, -1
        for _, d in ipairs(zone:GetDescendants()) do
            if d.Name == "Furniture" and (d:IsA("Folder") or d:IsA("Model")) then
                local n = 0
                for _, c in ipairs(d:GetChildren()) do
                    if c:IsA("Model") and c:GetAttribute("furnitureName") then
                        n += 1
                    end
                end
                if n > bestCount then
                    bestFolder, bestCount = d, n
                end
            end
        end
        return bestFolder
    end

    local function getHouseGemCabinets()
        local zone = findMyHouseZoneForGems()
        if not zone then return nil, "no_house" end
        local folder = findHouseFurnitureFolder(zone)
        if not folder then return {}, "no_furniture" end
        local list = {}
        for _, model in ipairs(folder:GetChildren()) do
            if model:IsA("Model") then
                local fn = tostring(model:GetAttribute("furnitureName") or "")
                if fn == "GemCabinet" or fn == "LuxuryGemCabinet" then
                    table.insert(list, model)
                end
            end
        end
        return list, "ok"
    end

    local function cabinetSlotInfo(cabinet)
        -- В игре и GemCabinet, и LuxuryGemCabinet работают через ОДИН промпт
        -- на PrimaryPart (Hitbox): updateGemDisplay(cabinetGuid, PrimaryPart.Name, itemGuid).
        -- Сервер сам занимает следующий свободный GemPlacement (до 12 слотов).
        local placements = {}
        for _, d in ipairs(cabinet:GetDescendants()) do
            if d:IsA("BasePart") and string.find(d.Name, "GemPlacement", 1, true) then
                table.insert(placements, d)
            end
        end
        table.sort(placements, function(a, b) return a.Name < b.Name end)
        local filled = 0
        for _, p in ipairs(placements) do
            if p:GetAttribute("gemName") ~= nil then
                filled += 1
            end
        end
        local capacity = #placements > 0 and math.min(#placements, 12) or 12
        if #placements > 0 and filled >= capacity then
            return { full = true, cabinet = cabinet }
        end
        if #placements == 0 and cabinet:GetAttribute("furnitureName") ~= "GemCabinet"
            and cabinet:GetAttribute("furnitureName") ~= "LuxuryGemCabinet" then
            return { full = true, cabinet = cabinet }
        end
        local placement = cabinet.PrimaryPart or cabinet:FindFirstChild("Hitbox")
        local pos = placement and placement.Position or pivotPos(cabinet)
        return {
            full = false, cabinet = cabinet, pos = pos,
            placementName = placement and placement.Name or "",
            filled = filled, capacity = capacity, isLuxury = true,
        }
    end

    local function findAvailableGemSlot()
        local cabinets = getHouseGemCabinets()
        if not cabinets then return nil, "no_house" end
        for _, cab in ipairs(cabinets) do
            local info = cabinetSlotInfo(cab)
            if not info.full then
                info.cabinetGuid = cab:GetAttribute("guid") or cab.Name
                return info, "ok"
            end
        end
        return nil, (#cabinets == 0 and "no_cabinet" or "all_full")
    end

    local function depositGemInCabinet(slot, entry)
        local guid = entry.guid
        local it = inv.items[guid]
        if not it then return false, "gone" end
        if not slot.pos then return false, "no_slot" end

        -- встаём под кабинетом (скрытно)
        if FS.stealth and FS.stealth.isEnabled() then
            FS.stealth.hideAt(slot.pos, 5)
            task.wait(0.55)
        else
            TP.go(slot.pos, { offset = 3, face = slot.pos })
            task.wait(0.4)
        end
        if stopped or dead() or healthLow() then return false, "abort" end

        -- берём гем/кольцо в руку
        pcall(function() inv.setEquipped(guid) end)
        local eqDeadline = os.clock() + 0.8
        while os.clock() < eqDeadline and not stopped do
            local cur = inv.items[guid]
            if not cur then break end
            if cur.equipped then break end
            task.wait(0.04)
        end
        local curIt = inv.items[guid]
        if curIt and not curIt.equipped and FS.equipItemDirect then
            -- гем/кольцо вне хотбара: inv.setEquipped() такие не экипирует
            local direct = FS.equipItemDirect(guid)
            if direct then curIt = direct end
            if curIt and curIt.equipped then task.wait(0.15) end
        end
        curIt = inv.items[guid]
        if not curIt then return false, "gone" end
        if not curIt.equipped then
            task.wait(0.2)
            curIt = inv.items[guid]
            if not curIt then return false, "gone" end
            if not curIt.equipped then
                if FS.dbg then
                    pcall(FS.dbg, "GEM_STORE", "deposit equip failed", "item=", tostring(entry.name),
                        "guid=", tostring(guid),
                        "slot=", tostring(inv.orderedByGUID and inv.orderedByGUID[guid]),
                        "numSlots=", tostring(inv.numSlots), "ctx=", FS.dbgContext())
                end
                return false, "not_equipped"
            end
        end

        local cabGuid = slot.cabinetGuid
        if not cabGuid or not slot.placementName or slot.placementName == "" then
            return false, "no_slot"
        end

        -- игровой ремоут GemDisplay: положить предмет в слот кабинета
        pcall(function()
            Signal.FireServer("updateGemDisplay", cabGuid, slot.placementName, guid)
        end)

        local deadline = os.clock() + 3.0
        local placed = false
        while os.clock() < deadline and not stopped do
            task.wait(0.1)
            if inv.items[guid] == nil then
                placed = true
                break
            end
            -- сервер сам занимает следующий GemPlacement: число заполненных слотов выросло
            if slot.cabinet and slot.cabinet.Parent then
                local info = cabinetSlotInfo(slot.cabinet)
                if info.filled and slot.filled and info.filled > slot.filled then
                    placed = true
                    break
                end
            end
        end
        if placed then
            if inv.items[guid] then
                pcall(function() inv.remove(guid) end)
            end
            return true, "ok"
        end
        return false, "no_reply"
    end

    -- Любимые гемы, которые ещё лежат в мире/банке/ювелирке и не подобраны:
    -- пока они есть, в Gem Cabinet ничего не складываем (сначала лут всех гемов).
    local function pendingWorldFavoriteGem()
        local ok, list = pcall(collectFavorites, true)
        if ok and type(list) == "table" then
            for _, e in ipairs(list) do
                if FS.isGemLikeName(e.name) then return e end
            end
        end
        local gr = workspace:FindFirstChild("GemRobbery")
        local cases = gr and gr:FindFirstChild("JewelryCases")
        if cases then
            for _, groupName in ipairs({"HighYieldSpawns", "LowYieldSpawns"}) do
                local group = cases:FindFirstChild(groupName)
                if group then
                    for _, caseModel in ipairs(group:GetChildren()) do
                        if caseModel:IsA("Model") then
                            for _, d in ipairs(caseModel:GetChildren()) do
                                if d:IsA("Model") and d.Name ~= "Case" and d.Name ~= "Glass" then
                                    local nm = d:GetAttribute("itemName") or d.Name
                                    if (FS.jewelrySkip[d] or 0) <= os.clock()
                                        and not isChristmasTempOnly(nm, d)
                                        and isFavoriteEntry(d, nm)
                                        and FS.isGemLikeName(nm) then
                                        return { name = nm, pos = pivotPos(d) or Vector3.zero }
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        return nil
    end

    local GEM_STORE_PENDING_WAIT = 20 -- сек: дольше не ждём «висящий» гем в мире/банке
    FS.autoStoreGemsStep = function()
        if not cfg.autoStoreGems then return false end
        -- Сначала стараемся подобрать избранные гемы из мира/банка/ювелирки,
        -- но не блокируем складку навсегда, если гем недоступен (за стеклом,
        -- в закрытом банке и т.п.): через 20 сек кладём то, что уже в инвентаре.
        local pending = pendingWorldFavoriteGem()
        if pending then
            local now = os.clock()
            if not FS.gemStorePendingSince then
                FS.gemStorePendingSince = now
            end
            -- В ServerHop-режиме проход по серверу короткий: не ждём 20 сек
            local waitLimit = hopMode and 3 or GEM_STORE_PENDING_WAIT
            if now - FS.gemStorePendingSince < waitLimit then
                if not FS.gemStoreWaitLog or now >= FS.gemStoreWaitLog then
                    FS.gemStoreWaitLog = now + 5
                    FS.dbg("GEM_STORE", "wait: favorite gems still pending in world/bank",
                        "pending=", tostring(pending.name),
                        "pos=", string.format("%.1f,%.1f,%.1f", pending.pos.X, pending.pos.Y, pending.pos.Z),
                        "ctx=", FS.dbgContext())
                end
                return false
            end
            if not FS.gemStorePendingForceLogged then
                FS.gemStorePendingForceLogged = true
                FS.dbg("GEM_STORE", "pending wait timeout -> storing inventory gems anyway",
                    "pending=", tostring(pending.name), "ctx=", FS.dbgContext())
            end
        else
            FS.gemStorePendingSince = nil
            FS.gemStorePendingForceLogged = nil
        end
        -- 1) есть ли постоянный избранный гем/ринг в инвентаре
        local candidates = findInventoryFavoriteGems()
        if #candidates == 0 then return false end
        if (FS.gemStoreNext or 0) > os.clock() then return false end

        -- 2) есть ли в доме Gem Cabinet со свободным слотом
        local slot, reason = findAvailableGemSlot()
        if not slot then
            FS.gemStoreNext = os.clock() + GEM_STORE_RETRY
            if reason == "no_cabinet" then
                print("[LeanHub] гемы: Gem Cabinet в доме нет — повтор через 15 c")
            elseif reason == "all_full" then
                print("[LeanHub] гемы: все Gem Cabinet заполнены — повтор через 15 c")
            end
            return false
        end

        -- 3) по очереди кладём гемы/кольца в свободные слоты
        local storedAny = false
        for _, entry in ipairs(candidates) do
            if stopped or dead() or healthLow() then break end
            if inv.items[entry.guid] then
                slot, reason = findAvailableGemSlot()
                if not slot then
                    FS.gemStoreNext = os.clock() + GEM_STORE_RETRY
                    if reason == "no_cabinet" then
                        print("[LeanHub] гемы: Gem Cabinet в доме нет — повтор через 15 c")
                    elseif reason == "all_full" then
                        print("[LeanHub] гемы: все Gem Cabinet заполнены — повтор через 15 c")
                    end
                    break
                end
                local ok, why = depositGemInCabinet(slot, entry)
                if ok then
                    storedAny = true
                    FS.stats.gemsStored = (FS.stats.gemsStored or 0) + 1
                    print("[LeanHub] гем в Gem Cabinet: " .. entry.name)
                    FS.dbg("GEM_STORE", "stored", "item=", entry.name,
                        "cabinet=", tostring(slot.cabinetGuid), "slot=", tostring(slot.placementName),
                        "ctx=", FS.dbgContext())
                    task.wait(0.25)
                elseif why == "abort" or why == "gone" then
                    if why == "abort" then break end
                else
                    FS.gemStoreNext = os.clock() + GEM_STORE_RETRY
                    print("[LeanHub] гемы: не удалось положить " .. entry.name
                        .. " (" .. tostring(why) .. ") — повтор через 15 c")
                    if FS.dbg then
                        pcall(FS.dbg, "GEM_STORE", "deposit FAILED", "item=", entry.name,
                            "reason=", tostring(why), "ctx=", FS.dbgContext())
                    end
                    break
                end
            end
        end
        return storedAny
    end

    -- чистая проверка «есть ли что складывать в Gem Cabinet» для прерывания бездействия
    FS.autoStoreGemsAvailable = function()
        if not cfg.autoStoreGems then return false end
        if (FS.gemStoreNext or 0) > os.clock() then return false end
        if #findInventoryFavoriteGems() == 0 then return false end
        return findAvailableGemSlot() ~= nil
    end

    -- При инжекте с выключенным AutoFarm: телепорт к своему Gem Cabinet,
    -- если его нет — к витрине Gem Cabinet в FurnitureOnSale (как в Teleports).
    FS.goToGemCabinetOrShop = function()
        local cabinets = getHouseGemCabinets()
        if type(cabinets) == "table" and #cabinets > 0 then
            local cab = cabinets[1]
            local pos = pivotPos(cab)
            if not pos then
                local part = cab.PrimaryPart or cab:FindFirstChild("Hitbox")
                    or cab:FindFirstChildWhichIsA("BasePart", true)
                pos = part and part.Position or nil
            end
            if pos and TP.go(pos, { offset = 4, face = pos }) then
                print("[LeanHub] автофарм выключен: телепорт к своему Gem Cabinet")
                if FS.dbg then
                    pcall(FS.dbg, "GEM_STORE", "inject goto own cabinet",
                        "cabinet=", tostring(cab.Name),
                        "pos=", string.format("%.1f,%.1f,%.1f", pos.X, pos.Y, pos.Z),
                        "ctx=", FS.dbgContext())
                end
                return true
            end
        end
        local fos = workspace:FindFirstChild("FurnitureOnSale")
        local model = fos and (fos:FindFirstChild("GemCabinet") or fos:FindFirstChild("LuxuryGemCabinet"))
        if model then
            local pos = pivotPos(model)
            if pos and TP.go(pos, { offset = 4, face = pos }) then
                print("[LeanHub] автофарм выключен: телепорт к витрине Gem Cabinet (FurnitureOnSale)")
                if FS.dbg then
                    pcall(FS.dbg, "GEM_STORE", "inject goto shop cabinet",
                        "model=", tostring(model.Name),
                        "pos=", string.format("%.1f,%.1f,%.1f", pos.X, pos.Y, pos.Z),
                        "ctx=", FS.dbgContext())
                end
                return true
            end
        end
        return false
    end
end

---------------------------------------------------------------------------
-- Авто-использование Component Box (логика игрового Consumable itemFunc)
---------------------------------------------------------------------------

local function isAutoOpenConsumable(it)
    if not it or not it.name or not it.guid then return false end
    -- Component Box и его компонентные расходники (Electronics/Weapon Parts/…)
    if it.name == "Component Box" or it.consumableType == "Component Box" then return true end
    if it.consumableType == "Present" then return true end
    -- все Lucky Block и Present (2023/2024/2025, Small/Medium/Large и т.п.)
    local n = norm(it.name)
    if n:find("lucky block", 1, true) then return true end
    if n:find("present", 1, true) then return true end
    return false
end

local function useOneComponentBox()
    local cd = FS.boxOpenCooldown
    if type(cd) ~= "table" then
        cd = {}
        FS.boxOpenCooldown = cd
    end
    local now = os.clock()
    local guid, itemName, ammoBefore
    for g, it in pairs(inv.items) do
        if isAutoOpenConsumable(it) and not it.isStashed and (cd[g] or 0) <= now then
            local ammo = 1
            pcall(function()
                ammo = tonumber(it.ammoManager and it.ammoManager.ammo) or 1
            end)
            if ammo > 0 then
                guid = g
                itemName = it.name
                ammoBefore = ammo
                break
            end
        end
    end
    if not guid then return false end

    -- Реворк инвентаря: кнопка Use в Backpack вызывает Consumable itemFunc
    -- (Present -> openPresent(guid, stackAmmo)). Никаких ЛКМ/старых removeItem-хаков.
    local toastAtBefore = FS.lastToastAt or 0
    local ok, err, info = FS.useItemViaUseButton(guid)
    if not ok then
        cd[guid] = os.clock() + 1.2
        print("[LeanHub] авто-открытие: не удалось использовать " .. tostring(itemName) .. ": " .. tostring(err))
        FS.dbg("BOX_OPEN", "use failed", "item=", tostring(itemName), "guid=", tostring(guid),
            "err=", tostring(err), "ctx=", FS.dbgContext(), FS.dbgInvSummary())
        return true
    end

    -- Present открывает стак через openPresent: ждём, пока сервер уменьшит ammo
    -- или уберёт предмет (Component Box удаляется локально сразу).
    local changed = false
    local ammoAfter = ammoBefore
    local deadline = os.clock() + 1.2
    while os.clock() < deadline and not stopped do
        local cur = inv.items[guid]
        if not cur then
            changed = true
            ammoAfter = 0
            break
        end
        ammoAfter = tonumber(cur.ammoManager and cur.ammoManager.ammo) or ammoAfter
        if ammoAfter < ammoBefore then
            changed = true
            break
        end
        task.wait(0.04)
    end

    if changed then
        cd[guid] = nil
        local stackNote = ammoBefore > 1 and (" (стак " .. tostring(ammoBefore) .. "->" .. tostring(ammoAfter) .. ")") or ""
        print("[LeanHub] авто-открытие: " .. tostring(itemName) .. " использован" .. stackNote)
        FS.dbg("BOX_OPEN", "used", "item=", tostring(itemName), "guid=", tostring(guid),
            "ammo=", tostring(ammoBefore) .. "->" .. tostring(ammoAfter), "via=", "UseAPI",
            "ctx=", FS.dbgContext(), FS.dbgInvSummary())
    else
        cd[guid] = os.clock() + 1.5
        local toast = ((FS.lastToastAt or 0) > toastAtBefore) and tostring(FS.lastToastText or "") or ""
        FS.dbg("BOX_OPEN", "no effect", "item=", tostring(itemName), "guid=", tostring(guid),
            "ammo=", tostring(ammoBefore) .. "->" .. tostring(ammoAfter),
            "toast=", toast, "ctx=", FS.dbgContext())
    end
    return true
end

---------------------------------------------------------------------------
-- Параллельное открытие боксов (Component Box / Present / Lucky Block и т.п.):
-- работает в своём потоке независимо от АвтоФарма и других циклов,
-- строго по очереди — следующий бокс только после завершения предыдущего.
---------------------------------------------------------------------------

task.spawn(function()
    local nextOpenAt = 0
    while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
        local ok, err = pcall(function()
            if cfg.autoUseBoxes and os.clock() >= nextOpenAt and not dead() then
                if useOneComponentBox() then
                    nextOpenAt = os.clock() + 0.35
                end
            end
        end)
        if not ok then
            warn("[LeanHub] авто-открытие боксов: " .. tostring(err))
        end
        task.wait(0.2)
    end
end)

---------------------------------------------------------------------------
-- Цикл: Treasure Map (авто-лут карты сокровищ)
-- Карта берётся в руку (при необходимости достаётся из шкафчика),
-- персонаж телепортируется к точке клада и раскопка отправляется сразу,
-- без 10-секундного удержания Dig. Приоритет — выше квестов/банкоматов.
---------------------------------------------------------------------------

local CYCLES
do
local function isTreasureMapItem(it)
    if not it or not it.guid then return false end
    if it.name == "Treasure Map" or it.itemFuncName == "Treasure Map" then return true end
    return false
end

local function treasureMapPick()
    local now = os.clock()
    local active, stashed = nil, nil
    local hasAnyActive = false
    for _, it in pairs(inv.items) do
        if isTreasureMapItem(it) then
            if not it.isStashed then
                hasAnyActive = true
                if (FS.treasureCooldown[it.guid] or 0) <= now and not active then
                    active = it
                end
            elseif not stashed and (FS.treasureCooldown[it.guid] or 0) <= now then
                stashed = it
            end
        end
    end
    if active then return active end
    -- из шкафчика можно достать, только если в инвентаре нет другой карты
    if stashed and not hasAnyActive then return stashed end
    return nil
end

local function treasureMapAvailable()
    if (FS.cooldown.treasure or 0) > os.clock() then return false end
    return treasureMapPick() ~= nil
end

local function treasureMapStep()
    if stopped or not alive() or healthLow() then return end
    local it = treasureMapPick()
    if not it then return end
    local guid = it.guid

    -- если карта в шкафчике — достаём её (второй аргумент = текущее isStashed)
    if it.isStashed then
        print("[LeanHub] treasure map: достаю карту из шкафчика")
        pcall(function()
            Signal.InvokeServer("stashItem", guid, true)
        end)
        local deadline = os.clock() + 1.2
        while os.clock() < deadline and not stopped do
            local cur = inv.items[guid]
            if cur and cur.isStashed == false then break end
            task.wait(0.05)
        end
        it = inv.items[guid]
        if not it or it.isStashed then
            FS.treasureCooldown[guid] = os.clock() + 30
            print("[LeanHub] treasure map: не удалось достать карту из шкафчика")
            return
        end
    end

    -- берём карту в руку
    if not it.equipped then
        pcall(function() inv.setEquipped(guid) end)
        local deadline = os.clock() + 0.8
        while os.clock() < deadline and not stopped do
            it = inv.items[guid]
            if not it then break end
            if it.equipped then break end
            task.wait(0.03)
        end
        it = inv.items[guid]
        if it and not it.equipped and FS.equipItemDirect then
            -- карта вне хотбара: inv.setEquipped() такие не экипирует
            local slot = inv.orderedByGUID and inv.orderedByGUID[guid]
            local direct = FS.equipItemDirect(guid)
            if direct then it = direct end
            if it and it.equipped then
                task.wait(0.15)
                if FS.dbg then
                    pcall(FS.dbg, "TREASURE", "direct equip", "guid=", tostring(guid),
                        "slot=", tostring(slot), "numSlots=", tostring(inv.numSlots))
                end
            end
        end
    end
    it = inv.items[guid]
    if not it then return end
    if not it.equipped then
        FS.treasureCooldown[guid] = os.clock() + 5
        print("[LeanHub] treasure map: не удалось взять карту в руку")
        if FS.dbg then
            pcall(FS.dbg, "TREASURE", "equip FAILED", "guid=", tostring(guid),
                "slot=", tostring(inv.orderedByGUID and inv.orderedByGUID[guid]),
                "numSlots=", tostring(inv.numSlots), "ctx=", FS.dbgContext())
        end
        return
    end

    local spawns = {}
    local st = it.itemState
    if type(st) == "table" and type(st.treasureSpawns) == "table" then
        for _, nm in ipairs(st.treasureSpawns) do
            table.insert(spawns, nm)
        end
    end
    if #spawns == 0 then
        -- список пуст — карта уже отработана, убираем её из инвентаря
        pcall(function() Signal.FireServer("removeItem", guid) end)
        pcall(function() inv.remove(guid) end)
        pcall(function() inv.unequipAll() end)
        return
    end

    local root = workspace:FindFirstChild("TreasureSpawns")
    local folder = root and root:FindFirstChild("TreasureSpawns")
    local total = #spawns
    local dug = 0
    print(string.format("[LeanHub] treasure map: начинаю, кладов %d", total))
    FS.dbg("TREASURE", "start", "guid=", tostring(guid), "total=", total, "ctx=", FS.dbgContext())

    while #spawns > 0 do
        if stopped or dead() or healthLow() then break end
        if FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then return end
        local spawnName = spawns[1]
        local part = folder and folder:FindFirstChild(tostring(spawnName))
        if not (part and part:IsA("BasePart")) then
            print("[LeanHub] treasure map: точка не найдена — " .. tostring(spawnName))
            FS.treasureCooldown[guid] = os.clock() + 30
            break
        end

        if FS.stealth and FS.stealth.isEnabled() then
            FS.stealth.hideAt(part.Position, 5)
            task.wait(0.55)
        else
            pcall(function() TP.go(part.Position, { up = 3 }) end)
            task.wait(0.22)
        end

        local success, newList = false, nil
        for attempt = 1, 4 do
            if stopped or dead() then break end
            if attempt > 1 then
                if FS.stealth and FS.stealth.isEnabled() then
                    FS.stealth.hideAt(part.Position, 5)
                    task.wait(0.5)
                else
                    pcall(function() TP.go(part.Position, { up = 3 }) end)
                    task.wait(0.25)
                end
            end
            local okI, r1, r2 = pcall(function()
                return Signal.InvokeServer("customAction", guid, "onActivated", spawnName)
            end)
            if okI and r1 == true then
                success = true
                newList = type(r2) == "table" and r2 or {}
                break
            end
            task.wait(0.15)
        end

        if not success then
            print("[LeanHub] treasure map: сервер не принял раскопку — " .. tostring(spawnName))
            FS.dbg("TREASURE", "dig FAILED", "spawn=", tostring(spawnName), "ctx=", FS.dbgContext())
            FS.treasureCooldown[guid] = os.clock() + 15
            break
        end

        dug += 1
        spawns = {}
        for _, nm in ipairs(newList) do
            table.insert(spawns, nm)
        end
        it = inv.items[guid]
        if it and type(it.itemState) == "table" then
            it.itemState.treasureSpawns = newList
        end

        if #spawns == 0 then
            pcall(function() Signal.FireServer("removeItem", guid) end)
            pcall(function() inv.remove(guid) end)
            pcall(function() inv.unequipAll() end)
            FS.treasureCooldown[guid] = nil
            FS.stats.treasure = (FS.stats.treasure or 0) + 1
            print(string.format("[LeanHub] treasure map: все клады выкопаны (%d/%d) — карта убрана", dug, total))
            FS.dbg("TREASURE", "done", "dug=", dug, "total=", total, "ctx=", FS.dbgContext())
            break
        end
    end
end

---------------------------------------------------------------------------
-- Цикл: Ювелирка (GemRobbery)
-- 1) если в ювелирке есть rubbles — кидаем TNT прямо в них;
-- 2) затем ищем в JewelryCase (HighYieldSpawns/LowYieldSpawns) гемы из избранного:
--    один удар кулаком по стеклу (как ATM), телепорт к гему и сбор по очереди.
---------------------------------------------------------------------------

do
    local function gemRobberyFolder()
        return workspace:FindFirstChild("GemRobbery")
    end

    local function jewelryRubbleInfo()
        local roots = { gemRobberyFolder(), workspace:FindFirstChild("JewelryStore") }
        for _, root in ipairs(roots) do
            if root then
                for _, d in ipairs(root:GetDescendants()) do
                    if string.lower(d.Name):find("rubb", 1, true)
                        and d:GetAttribute("isDestroyed") ~= true then
                        if d:IsA("Model") or d:IsA("BasePart") then
                            local pos = pivotPos(d)
                            if not pos and d:IsA("BasePart") then pos = d.Position end
                            if pos then return { inst = d, pos = pos } end
                        elseif d:IsA("Folder") then
                            local sum, n = Vector3.zero, 0
                            for _, sub in ipairs(d:GetDescendants()) do
                                if sub:IsA("BasePart") and sub:GetAttribute("isDestroyed") ~= true then
                                    sum += sub.Position
                                    n += 1
                                end
                            end
                            if n > 0 then return { inst = d, pos = sum / n } end
                        end
                    end
                end
            end
        end
        return nil
    end

    -- Признак успешного взрыва rubbles: в HighYieldSpawns появились любые гемы.
    -- (Сам модель Rubble может ещё летать/пропадать по частям — его не ждём.)
    local function jewelryHighYieldHasGems()
        local gr = gemRobberyFolder()
        if not gr then return false end
        local casesFolder = gr:FindFirstChild("JewelryCases")
        local group = casesFolder and casesFolder:FindFirstChild("HighYieldSpawns")
        if not group then return false end
        for _, caseModel in ipairs(group:GetChildren()) do
            if caseModel:IsA("Model") then
                for _, d in ipairs(caseModel:GetChildren()) do
                    if d.Name ~= "Case" and d.Name ~= "Glass"
                        and (d:IsA("Model") or d:IsA("BasePart")) then
                        return true
                    end
                end
            end
        end
        return false
    end

    local function isJewelryGlassIntact(glass)
        if not glass or not glass.Parent then return false end
        local t = tonumber(glass.Transparency) or 0
        -- целое стекло: видимое (t < 0.9) и участвует в хитреге (CanQuery)
        return t < 0.9 and glass.CanQuery ~= false
    end

    local function jewelryFindFavoriteGem()
        local gr = gemRobberyFolder()
        if not gr then return nil end
        local casesFolder = gr:FindFirstChild("JewelryCases")
        if not casesFolder then return nil end
        local from = playerPos()
        local bestEntry, bestDist
        for _, groupName in ipairs({ "HighYieldSpawns", "LowYieldSpawns" }) do
            local group = casesFolder:FindFirstChild(groupName)
            if group then
                for _, caseModel in ipairs(group:GetChildren()) do
                    if caseModel:IsA("Model") then
                        for _, d in ipairs(caseModel:GetChildren()) do
                            if d:IsA("Model") and d.Name ~= "Case" and d.Name ~= "Glass" then
                                local nm = d:GetAttribute("itemName") or d.Name
                                if (FS.jewelrySkip[d] or 0) <= os.clock()
                                    and isFavoriteEntry(d, nm) then
                                    local pos = pivotPos(d)
                                    if pos then
                                        local dist = (pos - from).Magnitude
                                        if not bestDist or dist < bestDist then
                                            bestEntry = {
                                                case = caseModel,
                                                model = d,
                                                name = nm,
                                                pos = pos,
                                            }
                                            bestDist = dist
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        return bestEntry
    end

    local function jewelryEquipFists(force)
        local guid, item
        for g, it in pairs(inv.items) do
            if it and (it.type == "Fists" or it.name == "Fists") then
                guid, item = g, it
                break
            end
        end
        if not item then return nil end
        if item.equipped and not force then
            return item
        end
        if item.equipped and force then
            -- снимаем кулаки, чтобы игра заново отправила equip на сервер
            pcall(function() item:SetEquipped(false, false, true) end)
            task.wait(0.1)
        end
        pcall(function() inv.setEquipped(guid) end)
        local deadline = os.clock() + 0.5
        while os.clock() < deadline and not stopped do
            local it = inv.items[guid]
            if not it then break end
            if it.equipped then return it end
            task.wait(0.03)
        end
        if FS.equipItemDirect then
            local direct = FS.equipItemDirect(guid)
            if direct and direct.equipped then
                if FS.dbg then
                    pcall(FS.dbg, "JEWELRY_GLASS", "direct fists equip",
                        "guid=", tostring(guid),
                        "slot=", tostring(inv.orderedByGUID and inv.orderedByGUID[guid]),
                        "numSlots=", tostring(inv.numSlots))
                end
                return direct
            end
        end
        return inv.items[guid] or item
    end

    local function jewelryBreakGlass(caseModel)
        local glass = caseModel:FindFirstChild("Glass")
        if not isJewelryGlassIntact(glass) then return true end
        local v3item = require(rs.devv).load("v3item")
        local look = glass.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        if flat.Magnitude > 0.05 then
            flat = flat.Unit
        else
            flat = Vector3.new(0, 0, 1)
        end
        local targetPos = glass.Position
        -- скрытный режим: бьём стекло ремоутом attackMeleeHit под витриной,
        -- но стоим выше (2 студа под стеклом), чтобы сервер принимал удар
        if FS.stealth and FS.stealth.isEnabled() then
            local caseGuid = caseModel:GetAttribute("guid")
            if not caseGuid then
                FS.dbg("JEWELRY_GLASS", "FAIL no case guid", "case=", tostring(caseModel.Name), "ctx=", FS.dbgContext())
                return false
            end
            FS.dbg("JEWELRY_GLASS", "start stealth break", "case=", tostring(caseModel.Name),
                "guid=", tostring(caseGuid),
                "pos=", string.format("%.1f,%.1f,%.1f", targetPos.X, targetPos.Y, targetPos.Z),
                "ctx=", FS.dbgContext())
            for attempt = 0, 2 do
                if stopped then break end
                if not glass.Parent or not isJewelryGlassIntact(glass) then
                    FS.dbg("JEWELRY_GLASS", "broken", "case=", tostring(caseModel.Name), "attempt=", attempt, "ctx=", FS.dbgContext())
                    return true
                end
                if attempt > 0 then
                    print(string.format("[LeanHub] ювелирка: стекло %s не разбилось — переэкипирую кулаки (%d/2)",
                        tostring(caseModel.Name), attempt))
                    FS.dbg("JEWELRY_GLASS", "retry after fail", "case=", tostring(caseModel.Name), "attempt=", attempt,
                        "ctx=", FS.dbgContext())
                    jewelryEquipFists(true)
                    task.wait(FS.jitter(0.15, 0.1))
                end
                local fists = jewelryEquipFists(false)
                if not fists then
                    FS.dbg("JEWELRY_GLASS", "FAIL no fists", "case=", tostring(caseModel.Name), "ctx=", FS.dbgContext())
                    return false
                end
                if not fists.equipped then
                    FS.dbg("JEWELRY_GLASS", "FAIL fists not equipped", "case=", tostring(caseModel.Name),
                        "slot=", tostring(inv.orderedByGUID and inv.orderedByGUID[fists.guid]),
                        "numSlots=", tostring(inv.numSlots), "ctx=", FS.dbgContext())
                    return false
                end
                if attempt == 0 then
                    FS.stealth.hideAt(targetPos, 2)
                    task.wait(0.55)
                else
                    FS.stealth.hideAt(targetPos, 2)
                    task.wait(0.15)
                end
                pcall(function()
                    Signal.FireServer("attackOfMeleeSwing", "meleepunch")
                end)
                task.wait(0.08)
                pcall(function()
                    Signal.FireServer("attackMeleeHit", "jewelcase", { guid = caseGuid, meleeType = "meleepunch" })
                end)
                local deadline = os.clock() + 0.9
                while os.clock() < deadline and not stopped do
                    if not glass.Parent or not isJewelryGlassIntact(glass) then
                        FS.dbg("JEWELRY_GLASS", "broken", "case=", tostring(caseModel.Name), "attempt=", attempt, "ctx=", FS.dbgContext())
                        return true
                    end
                    task.wait(0.05)
                end
                if not glass.Parent or not isJewelryGlassIntact(glass) then
                    FS.dbg("JEWELRY_GLASS", "broken", "case=", tostring(caseModel.Name), "attempt=", attempt, "ctx=", FS.dbgContext())
                    return true
                end
            end
            FS.dbg("JEWELRY_GLASS", "FAILED all attempts", "case=", tostring(caseModel.Name),
                "ctx=", FS.dbgContext())
            return (not glass.Parent) or (not isJewelryGlassIntact(glass))
        end
        -- если не удалось разбить стекло кулаками — переэкипируем кулаки (до 2 раз) и бьём снова
        for attempt = 0, 2 do
            if stopped then break end
            if not glass.Parent or not isJewelryGlassIntact(glass) then return true end
            if attempt > 0 then
                print(string.format("[LeanHub] ювелирка: кулаки не разбивают стекло %s — переэкипирую (%d/2)",
                    tostring(caseModel.Name), attempt))
                jewelryEquipFists(true)
                task.wait(FS.jitter(0.15, 0.1))
            end
            local fists = jewelryEquipFists(false)
            if not fists then return false end
            local char = LP.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not hrp then return false end
            -- ставим персонажа в центр стекла (как при ударе по банкомату)
            pcall(function()
                char:PivotTo(CFrame.lookAt(targetPos, targetPos + flat))
            end)
            -- даём позиции дойти до сервера, затем ещё раз фиксируем персонажа в стекле
            task.wait(0.22)
            char = LP.Character
            hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp then
                hrp.AssemblyLinearVelocity = Vector3.zero
                pcall(function()
                    hrp.CFrame = CFrame.lookAt(targetPos, targetPos + flat)
                end)
            end
            -- ровно один удар кулаком (позиция зафиксирована прямо перед ударом, как у ATM)
            pcall(function()
                v3item.melee.meleeHitreg(fists, "meleepunch")
            end)
            local deadline = os.clock() + 0.9
            while os.clock() < deadline and not stopped do
                if not glass.Parent or not isJewelryGlassIntact(glass) then return true end
                task.wait(0.05)
            end
            if not glass.Parent or not isJewelryGlassIntact(glass) then return true end
        end
        return (not glass.Parent) or (not isJewelryGlassIntact(glass))
    end

    local function jewelryAvailable()
        if (FS.cooldown.jewelry or 0) > os.clock() then return false end
        local gr = gemRobberyFolder()
        if not gr then return false end
        local rub = jewelryRubbleInfo()
        if rub then
            if jewelryHighYieldHasGems() then
                FS.jewelryBlown[rub.inst] = true
            elseif not FS.jewelryBlown[rub.inst] then
                return true
            end
        end
        return jewelryFindFavoriteGem() ~= nil
    end

    local function jewelryStep()
        if stopped or not alive() or healthLow() then return end
        local gr = gemRobberyFolder()
        if not gr then return end

        -- 1) rubbles: TNT прямо в них; стоим возле камней.
        -- Успех = в HighYieldSpawns появились любые гемы (модель Rubble может
        -- ещё разлетаться по частям и пропадать — её не ждём).
        local rubble = jewelryRubbleInfo()
        if rubble and not FS.jewelryBlown[rubble.inst] then
            if jewelryHighYieldHasGems() then
                FS.jewelryBlown[rubble.inst] = true
                print("[LeanHub] ювелирка: гемы в HighYield уже есть — rubbles взорваны, TNT не нужен")
            else
                local rstate = FS.jewelryRubble
                local attempts = 0
                local rubbleFails = tonumber(FS.jewelryRubbleFails) or 0
                FS.dbg("JEWELRY_RUBBLE", "start", "pos=",
                    string.format("%.1f,%.1f,%.1f", rubble.pos.X, rubble.pos.Y, rubble.pos.Z),
                    "failsBefore=", rubbleFails, "ctx=", FS.dbgContext(), FS.dbgInvSummary())
                while not stopped and alive() and not healthLow() do
                    if FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then return end
                    if jewelryHighYieldHasGems() then
                        FS.jewelryBlown[rubble.inst] = true
                        FS.jewelryRubbleFails = 0
                        rstate.last = nil
                        rstate.tries = 0
                        print("[LeanHub] ювелирка: rubbles взорваны — гемы появились в HighYield")
                        FS.dbg("JEWELRY_RUBBLE", "DESTROYED (gems visible)", "attempts=", attempts, "ctx=", FS.dbgContext())
                        break
                    end
                    local cur = jewelryRubbleInfo()
                    if not cur or FS.jewelryBlown[cur.inst] then
                        rstate.last = nil
                        rstate.tries = 0
                        break
                    end
                    if attempts >= 6 then
                        rubbleFails += 1
                        FS.jewelryRubbleFails = rubbleFails
                        rstate.last = nil
                        rstate.tries = 0
                        FS.cooldown.jewelry = os.clock() + 5
                        print("[LeanHub] ювелирка: rubbles не разрушаются — пауза 5 c")
                        FS.dbg("JEWELRY_RUBBLE", "FAILED series", "attempts=", attempts,
                            "seriesFails=", rubbleFails,
                            "rubble=", string.format("%.1f,%.1f,%.1f", cur.pos.X, cur.pos.Y, cur.pos.Z),
                            "ctx=", FS.dbgContext(), FS.dbgInvSummary())
                        return
                    end
                    if rstate.last ~= cur.inst then
                        rstate.last = cur.inst
                        rstate.tries = 0
                    end
                    local tnt = getTntItem()
                    if not tnt then
                        FS.dbg("JEWELRY_RUBBLE", "no TNT in cache — buying", "attempt=", attempts,
                            "ctx=", FS.dbgContext(), FS.dbgInvSummary())
                        local okBuy, resBuy = Buyer.ensure("TNT", 5)
                        tnt = getTntItem()
                        if not okBuy or not tnt then
                            print("[LeanHub] ювелирка: не удалось купить TNT для rubbles: " .. tostring(resBuy))
                            FS.dbg("JEWELRY_RUBBLE", "TNT buy FAILED", "okBuy=", tostring(okBuy),
                                "res=", tostring(resBuy), "ctx=", FS.dbgContext(), FS.dbgInvSummary())
                            FS.cooldown.jewelry = os.clock() + 8
                            return
                        end
                        cur = jewelryRubbleInfo()
                        if not cur then break end
                        if jewelryHighYieldHasGems() then
                            FS.jewelryBlown[rubble.inst] = true
                            FS.jewelryRubbleFails = 0
                            print("[LeanHub] ювелирка: rubbles взорваны — гемы появились в HighYield")
                            break
                        end
                    end

                    attempts += 1
                    rstate.tries = attempts
                    -- взрываем ювелирку БЕЗ ваниша/из-под карты: обычная видимая позиция в 18 студах
                    TP.go(cur.pos, { offset = 18, face = cur.pos })
                    task.wait(0.5)
                    if stopped or dead() or healthLow() then break end
                    -- если гемы уже появились, пока телепортировались — не тратим TNT
                    if jewelryHighYieldHasGems() then
                        FS.jewelryBlown[rubble.inst] = true
                        FS.jewelryRubbleFails = 0
                        rstate.last = nil
                        rstate.tries = 0
                        print("[LeanHub] ювелирка: rubbles взорваны — гемы появились в HighYield")
                        break
                    end
                    cur = jewelryRubbleInfo()
                    if not cur then break end
                    local tntAmmo = "?"
                    pcall(function() tntAmmo = tostring(tnt.ammoManager and tnt.ammoManager.ammo) end)
                    FS.dbg("JEWELRY_RUBBLE", "throw attempt", "n=", attempts,
                        "strategy=visible18_no_vanish",
                        "tntAmmo=", tntAmmo, "money=", FS.dbgMoney(),
                        "rubble=", string.format("%.1f,%.1f,%.1f", cur.pos.X, cur.pos.Y, cur.pos.Z),
                        "ctx=", FS.dbgContext())
                    local throwAt = os.clock()
                    local okThrow = throwTNTAt(cur.pos)
                    if okThrow then
                        -- при последнем патроне штатный контроллер сам шлёт removeItem и чистит инвентарь
                        print(string.format("[LeanHub] ювелирка: TNT в rubbles (%d)", attempts))
                    else
                        print("[LeanHub] ювелирка: не удалось бросить TNT в rubbles")
                        FS.dbg("JEWELRY_RUBBLE", "throw returned false", "n=", attempts, "ctx=", FS.dbgContext())
                    end
                    -- КД 5 секунд после предыдущего броска; ждём и следим за появлением гемов
                    local cooldownUntil = throwAt + 5
                    while os.clock() < cooldownUntil and not stopped and alive() do
                        task.wait(0.1)
                        if jewelryHighYieldHasGems() then break end
                        if healthLow() or dead() then break end
                    end
                    if jewelryHighYieldHasGems() then
                        FS.jewelryBlown[rubble.inst] = true
                        FS.jewelryBlown[cur.inst] = true
                        FS.jewelryRubbleFails = 0
                        rstate.last = nil
                        rstate.tries = 0
                        print(string.format("[LeanHub] ювелирка: rubbles взорваны с %d попытки — гемы появились в HighYield", attempts))
                        FS.dbg("JEWELRY_RUBBLE", "DESTROYED", "attempts=", attempts,
                            "strategy=visible18_no_vanish", "ctx=", FS.dbgContext())
                        break
                    end
                    -- гемы не появились — выждем остаток КД 5 c и кидаем ещё
                    local left = math.max(0, cooldownUntil - os.clock())
                    if left > 0 then task.wait(left) end
                end
                FS.cooldown.jewelry = os.clock() + 0.5
                return
            end
        end

        -- 2) любимые гемы в витринах: стекло 1 ударом -> телепорт -> забрать
        local guard = 0
        while not stopped and alive() and not healthLow() and guard < 40 do
            if FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then return end
            guard += 1
            local entry = jewelryFindFavoriteGem()
            if not entry then break end
            local caseModel = entry.case
            local gem = entry.model
            if not gem.Parent or not caseModel.Parent then break end

            if isJewelryGlassIntact(caseModel:FindFirstChild("Glass")) then
                local broken = jewelryBreakGlass(caseModel)
                if not broken then
                    FS.jewelrySkip[gem] = os.clock() + 8
                    print("[LeanHub] ювелирка: не удалось разбить стекло — " .. entry.name)
                    FS.cooldown.jewelry = os.clock() + 0.5
                    return
                end
                task.wait(0.1)
            end
            if not gem.Parent then break end

            local ok = grabEntry(entry, true)
            if ok then
                FS.stats.grabbed += 1
                FS.stats.jewelry = (FS.stats.jewelry or 0) + 1
                print("[LeanHub] ювелирка: забрал " .. entry.name)
                FS.dbg("JEWELRY_GEM", "grabbed", "item=", entry.name,
                    "pos=", string.format("%.1f,%.1f,%.1f", entry.pos.X, entry.pos.Y, entry.pos.Z),
                    "ctx=", FS.dbgContext())
                notifyFavoritePickup(entry.name)
            else
                FS.jewelrySkip[gem] = os.clock() + 15
            end
            task.wait(0.05)
        end
        if guard >= 40 then
            FS.cooldown.jewelry = os.clock() + 0.7
        end
    end

    CYCLES = {
        { name = "bank", key = "farmBank", check = bankAvailable, step = bankStep },
        { name = "jewelry", key = "farmJewelry", check = jewelryAvailable, step = jewelryStep },
        { name = "safe", key = "farmSafe", check = safeAvailable, step = safeStep },
        { name = "treasure", key = "farmTreasureMap", check = treasureMapAvailable, step = treasureMapStep },
        { name = "money", key = "farmCash", check = function() return moneyAvailable("cash") end, step = function() return moneyStep("cash") end },
        { name = "gingerbread", key = "christmasMode", check = function() return cfg.christmasMode and moneyAvailable("gingerbread") end, step = function() return moneyStep("gingerbread") end },
    }
end
end

---------------------------------------------------------------------------
-- Планировщик: приоритеты здоровье -> банк -> ювелирка -> сейфы -> деньги -> печеньки -> treasure map -> избранное -> квесты
---------------------------------------------------------------------------

-- форвард: функции рождественского режима определяются в блоке Christmas Event ниже
local christmasAutoTick
local christmasIdleStep

-- Один шаг обычного AutoFarm: используется и основным циклом, и ServerHop-режимом
-- (чтобы ServerHop использовал те же функции: ключкарты, избранное, аирдропы,
-- дилер, кейсы, открытие своих кейсов, Gem Cabinet, банк/ювелирка/сейфы/деньги/печеньки,
-- Christmas и т.д.). Возвращает true, если было выполнено действие.
FS.autoFarmTick = function()
    if FS.staffHopActive then return false end
    if FS.isFriendsCheckPending and FS.isFriendsCheckPending() then return false end
    if FS.isFarmBlockedByFriends and FS.isFarmBlockedByFriends() then return false end
    if dead() then
        if not FS.dbgWasDead then
            FS.dbgWasDead = true
            FS.dbg("PLAYER", "DEAD", "ctx=", FS.dbgContext())
        end
        task.wait(1)
        return false
    elseif FS.dbgWasDead then
        FS.dbgWasDead = false
        FS.dbg("PLAYER", "RESPAWNED/ALIVE", "ctx=", FS.dbgContext())
    end

    -- скрытный режим: между действиями персонаж сидит в сейф-зоне (под картой),
    -- а к целям телепортируется только под карту прямо под ними
    if FS.stealth and FS.stealth.isEnabled() then
        FS.stealth.safeZone()
    end

    -- 0.1: ForceField (щит) на персонаже — идём вперёд 0.5 c, чтобы он пропал
    if FS.walkOffForceFieldStep and FS.walkOffForceFieldStep() then
        if christmasAutoTick then christmasAutoTick() end
        return true
    end

    -- 0. здоровье — абсолютный приоритет
    if healthLow() then
        if not FS.dbgLowHp then
            FS.dbgLowHp = true
            FS.dbg("PLAYER", "LOW HP -> heal", "hp=", FS.dbgHP(), "ctx=", FS.dbgContext())
        end
        if christmasAutoTick then christmasAutoTick() end
        healthStep()
        return true
    elseif FS.dbgLowHp then
        FS.dbgLowHp = false
        FS.dbg("PLAYER", "HP OK", "hp=", FS.dbgHP(), "ctx=", FS.dbgContext())
    end

    -- 0.25: закрытые keycard-двери — тратим подходящий keycard и открываем
    if FS.openKeycardDoorsStep and FS.openKeycardDoorsStep() then
        if christmasAutoTick then christmasAutoTick() end
        return true
    end

    -- 0.5: независимое избранное — постоянный избранный подбираем сразу,
    -- прерывая любой текущий цикл
    if cfg.independentFavorites and FS.serviceUrgentFavorites and FS.serviceUrgentFavorites() then
        if christmasAutoTick then christmasAutoTick() end
        return true
    end

    -- 0.54: авто-продажа дилеру (Black Market) без телепорта
    if FS.dealerSellStep and FS.dealerSellStep() then
        if christmasAutoTick then christmasAutoTick() end
        return true
    end

    -- 0.56: авто-покупка и открытие кейсов за $ с резервом денег
    if FS.autoCasesStep and FS.autoCasesStep() then
        if christmasAutoTick then christmasAutoTick() end
        return true
    end

    -- 0.57: раз в 10 секунд сканировать и открывать кейсы, которые уже есть у игрока
    if FS.openOwnedCasesStep and FS.openOwnedCasesStep() then
        if christmasAutoTick then christmasAutoTick() end
        return true
    end

    -- 0.59: авто-покупка Gem Cabinet при накоплении $ и установка дома
    if FS.gemCabinetStep and FS.gemCabinetStep() then
        if christmasAutoTick then christmasAutoTick() end
        return true
    end

    -- 0.6: авто-складывание постоянных избранных гемов/рингов в Gem Cabinet дома
    if FS.autoStoreGemsStep and FS.autoStoreGemsStep() then
        if christmasAutoTick then christmasAutoTick() end
        return true
    end

    -- 0.61: авто-аирдропы (Airdrop Marker / Santa Signal):
    -- сразу бросаем маркеры/сигналы и лутаем Santadrop/Airdrop, пока они
    -- не исчезли (раньше шаг стоял в самом конце и почти никогда не выполнялся)
    if FS.airdropAutoStep and FS.airdropAutoStep() then
        if christmasAutoTick then christmasAutoTick() end
        return true
    end

    -- 2..4: банк -> ювелирка -> сейфы -> treasure map -> деньги -> печеньки
    for _, cyc in ipairs(CYCLES) do
        if cfg[cyc.key] and cyc.check() then
            if christmasAutoTick then christmasAutoTick() end
            cyc.step()
            return true
        end
    end

    -- 6: избранное (постоянное + временные рождественские гемы/кольца из ItemPickup)
    if (cfg.autoFav or XMAS_TEMP_FAV.gems or XMAS_TEMP_FAV.rings) and favAvailable() then
        if christmasAutoTick then christmasAutoTick() end
        favStep()
        return true
    end

    -- Рождественский режим: когда нечего делать и стоим в сейфзоне —
    -- выполняем все активные квесты (кейсы, мебель, банкоматы, подарки)
    if cfg.christmasMode and christmasIdleStep then
        if christmasIdleStep() then
            return true
        end
    end

    -- бездействие: сначала докупаем TNT до 5, потом сидим на точке лечения
    -- (деньги / избранное / сейф / банк появятся — телепортнёмся туда,
    --  после выполнения вернёмся сюда же следующим тиком)
    if countOwned("TNT") < 5 and os.clock() >= (FS.tntIdleNext or 0) then
        FS.tntIdleNext = os.clock() + 60
        print("[LeanHub] бездействие: докупаю TNT до 5")
        Buyer.ensure("TNT", 5)
    elseif (playerPos() - HEAL_POS).Magnitude > 10 then
        TP.go(HEAL_POS, { up = 0 })
    end
    return false
end

---------------------------------------------------------------------------
-- ServerHop: одноцикловый проход и прыжок на новый сервер
---------------------------------------------------------------------------

local hopBlacklist = {}

local function fetchHopCandidates()
    local CACHE_FILE = "ohio_hop_servers_cache.json"
    local cached = nil
    local okCache, ctxt = pcall(readfile, CACHE_FILE)
    if okCache and type(ctxt) == "string" and ctxt ~= "" then
        local okDec, cdata = pcall(function()
            return game:GetService("HttpService"):JSONDecode(ctxt)
        end)
        if okDec and type(cdata) == "table" and type(cdata.servers) == "table" then
            local upd = tonumber(cdata.updatedAt) or 0
            if os.time() - upd <= 1200 then
                cached = {}
                for _, id in ipairs(cdata.servers) do
                    if type(id) == "string" and id ~= game.JobId then
                        cached[#cached + 1] = id
                    end
                end
            end
        end
    end
    local function cachedCopy()
        local res = {}
        if type(cached) == "table" then
            for _, id in ipairs(cached) do
                if type(id) == "string" and id ~= game.JobId then
                    res[#res + 1] = id
                end
            end
        end
        return res
    end
    -- при 429/ошибке API не долбим запросами каждые 4 секунды
    if os.clock() < (FS.hopApiCooldownUntil or 0) then
        return cachedCopy()
    end

    local out = {}
    local cursor = ""
    local apiOk = false
    local retryAfter = nil
    local reqFn = request or http_request
    for _ = 1, 3 do
        local url = string.format(
            "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
            game.PlaceId,
            cursor ~= "" and ("&cursor=" .. cursor) or ""
        )
        local body = nil
        if type(reqFn) == "function" then
            local okReq, res = pcall(function()
                return reqFn({
                    Url = url,
                    Method = "GET",
                    Headers = { ["Cache-Control"] = "no-cache" },
                })
            end)
            if okReq and type(res) == "table" then
                local code = tonumber(res.StatusCode)
                if code == 200 and type(res.Body) == "string" then
                    body = res.Body
                else
                    if code == 429 then
                        local h = res.Headers
                        if type(h) == "table" then
                            retryAfter = tonumber(h["retry-after"] or h["Retry-After"])
                        end
                    end
                    break
                end
            else
                break
            end
        else
            local okGet, b = pcall(function()
                return game:HttpGet(url)
            end)
            if okGet and type(b) == "string" then
                body = b
            else
                break
            end
        end
        local ok2, data = pcall(function()
            return game:GetService("HttpService"):JSONDecode(body)
        end)
        if not ok2 or type(data) ~= "table" or type(data.data) ~= "table" then
            break
        end
        apiOk = true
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

    if apiOk then
        FS.hopApiCooldownUntil = 0
        if #out > 0 then
            pcall(function()
                writefile(CACHE_FILE, game:GetService("HttpService"):JSONEncode({
                    updatedAt = os.time(),
                    servers = out,
                }))
            end)
        else
            FS.hopApiCooldownUntil = os.clock() + 10
        end
        return out
    end

    local waitSec = retryAfter and math.max(10, math.min(300, retryAfter)) or 45
    FS.hopApiCooldownUntil = os.clock() + waitSec
    if FS.dbg then
        pcall(FS.dbg, "HOP", "api failed", "cooldown=", tostring(waitSec),
            "cached=", tostring(cached and #cached or 0))
    end
    return cachedCopy()
end

-- Общий реестр для ServerHop-клиентов: пишем тот же ohio_bot_<UserId>.json,
-- что и обычный AutoFarm/registry. Так hop-клиенты видят друг друга (и обычные
-- клиенты видят hop-клиентов) и не выбирают один и тот же сервер.
local HOP_PEER_PREFIX = "ohio_bot_"
local HOP_PEER_SUFFIX = ".json"
local HOP_PEER_TTL = 30
local hopClaimTarget = ""

local function writeHopClaim(jobIdVal, targetVal)
    local target = tostring(targetVal or "")
    local payload = {
        active = true,
        placeId = game.PlaceId,
        userId = tonumber(LP.UserId) or 0,
        name = tostring(LP.Name or ""),
        jobId = tostring(jobIdVal or ""),
        targetJobId = target,
        state = (target ~= "") and "claim" or "active",
        jobSince = os.time(),
        epoch = MY_EPOCH,
        updatedAt = os.time(),
    }
    pcall(function()
        writefile(HOP_PEER_PREFIX .. tostring(LP.UserId) .. HOP_PEER_SUFFIX,
            game:GetService("HttpService"):JSONEncode(payload))
    end)
    hopClaimTarget = target
end

-- busy[jobId] = true — сервер сейчас занят другим клиентом LeanHub;
-- claims[jobId] = minUserId — другой клиент целится/зарезервировал этот сервер.
local function readHopPeerState()
    local busy, claims = {}, {}
    local okList, files = pcall(listfiles, "")
    if not okList or type(files) ~= "table" then return busy, claims end
    local now = os.time()
    local myId = tonumber(LP.UserId) or 0
    local seen = {}
    for _, entry in ipairs(files) do
        local base = tostring(entry):match("([^/\\]+)$") or tostring(entry)
        if not seen[base] and base:sub(1, #HOP_PEER_PREFIX) == HOP_PEER_PREFIX
            and base:sub(-#HOP_PEER_SUFFIX) == HOP_PEER_SUFFIX then
            seen[base] = true
            local isFile = false
            pcall(function() isFile = isfile(base) end)
            if isFile then
                local okr, txt = pcall(readfile, base)
                if okr and type(txt) == "string" and txt ~= "" then
                    local okj, d = pcall(function()
                        return game:GetService("HttpService"):JSONDecode(txt)
                    end)
                    if okj and type(d) == "table" then
                        local uid = tonumber(d.userId)
                            or tonumber(base:sub(#HOP_PEER_PREFIX + 1, #base - #HOP_PEER_SUFFIX))
                        local upd = tonumber(d.updatedAt) or 0
                        local age = now - upd
                        local placeOk = (d.placeId == nil) or (tonumber(d.placeId) == game.PlaceId)
                        if uid and uid ~= myId and age >= -5 and age <= HOP_PEER_TTL
                            and d.active ~= false and placeOk then
                            local job = tostring(d.jobId or "")
                            local tgt = tostring(d.targetJobId or "")
                            if job ~= "" then busy[job] = true end
                            if tgt ~= "" then
                                local prev = claims[tgt]
                                if not prev or uid < prev then claims[tgt] = uid end
                            end
                        end
                    end
                end
            end
        end
    end
    return busy, claims
end

local function pickHopServer(minAwayMinutes)
    mergeHopHistoryFromFile()
    local now = os.time()
    local awayMin = tonumber(minAwayMinutes) or tonumber(cfg.hopMinAway) or 10
    local minAway = math.max(0, awayMin) * 60
    local busy, claims = readHopPeerState()
    local cur = tostring(game.JobId or "")
    for _, id in ipairs(fetchHopCandidates()) do
        local last = hopHistory[id]
        local black = hopBlacklist[id] or 0
        if id ~= cur and not busy[id] and not claims[id]
            and os.clock() >= black and (not last or (now - last) >= minAway) then
            return id
        end
    end
    return nil
end

local function doServerHop()
    saveHopHistory()
    local myId = tonumber(LP.UserId) or 0
    local curJob = tostring(game.JobId or "")
    while not stopped and hopMode and getgenv().__OhioFarmEpoch == MY_EPOCH
        and not (FS.isFarmBlockedByFriends and FS.isFarmBlockedByFriends())
        and not (FS.isFriendsCheckPending and FS.isFriendsCheckPending())
        and not FS.staffHopActive do
        local id = pickHopServer()
        if id then
            -- Резервируем выбранный сервер в общем реестре, чтобы другой аккаунт
            -- не прыгнул туда же. При одновременной заявке побеждает меньший UserId.
            writeHopClaim(curJob, id)
            task.wait(0.7 + math.random() * 0.35)
            local busy, claims = readHopPeerState()
            local rival = claims[id]
            if busy[id] or (rival and rival < myId) then
                hopBlacklist[id] = os.clock() + 300
                writeHopClaim(curJob, "")
                print("[LeanHub] hop: " .. id .. " уже занят/зарезервирован ("
                    .. (rival and ("user " .. tostring(rival)) or "active job") .. ") — беру другой")
                task.wait(0.2)
                continue
            else
                print("[LeanHub] hop -> " .. id)
                local ok, err = pcall(function()
                    game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, id, LP)
                end)
                if ok then
                    return true -- телепорт пошёл; на новом сервере скрипт стартует заново
                end
                warn("[LeanHub] hop fail: " .. tostring(err))
                writeHopClaim(curJob, "")
                hopBlacklist[id] = os.clock() + 300 -- не пробуем тот же сервер 5 минут
            end
        end
        task.wait(math.max(5, cfg.hopRetry or 20))
    end
    return false
end

-- ServerHop использует тот же FS.autoFarmTick, что и обычный AutoFarm:
-- банк/ювелирка/сейфы/treasure/деньги/печеньки, keycard-двери, избранное,
-- аирдропы, дилер, кейсы (включая открытие своих), Gem Cabinet, Christmas и т.д.
task.spawn(function()
    local function hopCyclesAvailable()
        for _, cyc in ipairs(CYCLES) do
            if cfg[cyc.key] and cyc.check() then return true end
        end
        return false
    end

    local function hopTickOnce()
        if type(FS.autoFarmTick) ~= "function" then return false end
        local ok, did = pcall(FS.autoFarmTick)
        if not ok then
            warn("[LeanHub] hop autoFarmTick: " .. tostring(did))
            FS.dbg("ERROR", "hop tick", "err=", tostring(did), "ctx=", FS.dbgContext())
            task.wait(1)
            return false
        end
        return did == true
    end

    -- heartbeat общего реестра: пока идёт проход по серверу, держим запись
    -- ohio_bot_<UserId>.json свежей, чтобы другие аккаунты не прыгнули сюда же.
    task.spawn(function()
        while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
            if hopMode
                and not (FS.isFarmBlockedByFriends and FS.isFarmBlockedByFriends())
                and not (FS.isFriendsCheckPending and FS.isFriendsCheckPending()) then
                writeHopClaim(tostring(game.JobId or ""), hopClaimTarget or "")
            end
            task.wait(5)
        end
    end)

    while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
        if not hopMode then
            task.wait(0.5)
            continue
        end
        if FS.staffHopActive then
            task.wait(0.2)
            continue
        end
        if (FS.isFarmBlockedByFriends and FS.isFarmBlockedByFriends())
            or (FS.isFriendsCheckPending and FS.isFriendsCheckPending()) then
            task.wait(0.5)
            continue
        end
        while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH
            and (type(FS.autoFarmTick) ~= "function"
                or type(FS.walkOffForceFieldStep) ~= "function"
                or type(FS.openOwnedCasesStep) ~= "function") do
            task.wait(0.05)
        end
        if stopped or not hopMode or getgenv().__OhioFarmEpoch ~= MY_EPOCH then break end
        saveHopHistory()
        writeHopClaim(tostring(game.JobId or ""), "")
        if FS.stealth and FS.stealth.isEnabled() then FS.stealth.safeZone() end
        -- В ServerHop-режиме нет дома с Gem Cabinet — арендуем на текущем сервере,
        -- иначе autoStoreGemsStep не сможет складывать гемы.
        if cfg.autoStoreGems and FS.autoRentHouseStep then
            for _ = 1, 4 do
                if stopped or not hopMode or getgenv().__OhioFarmEpoch ~= MY_EPOCH then break end
                local okRent, rentDone = pcall(FS.autoRentHouseStep)
                if okRent and rentDone then break end
                task.wait(0.4)
            end
            if FS.stealth and FS.stealth.isEnabled() then FS.stealth.safeZone() end
        end
        print("[LeanHub] hop-цикл: обычный AutoFarm (банк/сейфы/ювелирка/кейсы/избранное/Christmas и т.д.)")
        local drainGuard = 0
        while not stopped and hopMode and getgenv().__OhioFarmEpoch == MY_EPOCH
            and drainGuard < 600 and hopCyclesAvailable() do
            drainGuard += 1
            local did = hopTickOnce()
            task.wait(did and 0.25 or 0.5)
        end
        if FS.stealth and FS.stealth.isEnabled() then FS.stealth.safeZone() end
        print("[LeanHub] hop-цикл: избранное на " .. tostring(cfg.hopFavSec) .. " c")
        local favTarget = math.max(0, tonumber(cfg.hopFavSec) or 13)
        local favStart = os.clock()
        while not stopped and hopMode and getgenv().__OhioFarmEpoch == MY_EPOCH
            and (os.clock() - favStart) < favTarget do
            local did = hopTickOnce()
            task.wait(did and 0.25 or 0.5)
        end
        if FS.stealth and FS.stealth.isEnabled() then FS.stealth.safeZone() end
        if cfg.christmasMode then
            print("[LeanHub] hop-цикл: Christmas " .. tostring(cfg.hopChristmasSec or 20) .. " c")
            local xmasTarget = math.max(0, tonumber(cfg.hopChristmasSec) or 20)
            local xmasStart = os.clock()
            while not stopped and hopMode and getgenv().__OhioFarmEpoch == MY_EPOCH
                and (os.clock() - xmasStart) < xmasTarget do
                local did = hopTickOnce()
                task.wait(did and 0.25 or 0.5)
            end
        end
        if FS.stealth and FS.stealth.isEnabled() then FS.stealth.safeZone() end
        -- не прыгаем, пока не вылутаем активный Santadrop/Airdrop (до 110 c:
        -- самолёт/парашют + 4 удержания по 10 c для Santadrop)
        if FS.airdropLootPending and cfg.autoAirdrop then
            local airdropDeadline = os.clock() + 110
            while not stopped and hopMode and getgenv().__OhioFarmEpoch == MY_EPOCH
                and os.clock() < airdropDeadline and FS.airdropLootPending() do
                local did = hopTickOnce()
                task.wait(did and 0.25 or 0.5)
            end
        end
        print("[LeanHub] hop-цикл: прыжок на новый сервер")
        doServerHop()
        task.wait(2)
    end
end)

---------------------------------------------------------------------------
-- PlayerSpy: серверхоп по серверам и поиск заданных игроков
---------------------------------------------------------------------------

-- raw main у GitHub кешируется на ~5 минут; для загрузчиков берём актуальный
-- commit SHA через API и пинним raw-ссылку на него (fallback — raw main).
FS.resolveLoaderUrl = function()
    local ts = tostring(os.time())
    local okApi, body = pcall(function()
        return game:HttpGet("https://api.github.com/repos/BapeHik721/scripts/git/ref/heads/main?t=" .. ts)
    end)
    if okApi and type(body) == "string" and body ~= "" then
        local okj, data = pcall(function()
            return game:GetService("HttpService"):JSONDecode(body)
        end)
        local sha = okj and type(data) == "table" and type(data.object) == "table"
            and data.object.sha or nil
        if type(sha) == "string" and sha:match("^[0-9a-fA-F]+$") then
            return "https://raw.githubusercontent.com/BapeHik721/scripts/" .. sha .. "/leanhub%20beta.luau"
        end
    end
    return OHIO_LOADSTRING_URL .. "?t=" .. ts
end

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
        string.format("loadstring(game:HttpGet(%q))()", FS.resolveLoaderUrl()),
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
    local threadUrl = tostring(cfg.threadWebhookUrl or ""):match("^%s*(.-)%s*$") or ""
    local spyThread = tostring(cfg.threadPlayerSpy or ""):match("^%s*(.-)%s*$") or ""
    local url
    if spyThread ~= "" and threadUrl:match("^https?://[%w%.%-:]+/api/webhooks/%d+/[%w_%-]+") then
        local sep = threadUrl:find("?", 1, true) and "&" or "?"
        url = threadUrl .. sep .. "thread_id=" .. spyThread
    else
        url = spyCfg.webhookUrl or cfg.webhookUrl
    end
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
        warn("[LeanHub] spy webhook: URL не задан (Notify URL)")
        return false
    end
    local content = string.format(
        "🎯 Target detected!\n==================\n👤 Bot: %s\n🕵️ Target: %s\n🏷️ DisplayName: %s\n🔗 Profile: https://www.roblox.com/users/%d/profile\n⌛ Time: <t:%d:R>\n🆔 JobID: %s",
        LP.Name, plr.Name, plr.DisplayName, plr.UserId, os.time(), game.JobId
    )
    local reqFn = request or http_request or syn_request
    if type(reqFn) ~= "function" then
        warn("[LeanHub] spy webhook: request() недоступен")
        return false
    end
    local payload
    if url:find("/api/webhooks/", 1, true) then
        payload = FS.discordWebhookPayload(content, false, 0x8B0000) -- player spy: тёмно-красный
    else
        payload = { content = content }
        if type(secret) == "string" and secret ~= "" then
            payload.secret = secret
        end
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
        print("[LeanHub] spy webhook отправлен: " .. tostring(plr.Name) .. " (HTTP " .. tostring(code) .. ")")
        return true
    end
    warn("[LeanHub] spy webhook fail: HTTP " .. tostring(code) .. " " .. tostring(ok and (res and res.Body) or res))
    return false
end

local function spyHopNext()
    saveHopHistory()
    local retry = math.max(5, tonumber(spyCfg.retrySeconds) or tonumber(cfg.hopRetry) or 20)
    local minAway = tonumber(spyCfg.minAwayMinutes) or tonumber(cfg.hopMinAway) or 10
    while spyShouldRun() do
        local id = pickHopServer(minAway)
        if id then
            print("[LeanHub] spy hop -> " .. id)
            local queued = queueLoadstringOnTeleport(table.concat(buildSpyLoaderLines(), "\n"))
            if not queued then
                print("[LeanHub] spy: queue_on_teleport недоступен — на новом сервере запусти конфиг+лоадстринг вручную")
            end
            local ok, err = pcall(function()
                game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, id, LP)
            end)
            if ok then
                return true
            end
            warn("[LeanHub] spy hop fail: " .. tostring(err))
            hopBlacklist[id] = os.clock() + 300
        end
        task.wait(retry)
    end
    return false
end

if spyMode then
    task.spawn(function()
        if #spyCfg.targets == 0 then
            warn("[LeanHub] PlayerSpy: не указаны игроки (players)")
            return
        end
        local names = {}
        for _, tg in ipairs(spyCfg.targets) do table.insert(names, tg.name) end
        print("[LeanHub] PlayerSpy: старт | цели: " .. table.concat(names, "; ")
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
            print("[LeanHub] PlayerSpy: НАЙДЕНЫ " .. table.concat(namesFound, ", ")
                .. " | JobID=" .. game.JobId .. " — поиск остановлен")
            FS.dbg("PLAYERSPY", "FOUND", "names=", table.concat(namesFound, ","), "ctx=", FS.dbgContext())
            for i, plr in ipairs(found) do
                print(string.format("[LeanHub] PlayerSpy: %s detected! DisplayName=%s UserId=%d Profile=https://www.roblox.com/users/%d/profile",
                    plr.Name, plr.DisplayName, plr.UserId, plr.UserId))
                if spyCfg.webhook then
                    spySendWebhook(plr)
                    if i < #found then task.wait(1) end
                end
            end
            return
        end

        print("[LeanHub] PlayerSpy: заданных игроков нет — хоп на следующий сервер")
        spyHopNext()
    end)
end

do
    -- ===== АВТО-КЕЙСЫ, АВТО-ПРОДАЖА ДИЛЕРУ, АВТО-АИРДРОПЫ =====
    FS.autoCaseList = {
        { key = "Series4Heavy", name = "Series 4 Heavy", price = 20000 },
        { key = "Series4Light", name = "Series 4 Light", price = 10000 },
        { key = "Series3Heavy", name = "Series 3 Heavy", price = 20000 },
        { key = "Series3Light", name = "Series 3 Light", price = 10000 },
        { key = "Series2Heavy", name = "Series 2 Heavy", price = 20000 },
        { key = "Series2Light", name = "Series 2 Light", price = 10000 },
        { key = "HeavyWeapons", name = "Series 1 Heavy", price = 20000 },
        { key = "SmallArms", name = "Series 1 Light", price = 10000 },
    }
    do
        local labels, byLabel, byKey = {}, {}, {}
        for _, c in ipairs(FS.autoCaseList) do
            local label = c.name .. " — $" .. tostring(c.price)
            table.insert(labels, label)
            byLabel[label] = c.key
            byKey[c.key] = label
        end
        FS.autoCaseLabels = labels
        FS.autoCaseLabelToKey = byLabel
        FS.autoCaseKeyToLabel = byKey
    end
    FS.caseLabelsFromPick = function(pick)
        local out = {}
        if type(pick) ~= "table" then return out end
        for _, c in ipairs(FS.autoCaseList or {}) do
            if pick[c.key] then
                table.insert(out, (FS.autoCaseKeyToLabel and FS.autoCaseKeyToLabel[c.key]) or c.name)
            end
        end
        return out
    end
    FS.casePickFromLabels = function(list)
        local out = {}
        local map = FS.autoCaseLabelToKey or {}
        if type(list) ~= "table" then return out end
        for _, label in ipairs(list) do
            local key = map[label]
            if not key then
                local name = tostring(label):match("^(.-)%s+—%s+%$")
                for _, c in ipairs(FS.autoCaseList or {}) do
                    if c.name == name or c.key == label then key = c.key break end
                end
            end
            if key then out[key] = true end
        end
        return out
    end
    FS.autoCasesState = { nextAt = 0, rr = 0, caseNextAt = {}, completed = {}, pendingKey = nil, pendingCount = 0, pendingTries = 0 }
    FS.ownedCasesState = { nextAt = 0 }
    FS.dealerState = { nextAt = 0, fails = 0 }
    FS.airdropState = { nextThrowAt = 0, nextLootAt = 0, models = setmetatable({}, { __mode = "k" }) }

    -- ForceField (спавн-щит) на персонаже: идём вперёд 0.5 c, чтобы он пропал
    FS.walkOffForceFieldStep = function()
        if not cfg.farm then return false end
        local c = LP.Character
        local humC = c and c:FindFirstChildOfClass("Humanoid")
        if not (c and humC and humC.Health > 0) then return false end
        if not c:FindFirstChildOfClass("ForceField") then return false end
        local VIM = game:GetService("VirtualInputManager")
        local function key(down)
            pcall(function()
                VIM:SendKeyEvent(down, Enum.KeyCode.W, false, game)
            end)
        end
        key(true)
        task.delay(0.65, function() key(false) end)
        local okWait, waitErr = pcall(task.wait, 0.5)
        if not okWait then
            key(false)
        end
        key(false)
        if FS.dbg then
            local still = LP.Character and LP.Character:FindFirstChildOfClass("ForceField") ~= nil
            pcall(FS.dbg, "SHIELD", "walked forward 0.5s", "still=", tostring(still),
                "err=", tostring(waitErr), "ctx=", FS.dbgContext())
        end
        return true
    end

    -- Авто-покупка и открытие кейсов за $ с резервом денег
    FS.autoCasesStep = function()
        if stopped or dead() then return false end
        if not cfg.autoCases or not cfg.farm then return false end
        local st = FS.autoCasesState
        local now = os.clock()
        if now < (st.nextAt or 0) then return false end

        local function openOwnedCase(key)
            local okOpen, opened, info
            for attempt = 1, 5 do
                task.wait(attempt == 1 and 0.32 or 0.22)
                okOpen, opened, info = pcall(function()
                    return Signal.InvokeServer("openCase", key)
                end)
                if okOpen and opened then
                    local skin = type(info) == "table" and info.skinName or nil
                    local item = type(info) == "table" and info.itemName or nil
                    print("[LeanHub] auto case: открыт " .. tostring(key) .. (skin and (" — " .. tostring(skin)) or ""))
                    FS.dbg("CASE_OPEN", "auto opened", "case=", key, "item=", tostring(item), "skin=", tostring(skin), "ctx=", FS.dbgContext())
                    return true
                end
                FS.dbg("CASE_OPEN", "auto attempt failed", "case=", key, "attempt=", attempt,
                    "ok=", tostring(okOpen), "opened=", tostring(opened), "ctx=", FS.dbgContext())
            end
            warn("[LeanHub] auto case: openCase fail " .. tostring(key) .. ": " .. tostring(okOpen and opened or opened))
            FS.dbg("CASE_OPEN", "auto FAILED all attempts", "case=", key, "ctx=", FS.dbgContext())
            return false
        end

        if (st.pendingCount or 0) > 0 and st.pendingKey then
            st.pendingTries = (st.pendingTries or 0) + 1
            st.nextAt = now + 0.7
            if openOwnedCase(st.pendingKey) then
                st.pendingCount = math.max(0, (st.pendingCount or 0) - 1)
                st.pendingTries = 0
                if st.pendingCount <= 0 then st.pendingKey = nil end
            elseif (st.pendingTries or 0) >= 3 then
                st.pendingKey = nil
                st.pendingCount = 0
                st.pendingTries = 0
            end
            return true
        end

        local reserve = math.max(0, tonumber(cfg.autoCasesReserve) or 30000)
        local picks = type(cfg.autoCasesPick) == "table" and cfg.autoCasesPick or {}
        local list = FS.autoCaseList
        local cash = money()
        local chosen
        local n = #list
        for i = 1, n do
            local idx = ((st.rr or 0) + i - 1) % n + 1
            local c = list[idx]
            local readyAt = (st.caseNextAt and st.caseNextAt[c.key]) or 0
            if picks[c.key] and not (st.completed and st.completed[c.key]) and now >= readyAt
                and cash >= reserve + c.price then
                chosen = c
                st.rr = idx
                break
            end
        end
        if not chosen then return false end

        local before = money()
        local ok, bought, extra = pcall(function()
            return Signal.InvokeServer("buyCases", chosen.key, 1)
        end)
        if ok and bought then
            st.nextAt = os.clock() + 0.85
            st.fails = 0
            print(string.format("[LeanHub] auto case: куплен %s за $%d (деньги %s -> %s, резерв $%d)",
                chosen.name, chosen.price, tostring(before), tostring(money()), reserve))
            FS.dbg("CASE_BUY", "auto bought", "case=", chosen.key, "price=", chosen.price,
                "moneyBefore=", tostring(before), "moneyAfter=", tostring(money()), "reserve=", reserve,
                "ctx=", FS.dbgContext())
            if not openOwnedCase(chosen.key) then
                st.pendingKey = chosen.key
                st.pendingCount = 1
                st.pendingTries = 0
            end
            return true
        end
        if ok and type(extra) == "number" then
            if extra <= 0 then
                st.completed = st.completed or {}
                st.completed[chosen.key] = true
                print("[LeanHub] auto case: " .. chosen.name .. " — все скины собраны, больше не покупаю")
                FS.dbg("CASE_BUY", "auto completed", "case=", chosen.key, "ctx=", FS.dbgContext())
                st.nextAt = os.clock() + 0.5
            else
                st.caseNextAt = st.caseNextAt or {}
                st.caseNextAt[chosen.key] = os.clock() + 30
                FS.dbg("CASE_BUY", "auto limit", "case=", chosen.key, "remaining=", tostring(extra), "ctx=", FS.dbgContext())
                st.nextAt = os.clock() + 2
            end
            return true
        end
        st.nextAt = os.clock() + 4
        FS.dbg("CASE_BUY", "auto FAILED", "case=", chosen.key, "ok=", tostring(ok),
            "bought=", tostring(bought), "extra=", tostring(extra), "ctx=", FS.dbgContext())
        return true
    end

    -- Авто-открытие кейсов, которые уже есть у игрока (state.data.ownedCases).
    -- При включённом AutoFarm раз в 10 секунд сканируем инвентарь кейсов
    -- (включая событийные/наградные) и открываем все, что есть, через openCase.
    FS.openOwnedCasesStep = function()
        if stopped or dead() then return false end
        if not cfg.farm then return false end
        local st = FS.ownedCasesState
        if type(st) ~= "table" then
            st = { nextAt = 0 }
            FS.ownedCasesState = st
        end
        local now = os.clock()
        if now < (st.nextAt or 0) then return false end
        st.nextAt = now + 10

        local function ownedTable()
            local ok, oc = pcall(function()
                return state.data and state.data.ownedCases
            end)
            if ok and type(oc) == "table" then return oc end
            return nil
        end
        local owned = ownedTable()
        if not owned then return false end

        local failUntil = st.failUntil
        if type(failUntil) ~= "table" then
            failUntil = {}
            st.failUntil = failUntil
        end
        local cases = {}
        for key, count in pairs(owned) do
            if type(key) == "string" and key ~= "" and (failUntil[key] or 0) <= now then
                local n = math.floor(tonumber(count) or 0)
                if n > 0 then
                    cases[#cases + 1] = { key = key, count = n }
                end
            end
        end
        if #cases == 0 then return false end
        table.sort(cases, function(a, b)
            if a.count ~= b.count then return a.count > b.count end
            return a.key < b.key
        end)

        local parts, total = {}, 0
        for _, c in ipairs(cases) do
            total += c.count
            parts[#parts + 1] = c.key .. " x" .. tostring(c.count)
        end
        local summary = table.concat(parts, ", ")
        print("[LeanHub] авто-кейсы: найдено у игрока " .. tostring(total) .. " (" .. summary .. ")")
        FS.dbg("CASE_OPEN", "owned scan", "total=", tostring(total), "cases=", summary, "ctx=", FS.dbgContext())

        local openedTotal = 0
        for _, c in ipairs(cases) do
            local left = c.count
            while left > 0 and not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
                if not cfg.farm then break end
                local curOwned = ownedTable()
                local current = curOwned and math.floor(tonumber(curOwned[c.key]) or 0) or 0
                if current <= 0 then break end
                local okOpen, opened, info = pcall(function()
                    return Signal.InvokeServer("openCase", c.key)
                end)
                if okOpen and opened then
                    -- Как в игровом CaseMenu: state.data.ownedCases уменьшаем на клиенте сами.
                    local oc = ownedTable()
                    if oc then
                        oc[c.key] = math.max(math.floor(tonumber(oc[c.key]) or 0) - 1, 0)
                    end
                    failUntil[c.key] = nil
                    openedTotal += 1
                    left -= 1
                    local skin = type(info) == "table" and info.skinName or nil
                    local item = type(info) == "table" and info.itemName or nil
                    print("[LeanHub] авто-кейсы: открыт " .. c.key .. (skin and (" — " .. tostring(skin)) or ""))
                    FS.dbg("CASE_OPEN", "owned opened", "case=", c.key, "item=", tostring(item),
                        "skin=", tostring(skin), "left=", tostring(left),
                        "openedTotal=", tostring(openedTotal), "ctx=", FS.dbgContext())
                    task.wait(FS.jitter(0.35, 0.25))
                else
                    -- Сервер отказал (например, событийный кейс больше не открывается):
                    -- не долбим его каждые 10 секунд, повтор через 5 минут.
                    failUntil[c.key] = os.clock() + 300
                    warn("[LeanHub] авто-кейсы: openCase не сработал для " .. c.key
                        .. " (res=" .. tostring(okOpen and opened or opened) .. "), повтор через 5 мин")
                    FS.dbg("CASE_OPEN", "owned FAILED", "case=", c.key,
                        "ok=", tostring(okOpen), "opened=", tostring(opened),
                        "info=", tostring(info), "ctx=", FS.dbgContext())
                    break
                end
            end
        end
        return openedTotal > 0
    end

    -- Авто-продажа дилеру (Black Market): sellItem по guid работает без телепорта.
    -- Постоянное избранное не трогаем; при лимите дилера удаляем sellable-предметы.
    FS.dealerSellStep = function()
        if stopped or dead() then return false end
        if not cfg.autoSellDealer or not cfg.farm then return false end
        local st = FS.dealerState
        local now = os.clock()
        if now < (st.nextAt or 0) then return false end

        local guid, item
        for g, it in pairs(inv.items or {}) do
            if it and it.name and not it.isStashed and not (FS.dealerSkip and FS.dealerSkip[g]) then
                local sp = tonumber(it.sellPrice) or 0
                if sp > 0 and not isFavorite(it.name) then
                    guid, item = g, it
                    break
                end
            end
        end
        if not item then return false end

        local limited = (FS.dealerLimitUntil or 0) > now
        if limited then
            pcall(function() if inv.unequipAll then inv.unequipAll(true) end end)
            pcall(function() Signal.FireServer("removeItem", guid, true) end)
            task.wait(0.12)
            pcall(function() inv.remove(guid) end)
            st.nextAt = os.clock() + 0.35
            print("[LeanHub] dealer limit: удалён " .. tostring(item.name))
            FS.dbg("SELL", "discard", "item=", item.name, "guid=", guid,
                "leftSec=", string.format("%.0f", math.max(0, (FS.dealerLimitUntil or 0) - now)),
                "ctx=", FS.dbgContext())
            return true
        end

        local name = tostring(item.name)
        local beforeMoney = money()
        pcall(function() inv.setEquipped(guid) end)
        pcall(function() Signal.FireServer("equip", guid) end)
        task.wait(0.25)
        FS.lastToastText = nil
        FS.lastToastAt = nil
        local firedAt = os.clock()
        local okSell = pcall(function() Signal.FireServer("sellItem", guid) end)
        local sold = false
        local deadline = os.clock() + 1.4
        while os.clock() < deadline do
            task.wait(0.1)
            if inv.items[guid] == nil then sold = true break end
        end
        local toast = (FS.lastToastAt and FS.lastToastAt >= firedAt) and tostring(FS.lastToastText or "") or ""
        local toastSold = string.sub(string.lower(toast), 1, 5) == "sold "
        if okSell and (sold or toastSold) then
            st.fails = 0
            st.nextAt = os.clock() + 0.5
            FS.stats.sold = (FS.stats.sold or 0) + 1
            print(string.format("[LeanHub] dealer: продан %s (+$%d)", name, math.max(0, money() - beforeMoney)))
            FS.dbg("SELL", "sold", "item=", name, "guid=", guid, "moneyBefore=", tostring(beforeMoney),
                "moneyAfter=", tostring(money()), "toast=", toast, "gone=", tostring(sold), "ctx=", FS.dbgContext())
            return true
        end

        local low = string.lower(toast)
        if low:find("can't sell this item", 1, true) or low:find("cannot sell this item", 1, true) then
            FS.dealerSkip = FS.dealerSkip or {}
            FS.dealerSkip[guid] = true
            st.nextAt = os.clock() + 0.3
            FS.dbg("SELL", "not sellable, skip", "item=", name, "guid=", guid, "toast=", toast, "ctx=", FS.dbgContext())
            return true
        end

        local limitWords = {
            "dealer", "out of money", "no money", "no more money", "limit",
            "restock", "sold out", "not buying", "can't buy", "cannot buy", "full",
        }
        local limitHit = false
        for _, w in ipairs(limitWords) do
            if low:find(w, 1, true) then limitHit = true break end
        end
        st.fails = (st.fails or 0) + 1
        if limitHit or st.fails >= 2 then
            FS.dealerLimitUntil = os.clock() + 1200
            st.fails = 0
            st.nextAt = os.clock() + 0.3
            print("[LeanHub] dealer: лимит/нет денег — перехожу на удаление предметов" .. (toast ~= "" and (" (" .. toast .. ")") or ""))
            FS.dbg("SELL", "LIMIT", "item=", name, "toast=", toast, "limitWords=", tostring(limitHit), "ctx=", FS.dbgContext())
            return true
        end
        st.nextAt = os.clock() + 1.2
        FS.dbg("SELL", "FAILED", "item=", name, "guid=", guid, "toast=", toast, "fails=", st.fails, "ctx=", FS.dbgContext())
        return true
    end

    -- Авто-аирдропы: лутаем workspace.Game.Airdrops, затем бросаем все
    -- Airdrop Marker / Santa Signal под ноги (куда бы персонаж ни находился).
    FS.airdropAutoStep = function()
        if stopped or dead() then return false end
        if not cfg.autoAirdrop or not cfg.farm then return false end
        local st = FS.airdropState
        if type(st) ~= "table" then
            st = { nextThrowAt = 0, nextLootAt = 0, models = setmetatable({}, { __mode = "k" }) }
            FS.airdropState = st
        end
        st.models = st.models or setmetatable({}, { __mode = "k" })
        local now = os.clock()

        -- Hold Collect Airdrop (10 c) нельзя прерывать обычными циклами/избранным:
        -- иначе аирдроп (особенно Santadrop по Santa Signal) вообще не лутается.
        -- Прерываем только при смерти / низком HP.
        local function otherActionPending()
            if stopped or dead() or healthLow() then return true end
            return false
        end

        local function invSig()
            local cnt, ammo = 0, 0
            for _, it in pairs(inv.items or {}) do
                cnt += 1
                ammo += tonumber(it.ammoManager and it.ammoManager.ammo) or 0
            end
            return tostring(money()) .. "|" .. tostring(cnt) .. "|" .. tostring(ammo)
        end

        local function activePrompt(model)
            if not model or not model.Parent then return nil end
            for _, d in ipairs(model:GetDescendants()) do
                if d:IsA("ProximityPrompt") and d.Enabled then return d end
            end
            return nil
        end

        local function modelPosOf(model)
            if model:IsA("BasePart") then return model.Position end
            local ok, p = pcall(function() return model:GetPivot().Position end)
            if ok and p then return p end
            return pivotPos(model)
        end

        local function lootOne(model)
            local ms = st.models[model]
            if not ms then
                ms = { fires = 0, fails = 0, nextAt = 0, done = false }
                st.models[model] = ms
            end
            if ms.done or now < (ms.nextAt or 0) then return false end
            local prompt = activePrompt(model)
            if not prompt then
                ms.nextAt = os.clock() + 0.4
                return false
            end
            -- обычный аирдроп = 2 лута на игрока, Santa airdrop (Santadrop) = 4
            local mname = string.lower(tostring(model.Name or ""))
            local aname = string.lower(tostring(prompt.ActionText or ""))
            local maxLoots = (mname:find("santa", 1, true) or aname:find("santa", 1, true)) and 4 or 2
            local part = prompt.Parent
            local ppos = (part and part:IsA("BasePart") and part.Position) or modelPosOf(model) or Vector3.zero
            -- Аирдроп сначала летит на самолёте/парашюте: промпт уже включён,
            -- но сервер отклоняет удержание. Ждём, пока объект остановится.
            if ms.lastPos and (ppos - ms.lastPos).Magnitude <= 0.35 then
                ms.stableAt = ms.stableAt or os.clock()
                if os.clock() - ms.stableAt < 0.4 then
                    ms.nextAt = os.clock() + 0.15
                    return false
                end
            else
                ms.lastPos = ppos
                ms.stableAt = nil
                ms.nextAt = os.clock() + 0.25
                return false
            end
            local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
            local myPos = hrp and hrp.Position or playerPos()
            local maxDist = tonumber(prompt.MaxActivationDistance) or 10
            if maxDist <= 0 then maxDist = 10 end
            local dist = (myPos - ppos).Magnitude
            local moved = false
            local standFb = nil
            if type(FS.findPickupStandPos) == "function" then
                local okFb, fb = pcall(FS.findPickupStandPos, model, ppos, prompt)
                if okFb and fb then standFb = fb end
            end
            if dist > maxDist + 1 or standFb then
                if FS.stealth and FS.stealth.isEnabled() then
                    if standFb and type(FS.movePinnedTo) == "function" then
                        FS.movePinnedTo(standFb)
                    else
                        FS.stealth.hideAt(ppos, 5)
                    end
                else
                    if standFb then TP.go(standFb, { up = 0 }) else TP.go(ppos, { offset = 5 }) end
                end
                moved = true
                task.wait(0.55)
            end
            prompt = activePrompt(model)
            if not prompt then
                -- промпт мог временно отключиться (анимация/пауза между лутами) —
                -- не считаем это лутом и не закрываем аирдроп, просто пробуем позже
                if moved and FS.stealth and FS.stealth.isEnabled() then FS.stealth.safeZone() end
                ms.nextAt = os.clock() + 0.5
                FS.dbg("AIRDROP", "prompt vanished while approaching, retry later",
                    "model=", tostring(model.Name), "fires=", tostring(ms.fires),
                    "ctx=", FS.dbgContext())
                return true
            end
            local before = invSig()
            local interrupted = false
            local okHold, fired = pcall(function()
                return firePrompt(prompt, {
                    extraWait = 0.3,
                    abort = function()
                        if otherActionPending() then
                            interrupted = true
                            return true
                        end
                        return false
                    end,
                })
            end)
            if interrupted then
                if moved and FS.stealth and FS.stealth.isEnabled() then FS.stealth.safeZone() end
                ms.nextAt = os.clock() + 0.2
                FS.dbg("AIRDROP", "hold interrupted by other action", "model=", tostring(model.Name),
                    "fires=", tostring(ms.fires), "ctx=", FS.dbgContext())
                return true
            end
            task.wait(0.45)
            local after = invSig()
            local promptAfter = activePrompt(model)
            local gone = (not model.Parent) or (promptAfter == nil)
            local changed = after ~= before
            local ok = okHold and fired ~= false
            if moved and FS.stealth and FS.stealth.isEnabled() then FS.stealth.safeZone() end
            if changed or gone then
                ms.fires += 1
                ms.fails = 0
                if gone or ms.fires >= maxLoots then
                    ms.done = true
                    st.pendingDropUntil = 0
                else
                    ms.nextAt = os.clock() + 0.05
                end
                print("[LeanHub] airdrop: лут получен (" .. tostring(model.Name) .. ")")
                FS.dbg("AIRDROP", "looted", "model=", tostring(model.Name),
                    "fromSpot=", tostring(not moved), "fires=", tostring(ms.fires), "/", tostring(maxLoots),
                    "changed=", tostring(changed), "gone=", tostring(gone),
                    "dist=", string.format("%.0f", dist), "ctx=", FS.dbgContext())
                return true
            end
            ms.fails += 1
            if ms.fails >= 3 then
                ms.done = true
                st.pendingDropUntil = 0
            else
                ms.nextAt = os.clock() + 1.5
            end
            FS.dbg("AIRDROP", "loot attempt no effect", "model=", tostring(model.Name),
                "dist=", string.format("%.0f", dist), "maxDist=", tostring(maxDist),
                "fired=", tostring(ok and fired), "fromSpot=", tostring(not moved),
                "fails=", tostring(ms.fails), "ctx=", FS.dbgContext())
            return true
        end

        local gameFolder = workspace:FindFirstChild("Game")
        local ap = gameFolder and gameFolder:FindFirstChild("Airdrops")
        if ap and now >= (st.nextLootAt or 0) then
            if #ap:GetChildren() > 0 and otherActionPending() then
                return false
            end
            for _, model in ipairs(ap:GetChildren()) do
                if otherActionPending() then
                    return false
                end
                if lootOne(model) then
                    st.nextLootAt = os.clock() + 0.05
                    return true
                end
            end
        end

        if now >= (st.nextThrowAt or 0)
            and not (st.pendingDropUntil and now < st.pendingDropUntil) then
            local guid, item
            for g, it in pairs(inv.items or {}) do
                if it and not it.isStashed
                    and (it.name == "Airdrop Marker" or it.name == "Santa Signal")
                    and it.ammoManager and (tonumber(it.ammoManager.ammo) or 0) > 0 then
                    guid, item = g, it
                    break
                end
            end
            if guid and item then
                local char = LP.Character
                local hrp = char and char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local look = hrp.CFrame.LookVector
                    local flat = Vector3.new(look.X, 0, look.Z)
                    if flat.Magnitude > 0.05 then flat = flat.Unit else flat = Vector3.new(0, 0, 1) end
                    local target = hrp.Position + flat * 2.5 + Vector3.new(0, -2.8, 0)
                    -- Use/Throw API реворкнутого инвентаря: parabolicBeam + controller.throw
                    local okThrow, throwErr, info = FS.throwItemViaUseButton(guid, target)
                    info = info or {}
                    local origin = info.origin
                    local d = (info.origin and info.target) and (info.origin - info.target).Magnitude or 0
                    if d > 0 and info.throwDist then d = math.min(d, info.throwDist) end
                    if okThrow then
                        -- ждём появления/приземления аирдропа до ~50 c
                        st.pendingDropUntil = os.clock() + 50
                        FS.dbg("AIRDROP", "throw", "item=", item.name, "guid=", guid,
                            "ok=", tostring(okThrow),
                            "ammo=", tostring(info.ammoBefore) .. "->" .. tostring(info.ammoAfter),
                            "d=", string.format("%.1f", d),
                            "origin=", origin and string.format("%.1f,%.1f,%.1f", origin.X, origin.Y, origin.Z) or "?",
                            "land=", string.format("%.1f,%.1f,%.1f", target.X, target.Y, target.Z),
                            "ctx=", FS.dbgContext())
                    else
                        FS.dbg("AIRDROP", "throw failed", "item=", item.name, "guid=", guid,
                            "err=", tostring(throwErr),
                            "ammo=", tostring(info.ammoBefore), "ctx=", FS.dbgContext())
                    end
                end
                -- не бросаем следующие маркеры, пока первый аирдроп ещё не
                -- приземлился/лутается (Santadrop требует до 4 сборов)
                st.nextThrowAt = os.clock() + 45
                return true
            end
        end
        return false
    end

    -- Есть ли ещё не вылутанный/не обработанный аирдроп (для задержки хопа).
    FS.airdropLootPending = function()
        if not cfg.autoAirdrop or stopped or dead() then return false end
        local st = FS.airdropState
        local now = os.clock()
        if type(st) == "table" and st.pendingDropUntil and now < st.pendingDropUntil then
            return true
        end
        local gameFolder = workspace:FindFirstChild("Game")
        local ap = gameFolder and gameFolder:FindFirstChild("Airdrops")
        if not ap then return false end
        local models = type(st) == "table" and st.models or nil
        for _, model in ipairs(ap:GetChildren()) do
            local ms = models and models[model]
            if not (ms and ms.done) then
                for _, d in ipairs(model:GetDescendants()) do
                    if d:IsA("ProximityPrompt") and d.Enabled then
                        return true
                    end
                end
            end
        end
        return false
    end
end

task.spawn(function()
    print("[LeanHub] автофарм готов (вкл. — вкладка «АвтоФарм»)")
    while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH do
        local did = false
        local ok, err = pcall(function()
            if not cfg.farm or Fluent.Unloaded then return end
            if hopMode then return end -- в hop-режиме работает только hop-стейт-машина
            did = FS.autoFarmTick()
        end)

        if not ok then
            warn("[LeanHub] ошибка цикла: " .. tostring(err))
            FS.dbg("ERROR", "main loop", "err=", tostring(err), "ctx=", FS.dbgContext())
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
    Default = cfg.filter or "",
    Finished = false,
    Callback = function(value)
        cfg.filter = tostring(value or "")
        scheduleConfigSave(0.35)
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
    Default = cfg.autoFav == true,
    Callback = function(state)
        cfg.autoFav = state
        local hopFav = Options and Options.HopFavorites
        if hopFav and hopFav.Value ~= state and hopFav.SetValue then
            pcall(function() hopFav:SetValue(state) end)
        end
        scheduleConfigSave(0.35)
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
        scheduleConfigSave(0.35)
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
    Content = "Приоритеты: здоровье → постоянное избранное (вне очереди) → банк → ювелирка → сейфы → treasure map → деньги → печеньки → избранное → квесты. Переключение циклов автоматическое, телепорты централизованы.",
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
        if state and FS.isFarmBlockedByFriends and FS.isFarmBlockedByFriends() then
            cfg.farm = false
            Fluent:Notify({
                Title = "АвтоФарм",
                Content = L("Заблокировано: аккаунт в друзьях с аккаунтами фермы. Удали друзей в Roblox.", "Blocked: account is friends with farm accounts. Unfriend them in Roblox."),
                Duration = 6,
            })
            local fm = Options and Options.FarmMaster
            if fm and fm.SetValue then
                task.spawn(function()
                    task.wait()
                    pcall(function() fm:SetValue(false) end)
                end)
            end
            return
        end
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

Tabs.AutoFarm:AddToggle("IndependentFavorites", {
    Title = "Независимый цикл избранных",
    Description = "Постоянный избранный подбирается сразу, прерывая текущий цикл (временное квестовое — нет)",
    Default = cfg.independentFavorites == true,
    Callback = function(state)
        cfg.independentFavorites = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("AutoStoreGems", {
    Title = "Авто-складывание гемов",
    Description = "Постоянные избранные гемы и кольца складывать в Gem Cabinet дома",
    Default = cfg.autoStoreGems == true,
    Callback = function(state)
        cfg.autoStoreGems = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("FarmBank", {
    Title = "Банк",
    Description = "Деньги, хранилище (TNT), лут",
    Default = cfg.farmBank == true,
    Callback = function(state)
        cfg.farmBank = state
        local hopBank = Options and Options.HopBank
        if hopBank and hopBank.Value ~= state and hopBank.SetValue then
            pcall(function() hopBank:SetValue(state) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("FarmJewelry", {
    Title = "Ювелирка",
    Description = "Rubbles — TNT; любимые гемы из витрин: стекло 1 ударом, телепорт и сбор",
    Default = cfg.farmJewelry == true,
    Callback = function(state)
        cfg.farmJewelry = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("AutoGemCabinet", {
    Title = "Авто-покупка Gem Cabinet",
    Description = "Покупать Gem Cabinet при накоплении $ и ставить дома (как Santa Hat)",
    Default = cfg.autoGemCabinet == true,
    Callback = function(state)
        cfg.autoGemCabinet = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("FarmSafe", {
    Title = "Сундуки",
    Description = "Только сундуки (LargeChest/SmallChest); сейфы отключены",
    Default = cfg.farmSafe == true,
    Callback = function(state)
        cfg.farmSafe = state
        local hopSafe = Options and Options.HopSafe
        if hopSafe and hopSafe.Value ~= state and hopSafe.SetValue then
            pcall(function() hopSafe:SetValue(state) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("FarmCash", {
    Title = "Деньги с пола",
    Description = "Пачки дороже суммы ниже",
    Default = cfg.farmCash == true,
    Callback = function(state)
        cfg.farmCash = state
        local hopMoney = Options and Options.HopMoney
        if hopMoney and hopMoney.Value ~= state and hopMoney.SetValue then
            pcall(function() hopMoney:SetValue(state) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddSlider("MinCash", {
    Title = "Мин. сумма пачки",
    Description = "Собирать пачки дороже этой суммы ($)",
    Min = 0,
    Max = 10000,
    Default = cfg.minCash or 500,
    Rounding = 0,
    Callback = function(value)
        cfg.minCash = value
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("FarmTreasureMap", {
    Title = "Авто Treasure Map",
    Description = "Достать карту, взять в руку и мгновенно выкопать все клады",
    Default = cfg.farmTreasureMap == true,
    Callback = function(state)
        cfg.farmTreasureMap = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("AutoUseBoxes", {
    Title = "Юзать Component Box",
    Description = "Сразу открывать подобранные ящики",
    Default = cfg.autoUseBoxes == true,
    Callback = function(state)
        cfg.autoUseBoxes = state
        scheduleConfigSave(0.35)
    end,
})

do
    Window.ApplyAutoCasesVisibility = function(state)
        local on = state == true
        local function vis(key)
            local o = Options and Options[key]
            if o and o.SetVisible then pcall(function() o:SetVisible(on) end) end
        end
        vis("AutoCasesReserve")
        vis("AutoCasesPick")
    end
end

Tabs.AutoFarm:AddToggle("AutoAirdrop", {
    Title = "Авто-аирдропы",
    Description = "Ищет активные аирдропы и лутает их; все Airdrop Marker и Santa Signal бросает под ноги",
    Default = cfg.autoAirdrop == true,
    Callback = function(state)
        cfg.autoAirdrop = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("AutoSellDealer", {
    Title = "Авто-продажа дилеру",
    Description = "Продаёт дилеру (Black Market) предметы с ценой продажи, кроме постоянного избранного; при лимите дилера удаляет их",
    Default = cfg.autoSellDealer == true,
    Callback = function(state)
        cfg.autoSellDealer = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddToggle("AutoCases", {
    Title = "Авто-открытие кейсов",
    Description = "Покупает и сразу открывает выбранные кейсы за $, не тратя резерв",
    Default = cfg.autoCases == true,
    Callback = function(state)
        cfg.autoCases = state
        if Window.ApplyAutoCasesVisibility then Window.ApplyAutoCasesVisibility(state) end
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddSlider("AutoCasesReserve", {
    Title = "Резерв денег",
    Description = "Не покупать кейсы, если после покупки останется меньше этой суммы ($)",
    Min = 0,
    Max = 500000,
    Default = tonumber(cfg.autoCasesReserve) or 30000,
    Rounding = 0,
    Callback = function(value)
        cfg.autoCasesReserve = value
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddDropdown("AutoCasesPick", {
    Title = "Какие кейсы покупать",
    Description = "Выберите один или несколько кейсов за $ (не пряники)",
    Placeholder = "Кейсы не выбраны",
    MultiSelect = true,
    Options = FS.autoCaseLabels or {},
    Default = FS.caseLabelsFromPick(cfg.autoCasesPick),
    Callback = function(selected)
        cfg.autoCasesPick = FS.casePickFromLabels(selected)
        scheduleConfigSave(0.35)
    end,
})
if Window.ApplyAutoCasesVisibility then
    Window.ApplyAutoCasesVisibility(cfg.autoCases == true)
end

Tabs.AutoFarm:AddToggle("ChristmasMode", {
    Title = "Рождественский режим",
    Description = "Автовыполнение активных квестов Christmas Event",
    Default = cfg.christmasMode == true,
    Callback = function(state)
        cfg.christmasMode = state
        if not state then
            XMAS_TEMP_FAV.gems = false
            XMAS_TEMP_FAV.rings = false
        end
        local mg = Options and Options.MinGingerbread
        if mg and mg.SetVisible then
            pcall(function() mg:SetVisible(state == true) end)
        end
        local hopToggle = Options and Options.HopChristmas
        if hopToggle and hopToggle.Value ~= state and hopToggle.SetValue then
            pcall(function() hopToggle:SetValue(state == true) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.AutoFarm:AddSlider("MinGingerbread", {
    Title = "Мин. печеньки",
    Description = "С какого количества печенек собирать их на полу (🍪)",
    Min = 0,
    Max = 10000,
    Default = cfg.minGingerbread or 100,
    Rounding = 0,
    Callback = function(value)
        cfg.minGingerbread = value
        scheduleConfigSave(0.35)
    end,
})

do
    local mg = Options and Options.MinGingerbread
    if mg and mg.SetVisible then
        pcall(function() mg:SetVisible(cfg.christmasMode == true) end)
    end
end

Tabs.AutoFarm:AddSlider("FarmHP", {
    Title = "HP для лечения",
    Description = "Уходим лечиться при HP ниже порога",
    Min = 10,
    Max = 90,
    Default = cfg.hpThreshold or 50,
    Rounding = 0,
    Callback = function(value)
        cfg.hpThreshold = value
        scheduleConfigSave(0.35)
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
                    "Забрано: %d | Сейфов: %d | Хранилищ: %d | Кладов: %d | Банк: %d | Покупок: %d | Пачек: %d",
                    "Grabbed: %d | Safes: %d | Vaults: %d | Treasures: %d | Bank: %d | Purchases: %d | Bundles: %d"
                ),
                s.grabbed, s.safes, s.vaults, s.treasure or 0, s.cash, s.buys, s.money or 0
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
    Content = "Один клик — банк, ювелирка, военная база, корабль, ближайший шкафчик, дом (если своего нет — ближайший свободный участок).",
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
    Title = "Military Base",
    Description = "На военную базу (внутри, у забора/плаца)",
    Callback = function()
        local node = workspace:FindFirstChild("LandmarkNodes")
        node = node and node:FindFirstChild("Nodes")
        node = node and node:FindFirstChild("military")
        local targetPos
        if node then
            -- метка military стоит на линии забора; берём точку в 10 студов западнее (внутри базы)
            local x, z = node.Position.X - 10, node.Position.Z
            local groundY
            pcall(function()
                local params = RaycastParams.new()
                params.FilterType = Enum.RaycastFilterType.Exclude
                if LP.Character then
                    params.FilterDescendantsInstances = { LP.Character }
                end
                local hit = workspace:Raycast(Vector3.new(x, node.Position.Y + 40, z), Vector3.new(0, -200, 0), params)
                if hit then groundY = hit.Position.Y end
            end)
            targetPos = Vector3.new(x, groundY or (node.Position.Y - 16.9), z)
        end
        if targetPos and TP.go(targetPos, { up = 3 }) then
            Fluent:Notify({ Title = "Телепорт", Content = "Military Base", Duration = 1.5 })
        else
            Fluent:Notify({ Title = "Телепорт", Content = "Military Base не найдена", Duration = 2 })
        end
    end,
})

Tabs.Teleports:AddButton({
    Title = "Корабль",
    Description = "Пиратский корабль (на палубу)",
    Callback = function()
        local gf = workspace:FindFirstChild("Game")
        local other = gf and gf:FindFirstChild("Other")
        local ship = other and other:FindFirstChild("PirateShip")
        if not ship then
            ship = workspace:FindFirstChild("PirateShip", true)
        end
        local base = ship and ship:FindFirstChild("Base")
        local pos = (base and base.Position) or (ship and pivotPos(ship)) or nil
        if pos and TP.go(pos, { up = 3.5 }) then
            Fluent:Notify({ Title = "Телепорт", Content = "Корабль", Duration = 1.5 })
        else
            Fluent:Notify({ Title = "Телепорт", Content = "Корабль не найден", Duration = 2 })
        end
    end,
})

Tabs.Teleports:AddButton({
    Title = "Ближайший шкафчик",
    Description = "Ближайший Gun Locker на карте",
    Callback = function()
        local folder = workspace:FindFirstChild("Lockers")
        local best, bestPart, bestDist
        if folder then
            local from = playerPos()
            for _, model in ipairs(folder:GetChildren()) do
                local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
                local pos = (part and part.Position) or pivotPos(model)
                if pos then
                    local d = (pos - from).Magnitude
                    if not bestDist or d < bestDist then
                        best, bestPart, bestDist = model, part, d
                    end
                end
            end
        end
        if best then
            local dest, face
            if bestPart then
                local look = bestPart.CFrame.LookVector
                local flat = Vector3.new(look.X, 0, look.Z)
                if flat.Magnitude > 0.05 then
                    flat = flat.Unit
                else
                    flat = Vector3.new(0, 0, 1)
                end
                dest = bestPart.Position + flat * 3.5
                face = bestPart.Position
            else
                dest = pivotPos(best) or playerPos()
                face = dest
            end
            TP.go(dest, { up = 2.8, face = face })
            Fluent:Notify({
                Title = "Телепорт",
                Content = string.format("Шкафчик (%.0f студов)", bestDist or 0),
                Duration = 1.5,
            })
        else
            Fluent:Notify({ Title = "Телепорт", Content = "Шкафчики не найдены", Duration = 2 })
        end
    end,
})

Tabs.Teleports:AddButton({
    Title = "Свой дом",
    Description = "К своему участку; если дома нет — к ближайшему свободному",
    Callback = function()
        local plots = workspace:FindFirstChild("HousingPlots")
        local myZone, nearestFree, nearestFreeDist
        local from = playerPos()
        if plots then
            for _, zone in ipairs(plots:GetChildren()) do
                local owner = zone:GetAttribute("owner")
                if owner == LP.UserId or tostring(owner) == tostring(LP.UserId) then
                    myZone = zone
                    break
                end
            end
            if not myZone then
                for _, zone in ipairs(plots:GetChildren()) do
                    local owner = zone:GetAttribute("owner")
                    local free = owner == nil or owner == false or owner == 0 or owner == ""
                    if free then
                        local sign = zone:FindFirstChild("Sign")
                        local zpos
                        if sign then
                            if sign:IsA("BasePart") then
                                zpos = sign.Position
                            else
                                zpos = pivotPos(sign)
                                if not zpos then
                                    local part = sign:FindFirstChildWhichIsA("BasePart", true)
                                    zpos = part and part.Position or nil
                                end
                            end
                        end
                        zpos = zpos or pivotPos(zone)
                        if zpos then
                            local d = (zpos - from).Magnitude
                            if not nearestFreeDist or d < nearestFreeDist then
                                nearestFreeDist = d
                                nearestFree = zone
                            end
                        end
                    end
                end
            end
        end

        local chosen = myZone or nearestFree
        local sign = chosen and chosen:FindFirstChild("Sign")
        local target = sign or chosen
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
            if myZone then
                Fluent:Notify({ Title = "Телепорт", Content = L("Дом (", "Home (") .. myZone.Name .. ")", Duration = 1.5 })
            else
                Fluent:Notify({ Title = "Телепорт", Content = L("Свободный дом (", "Free house (") .. nearestFree.Name .. ")", Duration = 1.5 })
            end
        else
            local msg = myZone and "Свой участок не найден"
                or (plots and "Свободный участок не найден" or "Дома не найдены")
            Fluent:Notify({ Title = "Телепорт", Content = msg, Duration = 2 })
        end
    end,
})

Tabs.Teleports:AddButton({
    Title = "Покупка Gem Cabinet",
    Description = "К витрине Gem Cabinet в магазине мебели (FurnitureOnSale)",
    Callback = function()
        local fos = workspace:FindFirstChild("FurnitureOnSale")
        local model = fos and (fos:FindFirstChild("GemCabinet") or fos:FindFirstChild("LuxuryGemCabinet"))
        if model and tpToInstance(model, 4) then
            Fluent:Notify({ Title = "Телепорт", Content = "Gem Cabinet (" .. tostring(model.Name) .. ")", Duration = 1.5 })
        else
            Fluent:Notify({ Title = "Телепорт", Content = "Gem Cabinet не найден", Duration = 2 })
        end
    end,
})

Tabs.Teleports:AddButton({
    Title = "Дилер (Black Market)",
    Description = "К NPC-дилеру скупщика под картой",
    Callback = function()
        local bm = workspace:FindFirstChild("BlackMarket")
        local dealer = bm and bm:FindFirstChild("Dealer")
        local part = dealer and (dealer.PrimaryPart or dealer:FindFirstChildWhichIsA("BasePart", true))
        if part then
            local zpos = part.Position.Z + 10
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            if LP.Character then
                params.FilterDescendantsInstances = { LP.Character }
            end
            local hit = workspace:Raycast(Vector3.new(part.Position.X, part.Position.Y + 6, zpos), Vector3.new(0, -30, 0), params)
            local floorY = (hit and hit.Position.Y) or (part.Position.Y - 3)
            local target = Vector3.new(part.Position.X, floorY, zpos)
            if TP.go(target, { up = 2.8, face = part.Position }) then
                Fluent:Notify({ Title = "Телепорт", Content = "Дилер (Black Market)", Duration = 1.5 })
            else
                Fluent:Notify({ Title = "Телепорт", Content = "Дилер не найден", Duration = 2 })
            end
        else
            Fluent:Notify({ Title = "Телепорт", Content = "Дилер не найден", Duration = 2 })
        end
    end,
})

---------------------------------------------------------------------------
-- UI: Legit / MapInfo
---------------------------------------------------------------------------

Tabs.MapInfo:AddParagraph({
    Title = "MapInfo",
    Content = "Легитные функции: информация на игровой карте — избранные предметы и все игроки сервера.",
})

Tabs.MapInfo:AddToggle("MapInfo", {
    Title = "Избранное на карте",
    Description = "Показывать иконки/модели избранных предметов на игровой карте в их точках",
    Default = cfg.mapInfo == true,
    Callback = function(state)
        cfg.mapInfo = state == true
        scheduleConfigSave(0.35)
    end,
})

Tabs.MapInfo:AddToggle("MapPlayers", {
    Title = "Игроки на карте (Players)",
    Description = "Кнопка Players рядом с Friends / Clan / Locations — показывает всех игроков сервера",
    Default = cfg.mapPlayers == true,
    Callback = function(state)
        cfg.mapPlayers = state == true
        scheduleConfigSave(0.35)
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
    christmas = cfg.christmasMode,
}

Tabs.ServerHop:AddParagraph({
    Title = "АвтоФарм ServerHop",
    Content = "Одноцикловый проход: банк → сейфы → избранное на N секунд → Christmas-режим (если включён) → хоп на сервер, которого не было ≥10 минут. Кнопка ниже копирует лоадстринг с GitHub + конфиг; на новом сервере интерфейс не включается.",
})

Tabs.ServerHop:AddToggle("HopBank", {
    Title = "Брать: банк",
    Description = "Вскрытие и деньги банка",
    Default = hopUi.bank == true,
    Callback = function(state)
        hopUi.bank = state
        cfg.farmBank = state
        local farm = Options and Options.FarmBank
        if farm and farm.Value ~= state and farm.SetValue then
            pcall(function() farm:SetValue(state) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.ServerHop:AddToggle("HopSafe", {
    Title = "Брать: сундуки",
    Description = "Сундуки на входе в фазу",
    Default = hopUi.safes == true,
    Callback = function(state)
        hopUi.safes = state
        cfg.farmSafe = state
        local farm = Options and Options.FarmSafe
        if farm and farm.Value ~= state and farm.SetValue then
            pcall(function() farm:SetValue(state) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.ServerHop:AddToggle("HopMoney", {
    Title = "Брать: деньги с пола",
    Description = "Пачки дороже «Мин. сумма пачки»",
    Default = hopUi.money == true,
    Callback = function(state)
        hopUi.money = state
        cfg.farmCash = state
        local farm = Options and Options.FarmCash
        if farm and farm.Value ~= state and farm.SetValue then
            pcall(function() farm:SetValue(state) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.ServerHop:AddToggle("HopFavorites", {
    Title = "Брать: избранное",
    Description = "Предметы из галочек каталога",
    Default = hopUi.favorites == true,
    Callback = function(state)
        hopUi.favorites = state
        cfg.autoFav = state
        local fav = Options and Options.AutoFav
        if fav and fav.Value ~= state and fav.SetValue then
            pcall(function() fav:SetValue(state) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.ServerHop:AddToggle("HopChristmas", {
    Title = "Рождественский режим",
    Description = "Ломать подарки, выполнять квесты Christmas Event и собирать награды на каждом сервере",
    Default = hopUi.christmas == true,
    Callback = function(state)
        hopUi.christmas = state
        cfg.christmasMode = state
        local amToggle = Options and Options.ChristmasMode
        if amToggle and amToggle.Value ~= state and amToggle.SetValue then
            pcall(function() amToggle:SetValue(state == true) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.ServerHop:AddSlider("HopChristmasSec", {
    Title = "Время Christmas (сек)",
    Description = "Сколько максимум секунд в проходе выполнять Christmas-действия",
    Min = 5,
    Max = 120,
    Default = cfg.hopChristmasSec or 20,
    Rounding = 0,
    Callback = function(value)
        cfg.hopChristmasSec = value
        scheduleConfigSave(0.35)
    end,
})

Tabs.ServerHop:AddSlider("HopFavSec", {
    Title = "Время избранного (сек)",
    Description = "Активных секунд поиска перед хопом",
    Min = 5,
    Max = 120,
    Default = cfg.hopFavSec or 13,
    Rounding = 0,
    Callback = function(value)
        cfg.hopFavSec = value
        scheduleConfigSave(0.35)
    end,
})

Tabs.ServerHop:AddSlider("HopMinAway", {
    Title = "Мин. отсутствие на сервере",
    Description = "Хоп только туда, где не был столько минут",
    Min = 0,
    Max = 60,
    Default = cfg.hopMinAway or 10,
    Rounding = 0,
    Callback = function(value)
        cfg.hopMinAway = value
        scheduleConfigSave(0.35)
    end,
})

Tabs.ServerHop:AddSlider("HopRetry", {
    Title = "Пауза поиска сервера (сек)",
    Description = "Если подходящего сервера нет — ждать и повторять",
    Min = 10,
    Max = 300,
    Default = cfg.hopRetry or 20,
    Rounding = 0,
    Callback = function(value)
        cfg.hopRetry = value
        scheduleConfigSave(0.35)
    end,
})

-- ServerHop должен запускать ту же актуальную версию скрипта (leanhub beta.luau),
-- что и обычный AutoFarm, а не старый leanhub.luau.
local HOP_LOADSTRING_URL = OHIO_LOADSTRING_URL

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
            "  bank = %s, safes = %s, money = %s, favorites = %s, useBoxes = %s, christmas = %s,",
            tostring(hopUi.bank == true), tostring(hopUi.safes == true),
            tostring(hopUi.money == true), tostring(hopUi.favorites == true), tostring(cfg.autoUseBoxes == true),
            tostring(cfg.christmasMode == true)
        ),
        string.format(
            "  favSeconds = %d, christmasSeconds = %d, minGingerbread = %d, minAwayMinutes = %d, retrySeconds = %d,",
            math.floor(cfg.hopFavSec or 13), math.floor(cfg.hopChristmasSec or 20),
            math.floor(tonumber(cfg.minGingerbread) or 0),
            math.floor(cfg.hopMinAway or 10), math.floor(cfg.hopRetry or 20)
        ),
        string.format(
            "  jewelry = %s, treasure = %s, storeGems = %s, gemCabinet = %s, airdrop = %s, sellDealer = %s, autoCases = %s, autoCasesReserve = %d, blockFarmOnFriends = %s,",
            tostring(cfg.farmJewelry == true), tostring(cfg.farmTreasureMap == true),
            tostring(cfg.autoStoreGems == true), tostring(cfg.autoGemCabinet == true), tostring(cfg.autoAirdrop == true),
            tostring(cfg.autoSellDealer == true), tostring(cfg.autoCases == true),
            math.floor(tonumber(cfg.autoCasesReserve) or 30000),
            tostring(cfg.blockFarmOnFriends ~= false)
        ),
        "  items = {" .. table.concat(itemStrs, ", ") .. "},",
        "}",
        string.format("loadstring(game:HttpGet(%q))()", FS.resolveLoaderUrl()),
    }
    return table.concat(lines, "\n")
end
-- Используется queueReload/FS.staffHop, чтобы в ServerHop-режиме после
-- staff-hop/коллизии на новом сервере снова стартовал ServerHop с тем же конфигом.
FS.buildHopLoader = buildHopCopyText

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
        print("[LeanHub] hop-конфиг (" .. #text .. " байт): " .. text:sub(1, 120) .. "…")
    end,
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
        scheduleConfigSave(0.35)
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
        print("[LeanHub] каталог предметов: " .. #items)
    end)
    if not ok then
        warn("[LeanHub] каталог: " .. tostring(err))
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
        scheduleConfigSave(0.35)
    end,
})

Tabs.PlayerSpy:AddSlider("SpyInterval", {
    Title = "Интервал между серверхопами (сек)",
    Description = "Пауза на сервере перед проверкой игроков и хопом",
    Min = 1,
    Max = 120,
    Default = cfg.spyInterval or 10,
    Rounding = 0,
    Callback = function(value)
        cfg.spyInterval = value
        scheduleConfigSave(0.35)
    end,
})

Tabs.PlayerSpy:AddToggle("SpyWebhook", {
    Title = "Уведомлять на вебхук",
    Description = "Отправлять сообщение в Discord при обнаружении игрока",
    Default = cfg.spyWebhook == true,
    Callback = function(state)
        cfg.spyWebhook = state
        scheduleConfigSave(0.35)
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
            string.format("loadstring(game:HttpGet(%q))()", FS.resolveLoaderUrl()),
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
        print("[LeanHub] spy-конфиг (" .. #text .. " байт): " .. text:sub(1, 120) .. "…")
    end,
})

---------------------------------------------------------------------------
-- UI: Christmas Event — квесты из нового меню
---------------------------------------------------------------------------

-- вынесено в отдельную функцию, чтобы не упереться в лимит регистров главного чанка
local function setupChristmasEvent()

local function stripRichText(s)
    return (tostring(s or ""):gsub("<.->", ""))
end

local function commaNum(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local sign = ""
    if s:sub(1, 1) == "-" then
        sign = "-"
        s = s:sub(2)
    end
    local out = s:reverse():gsub("(%d%d%d)", "%1,")
    out = out:reverse()
    if out:sub(1, 1) == "," then out = out:sub(2) end
    return sign .. out
end

local function clockStr(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    local s = sec % 60
    if h > 0 then
        return string.format("%02d:%02d:%02d", h, m, s)
    end
    return string.format("%02d:%02d", m, s)
end

local function getChristmasQuestDefs()
    local ok, mod = pcall(function()
        return rs.devv.shared.Indicies.Christmas.christmasQuests
    end)
    if not ok or not mod then return nil end
    local ok2, defs = pcall(require, mod)
    if ok2 and type(defs) == "table" then return defs end
    return nil
end

local function getChristmasQuestsHolder()
    local pg = LP:FindFirstChild("PlayerGui")
    local menu = pg and pg:FindFirstChild("ChristmasMenu")
    local frame = menu and menu:FindFirstChild("Frame")
    local holder = frame and frame:FindFirstChild("Holder")
    local quests = holder and holder:FindFirstChild("Quests")
    local list = quests and quests:FindFirstChild("Holder")
    return list
end

-- Возвращает таблицу:
-- { active = { {slot, attribute, category, tier, title, progress, requirement, percent, reached,
--               claimable, timerRemaining, gingerbread, gingerbreadEffective, rewardText, ...}, ... },
--   bySlot = { [1..3] = ... }, pool = { все возможные тиры из christmasQuests }, boostPercent, ... }
local function parseChristmasQuests()
    local defs = getChristmasQuestDefs()
    local holder = getChristmasQuestsHolder()

    local friends = tonumber(LP:GetAttribute("friendsPlaying")) or 0
    local boost = 0
    if friends > 0 then boost += 0.05 end
    boost += 0.01 * math.min(5, friends)
    boost = math.max(0, math.min(0.1, boost))

    local pool = {}
    if defs then
        for cat, def in pairs(defs) do
            if type(def) == "table" and type(def.tiers) == "table" then
                for tierIdx, tier in ipairs(def.tiers) do
                    local req = tonumber(tier.requirement) or 0
                    local reqText = tostring(req)
                    if type(def.formatStat) == "function" then
                        local okF, v = pcall(def.formatStat, req)
                        if okF then reqText = tostring(v) end
                    end
                    local title = cat
                    if type(def.title) == "string" then
                        local okT, v = pcall(string.format, def.title, "0, 170, 0", reqText, req ~= 1 and "s" or "")
                        if okT then title = stripRichText(v) end
                    end
                    table.insert(pool, {
                        category = cat,
                        tier = tierIdx,
                        title = title,
                        requirement = req,
                        requirementText = reqText,
                        gingerbread = tonumber(tier.gingerbread) or 0,
                        oneTime = def.oneTime == true,
                    })
                end
            end
        end
        table.sort(pool, function(a, b)
            if a.category == b.category then return a.tier < b.tier end
            return a.category < b.category
        end)
    end

    local active, bySlot = {}, {}
    for slot = 1, 3 do
        local rawAttr = LP:GetAttribute("Q" .. slot)
        local frame = holder and holder:FindFirstChild("Quest" .. slot)
        local labelRaw, labelPlain, uiRewardText, uiTimerText, uiCollectVisible
        if frame then
            local lbl = frame:FindFirstChild("Label", true)
            if lbl then
                labelRaw = lbl.Text
                labelPlain = stripRichText(lbl.Text)
            end
            local rewards = frame:FindFirstChild("Rewards")
            local ging = rewards and rewards:FindFirstChild("Gingerbread")
            local gl = ging and ging:FindFirstChild("Label", true)
            if gl then uiRewardText = gl.Text end
            local tm = frame:FindFirstChild("Timer", true)
            if tm then uiTimerText = tm.Visible and tm.Text or nil end
            local cb = frame:FindFirstChild("CollectButton", true)
            if cb then uiCollectVisible = cb.Visible == true end
        end

        local q
        if rawAttr ~= nil then
            local category, tierStr = tostring(rawAttr):match("^(.-)_(%d+)$")
            local tierIdx = tonumber(tierStr)
            local def = defs and category and defs[category]
            local tier = def and tierIdx and def.tiers and def.tiers[tierIdx]
            local req = tier and tonumber(tier.requirement) or 0
            local progress = tonumber(LP:GetAttribute("Q" .. slot .. "Progress")) or 0
            local timerAt = tonumber(LP:GetAttribute("Q" .. slot .. "Timer")) or 0

            local reqText, progText = tostring(req), tostring(progress)
            if def and type(def.formatStat) == "function" then
                local ok1, v1 = pcall(def.formatStat, req)
                if ok1 then reqText = tostring(v1) end
                local ok2, v2 = pcall(def.formatStat, progress)
                if ok2 then progText = tostring(v2) end
            end

            local percent = 0
            if category == "playtime" and req > 0 then
                percent = math.clamp(math.floor(progress / 60) / math.floor(req / 60), 0, 1)
            elseif req > 0 then
                percent = math.clamp(progress / req, 0, 1)
            end
            local reached = percent >= 1
            local frameCompleted = frame and frame:GetAttribute("isCompleted")
            local claimable
            if frameCompleted ~= nil then
                claimable = frameCompleted == true
            else
                claimable = reached and timerAt <= 0
            end

            local title
            if def and type(def.title) == "string" then
                local okT, v = pcall(string.format, def.title, claimable and "85, 255, 0" or "0, 170, 0", reqText, req ~= 1 and "s" or "")
                if okT then title = stripRichText(v) end
            end
            if not title and labelPlain then
                title = labelPlain:match("^(.-)%s*%((.-)/(.-)%)%s*$") or labelPlain
            end
            if title then title = title:match("^%s*(.-)%s*$") end

            local baseG = tier and tonumber(tier.gingerbread) or 0
            local effG = math.floor(baseG * (1 + boost))
            q = {
                slot = slot,
                attribute = tostring(rawAttr),
                category = category or "?",
                tier = tierIdx or 0,
                title = title or ("Quest " .. slot),
                requirement = req,
                requirementText = reqText,
                progress = progress,
                progressText = progText,
                percent = percent,
                reached = reached,
                claimable = claimable,
                timerAt = timerAt,
                timerRemaining = timerAt > 0 and math.max(0, timerAt - os.time()) or 0,
                timerText = uiTimerText,
                gingerbread = baseG,
                gingerbreadEffective = effG,
                rewardText = uiRewardText or commaNum(effG),
                points = math.round(baseG / 20 / 5) * 5,
                rawLabel = labelRaw,
                label = labelPlain or string.format("%s (%s/%s)", title or ("Quest " .. slot), progText, reqText),
                collectVisible = uiCollectVisible == true,
            }
        elseif labelPlain then
            -- фолбэк: только то, что видно в меню
            local title, cur, max = labelPlain:match("^(.-)%s*%((.-)/(.-)%)%s*$")
            local frameCompleted = frame and frame:GetAttribute("isCompleted")
            q = {
                slot = slot,
                attribute = nil,
                category = "?",
                tier = 0,
                title = title or labelPlain,
                requirement = tonumber(max) or 0,
                requirementText = tostring(max or "?"),
                progress = tonumber(cur) or 0,
                progressText = tostring(cur or "?"),
                percent = 0,
                reached = frameCompleted == true,
                claimable = frameCompleted == true or uiCollectVisible == true,
                timerAt = 0,
                timerRemaining = 0,
                timerText = uiTimerText,
                gingerbread = 0,
                gingerbreadEffective = 0,
                rewardText = uiRewardText or "?",
                rawLabel = labelRaw,
                label = labelPlain,
                collectVisible = uiCollectVisible == true,
            }
        end

        if q then
            bySlot[slot] = q
            table.insert(active, q)
        end
    end

    return {
        active = active,
        bySlot = bySlot,
        pool = pool,
        friendsPlaying = friends,
        boostPercent = math.round(boost * 100),
        updatedAt = os.time(),
        menuFound = holder ~= nil,
        definitionsFound = defs ~= nil,
    }
end

---------------------------------------------------------------------------
-- Christmas Event: автоматизация квестов (рождественский режим)
---------------------------------------------------------------------------

local XMAS_AUTO = {
    parsedAt = 0,
    quests = nil,
    collectNext = {},     -- [slot] = os.clock(), антиспам Collect
    caseNext = 0,
    caseBuyNext = 0,
    furnNext = 0,
    furnSig = nil,
    furnStall = 0,
    raygunBuyNext = 0,
    raygunReloadUntil = 0,
    raygunEquippedGuid = nil,
    raygunReadyAt = 0,
    idleActive = false, -- выполнение квестов начато из сейфзоны (бездействие)
    aimPart = nil,       -- деталь цели, на которую сейчас наводимся
    aimDir = nil,        -- направление взгляда, когда персонаж внутри цели
    aimBound = false,
    aimBindName = nil,
    frozenHrp = nil,     -- замороженный HumanoidRootPart (внутри цели)
    v3itemApi = nil,
    idle = {
        slot = nil,
        kind = nil,
        target = nil,
        started = 0,
        baseProgress = 0,
        next = {},
        ban = {},
    },
}

-- постоянное наведение камеры и персонажа на цель (кулаки бьют по LookVector персонажа;
-- при кулаках включается что-то вроде шифтлока, поэтому камеру надо вести каждый кадр)
pcall(function()
    XMAS_AUTO.v3itemApi = require(rs.devv).load("v3item")
end)

local function christmasAimStep()
    local part = XMAS_AUTO.aimPart
    if not part or not part.Parent then return end
    local cam = workspace.CurrentCamera
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not (cam and hrp) then return end
    local targetPos = part.Position
    local dir = XMAS_AUTO.aimDir or Vector3.new(0, 0, 1)
    -- жёстко держим персонажа ровно в центре цели каждый кадр:
    -- игра сбрасывает Anchored у HumanoidRootPart, и без этого персонаж выпадает из ATM
    pcall(function()
        hrp.CFrame = CFrame.lookAt(targetPos, targetPos + dir)
    end)
    -- камера за спиной игрока смотрит точно в центр цели
    local camPos = targetPos - dir * 6 + Vector3.new(0, 3.2, 0)
    pcall(function()
        cam.CFrame = CFrame.lookAt(camPos, targetPos)
    end)
end

local function christmasUnfreeze()
    local hrp = XMAS_AUTO.frozenHrp
    XMAS_AUTO.frozenHrp = nil
    if hrp and hrp.Parent then
        pcall(function()
            hrp.Anchored = false
            hrp.AssemblyLinearVelocity = Vector3.zero
        end)
    end
end

local function christmasStopAim()
    christmasUnfreeze()
    XMAS_AUTO.aimPart = nil
    XMAS_AUTO.aimDir = nil
    if XMAS_AUTO.aimBound then
        XMAS_AUTO.aimBound = false
        local name = XMAS_AUTO.aimBindName
        if name then
            pcall(function() RunService:UnbindFromRenderStep(name) end)
        end
        XMAS_AUTO.aimBindName = nil
    end
end

local function christmasSetAim(part, dir)
    XMAS_AUTO.aimPart = part
    if dir then XMAS_AUTO.aimDir = dir end
    if part and not XMAS_AUTO.aimBound then
        XMAS_AUTO.aimBound = true
        local name = "OhioChristmasAim_" .. tostring(MY_EPOCH)
        XMAS_AUTO.aimBindName = name
        pcall(function()
            RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
                if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH or not cfg.farm or not cfg.christmasMode then
                    christmasStopAim()
                    return
                end
                if not XMAS_AUTO.idleActive then
                    christmasStopAim()
                    return
                end
                christmasAimStep()
            end)
        end)
    end
end

onCleanup(function()
    christmasStopAim()
end)

local function christmasClearTempFav()
    XMAS_AUTO.idleActive = false
    XMAS_AUTO.raygunEquippedGuid = nil
    christmasStopAim()
    if XMAS_TEMP_FAV.gems or XMAS_TEMP_FAV.rings then
        XMAS_TEMP_FAV.gems = false
        XMAS_TEMP_FAV.rings = false
        print("[LeanHub] Christmas temp favorites: off")
    end
end

-- обновляет кэш квестов и временные галочки «гемы»/«кольца»
local function christmasGetQuests(force)
    local now = os.clock()
    if force or not XMAS_AUTO.quests or (now - XMAS_AUTO.parsedAt) >= 0.3 then
        XMAS_AUTO.quests = parseChristmasQuests()
        XMAS_AUTO.parsedAt = now
        local gems, rings = false, false
        if cfg.christmasMode then
            for _, q in ipairs(XMAS_AUTO.quests.active or {}) do
                if not (q.timerRemaining and q.timerRemaining > 0) then
                    if q.category == "gems" then gems = true end
                    if q.category == "rings" then rings = true end
                end
            end
        end
        if XMAS_TEMP_FAV.gems ~= gems or XMAS_TEMP_FAV.rings ~= rings then
            XMAS_TEMP_FAV.gems = gems
            XMAS_TEMP_FAV.rings = rings
            print("[LeanHub] Christmas temp favorites: gems=" .. tostring(gems) .. " rings=" .. tostring(rings))
        end
    end
    return XMAS_AUTO.quests
end

local function christmasFindActionable(categories)
    local data = christmasGetQuests()
    for _, q in ipairs(data.active or {}) do
        if categories[q.category]
            and not q.claimable
            and not q.reached
            and not (q.timerRemaining and q.timerRemaining > 0) then
            return q
        end
    end
    return nil
end

-- ручной/автоматический сбор наград (Collect)
local function christmasCollectClaimable(force)
    if not force and not cfg.christmasMode then return 0 end
    local data = christmasGetQuests(force == true)
    local now = os.clock()
    local count = 0
    for _, q in ipairs(data.active or {}) do
        if q.claimable
            and not (q.timerRemaining and q.timerRemaining > 0)
            and now >= (XMAS_AUTO.collectNext[q.slot] or 0) then
            XMAS_AUTO.collectNext[q.slot] = now + 1.1
            local ok, res = pcall(function()
                return Signal.InvokeServer("attemptCollectQuest", q.slot)
            end)
            if ok and res then
                count += 1
                print("[LeanHub] Christmas quest собран: " .. tostring(q.title)
                    .. " (+" .. tostring(q.rewardText or q.gingerbreadEffective) .. " 🍪)")
                FS.dbg("QUEST_CLAIM", "slot=", q.slot, "title=", tostring(q.title),
                    "reward=", tostring(q.rewardText or q.gingerbreadEffective),
                    "ctx=", FS.dbgContext())
            elseif not ok then
                warn("[LeanHub] Christmas collect err: " .. tostring(res))
                FS.dbg("QUEST_CLAIM", "ERROR", "slot=", q.slot, "title=", tostring(q.title),
                    "err=", tostring(res), "ctx=", FS.dbgContext())
            end
        end
    end
    if count > 0 then
        task.wait(0.25)
        christmasGetQuests(true)
    end
    return count
end

-- кейсы: Series 4 Light (10k), покупаем remaining и открываем
local function christmasCasesStep(q)
    if os.clock() < XMAS_AUTO.caseNext then return false end
    local requirement = tonumber(q.requirement) or 0
    local progress = tonumber(q.progress) or 0
    if requirement <= 0 then return false end
    local threshold = requirement * 10000
    if money() < threshold then
        return false -- ждём, пока сумма накопится
    end
    local qty = math.max(1, requirement - progress)
    XMAS_AUTO.caseNext = os.clock() + 1.6
    local ok, res, extra = pcall(function()
        return Signal.InvokeServer("buyCases", "Series4Light", qty)
    end)
    if not (ok and res) then
        warn("[LeanHub] Christmas cases: покупка не удалась "
            .. tostring(ok and ("res=" .. tostring(res) .. " extra=" .. tostring(extra)) or res))
        FS.dbg("CASE_BUY", "Series4Light FAILED", "ok=", tostring(ok), "res=", tostring(res),
            "extra=", tostring(extra), "ctx=", FS.dbgContext())
        XMAS_AUTO.caseNext = os.clock() + 3
        return true
    end
    if ok then
        FS.dbg("CASE_BUY", "Series4Light bought", "qty=", qty, "threshold=", threshold,
            "money=", FS.dbgMoney(), "ctx=", FS.dbgContext())
    end
    print("[LeanHub] Christmas cases: куплено " .. tostring(qty) .. " x Series 4 Light (порог $" .. tostring(threshold) .. ")")
    task.wait(FS.jitter(0.4, 0.25))
    for _ = 1, qty do
        local ok2, opened = pcall(function()
            return Signal.InvokeServer("openCase", "Series4Light")
        end)
        if not (ok2 and opened) then
            warn("[LeanHub] Christmas cases: openCase fail: " .. tostring(ok2 and tostring(opened) or opened))
            break
        end
        task.wait(FS.jitter(0.45, 0.35))
    end
    christmasGetQuests(true)
    return true
end

-- Авто-покупка и открытие Christmas Case за 10 000 пряников (🍪):
-- проверяет текущий баланс gingerbread; если >= 10000 — покупает 1 кейс
-- (buyCases "Christmas") и сразу открывает (openCase "Christmas").
XMAS_AUTO.buyChristmasCaseStep = function()
    if not cfg.christmasMode then return false end
    if stopped or dead() then return false end
    local now = os.clock()
    if now < (XMAS_AUTO.caseBuyNext or 0) then return false end

    local function openChristmasCase()
        local lastErr
        for attempt = 1, 5 do
            task.wait(attempt == 1 and 0.35 or 0.2)
            local o, opened, info = pcall(function()
                return Signal.InvokeServer("openCase", "Christmas")
            end)
            if o and opened then
                local skin = type(info) == "table" and info.skinName or nil
                print("[LeanHub] Christmas case: открыт" .. (skin and (" — " .. tostring(skin)) or ""))
                return true
            end
            lastErr = o and tostring(opened) or tostring(opened)
            FS.dbg("CASE_OPEN", "Christmas attempt failed", "attempt=", attempt,
                "ok=", tostring(o), "opened=", tostring(opened), "ctx=", FS.dbgContext())
        end
        warn("[LeanHub] Christmas case: openCase fail: " .. tostring(lastErr))
        FS.dbg("CASE_OPEN", "Christmas FAILED all attempts", "err=", tostring(lastErr), "ctx=", FS.dbgContext())
        return false
    end

    -- купленный, но ещё не открытый кейс (если openCase не прошёл сразу)
    if XMAS_AUTO.pendingChristmasCase then
        if openChristmasCase() then
            XMAS_AUTO.pendingChristmasCase = false
        end
        XMAS_AUTO.caseBuyNext = os.clock() + 0.7
        return true
    end

    local gingerbread = tonumber(LP:GetAttribute("gingerbread")) or 0
    if gingerbread < 10000 then return false end

    local ok, bought, extra = pcall(function()
        return Signal.InvokeServer("buyCases", "Christmas", 1)
    end)
    if not (ok and bought) then
        if ok and extra == 0 then
            warn("[LeanHub] Christmas case: лимит покупок исчерпан")
            FS.dbg("CASE_BUY", "Christmas limit reached", "ctx=", FS.dbgContext())
            XMAS_AUTO.caseBuyNext = now + 300
        else
            warn("[LeanHub] Christmas case: покупка не удалась "
                .. tostring(ok and ("res=" .. tostring(bought) .. " extra=" .. tostring(extra)) or bought))
            FS.dbg("CASE_BUY", "Christmas FAILED", "ok=", tostring(ok), "bought=", tostring(bought),
                "extra=", tostring(extra), "ctx=", FS.dbgContext())
            XMAS_AUTO.caseBuyNext = now + 5
        end
        return false
    end
    XMAS_AUTO.caseBuyNext = os.clock() + 0.7
    print(string.format("[LeanHub] Christmas case: куплен за 10000 🍪 (осталось %s)",
        tostring(tonumber(LP:GetAttribute("gingerbread")) or "?")))
    FS.dbg("CASE_BUY", "Christmas bought", "gingerbread=", tostring(LP:GetAttribute("gingerbread")),
        "ctx=", FS.dbgContext())

    XMAS_AUTO.pendingChristmasCase = not openChristmasCase()
    return true
end

local christmasAimCamera -- форвард: определяется ниже

local function findSantaHatDisplay()
    local fos = workspace:FindFirstChild("FurnitureOnSale")
    local model = fos and fos:FindFirstChild("SantaHat")
    if not model then return nil, nil end
    local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
    return model, part
end

-- мебель / новогодняя мебель: для christmasFurniture — ставим 10 новогодних
-- предметов в доме; если своих нет — покупаем Santa Hat (для обычного furniture)
local function christmasFurnitureStep(q)
    -- 1) Квест «Place 10 Christmas Furniture»: ставим имеющуюся Christmas-мебель
    if q and q.category == "christmasFurniture" then
        local plots = workspace:FindFirstChild("HousingPlots")
        local zone
        if plots then
            for _, zz in ipairs(plots:GetChildren()) do
                if zz:GetAttribute("owner") == LP.UserId then
                    zone = zz
                    break
                end
            end
        end
        if not zone then return false end
        local houseModel = zone:FindFirstChild("Building") and zone.Building:FindFirstChildOfClass("Model")
        local inner = houseModel and houseModel:FindFirstChild("Model")
        local floorFolder = inner and inner:FindFirstChild("Floor")
        if not (houseModel and inner and floorFolder) then return false end

        local okH, hd = pcall(function()
            return Signal.InvokeServer("getHouseData")
        end)
        if not (okH and type(hd) == "table") then return false end
        local okF, defs = pcall(function()
            return require(rs.devv).load("furniture")
        end)
        local candidates = {}
        for name, count in pairs(hd.furniture or {}) do
            if type(name) == "string" and (tonumber(count) or 0) > 0 then
                local def = okF and type(defs) == "table" and defs[name] or nil
                if type(def) == "table" and def.eventName == "Christmas" then
                    local limit = tonumber(def.limit)
                    local blocked = false
                    if limit then
                        local placedCount = 0
                        for _, c in ipairs(houseModel.Furniture:GetChildren()) do
                            if c:GetAttribute("furnitureName") == name then placedCount += 1 end
                        end
                        if placedCount >= limit then blocked = true end
                    end
                    if not blocked then table.insert(candidates, name) end
                end
            end
        end
        if #candidates > 0 then
            table.sort(candidates, function(a, b)
                if a == "SantaHat" and b ~= "SantaHat" then return true end
                if b == "SantaHat" and a ~= "SantaHat" then return false end
                return a < b
            end)
            local floor
            for _, p in ipairs(floorFolder:GetChildren()) do
                if p:IsA("BasePart") then
                    if not floor or p.Size.X * p.Size.Z > floor.Size.X * floor.Size.Z then
                        floor = p
                    end
                end
            end
            if not floor then return false end

            local furnName = candidates[1]
            local extY = 1.5
            local okRM, rm = pcall(function() return require(rs.devv).load("RetrieveModel") end)
            if okRM and type(rm) == "function" then
                local okM, model = pcall(rm, furnName, "Furniture")
                if okM and model and model.GetExtentsSize then
                    local okE, ext = pcall(function() return model:GetExtentsSize() end)
                    if okE and type(ext) == "Vector3" then extY = ext.Y end
                end
            end

            local existing = {}
            for _, c in ipairs(houseModel.Furniture:GetChildren()) do
                local pp = pivotPos(c)
                if pp then table.insert(existing, pp) end
            end
            local topY = floor.Position.Y + floor.Size.Y / 2
            local spot
            local halfX = math.max(0, floor.Size.X / 2 - 2)
            local halfZ = math.max(0, floor.Size.Z / 2 - 2)
            local step = 3
            for lx = -halfX, halfX, step do
                for lz = -halfZ, halfZ, step do
                    local p = floor.CFrame:PointToWorldSpace(Vector3.new(lx, floor.Size.Y / 2, lz))
                    local pos = Vector3.new(p.X, topY + extY / 2, p.Z)
                    local clear = true
                    for _, ep in ipairs(existing) do
                        local dx, dz = pos.X - ep.X, pos.Z - ep.Z
                        if dx * dx + dz * dz < 9 then
                            clear = false
                            break
                        end
                    end
                    if clear then
                        local hits = workspace:GetPartBoundsInBox(CFrame.new(pos), Vector3.new(2.4, extY, 2.4))
                        for _, part in ipairs(hits) do
                            if part:IsA("BasePart") then
                                local par = part.Parent
                                if part:IsDescendantOf(houseModel.Furniture)
                                    or (par and (par.Name == "InteriorWalls" or par.Name == "ExteriorWalls"
                                        or par.Name == "DoorFrame" or par.Name == "WindowFrame")) then
                                    clear = false
                                    break
                                end
                            end
                        end
                    end
                    if clear then
                        spot = pos
                        break
                    end
                end
                if spot then break end
            end
            if not spot then return false end

            if FS.stealth and FS.stealth.isEnabled() then
                -- скрытно: под картой под точкой установки мебели в доме
                FS.stealth.hideAt(Vector3.new(spot.X, topY, spot.Z), 5)
                task.wait(0.55)
            else
                TP.go(Vector3.new(spot.X, topY, spot.Z), { up = 2.5 })
                task.wait(FS.jitter(0.3, 0.18))
            end
            local cf = CFrame.new(spot.X, spot.Y, spot.Z)
            local okP, placed = pcall(function()
                return Signal.InvokeServer("placeFurniture", furnName, cf, 0, 0, 0)
            end)
            if okP and placed then
                print(string.format("[LeanHub] Christmas furniture: поставлен %s (прогресс %s/%s)",
                    furnName, tostring(q.progress or 0), tostring(q.requirement or 10)))
                FS.dbg("FURNITURE", "placed", "furn=", tostring(furnName),
                    "spot=", string.format("%.1f,%.1f,%.1f", spot.X, spot.Y, spot.Z),
                    "progress=", tostring(q.progress), "/", tostring(q.requirement),
                    "ctx=", FS.dbgContext())
                task.wait(FS.jitter(0.18, 0.12))
                christmasGetQuests(true)
                return true
            end
            print("[LeanHub] Christmas furniture: не удалось поставить " .. furnName
                .. " (" .. tostring(okP and placed or placed) .. ")")
            FS.dbg("FURNITURE", "place FAILED", "furn=", tostring(furnName),
                "okP=", tostring(okP), "placed=", tostring(placed),
                "spot=", string.format("%.1f,%.1f,%.1f", spot.X, spot.Y, spot.Z),
                "ctx=", FS.dbgContext())
            return true -- не покупаем лишнего, попробуем позже
        end
        -- нет Christmas-мебели в инвентаре — ниже докупаем Santa Hat
    end

    if os.clock() < XMAS_AUTO.furnNext then return false end
    if money() < 128 then return false end
    local model, part = findSantaHatDisplay()
    if not part then return false end

    local sig = tostring(q.slot) .. ":" .. tostring(q.attribute)
    if XMAS_AUTO.furnSig ~= sig then
        XMAS_AUTO.furnSig = sig
        XMAS_AUTO.furnStall = 0
    end
    if XMAS_AUTO.furnStall >= 2 then return false end

    local pos = part.Position
    if not (FS.stealth and FS.stealth.isEnabled()) then
        TP.go(pos, { offset = 4, face = pos, up = 1.5 })
        task.wait(0.15)
        christmasAimCamera(pos)
    end
    XMAS_AUTO.furnNext = os.clock() + 0.75

    local baseProg = tonumber(q.progress) or 0
    local ok, bought, owned, limitErr = pcall(function()
        return Signal.InvokeServer("attemptPurchaseFurniture", "SantaHat")
    end)
    FS.dbg("FURNITURE", "buy attempt", "ok=", tostring(ok), "bought=", tostring(bought),
        "owned=", tostring(owned), "limitErr=", tostring(limitErr),
        "progressBefore=", tostring(baseProg), "money=", FS.dbgMoney(), "ctx=", FS.dbgContext())
    if not ok then
        warn("[LeanHub] Christmas furniture buy err: " .. tostring(bought))
        FS.dbg("FURNITURE", "buy ERROR", "err=", tostring(bought), "ctx=", FS.dbgContext())
        XMAS_AUTO.furnStall += 1
        return true
    end
    if limitErr ~= nil then
        print("[LeanHub] Christmas furniture: лимит Santa Hat (" .. tostring(limitErr) .. ")")
        XMAS_AUTO.furnNext = os.clock() + 30
        return true
    end
    if bought then
        task.wait(0.25)
        if q.category == "christmasFurniture" then
            -- покупка не двигает квест «Place ...», прогресс даст установка
            XMAS_AUTO.furnStall = 0
            XMAS_AUTO.furnNext = os.clock() + 0.5
            print("[LeanHub] Christmas furniture: куплен Santa Hat (для установки)")
            return true
        end
        local newData = christmasGetQuests(true)
        local newProg = baseProg
        for _, nq in ipairs(newData.active or {}) do
            if nq.slot == q.slot then
                newProg = tonumber(nq.progress) or baseProg
                break
            end
        end
        if newProg > baseProg then
            XMAS_AUTO.furnStall = 0
            print("[LeanHub] Christmas furniture: куплен Santa Hat (прогресс "
                .. tostring(baseProg) .. " -> " .. tostring(newProg) .. ")")
        else
            XMAS_AUTO.furnStall += 1
            if XMAS_AUTO.furnStall >= 2 then
                warn("[LeanHub] Christmas furniture: покупка не увеличивает прогресс квеста — пауза до смены квеста")
            end
        end
    else
        XMAS_AUTO.furnStall += 1
    end
    return true
end

-- ---------------------------------------------------------------------------
-- Gem Cabinet: авто-покупка при накоплении денег и установка дома
-- (тем же способом, что и Santa Hat: сетка свободных мест на полу).
-- ---------------------------------------------------------------------------

FS.getMyHousePartsForFurniture = function()
    local plots = workspace:FindFirstChild("HousingPlots")
    if not plots then return nil end
    for _, zz in ipairs(plots:GetChildren()) do
        if zz:GetAttribute("owner") == LP.UserId then
            local houseModel = zz:FindFirstChild("Building") and zz.Building:FindFirstChildOfClass("Model")
            local inner = houseModel and houseModel:FindFirstChild("Model")
            local floorFolder = inner and inner:FindFirstChild("Floor")
            if not (houseModel and inner and floorFolder) then return nil end
            local floor
            for _, p in ipairs(floorFolder:GetChildren()) do
                if p:IsA("BasePart") then
                    if not floor or p.Size.X * p.Size.Z > floor.Size.X * floor.Size.Z then
                        floor = p
                    end
                end
            end
            if not floor then return nil end
            return {
                zone = zz,
                houseModel = houseModel,
                inner = inner,
                floorFolder = floorFolder,
                floor = floor,
            }
        end
    end
    return nil
end

FS.placeOwnedFurnitureAtHome = function(furnName)
    local hp = FS.getMyHousePartsForFurniture()
    if not hp then return false, "no_house" end
    local houseModel, floor = hp.houseModel, hp.floor
    local extX, extY, extZ = 2.4, 1.5, 2.4
    local okRM, rm = pcall(function()
        return require(rs.devv).load("RetrieveModel")
    end)
    if okRM and type(rm) == "function" then
        local okM, model = pcall(rm, furnName, "Furniture")
        if okM and model and model.GetExtentsSize then
            local okE, ext = pcall(function()
                return model:GetExtentsSize()
            end)
            if okE and type(ext) == "Vector3" then
                extX = math.max(2.4, ext.X + 0.4)
                extY = math.max(0.5, ext.Y)
                extZ = math.max(2.4, ext.Z + 0.4)
            end
        end
    end
    local furnFolder = houseModel:FindFirstChild("Furniture")
    local existing = {}
    if furnFolder then
        for _, c in ipairs(furnFolder:GetChildren()) do
            local pp = pivotPos(c)
            if pp then table.insert(existing, pp) end
        end
    end
    local topY = floor.Position.Y + floor.Size.Y / 2
    local spot
    local halfX = math.max(0, floor.Size.X / 2 - 2)
    local halfZ = math.max(0, floor.Size.Z / 2 - 2)
    local step = 3
    local clearRadius = math.max(3, math.max(extX, extZ) / 2 + 1.0)
    for lx = -halfX, halfX, step do
        for lz = -halfZ, halfZ, step do
            local p = floor.CFrame:PointToWorldSpace(Vector3.new(lx, floor.Size.Y / 2, lz))
            local pos = Vector3.new(p.X, topY + extY / 2, p.Z)
            local clear = true
            for _, ep in ipairs(existing) do
                local dx, dz = pos.X - ep.X, pos.Z - ep.Z
                if dx * dx + dz * dz < clearRadius * clearRadius then
                    clear = false
                    break
                end
            end
            if clear then
                local hits = workspace:GetPartBoundsInBox(CFrame.new(pos), Vector3.new(extX, extY, extZ))
                for _, part in ipairs(hits) do
                    if part:IsA("BasePart") then
                        local par = part.Parent
                        if (furnFolder and part:IsDescendantOf(furnFolder))
                            or (par and (par.Name == "InteriorWalls" or par.Name == "ExteriorWalls"
                                or par.Name == "DoorFrame" or par.Name == "WindowFrame")) then
                            clear = false
                            break
                        end
                    end
                end
            end
            if clear then
                spot = pos
                break
            end
        end
        if spot then break end
    end
    if not spot then return false, "no_spot" end
    if FS.stealth and FS.stealth.isEnabled() then
        FS.stealth.hideAt(Vector3.new(spot.X, topY, spot.Z), 5)
        task.wait(0.55)
    else
        TP.go(Vector3.new(spot.X, topY, spot.Z), { up = 2.5 })
        task.wait(FS.jitter and FS.jitter(0.3, 0.18) or 0.3)
    end
    if stopped or dead() or healthLow() then return false, "abort" end
    local cf = CFrame.new(spot.X, spot.Y, spot.Z)
    local okP, placed = pcall(function()
        return Signal.InvokeServer("placeFurniture", furnName, cf, 0, 0, 0)
    end)
    if okP and placed then
        return true, spot
    end
    return false, tostring(placed)
end

FS.countPlacedFurniture = function(houseModel, furnName)
    local n = 0
    local folder = houseModel and houseModel:FindFirstChild("Furniture")
    if not folder then return 0 end
    for _, c in ipairs(folder:GetChildren()) do
        if c:IsA("Model") and tostring(c:GetAttribute("furnitureName") or "") == furnName then
            n += 1
        end
    end
    return n
end

FS.gemCabinetCostAndLimit = function()
    local ok, defs = pcall(function()
        return require(rs.devv).load("furniture")
    end)
    local def = ok and type(defs) == "table" and defs.GemCabinet or nil
    return tonumber(def and def.cost) or 6233, tonumber(def and def.limit) or 3
end

FS.gemCabinetState = FS.gemCabinetState or { nextAt = 0 }

FS.gemCabinetPending = function()
    if not cfg.autoGemCabinet then return false end
    local st = FS.gemCabinetState
    if type(st) ~= "table" then return false end
    if os.clock() < (st.nextAt or 0) then return false end
    if st.pendingPlace then return true end
    if st.canBuyIfMoney then
        local cost = FS.gemCabinetCostAndLimit()
        if money() >= cost then return true end
    end
    return false
end

FS.gemCabinetStep = function()
    if not cfg.autoGemCabinet then return false end
    if stopped or dead() or not alive() then return false end
    local st = FS.gemCabinetState
    if type(st) ~= "table" then
        st = { nextAt = 0 }
        FS.gemCabinetState = st
    end
    local now = os.clock()
    if now < (st.nextAt or 0) then return false end

    local cost, limit = FS.gemCabinetCostAndLimit()
    local hp = FS.getMyHousePartsForFurniture()
    if not hp then
        st.canBuyIfMoney = false
        st.pendingPlace = false
        st.nextAt = now + 3
        return false
    end
    local okH, hd = pcall(function()
        return Signal.InvokeServer("getHouseData")
    end)
    if not (okH and type(hd) == "table") then
        st.nextAt = now + 2
        return false
    end
    -- getHouseData().furniture — это НЕразмещённая мебель в запасе (как в
    -- BuildWindow), а не общее количество. Всего во владении = на участке + запас.
    local stored = tonumber(hd.furniture and hd.furniture.GemCabinet or 0) or 0
    local placed = FS.countPlacedFurniture(hp.houseModel, "GemCabinet")
    local totalOwned = placed + stored
    st.stored = stored
    st.placed = placed
    st.total = totalOwned

    -- 1) сначала ставим уже купленные кабинеты из запаса
    if stored > 0 then
        st.pendingPlace = true
        st.canBuyIfMoney = false
        local okPlace, res = FS.placeOwnedFurnitureAtHome("GemCabinet")
        if okPlace then
            st.pendingPlace = false
            st.nextAt = os.clock() + 0.8
            local spotStr = type(res) == "Vector3"
                and string.format("%.1f,%.1f,%.1f", res.X, res.Y, res.Z) or tostring(res)
            print(string.format("[LeanHub] Gem Cabinet: поставлен дома (%d/%d, в запасе %d)",
                placed + 1, totalOwned, math.max(0, stored - 1)))
            FS.dbg("FURNITURE", "GemCabinet placed", "placed=", placed + 1,
                "stored=", stored, "total=", totalOwned,
                "spot=", spotStr, "ctx=", FS.dbgContext())
            return true
        end
        st.nextAt = os.clock() + 2
        local reasonStr = tostring(res)
        if not st.placeWarned or st.placeWarnedReason ~= reasonStr then
            st.placeWarned = true
            st.placeWarnedReason = reasonStr
            print("[LeanHub] Gem Cabinet: не удалось поставить дома (" .. reasonStr .. ")")
            FS.dbg("FURNITURE", "GemCabinet place FAILED", "err=", reasonStr,
                "placed=", placed, "stored=", stored, "total=", totalOwned,
                "ctx=", FS.dbgContext())
        end
        return false
    end
    st.pendingPlace = false

    -- 2) покупаем, если есть деньги и общее количество (дом + запас) < лимита
    if totalOwned < limit then
        st.canBuyIfMoney = true
        if money() >= cost then
            local fos = workspace:FindFirstChild("FurnitureOnSale")
            local model = fos and fos:FindFirstChild("GemCabinet")
            local part = model and (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true))
            if part then
                local pos = part.Position
                if FS.stealth and FS.stealth.isEnabled() then
                    FS.stealth.hideAt(pos, 5)
                    task.wait(0.55)
                else
                    TP.go(pos, { offset = 4, face = pos, up = 1.5 })
                    task.wait(0.15)
                    if christmasAimCamera then christmasAimCamera(pos) end
                end
                st.nextAt = os.clock() + 0.9
                if stopped or dead() or healthLow() then return true end
                local okB, bought, ownedNow, limitErr = pcall(function()
                    return Signal.InvokeServer("attemptPurchaseFurniture", "GemCabinet")
                end)
                if not okB then
                    warn("[LeanHub] Gem Cabinet buy err: " .. tostring(bought))
                    st.nextAt = os.clock() + 3
                    return true
                end
                if limitErr ~= nil then
                    print(string.format("[LeanHub] Gem Cabinet: лимит (%s, всего %d/%d)",
                        tostring(limitErr), totalOwned, limit))
                    st.canBuyIfMoney = false
                    st.nextAt = os.clock() + 60
                    return true
                end
                if bought then
                    print(string.format("[LeanHub] Gem Cabinet: куплен за $%d (в запасе %s, лимит %d)",
                        math.floor(cost), tostring(ownedNow), limit))
                    FS.dbg("FURNITURE", "GemCabinet bought", "cost=", cost,
                        "storedNow=", tostring(ownedNow), "placed=", placed,
                        "totalBefore=", totalOwned,
                        "money=", FS.dbgMoney(), "ctx=", FS.dbgContext())
                    st.nextAt = os.clock() + 0.7
                    return true
                end
                if type(ownedNow) == "number" and ownedNow > stored then
                    st.nextAt = os.clock() + 0.5
                    return false
                end
                st.nextAt = os.clock() + 2
                return false
            end
            st.nextAt = now + 3
            if not st.dispWarned then
                st.dispWarned = true
                print("[LeanHub] Gem Cabinet: витрина FurnitureOnSale.GemCabinet не найдена")
            end
            return false
        end
        st.nextAt = now + 1
        return false
    end
    st.canBuyIfMoney = false
    st.nextAt = now + 5
    return false
end

-- актуальные цели для банкоматов/подарков
local function getChristmasAttackTargets(kind)
    local list = {}
    if kind == "atms" then
        local folder = workspace:FindFirstChild("ATMs")
        if not folder then return list end
        for _, m in ipairs(folder:GetChildren()) do
            if m:IsA("Model") and m:GetAttribute("isDestroyed") ~= true then
                local hp = tonumber(m:GetAttribute("health"))
                if hp == nil or hp > 0 then
                    local part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
                    if part then
                        table.insert(list, { model = m, part = part })
                    end
                end
            end
        end
    elseif kind == "presents" then
        local xmas = workspace:FindFirstChild("Christmas")
        local folder = xmas and xmas:FindFirstChild("Mobs")
        if not folder then return list end
        for _, m in ipairs(folder:GetChildren()) do
            if m:IsA("Model") then
                local hp = tonumber(m:GetAttribute("health"))
                if hp == nil or hp > 0 then
                    local part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
                    if part then
                        table.insert(list, { model = m, part = part })
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.model.Name < b.model.Name end)
    return list
end

-- Чистая проверка (без действий): есть ли сейчас рождественское действие,
-- которое должен выполнить christmasIdleStep. Используется для прерывания
-- низкоприоритетного удержания Collect Airdrop.
FS.christmasIdleActionable = function()
    if not cfg.christmasMode then return false end
    local qCases = christmasFindActionable({ cases = true })
    if qCases and money() >= (tonumber(qCases.requirement) or 0) * 10000 then
        return true
    end
    local qFurn = christmasFindActionable({ furniture = true, christmasFurniture = true })
    if qFurn and (qFurn.category == "christmasFurniture" or money() >= 128) then
        local sig = tostring(qFurn.slot) .. ":" .. tostring(qFurn.attribute)
        if XMAS_AUTO.furnSig ~= sig or XMAS_AUTO.furnStall < 2 then
            return true
        end
    end
    if christmasFindActionable({ atms = true, presents = true }) then
        if #getChristmasAttackTargets("atms") > 0 or #getChristmasAttackTargets("presents") > 0 then
            return true
        end
    end
    return false
end

FS.findFistsItem = function()
    if not inv or not inv.items then return nil, nil end
    local guid = XMAS_AUTO.fistsGuid
    local it = guid and inv.items[guid]
    if it and (it.type == "Fists" or it.name == "Fists") then
        return guid, it
    end
    for g, candidate in pairs(inv.items) do
        if candidate and (candidate.type == "Fists" or candidate.name == "Fists") then
            XMAS_AUTO.fistsGuid = g
            return g, candidate
        end
    end
    XMAS_AUTO.fistsGuid = nil
    return nil, nil
end

-- force = true: снять кулаки и надеть заново, чтобы игра повторно отправила equip на сервер
local function ensureFistsEquipped(force)
    local guid, item = FS.findFistsItem()
    if not item then return nil end
    if item.equipped and not force then
        return item
    end
    if item.equipped and force then
        pcall(function()
            item:SetEquipped(false, false, true)
        end)
        task.wait(FS.jitter(0.1, 0.08))
    end
    pcall(function()
        inv.setEquipped(guid)
    end)
    local deadline = os.clock() + 0.5
    while os.clock() < deadline and not stopped do
        local cur = inv.items[guid]
        if cur and cur.equipped then
            return cur
        end
        task.wait(0.03)
    end
    if FS.equipItemDirect then
        local direct = FS.equipItemDirect(guid)
        if direct and direct.equipped then return direct end
    end
    return inv.items[guid] or item
end

local function findRaygun()
    if not inv or not inv.items then return nil, nil end
    for guid, it in pairs(inv.items) do
        if it.name == "Raygun" and it.guid then
            return guid, it
        end
    end
    return nil, nil
end

-- купить Raygun (1551$) через обычный Buyer.ensure, если его ещё нет
local function christmasEnsureRaygun()
    local guid, item = findRaygun()
    if guid then return guid, item end
    if money() < 1551 then return nil, nil end
    local now = os.clock()
    if now < (XMAS_AUTO.raygunBuyNext or 0) then return nil, nil end
    XMAS_AUTO.raygunBuyNext = now + 3
    local ok, res = Buyer.ensure("Raygun", 1)
    guid, item = findRaygun()
    if guid then
        print("[LeanHub] Christmas: куплен Raygun")
        XMAS_AUTO.raygunReloadUntil = 0
        return guid, item
    end
    if ok == false or res ~= "buy busy" then
        warn("[LeanHub] Christmas: не удалось купить Raygun: " .. tostring(res))
    end
    return nil, nil
end

local function christmasEquipRaygun(guid)
    if not guid then return end
    if XMAS_AUTO.raygunEquippedGuid ~= guid then
        pcall(function()
            inv.setEquipped(guid)
        end)
        XMAS_AUTO.raygunEquippedGuid = guid
        -- после смены предмета нужно время на анимацию экипировки, иначе первые клики не стреляют
        XMAS_AUTO.raygunReadyAt = os.clock() + 0.85
    end
end

local function christmasRaygunAmmo(item)
    if not item then return 0 end
    local ok, am = pcall(function()
        return item.ammoManager and item.ammoManager.ammo
    end)
    return ok and (tonumber(am) or 0) or 0
end

local function christmasSendClick()
    pcall(function()
        local VIM = game:GetService("VirtualInputManager")
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(800, 600)
        local x, y = vp.X / 2, vp.Y / 2
        VIM:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait(0.06)
        VIM:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
end

-- наводим камеру точно на цель (банкомат/подарок/витрину)
christmasAimCamera = function(targetPos)
    local cam = workspace.CurrentCamera
    if not cam or not targetPos then return end
    local hrp = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    local camPos = cam.CFrame.Position
    if hrp then
        local dist = (camPos - targetPos).Magnitude
        if dist < 1.5 or dist > 45 then
            local dir = Vector3.new(targetPos.X - hrp.Position.X, 0, targetPos.Z - hrp.Position.Z)
            if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, 1) end
            dir = dir.Unit
            camPos = hrp.Position - dir * 7 + Vector3.new(0, 3.5, 0)
        end
    end
    pcall(function()
        cam.CFrame = CFrame.lookAt(camPos, targetPos)
    end)
end

-- телепорт ровно внутрь цели (в центр PrimaryPart) + заморозка персонажа там
local function christmasFreezeInside(t, kind)
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not (char and hrp) then return nil end
    local hitPos = t.part.Position
    local look = t.part.CFrame.LookVector
    local dir = Vector3.new(look.X, 0, look.Z)
    if dir.Magnitude < 0.05 then
        local modelLook = t.model:GetPivot().LookVector
        dir = Vector3.new(modelLook.X, 0, modelLook.Z)
    end
    if dir.Magnitude < 0.05 then dir = Vector3.new(0, 0, 1) end
    dir = dir.Unit
    christmasUnfreeze()
    local cf = CFrame.lookAt(hitPos, hitPos + dir)
    pcall(function() char:PivotTo(cf) end)
    hrp.AssemblyLinearVelocity = Vector3.zero
    hrp.Anchored = true
    pcall(function() hrp.CFrame = cf end)
    XMAS_AUTO.frozenHrp = hrp
    return dir
end

-- очень много ударов кулаками за один тик (напрямую через meleeHitreg, без ЛКМ/анимаций)
-- если кулаки не пробивают цель — переэкипируем их (до 2 раз) и бьём дальше
local function christmasSpamFists(t, kind, slot, baseProgress, maxHits)
    local v3 = XMAS_AUTO.v3itemApi
    if not v3 or not v3.melee or not v3.melee.meleeHitreg then return 0, false end

    local function targetGone()
        if not t.model or not t.model.Parent or not t.part or not t.part.Parent then return true end
        local hp = tonumber(t.model:GetAttribute("health"))
        if hp ~= nil and hp <= 0 then return true end
        if kind == "atms" and t.model:GetAttribute("isDestroyed") == true then return true end
        return false
    end

    local hits = 0
    local gained = false
    local maxReequips = 2
    local perAttempt = math.min(maxHits or 150, 10)
    local startedAt = os.clock()

    for attempt = 0, maxReequips do
        if stopped or targetGone() then break end
        if attempt > 0 then
            print(string.format("[LeanHub] Christmas %s: кулаки не пробивают %s — переэкипирую (%d/%d)",
                tostring(kind), tostring(t.model and t.model.Name), attempt, maxReequips))
            local eq = ensureFistsEquipped(true)
            if not eq then break end
            task.wait(FS.jitter(0.2, 0.15))
            christmasAimStep()
        end

        local fistsItem = ensureFistsEquipped(false)
        if not fistsItem then break end

        for _ = 1, perAttempt do
            if stopped or targetGone() then break end
            -- имитируем замах кулаками: сервер принимает урон ATM только после
            -- attackOfMeleeSwing и пошаговых обновлений setATMHealth (не весь бурст за 1 кадр)
            pcall(function()
                Signal.FireServer("attackOfMeleeSwing", "meleepunch")
            end)
            task.wait(FS.jitter(0.07, 0.06))
            if stopped or targetGone() then break end
            -- после паузы снова ставим персонажа точно в цель (Anchored игра сбрасывает)
            christmasAimStep()
            pcall(function()
                v3.melee.meleeHitreg(fistsItem, "meleepunch")
            end)
            hits += 1

            local prog = tonumber(LP:GetAttribute("Q" .. slot .. "Progress")) or 0
            if prog > (baseProgress or 0) then
                gained = true
                break
            end
            if targetGone() then break end
            task.wait(FS.jitter(0.17, 0.14))
        end

        if gained or stopped or targetGone() then break end
        if os.clock() - startedAt >= 12 then break end
    end
    return hits, gained
end

-- Скрытное уничтожение банкоматов: прячемся под картой под банкоматом и
-- обнуляем локальное здоровье (клиентский обработчик сам шлёт setATMHealth на сервер).
local function christmasStealthAtmStep(q)
    local kind = "atms"
    local st = XMAS_AUTO.idle
    if st.slot ~= q.slot or st.kind ~= kind then
        st.slot = q.slot
        st.kind = kind
        st.target = nil
        st.next[kind] = 1
        st.ban = {}
        st.started = 0
        st.baseProgress = tonumber(q.progress) or 0
    end
    local function progressNow()
        return tonumber(LP:GetAttribute("Q" .. q.slot .. "Progress")) or 0
    end
    local curProg = progressNow()
    if curProg > (st.baseProgress or 0) then
        print(string.format("[LeanHub] Christmas atms: прогресс %d -> %d", st.baseProgress or 0, curProg))
        st.target = nil
        st.next[kind] = (st.next[kind] or 1) + 1
        st.baseProgress = curProg
        christmasGetQuests(true)
        return true
    end
    local function validTarget(t)
        if not t or not t.model or not t.model.Parent or not t.part or not t.part.Parent then return false end
        if t.model:GetAttribute("isDestroyed") == true then return false end
        local hp = tonumber(t.model:GetAttribute("health"))
        if hp ~= nil and hp <= 0 then return false end
        return true
    end
    if st.target and not validTarget(st.target) then
        st.target = nil
        st.next[kind] = (st.next[kind] or 1) + 1
    end
    if st.target and (os.clock() - (st.started or 0)) >= 10 then
        print("[LeanHub] Christmas atms: цель не сломана за 10 c — пропускаю " .. tostring(st.target.model and st.target.model.Name))
        if st.target.model then st.ban[st.target.model] = os.clock() + 120 end
        st.target = nil
        st.next[kind] = (st.next[kind] or 1) + 1
    end
    if not st.target then
        local list = getChristmasAttackTargets("atms")
        if #list == 0 then return false end
        local startIdx = ((st.next[kind] or 1) - 1) % #list + 1
        local chosen
        for offset = 0, #list - 1 do
            local idx = ((startIdx - 1 + offset) % #list) + 1
            local cand = list[idx]
            if not (st.ban[cand.model] and st.ban[cand.model] > os.clock()) then
                chosen = cand
                st.next[kind] = idx + 1
                break
            end
        end
        if not chosen then
            st.ban = {}
            chosen = list[startIdx]
            st.next[kind] = startIdx % #list + 1
        end
        st.target = chosen
        st.started = os.clock()
        st.baseProgress = curProg
    end
    local t = st.target
    if not t or not t.model or not t.model.Parent then
        st.target = nil
        return true
    end

    local pos = t.part.Position
    FS.stealth.hideAt(pos, 5)
    task.wait(0.55)
    if not t.model.Parent then
        st.target = nil
        return true
    end
    local atmId = t.model:GetAttribute("atmId")
    local hpBefore = tostring(t.model:GetAttribute("health"))
    -- локальная атрибута health=0 запускает игровой обработчик setATMHealth(atmId, 0)
    pcall(function() t.model:SetAttribute("health", 0) end)
    task.wait(1.0)
    local afterProg = progressNow()
    local destroyed = t.model:GetAttribute("isDestroyed") == true
    print(string.format("[LeanHub] Christmas atms: %s (atmId=%s, HP %s->0) скрытно, destroyed=%s, прогресс %d->%d",
        tostring(t.model.Name), tostring(atmId), hpBefore, tostring(destroyed), st.baseProgress or 0, afterProg))
    FS.dbg("ATM", "stealth destroy", "atm=", tostring(t.model.Name), "atmId=", tostring(atmId),
        "hp=", hpBefore, "destroyed=", tostring(destroyed),
        "progress=", tostring(st.baseProgress or 0), "->", tostring(afterProg),
        "pos=", string.format("%.1f,%.1f,%.1f", pos.X, pos.Y, pos.Z), "ctx=", FS.dbgContext())
    if afterProg > (st.baseProgress or 0) then
        st.target = nil
        st.baseProgress = afterProg
        st.next[kind] = (st.next[kind] or 1) + 1
        christmasGetQuests(true)
        FS.dbg("ATM", "progress OK", "progress=", tostring(afterProg), "ctx=", FS.dbgContext())
        return true
    end
    if destroyed then
        -- сервер не принял урон из-под карты — на время переключаемся на обычный способ (внутри ATM)
        st.ban[t.model] = os.clock() + 120
        st.target = nil
        st.next[kind] = (st.next[kind] or 1) + 1
        FS.stealthAtmFallbackUntil = os.clock() + 120
        print("[LeanHub] Christmas atms: сервер не принял скрытый урон — временно обычный способ")
        FS.dbg("ATM", "AUTO-FIX: stealth rejected, fallback to visible for 120s",
            "atm=", tostring(t.model.Name), "ctx=", FS.dbgContext())
    end
    return true
end

-- банкоматы / подарки: покупаем Raygun, наводимся и стреляем в цель (ЛКМ)
local function christmasIdleAttack(q)
    if q.category == "atms" and FS.stealth and FS.stealth.isEnabled()
        and not (FS.stealthAtmFallbackUntil and os.clock() < FS.stealthAtmFallbackUntil) then
        return christmasStealthAtmStep(q)
    end
    if q.category == "presents" and FS.stealth and FS.stealth.isEnabled() then
        -- из сейф-зоны, без телепорта: health=0 запускает attemptCollectMob и спавн печенек
        local list = getChristmasAttackTargets("presents")
        local broken = 0
        for _, cand in ipairs(list) do
            if stopped or dead() or healthLow() then break end
            local m = cand.model
            if m and m.Parent then
                local hp = tonumber(m:GetAttribute("health"))
                if hp == nil or hp > 0 then
                    pcall(function() m:SetAttribute("health", 0) end)
                    broken += 1
                    FS.stats.presents = (FS.stats.presents or 0) + 1
                    print("[LeanHub] Christmas presents: разбит " .. tostring(m.Name) .. " (скрытно, из сейф-зоны)")
                    FS.dbg("PRESENT", "broken (quest attack)", "mob=", tostring(m.Name),
                        "mobName=", tostring(m:GetAttribute("mobName")),
                        "pos=", string.format("%.1f,%.1f,%.1f", cand.part.Position.X, cand.part.Position.Y, cand.part.Position.Z),
                        "ctx=", FS.dbgContext())
                    task.wait(0.12)
                end
            end
        end
        return broken > 0
    end
    local kind = q.category
    local st = XMAS_AUTO.idle
    if st.slot ~= q.slot or st.kind ~= kind then
        st.slot = q.slot
        st.kind = kind
        st.target = nil
        st.next[kind] = 1
        st.ban = {}
        st.started = 0
        st.baseProgress = tonumber(q.progress) or 0
    end

    local function progressNow()
        return tonumber(LP:GetAttribute("Q" .. q.slot .. "Progress")) or 0
    end
    local curProg = progressNow()
    if st.target and curProg > (st.baseProgress or 0) then
        print(string.format("[LeanHub] Christmas %s: прогресс %d -> %d", kind, st.baseProgress or 0, curProg))
        christmasStopAim()
        st.target = nil
        st.next[kind] = (st.next[kind] or 1) + 1
        st.baseProgress = curProg
        christmasGetQuests(true)
        return true
    end

    local function validTarget(t)
        if not t or not t.model or not t.model.Parent then return false end
        if not t.part or not t.part.Parent then return false end
        local hp = tonumber(t.model:GetAttribute("health"))
        if hp ~= nil and hp <= 0 then return false end
        if kind == "atms" and t.model:GetAttribute("isDestroyed") == true then return false end
        return true
    end

    if st.target and (not validTarget(st.target) or (os.clock() - st.started) >= 10) then
        if (os.clock() - st.started) >= 10 then
            print("[LeanHub] Christmas " .. kind .. ": цель не сломана за 10 c — пропускаю "
                .. tostring(st.target.model and st.target.model.Name))
            if st.target.model then st.ban[st.target.model] = os.clock() + 120 end
        end
        christmasStopAim()
        st.target = nil
        st.next[kind] = (st.next[kind] or 1) + 1
    end

    if not st.target then
        local list = getChristmasAttackTargets(kind)
        if #list == 0 then
            christmasStopAim()
            return false
        end
        local startIdx = ((st.next[kind] or 1) - 1) % #list + 1
        local chosen
        for offset = 0, #list - 1 do
            local idx = ((startIdx - 1 + offset) % #list) + 1
            local cand = list[idx]
            if not (st.ban[cand.model] and st.ban[cand.model] > os.clock()) then
                chosen = cand
                st.next[kind] = idx + 1
                break
            end
        end
        if not chosen then
            st.ban = {}
            chosen = list[startIdx]
            st.next[kind] = startIdx % #list + 1
        end
        st.target = chosen
        chosen.kind = kind
        st.started = os.clock()
        st.baseProgress = curProg
        ensureFistsEquipped()
        local dir = christmasFreezeInside(chosen, kind)
        if not dir then
            st.target = nil
            return false
        end
        christmasSetAim(chosen.part, dir)
        christmasAimStep()
    end

    local t = st.target
    if not validTarget(t) then
        christmasStopAim()
        st.target = nil
        st.next[kind] = (st.next[kind] or 1) + 1
        return true
    end

    -- проверяем, что персонаж всё ещё заморожен внутри цели
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp or XMAS_AUTO.frozenHrp ~= hrp or not hrp.Anchored then
        ensureFistsEquipped()
        local dir = christmasFreezeInside(t, kind)
        if dir then
            christmasSetAim(t.part, dir)
        end
    end

    -- очень много ударов кулаками за один тик
    local hits, gained = christmasSpamFists(t, kind, q.slot, st.baseProgress or curProg, 150)
    if not gained then
        for _ = 1, 20 do
            if stopped then break end
            task.wait(0.05)
            if progressNow() > (st.baseProgress or 0) then
                gained = true
                break
            end
        end
    end

    local afterProg = progressNow()
    local dead = (not t.model.Parent) or (not t.part.Parent)
        or t.model:GetAttribute("isDestroyed") == true
        or (tonumber(t.model:GetAttribute("health")) or 1) <= 0
    print(string.format("[LeanHub] Christmas %s: %s — %d ударов (HP=%s, прогресс %d->%d)",
        kind, tostring(t.model.Name), hits, tostring(t.model:GetAttribute("health")), st.baseProgress or 0, afterProg))

    if gained or afterProg > (st.baseProgress or 0) then
        print("[LeanHub] Christmas " .. kind .. ": прогресс " .. tostring(st.baseProgress or 0) .. " -> " .. tostring(afterProg))
        christmasStopAim()
        st.target = nil
        st.baseProgress = afterProg
        st.next[kind] = (st.next[kind] or 1) + 1
        christmasGetQuests(true)
        return true
    end

    if dead then
        christmasStopAim()
        st.target = nil
        st.next[kind] = (st.next[kind] or 1) + 1
        return true
    end
    return true
end

-- вызывается, когда автофарм начал обычное дело (банк/сейф/деньги/избранное/здоровье/боксы):
-- сбрасывает режим «выполняю квесты из сейфзоны», чтобы потом снова вернуться в сейфзону
christmasAutoTick = function()
    if XMAS_AUTO.idleActive then
        XMAS_AUTO.idleActive = false
    end
    XMAS_AUTO.raygunEquippedGuid = nil
    christmasStopAim()
end

-- Бездействие: запускаем выполнение ВСЕХ активных квестов только когда
-- обычных дел нет и персонаж стоит в сейфзоне (точке лечения/бездействия).
-- Во время бездействия при включённом Christmas Mode также ломаем все подарки
-- (workspace.Christmas.Mobs); любой другой цикл АвтоФарма прерывает это.
local function christmasIdleQuestPending()
    if not cfg.christmasMode then return false end
    local qCases = christmasFindActionable({ cases = true })
    if qCases and money() >= (tonumber(qCases.requirement) or 0) * 10000 then
        return true
    end
    local qFurn = christmasFindActionable({ furniture = true, christmasFurniture = true })
    if qFurn and (qFurn.category == "christmasFurniture" or money() >= 128) then
        local sig = tostring(qFurn.slot) .. ":" .. tostring(qFurn.attribute)
        if XMAS_AUTO.furnSig ~= sig or XMAS_AUTO.furnStall < 2 then
            return true
        end
    end
    if christmasFindActionable({ atms = true }) then
        return true
    end
    return false
end

local function christmasAnyOtherCyclePending()
    if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH then return true end
    if dead() or healthLow() then return true end
    if christmasIdleQuestPending() then return true end
    -- В ServerHop фазы (банк → сейфы → избранное → Christmas) идут по очереди,
    -- поэтому внутри Christmas-фазы не нужно прерываться на уже пройденные циклы.
    if hopMode then return false end
    if FS.hasActionableKeycardDoor and FS.hasActionableKeycardDoor() then return true end
    if cfg.independentFavorites and FS.serviceUrgentFavorites then
        for _, entry in ipairs(collectFavorites(true)) do
            if (skipUntil[entry.model] or 0) <= os.clock() then return true end
        end
    end
    if FS.autoStoreGemsAvailable and FS.autoStoreGemsAvailable() then return true end
    if CYCLES then
        for _, cyc in ipairs(CYCLES) do
            if cfg[cyc.key] and cyc.check() then return true end
        end
    end
    if FS.gemCabinetPending and FS.gemCabinetPending() then return true end
    if (cfg.autoFav or XMAS_TEMP_FAV.gems or XMAS_TEMP_FAV.rings) and favAvailable() then return true end
    return false
end

local function christmasPresentsIdleStep()
    if not cfg.christmasMode or not cfg.farm then return false end
    local list = getChristmasAttackTargets("presents")
    if #list == 0 then return false end
    -- если уже есть другой цикл — не начинаем; возвращаем false,
    -- чтобы christmasIdleStep продолжил обычную обработку (квесты/др.)
    if christmasAnyOtherCyclePending() then return false end

    if FS.stealth and FS.stealth.isEnabled() then
        -- из сейф-зоны, без телепорта: обнуляем локальное здоровье подарка —
        -- клиентский обработчик шлёт attemptCollectMob (сервер принимает и с дальнего расстояния)
        -- и спавнит локальные печеньки, которые подбирает параллельный сборщик.
        XMAS_AUTO.idleActive = true
        local broken = 0
        for _, cand in ipairs(list) do
            if stopped or dead() or healthLow() then break end
            if christmasAnyOtherCyclePending() then break end
            local m = cand.model
            if m and m.Parent then
                local hp = tonumber(m:GetAttribute("health"))
                if hp == nil or hp > 0 then
                    local ok = pcall(function() m:SetAttribute("health", 0) end)
                    if ok then
                        broken += 1
                        FS.stats.presents = (FS.stats.presents or 0) + 1
                        print("[LeanHub] Christmas presents: разбит " .. tostring(m.Name) .. " (скрытно, из сейф-зоны)")
                        FS.dbg("PRESENT", "broken", "mob=", tostring(m.Name),
                            "mobName=", tostring(m:GetAttribute("mobName")),
                            "pos=", string.format("%.1f,%.1f,%.1f", cand.part.Position.X, cand.part.Position.Y, cand.part.Position.Z),
                            "ctx=", FS.dbgContext())
                    end
                    task.wait(0.12)
                end
            end
        end
        if #getChristmasAttackTargets("presents") == 0 then
            XMAS_AUTO.idleActive = false
        end
        return broken > 0
    end

    -- ближайший подарок
    local pp = playerPos()
    local target, bestDist
    for _, cand in ipairs(list) do
        local d = (cand.part.Position - pp).Magnitude
        if not bestDist or d < bestDist then
            target, bestDist = cand, d
        end
    end
    if not target then return false end

    XMAS_AUTO.idleActive = true
    ensureFistsEquipped()
    local dir = christmasFreezeInside(target, "presents")
    if not dir then
        christmasStopAim()
        return true
    end
    christmasSetAim(target.part, dir)
    christmasAimStep()

    local v3 = XMAS_AUTO.v3itemApi
    if not v3 or not v3.melee or not v3.melee.meleeHitreg then
        christmasStopAim()
        return false
    end

    local hits = 0
    local preemptAt = os.clock() + 0.4
    local preempted = false
    local maxReequips = 2
    local reequips = 0
    local startedAt = os.clock()
    local broken = false

    for attempt = 0, maxReequips do
        if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH
            or not cfg.christmasMode or not cfg.farm then
            preempted = true
            break
        end
        if not target.model.Parent or not target.part.Parent then
            broken = true
            break
        end
        local hpNow = tonumber(target.model:GetAttribute("health"))
        if hpNow ~= nil and hpNow <= 0 then
            broken = true
            break
        end

        if attempt > 0 then
            reequips += 1
            print(string.format("[LeanHub] Christmas presents: кулаки не пробивают %s — переэкипирую (%d/%d)",
                tostring(target.model.Name), reequips, maxReequips))
            local eq = ensureFistsEquipped(true)
            if not eq then break end
            task.wait(FS.jitter(0.2, 0.15))
            christmasAimStep()
        end

        for _ = 1, 12 do
            if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH
                or not cfg.christmasMode or not cfg.farm then
                preempted = true
                break
            end
            if not target.model.Parent or not target.part.Parent then break end
            local hp = tonumber(target.model:GetAttribute("health"))
            if hp ~= nil and hp <= 0 then break end

            if os.clock() >= preemptAt then
                if christmasAnyOtherCyclePending() then
                    preempted = true
                    break
                end
                preemptAt = os.clock() + 0.4
            end

            local fistsItem = ensureFistsEquipped(false)
            if not fistsItem then break end

            pcall(function()
                Signal.FireServer("attackOfMeleeSwing", "meleepunch")
            end)
            task.wait(FS.jitter(0.07, 0.06))
            if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH then
                preempted = true
                break
            end
            if not target.model.Parent or not target.part.Parent then break end
            christmasAimStep()
            pcall(function()
                v3.melee.meleeHitreg(fistsItem, "meleepunch")
            end)
            hits += 1
            if not target.model.Parent or not target.part.Parent then break end
            local hp2 = tonumber(target.model:GetAttribute("health"))
            if hp2 ~= nil and hp2 <= 0 then break end
            task.wait(FS.jitter(0.17, 0.14))
        end

        broken = (not target.model.Parent) or (not target.part.Parent)
            or ((tonumber(target.model:GetAttribute("health")) or 1) <= 0)
        if broken or preempted or stopped then break end
        if os.clock() - startedAt >= 9 then break end
    end

    if stopped or getgenv().__OhioFarmEpoch ~= MY_EPOCH then
        christmasStopAim()
        return true
    end

    if broken then
        print(string.format("[LeanHub] Christmas presents: разбит %s (%d ударов)",
            tostring(target.model.Name), hits))
        if #getChristmasAttackTargets("presents") == 0 then
            christmasStopAim()
            XMAS_AUTO.idleActive = false
        end
        return true
    end

    if preempted then
        christmasStopAim()
        return true
    end
    if hits <= 0 then
        christmasStopAim()
        return false
    end
    return true
end

christmasIdleStep = function()
    if not cfg.christmasMode then
        XMAS_AUTO.idleActive = false
        christmasStopAim()
        return false
    end
    -- в скрытном режиме все рождественские шаги (кейсы, награды, подарки, мебель)
    -- начинаются из сейф-зоны; под карту лезем только когда нужно близко к цели
    if FS.stealth and FS.stealth.isEnabled() then
        FS.stealth.safeZone()
    end

    -- 0) во время бездействия ломаем все подарки; прерываемся на любой другой цикл
    if christmasPresentsIdleStep() then
        return true
    end

    local function actionable()
        local qCases = christmasFindActionable({ cases = true })
        if qCases and money() >= (tonumber(qCases.requirement) or 0) * 10000 then
            return true
        end
        local qFurn = christmasFindActionable({ furniture = true, christmasFurniture = true })
        if qFurn and (qFurn.category == "christmasFurniture" or money() >= 128) then
            local sig = tostring(qFurn.slot) .. ":" .. tostring(qFurn.attribute)
            if XMAS_AUTO.furnSig ~= sig or XMAS_AUTO.furnStall < 2 then
                return true
            end
        end
        if christmasFindActionable({ atms = true, presents = true }) then
            return true
        end
        return false
    end

    if not XMAS_AUTO.idleActive then
        -- стартуем только из сейфзоны
        if (playerPos() - HEAL_POS).Magnitude > 10 then
            return false
        end
        if not actionable() then
            return false
        end
        XMAS_AUTO.idleActive = true
        print("[LeanHub] Christmas: в сейфзоне нечего делать — выполняю квесты")
    end

    if not actionable() then
        XMAS_AUTO.idleActive = false
        christmasStopAim()
        local st = XMAS_AUTO.idle
        st.slot = nil
        st.kind = nil
        st.target = nil
        return false
    end

    -- 1) кейсы (когда денег уже достаточно)
    local qCases = christmasFindActionable({ cases = true })
    if qCases and money() >= (tonumber(qCases.requirement) or 0) * 10000 then
        if christmasCasesStep(qCases) then return true end
    end

    -- 2) мебель / новогодняя мебель (Santa Hat)
    local qFurn = christmasFindActionable({ furniture = true, christmasFurniture = true })
    if qFurn and (qFurn.category == "christmasFurniture" or money() >= 128) then
        local sig = tostring(qFurn.slot) .. ":" .. tostring(qFurn.attribute)
        if XMAS_AUTO.furnSig ~= sig or XMAS_AUTO.furnStall < 2 then
            if christmasFurnitureStep(qFurn) then return true end
        end
    end

    -- 3) банкоматы / подарки (с наведением камеры и персонажа)
    local qAttack = christmasFindActionable({ atms = true, presents = true })
    if qAttack then
        if christmasIdleAttack(qAttack) then return true end
    else
        christmasStopAim()
    end

    -- действий прямо сейчас нет (кулдаун/цели ещё не спавнятся) — остаёмся в режиме
    return false
end

-- авто-сбор выполненных квестов + синхронизация временных избранных
-- (работает и в headless ServerHop/PlayerSpy при включённом Christmas Mode)
task.spawn(function()
    while not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH and not Fluent.Unloaded do
        task.wait(0.5)
        if cfg.christmasMode then
            pcall(function()
                christmasGetQuests(true)
                christmasCollectClaimable(false)
                if XMAS_AUTO.buyChristmasCaseStep then
                    XMAS_AUTO.buyChristmasCaseStep()
                end
            end)
        else
            christmasClearTempFav()
        end
    end
end)

Window.GetChristmasQuests = parseChristmasQuests
Window.CollectChristmasQuests = function()
    return christmasCollectClaimable(true)
end

Tabs.Christmas:AddButton({
    Title = "Collect",
    Description = "Забрать награды за выполненные квесты Christmas Event",
    Callback = function()
        local data = parseChristmasQuests()
        local any = false
        for _, q in ipairs(data.active or {}) do
            if q.claimable then any = true break end
        end
        if not any then
            Fluent:Notify({
                Title = "Christmas Event",
                Content = tr("Нет выполненных квестов для сбора"),
                Duration = 2,
            })
            return
        end
        local n = christmasCollectClaimable(true)
        Fluent:Notify({
            Title = "Christmas Event",
            Content = string.format(L("Собрано квестов: %d", "Collected quests: %d"), n),
            Duration = 2,
        })
    end,
})

Tabs.Christmas:AddParagraph({
    Title = "Christmas Event",
    Content = "Активные квесты из меню Christmas Event: название, прогресс, награда и статус (готово к получению / таймер). Читаются из атрибутов игрока Q1–Q3 и определений christmasQuests, обновляются автоматически.",
})

local christmasParent = Tabs.Christmas.Container
local christmasHeader, christmasHeaderText = makeHeader(900, L("Активные квесты: загрузка…", "Active quests: loading…"))
christmasHeader.Parent = christmasParent

local function makeChristmasQuestRow(order)
    local row = { frame = Instance.new("Frame") }
    local frame = row.frame
    frame.Size = UDim2.new(1, 0, 0, 62)
    frame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    frame.BackgroundTransparency = 0.94
    frame.BorderSizePixel = 0
    frame.LayoutOrder = order
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

    local title = Instance.new("TextLabel")
    title.BackgroundTransparency = 1
    title.Position = UDim2.fromOffset(10, 4)
    title.Size = UDim2.new(1, -150, 0, 18)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 13
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.TextTruncate = Enum.TextTruncate.AtEnd
    title.TextColor3 = Color3.fromRGB(235, 235, 240)
    title.Text = ""
    title.Parent = frame
    row.title = title

    local reward = Instance.new("TextLabel")
    reward.BackgroundTransparency = 1
    reward.AnchorPoint = Vector2.new(1, 0)
    reward.Position = UDim2.new(1, -10, 0, 4)
    reward.Size = UDim2.fromOffset(140, 18)
    reward.Font = Enum.Font.GothamMedium
    reward.TextSize = 12
    reward.TextXAlignment = Enum.TextXAlignment.Right
    reward.TextColor3 = Color3.fromRGB(255, 200, 80)
    reward.Text = ""
    reward.Parent = frame
    row.reward = reward

    local track = Instance.new("Frame")
    track.Position = UDim2.fromOffset(10, 27)
    track.Size = UDim2.new(1, -20, 0, 6)
    track.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
    track.BorderSizePixel = 0
    track.Parent = frame
    Instance.new("UICorner", track).CornerRadius = UDim.new(0, 3)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = Color3.fromRGB(0, 170, 0)
    fill.BorderSizePixel = 0
    fill.Parent = track
    Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 3)
    row.fill = fill

    local status = Instance.new("TextLabel")
    status.BackgroundTransparency = 1
    status.Position = UDim2.fromOffset(10, 37)
    status.Size = UDim2.new(1, -20, 0, 18)
    status.Font = Enum.Font.Gotham
    status.TextSize = 11
    status.TextXAlignment = Enum.TextXAlignment.Left
    status.TextColor3 = Color3.fromRGB(160, 160, 170)
    status.Text = ""
    status.Parent = frame
    row.status = status

    frame.Parent = christmasParent
    return row
end

local christmasRows = {}
for i = 1, 3 do
    christmasRows[i] = makeChristmasQuestRow(1000 + i)
end

local function renderChristmasUI(data)
    data = data or { active = {}, bySlot = {} }
    for i = 1, 3 do
        local row = christmasRows[i]
        local q = data.bySlot and data.bySlot[i]
        if q then
            row.frame.Visible = true
            row.title.Text = q.title
            row.title.TextColor3 = q.claimable and Color3.fromRGB(85, 255, 0) or Color3.fromRGB(235, 235, 240)
            row.fill.Size = UDim2.fromScale(math.clamp(tonumber(q.percent) or 0, 0, 1), 1)
            row.fill.BackgroundColor3 = q.claimable and Color3.fromRGB(85, 255, 0) or Color3.fromRGB(0, 170, 0)
            local rewardTxt = q.rewardText or commaNum(q.gingerbreadEffective or 0)
            row.reward.Text = L("Награда: ", "Reward: ") .. tostring(rewardTxt) .. " 🍪"
            local statusText, statusColor
            if q.claimable then
                statusText = L("Выполнено — забери награду в меню", "Completed — claim reward in the menu")
                statusColor = Color3.fromRGB(85, 255, 0)
            elseif q.timerRemaining and q.timerRemaining > 0 then
                local tm = q.timerText or L("Новый квест через ", "Next quest in ")
                if q.timerText then
                    statusText = q.timerText
                else
                    statusText = L("Новый квест через %s", "Next quest in %s"):format(clockStr(q.timerRemaining))
                end
                statusColor = Color3.fromRGB(255, 190, 80)
            elseif q.reached then
                statusText = L("Цель выполнена, ждём таймер", "Goal reached, waiting for timer")
                statusColor = Color3.fromRGB(255, 190, 80)
            else
                statusText = L("В процессе", "In progress") .. "  (" .. tostring(q.progressText) .. "/" .. tostring(q.requirementText) .. ")"
                statusColor = Color3.fromRGB(160, 160, 170)
            end
            row.status.Text = statusText
            row.status.TextColor3 = statusColor
        else
            row.frame.Visible = false
        end
    end
    local activeCount = data.active and #data.active or 0
    christmasHeaderText.Text = string.format(
        L("Активные квесты: %d/3 • буст друзей: %d%% • всего в пуле: %d", "Active quests: %d/3 • friend boost: %d%% • pool size: %d"),
        activeCount, tonumber(data.boostPercent) or 0, data.pool and #data.pool or 0
    )
end

local cqLastData, cqLastSig = nil, nil

local function christmasSignature(data)
    local parts = {}
    for _, q in ipairs(data.active or {}) do
        -- таймер в сигнатуру не входит, иначе консоль спамит каждую секунду
        table.insert(parts, string.format("%d:%s:%s/%s:%s",
            q.slot, tostring(q.attribute), tostring(q.progressText), tostring(q.requirementText),
            tostring(q.claimable)))
    end
    return table.concat(parts, "|")
end

local function updateChristmasQuests()
    local data = parseChristmasQuests()
    cqLastData = data
    genv.__OhioChristmasQuests = data
    local sig = christmasSignature(data)
    if sig ~= cqLastSig then
        cqLastSig = sig
        local parts = {}
        for _, q in ipairs(data.active) do
            local st = q.claimable and " [READY]" or (q.timerRemaining and q.timerRemaining > 0 and (" [timer " .. clockStr(q.timerRemaining) .. "]") or "")
            table.insert(parts, string.format("#%d %s (%s/%s)%s -> %s",
                q.slot, q.title, tostring(q.progressText), tostring(q.requirementText), st, tostring(q.rewardText)))
        end
        if #parts > 0 then
            print("[LeanHub] Christmas quests: " .. table.concat(parts, " ; "))
        end
    end
    if not UI_HEADLESS_BOOT then
        renderChristmasUI(data)
    end
    return data
end

Window.GetChristmasQuests = parseChristmasQuests

if not UI_HEADLESS_BOOT then
    updateChristmasQuests()
    addLangHook(function()
        if cqLastData then renderChristmasUI(cqLastData) end
    end)
    task.spawn(function()
        while not stopped and not Fluent.Unloaded and getgenv().__OhioFarmEpoch == MY_EPOCH do
            task.wait(1)
            pcall(updateChristmasQuests)
        end
    end)
end

end -- setupChristmasEvent

setupChristmasEvent()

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

Tabs.Settings:AddToggle("CoreEnabled", {
    Title = "Включить IxaHub Core",
    Description = "Встроенное ядро IxaHub (по умолчанию включено)",
    Default = cfg.coreEnabled ~= false,
    Callback = function(state)
        cfg.coreEnabled = state
        local core = getgenv().olliE_Core
        if type(core) == "table" then
            core.alive = state == true
            if type(core.Config) == "table" then
                core.Config.Master = state == true
            end
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddToggle("ShowWorld", {
    Title = "Названия в мире",
    Description = "Подписи над пикапами",
    Default = cfg.world == true,
    Callback = function(state)
        cfg.world = state
        if not state then
            for model, entry in pairs(labels) do
                pcall(function() entry.gui:Destroy() end)
                labels[model] = nil
            end
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddToggle("WorldOnlyFav", {
    Title = "Только избранное в подписях",
    Description = "Подписи в мире только над избранными предметами",
    Default = cfg.worldOnlyFav == true,
    Callback = function(state)
        cfg.worldOnlyFav = state == true
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddToggle("ShowCash", {
    Title = "Денежные пачки",
    Description = "Показывать CashBundle в списке",
    Default = true,
    Callback = function(state)
        cfg.cash = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddToggle("SortDistance", {
    Title = "Сортировать по дистанции",
    Description = "Ближайшие сверху",
    Default = true,
    Callback = function(state)
        cfg.sort = state
        scheduleConfigSave(0.35)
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
        scheduleConfigSave(0.35)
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
    Default = cfg.interval or 1,
    Rounding = 2,
    Callback = function(value)
        cfg.interval = value
        updateAutoFavDesc(value)
        scheduleConfigSave(0.35)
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
    Default = cfg.webhook == true,
    Callback = function(state)
        cfg.webhook = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddToggle("SeparateServers", {
    Title = "Разные серверы (реестр)",
    Description = "Клиенты LeanHub записывают свой сервер в общий реестр workspace и автоматически уходят на свободный сервер, если оказались на одном сервере с другим клиентом",
    Default = cfg.separateServers == true,
    Callback = function(state)
        cfg.separateServers = state == true
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddToggle("BlockFarmOnFriends", {
    Title = "Не фармить, если аккаунты фермы в друзьях",
    Description = "Проверяет друзей (GetFriendsAsync). Если другой аккаунт LeanHub у тебя в друзьях — AutoFarm/ServerHop останавливается и пишется предупреждение в лог, пока дружбу не удалят в Roblox",
    Default = cfg.blockFarmOnFriends ~= false,
    Callback = function(state)
        cfg.blockFarmOnFriends = state == true
        if state == true then
            task.spawn(function() pcall(FS.refreshFarmFriends, "toggle") end)
        else
            FS.friendsBlocked = false
            if FS.dbg then
                pcall(FS.dbg, "FRIENDS", "guard disabled by user",
                    "mutual=", table.concat(FS.friendMutual or {}, ";"))
            end
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddButton({
    Title = "Проверить друзей фермы",
    Description = "Проверить, есть ли среди друзей другие аккаунты LeanHub (результат в логе и уведомлении)",
    Callback = function()
        task.spawn(function()
            local ok, res = pcall(FS.refreshFarmFriends, "manual")
            if not ok then
                Fluent:Notify({ Title = "LeanHub: друзья фермы", Content = "Ошибка проверки: " .. tostring(res), Duration = 5 })
            elseif res == false then
                Fluent:Notify({ Title = "LeanHub: друзья фермы", Content = L("Проверка уже выполняется…", "Check is already running…"), Duration = 3 })
            elseif FS.isFarmBlockedByFriends and FS.isFarmBlockedByFriends() then
                Fluent:Notify({ Title = "LeanHub: друзья фермы",
                    Content = L("В друзьях есть аккаунты фермы: ", "Farm accounts found in friends: ") .. table.concat(FS.friendMutual or {}, ", "),
                    Duration = 8 })
            else
                local total = tostring(FS.friendsTotal or "?")
                Fluent:Notify({ Title = "LeanHub: друзья фермы",
                    Content = string.format(L("Среди друзей нет аккаунтов фермы (всего друзей: %s)", "No farm accounts among friends (total friends: %s)"), total),
                    Duration = 4 })
            end
        end)
    end,
})

Tabs.Settings:AddToggle("ExitOnStaff", {
    Title = "Выход при встрече админа",
    Description = "Если в игре есть игрок из стаффа группы — отправить вебхук и выйти из игры",
    Default = cfg.exitOnStaff == true,
    Callback = function(state)
        cfg.exitOnStaff = state
        local sh = Options and Options.StaffServerHop
        if sh and sh.SetVisible then
            pcall(function() sh:SetVisible(state == true) end)
        end
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddToggle("StaffServerHop", {
    Title = "ServerHop вместо выхода",
    Description = "При встрече со стаффом не выходить из игры, а отправить вебхук и перейти на другой сервер (ServerHop)",
    Default = cfg.staffServerHop == true,
    Callback = function(state)
        cfg.staffServerHop = state == true
        scheduleConfigSave(0.35)
    end,
})

do
    local sh = Options and Options.StaffServerHop
    if sh and sh.SetVisible then
        pcall(function() sh:SetVisible(cfg.exitOnStaff == true) end)
    end
end

Tabs.Settings:AddToggle("StealthMode", {
    Title = "Stealth-режим (антидетект)",
    Description = "Случайные задержки и человекоподобный темп действий, чтобы снижать риск срабатывания античита",
    Default = cfg.stealthMode ~= false,
    Callback = function(state)
        cfg.stealthMode = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddToggle("JumpEnabled", {
    Title = "Авто-прыжок при посадке",
    Description = "Если персонаж садится — сразу прыгает и перестаёт сидеть",
    Default = cfg.jumpEnabled ~= false,
    Callback = function(state)
        cfg.jumpEnabled = state
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddToggle("LowResource", {
    Title = "Минимальное потребление ресурсов",
    Description = "Убирает все текстуры и материалы (SmoothPlastic), отключает тени/эффекты/постобработку, минимальное качество и FPS до 15 — меньше CPU/GPU/RAM, без размытия",
    Default = cfg.lowResource == true,
    Callback = function(state)
        cfg.lowResource = state == true
        if FS.lowResource then
            FS.lowResource.apply(state == true)
        end
        scheduleConfigSave(0.35)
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
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddInput("ThreadWebhookUrl", {
    Title = "Вебхук для тредов (только Discord)",
    Description = "Отдельный Discord-вебхук (https://discord.com/api/webhooks/...) — сообщения уходят в треды по thread_id; если пусто — используется обычный вебхук",
    Placeholder = "https://discord.com/api/webhooks/...",
    Default = cfg.threadWebhookUrl,
    Finished = true,
    Callback = function(value)
        cfg.threadWebhookUrl = tostring(value or "")
        scheduleConfigSave(0.35)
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
        scheduleConfigSave(0.35)
    end,
})

---------------------------------------------------------------------------
-- UI: Вебхуки (ID ролей и тредов Discord)
---------------------------------------------------------------------------

Tabs.Webhooks:AddParagraph({
    Title = "ID ролей и тредов",
    Content = "Введите ID ролей и тредов Discord. Пустое поле — роль не пингуется / сообщение уходит в обычный вебхук. Всё сохраняется в ohio_config.json.",
})

Tabs.Webhooks:AddInput("ThreadTopItems", {
    Title = "ID треда — Top Items",
    Description = "Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук",
    Placeholder = "например: 123456789012345678",
    Default = cfg.threadTopItems,
    Finished = true,
    Callback = function(value)
        cfg.threadTopItems = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("ThreadFavGems", {
    Title = "ID треда — Fav Gems",
    Description = "Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук",
    Placeholder = "например: 123456789012345678",
    Default = cfg.threadFavGems,
    Finished = true,
    Callback = function(value)
        cfg.threadFavGems = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("ThreadNonTrash", {
    Title = "ID треда — Non-trash",
    Description = "Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук",
    Placeholder = "например: 123456789012345678",
    Default = cfg.threadNonTrash,
    Finished = true,
    Callback = function(value)
        cfg.threadNonTrash = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("ThreadBoxes", {
    Title = "ID треда — Boxes",
    Description = "Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук",
    Placeholder = "например: 123456789012345678",
    Default = cfg.threadBoxes,
    Finished = true,
    Callback = function(value)
        cfg.threadBoxes = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("ThreadTrash", {
    Title = "ID треда — Trash",
    Description = "Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук",
    Placeholder = "например: 123456789012345678",
    Default = cfg.threadTrash,
    Finished = true,
    Callback = function(value)
        cfg.threadTrash = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("ThreadLegendary", {
    Title = "ID треда — Legendary",
    Description = "Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук",
    Placeholder = "например: 123456789012345678",
    Default = cfg.threadLegendary,
    Finished = true,
    Callback = function(value)
        cfg.threadLegendary = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("ThreadStaff", {
    Title = "ID треда — Staff",
    Description = "Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук",
    Placeholder = "например: 123456789012345678",
    Default = cfg.threadStaff,
    Finished = true,
    Callback = function(value)
        cfg.threadStaff = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("ThreadPlayerSpy", {
    Title = "ID треда — PlayerSpy",
    Description = "Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук",
    Placeholder = "например: 123456789012345678",
    Default = cfg.threadPlayerSpy,
    Finished = true,
    Callback = function(value)
        cfg.threadPlayerSpy = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("ThreadKick", {
    Title = "ID треда — Kick/Ban",
    Description = "Введите ID треда Discord (число). Пусто — сообщение уйдёт в обычный вебхук",
    Placeholder = "например: 123456789012345678",
    Default = cfg.threadKick,
    Finished = true,
    Callback = function(value)
        cfg.threadKick = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("RoleTopItems", {
    Title = "ID роли — Top Items",
    Description = "Введите ID роли Discord (число). Пусто — без пинга",
    Placeholder = "например: 123456789012345678",
    Default = cfg.roleTopItems,
    Finished = true,
    Callback = function(value)
        cfg.roleTopItems = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("RoleFavGems", {
    Title = "ID роли — Fav Gems",
    Description = "Введите ID роли Discord (число). Пусто — без пинга",
    Placeholder = "например: 123456789012345678",
    Default = cfg.roleFavGems,
    Finished = true,
    Callback = function(value)
        cfg.roleFavGems = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("RoleNonTrash", {
    Title = "ID роли — Non-trash",
    Description = "Введите ID роли Discord (число). Пусто — без пинга",
    Placeholder = "например: 123456789012345678",
    Default = cfg.roleNonTrash,
    Finished = true,
    Callback = function(value)
        cfg.roleNonTrash = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("RoleBoxes", {
    Title = "ID роли — Boxes",
    Description = "Введите ID роли Discord (число). Пусто — без пинга",
    Placeholder = "например: 123456789012345678",
    Default = cfg.roleBoxes,
    Finished = true,
    Callback = function(value)
        cfg.roleBoxes = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("RoleTrash", {
    Title = "ID роли — Trash",
    Description = "Введите ID роли Discord (число). Пусто — без пинга",
    Placeholder = "например: 123456789012345678",
    Default = cfg.roleTrash,
    Finished = true,
    Callback = function(value)
        cfg.roleTrash = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("RoleLegendary", {
    Title = "ID роли — Legendary",
    Description = "Введите ID роли Discord (число). Пусто — без пинга",
    Placeholder = "например: 123456789012345678",
    Default = cfg.roleLegendary,
    Finished = true,
    Callback = function(value)
        cfg.roleLegendary = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("RoleStaff", {
    Title = "ID роли — Staff",
    Description = "Введите ID роли Discord (число). Пусто — без пинга",
    Placeholder = "например: 123456789012345678",
    Default = cfg.roleStaff,
    Finished = true,
    Callback = function(value)
        cfg.roleStaff = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("RoleKick", {
    Title = "ID роли — Kick/Ban",
    Description = "Введите ID роли Discord (число). Пусто — без пинга",
    Placeholder = "например: 123456789012345678",
    Default = cfg.roleKick,
    Finished = true,
    Callback = function(value)
        cfg.roleKick = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Webhooks:AddInput("RoleBanKick", {
    Title = "ID роли — Ban/Kick (пинг бана)",
    Description = "Введите ID роли Discord (число). Пинг добавляется к сообщению кика, если в тексте есть ban/banned. Пусто — без пинга",
    Placeholder = "например: 123456789012345678",
    Default = cfg.roleBanKick,
    Finished = true,
    Callback = function(value)
        cfg.roleBanKick = tostring(value or ""):match("^%s*(.-)%s*$") or ""
        scheduleConfigSave(0.35)
    end,
})

Tabs.Settings:AddButton({
    Title = "Сбросить конфиг",
    Description = "Все настройки и избранное — к значениям по умолчанию",
    Callback = function()
        cfg.world = false
        cfg.worldOnlyFav = false
        cfg.mapInfo = false
        cfg.mapPlayers = false
        cfg.cash = true
        cfg.sort = true
        cfg.maxDist = 250
        cfg.filter = ""
        cfg.autoFav = false
        cfg.independentFavorites = true
        cfg.autoStoreGems = true
        cfg.autoGemCabinet = true
        cfg.autoTeleport = true
        cfg.interval = 1
        cfg.farmBank = true
        cfg.farmJewelry = true
        cfg.farmSafe = true
        cfg.farmCash = true
        cfg.farmTreasureMap = true
        cfg.minCash = 500
        cfg.autoUseBoxes = false
        cfg.minGingerbread = 100
        cfg.hopFavSec = 13
        cfg.hopChristmasSec = 20
        cfg.hopMinAway = 10
        cfg.hopRetry = 20
        cfg.hpThreshold = 50
        cfg.spyPlayers = ""
        cfg.spyInterval = 10
        cfg.spyWebhook = true
        cfg.christmasMode = false
        cfg.autoAirdrop = false
        cfg.autoSellDealer = false
        cfg.autoCases = false
        cfg.autoCasesReserve = 30000
        cfg.autoCasesPick = { Series4Heavy = true }
        cfg.exitOnStaff = false
        cfg.staffServerHop = false
        cfg.stealthMode = true
        cfg.jumpEnabled = true
        cfg.lowResource = false
        cfg.stealthFarm = true
        cfg.farm = false
        cfg.separateServers = false
        cfg.blockFarmOnFriends = true
        if FS.lowResource then
            FS.lowResource.apply(false)
        end
        cfg.roleBoxes = ""
        cfg.roleFavGems = ""
        cfg.roleNonTrash = ""
        cfg.roleTopItems = ""
        cfg.roleTrash = ""
        cfg.roleLegendary = ""
        cfg.roleStaff = ""
        cfg.roleKick = ""
        cfg.roleBanKick = ""
        cfg.threadTopItems = ""
        cfg.threadFavGems = ""
        cfg.threadNonTrash = ""
        cfg.threadBoxes = ""
        cfg.threadTrash = ""
        cfg.threadLegendary = ""
        cfg.threadStaff = ""
        cfg.threadPlayerSpy = ""
        cfg.threadKick = ""
        cfg.threadWebhookUrl = ""
        cfg.coreEnabled = true
        XMAS_TEMP_FAV.gems = false
        XMAS_TEMP_FAV.rings = false
        cfg.lang = "en"
        LOC.lang = "en"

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
        syncReset("ShowWorld", false)
        syncReset("WorldOnlyFav", false)
        syncReset("MapInfo", false)
        syncReset("MapPlayers", false)
        syncReset("ShowCash", true)
        syncReset("SortDistance", true)
        syncReset("PickupFilter", "")
        syncReset("FarmMaster", false)
        syncReset("SeparateServers", false)
        syncReset("BlockFarmOnFriends", true)
        syncReset("AutoFav", false)
        syncReset("AutoFavTeleport", true)
        syncReset("IndependentFavorites", true)
        syncReset("AutoStoreGems", true)
        syncReset("AutoGemCabinet", true)
        syncReset("FarmBank", true)
        syncReset("FarmJewelry", true)
        syncReset("FarmSafe", true)
        syncReset("FarmCash", true)
        syncReset("FarmTreasureMap", true)
        syncReset("AutoUseBoxes", false)
        syncReset("HopBank", true)
        syncReset("HopSafe", true)
        syncReset("HopMoney", true)
        syncReset("HopFavorites", false)
        syncReset("MaxDist", 250)
        syncReset("FavInterval", 1)
        syncReset("MinCash", 500)
        syncReset("FarmHP", 50)
        syncReset("HopFavSec", 13)
        syncReset("HopChristmas", false)
        syncReset("HopChristmasSec", 20)
        syncReset("HopMinAway", 10)
        syncReset("HopRetry", 20)
        syncReset("SpyPlayers", "")
        syncReset("SpyInterval", 10)
        syncReset("SpyWebhook", true)
        syncReset("AutoAirdrop", false)
        syncReset("AutoSellDealer", false)
        syncReset("AutoCases", false)
        syncReset("AutoCasesReserve", 30000)
        syncReset("AutoCasesPick", FS.caseLabelsFromPick({ Series4Heavy = true }))
        if Window.ApplyAutoCasesVisibility then Window.ApplyAutoCasesVisibility(false) end
        syncReset("ChristmasMode", false)
        syncReset("MinGingerbread", 100)
        syncReset("ExitOnStaff", false)
        syncReset("StaffServerHop", false)
        syncReset("StealthMode", true)
        syncReset("JumpEnabled", true)
        syncReset("LowResource", false)
        syncReset("ThreadTopItems", "")
        syncReset("ThreadFavGems", "")
        syncReset("ThreadNonTrash", "")
        syncReset("ThreadBoxes", "")
        syncReset("ThreadTrash", "")
        syncReset("ThreadLegendary", "")
        syncReset("ThreadStaff", "")
        syncReset("ThreadPlayerSpy", "")
        syncReset("ThreadKick", "")
        syncReset("RoleTopItems", "")
        syncReset("RoleFavGems", "")
        syncReset("RoleNonTrash", "")
        syncReset("RoleBoxes", "")
        syncReset("RoleTrash", "")
        syncReset("RoleLegendary", "")
        syncReset("RoleStaff", "")
        syncReset("RoleKick", "")
        syncReset("RoleBanKick", "")
        syncReset("ThreadWebhookUrl", "")
        syncReset("CoreEnabled", true)
        syncReset("Language", "English")
        do
            local mg = Options and Options.MinGingerbread
            if mg and mg.SetVisible then
                pcall(function() mg:SetVisible(false) end)
            end
            local sh = Options and Options.StaffServerHop
            if sh and sh.SetVisible then
                pcall(function() sh:SetVisible(false) end)
            end
        end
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
        syncLoad("WorldOnlyFav", cfg.worldOnlyFav == true)
        syncLoad("MapInfo", cfg.mapInfo == true)
        syncLoad("MapPlayers", cfg.mapPlayers == true)
        syncLoad("ShowCash", cfg.cash)
        syncLoad("SortDistance", cfg.sort)
        syncLoad("PickupFilter", cfg.filter or "")
        syncLoad("AutoFav", cfg.autoFav == true)
        syncLoad("AutoFavTeleport", cfg.autoTeleport)
        syncLoad("IndependentFavorites", cfg.independentFavorites)
        syncLoad("AutoStoreGems", cfg.autoStoreGems)
        syncLoad("AutoGemCabinet", cfg.autoGemCabinet ~= false)
        syncLoad("FarmBank", cfg.farmBank)
        syncLoad("FarmJewelry", cfg.farmJewelry)
        syncLoad("FarmSafe", cfg.farmSafe)
        syncLoad("FarmCash", cfg.farmCash)
        syncLoad("FarmTreasureMap", cfg.farmTreasureMap)
        syncLoad("AutoUseBoxes", cfg.autoUseBoxes)
        syncLoad("SeparateServers", cfg.separateServers == true)
        syncLoad("BlockFarmOnFriends", cfg.blockFarmOnFriends ~= false)
        syncLoad("HopBank", cfg.farmBank)
        syncLoad("HopSafe", cfg.farmSafe)
        syncLoad("HopMoney", cfg.farmCash)
        syncLoad("HopFavorites", cfg.autoFav == true)
        syncLoad("MaxDist", cfg.maxDist)
        syncLoad("FavInterval", cfg.interval)
        syncLoad("MinCash", cfg.minCash)
        syncLoad("FarmHP", cfg.hpThreshold)
        syncLoad("HopFavSec", cfg.hopFavSec)
        syncLoad("HopChristmas", cfg.christmasMode)
        syncLoad("HopChristmasSec", cfg.hopChristmasSec)
        syncLoad("HopMinAway", cfg.hopMinAway)
        syncLoad("HopRetry", cfg.hopRetry)
        syncLoad("SpyPlayers", cfg.spyPlayers)
        syncLoad("SpyInterval", cfg.spyInterval)
        syncLoad("SpyWebhook", cfg.spyWebhook)
        syncLoad("AutoAirdrop", cfg.autoAirdrop == true)
        syncLoad("AutoSellDealer", cfg.autoSellDealer == true)
        syncLoad("AutoCases", cfg.autoCases == true)
        syncLoad("AutoCasesReserve", tonumber(cfg.autoCasesReserve) or 30000)
        syncLoad("AutoCasesPick", FS.caseLabelsFromPick(cfg.autoCasesPick))
        if Window.ApplyAutoCasesVisibility then Window.ApplyAutoCasesVisibility(cfg.autoCases == true) end
        syncLoad("ChristmasMode", cfg.christmasMode)
        syncLoad("MinGingerbread", cfg.minGingerbread)
        syncLoad("ExitOnStaff", cfg.exitOnStaff)
        syncLoad("StaffServerHop", cfg.staffServerHop == true)
        syncLoad("StealthMode", cfg.stealthMode)
        syncLoad("JumpEnabled", cfg.jumpEnabled ~= false)
        syncLoad("LowResource", cfg.lowResource == true)
        if FS.lowResource then
            FS.lowResource.apply(cfg.lowResource == true)
        end
        syncLoad("ThreadTopItems", cfg.threadTopItems)
        syncLoad("ThreadFavGems", cfg.threadFavGems)
        syncLoad("ThreadNonTrash", cfg.threadNonTrash)
        syncLoad("ThreadBoxes", cfg.threadBoxes)
        syncLoad("ThreadTrash", cfg.threadTrash)
        syncLoad("ThreadLegendary", cfg.threadLegendary)
        syncLoad("ThreadStaff", cfg.threadStaff)
        syncLoad("ThreadPlayerSpy", cfg.threadPlayerSpy)
        syncLoad("ThreadKick", cfg.threadKick)
        syncLoad("RoleTopItems", cfg.roleTopItems)
        syncLoad("RoleFavGems", cfg.roleFavGems)
        syncLoad("RoleNonTrash", cfg.roleNonTrash)
        syncLoad("RoleBoxes", cfg.roleBoxes)
        syncLoad("RoleTrash", cfg.roleTrash)
        syncLoad("RoleLegendary", cfg.roleLegendary)
        syncLoad("RoleStaff", cfg.roleStaff)
        syncLoad("RoleKick", cfg.roleKick)
        syncLoad("RoleBanKick", cfg.roleBanKick)
        syncLoad("ThreadWebhookUrl", cfg.threadWebhookUrl)
        syncLoad("CoreEnabled", cfg.coreEnabled)
        syncLoad("WebhookEnabled", cfg.webhook)
        do
            local mg = Options and Options.MinGingerbread
            if mg and mg.SetVisible then
                pcall(function() mg:SetVisible(cfg.christmasMode == true) end)
            end
            local sh = Options and Options.StaffServerHop
            if sh and sh.SetVisible then
                pcall(function() sh:SetVisible(cfg.exitOnStaff == true) end)
            end
        end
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
    syncOpt("ShowWorld", src.world == true)
    syncOpt("WorldOnlyFav", src.worldOnlyFav == true)
    syncOpt("MapInfo", src.mapInfo == true)
    syncOpt("MapPlayers", src.mapPlayers == true)
    syncOpt("ShowCash", src.cash)
    syncOpt("SortDistance", src.sort)
    syncOpt("PickupFilter", src.filter or "")
    syncOpt("AutoFav", src.autoFav == true)
    syncOpt("AutoFavTeleport", src.autoTeleport)
    syncOpt("IndependentFavorites", src.independentFavorites)
    syncOpt("AutoStoreGems", src.autoStoreGems)
    syncOpt("AutoGemCabinet", src.autoGemCabinet ~= false)
    syncOpt("FarmBank", src.farmBank)
    syncOpt("FarmJewelry", src.farmJewelry)
    syncOpt("FarmSafe", src.farmSafe)
    syncOpt("FarmCash", src.farmCash)
    syncOpt("FarmTreasureMap", src.farmTreasureMap)
    syncOpt("AutoUseBoxes", src.autoUseBoxes)
    syncOpt("SeparateServers", src.separateServers == true)
    syncOpt("BlockFarmOnFriends", src.blockFarmOnFriends ~= false)
    syncOpt("HopBank", src.farmBank)
    syncOpt("HopSafe", src.farmSafe)
    syncOpt("HopMoney", src.farmCash)
    syncOpt("HopFavorites", src.autoFav == true)
    syncOpt("MaxDist", src.maxDist)
    syncOpt("FavInterval", src.interval)
    syncOpt("MinCash", src.minCash)
    syncOpt("FarmHP", src.hpThreshold)
    syncOpt("HopFavSec", src.hopFavSec)
    syncOpt("HopChristmas", src.christmasMode)
    syncOpt("HopChristmasSec", src.hopChristmasSec)
    syncOpt("HopMinAway", src.hopMinAway)
    syncOpt("HopRetry", src.hopRetry)
    syncOpt("SpyPlayers", src.spyPlayers)
    syncOpt("SpyInterval", src.spyInterval)
    syncOpt("SpyWebhook", src.spyWebhook)
    syncOpt("AutoAirdrop", src.autoAirdrop == true)
    syncOpt("AutoSellDealer", src.autoSellDealer == true)
    syncOpt("AutoCases", src.autoCases == true)
    syncOpt("AutoCasesReserve", tonumber(src.autoCasesReserve) or 30000)
    syncOpt("AutoCasesPick", FS.caseLabelsFromPick(src.autoCasesPick))
    if Window.ApplyAutoCasesVisibility then Window.ApplyAutoCasesVisibility(src.autoCases == true) end
    syncOpt("ChristmasMode", src.christmasMode)
    syncOpt("MinGingerbread", src.minGingerbread)
    syncOpt("CoreEnabled", src.coreEnabled)
    syncOpt("ExitOnStaff", src.exitOnStaff)
    syncOpt("StaffServerHop", src.staffServerHop == true)
    syncOpt("StealthMode", src.stealthMode)
    syncOpt("JumpEnabled", src.jumpEnabled ~= false)
    syncOpt("LowResource", src.lowResource == true)
    syncOpt("ThreadTopItems", src.threadTopItems)
    syncOpt("ThreadFavGems", src.threadFavGems)
    syncOpt("ThreadNonTrash", src.threadNonTrash)
    syncOpt("ThreadBoxes", src.threadBoxes)
    syncOpt("ThreadTrash", src.threadTrash)
    syncOpt("ThreadLegendary", src.threadLegendary)
    syncOpt("ThreadStaff", src.threadStaff)
    syncOpt("ThreadPlayerSpy", src.threadPlayerSpy)
    syncOpt("ThreadKick", src.threadKick)
    syncOpt("RoleTopItems", src.roleTopItems)
    syncOpt("RoleFavGems", src.roleFavGems)
    syncOpt("RoleNonTrash", src.roleNonTrash)
    syncOpt("RoleBoxes", src.roleBoxes)
    syncOpt("RoleTrash", src.roleTrash)
    syncOpt("RoleLegendary", src.roleLegendary)
    syncOpt("RoleStaff", src.roleStaff)
    syncOpt("RoleKick", src.roleKick)
    syncOpt("RoleBanKick", src.roleBanKick)
    syncOpt("ThreadWebhookUrl", src.threadWebhookUrl)
    syncOpt("WebhookEnabled", src.webhook)
    do
        local mg = Options and Options.MinGingerbread
        if mg and mg.SetVisible then
            pcall(function() mg:SetVisible(src.christmasMode == true) end)
        end
        local sh = Options and Options.StaffServerHop
        if sh and sh.SetVisible then
            pcall(function() sh:SetVisible(src.exitOnStaff == true) end)
        end
    end
    syncOpt("WebhookUrl", src.webhookUrl)
    syncOpt("NotifySecret", src.notifySecret)
    syncOpt("Language", (src.lang == "en") and "English" or "Русский")
end

---------------------------------------------------------------------------
-- цикл обновления
---------------------------------------------------------------------------

FS.setupMapInfo()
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

-- Флаг автозапуска автофарма:
--   getgenv().LeanHubAutoFarm = true  (или _G.LeanHubAutoFarm = true)
--   либо loadstring(game:HttpGet(...))("autofarm")
do
    local flag = getgenv().LeanHubAutoFarm
    if flag == nil then flag = rawget(_G, "LeanHubAutoFarm") end
    local arg1 = ...
    if flag == nil and (arg1 == "autofarm" or arg1 == "farm" or arg1 == "LeanHubAutoFarm" or arg1 == true) then
        flag = true
    end
    if flag == true or flag == 1 or flag == "1" or flag == "true" then
        cfg.farm = true
        cfg.autoFav = true
        if Options and Options.FarmMaster and Options.FarmMaster.SetValue then
            pcall(function() Options.FarmMaster:SetValue(true) end)
        end
        if Options and Options.AutoFav and Options.AutoFav.SetValue then
            pcall(function() Options.AutoFav:SetValue(true) end)
        end
        print("[LeanHub] AutoFarm запущен по флагу LeanHubAutoFarm")
        if FS.dbg then
            pcall(FS.dbg, "FLAG", "autofarm start", "arg=", tostring(arg1))
        end
    end
end

---------------------------------------------------------------------------
-- Реестр серверов (workspace): клиенты LeanHub с включённым AutoFarm
-- пишут свой jobId в ohio_bot_<UserId>.json и расходятся по разным серверам.
-- Если на сервере несколько наших клиентов, остаётся тот, кто раньше зашёл
-- (при равном времени — меньший UserId), остальные уходят на свободный сервер.
-- Перед телепортом целевой jobId резервируется в targetJobId.
---------------------------------------------------------------------------
do
    task.spawn(function()
        if getgenv().__OhioFarmEpoch ~= MY_EPOCH then return end
        local REG_PREFIX = "ohio_bot_"
        local REG_SUFFIX = ".json"
        local REG_HEARTBEAT = 4
        local REG_TTL = 30
        local REG_TICK = 1.5
        local PlayersSvc = Players
        local myId = tonumber(LP.UserId) or 0
        local myName = tostring(LP.Name or "")
        local myPlace = game.PlaceId
        local regFile = REG_PREFIX .. tostring(myId) .. REG_SUFFIX
        local HttpService = game:GetService("HttpService")
        local TeleportService = game:GetService("TeleportService")
        local nowClock = os.clock
        local nowTime = os.time
        local myJobSince = nowTime()
        local lastWritten = 0
        local hopCooldownUntil = 0
        local loggedStayJob = nil
        local hopping = false

        local function dbgLog(msg, ...)
            print("[LeanHub] [REG] " .. tostring(msg))
            if FS.dbg then
                pcall(FS.dbg, "REG", msg, ...)
            end
        end

        -- при перезапуске скрипта на том же сервере сохраняем время входа на сервер
        pcall(function()
            if not isfile(regFile) then return end
            local d = HttpService:JSONDecode(readfile(regFile))
            if type(d) ~= "table" or tonumber(d.userId) ~= myId then return end
            if tonumber(d.placeId) ~= myPlace then return end
            local age = nowTime() - (tonumber(d.updatedAt) or 0)
            if age < 0 or age > REG_TTL then return end
            if tostring(d.jobId or "") ~= tostring(game.JobId or "") then return end
            local since = tonumber(d.jobSince)
            if since then myJobSince = since end
        end)

        local function isAlive()
            return not stopped and getgenv().__OhioFarmEpoch == MY_EPOCH
        end

        local function isActiveConfig()
            return cfg.separateServers == true and cfg.farm == true
                and not hopMode and not spyMode and not HEADLESS
                and not Fluent.Unloaded
                and not (FS.isFarmBlockedByFriends and FS.isFarmBlockedByFriends())
                and not (FS.isFriendsCheckPending and FS.isFriendsCheckPending())
        end

        local function writeReg(jobIdVal, targetVal, stateVal)
            local ok, enc = pcall(function()
                return HttpService:JSONEncode({
                    userId = myId,
                    name = myName,
                    placeId = myPlace,
                    jobId = tostring(jobIdVal or ""),
                    targetJobId = tostring(targetVal or ""),
                    state = tostring(stateVal or "active"),
                    jobSince = myJobSince,
                    epoch = MY_EPOCH,
                    active = true,
                    updatedAt = nowTime(),
                })
            end)
            if ok and type(enc) == "string" then
                local okw = pcall(writefile, regFile, enc)
                if okw then
                    lastWritten = nowClock()
                    return true
                end
            end
            return false
        end

        local function clearReg(onlyEpoch)
            pcall(function()
                if not isfile(regFile) then return end
                local ok, d = pcall(function()
                    return HttpService:JSONDecode(readfile(regFile))
                end)
                if ok and type(d) == "table" then
                    if tonumber(d.userId) ~= myId then return end
                    if onlyEpoch and tonumber(d.epoch) ~= MY_EPOCH then return end
                    delfile(regFile)
                end
            end)
        end

        local function readPeers()
            local out = {}
            local okList, files = pcall(listfiles, "")
            if not okList or type(files) ~= "table" then return out end
            local now = nowTime()
            local seen = {}
            for _, entry in ipairs(files) do
                local path = tostring(entry)
                local base = path:match("([^/\\]+)$") or path
                if base ~= regFile and not seen[base]
                    and base:sub(1, #REG_PREFIX) == REG_PREFIX
                    and base:sub(-#REG_SUFFIX) == REG_SUFFIX then
                    seen[base] = true
                    local isAFile = false
                    pcall(function() isAFile = isfile(base) end)
                    if isAFile then
                        local okr, txt = pcall(readfile, base)
                        if okr and type(txt) == "string" and txt ~= "" then
                            local okj, d = pcall(function()
                                return HttpService:JSONDecode(txt)
                            end)
                            if okj and type(d) == "table" then
                                local uid = tonumber(d.userId)
                                    or tonumber(base:sub(#REG_PREFIX + 1, #base - #REG_SUFFIX))
                                local upd = tonumber(d.updatedAt) or 0
                                local age = now - upd
                                local place = tonumber(d.placeId)
                                if uid and uid ~= myId and age >= -5 and age <= REG_TTL
                                    and (place == nil or place == myPlace)
                                    and d.active ~= false then
                                    d.userId = uid
                                    d.updatedAt = upd
                                    d.jobId = tostring(d.jobId or "")
                                    d.targetJobId = tostring(d.targetJobId or "")
                                    d.jobSince = tonumber(d.jobSince) or upd
                                    out[#out + 1] = d
                                end
                            end
                        end
                    end
                end
            end
            return out
        end

        local function playerHere(uid)
            if not uid then return false end
            local ok, plr = pcall(function()
                return PlayersSvc:GetPlayerByUserId(uid)
            end)
            return ok and plr ~= nil
        end

        local function ranksBeforeMe(p)
            local ps = tonumber(p.jobSince) or tonumber(p.updatedAt) or 0
            if ps < myJobSince then return true end
            if ps > myJobSince then return false end
            return (tonumber(p.userId) or 0) < myId
        end

        local function sameJobPeers(peers, job)
            local list = {}
            if job == "" then return list end
            for _, p in ipairs(peers) do
                if p.jobId == job and playerHere(p.userId) then
                    list[#list + 1] = p
                end
            end
            return list
        end

        local function pickFreeServer(peers, exclude)
            local taken = {}
            local cur = tostring(game.JobId or "")
            if cur ~= "" then taken[cur] = true end
            for _, p in ipairs(peers) do
                if p.jobId ~= "" then taken[p.jobId] = true end
                if p.targetJobId ~= "" then taken[p.targetJobId] = true end
            end
            local clk = nowClock()
            for id, until_ in pairs(exclude) do
                if clk < until_ then taken[id] = true end
            end
            for id, until_ in pairs(hopBlacklist) do
                if clk < until_ then taken[id] = true end
            end
            local ok, cands = pcall(fetchHopCandidates)
            if not ok or type(cands) ~= "table" then return nil, 0 end
            local free = {}
            for _, id in ipairs(cands) do
                if type(id) == "string" and id ~= "" and not taken[id] then
                    free[#free + 1] = id
                end
            end
            if #free == 0 then return nil, #cands end
            return free[math.random(1, #free)], #cands
        end

        local function clearTeleportQueue()
            pcall(function()
                if type(clear_teleport_queue) == "function" then clear_teleport_queue() end
            end)
            pcall(function()
                if type(clearqueueonteleport) == "function" then clearqueueonteleport() end
            end)
            pcall(function()
                if type(clearteleportqueue) == "function" then clearteleportqueue() end
            end)
            pcall(function()
                if type(cleartpqueue) == "function" then cleartpqueue() end
            end)
        end

        -- raw main у GitHub кешируется на 5 минут, поэтому берём актуальный
        -- commit SHA через API и качаем файл по закреплённой ссылке
        local RELOAD_URL_FILE = "ohio_script_url.txt"
        local function resolveReloadUrl()
            local ts = tostring(nowTime())
            local okApi, body = pcall(function()
                return game:HttpGet("https://api.github.com/repos/BapeHik721/scripts/git/ref/heads/main?t=" .. ts)
            end)
            if okApi and type(body) == "string" and body ~= "" then
                local okj, data = pcall(function()
                    return HttpService:JSONDecode(body)
                end)
                local sha = okj and type(data) == "table" and type(data.object) == "table"
                    and data.object.sha or nil
                if type(sha) == "string" and sha:match("^[0-9a-fA-F]+$") then
                    local url = "https://raw.githubusercontent.com/BapeHik721/scripts/"
                        .. sha .. "/leanhub%20beta.luau"
                    pcall(writefile, RELOAD_URL_FILE, url)
                    return url
                end
            end
            local okCache, cached = pcall(readfile, RELOAD_URL_FILE)
            if okCache and type(cached) == "string" then
                cached = cached:match("^%s*(.-)%s*$") or ""
                if cached:match("^https://raw%.githubusercontent%.com/BapeHik721/scripts/") then
                    return cached
                end
            end
            return OHIO_LOADSTRING_URL .. "?t=" .. ts
        end

        local function queueReload(autoFarm)
            -- В ServerHop-режиме сохраняем __OhioServerHopConfig, иначе после
            -- staff-hop/коллизии аккаунт запустится как обычный AutoFarm.
            if hopMode and type(FS.buildHopLoader) == "function" then
                local okB, hopText = pcall(FS.buildHopLoader)
                if okB and type(hopText) == "string" and hopText ~= "" then
                    clearTeleportQueue()
                    if queueLoadstringOnTeleport(hopText) then
                        return true
                    end
                end
            end
            local url = resolveReloadUrl()
            local head = "getgenv().LeanHubAutoFarm = true\n"
            if autoFarm == false then
                head = "getgenv().LeanHubAutoFarm = nil\nrawset(_G, \"LeanHubAutoFarm\", nil)\n"
            end
            local text = head .. "loadstring(game:HttpGet("
                .. string.format("%q", url) .. "))()"
            clearTeleportQueue()
            return queueLoadstringOnTeleport(text)
        end

        local function keepAliveWait(seconds, jobIdVal, targetVal, stateVal)
            local deadline = nowClock() + seconds
            while nowClock() < deadline do
                if not isAlive() then return false end
                if not isActiveConfig() then return false end
                if nowClock() - lastWritten >= REG_HEARTBEAT then
                    writeReg(jobIdVal, targetVal, stateVal)
                end
                task.wait(0.25)
            end
            return true
        end

        local function hopAway(why, job)
            hopping = true
            local myJob = job
            writeReg("", "", "leaving")
            local whyName = why and tostring(why.name) or "?"
            local whyId = why and tostring(why.userId) or "?"
            dbgLog("collision job=" .. tostring(myJob) .. " staying=" .. whyName .. "(" .. whyId .. ") -> leaving")

            local loadDeadline = nowClock() + 20
            while not game:IsLoaded() and nowClock() < loadDeadline do
                if not isAlive() then hopping = false; return end
                if not isActiveConfig() then clearReg(false); hopping = false; return end
                if nowClock() - lastWritten >= REG_HEARTBEAT then
                    writeReg("", "", "leaving")
                end
                task.wait(0.25)
            end

            local exclude = {}
            for attempt = 1, 6 do
                if not isAlive() then hopping = false; return end
                if not isActiveConfig() then clearReg(false); hopping = false; return end

                -- если конкурент исчез (краш/вышел), остаёмся на своём сервере
                local fresh = readPeers()
                local conflict = false
                for _, p in ipairs(sameJobPeers(fresh, myJob)) do
                    if ranksBeforeMe(p) then conflict = true; break end
                end
                if not conflict then
                    writeReg(myJob, "", "active")
                    dbgLog("collision resolved -> stay job=" .. tostring(myJob))
                    hopping = false
                    return
                end

                local target, total = pickFreeServer(fresh, exclude)
                if not target then
                    writeReg("", "", "leaving")
                    dbgLog("no free server candidates=" .. tostring(total) .. " retry")
                    if not keepAliveWait(4, "", "", "leaving") then
                        if isAlive() and not isActiveConfig() then clearReg(false) end
                        hopping = false
                        return
                    end
                else
                    writeReg("", target, "claim")
                    if not keepAliveWait(0.7 + math.random() * 0.5, "", target, "claim") then
                        if isAlive() and not isActiveConfig() then clearReg(false) end
                        hopping = false
                        return
                    end
                    local after = readPeers()
                    local lostReason = nil
                    for _, p in ipairs(after) do
                        if p.jobId == target then
                            lostReason = "occupied by " .. tostring(p.name)
                            break
                        end
                        if p.targetJobId == target and (tonumber(p.userId) or 0) < myId then
                            lostReason = "claimed by " .. tostring(p.name)
                            break
                        end
                    end
                    if lostReason then
                        exclude[target] = nowClock() + 300
                        writeReg("", "", "leaving")
                        dbgLog("reservation lost target=" .. target .. " (" .. lostReason .. ") retry")
                        if not keepAliveWait(0.5, "", "", "leaving") then
                            if isAlive() and not isActiveConfig() then clearReg(false) end
                            hopping = false
                            return
                        end
                    else
                        local queued = queueReload()
                        if not queued then
                            clearTeleportQueue()
                            writeReg(myJob, "", "active")
                            hopCooldownUntil = nowClock() + 30
                            dbgLog("queue_on_teleport unavailable -> stay job=" .. tostring(myJob))
                            hopping = false
                            return
                        end
                        writeReg("", target, "hop")
                        local original = tostring(game.JobId or "")
                        local tpFailed, tpFailMsg = false, nil
                        local tpConn = nil
                        pcall(function()
                            tpConn = TeleportService.TeleportInitFailed:Connect(function(plr, result, err)
                                if plr == LP then
                                    tpFailed = true
                                    tpFailMsg = tostring(result) .. " " .. tostring(err)
                                end
                            end)
                        end)
                        local okTp, errTp = pcall(function()
                            TeleportService:TeleportToPlaceInstance(game.PlaceId, target, LP)
                        end)
                        if okTp then
                            dbgLog("hop job=" .. tostring(original) .. " -> " .. target
                                .. " attempt=" .. tostring(attempt))
                            local deadline = nowClock() + 40
                            while nowClock() < deadline do
                                if not isAlive() then
                                    pcall(function() if tpConn then tpConn:Disconnect() end end)
                                    hopping = false
                                    return
                                end
                                if tostring(game.JobId or "") ~= original then
                                    pcall(function() if tpConn then tpConn:Disconnect() end end)
                                    hopping = false
                                    return
                                end
                                if tpFailed then break end
                                if nowClock() - lastWritten >= REG_HEARTBEAT then
                                    writeReg("", target, "hop")
                                end
                                task.wait(0.25)
                            end
                            pcall(function() if tpConn then tpConn:Disconnect() end end)
                            exclude[target] = nowClock() + 300
                            hopBlacklist[target] = nowClock() + 300
                            if tpFailed then
                                -- телепорт точно не начался: старый queue убираем
                                clearTeleportQueue()
                            end
                            -- при таймауте queue не чистим: телепорт мог ещё идти,
                            -- следующая попытка сама перезапишет очередь
                            writeReg("", "", "leaving")
                            if tpFailed then
                                dbgLog("hop init failed target=" .. target .. " " .. tostring(tpFailMsg))
                            else
                                dbgLog("hop timeout target=" .. target .. " retry")
                            end
                            if not keepAliveWait(1.5, "", "", "leaving") then
                                if isAlive() and not isActiveConfig() then clearReg(false) end
                                hopping = false
                                return
                            end
                        else
                            pcall(function() if tpConn then tpConn:Disconnect() end end)
                            exclude[target] = nowClock() + 300
                            hopBlacklist[target] = nowClock() + 300
                            clearTeleportQueue()
                            writeReg("", "", "leaving")
                            dbgLog("hop error target=" .. target .. " err=" .. tostring(errTp))
                            if not keepAliveWait(1.5, "", "", "leaving") then
                                if isAlive() and not isActiveConfig() then clearReg(false) end
                                hopping = false
                                return
                            end
                        end
                    end
                end
            end

            local cur = tostring(game.JobId or "")
            clearTeleportQueue()
            writeReg(cur, "", "active")
            hopCooldownUntil = nowClock() + 15
            hopping = false
            dbgLog("hop failed after retries -> stay job=" .. cur)
        end

        if getgenv().__OhioFarmEpoch ~= MY_EPOCH then return end
        -- ServerHop при встрече со стаффом (галочка «ServerHop вместо выхода»).
        -- Возвращает true, если телепорт запущен/состоялся; false — если уйти не вышло.
        FS.staffHopEpoch = MY_EPOCH
        FS.staffHop = function(staffPlr, staffRole)
            local autoFarm = cfg.farm == true
            local waitUntil = nowClock() + 5
            while hopping and isAlive() and nowClock() < waitUntil do
                task.wait(0.1)
            end
            if not isAlive() then return false, "stale" end
            if hopping then return false end
            hopping = true
            FS.staffHopActive = true
            -- Если стафф попался в момент загрузки/телепорта — дожидаемся,
            -- пока игра прогрузится, прежде чем звать TeleportToPlaceInstance.
            local loadDeadline = nowClock() + 20
            while isAlive() and not game:IsLoaded() and nowClock() < loadDeadline do
                task.wait(0.25)
            end
            if not isAlive() then
                FS.staffHopActive = false
                hopping = false
                return false, "stale"
            end
            local myJob = tostring(game.JobId or "")
            local regActive = isActiveConfig()
            if regActive then writeReg("", "", "staffhop") end
            -- Общий реестр ohio_bot_<UserId>.json (его же пишет ServerHop).
            -- Резервируем целевой сервер и перепроверяем через паузу, как в ServerHop:
            -- при одновременной заявке побеждает меньший UserId, остальные берут другой.
            writeHopClaim("", "")
            local exclude = {}
            local staffName = staffPlr and tostring(staffPlr.Name) or "?"
            for attempt = 1, 4 do
                if not isAlive() then
                    FS.staffHopActive = false
                    hopping = false
                    return true
                end
                local peers = readPeers()
                local target = pickFreeServer(peers, exclude)
                if target then
                    writeHopClaim("", target)
                    local reserveDeadline = nowClock() + 0.7 + math.random() * 0.35
                    while nowClock() < reserveDeadline do
                        if not isAlive() then
                            FS.staffHopActive = false
                            hopping = false
                            return true
                        end
                        task.wait(0.05)
                    end
                    local busy, claims = readHopPeerState()
                    local rival = claims[target]
                    if busy[target] or (rival and rival < myId) then
                        exclude[target] = nowClock() + 300
                        hopBlacklist[target] = nowClock() + 300
                        writeHopClaim("", "")
                        dbgLog("staff-hop reservation lost target=" .. target
                            .. (rival and (" rival=" .. tostring(rival)) or " busy"))
                        task.wait(0.2)
                    else
                        local queued = queueReload(autoFarm)
                        if queued then
                            local original = tostring(game.JobId or "")
                            local tpFailed, tpFailMsg = false, nil
                            local tpConn = nil
                            pcall(function()
                                tpConn = TeleportService.TeleportInitFailed:Connect(function(plr, result, err)
                                    if plr == LP then
                                        tpFailed = true
                                        tpFailMsg = tostring(result) .. " " .. tostring(err)
                                    end
                                end)
                            end)
                            local okTp, errTp = pcall(function()
                                TeleportService:TeleportToPlaceInstance(game.PlaceId, target, LP)
                            end)
                            if okTp then
                                dbgLog("staff-hop -> " .. target .. " attempt=" .. tostring(attempt)
                                    .. " staff=" .. staffName .. " autoFarm=" .. tostring(autoFarm))
                                local deadline = nowClock() + 15
                                local lastKeep = nowClock()
                                while nowClock() < deadline do
                                    if not isAlive() then
                                        pcall(function() if tpConn then tpConn:Disconnect() end end)
                                        FS.staffHopActive = false
                                        hopping = false
                                        return true
                                    end
                                    if tostring(game.JobId or "") ~= original then
                                        pcall(function() if tpConn then tpConn:Disconnect() end end)
                                        FS.staffHopActive = false
                                        hopping = false
                                        return true
                                    end
                                    if tpFailed then break end
                                    if nowClock() - lastKeep >= REG_HEARTBEAT then
                                        lastKeep = nowClock()
                                        writeHopClaim("", target)
                                        if regActive then writeReg("", target, "staffhop") end
                                    end
                                    task.wait(0.25)
                                end
                                pcall(function() if tpConn then tpConn:Disconnect() end end)
                                exclude[target] = nowClock() + 300
                                hopBlacklist[target] = nowClock() + 300
                                if tpFailed then
                                    clearTeleportQueue()
                                    dbgLog("staff-hop init failed target=" .. target .. " " .. tostring(tpFailMsg))
                                else
                                    dbgLog("staff-hop timeout target=" .. target .. " retry")
                                end
                                writeHopClaim("", "")
                                task.wait(0.3)
                            else
                                pcall(function() if tpConn then tpConn:Disconnect() end end)
                                exclude[target] = nowClock() + 300
                                hopBlacklist[target] = nowClock() + 300
                                clearTeleportQueue()
                                dbgLog("staff-hop error target=" .. target .. " err=" .. tostring(errTp))
                                writeHopClaim("", "")
                                task.wait(0.3)
                            end
                        else
                            clearTeleportQueue()
                            writeHopClaim("", "")
                            dbgLog("staff-hop: queue_on_teleport unavailable")
                            break
                        end
                    end
                else
                    dbgLog("staff-hop: no free server")
                    task.wait(0.5)
                end
            end
            if isAlive() then
                clearTeleportQueue()
                if regActive and isActiveConfig() then
                    writeReg(myJob, "", "active")
                else
                    writeHopClaim(myJob, "")
                end
            end
            FS.staffHopActive = false
            hopping = false
            return false
        end

        onCleanup(function()
            clearReg(true)
        end)

        local lastActive = nil
        while isAlive() do
            local active = isActiveConfig()
            if active then
                if lastActive ~= true then
                    lastActive = true
                    loggedStayJob = nil
                end
                if not hopping then
                    local job = tostring(game.JobId or "")
                    if job ~= "" then
                        if nowClock() - lastWritten >= REG_HEARTBEAT then
                            writeReg(job, "", "active")
                        end
                        local peers = readPeers()
                        local conflicts = sameJobPeers(peers, job)
                        local leave = false
                        local why = nil
                        for _, p in ipairs(conflicts) do
                            if ranksBeforeMe(p) then
                                leave = true
                                if not why or (tonumber(p.userId) or 0) < (tonumber(why.userId) or 0) then
                                    why = p
                                end
                            end
                        end
                        if leave then
                            if nowClock() >= hopCooldownUntil then
                                hopAway(why, job)
                            end
                        elseif #conflicts > 0 then
                            if loggedStayJob ~= job then
                                loggedStayJob = job
                                dbgLog("stay job=" .. job .. " peers=" .. tostring(#conflicts))
                            end
                        end
                    end
                end
            else
                if lastActive ~= false then
                    if not hopMode then clearReg(false) end
                    lastActive = false
                    loggedStayJob = nil
                end
            end
            task.wait(REG_TICK)
        end
        clearReg(true)
    end)
end

Fluent:Notify({
    Title = "LeanHub",
    Content = "Скрипт загружен. АвтоФарм — вкладка «АвтоФарм».",
    Duration = 5,
})

---------------------------------------------------------------------------
-- IxaHub Core (интегрировано из message.txt; без GUI и кейбиндов)
---------------------------------------------------------------------------

do
    -- чистим прошлый экземпляр ядра (если скрипт перезапускали в этом же клиенте)
    local oldCore = getgenv().olliE_Core
    if type(oldCore) == "table" and oldCore.gui ~= nil then
        if type(oldCore.Unload) == "function" then
            pcall(function() oldCore:Unload() end)
        end
        getgenv().olliE_Core = nil
    end

    local okCore, coreOrErr = pcall(function()
--!nocheck
-- IxaHub/core.lua | Luau, executor context. Load first, then any feature file.
-- Space: Roblox world, Y up, right-handed, studs. Screen: viewport pixels, IgnoreGuiInset.
-- Needs: hookmetamethod, getnamecallmethod, checkcaller.
-- Optional: newcclosure, setnamecallmethod, gethui, readfile/writefile/isfile.
-- Hyperion territory: executor use is an account risk, use an alt.

local genv = (type(getgenv) == "function" and getgenv()) or _G
if genv.olliE_Core then
	return genv.olliE_Core
end

local Core = {
	alive = true,
	HooksReady = false,
	connections = {},
	unloaders = {},
	refreshers = {},
	namecallHandlers = {},
	indexHandlers = {},
	listening = nil,
	dragSlider = nil,
}
genv.olliE_Core = Core

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait()
	LocalPlayer = Players.LocalPlayer
end

Core.Players = Players
Core.RunService = RunService
Core.UIS = UIS
Core.Workspace = Workspace
Core.LocalPlayer = LocalPlayer
Core.Mouse = LocalPlayer:GetMouse()

Core.Caps = {
	hook = type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" and type(checkcaller) == "function",
	setnamecall = type(setnamecallmethod) == "function",
	files = type(readfile) == "function" and type(writefile) == "function" and type(isfile) == "function",
	gethui = type(gethui) == "function",
}
Core.wrap = (type(newcclosure) == "function") and newcclosure or function(f)
	return f
end

-- grey-purple theme
Core.Theme = {
	bg = Color3.fromRGB(26, 24, 36),
	bar = Color3.fromRGB(38, 34, 52),
	row = Color3.fromRGB(44, 40, 60),
	text = Color3.fromRGB(232, 226, 248),
	dim = Color3.fromRGB(158, 150, 180),
	accent = Color3.fromRGB(168, 120, 255),
	off = Color3.fromRGB(72, 66, 96),
	good = Color3.fromRGB(150, 220, 175),
	bad = Color3.fromRGB(255, 110, 130),
}
local T = Core.Theme

function Core.Track(conn)
	table.insert(Core.connections, conn)
	return conn
end

function Core.OnUnload(fn)
	table.insert(Core.unloaders, fn)
end

function Core.IsFinite(n)
	return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

function Core.FiniteVec(v)
	return Core.IsFinite(v.X) and Core.IsFinite(v.Y) and Core.IsFinite(v.Z) and v.Magnitude < 1e6
end

local reported = {}
function Core.Report(tag, err)
	if reported[tag] then
		return
	end
	reported[tag] = true
	warn("[IxaHub] " .. tag .. ": " .. tostring(err))
end

function Core.Make(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Core.Text(parent, str, props)
	local base = {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = str or "",
	}
	for k, v in pairs(props or {}) do
		base[k] = v
	end
	return Core.Make("TextLabel", base, parent)
end

function Core.NewScreen(order)
	local sg = Instance.new("ScreenGui")
	sg.Name = HttpService:GenerateGUID(false)
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = order or 100
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local ok = pcall(function()
		sg.Parent = (Core.Caps.gethui and gethui()) or CoreGui
	end)
	if not ok or sg.Parent == nil then
		sg.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end
	return sg
end

-- config -------------------------------------------------------------------

Core.Config, Core.Defaults, Core.Limits, Core.Options = {}, {}, {}, {}

function Core.Define(key, default, opt)
	opt = opt or {}
	Core.Defaults[key] = default
	Core.Config[key] = default
	if opt.min then
		Core.Limits[key] = { opt.min, opt.max }
	end
	if opt.options then
		Core.Options[key] = opt.options
	end
end

local function sanitize(key, v)
	local d = Core.Defaults[key]
	if d == nil or type(v) ~= type(d) then
		return nil
	end
	if type(v) == "number" then
		if not Core.IsFinite(v) then
			return nil
		end
		local lim = Core.Limits[key]
		if lim then
			return math.clamp(math.floor(v + 0.5), lim[1], lim[2])
		end
		return v
	end
	local opts = Core.Options[key]
	if opts and not table.find(opts, v) then
		return nil
	end
	return v
end

function Core.Refresh()
	for _, fn in ipairs(Core.refreshers) do
		pcall(fn)
	end
end

local function fileFor(name)
	local clean = string.gsub(name or "", "[^%w_%-]", "")
	if clean == "" then
		clean = "default"
	end
	return "IxaHub_" .. clean .. ".json"
end

function Core.Save(name)
	if not Core.Caps.files then
		return false, "no file API in this executor"
	end
	local file = fileFor(name)
	local ok, err = pcall(writefile, file, HttpService:JSONEncode(Core.Config))
	if not ok then
		return false, tostring(err)
	end
	return true, "saved " .. file
end

function Core.Load(name)
	if not Core.Caps.files then
		return false, "no file API in this executor"
	end
	local file = fileFor(name)
	if not isfile(file) then
		return false, file .. " not found"
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(readfile(file))
	end)
	if not ok or type(decoded) ~= "table" then
		return false, "bad json in " .. file
	end
	local applied = 0
	for key in pairs(Core.Defaults) do
		local v = sanitize(key, decoded[key])
		if v ~= nil then
			Core.Config[key] = v
			applied += 1
		end
	end
	Core.Refresh()
	return true, string.format("%s: %d keys applied", file, applied)
end

-- hook dispatch and cast reading -------------------------------------------

function Core.OnNamecall(fn)
	table.insert(Core.namecallHandlers, fn)
end

function Core.OnIndex(fn)
	table.insert(Core.indexHandlers, fn)
end

Core.CAST = {
	Raycast = { origin = 1, dir = 2, params = 3 },
	Spherecast = { origin = 1, dir = 3, params = 4 },
	Blockcast = { origin = 1, dir = 3, params = 4, cframe = true },
}
local CAST = Core.CAST
local RAY_METHODS = { FindPartOnRay = true, FindPartOnRayWithIgnoreList = true, FindPartOnRayWithWhitelist = true }

function Core.ReadCast(self, method, args)
	if self ~= Workspace then
		return nil
	end
	local spec = CAST[method]
	if spec then
		local o = args[spec.origin]
		if spec.cframe and typeof(o) == "CFrame" then
			o = o.Position
		end
		local d = args[spec.dir]
		if typeof(o) == "Vector3" and typeof(d) == "Vector3" then
			return method, o, d
		end
		return nil
	end
	if RAY_METHODS[method] then
		local r = args[1]
		if typeof(r) == "Ray" then
			return "FindPartOnRay", r.Origin, r.Direction
		end
	end
	return nil
end

function Core.IsGunShot(cam, dir)
	if not cam or dir.Magnitude < 1 then
		return false
	end
	return dir.Unit:Dot(cam.CFrame.LookVector) >= math.cos(math.rad(Core.Config.ShotAngle))
end

function Core.InCone(origin, dir, pos, coneDeg)
	local to = pos - origin
	if to.Magnitude < 0.01 then
		return false
	end
	return dir.Unit:Dot(to.Unit) >= math.cos(math.rad(coneDeg))
end

function Core.Redirect(origin, aimPos, length)
	local delta = aimPos - origin
	if delta.Magnitude < 0.001 then
		return nil
	end
	return delta.Unit * length
end

-- channel probe -------------------------------------------------------------

Core.CHANNELS = { "Raycast", "Spherecast", "Blockcast", "FindPartOnRay", "ViewportPointToRay", "Mouse" }
local Probe = { state = "probing", best = nil, scores = {}, clicks = 0, need = 3, maxClicks = 8, events = {} }
Core.Probe = Probe

local function pushEvent(ch)
	local ev = Probe.events
	ev[#ev + 1] = { t = os.clock(), ch = ch }
	if #ev > 96 then
		table.remove(ev, 1)
	end
end

Core.OnNamecall(function(self, method, args)
	if Probe.state ~= "probing" then
		return
	end
	local cam = Workspace.CurrentCamera
	if self == cam and (method == "ViewportPointToRay" or method == "ScreenPointToRay") then
		pushEvent("ViewportPointToRay")
		return
	end
	local ch, _, dir = Core.ReadCast(self, method, args)
	if ch and Core.IsGunShot(cam, dir) then
		pushEvent(ch)
	end
end)

Core.OnIndex(function(self, key)
	if Probe.state == "probing" and self == Core.Mouse and (key == "Hit" or key == "Target") then
		pushEvent("Mouse")
	end
	return false
end)

local function decide(final)
	local best, top = nil, 0
	for _, ch in ipairs(Core.CHANNELS) do
		local s = Probe.scores[ch] or 0
		if s > top then
			best, top = ch, s
		end
	end
	if top >= Probe.need or (final and top >= 2) then
		Probe.best = best
		Probe.state = "locked"
		print(string.format("[IxaHub] hook locked: %s after %d clicks", best, Probe.clicks))
	elseif final then
		Probe.state = "failed"
		warn("[IxaHub] no hook confirmed in " .. Probe.clicks .. " clicks, set Hook channel by hand")
	end
end

local function onClick(tc)
	if Probe.state ~= "probing" then
		return
	end
	Probe.clicks += 1
	local seen = {}
	for _, ev in ipairs(Probe.events) do
		if ev.t >= tc - 0.1 and ev.t <= tc + 0.3 then
			seen[ev.ch] = true
		end
	end
	for ch in pairs(seen) do
		Probe.scores[ch] = (Probe.scores[ch] or 0) + 1
	end
	decide(Probe.clicks >= Probe.maxClicks)
end

Core.Track(UIS.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 and Probe.state == "probing" then
		task.delay(0.3, onClick, os.clock())
	end
end))

function Core.Reprobe()
	Probe.state = "probing"
	Probe.best = nil
	Probe.clicks = 0
	table.clear(Probe.scores)
	table.clear(Probe.events)
end

function Core.ActiveChannel()
	local o = Core.Config.ChannelOverride
	if o ~= "auto" then
		return o
	end
	return Probe.best
end

-- defaults for core keys ----------------------------------------------------

local chanOpts = { "auto" }
for _, ch in ipairs(Core.CHANNELS) do
	table.insert(chanOpts, ch)
end
Core.Define("Master", true)
Core.Define("ShotAngle", 10, { min = 1, max = 45 })
Core.Define("ChannelOverride", "auto", { options = chanOpts })
Core.Define("TargetPart", "Head", { options = { "Head", "Torso", "HumanoidRootPart", "Random" } })
Core.Define("TeamCheck", true)
Core.Define("AliveCheck", true)

-- hook install --------------------------------------------------------------

local oldNamecall, oldIndex
if Core.Caps.hook then
	local ok, err = pcall(function()
		-- >>> ADONIS BYPASS (безопасный аналог оригинального: filtergc + hookfunction) <<<
pcall(function()
	if type(filtergc) ~= "function" or type(hookfunction) ~= "function" then
		return
	end
	local hooked = setmetatable({}, { __mode = "k" })
	local function hookBypass(fn)
		if type(fn) == "function" and not hooked[fn] then
			hooked[fn] = true
			pcall(hookfunction, fn, function()
				return true
			end)
		end
	end
	local function runAdonisBypass()
		pcall(function()
			local tables = filtergc("table", { Keys = { "Detected", "RLocked" } }, false)
			if type(tables) == "table" then
				for _, obj in ipairs(tables) do
					if type(obj) == "table" then
						hookBypass(rawget(obj, "Detected"))
					end
				end
			end
		end)
		pcall(function()
			local tables = filtergc("table", { Keys = { "NamecallInstance" } }, false)
			if type(tables) == "table" then
				for _, obj in ipairs(tables) do
					if type(obj) == "table" then
						hookBypass(rawget(obj, "NamecallInstance"))
					end
				end
			end
		end)
	end
	runAdonisBypass()
	task.delay(5, runAdonisBypass)
end)
-- >>> END ADONIS BYPASS <<<

		oldNamecall = hookmetamethod(game, "__namecall", Core.wrap(function(self, ...)
			if checkcaller() or not Core.alive then
				return oldNamecall(self, ...)
			end
			local method = getnamecallmethod()
			local args = table.pack(...)
			for _, h in ipairs(Core.namecallHandlers) do
				local hok, res = pcall(h, self, method, args)
				if not hok then
					Core.Report("namecall handler", res)
				elseif type(res) == "string" then
					method = res
				end
			end
			if Core.Caps.setnamecall then
				setnamecallmethod(method)
			end
			return oldNamecall(self, table.unpack(args, 1, args.n))
		end))

		oldIndex = hookmetamethod(Core.Mouse, "__index", Core.wrap(function(self, key)
			if checkcaller() or not Core.alive then
				return oldIndex(self, key)
			end
			for _, h in ipairs(Core.indexHandlers) do
				local hok, has, value = pcall(h, self, key)
				if not hok then
					Core.Report("index handler", has)
				elseif has then
					return value
				end
			end
			return oldIndex(self, key)
		end))

		Core.HooksReady = true
	end)
	if not ok then
		Core.Report("hook install failed", err)
	end
else
	Core.Report("hook API missing", "hookmetamethod, getnamecallmethod or checkcaller")
end
if not Core.HooksReady then
	Probe.state = "failed"
end

-- targeting -----------------------------------------------------------------

function Core.EachEnemy(fn)
	local list = Players:GetPlayers()
	for i = 1, math.min(#list, 200) do
		local p = list[i]
		if p ~= LocalPlayer then
			local char = p.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				fn(p, char, hum)
			end
		end
	end
end

function Core.IsTeammate(p)
	return p.Team ~= nil and p.Team == LocalPlayer.Team
end

function Core.PickPart(char, choice)
	local name = choice
	if choice == "Random" then
		name = (math.random() < 0.5) and "Head" or "HumanoidRootPart"
	elseif choice == "Torso" then
		local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			return torso
		end
		name = "HumanoidRootPart"
	end
	local part = char:FindFirstChild(name) or char:FindFirstChild("HumanoidRootPart")
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude
losParams.IgnoreWater = true

function Core.LineOfSight(cam, part, char)
	local origin = cam.CFrame.Position
	local ignore = { cam }
	if LocalPlayer.Character then
		ignore[#ignore + 1] = LocalPlayer.Character
	end
	for _ = 1, 4 do
		losParams.FilterDescendantsInstances = ignore
		local res = Workspace:Raycast(origin, part.Position - origin, losParams)
		if not res then
			return true
		end
		local hit = res.Instance
		if hit:IsDescendantOf(char) then
			return true
		end
		if hit.Transparency >= 0.95 or not hit.CanCollide then
			ignore[#ignore + 1] = hit
		else
			return false
		end
	end
	return false
end

-- unload --------------------------------------------------------------------

function Core.Unload()
	if not Core.alive then
		return
	end
	Core.alive = false
	for _, fn in ipairs(Core.unloaders) do
		pcall(fn)
	end
	for _, c in ipairs(Core.connections) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(Core.connections)
	if Core.gui then
		pcall(function()
			Core.gui:Destroy()
		end)
	end
	genv.olliE_Core = nil
	genv.IxaHub_Loaded = nil
	print("[IxaHub] unloaded. Metamethod hooks stay as pass-through; rejoin for a clean state")
end

return Core
    end)

    local on = cfg.coreEnabled ~= false
    if okCore and type(coreOrErr) == "table" then
        getgenv().olliE_Core = coreOrErr
        getgenv().__LeanHubCore = coreOrErr
        coreOrErr.alive = on
        if type(coreOrErr.Config) == "table" then
            coreOrErr.Config.Master = on
        end
        print("LeanHub] IxaHub core ready (enabled=" .. tostring(on) .. ")")
    else
        warn("[LeanHub] IxaHub core init failed: " .. tostring(coreOrErr))
    end
end
