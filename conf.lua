function love.conf(t)
    t.version = "11.5"
    t.identity = "game1-proto"
    t.window.title = "Prototype Roguelite"
    t.window.width, t.window.height = 960, 540
    -- vsync toujours actif : sans limite le rendu sature GPU/compositeur (freeze Wayland plein écran ;
    -- dump gdb du 2026-12-28 : hang du pilote GPU Mesa sur un run --shot à vsync=0). Les runs offscreen
    -- (SDL_VIDEODRIVER=offscreen) n'ont pas de vsync de toute façon, ils restent rapides.
    t.window.vsync = 1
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
