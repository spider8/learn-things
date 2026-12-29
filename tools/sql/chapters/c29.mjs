// Capítulo 29, replicação: o que o PostgreSQL 19 mudou em esperar a réplica, replicar sequências e ligar a
// decodificação lógica.
import { drawing, quiz, svgFigure } from './marks.mjs';

export const edits = [
  {
    find: svgFigure('Fluxo da replicação física por streaming'),
    replace: `<p>Os dois lados leem a mesma sequência de bytes, e o que muda é até onde cada um chegou. A réplica reporta três posições: o que já <strong>gravou</strong>, o que já está seguro <strong>em disco</strong> (<em>flush</em>) e o que já <strong>reaplicou</strong> (<em>replay</em>). A distância de cada uma até o <em>insert</em> do primário é um tipo de atraso, e cada tipo se acumula num disco diferente.</p>
${drawing('wal-tape', 'De quem é o disco que enche',
      'Todo mundo lê a mesma fita. Quem está mais atrás decide o quanto dela ainda precisa ser guardado, e em qual disco.')}`,
  },
  {
    find: `<li><code>XLOG FPI_FOR_HINT</code>: imagens de página por causa de <em>hint bits</em>. Este banco`,
    replace: `<li><code>XLOG FPI_FOR_HINT</code> pode aparecer também: são imagens de página por causa de <em>hint bits</em>, e dependem de a página ter recebido um deles pouco antes. Este banco`,
  },
  {
    find: `é usar <code>synchronous_commit = remote_apply</code> só nas transações cujo resultado o usuário vai ler em seguida, com uma réplica síncrona dedicada.</p>`,
    replace: `é usar <code>synchronous_commit = remote_apply</code> só nas transações cujo resultado o usuário vai ler em seguida, com uma réplica síncrona dedicada.</p>
<p>O PostgreSQL 19 trouxe o comando. Na réplica, <code>WAIT FOR LSN '0/306EE20' WITH (TIMEOUT '500ms', NO_THROW)</code> dorme até o ponto pedido ser reaplicado e devolve <code>success</code>, ou avisa que o tempo acabou. O token continua sendo da aplicação; o laço de consultas é que some.</p>`,
  },
  {
    find: `<li><code>wal_level = logical</code> no publicador. Acrescenta ao WAL a informação necessária para reconstruir linhas (em especial, a chave da linha antiga em updates e deletes).</li>`,
    replace: `<li><code>wal_level = logical</code> no publicador. Acrescenta ao WAL a informação necessária para reconstruir linhas (em especial, a chave da linha antiga em updates e deletes). Mudar esse parâmetro exige reiniciar. No PostgreSQL 19, com <code>wal_level = replica</code>, o servidor sobe sozinho para <code>logical</code> quando nasce o primeiro slot lógico, e volta quando o último some; <code>effective_wal_level</code> mostra em qual está.</li>`,
  },
  {
    find: `e o primeiro <code>INSERT</code> depois do switchover tenta usar um id que já existe. Gere os comandos a partir do antigo:</p>`,
    replace: `e o primeiro <code>INSERT</code> depois do switchover tenta usar um id que já existe. Entre dois servidores 19 ou mais novos, uma publicação <code>FOR ALL SEQUENCES</code> leva os valores, e <code>ALTER SUBSCRIPTION … REFRESH SEQUENCES</code> os atualiza na hora da troca. Eles não seguem o antigo continuamente, então o passo continua existindo. Se o antigo é 18 ou menos, gere os comandos a partir dele:</p>`,
  },
  {
    find: `DDL e sequências não são replicados.</li>`,
    replace: `DDL não é replicado, e sequências, só a pedido e a partir do PostgreSQL 19.</li>`,
  },
  {
    find: `clientes só escrevem no nó que o DCS diz ser líder.</li>
</ul>`,
    replace: `clientes só escrevem no nó que o DCS diz ser líder.</li>
</ul>
${drawing('leader-lease', 'A chave vence, e quem estava com ela já parou',
  'O segredo não é promover rápido. É ter certeza de que o antigo já parou.')}`,
  },
  {
    find: `<p>As técnicas, da mais simples à mais precisa:</p>`,
    replace: `${drawing('read-your-writes', 'Salvar e ler de volta',
  'O usuário não quer o dado mais novo. Quer um que inclua o que ele acabou de escrever.')}
<p>As técnicas, da mais simples à mais precisa:</p>`,
  },
  {
    find: `há menos WAL para reaplicar.</p>`,
    replace: `há menos WAL para reaplicar.</p>
${drawing('pitr-timeline', 'Voltar para um minuto antes do erro',
  'O backup diz de onde começar; o WAL, até onde dá para ir. O alvo fica um instante antes do erro.')}`,
  },
  {
    find: `</section>
<section class="sec" id="c29-7">`,
    replace: `${quiz({
      id: 'c29-q8',
      question: `O backup de domingo começa no segmento 101 do WAL e termina no 103. O de quarta começa no 160 e termina no 162. O arquivo tem os segmentos de 101 a 140 e de 142 a 200: o 141, de terça, nunca chegou. Para que instantes dá para restaurar?`,
      right: `Do fim do backup de domingo até o fim do segmento 140, e do fim do backup de quarta até o fim do 200.`,
      wrong: [
        `Qualquer instante de domingo até o fim do segmento 200, menos o que está no 141.`,
        `Só até o fim do segmento 140: depois de um buraco, nada mais serve.`,
        `Só do fim do backup de quarta em diante: o de domingo perdeu a validade com o buraco.`,
      ],
      why: `<p>O WAL é uma sequência de mudanças sobre a página como ela estava, e não dá para pular uma. Partindo de domingo, o servidor aplica até o 140 e para. Do 142 em diante, os segmentos existem e não servem a esse backup. O de quarta não precisa do 141, porque começa depois dele. Por isso a pergunta certa sobre o arquivo não é "há backup de ontem?", e sim "que trechos contínuos de WAL saem de cada backup?", e só um restore de ensaio a responde.</p>`,
    })}
</section>
<section class="sec" id="c29-7">`,
  },
  {
    find: `para telemetria, na mesma instância:</p>`,
    replace: `para telemetria, na mesma instância. A <a href="#c18-4">figura do capítulo 18</a> mostra até onde o WAL já chegou quando o <code>COMMIT</code> volta, em cada nível, e o que sobra se tudo cair ali.</p>`,
  },
  {
    find: `segura o <em>xmin horizon</em> do banco`,
    replace: `segura o <a href="#c19-9">horizonte xmin</a> do banco`,
  },
];
