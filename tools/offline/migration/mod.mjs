import { readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

export function migrate(root) {
  const game = join(root, 'game')
  const filesystem = join(root, 'engine/extrafilesystem.lua')
  const source = readFileSync(filesystem, 'utf8')
  const begin = source.indexOf('function love.filesystem.getModsFolder(')
  const endLoad = source.indexOf('function love.filesystem.loadLocalMod(')
  if (begin < 0 || endLoad <= begin) throw Error('无法识别模组发现代码')
  // The virtual source mount and process working directory can point to different folders.
  writeFileSync(filesystem, source.slice(0, begin)
    .replace(/function love\.filesystem\.getModFolder\([\s\S]*?(?=function love\.filesystem\.clearFilesystem)/, '')
    .replace('love.filesystem.loadedMods = {}', 'love.filesystem.loadedMods = 0') + `function love.filesystem.loadMods()
	local fs = love.filesystem
	local source = RELEASE and fs.getWorkingDirectory() or fs.getSource()
	local dirs = fs.getCurrentDirectory()

	for _, path in ipairs(dirs) do
		fs.clearCurrentDirectory(path)
	end

	fs.setCurrentDirectory(source)

	local folders = {}

	for _, folder in ipairs(fs.getDirectoryItems(fs.modFolder)) do
		if fs.isDirectory(fs.modFolder .. folder) then
			table.insert(folders, folder)
		end
	end

	fs.clearCurrentDirectory(source)

	for _, folder in ipairs(folders) do
		local path = source .. "/" .. fs.modFolder .. folder .. "/files/"

		if fs.loadLocalMod(path, folder) then
			table.insert(fs.loadedModDirectories, folder)
			fs.loadedMods = fs.loadedMods + 1
		else
			table.insert(fs.failedLoadModDirectories, folder)
		end
	end

	for _, path in ipairs(dirs) do
		fs.setCurrentDirectory(path)
	end
end

` + source.slice(endLoad))
  const read = name => readFileSync(join(game, name), 'utf8')
  const write = (name, text) => writeFileSync(join(game, name), text)

  const loader = read('steam.lua')
  const end = loader.indexOf('if not steam then')
  const workshop = read('workshop.lua')
  const start = workshop.indexOf('workshop.failedToLoadHoverText =')
  const stop = workshop.indexOf('function workshop:createNewModMenu(')
  if (end < 0 || start < 0 || stop <= start) throw Error('无法识别本地模组加载器或菜单边界')

  write('mod_loader.lua', loader.slice(0, end))
  renameSync(join(game, 'steam_envinit.lua'), join(game, 'mod_environment.lua'))
  const menu = workshop.slice(start, stop).replaceAll('workshop', 'localModRegistry')
  write('local_mods.lua', `localModRegistry = {}

function localModRegistry:getActiveModData()
	local mods = {}

	for index, folder in ipairs(love.filesystem.loadedModDirectories) do
		mods[index] = {folder}
	end

	return mods
end

function localModRegistry:findMissingMods(modList)
	local installed = {}
	local missing = {}

	for _, folder in ipairs(love.filesystem.loadedModDirectories) do
		installed[folder] = true
	end

	for _, data in ipairs(modList) do
		-- An external ID cannot be satisfied by a local directory of the same name.
		if data[2] or not installed[data[1]] then
			table.insert(missing, data)
		end
	end

	return missing
end

${menu}`)
  const button = 'gui/main_menu/show_local_mods_button.lua'
  write(button, read(button).replace('workshop:createLocalModMenu()', 'localModRegistry:createLocalModMenu()'))
  write('game.lua', read('game.lua')
    .replace(/\tif steam then\r?\n\t\tsteam\.LoadMods\(\)\r?\n\tend\r?\n\r?\n/, '')
    .replace('workshop:getActiveModData()', 'localModRegistry:getActiveModData()'))

  rmSync(join(game, 'steam.lua'))
  rmSync(join(game, 'workshop.lua'))
  rmSync(join(game, 'gui/workshop'), { recursive: true })
}
