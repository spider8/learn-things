# O que ficou fora do escopo

Cinco coisas que os specs anteriores deixaram de fora, agora feitas:

1. o PostgreSQL instalado com o app aberto funciona sem reabrir o app;
2. a palavra buscada no ⌘K aparece grifada na tela que o resultado abre;
3. os cursos aparecem no Spotlight do Mac;
4. marcadores de seção, e o marcador na barra lateral de cada curso;
5. exportar marcadores e anotações.

Cada item tem uma decisão recomendada no fim. A ordem das fases está em "Fases".

## 1. PostgreSQL sem reabrir o app

Hoje a libpq é ligada de forma fraca (`-weak-lpq` no `Package.swift`) e só carrega na abertura.
Quem instala o PostgreSQL com o app aberto vê o banner "O PostgreSQL já está instalado" com
"Reabrir o app" (`PostgresServer.Failure.installedAfterLaunch`, `AppRelaunch` no LearnUI).

**O que muda:** o SQLCore carrega a libpq com `dlopen` na hora de subir o servidor, e não mais o
dyld na abertura do app. Depois de `brew install postgresql@18`, "Tentar de novo" sobe o banco.

- **`SQLCore/Postgres/LibPQ.swift`:** abre
  `<prefixo>/opt/postgresql@18/lib/postgresql/libpq.5.dylib`, com os mesmos dois prefixos de
  `PostgresServer.candidates` (`/opt/homebrew` e `/usr/local`). Pega com `dlsym` as 24 funções
  que o `PGConnection` usa (`PQconnectdbParams`, `PQexec`, `PQgetvalue`…), cada uma como
  `@convention(c)`. Também declara em Swift as constantes que o código usa (`CONNECTION_OK`,
  `PGRES_TUPLES_OK`…).
- **Quando carrega:** uma vez que deu certo, a biblioteca fica carregada até o app sair (nunca
  `dlclose`). Quando não deu certo, nada fica guardado, e cada "Tentar de novo" procura de novo.
- **Sai o módulo `CLibPQ`,** que incluía o `libpq-fe.h` do Homebrew, e saem as `linkerSettings`
  do SQLCore. Com isso:
  - o app compila num Mac sem PostgreSQL;
  - o aviso do `ld` sobre a libpq "built for newer version" some do build;
  - o `otool` não mostra mais `LC_LOAD_WEAK_DYLIB`.
- **Sai o caminho de reabrir:**
  - `Failure.installedAfterLaunch`;
  - `DatabaseService.needsRelaunch` e o botão "Reabrir o app" do banner;
  - `PostgresServer.isLibpqLoaded`;
  - `LearnUI/Relaunch.swift` (`AppRelaunch`), que só o SQL usa.
- **Mensagens:** o "depois reabra o app" de `.noHomebrew` e `.notInstalled` vira "depois clique
  em Tentar de novo".
- **Erro novo:** com o `postgres` instalado e a libpq faltando (o caso que dava SIGSEGV), um erro
  próprio diz o caminho em que a biblioteca foi procurada.
- **Testes:**
  - todas as funções são achadas na libpq instalada;
  - um prefixo sem a biblioteca dá o erro, sem travar o app;
  - a suíte do SQL inteira passa pela libpq carregada assim.

## 2. A palavra buscada grifada na tela

Ao abrir um resultado do ⌘K, a tela aberta grifa cada ocorrência das palavras buscadas.

**Por que dá para fazer uma vez só:** os quatro leitores desenham o texto de jeitos diferentes,
mas por baixo de todos há um `Text(AttributedString)` montado em poucas peças:

| Curso | Prosa | Código |
|---|---|---|
| SQL, Parsers | `RichTextView` (LearnUI) | `CodeBlock` de cada um |
| Rust, Go, Shell, TCP | `MarkdownText` (LearnUI) | `CodeBlock` do CodeUI; caixa de texto do TCP |

**Como funciona:**

- **Um valor de ambiente, `searchHighlight`, no LearnUI:** as palavras da busca, já dobradas. O
  app o põe em volta de `host.makeRoot()`, como já faz com o botão de marcador.
- **Uma função só, no LearnCore, diz onde grifar.** Recebe as palavras e um texto e devolve onde
  elas caem nele. Usa a mesma regra da busca: sem maiúsculas nem acentos, cada palavra casando
  com o começo de uma palavra do texto. Ela sai do `SearchIndex.snippet`, que já faz isso para o
  negrito do trecho no painel, e ganha testes próprios.
- **Uma função no LearnUI aplica o grifo** a um `AttributedString`. Chamam essa função as
  peças que montam texto: `RichTextView`, `MarkdownText`, os quatro `CodeBlock` e a caixa de
  código do TCP.

