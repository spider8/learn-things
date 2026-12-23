// O que a correção dos exercícios do guia cobra além do HTML de origem: tools/sql/checks/cNN.json,
// um arquivo por capítulo, { "<id>": { … } }.
//   cases     cenários extras: { pt, en, setup?, verify? }. A resposta e a solução rodam em cada um,
//             depois de `setup`, e têm de bater. `pt`/`en` completam "Fizemos também um teste …, e nele ela falha.".
//             `says` troca essa mensagem por uma frase pronta: lista de { column?, pt, en }. Vale a
//             primeira cuja `column` do verify diferiu (sem `column`, qualquer diferença), e `{coluna}`
//             no texto vira o valor que saiu para o aluno. Use quando o verify mede a resposta: ele
//             nunca viu as colunas, e a comparação das linhas não diz nada.
//   expectOn  (check error) expressão regular que a mensagem ou o detalhe do erro precisa conter
//   expectIn  (check error) lista de expressões regulares que o comando que falhou precisa conter, em
//             qualquer caixa: a mensagem não separa um INSERT de um UPDATE
//   set       troca um campo de correção do exercício (só os de SETTABLE)
//   rejects   respostas erradas que a correção tem de recusar
//   accepts   respostas certas, diferentes da solução, que ela tem de aceitar
// `rejects` e `accepts` não vão para o app: são lidos pelos testes.
import { readdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const directory = join(dirname(fileURLToPath(import.meta.url)), 'checks');
const FIELDS = ['cases', 'expectOn', 'expectIn', 'set', 'rejects', 'accepts'];
const SETTABLE = ['ordered', 'names', 'forbid', 'expect', 'alsoResult', 'verify', 'target'];

export function loadChecks() {
  const all = new Map();
  for (const file of readdirSync(directory).filter((f) => f.endsWith('.json')).sort()) {
    for (const [id, check] of Object.entries(JSON.parse(readFileSync(join(directory, file), 'utf8')))) {
      const fail = (why) => { throw new Error(`${file}, ${id}: ${why}`); };
      if (`${id.split('-')[0]}.json` !== file) fail('está no arquivo de outro capítulo');
      for (const k of Object.keys(check)) if (!FIELDS.includes(k)) fail(`campo desconhecido: ${k}`);
      for (const k of Object.keys(check.set ?? {})) if (!SETTABLE.includes(k)) fail(`set não troca ${k}`);
      for (const c of check.cases ?? []) {
        if (!c.pt?.trim() || !c.en?.trim()) fail('todo caso tem pt e en');
        if (/[.\s]$/.test(c.pt) || /[.\s]$/.test(c.en)) fail('o título do caso não termina em ponto');
        if (!c.setup && !c.verify) fail('caso sem setup nem verify');
        for (const r of c.says ?? []) {
          if (!r.pt?.trim() || !r.en?.trim()) fail('todo says tem pt e en');
          const names = (t) => [...t.matchAll(/\{(\w+)\}/g)].map((m) => m[1]).sort().join();
          if (names(r.pt) !== names(r.en)) fail('says cita colunas diferentes em pt e en');
          for (const name of [r.column, ...names(r.pt).split(',')].filter(Boolean)) {
            if (!c.verify?.includes(name)) fail(`says cita ${name}, que o verify não devolve`);
          }
        }
      }
      all.set(id, check);
    }
  }
  return all;
}
