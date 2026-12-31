// Runs one scenario of the full path in Node, without the app, and prints its log.
//
//   node tools/tcp/path.mjs ping
//   node tools/tcp/path.mjs book --faults late,flip --lang pt
//   node tools/tcp/path.mjs page -q            only the outcome

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

const js = join(dirname(fileURLToPath(import.meta.url)), '../../Resources/tcp/js');
const args = process.argv.slice(2);
const option = (name, fallback) => (args.includes(name) ? args[args.indexOf(name) + 1] : fallback);
const scenario = args[0];

const compiler = vm.createContext({});
vm.runInContext('var self = this;', compiler);
vm.runInContext(readFileSync(join(js, '../../shared/js/sucrase.js'), 'utf8'), compiler);

const context = vm.createContext({});
for (const name of ['stack', 'http', 'bits', 'wire', 'driver', 'net', 'path']) {
  vm.runInContext(compiler.__tsStrip(readFileSync(join(js, name + '.ts'), 'utf8')), context, { filename: name + '.ts' });
}
if (!scenario) {
  console.error('usage: node tools/tcp/path.mjs <' + vm.runInContext('__path.scenarios', context).join('|') + '> [--faults late,hold,short,flip] [--lang en|pt] [-q]');
  process.exit(2);
}
const call = [scenario, [], option('--lang', 'en'), option('--faults', '')].map(a => JSON.stringify(a)).join(', ');
const run = JSON.parse(vm.runInContext(`__path.run(${call})`, context));
if (!args.includes('-q')) {
  for (const e of run.events) {
    const ring = slots => slots.map(s => ({ empty: '.', card: 'c', done: 'd' })[s.state]).join('');
    console.log(`${(e.t / 1000).toFixed(3).padStart(10)}  ${e.layer.padEnd(9)} ${ring(e.send)} ${ring(e.receive)} ${e.interrupts ? 'on ' : 'off'} ${e.bad ? '!' : ' '} ${e.title}${e.detail ? ' (' + e.detail + ')' : ''}${e.frame === null ? '' : ' #' + e.frame}`);
  }
}
console.log(run.ok ? 'ok' : 'NOT OK', run.text, run.crash ?? '', JSON.stringify(run.counters), run.events.length + ' events');