**Aparência:** fundo `NSColor.findHighlightColor` (o amarelo do Buscar do Safari e do Xcode) com
o texto em preto, no escuro e no claro. Um texto claro sobre amarelo não se lê.

**O que é grifado:**

- Entra: prosa, títulos, listas, tabelas, `código` no meio do texto e blocos de código. O índice
  da busca inclui o código dos blocos, e uma palavra achada lá tem de aparecer grifada.
- Fica sem grifo: figuras, diagramas, editores e a grade de resultados do SQL.

**Quanto tempo o grifo fica:**

- Fica até sair da tela, isto é, até a rota do curso mudar, até abrir outro curso ou outra
  página do app, ou até uma busca nova.
- Voltar à tela depois não traz o grifo de volta.
- Um resultado de anotação não grifa nada, porque o texto achado está na anotação, e não na
  página.

**Âncoras nas leituras do TCP:** hoje um resultado na seção 4 de uma leitura abre a leitura no
topo, e o grifo ficaria fora da vista.

- A `ReadingView` já rola até um título pelo `readingJump`, que o sumário usa.
- Os documentos da busca do TCP passam a levar o título da seção como âncora, como nos cursos
  de código.
- `TCPHost.open(route:anchor:)` passa a usar essa âncora.
- O pedido feito antes de a página existir espera o layout, como no `ChapterView` do CodeUI.

## 3. Spotlight

Com a opção ligada, os mesmos documentos do ⌘K (seções, exercícios, leituras, checkpoints) entram
no Spotlight do Mac, no idioma do app. Um clique num resultado abre o Learn Things no trecho, como
um resultado do ⌘K.

**O que se ganha e o que se perde.** É a decisão que a busca deixou para depois:

- **A favor:**
  - acha "skip locked" sem abrir o app antes;
  - as anotações, se entrarem (decisão 3b), ficam ao lado das do app Notas.
- **Contra:**
  - o conteúdo dos cursos aparece fora do app, misturado a arquivos, apps e mensagens;
  - são uns 1.500 documentos, com palavras comuns ("index", "lock", "transação"), que passam a
    disputar lugar com o que se procura no Mac;
  - as anotações, que hoje só se veem dentro do app, passariam a aparecer no Spotlight de quem
    usa o Mac;
  - o app é assinado ad hoc, e o Spotlight pode tratar mal um app sem assinatura de
    desenvolvedor. Isso só se confirma na VM. Se não funcionar lá, eu paro e conto, em vez de
    insistir.

**Como funciona:**

- **A opção:** um item de marcar no menu do app, "Mostrar os cursos no Spotlight". O app não tem
  janela de Ajustes, e esse é o lugar de "Zerar o progresso". A escolha fica gravada no
  `UserDefaults` (`spotlightIndexing`).
- **Ligar:** monta os documentos fora da thread principal, com os mesmos `CourseEntry.search` do
  ⌘K, e os entrega ao `CSSearchableIndex.default()`.
  - Cada item tem a chave `curso/rota#âncora`, o título, o lugar ("SQL · 20. Locks") e o texto.
  - Os itens de cada curso ficam juntos num grupo do índice (`domainIdentifier` = o curso).
- **Desligar:** apaga todos os itens do app (`deleteAllSearchableItems`).
- **Trocar de idioma:** os itens são apagados e entram de novo no outro idioma. São só os do
  idioma do app, para o mesmo trecho não aparecer duas vezes.
- **O conteúdo mudou numa versão nova:** o app guarda um número de versão do índice e refaz
  tudo na abertura quando ele muda.
- **Abrir pelo Spotlight:** o `NSUserActivity` `CSSearchableItemActionType` traz a chave do item.
  O app a lê com `onContinueUserActivity` e chama `Library.open` com o curso, a rota e a âncora,
  o mesmo caminho de um resultado do ⌘K.
  - O grifo do item 2 não entra aqui, porque o Spotlight não diz ao app o que foi digitado.
- **Anotações (decisão 3b):** se entrarem, cada tela com anotação é um item, atualizado com o
  mesmo atraso da gravação e apagado quando a anotação some.

## 4. Marcadores de seção e o marcador na barra lateral

Hoje o marcador é da tela inteira. Agora também uma **seção** de um capítulo ou leitura pode ser
marcada. As telas e as seções marcadas aparecem na barra lateral de cada curso.

### A âncora de uma seção

A âncora tem de ser a mesma nos dois idiomas, porque `notes.json` é um arquivo só para os dois.

| Curso | Âncora | Exemplo |
|---|---|---|
| SQL | o id da seção, que já é o mesmo nos dois idiomas | `c20-5` |
| Parsers | o `id` do título no HTML do capítulo | o que a busca já usa |
| Rust, Go, Shell, TCP | a posição do `##` na página | `s4` |

