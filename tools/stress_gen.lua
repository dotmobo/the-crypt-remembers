-- stress de genFloor hors LÖVE : stub de love.math.newRandomGenerator + balayage
-- de seeds. Usage : lua tools/stress_gen.lua (depuis la racine du repo).
love = {
    math = {
        newRandomGenerator = function(seed)
            local s = (seed or 1) * 2654435761 % 2147483648
            return {
                random = function(_, n)
                    s = (s * 1103515245 + 12345) % 2147483648
                    return s % n + 1
                end,
            }
        end,
    },
}
local gen = dofile("src/gen.lua")
local fails = 0
for f = 1, 3 do
    for seed = 1, 20000 do
        local ok, err = pcall(gen.genFloor, f, seed)
        if not ok then
            fails = fails + 1
            if fails <= 4 then
                print("FAIL", "floor", f, "seed", seed, err)
            end
        end
    end
end
print("stress done, fails=" .. fails)
