function love.conf(t)
    t.version = "11.5"
    t.identity = "game1-proto"
    t.window.title = "Prototype Roguelite"
    t.window.width, t.window.height = 960, 540
    t.window.vsync = 0  -- keeps scripted --frames runs fast
end

-- Under --frames/--shot, print errors and exit 1 instead of the blue error screen.
local argv = table.concat(arg or {}, " ")
if argv:find("--frames", 1, true) or argv:find("--shot", 1, true) then
    function love.errorhandler(msg)
        print("ERROR: " .. tostring(msg) .. debug.traceback("", 2))
        return function() return 1 end
    end
end