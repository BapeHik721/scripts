-- Ohio staff-crash: то же, что делает LeanHub при детекте staffa —
-- сначала LocalPlayer:Kick("Staff detected"), затем game:Shutdown().
-- Отдельный скрипт для проверки/ручного вызова этого «краша».
-- Запуск: loadstring(game:HttpGet("https://raw.githubusercontent.com/BapeHik721/scripts/refs/heads/main/ohio_staff_crash.luau"))()

local Players = game:GetService("Players")
local LP = Players.LocalPlayer

if LP then
    pcall(function()
        LP:Kick("Staff detected")
    end)
end

pcall(function()
    game:Shutdown()
end)

task.spawn(function()
    task.wait(0.05)
    pcall(function()
        game:Shutdown()
    end)
end)