- Nos cursos de código e no TCP, a âncora da busca é o texto do título, que muda com o idioma.
  Por isso o marcador usa a posição do título na página.
- O teste de paridade dos cursos de código já garante o mesmo número de títulos nos dois idiomas.
  Ganha o mesmo teste para as leituras do TCP.
- Cada curso traduz a posição no texto do título para rolar até a seção.

### Na tela

- **No título:** ao passar o mouse sobre o título de uma seção, aparece à direita dele um botão
  com o símbolo `bookmark`.
  - Com a seção marcada, o botão fica sempre visível, em `bookmark.fill` na cor de destaque.
  - Um clique liga e desliga a marca.
  - O botão também está no rotor de acessibilidade, com o rótulo "Marcar a seção".
- **Leitores:** quem desenha o título é a peça de cada leitor:
  - `SectionTitle` do SQL;
  - o título do `ChapterBlockView` do Parsers;
  - o título do `MarkdownText`, para os cursos de código e o TCP.

  O botão é uma view só no LearnUI. As marcas chegam pelo ambiente, pelo mesmo caminho do grifo.
- **O ⌘D continua marcando a tela.** O popover do botão da barra ganha, embaixo da anotação, a
  lista das seções marcadas da tela. Um clique numa delas rola até a seção.
- **A seção só tem marcador, sem anotação própria.** A anotação continua sendo da tela.

### Na barra lateral de cada curso

- Uma linha (capítulo, leitura, exercício, checkpoint) com a tela marcada ou com alguma seção
  marcada mostra um `bookmark.fill` pequeno, na cor secundária. Ele fica à direita do título,
  antes do sinal de feito.
- A anotação sozinha não põe nada na linha, para a barra lateral não encher de símbolos.
- São quatro barras laterais: SQL, Parsers, CodeUI (Rust, Go e Shell) e TCP. As quatro leem a
  mesma pergunta do ambiente: "esta rota tem marcador?".

### Em disco

A seção marcada fica na entrada da tela, num campo novo:

```json
"sql/chapter:c20": { "bookmarked": false, "sections": ["c20-5"], "text": "", … }
```

- Um `notes.json` antigo, sem o campo, continua lendo igual.
- Uma tela fica no arquivo enquanto tiver marcador, anotação ou seção marcada.

### Na página Marcadores e notas

- Cada seção marcada é uma linha, embaixo da tela dela, com o título da seção e "20. Locks"
  como lugar.
- Um clique abre a tela já na seção.
- No clique direito, "Tirar marcador".
- O filtro Marcadores mostra as telas e as seções marcadas.
- A contagem da barra lateral do app soma as duas coisas.
- **Os títulos das seções** vêm do catálogo de lugares. `CoursePlace` ganha as seções de cada
  tela (âncora e título no idioma), montadas com os mesmos carregadores da busca.
- Uma âncora que a tela não tem mais fica na lista com o id cru em cinza, como já acontece com
  uma tela desconhecida.

## 5. Exportar marcadores e anotações

- **Onde:** Arquivo ▸ "Exportar marcadores e notas…" (⇧⌘E) e um botão com
  `square.and.arrow.up` na barra da página Marcadores e notas. Os dois ficam desligados sem nada
  para exportar.
- **O painel de salvar:** um `NSSavePanel` com o nome sugerido "Learn Things — marcadores e
  notas 2026-12-14.md".
- **Formato:** um Markdown no idioma do app.
  - Um `##` por curso, na ordem dos cursos.
  - Dentro do curso, um `###` por tela, na ordem do curso, e não na da edição: quem lê o arquivo
    quer seguir o curso.
  - Embaixo de cada tela vêm:
    - "Marcada", se a tela tem marcador;
    - as seções marcadas, em lista;
    - a anotação como citação (`> `), com o texto como foi escrito;
    - a data da última edição.
  - Uma tela que o curso não conhece mais sai com o id cru.
- **A peça:** `NotesExport.markdown(...)` no LearnCore, uma função pura com testes:
  - a ordem;
  - a anotação com várias linhas e com `#` e `>` no começo de uma linha;
  - tela desconhecida;
  - os dois idiomas;
  - sem nada para exportar.
- **Fica de fora:** importar o arquivo de volta. O `notes.json` em Application Support já é o
  backup que se pode copiar.

## Fases

Cada fase termina com:

- `swift build` sem avisos novos;
- `swift test` inteiro;
- a conferência na VM, nas telas que mudaram, no escuro e no claro, no tamanho padrão e no
  mínimo, em inglês e português;
- commit e push na `main`.

