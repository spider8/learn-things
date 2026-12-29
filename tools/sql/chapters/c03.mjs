import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c03-4: o contrário de `old IS NULL` não é `old IS NOT NULL`
  {
    find: '<code>old IS NULL</code> diz se a linha foi inserida ou atualizada. Antes do PostgreSQL 18,',
    replace: '<code>old IS NULL</code> diz se a linha foi inserida ou atualizada. Para perguntar o contrário, use a chave: <code>old.sku IS NOT NULL</code>. <code>old IS NOT NULL</code> só é verdadeiro quando <em>todas</em> as colunas são não nulas (capítulo 1), e uma linha do catálogo com <code>atualizado_em</code> nulo responderia falso. Antes do PostgreSQL 18,',
  },
  // c03-5: a pergunta "qual?" ganha resposta
  {
    find: svgFigure('Uma linha do catálogo casa com duas linhas de reajuste'),
    replace: drawing('update-from-double-match', 'Uma linha do catálogo, duas da origem', 'Troque a ordem das linhas da origem: o <code>UPDATE … FROM</code> muda de resultado e não avisa. O <code>MERGE</code> e a subconsulta recusam; agregar antes acaba com a dúvida.'),
  },
  // c03-7: a corrida, em raias
  {
    find: 'executa a ação alternativa sobre a linha existente, sem janela para outra transação no meio.</p>\n',
    replace: 'executa a ação alternativa sobre a linha existente, sem janela para outra transação no meio.</p>\n\n'
      + drawing('upsert-race', 'Duas visitas ao mesmo tempo', 'Entre o <code>SELECT</code> e a gravação cabe outra transação. Com <code>ON CONFLICT</code>, quem decide é o índice único, e a segunda sessão espera a primeira terminar.') + '\n',
  },
  // c03-8: três grupos, e a ordem das cláusulas
  {
    find: '1 e 3 caíram no <code>DO NOTHING</code> e não aparecem. A ordem das cláusulas <code>WHEN MATCHED</code> importa: a condicional vem antes da incondicional.</p>\n',
    replace: '1 e 3 caíram no <code>DO NOTHING</code> e não aparecem. A ordem das cláusulas <code>WHEN MATCHED</code> importa: a condicional vem antes da incondicional. Ao contrário, o PostgreSQL recusa o comando com <code>42601</code>, porque a segunda cláusula nunca seria alcançada.</p>\n\n'
      + drawing('merge-match', 'Três grupos, uma cláusula para cada linha', 'Cada linha cai em um de três grupos: casou, só na origem, só no alvo. Dentro do grupo vale a primeira cláusula <code>WHEN</code> que serve. A figura compara só o preço.') + '\n',
  },
  // c03-9: os dois caminhos, vistos por uma transação antiga
  {
    find: '<td>Sim, no PostgreSQL (pode ser revertido)</td></tr>\n  </tbody>\n</table>\n',
    replace: '<td>Sim, no PostgreSQL (pode ser revertido)</td></tr>\n  </tbody>\n</table>\n\n'
      + drawing('delete-vs-truncate', 'O que fica no disco', 'O <code>DELETE</code> marca as linhas e deixa o espaço; o <code>TRUNCATE</code> troca o arquivo, e quem ainda não tinha lido a tabela a vê vazia.') + '\n',
  },
  // c03-10: a foto única
  {
    find: 'a única forma de passar dados entre eles é pelo <code>RETURNING</code>.</p>\n',
    replace: 'a única forma de passar dados entre eles é pelo <code>RETURNING</code>.</p>\n\n'
      + drawing('cte-one-snapshot', 'Uma foto para a instrução inteira', 'Todas as partes de um <code>WITH</code> leem a mesma foto. O que uma grava só chega à outra pelo <code>RETURNING</code>.') + '\n',
  },
  // c03-11: o limite do ON_ERROR
  {
    find: 'pula linhas com erro de conversão de tipo (não de constraint) e informa quantas pulou.</li>',
    replace: 'pula linhas com erro de conversão de tipo (não de constraint) e informa quantas pulou. Sozinha, a opção é perigosa: um arquivo no formato errado “carrega” zero linhas com sucesso. O PostgreSQL 18 acrescentou <code>REJECT_LIMIT n</code>, que aborta quando as recusadas passam de <em>n</em>.</li>',
  },
  {
    find: `Não respeita snapshots: uma`,
    replace: `Não respeita <em>snapshots</em>, a foto dos dados que cada transação enxerga: uma`,
  },
  {
    find: `com um único snapshot, e`,
    replace: `com um único snapshot (<a href="#c19-2">capítulo 19</a>), e`,
  },
  {
    find: `a diferença decide se a linha da Úrsula aparece em branco ou some:`,
    replace: `a linha da Úrsula sai nas três formas, e a diferença é o que a célula dela mostra: <code>NULL</code>, uma barra sozinha ou nada:`,
  },
];
