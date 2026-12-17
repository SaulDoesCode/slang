// One source of library text for Studio and the documentation playground.
import { readFileSync, readdirSync } from 'node:fs'
const root = new URL('../../core/std/', import.meta.url)
export const modules = Object.fromEntries(readdirSync(root)
  .filter(name => name.endsWith('.s')).sort()
  .map(name => ['std/' + name, readFileSync(new URL(name, root), 'utf8')]))
export const librarySource = '// The s standard library as text, generated from core/std.\n' +
  'export const LIB = {\n' + Object.entries(modules)
    .map(([path, text]) => ' ' + JSON.stringify(path) + ': ' + JSON.stringify(text) + ',\n').join('') + '}\n'
