-- Ohio Player Info (Rayfield Gen2)
-- Отдельный инспектор игроков сервера Ohio: баланс, HP, броня, слоты инвентаря,
-- квесты, клан, компоненты, скины и все реплицируемые атрибуты игрока.
-- Запуск: loadstring(game:HttpGet("https://raw.githubusercontent.com/BapeHik721/scripts/refs/heads/main/ohio_player_info.luau"))()

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RP = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- Signal из игры (нужен только для getInventorySpace — число занятых слотов)
do
    local ok, mod = pcall(function()
        return require(RP.devv).load("Signal")
    end)
    if ok and type(mod) == "table" and type(mod.InvokeServer) == "function" then
        Signal = mod
    end
end

local INV_TTL = 20
local invCache = {}

local autoRefresh = true
local refreshInterval = 3
local useInvSpace = true
local selectedName = nil
local lastData = {}
local lastDataByName = {}
local lastOptionsSig = ""
local refreshing = false
local lastRefreshAt = 0

local summaryText, listConsole, playerDropdown, detailConsole, attrsConsole
local playerDropdownHandle

-------------------------------------------------------------------------------
-- Форматирование / утилиты
-------------------------------------------------------------------------------

local function fmtNum(v)
    if type(v) ~= "number" then return "—" end
    local n = tostring(math.floor(v + 0.5))
    local k
    repeat
        n, k = n:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    until k == 0
    return n
end

local function fmtStr(v, maxLen)
    local s = tostring(v == nil and "—" or v)
    if maxLen and #s > maxLen then
        return s:sub(1, maxLen - 1) .. "…"
    end
    return s
end

local function truncate(s, n)
    s = tostring(s or "")
    if #s > n then return s:sub(1, n - 1) .. "…" end
    return s
end

local function boolStr(v)
    if v == true then return "да" end
    if v == false then return "нет" end
    return "—"
end

local function membershipName(plr)
    local ok, m = pcall(function() return plr.MembershipType end)
    if not ok or m == nil then return "—" end
    return tostring(m):gsub("Enum.MembershipType.", "")
end

local function pingMs(plr)
    local ok, v = pcall(function() return plr:GetNetworkPing() end)
    if ok and type(v) == "number" and v >= 0 and plr == LocalPlayer then
        return math.floor(v * 1000 + 0.5)
    end
    return nil
end

local function getInvSpace(plr, allow)
    if not allow then return nil end
    if type(Signal) ~= "table" or type(Signal.InvokeServer) ~= "function" then return nil end
    local uid = plr.UserId
    local now = os.clock()
    local c = invCache[uid]
    if c and (now - c.at) < INV_TTL then
        return c.count
    end
    local ok, res = pcall(function()
        return Signal.InvokeServer("getInventorySpace", plr)
    end)
    local count = (ok and type(res) == "number") and res or nil
    invCache[uid] = { count = count, at = now }
    return count
end

local function copyOrSave(text, filename, label)
    if type(setclipboard) == "function" then
        local ok = pcall(setclipboard, text)
        if ok then
            pcall(function()
                Window:Notify({ title = "Player Info", content = tostring(label or "Данные") .. " скопированы в буфер обмена", duration = 4 })
            end)
            return
        end
    end
    if type(writefile) == "function" then
        local okW = pcall(writefile, filename, text)
        if okW then
            pcall(function()
                Window:Notify({ title = "Player Info", content = tostring(label or "Данные") .. " сохранены в " .. tostring(filename), duration = 5 })
            end)
            return
        end
    end
    pcall(function()
        Window:Notify({ title = "Player Info", content = "Не удалось скопировать или сохранить данные", duration = 4 })
    end)
end

-------------------------------------------------------------------------------
-- Сбор данных об игроке
-------------------------------------------------------------------------------

