local path, preview = ...
game.load(path,preview.playthroughHash)
while loadingScreen:isActive() do
    love.update(1/60)
    love.graphics.clear()
    love.draw()
    love.graphics.present()
end
assert(loadingScreen:attemptGoToGame())
record("reload",game.curGametype.id,game.difficultyID,studio:getFunds(),#studio:getEmployees(),timeline:getTime())
record("reload-ledger",studio.financeHistory:getValue(nil,"marketing"),studio.financeHistory:getValue(nil,"contracts"))
