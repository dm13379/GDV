import './compile.mjs'
import { execFileSync } from 'node:child_process'
import { mkdirSync } from 'node:fs'
import { resolve } from 'node:path'

const profile = resolve('profile')
mkdirSync(profile, { recursive: true })
execFileSync(resolve('runtime/love.exe'), [resolve('project'), ...process.argv.slice(2)], {
  cwd: resolve('runtime'), stdio: 'inherit', windowsHide: true,
  env: { ...process.env, APPDATA: profile, LOCALAPPDATA: profile }
})
