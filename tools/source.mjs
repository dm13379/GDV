import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { cpSync, mkdtempDisposableSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { join, resolve } from 'node:path';

const executable = 'vendor/luajit-decompiler-v2.exe';
const digest = createHash('sha256').update(readFileSync(executable)).digest('hex');
if (digest !== 'd98fedf8041df653904db28a1daaf65ce355487307ae49c573ae94491140bb6a') {
  throw new Error('反编译工具与固定的发行版本不符');
}
const files = readdirSync('baseline', { recursive: true }).filter(file => file.endsWith('.lua'));
if (!files.length) throw new Error('baseline 中没有 Lua 文件');

for (const [destination, options] of [['recovered', []], ['vendor/without-debug', ['-i']]]) {
  // 工具可能报告单个文件失败却返回成功。每次从空目录开始，避免旧产物掩盖缺失。
  using temporary = mkdtempDisposableSync(resolve('vendor/source-'));
  const output = temporary.path;
  const result = spawnSync(executable, ['baseline', '-o', output, '-e', '.lua', '-s', ...options],
    { stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error('反编译退出码 ' + result.status);
  const failed = files.filter(file => !statSync(join(output, file), { throwIfNoEntry: false })?.size);
  if (failed.length) throw new Error('无候选源码\n' + failed.join('\n'));
  cpSync(output, destination, { recursive: true });
  console.log(destination, files.length);
}
