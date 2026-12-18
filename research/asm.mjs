import { isUtf8 } from 'node:buffer'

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
