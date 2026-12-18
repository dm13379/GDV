    assert(game.mainState)
    local out = assert(io.open(os.getenv("GDS_CATALOG"), "wb"))
    for _, data in ipairs(scheduledEvents.registered) do
        if not data.inactive then
            local fields = {}
            local function add(key, value)
                if value == nil then return end
                local encoded = tostring(value):gsub(".", function(c) return string.format("%02x", string.byte(c)) end)
                fields[#fields+1] = key .. ":" .. type(value) .. ":" .. encoded
            end
            add("kind", data.baseClass.id)
            add("year", data.date.year)
            add("month", data.date.month or 1)
            for _, key in ipairs({"id","title","text","factToSet","unlockID","platformID","partID","level","capacity","letsPlayerID","conventionID","taskID"}) do
                add(key, data[key])
            end
            out:write(table.concat(fields,"\t"),"\n")
        end
    end
    out:close()
    game.quit()
end
