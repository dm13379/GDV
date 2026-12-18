import fs from 'node:fs'
import { isUtf8 } from 'node:buffer'
import { isDeepStrictEqual } from 'node:util'
import { join } from 'node:path'

const ops = `ISLT ISGE ISLE ISGT ISEQV ISNEV ISEQS ISNES ISEQN ISNEN ISEQP ISNEP ISTC ISFC IST ISF
MOV NOT UNM LEN ADDVN SUBVN MULVN DIVVN MODVN ADDNV SUBNV MULNV DIVNV MODNV
ADDVV SUBVV MULVV DIVVV MODVV POW CAT KSTR KCDATA KSHORT KNUM KPRI KNIL
UGET USETV USETS USETN USETP UCLO FNEW TNEW TDUP GGET GSET TGETV TGETS TGETB TSETV TSETS TSETB TSETM
CALLM CALL CALLMT CALLT ITERC ITERN VARG ISNEXT RETM RET RET0 RET1 FORI JFORI FORL IFORL JFORL
ITERL IITERL JITERL LOOP ILOOP JLOOP JMP`.split(/\s+/)
const abc = new Set([...ops.slice(20,37), ...ops.slice(54,60), 'CALLM','CALL','ITERC','ITERN','VARG'])
const magic = Buffer.from([27,76,74,1])
const primitives = [null,false,true]
const list = (n,read) => Array.from({length:n}, () => read())
const lineSize = span => span < 256 ? 1 : span < 65536 ? 2 : 4

export function decode(buf) {
  let pos = 4
  function uint(size=1) {
    const n = buf.readUIntLE(pos,size)
    pos += size
    return n
  }
  function leb() {
    let v = 0, scale = 1, b
    do {
      b = uint()
      v += (b & 127) * scale
      scale *= 128
    } while (b >= 128)
    return v
  }
  function str(n) {
    const bytes = buf.subarray(pos,pos+n)
    pos += n
    return isUtf8(bytes) ? bytes.toString() : {hex:bytes.toString('hex')}
  }
  function name() {
    const end = buf.indexOf(0,pos)
    if (end < 0) throw Error('未终止的名称')
    const s = str(end-pos)
    pos++
    return s
  }
  function double(low) {
    const b = Buffer.alloc(8)
    b.writeUInt32LE(low)
    b.writeUInt32LE(leb(),4)
    const n = b.readDoubleLE()
    return Number.isFinite(n) && !Object.is(n,-0) ? {double:n} : {bits:b.toString('hex')}
  }
  function item() {
    const tag = leb()
    if (tag < 3) return primitives[tag]
    if (tag === 3) return leb() | 0
    return tag === 4 ? double(leb()) : str(tag-5)
  }
  function gc() {
    const tag = leb()
    if (!tag) return {child:true}
    if (tag === 1) {
      const n = leb(), m = leb()
      return {array:list(n,item),hash:list(m,()=>[item(),item()])}
    }
    return tag < 5 ? {cdata:tag,words:list(tag===4 ? 4 : 2,leb)} : str(tag-5)
  }
  const flags = leb()
  if (!buf.subarray(0,4).equals(magic) || flags & ~6) throw Error('仅支持小端 LuaJIT v1')
  const chunk = flags & 2 ? null : str(leb())
  const prototypes = []
  for (let size; (size = leb());) {
    const end = pos+size
    const p = {flags:uint(),params:uint(),frame:uint()}
    const uv = uint(), ngc = leb(), nn = leb(), count = leb()
    const debugSize = flags & 2 ? 0 : leb()
    if (debugSize) p.debug = {firstLine:leb(),span:leb()}
    p.instructions = list(count,()=>{
      const op = ops[uint()], a = uint(), d = uint(2)
      if (!op) throw Error('未知指令')
      return abc.has(op) ? [op,a,d>>8,d&255] : [op,a,d]
    })
    p.upvalues = list(uv,()=>uint(2))
    p.kgc = list(ngc,gc)
    p.numbers = list(nn,()=>{
      const n = leb()
      return n % 2 ? double(Math.floor(n/2)) : (n/2)|0
    })
    if (debugSize) {
      if (end-pos !== debugSize) throw Error('调试段长度错误')
      const d = p.debug
      d.lines = list(count,()=>d.firstLine+uint(lineSize(d.span)))
      d.upvalues = list(uv,name)
      d.locals = []
      let start = 0
      while (buf[pos]) {
        const id = buf[pos] < 7 ? uint() : name()
        start += leb()
        d.locals.push([id,start,start+leb()])
      }
      pos++
    }
    if (pos !== end) throw Error('原型长度错误')
    prototypes.push(p)
  }
  if (pos !== buf.length) throw Error('文件尾错误')
  return {flags,chunk,prototypes}
}