1. **libpq com `dlopen`** (item 1).
   - O código: `LibPQ.swift`; tirar o `CLibPQ` e as flags do `Package.swift`; tirar o caminho
     de reabrir; as mensagens novas.
   - Na VM:
     1. Abrir o app no SQL com o PostgreSQL instalado.
     2. Fechar o app, rodar `brew uninstall postgresql@18`, abrir o app e ver o banner de
        instalar.
     3. Com o app aberto, rodar `brew install postgresql@18` e clicar em "Tentar de novo": o
        banco tem de subir sem reabrir o app.
     4. Rodar uma consulta.
     5. Deixar o PostgreSQL instalado no fim.
   - Também: o app compila sem o `libpq-fe.h`, e o `otool` não mostra a libpq.
2. **Grifo da busca e âncoras do TCP** (item 2).
   - Os testes: a função de onde grifar; as âncoras do TCP existem nas leituras.
   - Na VM, uma busca em cada um dos seis cursos, com o grifo visto no texto, num bloco de código
     (SQL e Rust) e num título. Também: o grifo some ao trocar de tela, e um resultado do TCP
     abre na seção.
3. **Marcadores de seção e barra lateral** (item 4).
   - Os testes: `PageNotes` com seções (gravar, ler arquivo antigo, tela só com seção); as âncoras
     de seção existem nos dois idiomas em todos os cursos; os títulos das seções no catálogo.
   - Na VM:
     - marcar uma seção em cada um dos quatro leitores;
     - trocar de idioma e ver a mesma marca;
     - o símbolo na barra lateral dos quatro tipos de barra;
     - a página com as seções, abrir uma, tirar uma;
     - o popover com a lista de seções.
4. **Exportar** (item 5).
   - Os testes do `NotesExport`.
   - Na VM: exportar pelo menu e pelo botão, e abrir o arquivo para ler.
5. **Spotlight** (item 3), se aprovado.
   - Os testes: a chave do item vai e volta (`curso/rota#âncora`), e a versão do índice.
   - Na VM:
     - ligar a opção e achar uma seção do SQL no Spotlight;
     - clicar no resultado e ver o app abrir na seção;
     - trocar de idioma e ver os itens no outro;
     - desligar e ver os itens sumirem.
6. **Fechamento:**
   - README nos dois idiomas: grifo, seções, exportar, Spotlight;
   - `gotchas.md` com o que custou tempo;
   - `PLANO.md`;
   - as listas "Fora do escopo" desta skill (`trabalho-em-andamento.md`).

O Spotlight fica por último porque é o único com risco de não funcionar (a assinatura ad hoc) e o
único que depende de uma decisão sua sobre o que sai do app.

## Fora do escopo

- **Grifar um trecho qualquer do texto**, com seleção livre, como um marca-texto. A seção é a
  menor unidade marcável.
- **Anotação por seção.**
- **Importar o arquivo exportado.**
- **Exportar em PDF ou JSON.**
- **Grifo ao abrir pelo Spotlight**, porque o Spotlight não diz ao app o que foi digitado.
- **Os dois idiomas no Spotlight ao mesmo tempo.**

## Decisões

Aguardando aprovação. Para cada uma, a recomendação vem primeiro.

1. **libpq por `dlopen` e o fim de "Reabrir o app"?** Recomendo que sim, tirando também o
   `CLibPQ` e o header do Homebrew do build. Fica um arquivo com 24 declarações de função, em
   troca de não precisar reabrir o app e de compilar num Mac sem PostgreSQL.
2. **Grifo:**
   - **Grifar também dentro dos blocos de código?** Recomendo que sim, porque a busca acha
     palavras dentro deles.
   - **Até quando o grifo fica?** Recomendo até sair da tela.
3. **Spotlight**, a decisão que a busca deixou para você:
   - **3a. Construir?** Recomendo que sim, como opção desligada até você ligar, no menu do app.
     Com ela desligada, nada sai do app. As alternativas são construir já ligado ou não
     construir.
   - **3b. As anotações entram junto?** Recomendo que não. Os cursos são conteúdo público (o
     repositório é público); as anotações são suas, e aparecer no Spotlight é exatamente o que a
     busca deixou de fora de propósito. Se quiser, entram depois, com uma segunda opção.
4. **Marcadores de seção:**
   - **A âncora pela posição do título** (`s4`) nos cursos de código e no TCP? Recomendo que
     sim, porque o texto do título muda com o idioma.
   - **O botão que aparece ao passar o mouse sobre o título?** Recomendo que sim.
   - **Só marcador, sem anotação por seção?** Recomendo só marcador.
5. **Barra lateral:**
   - **O símbolo para a tela marcada e para a tela com seção marcada?** Recomendo que sim.
   - **Um símbolo para a anotação sozinha?** Recomendo que não.
6. **Exportar:**
   - **Em Markdown, na ordem do curso?** Recomendo que sim, porque se lê e se cola em qualquer
     lugar.
   - **Importar?** Recomendo que não.
