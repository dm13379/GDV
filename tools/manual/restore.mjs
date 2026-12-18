import {readFileSync,writeFileSync,mkdirSync} from 'node:fs'
import {dirname} from 'node:path'

function patch(file, changes) {
  let text = readFileSync('recovered/' + file, 'utf8').replaceAll('\r\n', '\n')
  for (const [before,after,count = 1] of changes) {
    if (text.split(before).length !== count + 1) throw Error('候选已改变 ' + file)
    text = text.replaceAll(before,after)
  }
  const path = 'tools/manual/' + file
  mkdirSync(dirname(path),{recursive:true})
  writeFileSync(path,text)
}

patch('engine/hooks.lua',[
  ['a, b, c, d, e, f, g = nil','a, b, c, d, e, f, g = nil, nil, nil, nil, nil, nil, nil',2]
])
patch('engine/multi_text.lua',[
  ['local textSetup = {\n\t{}','local textSetup = {\n\t{}, nil']
])
patch('game/engine/engine_licensing.lua',[
  ['engineLicensing.UI_ELEMENTS = {}','engineLicensing.UI_ELEMENTS = { nil }']
])
patch('game/editors/map_editor.lua',[
  ['OBJECTS = 5,\n\tPREFABS = 2,','PREFABS = 2,\n\tOBJECTS = 5,'],
  ['font = "bh20",\n\t\t\t\ttext = mapEditor.EDIT_MODE_TEXT[modeID]', 'text = mapEditor.EDIT_MODE_TEXT[modeID],\n\t\t\t\tfont = "bh20"'],
  ['repeat\n\t\tself.floorID', 'while true do\n\t\tself.floorID'],
  ['until not floors.registered[self.floorID].skipEditor', '\tif not floors.registered[self.floorID].skipEditor then\n\t\t\tbreak\n\t\tend\n\tend']
])
patch('engine/json.lua',[
  ['tonumber(lo_surrogate, 16)', 'tonumber(lo_surrogate, 16)\n\t\t\t\t\telse\n\t\t\t\t\t\t-- 保留原字节码的分支边界，未匹配时沿用原码点。']
])

