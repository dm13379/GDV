import { readFileSync, readdirSync, writeFileSync } from "node:fs"
import { resolve, join } from "node:path"

const root = resolve(import.meta.dirname, "../..")
const original = join(root, "standalone")
const read = path => readFileSync(path, "utf8")
const english = new Map()
const files = new Map()
for (const tree of ["project", "editable"]) {
  const base = join(original, tree)
  for (const name of readdirSync(base, { recursive: true }).sort()) {
    if (name.endsWith(".lua")) files.set(name, join(base, name))
  }
}

function decode(value) {
  return JSON.parse(value.replace(/\\(\\|[0-9]{1,3})/g, (s, n) =>
    n === "\\" ? s : "\\u" + Number(n).toString(16).padStart(4, "0")))
}
for (const file of files.values()) {
  const source = read(file)
  for (const [, key, value] of source.matchAll(/\b_T\(\s*("(?:[^"\\]|\\.)*")\s*,\s*("(?:[^"\\]|\\.)*")\s*\)/g)) {
    english.set(decode(key), decode(value))
  }
}

function save(locale, table) {
  const entries = ['msgid ""', 'msgstr ""', '"Language: ' + locale + '\\n"', '"Content-Type: text/plain; charset=UTF-8\\n"', ""]
  for (const [key, value] of table) {
    if (!key) continue // The empty msgid is the PO header.
    entries.push("msgid " + JSON.stringify(key), "msgstr " + JSON.stringify(value), "")
  }
  writeFileSync(join(root, "godot/translations", locale + ".po"), entries.join("\n"))
}
save("en", english)
console.log("en", english.size)
for (const [locale, name] of Object.entries({ zh:"chinese", fr:"french", de:"german", ru:"russian" })) {
  const source = read(join(original, "project/localization", name + "_keys.lua"))
  const table = new Map()
  for (const line of source.slice(source.indexOf("{") + 1, source.lastIndexOf("}")).trim().split(/\r?\n/)) {
    const match = line.match(/^\s*(?:\[(".*?")\]|([^\s]+)) = (".*"),?$/)
    if (!match) throw new Error(line)
    table.set(match[1] ? decode(match[1]) : match[2], decode(match[3]))
  }
  const keys = table.size
  for (const [id, text] of english) {
    if (table.has(id) && !table.has(text)) table.set(text, table.get(id))
  }
  save(locale, table)
  console.log(locale, keys, "aliases", table.size - keys)
}
