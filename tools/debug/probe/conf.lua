function love.conf(t)
    t.window = false
    for name in pairs(t.modules) do t.modules[name] = false end
end
