local path = game.getSaveFileName("roundtrip")
local previewPath = game.getPreviewFile(path)
assert(not love.filesystem.exists(path) and not love.filesystem.exists(previewPath))
love.update(1/60)
local funds, employees, time = studio:getFunds(), #studio:getEmployees(), timeline:getTime()
local marketing = studio.financeHistory:getValue(nil,"marketing")
local contracts = studio.financeHistory:getValue(nil,"contracts")
local mode, difficulty = game.curGametype.id, game.difficultyID
game.beginSaving(path)
love.graphics.clear()
love.draw()
love.graphics.present()
assert(not game.savingGame)
while not love.filesystem.exists(previewPath) do
    local err = game.GAME_SAVER_THREAD:getError()
    if err then error(err) end
    love.event.pump()
    love.timer.sleep(0.01)
end
local preview = assert(game.readSavePreview(previewPath))
record("preview",preview.funds,preview.employeeCount,preview.gameTime,preview.screenW,preview.screenH)
assert(preview.funds == funds and preview.employeeCount == employees and preview.gameTime == time)
assert(preview.playthroughHash == game.playthroughHash)
assert(#preview.screenshot == preview.screenW * preview.screenH * 4)
studio:setFunds(funds + 1)
assert(studio:getFunds() ~= funds)
love.filesystem.load("reload_probe.lua")(path, preview)
assert(game.curGametype.id == mode and game.difficultyID == difficulty)
assert(studio:getFunds() == funds and #studio:getEmployees() == employees and timeline:getTime() == time)
assert(studio.financeHistory:getValue(nil,"marketing") == marketing)
assert(studio.financeHistory:getValue(nil,"contracts") == contracts)