local function collectPlayer(plr, allowInv)
    local p = {
        name = plr.Name,
        displayName = plr.DisplayName,
        userId = plr.UserId,
        accountAgeDays = plr.AccountAge,
        membership = membershipName(plr),
        team = plr.Team and plr.Team.Name or nil,
        neutral = plr.Neutral,
        verified = false,
        pingMs = pingMs(plr),
        attrs = {},
        stats = {},
        leaderstats = {},
        components = {},
        newbieClaimed = {},
        skinColors = {},
        christmasFlags = {},
        quests = {},
        dailyQuests = {},
        accessories = {},
        tools = {},
        heldItems = {},
        charAttrs = {},
    }
    pcall(function() p.verified = plr.HasVerifiedBadge == true end)

    -- все реплицируемые атрибуты игрока
    for k, v in pairs(plr:GetAttributes()) do
        local tv = type(v)
        if tv == "string" or tv == "number" or tv == "boolean" then
            p.attrs[k] = v
        end
    end

    -- папка stats (Money и возможные другие ValueBase)
    local statsFolder = plr:FindFirstChild("stats")
    if statsFolder then
        for _, c in ipairs(statsFolder:GetChildren()) do
            local ok, val = pcall(function() return c.Value end)
            if ok and (type(val) == "string" or type(val) == "number" or type(val) == "boolean") then
                p.stats[c.Name] = val
            end
        end
    end
    local lsFolder = plr:FindFirstChild("leaderstats")
    if lsFolder then
        for _, c in ipairs(lsFolder:GetChildren()) do
            local ok, val = pcall(function() return c.Value end)
            if ok and (type(val) == "string" or type(val) == "number" or type(val) == "boolean") then
                p.leaderstats[c.Name] = val
            end
        end
    end

    local a = p.attrs
    p.money = tonumber(p.stats.Money) or tonumber(a.money) or tonumber(a.cash)
    p.bankCash = tonumber(a.bankCash)
    p.moneyEarned = tonumber(a.moneyEarned)
    p.gingerbread = tonumber(a.gingerbread)
    p.armor = tonumber(a.armor) or 0
    p.maxArmor = tonumber(a.maxArmor) or 0
    p.blastResistance = tonumber(a.blastResistance)
    p.day = tonumber(a.day)
    p.playtime = tonumber(a.playtime)
    p.friendsPlaying = tonumber(a.friendsPlaying)
    p.sewerKills = tonumber(a.sewerKills)
    p.sewerDeaths = tonumber(a.sewerDeaths)
    p.invites = tonumber(a.invites)
    p.lockerSlots = tonumber(a.lockerSlots)
    p.furnitureSpace = tonumber(a.furnitureSpace)
    p.hasDailyPrinter = a.hasDailyPrinter
    p.freeCaseTime = tonumber(a.freeCaseTime)
    p.clanId = a.clanId
    p.clanPoints = tonumber(a.clanPoints)
    p.clanScoreMetric = a.clanScoreMetric
    p.clanOwner = a.clanOwner == true
    p.clanMemberSlots = tonumber(a.clanMemberSlots)
    p.clanShieldEnabled = a.clanShieldEnabled
    p.clanInvitesEnabled = a.clanInvitesEnabled
    p.allowClanJoins = a.allowClanJoins
    p.isTrading = a.isTrading == true
    p.isSpawning = a.isSpawning == true
    p.isRagdoll = a.isRagdoll == true
    p.isBalloon = a.isBalloon == true
    p.isShrunk = a.isShrunk == true
    p.isLoaded = a.isLoaded
    p.isSpawned = a.isSpawned
    p.grabbedBy = a.grabbedBy
    p.signText = a.signText
    p.firstPlayed = tonumber(a.firstPlayed)
    p.joinTime = tonumber(a.joinTime)

    -- производные от атрибутов
    for k, v in pairs(a) do
        local comp = k:match("^component_(.+)$")
        if comp then
            p.components[comp] = v
        end
        local ni = k:match("^newbieItemClaimed_(.+)$")
        if ni and v == true then
            p.newbieClaimed[#p.newbieClaimed + 1] = ni
        end
        local sc = k:match("^skinColor_(.+)$")
        if sc then
            p.skinColors[#p.skinColors + 1] = sc .. "=" .. tostring(v)
        end
        local ch = k:match("^christmas_(.+)$")
        if ch then
            p.christmasFlags[#p.christmasFlags + 1] = ch .. "=" .. tostring(v)
        end
    end
    table.sort(p.newbieClaimed)
    table.sort(p.skinColors)
    table.sort(p.christmasFlags)

    for i = 1, 3 do
        local q = a["Q" .. i]
        local prog = a["Q" .. i .. "Progress"]
        local tm = a["Q" .. i .. "Timer"]
        if q ~= nil or prog ~= nil or tm ~= nil then
            p.quests[#p.quests + 1] = string.format("Q%d=%s progress=%s timer=%s", i, tostring(q or "—"), tostring(prog or "—"), tostring(tm or "—"))
        end
    end
    for i = 1, 3 do
        local q = a["dailyQuest" .. i]
        local prog = a["dailyQuest" .. i .. "Progress"]
        if q ~= nil or prog ~= nil then
            p.dailyQuests[#p.dailyQuests + 1] = string.format("D%d=%s progress=%s", i, tostring(q or "—"), tostring(prog or "—"))
        end
    end

    -- персонаж
    local char = plr.Character
    p.hasCharacter = char ~= nil
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            p.hp = tonumber(hum.Health)
            p.maxHp = tonumber(hum.MaxHealth)
            if p.hp and p.maxHp and p.maxHp > 0 then
                p.hpPct = p.hp / p.maxHp * 100
            end
            local okS, st = pcall(function() return hum:GetState() end)
            if okS and st ~= nil then
                p.humanoidState = tostring(st):gsub("Enum.HumanoidStateType.", "")
            end
            p.seated = hum.Sit == true
            p.walkSpeed = tonumber(hum.WalkSpeed)
            p.jumpPower = tonumber(hum.JumpPower)
            p.alive = p.hp ~= nil and p.hp > 0
        end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local v = hrp.Position
            p.pos = { x = v.X, y = v.Y, z = v.Z }
            p.posStr = string.format("%.1f, %.1f, %.1f", v.X, v.Y, v.Z)
            local okV, vel = pcall(function() return hrp.AssemblyLinearVelocity end)
            if okV and typeof(vel) == "Vector3" then
                p.speed = vel.Magnitude
            end
            local myHrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
            if myHrp then
                p.dist = (v - myHrp.Position).Magnitude
            end
        end
        for k, v in pairs(char:GetAttributes()) do
            local tv = type(v)
            if tv == "string" or tv == "number" or tv == "boolean" then
                p.charAttrs[k] = v
            end
        end
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("Accessory") then
                p.accessories[#p.accessories + 1] = d.Name
            elseif d:IsA("Tool") then
                p.tools[#p.tools + 1] = d.Name
            end
            local itn = d:GetAttribute("itemName")
            if type(itn) == "string" and itn ~= "" then
                p.heldItems[#p.heldItems + 1] = itn
            end
        end
    end

    -- слоты инвентаря через сервер (содержимое чужих инвентарей не реплицируется)
    p.invSpace = getInvSpace(plr, allowInv)

    return p
end

-------------------------------------------------------------------------------
-- Текстовое представление
-------------------------------------------------------------------------------

local function statusText(p)
    local parts = {}
    if p.alive == false or (p.hp and p.hp <= 0) then parts[#parts + 1] = "dead" end
    if p.isTrading then parts[#parts + 1] = "trading" end
    if p.isSpawning then parts[#parts + 1] = "spawning" end
    if p.isRagdoll then parts[#parts + 1] = "ragdoll" end
    if p.isBalloon then parts[#parts + 1] = "balloon" end
    if p.isShrunk then parts[#parts + 1] = "shrunk" end
    if p.isLoaded == false then parts[#parts + 1] = "loading" end
    if p.seated then parts[#parts + 1] = "seated" end
    if #parts == 0 then return "ok" end
    return table.concat(parts, ",")
end

local function buildDetailText(p)
    if not p then
        return "Игрок не выбран или данные ещё не собраны. Нажми «Обновить сейчас»."
    end
    local L = {}
    local function add(k, v)
        L[#L + 1] = string.format("%-22s %s", tostring(k) .. ":", tostring(v))
    end
    add("Игрок", p.name .. " (" .. tostring(p.displayName) .. ")")
    add("UserId", p.userId)
    add("AccountAge", tostring(p.accountAgeDays) .. " дн.")
    add("Membership", p.membership)
    add("Team", p.team or "—")
    add("Ping", p.pingMs and (tostring(p.pingMs) .. " ms") or "—")
    add("Баланс (Money)", fmtNum(p.money))
    add("Банк (bankCash)", fmtNum(p.bankCash))
    add("Money earned", fmtNum(p.moneyEarned))
    add("Гингербред", fmtNum(p.gingerbread))
    if p.hp then
        add("HP", string.format("%.1f / %.1f (%s%%)", p.hp, p.maxHp or 0, p.hpPct and string.format("%.0f", p.hpPct) or "—"))
    else
        add("HP", "— (нет персонажа)")
    end
    if p.maxArmor and p.maxArmor > 0 then
        add("Броня", string.format("%.0f / %.0f (%s%%)", p.armor or 0, p.maxArmor, string.format("%.0f", (p.armor or 0) / p.maxArmor * 100)))
    else
        add("Броня", "0 / 0 (нет брони)")
    end
    if p.blastResistance ~= nil then add("Blast resistance", p.blastResistance) end
    add("Инвентарь (слоты)", p.invSpace ~= nil and tostring(p.invSpace) or "— (getInventorySpace недоступен)")
    add("Позиция", p.posStr or "—")
    if p.dist then add("Дистанция от тебя", string.format("%.0f студов", p.dist)) end
    if p.speed then add("Скорость", string.format("%.1f", p.speed)) end
    add("Humanoid", (p.humanoidState or "—") .. (p.alive == true and " (жив)" or p.alive == false and " (мёртв)" or ""))
    add("Флаги", "trading=" .. boolStr(p.isTrading) .. " spawning=" .. boolStr(p.isSpawning) ..
        " ragdoll=" .. boolStr(p.isRagdoll) .. " balloon=" .. boolStr(p.isBalloon) ..
        " shrunk=" .. boolStr(p.isShrunk) .. " loaded=" .. boolStr(p.isLoaded))
    if p.grabbedBy ~= nil then add("grabbedBy", p.grabbedBy) end
    if p.signText ~= nil and tostring(p.signText) ~= "" then add("signText", fmtStr(p.signText, 160)) end

    add("Клан", "id=" .. tostring(p.clanId or "—") .. " points=" .. fmtNum(p.clanPoints) ..
        " owner=" .. boolStr(p.clanOwner) .. " slots=" .. tostring(p.clanMemberSlots or "—") ..
        " metric=" .. tostring(p.clanScoreMetric or "—") .. " shield=" .. boolStr(p.clanShieldEnabled))
    add("Прогресс", "day=" .. tostring(p.day or "—") .. " playtime=" .. tostring(p.playtime or "—") ..
        " friends=" .. tostring(p.friendsPlaying or "—") .. " kills=" .. tostring(p.sewerKills or "—") ..
        " deaths=" .. tostring(p.sewerDeaths or "—"))
    add("Разное", "invites=" .. tostring(p.invites or "—") .. " lockerSlots=" .. tostring(p.lockerSlots or "—") ..
        " furnitureSpace=" .. tostring(p.furnitureSpace or "—") .. " dailyPrinter=" .. boolStr(p.hasDailyPrinter) ..
        " freeCaseTime=" .. tostring(p.freeCaseTime or "—"))
    if p.firstPlayed then add("firstPlayed", os.date("%Y-%m-%d %H:%M", p.firstPlayed)) end
    if p.joinTime then add("joinTime", os.date("%Y-%m-%d %H:%M", p.joinTime)) end

    local compKeys = {}
    for k in pairs(p.components) do compKeys[#compKeys + 1] = k end
    table.sort(compKeys)
    if #compKeys > 0 then
        local parts = {}
        for _, k in ipairs(compKeys) do parts[#parts + 1] = k .. "=" .. tostring(p.components[k]) end
        add("Компоненты", table.concat(parts, ", "))
    end
    if #p.newbieClaimed > 0 then
        add("Newbie items (" .. #p.newbieClaimed .. ")", table.concat(p.newbieClaimed, ", "))
    end
    if #p.christmasFlags > 0 then
        add("Christmas (" .. #p.christmasFlags .. ")", table.concat(p.christmasFlags, ", "))
    end
    if #p.skinColors > 0 then
        local shown = p.skinColors
        local extra = ""
        if #shown > 6 then
            local tmp = {}
            for i = 1, 6 do tmp[i] = shown[i] end
            extra = " … (+" .. (#shown - 6) .. ")"
            shown = tmp
        end
        add("Скины (" .. #p.skinColors .. ")", table.concat(shown, ", ") .. extra)
    end
    if #p.quests > 0 then
        for _, q in ipairs(p.quests) do add("Квест", q) end
    end
    if #p.dailyQuests > 0 then
        for _, q in ipairs(p.dailyQuests) do add("Дейли", q) end
    end
    if #p.accessories > 0 then add("Аксессуары (" .. #p.accessories .. ")", table.concat(p.accessories, ", ")) end
    if #p.tools > 0 then add("Tools (" .. #p.tools .. ")", table.concat(p.tools, ", ")) end
    if #p.heldItems > 0 then
        local uniq = {}
        local seen = {}
        for _, n in ipairs(p.heldItems) do if not seen[n] then seen[n] = true; uniq[#uniq + 1] = n end end
        add("Item-атрибуты в персонаже", table.concat(uniq, ", "))
    end
    local ca = {}
    for k, v in pairs(p.charAttrs) do ca[#ca + 1] = k .. "=" .. tostring(v) end
    table.sort(ca)
    if #ca > 0 then add("Character attrs", table.concat(ca, ", ")) end
    return table.concat(L, "\n")
end

local function buildAttrsText(p)
    if not p then return "" end
    local keys = {}
    for k in pairs(p.attrs) do keys[#keys + 1] = k end
    table.sort(keys)
    local L = { "Атрибуты игрока " .. p.name .. " (" .. #keys .. "):" }
    for _, k in ipairs(keys) do
        L[#L + 1] = k .. " = " .. tostring(p.attrs[k])
    end
    return table.concat(L, "\n")
end

local function buildListText(players)
    if #players == 0 then return "Нет игроков" end
    local lines = {
        string.format("%-18s %11s %9s %9s %10s %4s %6s %6s  %s",
            "Игрок", "Наличные", "Банк", "HP", "Броня", "Инв", "Пинг", "Дист", "Статус"),
        string.rep("-", 104),
    }
    for _, p in ipairs(players) do
        local hpS = p.hp and string.format("%.0f/%.0f", p.hp, p.maxHp or 0) or "—"
        local armorS = (p.maxArmor and p.maxArmor > 0) and string.format("%.0f/%.0f", p.armor or 0, p.maxArmor) or "—"
        local invS = p.invSpace ~= nil and tostring(p.invSpace) or "—"
        local pingS = p.pingMs and (tostring(p.pingMs) .. "ms") or "—"
        local distS = p.dist and string.format("%.0f", p.dist) or "—"
        lines[#lines + 1] = string.format("%-18s %11s %9s %9s %10s %4s %6s %6s  %s",
            truncate(p.name, 18), fmtNum(p.money), fmtNum(p.bankCash or 0), hpS, armorS, invS, pingS, distS, statusText(p))
    end
    return table.concat(lines, "\n")
end

-------------------------------------------------------------------------------
-- UI (Rayfield Gen2)
-------------------------------------------------------------------------------

local Window = Rayfield:CreateWindow({
    name = "Ohio Player Info",
    subtitle = "Инспектор игроков сервера",
    sidebarLayout = true,
    showName = "Player Info",
})

local playersTab = Window:CreateTab({ name = "Игроки" })
local detailsTab = Window:CreateTab({ name = "Детали" })

local function initialNames()
    local names = {}
    for _, plr in ipairs(Players:GetPlayers()) do names[#names + 1] = plr.Name end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    if #names == 0 then names[1] = LocalPlayer.Name end
    return names
end

local initNames = initialNames()
selectedName = initNames[1]
lastOptionsSig = table.concat(initNames, "|")

playersTab:CreateText({
    name = "Сервер",
    text = "Загрузка...",
})

summaryText = playersTab:CreateText({
    name = "Сводка",
    text = "Данные собираются...",
})

playersTab:CreateToggle({
    name = "Автообновление",
    description = "Периодически перечитывать данные всех игроков",
    value = autoRefresh,
    callback = function(v)
        autoRefresh = v == true
    end,
})

playersTab:CreateSlider({
    name = "Интервал обновления (сек)",
    description = "Как часто обновлять данные при включённом автообновлении",
    range = { 1, 30 },
    increment = 1,
    value = refreshInterval,
    callback = function(v)
        local n = tonumber(v)
        if n then refreshInterval = math.max(1, math.floor(n + 0.5)) end
    end,
})

playersTab:CreateToggle({
    name = "Слоты инвентаря (getInventorySpace)",
    description = "Спрашивать у сервера число занятых слотов инвентаря (чужие инвентари игра не реплицирует; раз в 20 сек)",
    value = useInvSpace,
    callback = function(v)
        useInvSpace = v == true
        table.clear(invCache)
    end,
})

playersTab:CreateButton({
    name = "Обновить сейчас",
    callback = function()
        if not refreshing then
            task.spawn(function()
                if refreshAll then refreshAll() end
            end)
        else
            pcall(function() Window:Notify({ title = "Player Info", content = "Обновление уже идёт", duration = 2 }) end)
        end
    end,
})

playersTab:CreateButton({
    name = "Скопировать JSON всех игроков",
    callback = function()
        local payload = {
            server = {
                placeId = game.PlaceId,
                jobId = game.JobId,
                playersCount = #lastData,
                updatedAt = os.time(),
            },
            players = lastData,
        }
        local ok, json = pcall(function() return HttpService:JSONEncode(payload) end)
        if ok and json then
            copyOrSave(json, "ohio_players_dump.json", "JSON всех игроков")
        else
            pcall(function() Window:Notify({ title = "Player Info", content = "Ошибка JSON: " .. tostring(json), duration = 4 }) end)
        end
    end,
})

playersTab:CreateButton({
    name = "Скопировать таблицу",
    callback = function()
        if listConsole then
            copyOrSave(listConsole:Get(), "ohio_players_table.txt", "Таблица игроков")
        end
    end,
})

listConsole = playersTab:CreateConsole({
    name = "Игроки на сервере",
    height = 250,
    follow = false,
    maxLines = 500,
    text = "Ожидание данных...",
})

playerDropdownHandle = detailsTab:CreateDropdown({
    name = "Игрок",
    description = "Выбери игрока для подробной информации",
    options = initNames,
    value = selectedName,
    callback = function(v)
        local val = v
        if type(val) == "table" then val = val[1] end
        if type(val) == "string" and val ~= "" then
            selectedName = val
        end
        if refreshDetailsUI then refreshDetailsUI() end
    end,
})
playerDropdown = playerDropdownHandle

detailsTab:CreateButton({
    name = "Скопировать JSON игрока",
    callback = function()
        local p = selectedName and lastDataByName[selectedName]
        if not p then
            pcall(function() Window:Notify({ title = "Player Info", content = "Игрок не выбран или данные ещё не собраны", duration = 3 }) end)
            return
        end
        local ok, json = pcall(function() return HttpService:JSONEncode(p) end)
        if ok and json then
            copyOrSave(json, "ohio_player_" .. tostring(p.name) .. ".json", "JSON игрока " .. tostring(p.name))
        else
            pcall(function() Window:Notify({ title = "Player Info", content = "Ошибка JSON: " .. tostring(json), duration = 4 }) end)
        end
    end,
})

detailConsole = detailsTab:CreateConsole({
    name = "Информация об игроке",
    height = 340,
    follow = false,
    maxLines = 500,
    text = "Выбери игрока и нажми «Обновить сейчас».",
})

attrsConsole = detailsTab:CreateConsole({
    name = "Все атрибуты (сырые)",
    height = 220,
    follow = false,
    maxLines = 600,
    text = "",
})

-------------------------------------------------------------------------------
-- Обновление UI / данных
-------------------------------------------------------------------------------

function refreshDetailsUI()
    local p = selectedName and lastDataByName[selectedName]
    if detailConsole then detailConsole:Set(buildDetailText(p)) end
    if attrsConsole then attrsConsole:Set(buildAttrsText(p)) end
end

function refreshAll()
    if refreshing then return end
    refreshing = true
    local ok, err = pcall(function()
        local list = Players:GetPlayers()
        local names = {}
        for _, plr in ipairs(list) do names[#names + 1] = plr.Name end
        table.sort(names, function(a, b) return a:lower() < b:lower() end)
        if #names == 0 then names[1] = LocalPlayer.Name end

        local players = {}
        local byName = {}
        for _, plr in ipairs(list) do
            local okP, info = pcall(collectPlayer, plr, useInvSpace)
            if okP and info then
                players[#players + 1] = info
                byName[info.name] = info
            end
        end
        table.sort(players, function(a, b)
            local ma, mb = a.money or -1, b.money or -1
            if ma == mb then return a.name:lower() < b.name:lower() end
            return ma > mb
        end)
        lastData = players
        lastDataByName = byName
        lastRefreshAt = os.clock()

        local sig = table.concat(names, "|")
        if sig ~= lastOptionsSig and playerDropdown and playerDropdown.Refresh then
            lastOptionsSig = sig
            pcall(function() playerDropdown:Refresh(names) end)
        end
        if not selectedName or not byName[selectedName] then
            selectedName = names[1]
        end

        if summaryText then
            summaryText:Set(string.format(
                "Игроков на сервере: %d | JobID: %s | Обновлено: %s%s\nДанные: stats.Money, атрибуты игрока (armor/maxArmor, bankCash, квесты, клан, компоненты и т.д.), Health/MaxHealth персонажа, слоты инвентаря через getInventorySpace.\nСодержимое чужих инвентарей игра не реплицирует — доступны только слоты и inventory-подобные атрибуты (компоненты, скины, newbie items).",
                #players, tostring(game.JobId), os.date("%H:%M:%S"),
                (not useInvSpace) and " | слоты инвентаря: выкл" or ""
            ))
        end
        if listConsole then
            listConsole:Set(buildListText(players))
        end
        refreshDetailsUI()
    end)
    refreshing = false
    if not ok and summaryText then
        pcall(function() summaryText:Set("Ошибка сбора данных: " .. tostring(err)) end)
    end
end

-- автообновление + реакция на вход/выход игроков
local function scheduleAutoRefresh()
    if autoRefresh and not refreshing then
        task.spawn(function()
            task.wait(0.1)
            refreshAll()
        end)
    end
end

Players.PlayerAdded:Connect(function()
    scheduleAutoRefresh()
end)
Players.PlayerRemoving:Connect(function(plr)
    invCache[plr.UserId] = nil
    scheduleAutoRefresh()
end)

task.spawn(function()
    task.wait(0.6)
    refreshAll()
    while true do
        task.wait(0.25)
        local okU, isUnloaded = pcall(function() return Window.unloaded == true end)
        if okU and isUnloaded then break end
        if autoRefresh and not refreshing and (os.clock() - lastRefreshAt) >= refreshInterval then
            refreshAll()
        end
    end
end)