export function encode(module) {
  let out = [...magic]
  function uint(n,size=1) {
    if (!Number.isInteger(n) || n < 0 || n >= 256**size) throw Error('操作数越界 '+n)
    for (let i=0; i<size; i++, n >>>= 8) out.push(n&255)
  }
  function leb(n) {
    if (!Number.isSafeInteger(n) || n < 0) throw Error('无效变长整数 '+n)
    while (n >= 128) {
      out.push((n&127)|128)
      n = Math.floor(n/128)
    }
    out.push(n)
  }
  function block(write) {
    const parent = out
    out = []
    write()
    const result = out
    out = parent
    return result
  }
  function append(bytes) {
    for (const byte of bytes) out.push(byte)
  }
  function str(s,offset=5) {
    const bytes = typeof s === 'string' ? Buffer.from(s) : Buffer.from(s.hex,'hex')
    if (offset !== null) leb(bytes.length+offset)
    append(bytes)
    if (offset === null) uint(0)
  }
  function number(n,constant) {
    if (typeof n === 'number') {
      if ((n|0) !== n) throw Error('整数常量超出 int32，请用 double')
      leb((n>>>0)*(constant ? 2 : 1))
    } else {
      const b = n.bits ? Buffer.from(n.bits,'hex') : Buffer.alloc(8)
      if (!n.bits) b.writeDoubleLE(n.double)
      const low = b.readUInt32LE()
      leb(constant ? low*2+1 : low)
      leb(b.readUInt32LE(4))
    }
  }
  function item(v) {
    if (primitives.includes(v)) leb(primitives.indexOf(v))
    else if (typeof v === 'string' || v.hex !== undefined) str(v)
    else {
      leb(typeof v === 'number' ? 3 : 4)
      number(v,false)
    }
  }
  function gc(v) {
    if (v.child) leb(0)
    else if (v.array) {
      leb(1)
      leb(v.array.length)
      leb(v.hash.length)
      v.array.forEach(item)
      for (const [k,value] of v.hash) {
        item(k)
        item(value)
      }
    } else if (v.cdata) {
      leb(v.cdata)
      v.words.forEach(leb)
    } else str(v)
  }
  leb(module.flags)
  if (!(module.flags&2)) str(module.chunk,0)
  for (const p of module.prototypes) {
    const d = p.debug
    const debug = block(()=>{
      if (!d) return
      d.lines.forEach(line=>uint(line-d.firstLine,lineSize(d.span)))
      d.upvalues.forEach(s=>str(s,null))
      let previous = 0
      for (const [id,start,end] of d.locals) {
        if (typeof id === 'number') uint(id)
        else str(id,null)
        leb(start-previous)
        leb(end-start)
        previous = start
      }
      uint(0)
    })
    const body = block(()=>{
      uint(p.flags)
      uint(p.params)
      uint(p.frame)
      uint(p.upvalues.length)
      leb(p.kgc.length)
      leb(p.numbers.length)
      leb(p.instructions.length)
      if (!(module.flags&2)) leb(debug.length)
      if (d) {
        leb(d.firstLine)
        leb(d.span)
      }
      for (const [op,a,b,c] of p.instructions) {
        uint(ops.indexOf(op))
        uint(a)
        if (abc.has(op)) {
          uint(c)
          uint(b)
        } else uint(b,2)
      }
      p.upvalues.forEach(v=>uint(v,2))
      p.kgc.forEach(gc)
      p.numbers.forEach(n=>number(n,true))
      append(debug)
    })
    leb(body.length)
    append(body)
  }
  uint(0)
  return Buffer.from(out)
}

function main(action,file) {
  const paths = Array.from(fs.globSync('**/*.lua',{cwd:'baseline'}),p=>p.replaceAll('\\','/'))
  if (action === 'apply' && paths.includes(file)) {
    const target = join('project',file)
    const source = JSON.parse(fs.readFileSync(join('assembly',file+'.json'),'utf8'))
    const bytes = encode(source)
    if (!isDeepStrictEqual(decode(bytes),source)) throw Error('编辑内容无法无损编码')
    const current = fs.readFileSync(target)
    if (bytes.equals(current)) return
    if (!current.equals(fs.readFileSync(join('baseline',file)))) throw Error('目标已修改，请先备份并自行还原该文件')
    fs.writeFileSync(target,bytes)
    console.log(target)
    return
  }
  if (!['export','check'].includes(action) || file) throw Error('node tools/asm.mjs export | check | apply path/to/module.lua')
  let count = 0
  for (const path of paths) {
    try {
      const bytes = fs.readFileSync(join('baseline',path))
      const json = JSON.stringify(decode(bytes),null,2).replace(/\[\s*("[A-Z0-9]+",\s*\d+,\s*\d+(?:,\s*\d+)?)\s*\]/g,(_,s)=>'['+s.replace(/\s+/g,' ')+']')
      if (!encode(JSON.parse(json)).equals(bytes)) throw Error('回编差异')
      if (action === 'export') {
        const dest = join('assembly',path+'.json')
        if (!fs.existsSync(dest)) {
          fs.mkdirSync(join(dest,'..'),{recursive:true})
          fs.writeFileSync(dest,json+'\n',{flag:'wx'})
        }
      }
      count++
    } catch (cause) {
      throw Error(path,{cause})
    }
  }
  console.log('逐字节回编一致的基线模块数',count)
}
if (import.meta.main) main(...process.argv.slice(2))
