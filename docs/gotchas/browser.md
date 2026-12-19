# Gotchas do curso do navegador

O que custou tempo no curso "Navegador" (um motor de renderização do zero) e a regra que evita
repetir. Leia também o `gotchas.md` da raiz, que vale para todos os cursos. O spec é
`docs/navegador.md`.

## O juiz

- **Toda afirmação sobre o WebKit se confere no WebKit deste Mac.** `swift tools/browser/conform.swift
  500` compara 500 páginas aleatórias (árvore, estilos, caixas, quebras, trechos de texto e 40
  cliques por página); `--page x.html` mostra todas as diferenças de uma página; `--trees x.json`
  compara só a árvore de uma lista de trechos, que é como se conferem as entradas dos testes do
  tokenizador e da árvore. `swift tools/browser/paint.swift 200` compara os pixels da lista de
  pintura com os do WebKit, e `swift tools/browser/fonts.swift --check` a tabela de fontes com o
  CoreText.
- **O juiz mora em `testkit.ts` (`webkitDifferences`), não no script.** O `conform.swift` e os
  testes do repositório usam a mesma função; os testes julgam as páginas gravadas em
  `webkitcases.ts` sem abrir o WebKit. Mudou o motor de um jeito que muda a saída: rode o conform,
  e regrave com `--write 6` só se as 500 páginas baterem.
- **A lista de propriedades da foto é `WEBKIT_PROPS`, em `testkit.ts`.** O `conform.swift` a lê de
  lá ao montar o script que roda no WebKit; os elementos gravados são arrays nessa ordem. Com
  objetos, 16 páginas davam 1,5 MB.
- **Uma entrada de teste que o WebKit trata fora do subconjunto não serve.** `<td>` fora de uma
  tabela some da árvore do WebKit; `&not` está na tabela de nomes de verdade e não na do curso.
  Troque a entrada, não o motor.

## O que o WebKit faz e não está escrito em lugar nenhum

- **Layout em LayoutUnit: 1/64 de pixel, cortado para baixo** (`layoutUnit` em `kernel.ts`). Uma
  palavra cabe quando `layoutUnit(usado + largura - espaço final) <= largura`: corte, não
  arredondamento. As palavras se medem com o espaço que vem depois delas, e a linha quebra depois de
  um hífen.
- **As métricas da fonte são float32.** `ascent = f32(unidades * f32(tamanho) / upem)`, e a Times e
  a Helvetica ganham `floor((ascent + descent) * 0.15 + 0.5)` no ascent. O meio-entrelinha também é
  float32, as linhas se empilham em posições exatas, e só a altura do bloco vai para LayoutUnit.
- **`line-height` numérico multiplica o tamanho já cortado**: `layoutUnit(layoutUnit(fs) * fator)`.
  Em px, em ou % o valor fica exato, sem corte.
- **O kerning é entre glifos, e uma ligadura é um glifo.** "f" + "fi" usa o par "f"/"fi", e não o
  "f"/"f". A tabela grava o kerning em volta das ligaduras.
- **`b` e `strong` são `bolder`**: 400 vira 700 e 700 vira 900. A face em negrito vale de 600 para
  cima.
- **O clique é o quadrado do pixel**, e o texto vem antes das caixas, na área da fonte (da linha de
  base menos o ascent até mais o descent). Caixa vazia nunca é clicada; nada embaixo devolve o
  `html`. Sobra uma diferença em uns 40 mil cliques numa borda abaixo de 1/64, que o juiz perdoa
  quando o WebKit 0,03 px ao lado responde o mesmo que o motor.
- **Ao desenhar, as bordas dos retângulos e a linha de base vão para o pixel inteiro**; o x do texto
  não.
- **Um `<style>` antes do doctype liga o modo quirks.** Para tirar o sublinhado dos links na
  comparação de pixels, a regra vai no fim da página.

## O tokenizador

- **Um nome antigo sem `;` vale como prefixo**: `&copyx` é `©x`. Num atributo, não quando vem letra,
  dígito ou `=`.
- **`<!-->` e `<!--->` são comentários vazios**, e um comentário sem fim termina com a página, sem
  os um ou dois traços finais.
- **O fim da página fecha um `style` ou `title` aberto** antes de criar o `body`; sem isso o `body`
  ia parar dentro do `head`.
