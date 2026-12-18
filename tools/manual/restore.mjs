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

patch('game/workshop.lua',[
  ['SCENARIO = "scenario",\n\tGAMEPLAY = "gameplay",\n\tOBJECTS = "objects",\n\tGRAPHICS = "graphics",', 'GRAPHICS = "graphics",\n\tGAMEPLAY = "gameplay",\n\tOBJECTS = "objects",\n\tSCENARIO = "scenario",'],
  ['font = "pix20",\n\t\ttext = _T("WORKSHOP_PUBLISH_NEW_DESC", "Publish a new addon to the Steam Workshop")', 'text = _T("WORKSHOP_PUBLISH_NEW_DESC", "Publish a new addon to the Steam Workshop"),\n\t\tfont = "pix20"'],
  ['font = "pix20",\n\t\twrapWidth = 350,\n\t\ttext = _T("FAILED_TO_LOAD_DESCRIPTION", "These mods have failed to load due to an incorrectly set-up mod folder. (main.lua not found)")', 'text = _T("FAILED_TO_LOAD_DESCRIPTION", "These mods have failed to load due to an incorrectly set-up mod folder. (main.lua not found)"),\n\t\tfont = "pix20",\n\t\twrapWidth = 350'],
  ['self.modUploadData = {\n\t\ttitle = _T("MY_MOD"', 'self.modUploadData = {\n\t\t-- 显式 nil 重建 TDUP 空模板，原始写法不可知。\n\t\tnil,\n\t\ttitle = _T("MY_MOD"']
])


