// Roda cenários da rede de bolso no Node, com a pilha de referência, e resume cada execução.
// Uso: node tools/tcp/sim.mjs perda desafio-perdas   (sem argumentos, roda todos)
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const root = new URL('../../Resources/tcp/', import.meta.url).pathname;
const read = p => readFileSync(root + p, 'utf8');
const compiler = vm.createContext({});
vm.runInContext('var self = this;', compiler);
vm.runInContext(read('../shared/js/sucrase.js'), compiler);
const strip = c => compiler.__tsStrip(c);
const source = ['stack', 'http', 'net'].map(n => strip(read(`js/${n}.ts`))).join('\n');

const fresh = () => {
  const ctx = vm.createContext({});
  vm.runInContext(source, ctx);
  return ctx;
};
const names = process.argv.slice(2);
const all = names.length ? names : vm.runInContext('__net.scenarios()', fresh()).map(s => s.id);

for (const name of all) {
  const out = JSON.parse(vm.runInContext(`__net.run(${JSON.stringify(name)}, [])`, fresh()));
  // O roteador põe o mesmo segmento num quadro novo em cada enlace: só conta o que saiu de quem o escreveu.
  const ipOf = Object.fromEntries(out.topology.nodes.flatMap(n => n.ifaces.map(i => [i.mac, i.ip])));
  const retx = out.frames.filter(f => f.tcp?.retransmit && ipOf[f.src] === f.ip.src).length;
  const drops = out.events.filter(e => e.kind === 'drop').length;
  console.log(`${name}: ${out.status} em ${out.endedAt} ms, ${out.events.length} eventos, ${retx} retransmissões, ${drops} perdas`);
  for (const f of out.flows) {
    console.log(`  ${f.client} → ${f.dst}: ${f.delivered}/${f.bytes} B${f.intact ? ', íntegros' : ''}${f.expectFailure ? ' (falha esperada)' : ''}`);
  }
  for (const f of out.flows.filter(f => f.http)) {
    console.log('  ' + JSON.stringify(f.http.response.slice(0, 400)));
  }
  if (out.crash) console.log('  quebrou:', out.crash.message);
}
