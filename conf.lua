function love.conf(t)
    t.version = "11.5"
    t.identity = "game1-proto"
    t.window.title = "Prototype Roguelite"
    t.window.width, t.window.height = 960, 540
    -- vsync en jeu : sans limite le rendu sature GPU/compositeur (freeze Wayland en plein écran).
    -- 0 seulement pour les runs scriptés --frames/--shot, qui doivent tourner vite.
    local argv = table.concat(arg or {}, " ")
    t.window.vsync = (argv:find("--frames", 1, true) or argv:find("--shot", 1, true)) and 0 or 1
end

-- Under --frames/--shot, print errors and exit 1 instead of the blue error screen.
local argv = table.concat(arg or {}, " ")
if argv:find("--frames", 1, true) or argv:find("--shot", 1, true) then
    function love.errorhandler(msg)
        print("ERROR: " .. tostring(msg) .. debug.traceback("", 2))
        return function()
            return 1
        end
    end
end
