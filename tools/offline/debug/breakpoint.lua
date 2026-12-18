return function(fn, line, inspect)
    assert(not debug.gethook(), "debug hook already installed")
    jit.off(fn)
    debug.sethook(function(_, current)
        if current ~= line or debug.getinfo(2, "f").func ~= fn then return end
        debug.sethook()
        local locals = {}
        local index = 1
        while true do
            local name, value = debug.getlocal(2, index)
            if not name then break end
            locals[name] = value
            index = index + 1
        end
        inspect(debug.getinfo(2, "S").source, current, locals)
    end, "l")
end
