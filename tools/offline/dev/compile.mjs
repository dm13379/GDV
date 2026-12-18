import { execFileSync } from 'node:child_process'

process.chdir(import.meta.dirname + '/..')
execFileSync(process.execPath, ['tools/equiv.mjs', 'compile'], { stdio: 'inherit' })
