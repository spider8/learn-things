# Varredura do app em 23/12/2026

474 pontos encontrados usando o app como aluno, em cópias da build de 22/12 às 21:08 rodando numa VM. A varredura foi só catálogo. Depois dela, todos foram tratados, e cada item diz abaixo no que deu; os que só falavam do módulo do Scanner saíram com ele; a tabela conta o que foi encontrado, não o que resta.

| Parte do app | Críticos | Altos | Médios | Baixos | Total |
|---|---|---|---|---|---|
| App inteiro | 1 | 2 | 30 | 42 | 75 |
| Modo vim | 0 | 2 | 2 | 4 | 8 |
| TCP e HTTP | 0 | 2 | 7 | 14 | 23 |
| SQL | 0 | 17 | 37 | 52 | 106 |
| Parsers | 1 | 7 | 13 | 32 | 53 |
| Rust | 0 | 4 | 13 | 27 | 44 |
| Go | 0 | 4 | 8 | 12 | 24 |
| Shell | 0 | 4 | 6 | 24 | 34 |
| Banco de dados | 1 | 2 | 12 | 24 | 39 |
| Editor de texto | 1 | 1 | 6 | 13 | 21 |
| Navegador | 0 | 0 | 4 | 13 | 17 |
| Projeção 3D | 0 | 1 | 7 | 22 | 30 |
| **Total** | **4** | **46** | **145** | **279** | **474** |

**Gravidade.** Crítico: perde trabalho, trava ou corrompe dados. Alto: aceita resposta errada, recusa a certa, ensina errado ou esconde o progresso. Médio: atrapalha ou confunde. Baixo: polimento.

## Como foi feito

- 57 agentes Sonnet 5.6 (`claude-sonnet-5-6` em todos os registros) usaram o app por um controlador que lê a tela e envia cliques e teclas.
- Os 1.098 exercícios e etapas dos 10 cursos foram abertos por ao menos um agente. A orientação era errar e depois acertar cada um. Alguns foram resolvidos só com a dica ou a solução, e os sem correção automática só puderam ser marcados como feitos.
- Depois repeti com teclado e mouse reais, no app sem o controlador, os quatro críticos e parte dos altos. Cada item crítico ou alto diz se eu conferi ou se só os agentes viram. Os médios e baixos são, em geral, relato dos agentes.
- Achados repetidos foram juntados. Ainda pode haver um ou outro parecido.

### O que saiu da lista depois da conferência

- **“⌘Z não desfaz Restaurar nem Carregar no editor”:** desfaz.
- **“⌘↩ não responde nas previsões” e menus desligados:** funcionam.
- **Travamentos de 10 a 35 segundos:** eram a VM com dez cópias abertas. Com uma cópia só, abrir capítulos longos de SQL, abrir e fechar a solução e testar uma peça ocuparam o app por no máximo 0,3 s. O travamento do item 2 é outro caso, e é real.

### O que não foi testado

- VoiceOver ao vivo e navegação completa por Tab (só os rótulos de acessibilidade foram lidos).
- O SQL sem PostgreSQL instalado.
- O arquivo gerado por “Exportar página…” no Editor (o painel abre) e o “Exportar…” do Banco. A exportação do projeto Cargo gerou os arquivos certos.
- Todos os exemplos executáveis, um a um: foram rodados por amostra.

## Modo vim

**Funciona em todos os editores de texto do app. Os dois erros altos (itens 7 e 8) já foram corrigidos.** Os agentes compararam centenas de sequências com o `/usr/bin/vim`; repeti o essencial com teclado real em Rust e no editor de SQL.

| Editor | Resultado |
|---|---|
| Rust e Go: exercícios e Rascunho | Funciona com ressalvas |
| SQL: capítulos, prática, consultas, planos e concorrência | Funciona |
| Shell: exercícios e Rascunho | Funciona com ressalvas |
| Parsers: exercícios e gramática | Funciona com ressalvas; convive bem com o autocomplete |
| TCP, Banco, Editor, Navegador e Projeção: peças | Funciona com ressalvas |
| Previsões (só leitura) | Correto: não deixa editar |
| Editor de bolso | É outro editor, do próprio curso: ligar o vim do app não interfere nele |

As ressalvas valiam para todos, porque o motor é o mesmo: o `.` que duplicava linhas, a coluna errada do `j` e do `k` e o editor que continuava em Inserir depois de Restaurar, já corrigidos, e a linha vazia no fim do arquivo, que continua. Não foram testados: `f` com emoji e acentos por tecla morta.

## Críticos (4)

### App inteiro (1)

#### 1. “Abrir no Rascunho”, nos exemplos dos capítulos, apaga o que o aluno tinha no Rascunho sem perguntar

- **Corrigido:** os capítulos perguntam antes de trocar, como os experimentos. Só trocam direto se o Rascunho tem um exemplo sem mudança ou está vazio; entrada, argumentos e módulos do aluno também contam.
- **Onde:** Rust, Go e Shell
- **Como repetir:** 1) No Rascunho, escrever um código próprio. 2) Ir a um capítulo e clicar em "Abrir no Rascunho" em qualquer exemplo.
- **Acontece:** O main.rs passa a ter só o exemplo e o código do aluno some, sem aviso. ⌘Z não o recupera. A própria tela diz “O projeto fica salvo entre sessões.”
- **Deveria:** Confirmar antes (como o "Restaurar o código inicial" faz), ou abrir em outra aba/arquivo, ou guardar o anterior
- **Causa:** `Sources/CodeUI/CodeBlock.swift:113` chama `playground.open` sem perguntar; os experimentos do próprio Rascunho perguntam.
- **Conferência:** repeti eu mesmo (teclado real: ⌘Z não recupera)


### Parsers (1)

#### 2. "Siga o laço" trava o app no último passo da entrada a &lt; b &lt; c

- **Corrigido:** um `<` só abre uma tag antes de letra, `/` ou `!`, como no navegador. O resto é texto, em todas as telas que usam o `RichText`.
- **Onde:** parsers/chapter:pratt, demonstração "Siga o laço, um token por vez"
- **Como repetir:** Abrir o capítulo Pratt, no campo da demonstração digitar a &lt; b &lt; c e apertar "Próximo passo" seis vezes (de 1/7 até 7/7). Arrastar o controle deslizante até o fim dá no mesmo.
- **Acontece:** Os passos 1/7 a 6/7 respondem em cerca de 1 s; ao ir para o 7/7 (o passo do erro) o app para de responder e não volta (mais de 100 s), só reabrindo. Repetido em execuções separadas. A própria tabela do capítulo lista a &lt; b &lt; c como exemplo de erro.
- **Deveria:** O passo 7/7 mostra o erro «"&lt;" e "&lt;" não encadeiam; use parênteses».
- **Causa:** `Sources/LearnCore/RichText.swift:155`: um “<” sem o “>” correspondente deixa `j == i` e o laço não avança (100% de CPU e memória subindo, 2,9 GB em 25 s de processamento). Outra tela que mostre por esse caminho um texto com “<” pode travar igual.
- **Conferência:** repeti eu mesmo (teclado real, app sem ferramentas)


### Banco de dados (1)

#### 3. ADD COLUMN ... UNIQUE pelo motor de referência é aceito e corrompe o arquivo do banco

- **Corrigido:** a causa era maior: o parser guarda a restrição como parte do tipo, e o `CREATE TABLE` também a aceitava. Os dois comandos agora recusam `UNIQUE`, `NOT NULL`, `COLLATE`, `REFERENCES` e `CONSTRAINT`, em `commands.ts`, antes de chegar à peça. O checkpoint 18 não mudou, e arquivos do SQLite que já têm restrições continuam abrindo.
- **Onde:** database/processes (motor Referência; ALTER TABLE do banco de bolso)
- **Como repetir:** Dois processos, Referência, processo 'Este banco': ALTER TABLE account ADD COLUMN u INTEGER UNIQUE; depois processo sqlite3: PRAGMA integrity_check. Repetido duas vezes (Recomeçar entre elas).
- **Acontece:** O banco responde 'Coluna acrescentada: nenhuma linha foi regravada, e as antigas leem o valor padrão.' e o sqlite3 passa a dizer 'wrong # of entries in index sqlite_autoindex_account_1' e 'Error: database disk image is malformed'. ADD COLUMN n INTEGER NOT NULL (sem DEFAULT) também é aceito, deixando NULL em coluna NOT NULL. O próprio capítulo 'Mudar o esquema no lugar' diz que a coluna nova não pode ser UNIQUE nem NOT NULL com padrão NULL, mas o enunciado do checkpoint 18 só manda recusar PRIMARY KEY (minha peça, sem essas recusas, passou 17/17).
- **Deveria:** Recusar como o sqlite3 ('Cannot add a UNIQUE column', 'Cannot add a NOT NULL column with default value NULL'), no motor, no enunciado e nos testes do checkpoint 18.
- **Causa:** `addColumn`, em `Resources/database/js/alter.ts:185`, só recusa PRIMARY KEY.
- **Conferência:** repeti eu mesmo (na tela, com o sqlite3)


### Editor de texto (1)

#### 4. Editor de bolso: depois de :w, sair da tela e voltar mostra o texto antigo, e o próximo :w apaga a versão gravada

- **Corrigido:** a página é do laboratório, e não da tela: texto, desfazer e registros ficam ao sair e voltar. “Voltar ao meu texto” traz o texto de antes do desafio, mesmo sem `:w`.
- **Onde:** Editor
- **Como repetir:** 1. abrir o Editor de bolso 2. ggOTERCEIRA&lt;Esc> e :w&lt;CR> ('Gravado. O Editor de bolso abre com este texto da próxima vez.') 3. clicar em outra tela na barra lateral e voltar em 'Editor de bolso' 4. o texto é o de quando o app abriu, sem TERCEIRA 5. editar, :w, reabrir o app
- **Acontece:** Ao voltar, aparece o texto de quando a sessão começou (9 linhas em vez de 10), ainda com o aviso 'Gravado...'. Depois de um novo :w e de reabrir o app, a linha TERCEIRA não existe mais. Repetido 3 vezes. O 'Voltar ao meu texto' do Desafio final também recarrega essa versão antiga e descarta o que não foi gravado (132 caracteres na tela viraram 144).
- **Deveria:** Voltar à tela deve mostrar o último texto (no mínimo o gravado)
- **Causa:** provável: `PocketView` recria a página com o texto de quando foi montada (relato do agente, coerente com o que vi).
- **Conferência:** repeti eu mesmo (teclado real)


## Altos (46)

### App inteiro (2)

#### 5. Trocar o idioma zera na tela o progresso, o código, os testes e as dicas; voltar ao idioma anterior traz tudo de volta

- **Corrigido:** o que foi resolvido, as dicas e os capítulos lidos valem nos dois idiomas, e os progressos separados de antes são somados. O código continua por idioma, porque parte do arquivo inicial de cada um. Zerar limpa o que é comum e só o código do idioma atual.
- **Onde:** todos os cursos, menos SQL
- **Como repetir:** Em inglês, resolver ByteStream (13/13) e ler capítulos; menu Language ▸ Português (Brasil); voltar para English.
- **Acontece:** TCP: em português o código volta ao inicial, '0 de 12 peças', nenhum capítulo lido, sem aviso. Parsers: de 'Progress 35%' para 'Progresso 0%', todos os capítulos sem marca e o exercício volta ao código inicial em português. No SQL, na mesma troca, progresso, rascunhos e dicas continuam ('1 de 734'). Voltando para inglês tudo reaparece. Rust: exercício 'Solved' e '1 of 121 exercises' vira '0 de 121 exercícios' e o código inicial em português; voltando, reaparece. Go: de '2 of 76' para '0 de 76 exercícios'.
- **Deveria:** Mesmo comportamento nos cursos: ao menos capítulos lidos e exercícios resolvidos valendo nos dois idiomas, ou aviso claro de que o progresso é por idioma.
- **Conferência:** repeti eu mesmo (teclado real, no Banco)

#### 6. Tecla 3 na Revisão abre o curso 'Projeção 3D' em vez de responder quando a barra lateral tem o foco

- **Corrigido:** as teclas de 1 a 9 vão para o cartão antes de chegar à barra lateral, salvo quando se está escrevendo.
- **Onde:** review
- **Como repetir:** 1) Ter itens para revisar; 2) abrir a Revisão clicando em 'Revisão' na barra lateral (ou ⌃⌘R logo após abrir o app, com o foco na lista lateral); 3) num cartão de pergunta/previsão, teclar 3.
- **Acontece:** A resposta não é registrada e o app salta para Projeção 3D ▸ Percurso guiado (a seleção por digitação da barra lateral acha o selo '3D'). Com o foco fora da lista, o 3 responde normalmente. A tela diz 'Escolha uma resposta, ou tecle de 1 a 4.'
- **Deveria:** 1 a 4 sempre respondem o cartão.
- **Conferência:** repeti eu mesmo (teclado real)


### Modo vim (2)

#### 7. Vim: o “.” e a contagem (3A) colam um pedaço do arquivo e duplicam linhas quando o cursor anda ou o texto é trocado durante a inserção

- **Corrigido:** mover o cursor em Inserir começa outra inserção, com `.` e `u` próprios e sem a contagem, como no Vim. Trocar o texto por fora encerra a inserção.
- **Onde:** todos os editores com vim
- **Como repetir:** Texto: 'echo um / echo dois / echo tres / echo quatro'. Modo vim ligado. gg0, A, digitar ' x', clicar no fim de 'echo tres' (ou ↓ ↓), digitar 'y', Esc, j, '.'
- **Acontece:** A linha 4 vira 'echo quatro x\necho dois\necho tres y': o '.' repetiu o trecho inteiro do documento entre o começo da digitação e o cursor, duplicando linhas. (leitura literal: 'echo quatro x / echo dois / echo tresy')
- **Deveria:** Como no vim, mover o cursor em Inserir começa uma inserção nova: o '.' repete só o 'y'. No mínimo nunca inserir texto que não foi digitado.
- **Causa:** `Sources/LearnCore/Vim/VimEngine.swift:236`: o “digitado” é calculado comparando o texto inteiro antes e depois, e tudo o que fica entre duas mudanças entra junto.
- **Conferência:** repeti eu mesmo (teclado real, no Rust)

#### 8. Modo vim: j/k vão para a coluna antiga depois de f, t, gg, ge, :N ou busca /

- **Corrigido:** só `j`, `k` e `$` guardam a coluna; qualquer outro movimento a descarta.
- **Onde:** todo CodeEditor com modo vim (testado em editor/checkpoint:lines)
- **Como repetir:** Texto "abcdefgh" em três linhas: gg0 j k f f j x. Outro: "$ g g j x". Outro: "$ F b j x"; "$ :1 Enter j x"; "$ 2 g g j x"; "j k f t j x".
- **Acontece:** Depois do f, o j volta à coluna de antes do f (ou ao fim da linha, se antes houve $): em "jkffjx" o app apaga o 'a' da linha 2, o vim apaga o 'f'. 11 de 16 sequências diferem do /usr/bin/vim. Provável: VimEngine.motion() restaura `column` para teclas que abrem prefixo (g, f, t), e move() a preserva; o mesmo para / e :.
- **Deveria:** Qualquer movimento horizontal (f t F T gg ge, :N, /) define a coluna que j/k seguem, como no vim.
- **Causa:** provável, em `VimEngine.motion()`: a coluna desejada antiga é mantida nas teclas que abrem prefixo (relato do agente, não conferi).
- **Conferência:** repeti eu mesmo (teclado real, no Rust)


### TCP e HTTP (2)

#### 9. Requisição inteira: o teste exige o corpo parcial em request().body, e o enunciado não diz

- **Corrigido:** o enunciado diz que `request()` vale mesmo antes do fim e que `body` tem o que já chegou do corpo.
- **Onde:** TCP
- **Como repetir:** 1. Escrever RequestParser que guarda o corpo no buffer e só preenche body quando há Content-Length bytes. 2. Testar.
- **Acontece:** 14 de 15: "Corpo menor que o Content-Length" -> request().body Esperado "only part", obtido "". O Enunciado não diz que body é preenchido aos poucos; só a Dica 2 sugere ("pegue no máximo Content-Length - body.length bytes").
- **Deveria:** Enunciado dizer que o body acumula o que já chegou (ou o teste não exigir isso com done() false).
- **Conferência:** visto por 2 agentes

#### 10. Cliente HTTP (Seu pedido): texto não ASCII não é convertido para UTF-8; bytes acima de 255 e Content-Length contraditório

- **Corrigido:** o pedido digitado sai em UTF-8, e o Content-Length conta bytes. "olá" com 4 e "€ 🙂" com 8 voltam inteiros.
- **Onde:** tcp/http-client (Seu pedido), com Referência e com Minhas peças
- **Como repetir:** 1. Seu pedido: POST /echo, Host: web, Content-Length: 4, corpo "olá". 2. Mandar. 3. Repetir com Content-Length: 3. 4. Repetir com corpo "€ 🙂" e Content-Length: 4.
- **Acontece:** "olá" com Content-Length: 4 (o tamanho em UTF-8): 0 bytes, "Nada voltou antes de o tempo do cenário acabar"; com 3 volta "ol\xE1". "€ 🙂": a Resposta mostra "\x20AC \x1F642" (não são bytes) e Ana diz "O corpo tem 3 dos 4 bytes do Content-Length."; painel diz 56/100 bytes e os eventos 57 B/101 B.
- **Deveria:** Codificar o pedido em UTF-8 como o capítulo "Bytes, HTTP/2 e HTTP/3" ensina (á = C3 A1; Content-Length conta bytes) e como as páginas do próprio servidor fazem.
- **Conferência:** visto por um agente, que repetiu o teste


### SQL (17)

#### 11. “Desfazer ao final” não vale para script com COMMIT: grava de verdade, sem confirmar

- **Corrigido:** no modo Desfazer, o `BEGIN` e o `COMMIT` do texto são ignorados, e a faixa de baixo diz quantos. Um comando que não pode ser desfeito (`VACUUM`, `ALTER SYSTEM`) não roda, e a tela manda escolher "Gravar (COMMIT)". Vale também para os exemplos marcados como "desfeito ao final", mesmo depois de editados.
- **Onde:** editor e exemplos de SQL
- **Como repetir:** Deixar "Desfazer ao final"; executar "DELETE FROM pagamentos;\nCOMMIT;"; depois "SELECT count(*) FROM pagamentos;"
- **Acontece:** "DELETE 224 · COMMIT", "TRANSAÇÃO controlada pelo script", aviso "there is no transaction in progress"; a contagem seguinte é 0. O texto da tela vazia promete: "Tudo roda numa transação desfeita ao final, salvo em "Gravar (COMMIT)"". Sem pedir confirmação (também com BEGIN; DELETE; COMMIT)
- **Deveria:** No modo Desfazer, abrir a transação mesmo assim (ignorar COMMIT como os exercícios fazem) ou avisar antes de executar que o script vai gravar
- **Causa:** `Sources/SQLCore/SQL/ScriptRunner.swift:72` passa para o modo sem transação quando o script tem COMMIT.
- **Conferência:** repeti eu mesmo (lido no código)

#### 12. “Explicar” e a tela de planos nunca mostram o plano de INSERT, UPDATE ou DELETE, embora a mensagem diga que sim

- **Corrigido:** a escrita é desfeita antes da medição, então o plano conta as linhas que ela achou. Vale no editor, na tela de planos, nos exemplos e no Experimentar dos exercícios; o nó aparece como `Insert`, `Update` ou `Delete`, e o painel lista os índices da tabela escrita.
- **Onde:** SQL
- **Como repetir:** Trocar a consulta por 'DELETE FROM itens_pedido WHERE pedido_id = 1;' e Executar. Repetido com DELETE sem WHERE, DELETE ... RETURNING *, UPDATE produtos SET estoque = estoque + 1 (com e sem RETURNING), também com os controles do planner no padrão
- **Acontece:** "O plano aparece quando o script termina numa consulta: SELECT, ou INSERT, UPDATE e DELETE (com ou sem RETURNING)." Nenhum nó aparece (o RESULTADO mostra 600/34 linhas) e a lista de índices do painel continua a da consulta anterior
- **Deveria:** Árvore do EXPLAIN ANALYZE do comando de escrita (desfeito ao final) e índices da tabela escrita
- **Conferência:** visto por 2 agentes

#### 13. Dois exercícios aceitam count(*) > 0, o antipadrão que o próprio enunciado proíbe (c13 ex. 20 e c16 ex. 16)

- **Corrigido:** `count` não vale mais na resposta dos dois; no c16, `sum` e `bool_or` também não.
- **Onde:** guia de SQL
- **Como repetir:** Verificar: SELECT count(*) > 0 AS tem FROM vendas WHERE usuario_id = 42 AND total > 480;
- **Acontece:** 'Correto. O resultado é igual ao da solução.' (o exercício pede 'que ela pare na primeira venda encontrada'). Repetido duas vezes.
- **Deveria:** Conferir o plano (parada antecipada) como nos outros exercícios de plano.
- **Conferência:** visto por 2 agentes

#### 14. Exercício 10 de c01 aceita resposta que ignora o ano pedido (janeiro/dezembro de qualquer ano)

- **Corrigido:** a correção roda também com pedidos de janeiro e dezembro de 2024.
- **Onde:** sql/chapter:c01, exercício 10
- **Como repetir:** Verificar: SELECT cliente_id FROM pedidos WHERE extract(month FROM criado_em)=1 INTERSECT SELECT cliente_id FROM pedidos WHERE extract(month FROM criado_em)=12 (repetido com to_char(criado_em,'MM'))
- **Acontece:** 'Correto. O resultado é igual ao da solução.' (todos os pedidos são de 2025, e não há caso oculto)
- **Deveria:** Recusar com um caso oculto (um pedido de 2024), como os exercícios 4 e 7 já fazem
- **Conferência:** visto por um agente, que repetiu o teste

#### 15. Exercício 10 (views) recusa resposta certa: o esperado inclui uma view do capítulo 21 (c21.v_precos) e exige o nome com schema

- **Corrigido:** o enunciado e a solução contam só as views do schema `c26`, e o nome sai sem schema.
- **Onde:** sql/chapter:c26, exercício 10 'Views que dependem de uma coluna'
- **Como repetir:** Criar v_a e v_b como pede o enunciado e consultar: SELECT view_name::text AS view FROM information_schema.view_column_usage WHERE table_name='produtos' AND column_name='preco'; Verificar.
- **Acontece:** Recusa: "1 linha esperada não aparece. 1 linha sobra". Meu resultado: v_precos, v_a. Esperado: c21.v_precos, v_a. Só passa quem usa ::regclass::text (que prefixa o schema). O 'Por quê' ainda diz "Só v_a aparece", mas o esperado tem duas linhas.
- **Deveria:** O resultado não deveria depender de objetos de outro capítulo (filtrar pelo schema/excluir), aceitar o nome com ou sem schema, e a explicação bater com o esperado.
- **Conferência:** visto por um agente, que repetiu o teste

#### 16. Exercício 'Corrija a busca' pede 'sem SQL dinâmico' e aceita SQL dinâmico

- **Corrigido:** a correção olha o corpo da função e recusa `EXECUTE`, mesmo com `USING`.
- **Onde:** sql/chapter:c27, exercício 12
- **Como repetir:** Recriar buscar_documentos usando RETURN QUERY EXECUTE com format(... %L) ou concatenação com quote_literal, terminar com o SELECT count(*) pedido; Verificar.
- **Acontece:** "Correto. O resultado é igual ao da solução." (nas duas variantes). Só a saída é conferida.
- **Deveria:** Recusar EXECUTE (conferir prosrc) ou não afirmar no enunciado o que não é verificado.
- **Conferência:** visto por um agente, que repetiu o teste

#### 17. Exercício 'Tabelas que vão quebrar' aceita consulta que ignora o filtro 'publica UPDATE ou DELETE'

- **Corrigido:** a correção roda também com uma publicação só de `INSERT` e com `REPLICA IDENTITY NOTHING`.
- **Onde:** sql/chapter:c29, exercício 9
- **Como repetir:** Consultar pg_publication_tables + pg_class filtrando só a replica identity, sem olhar pubupdate/pubdelete; Verificar.
- **Acontece:** "Correto. O resultado é igual ao da solução." O banco só tem uma publicação (c29_pub_app), então a condição central do enunciado nunca é testada.
- **Deveria:** Caso alternativo com uma publicação só de INSERT contendo tabela sem chave, como outros exercícios já fazem.
- **Conferência:** visto por um agente, que repetiu o teste

#### 18. Exercício 'Um BRIN para sessões' manda usar 'a consulta abaixo', mas nenhuma consulta é mostrada

- **Corrigido:** o enunciado mostra a consulta.
- **Onde:** sql/chapter:c32, exercício 17
- **Como repetir:** Abrir o capítulo 33 (OLAP), ir ao exercício 17 e ler o cartão; errar (CREATE INDEX eventos_sessao_brin ON eventos (sessao_id)), abrir a dica e a solução.
- **Acontece:** Enunciado: "Crie um índice BRIN chamado eventos_sessao_brin que faça a consulta abaixo usar um Bitmap Index Scan nele". Abaixo há só o editor vazio; nem a dica, nem o erro, nem a solução mostram qual é a consulta.
- **Deveria:** Mostrar a consulta verificada no enunciado (como o exercício 5 do capítulo 32 faz).
- **Conferência:** visto por um agente, que repetiu o teste

#### 19. Exercício 5.20 aceita BETWEEN, justamente o erro que o enunciado e o capítulo mandam evitar

- **Corrigido:** a correção roda também com pagamentos de exatamente 500, 2.000 e 8.000.
- **Onde:** sql/chapter:c05 ex. 20 (Pedidos por faixa de total)
- **Como repetir:** SELECT f.faixa, count(*) AS pagamentos FROM pagamentos pg JOIN faixas f ON pg.valor BETWEEN f.de AND f.ate WHERE pg.pago_em IS NOT NULL GROUP BY f.faixa; Verificar (feito duas vezes).
- **Acontece:** 'Correto. O resultado é igual ao da solução.' O enunciado pede 'Use a convenção semiaberta (de &lt;= valor &lt; ate)' e o capítulo 5.7 ensina que BETWEEN conta a fronteira duas vezes. Nos dados da loja há 0 pagamentos com valor = ate, e este exercício não tem caso de teste escondido (o 5.22, parecido, recusa).
- **Deveria:** Acrescentar um caso escondido com pagamentos exatamente em 500, 2000 e 8000, como outros exercícios fazem.
- **Conferência:** visto por um agente, que repetiu o teste

#### 20. Exercício 'Desconto rateado pelos maiores restos' aceita arredondamento simples (ignora a regra pedida)

- **Corrigido:** a correção roda também com três itens em que arredondar cada cota soma 50,01.
- **Onde:** sql/chapter:c12 ex.30
- **Como repetir:** Verificar: SELECT produto_id, round(50 * quantidade*preco_unitario / sum(quantidade*preco_unitario) OVER (), 2) AS desconto FROM itens_pedido WHERE pedido_id = 3;
- **Acontece:** 'Correto. O resultado é igual ao da solução.' (39.94, 2.59, 6.13, 1.34): nos dados do pedido 3 o round() simples coincide com o método pedido
- **Deveria:** Caso oculto (como no ex.5) ou pedido em que o arredondamento simples não fecha 50,00
- **Conferência:** visto por um agente, que repetiu o teste

#### 21. Exercício 10 (Cupons em text) recusa CHECK correto: o verificador compara o texto da constraint

- **Corrigido:** a correção tenta gravar cupons válidos e inválidos, em vez de comparar o texto da constraint.
- **Onde:** sql/chapter:c13, exercício 10
- **Como repetir:** ALTER TABLE cupons_char ALTER COLUMN codigo TYPE text; ALTER TABLE cupons_char ADD CONSTRAINT cupons_codigo_formato CHECK (codigo ~ '^[0-9A-Z]{3,10}$'); Verificar. Também recusado: CHECK (length(codigo) BETWEEN 3 AND 10 AND codigo ~ '^[A-Z0-9]+$').
- **Acontece:** '3 linhas quase batem: só diferem na coluna "ck" da consulta de verificação.' O resultado esperado mostra CHECK ((codigo ~ '^[A-Z0-9]{3,10}$'::text)); só essa grafia passa (só trocar 0-9A-Z de ordem já reprova).
- **Deveria:** Testar o comportamento da constraint (inserir códigos válidos e inválidos), não a definição textual
- **Conferência:** visto por um agente, que repetiu o teste

#### 22. Exercícios 17 e 24 do cap. 14 recusam respostas corretas: a verificação compara o texto de pg_get_*

- **Corrigido:** a correção tenta cadastrar e-mails repetidos (ex. 17) e reservas sobrepostas (ex. 24).
- **Onde:** sql/chapter:c14, exercícios 17 e 24
- **Como repetir:** Ex 24: ALTER TABLE salas_reservas ADD CONSTRAINT reserva_sem_sobreposicao EXCLUDE USING gist (periodo WITH &&, sala WITH =); (recusado 2x). Ex 17: CREATE UNIQUE INDEX ON usuarios (lower(email)) WHERE ativo = true; ou CREATE UNIQUE INDEX ... (upper(email)) WHERE ativo;
- **Acontece:** Ex 24: 'Uma linha quase bate: só difere na coluna "definicao"' (só a ordem das colunas mudou; o próprio 'Por quê' diz que a ordem 'importa para o índice GiST criado por ela, mas não para a regra'). Ex 17: 'só difere na coluna "predicado"' / '"expressao"'. As três impõem exatamente a regra pedida.
- **Deveria:** Verificar por comportamento (tentar inserir conflitos) ou normalizar as formas equivalentes
- **Conferência:** visto por um agente, que repetiu o teste

#### 23. Exercício 17 (Upsert com contagem) aceita resposta que substitui a quantidade em vez de somar

- **Corrigido:** a correção roda também com 4 unidades já em estoque.
- **Onde:** sql/chapter:c18, exercício 17
- **Como repetir:** Responder com ON CONFLICT (sku) DO UPDATE SET quantidade = EXCLUDED.quantidade, versao = estoque.versao + 1 e Verificar (repetido após Limpar)
- **Acontece:** 'Correto. O resultado é igual ao da solução.'
- **Deveria:** Recusar: o enunciado pede 'somando à quantidade existente'. Como MES-003 tem quantidade 0, somar e substituir dão o mesmo resultado; usar um sku com estoque > 0 (ou mudar o dado do exercício)
- **Conferência:** visto por um agente, que repetiu o teste

#### 24. Exercício 10 de Locks (Travar na ordem certa) aceita resposta sem ORDER BY, que é o ponto do exercício

- **Corrigido:** a correção roda também com a conta 1 gravada depois da 3 e a tabela lida sem índice, que é quando a ordem se perde.
- **Onde:** sql/chapter:c20, exercício 10
- **Como repetir:** Responder SELECT id, saldo FROM contas WHERE id IN (3, 1) FOR NO KEY UPDATE; e Verificar (repetido após Limpar)
- **Acontece:** 'Correto. O resultado é igual ao da solução.'
- **Deveria:** Recusar (exigir ORDER BY, ou usar um cenário em que a ordem física das linhas não seja a de id)
- **Conferência:** visto por um agente, que repetiu o teste

#### 25. Ex. 22.20: o experimento (e a solução oficial) falha com XX000, porque o cartão descarta BEGIN/COMMIT

- **Corrigido:** um exercício aberto cuja solução tem `BEGIN` e `COMMIT` roda como o aluno escreveu.
- **Onde:** sql/chapter:c22 exercício 20 "Meça a amplificação de um checkpoint"
- **Como repetir:** 1) Ver solução comentada 2) Copiar para o editor 3) Executar
- **Acontece:** "Erro XX000 em SELECT COUNT(*) FILTER: could not find a valid record after 0/7B1D9F30"; em COMANDOS aparecem só "CHECKPOINT · UPDATE 200" e "desfeita ao final" (BEGIN e COMMIT ignorados, então o WAL não é descarregado e a medição não funciona). Acontece igual com o script escrito à mão seguindo o enunciado.
- **Deveria:** O exercício deveria deixar o script controlar a transação (como os exemplos "o script controla a transação") e a solução oficial deveria rodar
- **Causa:** `Sources/SQLUI/Chapter/GuideExerciseCard.swift:257` tira BEGIN/COMMIT, de que a medição depende.
- **Conferência:** repeti eu mesmo (lido no código)

#### 26. Exemplo "Frio e quente" mostra blocos duplicados de contas (dois bancos) e contradiz o texto "usagecount = 2"

- **Corrigido:** a consulta filtra pelo banco atual. Os outros três exemplos do capítulo que leem `pg_buffercache` por tabela tinham o mesmo problema e foram corrigidos juntos.
- **Onde:** sql/chapter:c22, seção 22.7, exemplo "Frio e quente"
- **Como repetir:** Executar o exemplo (2 vezes, mesmo resultado)
- **Acontece:** Resultado lista relblocknumber 0,0,1,1,2 com usagecount 1 e 2. Consultando reldatabase aparecem dois bancos (21013 e 21746) com o mesmo relfilenode. O texto diz "cada página lida agora tem usagecount = 2".
- **Deveria:** Filtrar reldatabase = current_database() na consulta (como a solução do ex. 15 faz e explica)
- **Conferência:** visto por um agente, que repetiu o teste

#### 27. Texto 'O que o plano diz' atribui ao Sort um erro de estimativa que é só efeito do LIMIT

- **Corrigido:** um nó interrompido por um `Limit` não conta como erro de estimativa, nem no texto nem no aviso laranja da árvore.
- **Onde:** sql/plan (consulta original)
- **Como repetir:** Abrir a tela e rolar até o fim
- **Acontece:** "O maior desvio está no Sort: o planner estimou 30 e vieram 10, um erro de 3,0×". O Sort entregou 10 linhas porque o Limit 10 parou de pedir; a estimativa que errou é a do HashAggregate (30 → 17)
- **Deveria:** Ignorar nós cortados por Limit no cálculo do desvio, ou explicar que o número real menor vem do LIMIT
- **Conferência:** visto por um agente, que repetiu o teste


### Parsers (7)

#### 28. A bancada ignora a gramática digitada: é uma calculadora fixa que só olha a recursão à esquerda

- **Corrigido:** a bancada, a tela de gramática e o guia do curso dizem que a bancada analisa sempre a calculadora e só usa do arquivo a recursão à esquerda.
- **Onde:** Parsers
- **Como repetir:** Trocar calc.gram por expr = termo { "+" termo } ; termo = "0".."9" { "0".."9" } ; e abrir na bancada (ou por expr = { [ "a" ] } ;).
- **Acontece:** A bancada continua analisando 2 * (3 + 4) - 10 / 5 (com *, /, - e parênteses, que a gramática não tem) e chega a "Valor 12". O quadro se chama CALC.GRAM e a tela de gramática diz "A descida recursiva consegue seguir esta gramática na bancada." Só a recursão à esquerda muda o resultado.
- **Deveria:** Analisar segundo a gramática escrita, ou dizer com clareza que a bancada usa uma calculadora fixa e que da gramática só importa a recursão à esquerda.
- **Causa:** `Sources/ParsersUI/Bench/BenchModel.swift:41`: `grammarChanged` só recebe a recursão à esquerda.
- **Conferência:** repeti eu mesmo (lido no código)

#### 29. “Comparar uma palavra” aceita parser que casa só o começo da palavra (andex; vira ande)

- **Corrigido:** não vale mais: o exercício era do módulo "O Scanner do zero", descartado.
- **Onde:** parsers/exercise:scanner-check
- **Como repetir:** Em comando(), use check(p) e depois “while (!s.eof() && s.peek() !== ';') s.next(); return p;”. Teste e depois use Experimentar com andex;.
- **Acontece:** 11 de 11 passam, “RESOLVIDO”; parse('andex;') devolve ["ande"].
- **Deveria:** Um teste que recuse andex; (o enunciado diz que o problema é justamente andar; passar como ande, e a gramática exige ande seguido de ;).
- **Conferência:** visto por um agente, que repetiu o teste

#### 30. “Nomes e números” aceita /[0-9]*/: “ande ;” vira zero passos e os 10 testes passam

- **Corrigido:** não vale mais: o exercício era do módulo "O Scanner do zero", descartado.
- **Onde:** parsers/exercise:scanner-regexp
- **Como repetir:** Resolva com Number(s.match(/[0-9]*/)) e /[a-z0-9]+/ para o nome; teste; no Experimentar digite “ande ;pegue 2;”.
- **Acontece:** 10 de 10, “RESOLVIDO”; parse devolveu [["ande", 0], ["pegue", "2"]].
- **Deveria:** Testes que recusem número vazio e nome começando por dígito (numero = digito { digito }; nome = letra {...}). A própria Biblioteca lista “RegExp com *” como erro comum.
- **Conferência:** visto por um agente, que repetiu o teste

#### 31. Recursão (parênteses): solução errada passa nos 13 testes e o exercício vira RESOLVIDO

- **Corrigido:** `(())()` → 2 recusa quem guarda o último grupo em vez do mais fundo.
- **Onde:** parsers/exercise:parenteses
- **Como repetir:** Em seq(), escrever while (s.check('(')) { max = grupo(); } (guarda o último grupo em vez do maior); grupo() devolve seq()+1. Testar. Depois, em Experimentar, rodar (())().
- **Acontece:** "13 de 13 passaram", selo RESOLVIDO e check na barra; em Experimentar "parse devolveu 1" para (())(), o mesmo exemplo para o qual o enunciado diz 2.
- **Deveria:** Ter um teste em que o grupo mais fundo não é o último, por exemplo "(())()" → 2.
- **Conferência:** visto por um agente, que repetiu o teste

#### 32. Cadeias pós-fixas aceita solução que não exige vírgula entre argumentos

- **Corrigido:** `f(1x)` é recusado na posição 3, e a vírgula opcional entre argumentos não passa mais.
- **Onde:** parsers/exercise:posfixo
- **Como repetir:** Em posfixo(), ler args assim: if (!s.check(")")) { args.push(expr()); while (!s.check(")")) { s.match(","); args.push(expr()); } } s.expect(")"). Testar; depois, em Experimentar, f(1x).
- **Acontece:** 41 de 41, RESOLVIDO; f(1x) devolve chamada com dois argumentos [1, x].
- **Deveria:** Algum teste deveria rejeitar argumentos sem vírgula (ex.: f(1x)).
- **Conferência:** visto por um agente, que repetiu o teste

#### 33. Regex: o teste exige rejeitar [a-], mas o enunciado e a gramática permitem

- **Corrigido:** o enunciado e a gramática dizem que `-` logo depois de um caractere da classe sempre abre uma faixa: em `[a-]` falta o outro lado, e o erro fica no `]`.
- **Onde:** parsers/exercise:regex
- **Como repetir:** Escrever o parser seguindo a EBNF: cchar = qualquer caractere exceto ] e \; faixa = cchar [ "-" cchar ]; um '-' antes do ']' fica literal (faixa própria). Testar
- **Acontece:** 55 de 56: '[a-] Esperado: rejeita · pos. 3; Obtido: aceitou → { classe: [["a","a"],["-","-"]], neg: false }'. Pela EBNF [a-] é derivável (faixa 'a', faixa '-'), e o próprio JavaScript aceita. Só a dica 3 sugere o contrário
- **Deveria:** Dizer no enunciado que um '-' solto no fim da classe é erro (ou tirar '-' de cchar), ou aceitar o teste como válido
- **Conferência:** visto por um agente, que repetiu o teste

#### 34. Testes aceitam vírgula sobrando em listas (params das setas e itens do print)

- **Corrigido:** `(a, b,) => a` e `print 1,;` são recusados. Também `print 1 2;`, `SELECT a b FROM t`, `ORDER BY a,` e `ORDER BY a b`.
- **Onde:** parsers/exercise:setas; parsers/exercise:mini
- **Como repetir:** Na resposta certa, trocar params() para: while (tok(',')) { if (tok(')')) return ps; ps.push(nome()); } e Testar; depois Experimentar '(a, b,) => a' \| mini: na resposta certa, no print usar while (ts.match('op', ',')) { if (ts.check('op', ';')) break; es.push(expr()); } e Testar
- **Acontece:** '36 de 36 passaram' e status RESOLVIDO; Experimentar devolve { params: ["a", "b"], corpo: "a" }, embora a gramática diga params = nome \| "(" [ nome { "," nome } ] ")" \| mini: '42 de 42 passaram', embora print 1,; contrarie instrucao = "print" expr { "," expr } ";"
- **Deveria:** Testes que rejeitem '(a, b,) => a' e 'print 1,;'
- **Conferência:** visto por um agente, que repetiu o teste


### Rust (4)

#### 35. 'Dois escritores' aceita código que joga fora as duas variáveis que o enunciado manda manter

- **Corrigido:** o exercício exige que primeiro_tempo e segundo_tempo sejam declaradas e usadas.
- **Onde:** rust/exercise:placar
- **Como repetir:** Apague primeiro_tempo e segundo_tempo e escreva registrar(&mut placar, "1 x 0"); registrar(&mut placar, "1 x 1"); Testar.
- **Acontece:** 'Todos os 2 testes passaram.' e 'Resolvido'. O enunciado diz 'Conserte jogo mantendo as duas variáveis, primeiro_tempo e segundo_tempo'.
- **Deveria:** Recusar, como os outros exercícios fazem com 'PRECISA TER', exigindo primeiro_tempo e segundo_tempo.
- **Conferência:** visto por um agente, que repetiu o teste

#### 36. 'Recorte sem alocar' aceita solução que continua copiando o texto com format!

- **Corrigido:** um teste conta as alocações e espera zero, então `format!`, `into` e qualquer outra cópia são recusados. O mesmo teste entrou em sem-coletar e em limpar-fila.
- **Onde:** rust/exercise:sem-alocacao
- **Como repetir:** let copia = format!("{s}"); copia.find(':').unwrap_or(copia.len()) e Testar.
- **Acontece:** 'Todos os 3 testes passaram.' / 'Resolvido'. Só to_string, to_owned e String são proibidos.
- **Deveria:** Recusar qualquer alocação (format!, into, to_uppercase etc.) ou exigir que só a slice s seja usada.
- **Conferência:** visto por um agente, que repetiu o teste

#### 37. Sistema bancário recusa quem registra a abertura de conta no histórico, e a dica manda registrar

- **Corrigido:** o enunciado diz que o histórico guarda depósitos, saques e transferências, e que registrar a abertura é opcional. Os testes aceitam os dois jeitos.
- **Onde:** rust/exercise:proj-banco
- **Como repetir:** Implementar tudo certo e fazer abrir() também dar push em registros; Testar. Depois tirar só esse push e Testar de novo.
- **Acontece:** 2 de 7 testes ("ESPERADO 2 OBTIDO 3"). Sem o push em abrir: 7 de 7. O enunciado só diz "um histórico de operações"; a Dica 1 diz "para registrar cada operação bem-sucedida"; a solução de referência não registra abrir().
- **Deveria:** O enunciado dizer quais operações entram no histórico (só depositar, sacar e transferir), ou os testes aceitarem a abertura.
- **Conferência:** visto por um agente, que repetiu o teste

#### 38. O × do módulo no Rascunho apaga o arquivo na hora, sem confirmar nem permitir desfazer

- **Corrigido:** o × pede confirmação quando o arquivo tem conteúdo.
- **Onde:** rust/playground (barra de abas)
- **Como repetir:** Abrir o experimento "Módulos em vários arquivos" (ou criar um módulo), escrever código em estatisticas.rs e clicar no × da aba. Feito 2 vezes.
- **Acontece:** A aba e todo o código somem no primeiro clique; o × fica colado ao nome da aba.
- **Deveria:** Pedir confirmação quando o arquivo tem conteúdo, ou oferecer desfazer.
- **Conferência:** repeti eu mesmo (teclado real: ⌘Z não recupera)


### Go (4)

#### 39. 'Inverter no lugar' aceita solução que cria outra slice, proibida pelo enunciado

- **Corrigido:** um teste inverte mil números e recusa quem aloca outra slice.
- **Onde:** go/exercise:inverter
- **Como repetir:** Implementar com r := make([]int, len(v)); preencher ao contrário; copy(v, r). Testar.
- **Acontece:** 'Todos os 4 testes passaram.' O enunciado diz 'sem criar outra'.
- **Deveria:** Teste que confira alocações (testing.AllocsPerRun), ou tirar a restrição do enunciado.
- **Conferência:** visto por um agente, que repetiu o teste

#### 40. 'Quem tem o método' aceita acender a lâmpada sem chamar Ligar

- **Corrigido:** o exercício exige uma chamada de Ligar; contar e acender à mão não passa mais.
- **Onde:** go/exercise:ponteiro-na-interface
- **Como repetir:** Em NovaLigada, trocar Ligar(l) por Acionamentos++ e l.Acesa = true. Testar.
- **Acontece:** 'Todos os 2 testes passaram.' O enunciado diz 'A lâmpada continua sendo acesa por Ligar, que conta cada acionamento.' e o ponto do exercício (passar &l a uma interface) não é exercitado.
- **Deveria:** Os testes deveriam perceber que Ligar não foi usada (por exemplo, deixar Ligar fora do código editável).
- **Conferência:** visto por um agente, que repetiu o teste

#### 41. Exercícios de concorrência aceitam soluções que ignoram o que o enunciado exige (e até com corrida de dados)

- **Corrigido:** soma-paralela exige canal e roda com -race; fechar-o-canal exige a goroutine e o close; contador-seguro e presenca exigem um mutex (RWMutex também vale).
- **Onde:** go/exercise: soma-paralela, fechar-o-canal, contador-seguro, presenca
- **Como repetir:** soma-paralela: WaitGroup sem canal; variante com as duas goroutines fazendo total += somar(...). fechar-o-canal: apagar canal e goroutine e usar um for simples. contador-seguro: atomic.Int64 no lugar de sync.Mutex. presenca: sync.Map sem mutex. Testar.
- **Acontece:** Todas: 'Todos os N testes passaram.' + selo 'Resolvido'. Enunciados: 'Cada uma manda sua soma parcial por um canal', 'Ela recebe com for range... Conserte', 'Proteja o campo total com um sync.Mutex', 'com um mutex protegendo o mapa'. A variante total += é corrida de dados (repetida 2x, aceita).
- **Deveria:** Rodar também o capítulo de canais com -race e conferir a construção pedida (ou afrouxar o enunciado).
- **Conferência:** visto por um agente, que repetiu o teste

#### 42. Deadlock por mutex reentrante é diagnosticado como 'imprimiu demais / laço que não termina'

- **Corrigido:** um deadlock com muitas goroutines aparece como deadlock, com a linha do Lock parado e a que o chamou, e o glossário explica o Lock dentro do Lock.
- **Onde:** go/exercise:saque (teste 'Mil goroutines tentando sacar 10 de um saldo de 5000')
- **Como repetir:** Em Sacar, fazer c.mu.Lock() e depois chamar c.Saldo() (que trava de novo). Testar. O teste 2 é o que aparece selecionado.
- **Acontece:** 'O programa foi interrompido porque imprimiu demais. Provavelmente um laço que não termina: confira a condição que devia fazê-lo parar.' A saída abaixo começa com 'fatal error: all goroutines are asleep - deadlock!'. Repetido 2 vezes.
- **Deveria:** Reconhecer o deadlock (o dump das goroutines é o que estoura o limite) e apontar o Lock dentro do Lock.
- **Conferência:** visto por um agente, que repetiu o teste


### Shell (4)

#### 43. "Só o nome" aceita solução que roda programas, embora o enunciado peça "sem rodar programa nenhum"

- **Corrigido:** os testes rodam com o PATH numa pasta vazia, então qualquer programa chamado pelo nome falha. O enunciado avisa.
- **Onde:** shell/exercise:nome-sem-pasta
- **Como repetir:** Resolver com: echo "$caminho" \| perl -pe 's/.*\///; s/\.[^.\n]*$//' e Testar (também passou com python3 + rev + grep).
- **Acontece:** "Todos os 3 testes passaram." O enunciado diz "Reescreva sem rodar programa nenhum, nem basename, nem sed, awk ou cut"; só esses quatro são barrados.
- **Deveria:** Recusar qualquer programa externo (ou rodar com PATH vazio), ou trocar o texto para "sem basename, sed, awk nem cut".
- **Conferência:** visto por um agente, que repetiu o teste

#### 44. "Precisa ter set -euo pipefail" recusa formas equivalentes e corretas

- **Corrigido:** regiao-sem-vendas e array-vazio aceitam qualquer grafia que ligue -e, -u e pipefail, junta ou em vários set.
- **Onde:** shell/exercise:regiao-sem-vendas (provavelmente também array-vazio, mesma regra)
- **Como repetir:** Responder com "set -eu" + "set -o pipefail" (ou "set -e -u -o pipefail") e grep ... \|\| true; Testar.
- **Acontece:** "Falta set -euo pipefail no código, que este exercício exige." / "Os testes passam, mas falta no código algo que este exercício pede para usar." O comportamento é idêntico.
- **Deveria:** Aceitar as formas equivalentes (verificar as opções ligadas, não o texto).
- **Conferência:** visto por um agente, que repetiu o teste

#### 45. Guia find: afirma que -size -1M só pega arquivos vazios, mas no find do macOS pega qualquer arquivo menor que 1 MiB

- **Corrigido:** o guia diz que -size -1M é menos de 1 MiB no Mac e que o arredondamento para cima é do find do GNU.
- **Onde:** shell/chapter:find-xargs, seção 'Pelo tipo, pelo tamanho e pela data'
- **Como repetir:** No Rascunho: printf 'ab' > dois_bytes; head -c 500000 /dev/zero > meio_mega; : > vazio; find . -type f -size -1M \| sort
- **Acontece:** Saída: ./dois_bytes ./meio_mega ./vazio. O guia diz: 'um arquivo de 2 bytes já conta como 1 MiB, e só os vazios passam'.
- **Deveria:** O arredondamento para cima antes de comparar é o comportamento do GNU find; o app roda as ferramentas BSD. Corrigir o texto (ou dizer que vale só no Linux).
- **Conferência:** visto por um agente, que repetiu o teste

#### 46. apagar-temporarios aceita script que apaga uma pasta velho.tmp vazia (find -delete sem -type f)

- **Corrigido:** há um teste com uma pasta .tmp vazia, que precisa ficar.
- **Onde:** shell/exercise:apagar-temporarios
- **Como repetir:** Submeter: find "$1" -name "*.tmp" -delete e usar Testar (feito duas vezes). No Rascunho: mkdir -p c/velho.tmp; find c -name '*.tmp' -delete; find c
- **Acontece:** 'Todos os 6 testes passaram.' No Rascunho a pasta vazia velho.tmp é apagada (rc=0, sobra só 'c'). O teste 'Pasta .tmp e .tmp no meio do nome ficam' usa velho.tmp com um arquivo dentro, que o -delete não consegue remover.
- **Deveria:** O enunciado exige 'uma pasta velho.tmp fica'; o teste deveria ter uma pasta .tmp vazia e reprovar.
- **Conferência:** visto por um agente, que repetiu o teste


### Banco de dados (2)

#### 47. WAL: os testes aceitam gravar o cabeçalho só com arquivo vazio (file.size === 0), o que perde commits depois de um checkpoint

- **Corrigido:** um teste recomeça o log com o arquivo cheio e confere o cabeçalho novo, os sais e a leitura.
- **Onde:** database/checkpoint:wal (e database/crash com 'Minhas peças')
- **Como repetir:** 1. Na walAppend, trocar 'if (wal.frames === 0)' por 'if (wal.file.size === 0)'. 2. Testar. 3. Queda de energia > Minhas peças > 'Transferências e um checkpoint' > 'Cortar em todo ponto'.
- **Acontece:** 'Todos os 11 testes passaram.', apesar de o enunciado mandar 'Quando wal.frames é 0 (vazio ou recomeçando), o cabeçalho é gravado antes'. No laboratório: '48 de 51 cortes sobreviveram', falhando depois da última operação: 'Os dados não batem com nenhuma transação'.
- **Deveria:** Um teste de acréscimo depois de o log recomeçar (frames 0 com arquivo não vazio).
- **Conferência:** visto por um agente, que repetiu o teste

#### 48. Junção: os testes aceitam ordenar os grupos do GroupBy como texto em vez de compareKeys

- **Corrigido:** o GroupBy é testado com as chaves NULL, 9, 10, 100 e '10', sozinhas e como segunda chave.
- **Onde:** database/checkpoint:join
- **Como repetir:** 1. No GroupBy.open, trocar .sort((a,b) => compareKeys(a.key,b.key)) por .sort((a,b) => String(a.key) &lt; String(b.key) ? -1 : 1). 2. Testar.
- **Acontece:** 'Todos os 13 testes passaram.' O enunciado diz 'os grupos saem na ordem da chave (compareKeys sobre os valores das chaves)'; como texto, a chave 10 vem antes da 9.
- **Deveria:** Um caso com chaves numéricas de larguras diferentes (9 e 10), ou número e texto.
- **Conferência:** visto por um agente, que repetiu o teste


### Editor de texto (1)

#### 49. 'Voltar ao texto de exemplo' apaga o texto gravado com :w sem pedir confirmação

- **Corrigido:** o menu pergunta antes de apagar o texto.
- **Onde:** editor/pocket, menu ⋯
- **Como repetir:** Escrever algo, :w, menu ⋯ > 'Voltar ao texto de exemplo', fechar e abrir o app.
- **Acontece:** O texto troca na hora, sem pergunta, e ao reabrir o app continua o de exemplo (126 caracteres): o gravado se perdeu, sem desfazer (0 mudanças). Repetido duas vezes.
- **Deveria:** Confirmar ('Apagar o seu texto?'), como faz o Restaurar dos checkpoints.
- **Conferência:** visto por um agente, que repetiu o teste


### Projeção 3D (1)

#### 50. Projetor diz que 'o desenho difere' para uma peça correta por diferença de arredondamento

- **Corrigido:** os desenhos são comparados com tolerância de um centésimo de ponto; a tela só acusa diferença que se veja.
- **Onde:** projection/pocket (Suas peças contra a referência), peça 4 Os eixos
- **Como repetir:** 1. Resolver axes com radians = degrees => degrees * (Math.PI / 180) (passa 7/7). 2. Abrir o Projetor de bolso. 3. Escolher Perspectiva. 4. Arrastar no desenho de (700,300) para (850,330), depois (620,360), depois (760,240) (Órbita -6,84°, Elevação 47,23°).
- **Acontece:** 'As contas à mostra batem, mas o desenho difere. Ligue o contorno da referência para ver onde.' Trocando só a peça 4 pela referência, ou reescrevendo como (degrees * Math.PI) / 180, nos mesmos ângulos aparece 'O mesmo desenho, as mesmas contas.' O contorno da referência risca a cena inteira, sem mostrar diferença visível.
- **Deveria:** Comparar os desenhos com tolerância: uma solução matematicamente igual e aprovada nos testes não deve ser acusada de desenhar diferente.
- **Conferência:** visto por um agente, que repetiu o teste


## Médios (145)

### App inteiro (30)

51. **“Resolvido”, “sua” e “todos os testes passaram” continuam depois de restaurar, quebrar ou trocar o código pela solução.** _todos os cursos com editor_ Acontece: Depois de restaurar, o cabeçalho ainda diz 'Resolvido' sobre o esqueleto com TODO ('15 testes, ainda sem rodar'); com 0 de 15, a Visão geral segue 'Afinidade, sua' e '1 de 19 peças são suas', e a legenda diz 'sua: passa em todos os testes'. Só o painel de testes avisa que 'O laboratório segue com a sua última versão que passou.' Deveria: O selo deve refletir o código atual (em construção), ou dizer que vale uma versão anterior. (Visto por 15 agentes.) **Corrigido:** O cabeçalho diz Resolvido só do código que passou; restaurado, trocado ou ainda sem testar, diz Já resolvido. Nas peças há o estado sua, anterior. No SQL e no Parsers, trocar o código também limpa o resultado antigo. O que é gravado não mudou.
52. **“Carregar no editor”, na folha da solução, é o botão padrão: Return troca o código do aluno sem confirmar (⌘Z desfaz enquanto a tela não muda).** _todos os cursos com editor_ Acontece: O código do aluno é substituído na hora pela referência; só o tooltip avisa ('Troca o seu código pela referência'). O botão de restaurar, na mesma tela, pergunta 'Restaurar o código inicial? O seu código dá lugar ao esqueleto do checkpoint.' cmd+z não trouxe o código de volta aqui, mas no controle remoto o menu Desfazer aparece sempre desabilitado, então não dá para afirmar que não há desfazer. Deveria: A mesma confirmação do Restaurar, ou um jeito de recuperar o código anterior. (Conferi: teclado real, no Rust.) **Corrigido:** Carregar no editor deixou de ser o botão do Return e pergunta antes de trocar código do aluno, nas quatro folhas de solução.
53. **Conteúdo rolado passa por baixo da barra do topo e se mistura com o título e o marcador.** _Visão geral, Histórico, Biblioteca do Scanner, planos e concorrência_ Acontece: “Referência › Biblioteca do Scanner” e o marcador ficam escritos por cima do texto e da tabela que passam por baixo, ilegíveis os dois (nos capítulos há fundo e linha separadora). Deveria: Barra com fundo/efeito de borda como nos capítulos. (Visto por 9 agentes.) **Corrigido:** A barra ganha fundo quando o texto rola por baixo dela, nas visões gerais, em Todos os cursos, no Histórico e demais páginas do app, na Biblioteca do Scanner, na Gramática e nos laboratórios do SQL. Falta conferir no app aberto.
54. **Falha de teste não mostra a entrada usada e aponta para um arquivo de testes que o aluno não pode ver.** _Rust e Go_ Acontece: 'ESPERADO Some(2) / OBTIDO Some(3)' e 'testes.rs:7 … assertion `left == right` failed': não diz qual função nem que lista foi passada, e testes.rs não pode ser aberto. Quando o erro de compilação é no teste (converter-erro com map_err em ler_idade), aparece um trecho de testes.rs com E0308 'Tipos incompatíveis' e a explicação genérica sobre `;` e `if` sem `else`; em ponto-na-tela o segundo dos '2 erros' também é de testes.rs. Deveria: Mostrar a chamada testada (ex.: menor(&[3, 9, 2])) ou permitir ver o teste; em erro vindo de testes.rs, dizer em português que o teste exige determinada assinatura/impl. (Visto por 9 agentes.) **Corrigido:** A falha mostra o código do teste, com a linha que falhou, e não aponta mais para um arquivo que o aluno não vê.
55. **VoiceOver lê o ícone pelo nome do símbolo: errado vira “Fechar”, certo vira “Selecionado”.** _SQL_ Acontece: Imagem 'Fechar' ao lado de 'errou'; o ícone do quadro 'NO POSTGRESQL' é lido como 'Cilindro Dividido Em Duas Metades'; imagem 'Selecionado' ao lado de 'Correto.'; botões 'resolvido, 1, Faixa de preço' com traço 'selected' em todos os resolvidos. Deveria: Rótulos 'Errado'/'Certo' (ou ícone decorativo) e sem estado de selecionado só por estar resolvido. (Visto por 9 agentes.) **Corrigido:** Os ícones de certo, errado, resolvido e em andamento têm rótulo próprio ou ficam fora do VoiceOver, no SQL, no Parsers e nas barras laterais dos cursos de peças. Falta ouvir com o VoiceOver.
56. **Enunciado, exemplo ou gramática cortados no painel, sem indicar que rolam.** _vários cursos_ Acontece: O enunciado termina em "total geral." e logo vem "Mostrar uma dica"; "COLUNAS DO RESULTADO" e "a ordem das linhas não importa" ficam abaixo da dobra. A divisória enunciado/editor não arrasta (a editor/testes arrasta). Com 3 dicas abertas o enunciado some e o editor continua grande e quase vazio Deveria: Divisória arrastável ou área que cresce com o conteúdo, e/ou esmaecimento indicando que há mais (Visto por 9 agentes.) **Corrigido:** Enunciados que rolam esmaecem na borda enquanto há mais texto (CodeUI, peças, SQL e Parsers).
57. **Erros de tipo do TypeScript passam em silêncio (assinatura errada vira “Resolvido” ou resultado “[undefined]”).** _TCP, Parsers, Banco, Editor, Navegador, Projeção_ Acontece: Nenhum aviso de tipo: os testes rodam e mostram "ESPERADO ["\"Hello, world\""] OBTIDO [undefined]". Não diz que o token tem um type inválido. Deveria: Checar tipos e apontar a linha, ou ao menos mostrar o objeto devolvido quando o token não é reconhecido. (Visto por 7 agentes.) **Corrigido:** O painel mostra o objeto devolvido no lugar de undefined; a checagem de tipos do TypeScript não foi embutida.
58. **Erro de sintaxe do JavaScript/TypeScript sai em inglês e não diz o que falta.** _cursos em TypeScript, app em português_ Acontece: 'O código não compila' + 'SyntaxError: Unexpected token', com 'Ir para a linha 52' (fim do arquivo; o defeito está na linha 31) Deveria: mensagem em português ('falta um }') ou pelo menos o token/caractere encontrado (Visto por 7 agentes.) **Corrigido:** Os erros de sintaxe e de execução do TypeScript saem em português, com o que falta e a linha, quando dá para saber.
59. **Saltos grandes ou só abrir marcam o capítulo como lido.** _Parsers (só de abrir) e todos (ao saltar para o fim)_ Acontece: Aparece o selo verde de feito e o Progresso sobe (0% → 2% → 4% → 6%). O Pratt, um capítulo longo, ficou marcado ainda no primeiro parágrafo. Os capítulos de SQL, Rust etc. não ficaram marcados do mesmo jeito (SQL seguiu em 0 de 33). Deveria: Marcar só ao chegar ao fim (como o texto do Histórico promete: "capítulos lidos até o fim"). (Visto por 6 agentes.) **Corrigido:** Em todos os cursos, um capítulo só conta como lido no fim e com pelo menos metade do texto vista; abrir ou saltar para o fim não marca.
60. **Botões de passo minúsculos (cerca de 7×12 pt).** _Banco e laboratórios de SQL_ Acontece: Os botões "Passo anterior"/"Passo seguinte" e "Cortar uma operação antes/depois" têm 7×12 pt na árvore ("Do começo" tem 14 pt de altura). Deveria: Área de clique de pelo menos 24×24 pt (Visto por 6 agentes.) **Corrigido:** Botões de passo sem borda com área de clique de pelo menos 24 por 24 em Banco, SQL e Parsers.
61. **Voltar a um capítulo reabre no topo e perde o ponto de leitura.** _todos_ Acontece: O Rascunho não mostra ‹ ›; a volta pela barra lateral cai no começo do capítulo. A falta do Voltar já foi relatada no Rust; aqui também no Go, e a posição se perde. Deveria: Voltar no Rascunho, ao ponto de onde saiu. (Visto por 5 agentes.) **Corrigido:** O Voltar está em toda tela, Rascunho incluído, e o capítulo reabre onde a leitura parou enquanto o app estiver aberto.
62. **Versão em inglês usa dados, nomes e apelidos em português.** _SQL, Go, Banco e Editor_ Acontece: Banco 'loja'; tabelas avaliacoes, produtos, pedidos...; colunas nome, preco, estoque, ativo, atributos; dados 'Mouse sem fio', 'Teclado mecânico', 'Capa protetora', 'Fone Bluetooth'; categorias 'Eletrônicos', 'Periféricos', 'Escritório'. Só a lista de tabelas traz uma glosa em inglês (avaliacoes = reviews); colunas não. Deveria: Esquema e dados em inglês, ou um glossário de colunas/valores visível para quem não lê português. (Visto por 5 agentes.) **Corrigido:** No inglês, o Esquema da loja mostra o significado de cada coluna e dos textos em português; no Editor, 'linha' virou 'line' nos testes, e os nomes de pessoas e cidades de Go e Banco ficaram.
63. **Setas de anterior/próximo param no fim de cada parte e dizem “Este é o último capítulo”.** _Banco, Editor, Navegador_ Acontece: No 4 e no 16 'Próximo checkpoint' está desativado com a dica 'Este é o último checkpoint'; no 17 'Checkpoint anterior' diz 'Este é o primeiro checkpoint'. Há 19 checkpoints. Deveria: As setas seguirem para a parte vizinha, ou pelo menos a dica dizer 'último desta parte'. (Visto por 4 agentes.) **Corrigido:** Anterior e próximo atravessam as partes nos cinco cursos de peças.
64. **Erros e avisos do arquivo de testes oculto aparecem como se fossem do código do aluno.** _Rust e Go_ Acontece: 'O arquivo não compila: 2 erros.' com 'chave-composta_test.go:9 cannot use [2]int{…} (value of type [2]int) as Posicao value in map index' e a explicação genérica sobre string(r), strconv.Itoa e float64(n). O arquivo do aluno compila. Deveria: Dizer que o código compila mas não combina com o que os testes esperam (aqui, a chave [2]int), sem a explicação de conversão. (Visto por 4 agentes.) **Corrigido:** Erro de compilação no arquivo de testes diz que o código não combina com os testes, sem a explicação do glossário.
65. **Não há botão para parar um programa em execução.** _Rascunho de Rust, Go e Shell_ Acontece: Só aparece o selo 'Rodando'; o botão Executar continua com a mesma aparência e é preciso esperar os 5 s até 'Interrompido depois de 5 s'. Enquanto roda, o painel ainda mostra o erro da execução anterior e a marca vermelha na linha 3 do script novo. Deveria: Botão Parar no lugar de Executar e resultado/marcas antigos limpos ao começar a rodar. (Visto por 3 agentes.) **Corrigido:** Botão Parar (⌘.) nos Rascunhos: encerra só aquela execução, mantém o que já saiu e não aparece como falha.
66. **Enunciado não diz os campos e as assinaturas que o código precisa usar.** _Banco e Navegador_ Acontece: Lista 'getU32, putU32 e Header.SCHEMA_COOKIE' e 'pager.allocate() devolve uma Page nova', mas não diz page.data nem page.number, nem as assinaturas de getU32/putU32, nem first/next/rowid()/record() do Cursor (só 'da parte 2'). Chutando page.bytes: 3/13 com TypeError. As dicas também não citam .data. Deveria: Listar page.data, page.number, getU32(data, at), putU32(data, at, valor) e os métodos do Cursor usados. (Visto por 3 agentes.) **Corrigido:** Os enunciados do Banco e do Navegador listam os campos, as assinaturas e os métodos do que vem pronto.
67. **“Próximo exercício”, no fim de um capítulo, pula a leitura do capítulo seguinte.** _Rust e Go_ Acontece: Vai direto para o 1º exercício do capítulo seguinte ('Próximo: Quarto da fila.', 'Para no primeiro erro', 'Quem é quem'), sem passar pela leitura nem avisar que mudou de capítulo. Deveria: Levar à Leitura do próximo capítulo ou oferecer as duas opções. (Visto por 2 agentes.) **Corrigido:** Depois do último exercício do capítulo, o botão leva à leitura do próximo, se ela ainda não foi feita.
68. **O subtítulo do exercício entrega a resposta.** _Go e Shell_ Acontece: Sob o título: 'o for range sobre uma string anda de runa em runa' (Preveja 'Posições que pulam'), 'descartar a posição do range com _' (Faça compilar), 'a variável do laço é nova a cada volta' (Preveja 'Adiado dentro do laço'); 'errors.Is em vez de ==' ('Erro embrulhado não é igual') Deveria: O conceito só deveria aparecer depois da resposta, ou o subtítulo ser neutro (Visto por 2 agentes.) **Corrigido:** O conceito fica escondido até o exercício ser resolvido, respondido ou ter a solução vista.
69. **Busca ⌘K diz “Nada encontrado” enquanto ainda procura.** _busca_ Acontece: 'Nada encontrado para “parsers: lookahead”.' por mais de 4 s; em seguida aparecem 'lookahead', 'Lookahead e backtracking' etc. Deveria: Mostrar indicador de busca em andamento até o resultado chegar. (Visto por 2 agentes.) **Corrigido:** A busca diz “Buscando…” até o resultado chegar.
70. **Painel da busca ⌘K continua aberto por cima depois de trocar de curso ou de tela pelo menu/atalho.** _busca global_ Acontece: A tela troca por baixo e o painel, com a consulta e os resultados, continua flutuando. Deveria: Fechar o painel ao navegar. **Corrigido:** O painel da busca fecha quando a tela ou o curso muda.
71. **‹ › mudam de significado: nos capítulos são Voltar/Avançar, nos exercícios são Exercício anterior/Próximo.** _todos os cursos de código (visto em Rust)_ Acontece: No capítulo o botão é 'Voltar' (histórico, sem atalho: ⌘[ não faz nada); no exercício, no mesmo lugar e com o mesmo ícone, é 'Exercício anterior (⌘[)' e não há como voltar ao capítulo de onde veio. Deveria: Ícones/posições distintos para histórico e para anterior/próximo, ou os dois disponíveis. **Corrigido:** Nos exercícios, anterior e próximo usam setas para cima e para baixo; as laterais ficam só para o histórico.
72. **Abrir um resultado da busca de outro curso não deixa voltar para onde se estava.** _busca global_ Acontece: Abre o capítulo do Shell com 'Voltar' desligado. Deveria: Voltar levar à tela (e ao curso) de origem. **Corrigido:** O Voltar é do app e atravessa cursos: leva à tela de onde a busca saiu.
73. **Zerar progresso apaga coisas diferentes conforme o curso: no SQL os dois idiomas, nos outros só o atual.** _Learn Things ▸ Zerar o progresso de …_ Acontece: SQL: 'apaga o progresso de SQL em português e inglês'. Rust/Parsers: 'em português. O progresso em inglês fica.' TCP/Banco/Editor/Navegador/Projeção: 'em português', sem dizer o que acontece com o inglês. Deveria: Mesmo comportamento e mesmo texto em todos os cursos. **Já estava:** Os outros cursos já apagam o que vale nos dois idiomas e dizem que o código do outro fica; o SQL tem um arquivo só, apaga tudo e diz isso.
74. **'Abrir no curso' durante a revisão mostra o item já respondido, com a resposta certa e o 'Por quê'.** _review -> rust/exercise:bytes-do-cafe e sql/chapter:c01_ Acontece: O curso abre com 'Acertou.', a opção marcada como 'resposta certa' e a explicação; na pergunta SQL aparecem 'correta' e 'sua resposta'. Dá para copiar a resposta e subir o item na escada. Deveria: Abrir com a resposta escondida enquanto o item está pendente, ou só oferecer o link depois de responder. **Corrigido:** “Abrir no curso” só aparece depois da resposta.
75. **'Volta daqui a 1 dias.' (e 'in 1 days') depois de acertar um exercício com dicas.** _review (cartão de exercício refeito)_ Acontece: 'Acertou, com dicas. Volta daqui a 1 dias.' Deveria: 'Volta amanhã.' / 'It comes back tomorrow.' (ReviewView.swift, verdict: o plural não trata 1). **Corrigido:** Com um dia, o texto diz “Volta amanhã.” e “It comes back tomorrow.”.
76. **Item aberto a partir de Revisão, Pontos fracos ou Histórico não tem como voltar para a lista.** _curso aberto por 'Abrir no curso' / linha de Pontos fracos / linha do Histórico_ Acontece: O curso abre no item, sem botão de voltar: 'Voltar' fica desligado no SQL e as setas dos cursos de código são 'exercício anterior/próximo'. É preciso saber ⌃⌘R/⌃⌘H ou usar o menu. Deveria: Um 'Voltar à revisão / Pontos fracos / Histórico' visível. **Corrigido:** O mesmo Voltar leva do item aberto à Revisão, aos Pontos fracos ou ao Histórico.
77. **Na janela mínima, Testar/Executar somem para o menu de sobra (»).** _rust/exercise:dividir, go/exercise:media, exercício SQL "Estoque baixo", parsers/exercise:parenteses (mesmo sem barra lateral, até em 460 pt); rust/playground (Executar)_ Acontece: O botão azul Testar desaparece da barra; sobra só » (em Go o » chegou a aparecer como um círculo vazio). O painel de baixo manda "Use Testar (⌘↩)" sem haver botão. No Rascunho do Rust, o Testar fica e o Executar (ação principal, que o texto cita) vai para o menu. Shell, Editor, Banco, Navegador e Projeção mantêm o Testar. A partir de 800 pt o Testar volta em Rust e Go. Deveria: A ação principal nunca vai para o menu de sobra; saem antes breadcrumb, restaurar e solução. **Corrigido:** No macOS 26.1 ou mais novo, Testar e Executar têm prioridade alta na barra, e Restaurar e Solução vão antes para o menu de sobra.
78. **Resultados dos testes ficam ilegíveis em janela estreita ou texto grande.** _editor/checkpoint:lines, database/checkpoint:catalog, browser/checkpoint:boxes, projection/checkpoint:plane em 730; editor em 730/1160 com texto no máximo_ Acontece: A lista de testes fica com metade da largura e o detalhe vira uma coluna de ~200 pt: "{ text:" / "\"um\ndois" quebrados em 4 a 6 linhas; no texto máximo sobra um ":" sozinho numa linha. No Navegador: "buildBoxes : '&lt;p>a&lt;/… [\"blo…a\\\"\"]" (nada se lê) e "Próxima peça: Blocos." quebra em 3 linhas. Deveria: Empilhar lista e detalhe (ou ESPERADO/OBTIDO) quando estreito. **Corrigido:** No painel estreito a lista de testes vira um menu e o detalhe usa a largura toda; valores e botões descem quando não cabem.
79. **Editor de código não tem nome acessível em nenhum curso.** _todo exercício/checkpoint/Rascunho/Gramática (Rust, Go, Shell, SQL, Parsers, TCP, Banco de dados, Editor, Navegador, Projeção)_ Acontece: O TextArea aparece sem rótulo (só o valor, o código inteiro). Em LearnUI/CodeEditor.swift e EditorViews.swift não há setAccessibilityLabel. Deveria: Rótulo como "Editor de código, ola.rs" **Corrigido:** O editor diz ao VoiceOver o que é e o nome do arquivo ou exercício.
80. **A busca destaca letras soltas na página.** _busca ⌘K → capítulo_ Acontece: O capítulo do Pratt abre com toda letra “o” do texto e do código pintada de amarelo. Deveria: Destacar a frase ou só as palavras inteiras. (Conferi: teclado real.) **Corrigido:** Palavra de uma ou duas letras só é destacada inteira, e nem isso quando a busca tem palavras maiores.

### Modo vim (2)

81. **u do vim perde o que foi digitado quando o texto é trocado com o editor em Inserir (Restaurar, Restaurar o original, carregar exemplo).** _shell/playground (Exemplos ▸ Trocar), shell/exercise:ola (Restaurar), parsers/exercise:scanner-peek (Restaurar), parsers/grammar (Restaurar o original)_ Acontece: O u volta ao texto de antes de entrar em Inserir: o que foi digitado naquela inserção some e ⌃r não o traz. A faixa continua 'Inserir' depois da troca, e o primeiro 'u' digitado ali entra como texto. No Shell, ⌘Z (controle remoto) ainda recuperou o texto. Deveria: u deveria trazer exatamente o código que estava no editor; a troca vinda de fora deveria encerrar a inserção (voltar ao Normal) antes. **Corrigido** com o item 7.
82. **Modo vim: ⌃r parou de refazer numa sessão longa, até reabrir o app.** _editor/checkpoint:lines_ Acontece: u desfaz, ⌃r não faz nada. Deveria: ⌃r refaz sempre que houve u. **A confirmar:** visto por três agentes, ninguém conseguiu repetir; no meu teste ⌃R funcionou. **Não procede:** O relato (u e depois ⌃r) não se reproduziu: 6764 pares sorteados voltaram ao texto. Corrigido um caso vizinho: depois de um ⌘Z, o ⌃r dizia que não havia o que refazer; agora usa o refazer do sistema.

### TCP e HTTP (7)

83. **Desafios mantêm o resultado antigo ("vencido" ou 0/4) depois que a peça muda.** _tcp/challenges (selos dos cartões e contador da barra lateral)_ Acontece: Cartões com "vencido" e, no mesmo cartão, "Ainda não rodou."; barra lateral "4/4" embora o código atual perca os 4. No sentido inverso continua "0/4" com o código já consertado. Deveria: Indicar que o resultado é de uma versão anterior das peças, ou zerar o selo quando uma peça muda. **Corrigido:** A vitória do desafio guarda a versão das peças e deixa de contar quando o código muda; a tela roda de novo ao abrir.
84. **Inspetor: resposta ARP rotula o destinatário como "MAC procurado" / "IP procurado".** _tcp/network, painel Quadro, cenário Perda no meio_ Acontece: "MAC procurado 02:00:00:00:00:02" e "IP procurado 10.0.0.2", que são de quem perguntou; o procurado era 10.0.0.1. Deveria: Na resposta, rotular como MAC/IP do destinatário. **Corrigido:** Os rótulos da resposta ARP em português agora dizem destinatário.
85. **Aviso de "Minhas peças" é cortado e não dá para ler o que é referência.** _tcp/network e tcp/sender, janela 1440x900_ Acontece: "Suas: ByteStream, Reassembler, wrap, unwrap, TCPReceiver, TCPSender, NetworkInterface, Router. O resto é a..." Deveria: Quebrar em duas linhas. **Corrigido:** A nota das peças na Rede de bolso não é mais cortada e fica alinhada.
86. **Com "Minhas peças", RTO e timer viram "—" por falta de um método inspect que o enunciado nunca pede.** _tcp/network (painel Conexões) e tcp/sender (cartões)_ Acontece: "RTO —", "timer —"; a explicação só existe no tooltip: "Esta peça não mostra o RTO (falta o método inspect)". Deveria: Citar inspect (opcional) no enunciado ou no código inicial, ou explicar na própria tela. **Corrigido:** Sem inspect(), a tela explica uma vez o que falta, e o enunciado do TCPSender descreve o inspect() opcional.
87. **Passo 1 de "Perda no meio": Rede de bolso e laboratório do emissor discordam sobre o SYN em voo.** _tcp/network e tcp/sender (Referência), passo 1_ Acontece: Rede de bolso: SYN_SENT, "em voo 1", timer 1.000 ms. Emissor: "em voo 0", "Nada em voo. O temporizador fica parado.", "Próximo seq 0", e ao mesmo tempo "TEMPORIZADOR vence em 1.000 ms". Deveria: Os dois mostrarem o mesmo estado, sem a contradição do temporizador. **Corrigido:** O que está em voo vem do estado do emissor, e a tela diz quando o segmento ainda não saiu para o fio.
88. **Sem resposta, o Cliente HTTP culpa as peças do aluno quando o problema é o pedido (corpo menor que Content-Length ou vazio).** _tcp/http-client, Seu pedido com Minhas peças_ Acontece: "Nada voltou antes de o tempo do cenário acabar. Com Minhas peças, uma das suas pode ter travado: abra a peça e rode os testes, ou troque para Referência para comparar." Na Referência: só "Nada voltou antes de o tempo do cenário acabar." Deveria: Dizer que web ainda espera N bytes do corpo (como já faz quando falta a linha vazia) e não sugerir defeito na peça. **Corrigido:** Um pedido incompleto agora diz qual parte o servidor ainda espera.
89. **Botões do Cliente HTTP viram "M… …" e "Ver n…" na janela mínima.** _tcp/http-client, 730x732_ Acontece: Os dois botões ao lado de "Pedido GET /" ficam como "M... ..." e "Ver n...", impossíveis de entender. Deveria: Quebrar a linha ou usar só o ícone com dica. **Corrigido:** A barra do Cliente HTTP passa para duas linhas quando não cabe em uma.

### SQL (37)

90. **Figuras largas saem cortadas na janela padrão, e “Ampliar” não amplia.** _guia de SQL_ Acontece: Inline o quadro 'índice (email) guarda o id' é cortado à direita ("A figura continua à direita: role para o lado ou clique em Ampliar"); a folha de Ampliar mostra a figura no mesmo tamanho (caixa 'índice PK' ~151 pt nos dois), com área sobrando embaixo. No c32, a Figura 1 corta o quadro 'produto'; a Figura 2 cabe inteira e mesmo assim diz 'A figura continua à direita'. Deveria: A figura deveria caber na coluna (escalar) e Ampliar deveria mostrá-la maior. (Visto por 14 agentes.) **Corrigido:** A figura mais larga cabe na coluna da janela padrão, e a folha de Ampliar usa a janela principal e a largura toda.
91. **Concordância errada na correção: “o esperado são 1”, “linhas sobram (ou tem valores diferentes)” e, em inglês, “rows are extra (or has…)”.** _SQL, todos os exercícios_ Acontece: "Seu resultado tem 5 linhas; o esperado são 1."; "(ou tem valores diferentes)"; cabeçalho 'sessao'; 'ESTADO COMMITADO VISTO POR UMA TERCEIRA CONEXÃO'. Deveria: 'o esperado é 1', 'têm', 'sessão', 'estado confirmado'. (Visto por 10 agentes.) **Corrigido:** A contagem concorda com o verbo nos dois idiomas e o rótulo diz 'Estado confirmado'; 'sessao' ficou, porque é nome de coluna sem acento.
92. **Cabeçalho do erro de SQL mostra o comando em MAIÚSCULAS e cortado, inclusive textos entre aspas.** _SQL_ Acontece: '42601 em SELCT COUNT(*) FORM', '23P01 em INSERT INTO RQ', '2BP01 em ALTER TABLE CUPONS_CHAR': nomes de tabela aparecem em maiúsculas, diferentes do que foi digitado Deveria: Mostrar o trecho como escrito, ou só o comando (INSERT) em maiúsculas (Visto por 9 agentes.) **Corrigido:** O cabeçalho do erro mostra o começo do comando como foi digitado.
93. **Exercícios corrigidos por plano despejam o JSON cru do EXPLAIN como “Resultado”.** _guia de SQL_ Acontece: Abaixo do plano desenhado aparece 'RESULTADO · 1 LINHA / QUERY PLAN' com dezenas de linhas de JSON ('"Node Type": "WindowAgg", "Parallel Aware": false, ...'), empurrando 'Solução de referência' para muito longe (também na resposta errada). Deveria: Mostrar só o plano desenhado; JSON, se houver, recolhido. (Visto por 6 agentes.) **Corrigido:** O JSON do EXPLAIN não aparece mais; fica só o plano desenhado.
94. **Resposta recusada aparece junto de “Erro esperado: este exemplo existe para mostrar exatamente esta falha”.** _exercícios de erro do SQL_ Acontece: Quadro vermelho 'O código é o esperado (2BP01), mas o erro veio de outro lugar' e logo abaixo quadro 'Erro esperado ... Este exemplo existe para mostrar exatamente esta falha.' Deveria: Numa resposta recusada, mostrar o erro como erro comum; em exercício, dizer 'exercício', não 'exemplo' (Visto por 5 agentes.) **Corrigido:** Numa resposta recusada o erro aparece como erro comum, e no exercício a frase não fala mais em exemplo.
95. **Quando só o caso oculto falha, a tabela RESULTADO mostra dados modificados sem avisar.** _SQL_ Acontece: Após Verificar: 'RESULTADO · 1 LINHA Rio de Janeiro 6'. Após Executar na loja: São Paulo 6, Belo Horizonte 2. A tabela do Verificar é a do banco alterado do caso escondido, mas tem o mesmo título 'RESULTADO' e nada diz isso; 'Ver resultado esperado' também é do caso alterado. Deveria: Rotular como 'resultado da sua consulta no caso de teste (dados alterados)', ou mostrar o resultado da loja. (Visto por 4 agentes.) **Corrigido:** O resultado de um caso extra avisa que as linhas vêm dos dados daquele teste, e não dos da loja.
96. **A correção não confere o nome das colunas que o enunciado pede.** _guia de SQL_ Acontece: 'Correto. O resultado é igual ao da solução.' com colunas 'qualquer' e 'zzz' (enunciado: 'Colunas: id, local.'); no ex. 19 a coluna 'count' é aceita no lugar de 'linhas'. Deveria: Recusar, ou aceitar avisando que os nomes diferem do pedido. (Visto por 3 agentes.) **Corrigido:** A resposta certa com outros nomes de coluna é aceita com um aviso que diz quais nomes o enunciado pede.
97. **Exercícios sem correção automática abrem um editor SQL que trata a resposta em texto como SQL.** _guia de SQL_ Acontece: 'Erro 42601 em A) SYNCHRONOUS_COMMIT = syntax error at or near "a"' Deveria: Campo de anotações (ou placeholder explicando que é rascunho e que Executar só roda SQL); sem realce/erro de SQL em texto livre (Visto por 3 agentes.) **Corrigido:** O editor dos exercícios abertos diz que é um rascunho, não realça texto comum como SQL e só executa SQL.
98. **Exercícios aceitam resposta que ignora uma regra do enunciado porque os dados não a testam (c30 ex. 2, c31 ex. 16 e 24).** _guia de SQL_ Acontece: Todas dão "Correto. O resultado é igual ao da solução." (ex16: consulta nos dados confirma 0 categorias com empate no preço máximo). Deveria: Dados (ou um caso escondido, como o que já existe em outros exercícios) em que o arredondamento, o empate e o cliente sem pedido mudem o resultado. (Visto por 2 agentes.) **Corrigido:** Os três exercícios ganharam um caso extra que recusa as respostas do relatório.
99. **Exercício 27 expõe view de outro capítulo (c21.v_precos) como causa do erro.** _sql/chapter:c02, exercício 27_ Acontece: 'view c21.v_precos depends on column preco of table produtos' (o aluno nunca criou essa view; o DROP falha mesmo sem ele criar nada) Deveria: Isolar o exercício dos objetos de outros capítulos ou avisar no enunciado **Corrigido:** O enunciado avisa que a view c21.v_precos, de outro capítulo, também depende da coluna.
100. **c24 ex3: plano() do capítulo devolve NULL para o custo; um exercício 'dificuldade 1' só se resolve escrevendo função PL/pgSQL.** _sql/chapter:c24 exercício 3_ Acontece: Resultado NULL e 'usaria_jit NULL'; só a dica 1 revela: 'A função plano() não serve, porque usa COSTS OFF: escreva uma função parecida, com custos.' PL/pgSQL só é ensinado no capítulo 26. Deveria: Oferecer um helper com custos (ou avisar no enunciado que plano() não traz custos e que se pode usar o valor lido do EXPLAIN). **Corrigido:** O enunciado diz que plano() não traz custos e que o número pode ser lido no EXPLAIN e escrito à mão.
101. **c24 ex11 aceita NOT EXISTS sem o filtro 'valor &lt;= 999' pedido no enunciado.** _sql/chapter:c24 exercício 11_ Acontece: 'Correto. O resultado é igual ao da solução.' (com_not_in 0, com_not_exists 2000 nos dois casos). Deveria: Os dados deveriam ter algum cliente só com pedidos > 999, para o filtro fazer diferença e a armadilha ficar visível. **Corrigido:** Um caso extra tem clientes só com pedidos acima do limite e recusa quem esquece o filtro.
102. **c25 ex17: VIRTUAL em vez de STORED é recusado com mensagem sem relação com o erro ('esperado 6 linhas').** _sql/chapter:c25 exercício 17_ Acontece: 'Certo com os dados da loja, mas não neste caso: com mais uma conta aberta assim que a coluna gerada existe. Seu resultado tem 5 linhas; o esperado são 6.' A conta 'aberta' não aparece para a resposta com VIRTUAL; a diferença real (STORED) não é citada. Deveria: Dizer que a coluna precisa ser STORED (ou aceitar VIRTUAL, se for equivalente). **Corrigido:** O nome do caso explica a diferença entre STORED e VIRTUAL.
103. **Editor do exercício 6 apareceu uma vez com a consulta colada no exercício 5, e ficou salvo assim.** _sql/chapter:c04 ex. 5 e ex. 6_ Acontece: Os dois editores mostraram 'SELECT categoria_id, count(*) AS ativos ... HAVING count(*) >= 4;' e, após reabrir o app, o ex. 6 ainda estava com a consulta do ex. 5 (a resposta certa dele foi perdida). Pode ser efeito do controle remoto; vale Deveria: Cada editor guarda só o próprio texto. **A confirmar:** visto uma vez, pode ser efeito do controle remoto. **Não procede:** Cada editor lê e grava só pelo id do próprio exercício, e o código não tem caminho para misturar os textos; visto uma vez, por controle remoto.
104. **Tabelas próprias dos capítulos não têm colunas descritas em lugar nenhum da interface.** _sql/chapter:c03 e c05 (catalogo, feed_fornecedor, preco_reajuste, visita, metas, faixas, promocoes, contas_g…); sql/schema_ Acontece: 'Esquema da loja' mostra só as 8 tabelas de public. Chutei metas.valor e veio 'column "valor" does not exist'; foi preciso rodar SELECT * FROM metas para descobrir mes, uf, meta. Deveria: Mostrar as tabelas do schema do capítulo (colunas e algumas linhas) no Esquema ou no próprio cartão. **Corrigido:** O Esquema mostra também as tabelas próprias de cada capítulo, com colunas, chaves e dados, e o painel do capítulo leva até elas.
105. **Capítulo 5 manda para o 'capítulo 8' em WITH RECURSIVE, que está no capítulo 7.** _sql/chapter:c05, seção 5.4, 'Dois níveis: o gerente do gerente'_ Acontece: 'para profundidade arbitrária você precisa de recursão (WITH RECURSIVE, capítulo 8).' O capítulo 8 é Window functions; 'CTEs recursivas' é a seção 7.6. Deveria: 'capítulo 7'. **Corrigido:** O texto manda para o capítulo 7.
106. **Uma vez, o fim do capítulo 10 ficou em branco abaixo de 'Para ir além' (sem links nem Anterior/Próximo) e a rolagem dizia estar no fim.** _sql/chapter:c10, fim do capítulo_ Acontece: Só o título 'Para ir além' e área vazia; rolar mais para cima e para baixo não trouxe o resto (visto em 3 capturas na mesma sessão). Deveria: Links e botões de navegação sempre desenhados. **A confirmar:** visto numa sessão só. **Não procede:** Não reproduzido: numa janela de teste rolada quatro vezes até o fim do capítulo 10, os links e os botões apareceram desenhados na captura final; nenhuma causa encontrada no código.
107. **Exemplos com várias falhas via SAVEPOINT mostram só o primeiro erro, em vermelho, e o texto fala em várias.** _sql/chapter:c12 12.4 (arco, 'três inserções'), 12.9 (eventos_status, 'duas inserções'); c11 11.6 (atendimentos, '23503 e 23505')_ Acontece: Uma única caixa 'Erro 23503' (vermelha, não 'erro esperado'); os dois 23514 não aparecem, só 'SAVEPOINT · ROLLBACK · ROLLBACK · ROLLBACK'. O texto diz 'As três inserções inválidas falham, cada uma pelo motivo certo' e, no 12.9, 'leia o nome da constraint na mensagem' Deveria: Uma caixa de erro esperado por comando que falhou **Corrigido:** Cada comando que falha tem a sua caixa, na ordem, marcada como erro esperado.
108. **Enquanto uma consulta longa roda, as outras ficam na fila sem aviso, e 'Interromper' do cartão em espera cancela a consulta de outro cartão.** _sql/chapter:c12, 12.1 (vale para qualquer capítulo de SQL)_ Acontece: O segundo cartão mostra o mesmo spinner de quem está rodando; o Interromper dele encerra a primeira consulta ('canceling statement due to user request' no cartão de cima) e a segunda então roda. A consulta infinita não tem tempo limite e, fora da tela, só resta um spinner junto ao nome do banco Deveria: Dizer 'aguardando outra consulta', Interromper cancelar só a própria (ou nomear a que vai cancelar) e haver um tempo limite **Corrigido:** O cartão em espera diz que aguarda a vez, e Interromper cancela só o próprio pedido.
109. **Solução de referência do exercício 29: reserva cancelada continua bloqueando o quarto.** _sql/chapter:c13, exercício 29, solução comentada_ Acontece: Erro 23P01 conflicting key value violates exclusion constraint: a reserva cancelada impede a nova. Como cancelada_em está em reservas, não dá nem para pôr WHERE na EXCLUDE; o 'Por quê' não menciona o problema. Deveria: Levar o cancelamento (ou um boolean ativo) para reserva_quartos e usar EXCLUDE ... WHERE (ativa), ou apagar as linhas de quartos ao cancelar, e dizer isso **Corrigido:** A tabela reserva_quartos ganhou a coluna ativa, a exclusão vale só para as ativas e o porquê explica o cancelamento.
110. **Exemplo 'Deduplicação ligada e desligada' mostra 7 linhas 'eventos_pkey' com tamanhos diferentes.** _sql/chapter:c14, 14.1, exemplo 'Deduplicação ligada e desligada'_ Acontece: RESULTADO 3 · 9 LINHAS: eventos_pkey 456 kB, 1112 kB, 544 kB, 4408 kB, 2208 kB, 2208 kB, 1712 kB, ix_tipo 1368 kB, ix_tipo_nodedup 4416 kB. A consulta em pg_class filtra só relname e pega os eventos_pkey de todos os schemas do banco. Deveria: 3 linhas; filtrar com oid IN ('ix_tipo'::regclass, ...) ou relnamespace = 'c14'::regnamespace **Corrigido:** A consulta compara oid com regclass e devolve três linhas; nenhum outro exemplo do curso tem a mesma falha.
111. **PREPARE sobrevive entre execuções apesar do selo 'desfeito ao final': rodar de novo dá 'already exists'.** _Exemplos e exercícios SQL (visto em sql/chapter:c14, ex 29)_ Acontece: 1ª vez funciona; 2ª: '42P05 ... prepared statement "leak1" already exists', embora o cartão diga 'TRANSAÇÃO desfeita ao final'. ROLLBACK não remove prepared statements. Deveria: Rodar DEALLOCATE ALL (ou DISCARD ALL) após cada execução **Corrigido:** Depois de uma execução desfeita o app limpa os comandos preparados e as travas de sessão.
112. **Exercício 7 do cap. 14 errado: veredito de página lida vira 'le_so_o_necessario f' e expõe comandos internos.** _sql/chapter:c14, exercício 7_ Acontece: 'Certo com os dados da loja, mas não neste caso: contando as páginas lidas para achar todos os erros desde maio. 1 linha esperada não aparece. 1 linha sobra (ou tem valores diferentes).' + tabela 'le_so_o_necessario \| f' + 'COMANDOS CREATE INDEX · SET · SET · CREATE FUNCTION' (o aluno só escreveu o CREATE INDEX) Deveria: Dizer em uma frase que o índice lê páginas demais (quantas leu e o limite) e esconder comandos do verificador **Corrigido:** A recusa diz quantas páginas a consulta leu e o limite, e esconde os comandos do corretor.
113. **Cap. 15: conta errada 2.07 × 2000 = 4134 (é 4140) e exercício 4 recusa o total calculado como o texto ensina.** _sql/chapter:c15 figura 1, seção 15.3 e exercício 4_ Acontece: Figura: 'total de linhas do interno = rows × loops = 2.07 × 2000 = 4134'; texto: 'em média 2.07 linhas por vez: 4134 no total'; o exercício recusa 4140 ('só difere na coluna total'). Deveria: Dizer que rows=2.07 é arredondado (≈ 4140; o exato é 4134) e, no enunciado, pedir o total exato ou aceitar o produto. **Corrigido:** A figura, o texto e o enunciado dizem que 2.07 é arredondado (4140) e que o total exato é 4134.
114. **Recusa por método proibido diz 'Certo com os dados da loja, mas não neste caso'.** _sql/chapter:c15 exercícios 10 e 19_ Acontece: 'Certo com os dados da loja, mas não neste caso: conferindo os índices e os tipos de join depois do seu script. 1 linha esperada não aparece...' com tabela 'desligou_join t \| criou_indice f'. Deveria: Mensagem direta: 'o enunciado proíbe desligar tipos de join' (ou enable_*), sem dizer que está certo nem mostrar colunas internas t/f. **Corrigido:** A recusa diz direto o que o enunciado proíbe, sem afirmar que está certo nem mostrar colunas internas.
115. **Cap. 16 ex. 1 aceita índice parcial em coluna sem relação com a consulta.** _sql/chapter:c16 exercício 1_ Acontece: 'Correto. O plano tem o que o exercício pede.' com Bitmap Index Scan em vendas_canal_idx (o índice é varrido inteiro e cupom vira Filter). Deveria: Recusar: exigir Index Cond em cupom ou conferir páginas lidas, como no ex. 21. **Corrigido:** O exercício mede as páginas lidas e recusa o índice parcial em canal.
116. **Consulta de verificação mostra os limites da partição sob colunas sem relação ('tipo', 'regiao') e a mensagem aponta a coluna errada.** _sql/chapter:c17 exercícios 10 e 4_ Acontece: 'Uma linha quase bate: só difere na coluna "tipo" da consulta de verificação.' A tabela tem uma linha 'limites \| NULL \| FOR VALUES FROM (...)' embaixo das colunas 'particao \| id \| tipo' (no ex. 4, coluna "regiao"). Deveria: Mensagem falando dos limites da partição, ou coluna própria 'limites' na consulta de verificação. **Corrigido:** A verificação dos exercícios 4 e 10 tem uma coluna limites própria.
117. **Índice 'Neste capítulo' destaca a seção errada depois de saltar por ele.** _sql/chapter:c18, painel direito_ Acontece: Conteúdo mostra 18.2 e o índice continua destacando 18.6 (e 18.1 estando em 18.3) Deveria: Destacar a seção visível **Corrigido:** O salto pelo índice solta a posição da rolagem; testado num app mínimo, onde o destaque desatualizado não se reproduziu.
118. **Depois de saltar pelo índice e rolar, o primeiro clique (ou um relayout) joga a página de volta ao início da seção e o clique se perde.** _sql/chapter:c18_ Acontece: A página volta ao título 18.3 e o exemplo não roda (visto também em 18.1 e 18.2). Rolagem feita pelo controle remoto: conferir com trackpad Deveria: O clique acionar o botão sem mover a página **A confirmar:** visto com rolagem simulada. **Corrigido:** Depois do salto a página deixa de ficar presa no título; reproduzido e corrigido num app mínimo.
119. **Mensagem 'Certo com os dados da loja, mas não neste caso: ...' é truncada de sentido e difícil de entender.** _sql/chapter:c20, exercícios 7 e 12_ Acontece: 'Certo com os dados da loja, mas não neste caso: numa fila que só entrega o job a quem o travou ao escolher, sem esperar pelos travados.' / '...mas não neste caso: acompanhando o estado da FK depois de cada ALTER TABLE.' Deveria: Frase completa, ex.: 'Testamos também com o job 1 travado por outro worker: seu comando não devolveu linha; devia pegar o próximo livre.' **Corrigido:** As recusas dos casos extras são frases completas, com texto próprio nos exercícios citados.
120. **Enunciado do ex. 18 começa com "Sem ordenar e sem filtrar", mas a resposta exige WHERE e ORDER BY.** _sql/chapter:c21 ex. 18 (O maior LIMIT seguro)_ Acontece: Enunciado: "Sem ordenar e sem filtrar, use ctid para descobrir qual o maior LIMIT..." e a solução é "WHERE estoque = 0 ORDER BY produtos.ctid LIMIT 1" Deveria: Separar: "A consulta X não ordena nem filtra. Descubra... (a sua consulta pode filtrar e ordenar)" **Corrigido:** O enunciado separa a consulta dada, que não ordena nem filtra, da consulta que o aluno escreve.
121. **Quando só casos ocultos falham, a tela mostra o caso que passou aberto e os que falharam ficam fora da vista.** _sql/exercise:* (visto em estoque-baixo, meses-seguidos)_ Acontece: "2 de 4 testes passaram" e logo abaixo "Banco original" verde expandido com duas tabelas; "Empate no estoque: falhou" só aparece depois de rolar ~460 pt Deveria: Abrir/rolar até o primeiro caso que falhou (e recolher os que passaram) **Corrigido:** Os casos que passaram se fecham, e a primeira falha abre e vem à vista.
122. **Contagem de linhas e lista de tabelas do inspetor do editor não mudam depois de gravar no banco.** _sql/editor, inspetor "Tabelas da loja"_ Acontece: "avaliacoes 128 linhas" com SELECT count(*) = 0 na mesma tela; minha_tabela (schema public) não aparece Deveria: Atualizar as contagens e a lista após cada execução que grava **Corrigido:** O painel lê as tabelas do banco e atualiza lista e contagens depois de cada execução que pode gravar.
123. **Sincronizar o catálogo exige RETURNING merge_action() que o enunciado não pede.** _sql/exercise:sincronizar-catalogo_ Acontece: 3 de 7 testes: "Seu código não devolveu nenhuma linha de resultado. O exercício espera uma consulta (ou um comando com RETURNING) no fim." O enunciado não cita RETURNING, nem as colunas acao e id, e não há o bloco 'Colunas do resultado' Deveria: Enunciado pedir 'devolva com RETURNING merge_action() AS acao, p.id', como o de Cobrar os pendentes **Não procede:** O enunciado já pede RETURNING merge_action() AS acao, p.id nos dois idiomas.
124. **Sugestão de mexer no work_mem não produz efeito nenhum com a consulta da tela.** _sql/plan_ Acontece: "Mexa no work_mem ao lado e veja quando o hash ou o sort deixa de caber na memória: com pouca, o Hash ganha lotes e o Sort vai para o disco." Com 64 kB o Hash continua com 11 kB, sem lotes, e nada vai a disco Deveria: Uma consulta (ou tabela do cap. 16) em que o efeito apareça, ou não prometer o efeito **Corrigido:** A sugestão só promete o efeito quando o plano usa memória bastante; senão indica uma consulta que vai a disco.
125. **Roteiro de concorrência promete 'estoque termina em 10' e mostra 9 depois de um COMMIT no modo Livre.** _sql/concurrency_ Acontece: Resultado em t7: estoque 9; o painel continua dizendo "o estoque termina em 10 e nenhuma venda se perde" (e 'termina em 11' para REPEATABLE READ) Deveria: Os textos calculados a partir do estoque lido no começo, ou o roteiro preparar o valor 12 **Corrigido:** O roteiro põe os valores que o texto cita antes de começar e devolve os do aluno no fim.
126. **Dica do botão Recomeçar no modo Livre promete devolver os valores originais, mas não devolve.** _sql/concurrency (Livre)_ Acontece: Tooltip: "Desfaz as duas transações, devolve os valores originais e fecha as conexões"; o estoque continua 11. O texto do painel diz o contrário: "O que já foi confirmado fica" Deveria: Tooltip próprio do modo Livre **Corrigido:** O modo livre tem uma dica própria, que diz que o confirmado fica.

### Parsers (13)

127. **Exercícios de Parsers não têm anterior/próximo nem botão para o seguinte depois de resolver.** _Parsers_ Acontece: A barra mostra '1 de 32' e só Voltar/Avançar de histórico (Avançar desligado); ao passar aparece 'Todos os testes passaram.' sem botão. No Rust/Go há 'Exercício anterior'/'Próximo exercício' e o botão 'Próximo exercício' no resultado (SQL prática também). Deveria: Mesmos controles dos outros cursos. (Visto por 3 agentes.) **Corrigido:** Num exercício, ⌘[ e ⌘] e a barra vão ao anterior e ao próximo, e há um botão Próximo exercício quando todos os testes passam.
128. **Análise diz “nada a corrigir” para gramática vazia, regra duplicada ou repetição de algo vazio.** _Parsers_ Acontece: "0 regras · nada a corrigir" com os três sinais verdes (inclusive "A descida recursiva consegue seguir esta gramática na bancada."); "2 regras · nada a corrigir" para expr repetida; o mesmo verde para { [ "a" ] }, que numa descida recursiva gira para sempre. Deveria: Avisar: gramática sem regras, regra definida duas vezes, repetição de expressão que pode ser vazia. (Visto por 2 agentes.) **Corrigido:** A análise avisa de gramática vazia, regra repetida, repetição que pode ser vazia e ambiguidade.
129. **Falta de “;” na gramática vira “esperava um nome” na linha errada.** _Parsers_ Acontece: "Linha 2: esperava um nome" (o que falta é o ; no fim da linha 1) e "Linha 2: texto sem fim" (a aspa aberta está na linha 1; a linha 2 está vazia). Deveria: "Linha 1: faltou ;" e apontar a linha onde a aspa abriu. (Visto por 2 agentes.) **Corrigido:** O erro aponta o fim da regra sem ponto e vírgula e a aspa que ficou aberta.
130. **“Agora o robô aceita…” aparece antes de qualquer menção ao robô.** _parsers/chapter:scanner, “Por que não um índice solto”_ Acontece: “Agora o robô aceita um número antes da letra, como em 3A.” O robô só é apresentado no parágrafo seguinte (“para um robô que lê comandos”). O exemplo de laço também não diz o que são os comandos. Deveria: Apresentar o robô e seus comandos antes de usá-lo (e antes do quadro “Olhar ou consumir” com “3AD”). **Não procede:** O módulo do Scanner foi descartado.
131. **Mensagem do ParseError cortada com reticências no quadro check/match/expect.** _parsers/chapter:scanner, “Três métodos, um degrau de cada vez”; e parsers/library (Laboratório do cursor, linha do expectEnd: “…esperava fim da entrada, encontrou…”)_ Acontece: “s.expect("voe") → ParseError na posição 0: esperava "voe", enco…” — não dá para ler o que foi encontrado. Deveria: A mensagem inteira (quebrar linha); ela é o ponto da demonstração. **Corrigido:** O registro do laboratório do cursor quebra a linha e mostra a mensagem inteira; a parte do capítulo caiu com o módulo do Scanner.
132. **Textos de “Primeiros passos” ficaram errados com o módulo novo antes deles.** _parsers/exercise:hora e parsers/exercise:binario_ Acontece: hora: “Seu primeiro parser. …” (o aluno acabou de escrever um em 7 exercícios). binario: “Este é o primeiro exercício com valor semântico: além de reconhecer, cada função devolve algo” (os do Scanner já devolvem listas e números). Deveria: Revisar as duas frases para a nova ordem. **Não procede:** O módulo do Scanner foi descartado.
133. **Gramática ambígua passa como se só tivesse recursão à esquerda, e o aviso diz que LR(1) não se importa.** _parsers/grammar_ Acontece: O único aviso é a recursão à esquerda, com "Pratt e LR(1) não se importam." Essa é a gramática que o capítulo LR usa como exemplo de conflito shift/reduce: LR(1) puro se importa, sim. Deveria: Avisar da ambiguidade, ou ao menos não afirmar que LR(1) aceita a gramática. **Corrigido:** O texto não diz mais que Pratt e LR(1) não se importam, e a ambiguidade tem um aviso próprio.
134. **Bancada aceita '1.2.3' como número e diz PRONTO.** _parsers/bench_ Acontece: um token NUM '1.2.3', selo PRONTO, 'Entrada consumida: a árvore está completa.', VALOR '—' e o inspetor diz 'Quando a expressão estiver correta, a árvore pode ser avaliada…' Deveria: erro léxico em '.3' (número malformado) **Corrigido:** 1.2.3, 1. e .5 agora são erro de número malformado nas três técnicas da bancada.
135. **Bancada: árvore grande abre deslocada, com a raiz fora da área visível.** _parsers/bench_ Acontece: só aparece um canto inferior da árvore (dois nós '+' cortados); a raiz não se vê e não há zoom/ajustar Deveria: rolar até a raiz ou reduzir a árvore para caber **Corrigido:** A árvore comprida abre com a raiz visível.
136. **Ficha do ts.next() diz que o cursor 'anda um caractere'.** _parsers/exercise:calculadora (painel Métodos do TokenStream)_ Acontece: 'ts.next(): Token — Consome um token. Cursor: anda um caractere' Deveria: 'anda um token' **Não procede:** O módulo do Scanner foi descartado.
137. **Mini-linguagem: o esqueleto Pratt do código inicial aceita 1 &lt; 2 &lt; 3, que a gramática proíbe.** _parsers/exercise:mini_ Acontece: O Pratt inicial dá a '&lt;' BP 4 associativo à esquerda e o laço aceita 'a &lt; b &lt; c'; a gramática diz rel = soma [ ("&lt;="\|...) soma ] e o teste 'print 1 &lt; 2 &lt; 3;' exige rejeitar (41 de 42) Deveria: Tratar comparações como não associativas no esqueleto, ou avisar no enunciado/comentário **Corrigido:** O código inicial avisa, em português e inglês, que a comparação não se repete na gramática.
138. **Experimentar mostra só a primeira linha do exemplo com várias linhas.** _parsers/exercise:panico (aba Experimentar)_ Acontece: O campo de uma linha mostra 'let a = ; print b; print (1 + ;let b = ;' e esconde as linhas seguintes (print a + b, print (a;, let c = a + 2;), embora os erros marcados apontem para elas Deveria: Campo multilinha para exercícios com entrada em várias linhas **Corrigido:** A entrada do Experimentar cresce até cinco linhas e mostra as quebras.
139. **No Parsers, as linhas de teste que não chegaram a rodar ficam quase ilegíveis.** _parsers/exercise:scanner-peek (painel Testes), claro e escuro_ Acontece: As chamadas seguintes (s.peek() "3" pos continua 0 …) usam opacidade 0,45 (ParsersUI/TestResultsView.swift:464): cerca de 1,9:1 no claro e 2,6:1 no escuro (calculado das cores do tema). No VoiceOver elas são lidas sem indicar que não rodaram. Deveria: Contraste de pelo menos 4,5:1 e uma indicação escrita de "não rodou". O mesmo vale, em menor grau, para os passos pendentes de Dois processos (opacidade 0,62, ~3:1) **Corrigido:** Em Dois processos, os passos pendentes perderam a opacidade e dizem "não rodou", também no VoiceOver; as operações que não aconteceram em Queda de energia ganharam contraste. A parte do Parsers não é desta leva.

### Rust (13)

140. **O Rascunho não tem como voltar ao capítulo de onde o exemplo veio.** _Rust e Go_ Acontece: A barra do Rascunho mostra só "Laboratório ⟩ Rascunho", sem os botões voltar/avançar que existem em capítulos e exercícios; não há "Voltar" nos menus e a barra lateral volta rolada para o topo, longe do capítulo que se lia. Deveria: Manter o botão voltar (ou um link "voltar ao capítulo") e a posição de leitura. (Visto por 3 agentes.) **Corrigido** com o item 61: O Voltar do app aparece na barra de toda tela, e o capítulo guarda a posição de leitura.
141. **Aviso "Falta let" confunde quando o código já tem let.** _rust/exercise:sombreamento_ Acontece: Título "Falta let no código, que este exercício exige." num código com dois let; só a linha de baixo explica que é preciso repetir um nome Deveria: Título dizer o que falta de verdade, por exemplo "Falta sombrear: um let com nome repetido" **Corrigido:** A regra de sombreamento mostra "let com nome repetido"; as duas de forno também ganharam nome.
142. **Recursão lenta é diagnosticada como "laço sem fim" em loop/while/for.** _rust/exercise:fibonacci_ Acontece: "Passou de 3 s e foi interrompido. Provável laço sem fim: confira a condição de parada dos seus loop, while e for." (o código não tem laço nenhum) Deveria: Mensagem que também cite recursão / algoritmo lento demais **Corrigido:** A dica de tempo esgotado do Rust e do Go fala também de recursão e de contas repetidas.
143. **Desenho do heap de 'olá mundo' tem 9 células para 10 bytes, justo quando o texto ensina que o á ocupa dois.** _rust/chapter:slices, desenho depois de 'mundo começa no byte 5'_ Acontece: o l á · m u n d o: 9 células (á numa só), enquanto o rótulo diz 'len 10, cap 10' e 'do byte 5'. Contando células, o m fica na 5ª (índice 4), não no byte 5. Deveria: Mostrar o á como duas células de byte (ou numerar os bytes). **Corrigido:** O desenho do heap mostra os bytes, com o acento em dois, e a frase abaixo explica.
144. **'A variante nova' aceita um braço pega-tudo com nome (outro => ...), o mesmo atalho que proíbe com _.** _rust/exercise:sinal-esquecido_ Acontece: 'Todos os 2 testes passaram.' / 'Resolvido'. Deveria: Recusar ou avisar: o enunciado pede 'tratando a variante nova' e explica que com pega-tudo 'a próxima variante nova passaria sem aviso'. Exigir Entrega::Bicicleta. **Corrigido:** Um braço com nome que pega tudo também é recusado, com resposta errada nova nos testes.
145. **'Sem contar posições' aceita solução que continua usando índices (valores[i]).** _rust/exercise:sem-indice_ Acontece: 'Todos os 4 testes passaram.' / 'Resolvido'. Deveria: O enunciado pede 'sem índices e sem len', mas só len é verificado; recusar também o acesso por [i]. **Corrigido:** Índice com [i] ou .get(i) é recusado, mesmo sem len.
146. **Nos exercícios de previsão a alternativa certa é quase sempre a primeira.** _rust/exercise: faixa-etaria, get-ou-indice, para-no-erro, quem-e-quem (4 de 5 vistos; só valor-padrao era a 3ª)_ Acontece: A resposta certa é a 1ª alternativa em 4 dos 5; quem percebe o padrão acerta sem pensar. 'Responder de novo' mantém a mesma ordem. Deveria: Embaralhar as alternativas (ou variar a posição da certa). **Corrigido:** As respostas certas das previsões foram distribuídas entre as posições, com teste.
147. **Exercício "Ler através de um ponteiro cru" aceita um unsafe {} vazio sem desreferenciar o ponteiro.** _rust/exercise:bloco-unsafe_ Acontece: "O teste passou." e marca como resolvido: a exigência só confere que as palavras unsafe e *const aparecem. Deveria: Exigir *p dentro de unsafe (ou proibir *valor). **Corrigido:** A leitura do ponteiro precisa estar dentro do unsafe; um unsafe vazio não passa mais.
148. **Teste que derruba o processo mostra só "código 139".** _rust/exercise:trocar-ponteiro (painel de testes)_ Acontece: "O teste terminou de forma anormal (código 139)." sem dizer o que é; não há linha, esperado nem dica. Deveria: Explicar: falha de segmentação (acesso a memória inválida), provavelmente índice fora do limite em código unsafe. **Corrigido:** Os códigos 132, 133, 134, 138 e 139 ganharam explicação do que aconteceu.
149. **Mensagem de nome de módulo inválido aparece cortada no popover.** _rust/playground > + (Novo arquivo de módulo)_ Acontece: Na tela: "Use um nome válido de módulo Rust (letr…" — a parte "que ainda não exista", que é o motivo, fica invisível. Deveria: Quebrar em várias linhas; e, para nome repetido, dizer "main já existe". **Corrigido:** O erro quebra linha no popover, e nome repetido tem mensagem própria; o visual não foi conferido.
150. **Rascunho do exercício em revisão é descartado sem aviso ao clicar 'Voltar à revisão' (ou fechar o app).** _review -> rust/exercise:fibonacci em modo revisão_ Acontece: O editor volta ao código inicial; o que foi digitado some. A dica do botão só diz 'Sai sem resposta: o exercício continua na revisão de hoje'. (Navegar para outro exercício e voltar mantém o rascunho.) Ao reabrir o app, o exercício aparece em modo normal. Deveria: Guardar o rascunho enquanto o item está pendente no dia, ou avisar que ele será perdido. **Corrigido:** O rascunho da revisão fica guardado à parte até haver resultado, também ao fechar o app, em Rust, Go, Shell, SQL e Parsers. Progresso antigo continua abrindo.
151. **Botão 'Test' do Playground do Rust aparece cortado em inglês (lê-se só 'T').** _rust/playground, barra do topo, janela 1440x900_ Acontece: O botão mostra o ícone, uma letra cortada ('T', parece '1') e '⇧⌘↩'. Em português 'Testar' aparece inteiro. Deveria: Rótulo 'Test' inteiro. **Corrigido:** O rótulo do botão Testar ganhou fixedSize; o visual não foi conferido.
152. **'As duas pontas' aceita solução sem nenhum for.** _rust/exercise:intervalo-fechado_ Acontece: Enunciado: "Troque o while por um for que conte os pares entre dois limites inclusivos." As duas versões sem for dão "Todos os 4 testes passaram." e o selo "Resolvido"; só while e loop são proibidos. Deveria: Exigir for (regra 'precisa usar') ou afrouxar o enunciado para 'sem while nem loop'. **Corrigido:** Intervalo-fechado agora exige for.

### Go (8)

153. **Explicações dos erros do compilador Go não batem com o caso ou faltam.** _Go_ Acontece: Struct embutida e `return err, 0` recebem 'string(r) para uma runa, strconv.Itoa(n)...'; `0` como error recebe 'método foi escrito com receptor de ponteiro (func (c *Conta) …)'; `proximo := i++` recebe o texto de chaves e vírgulas; 'cannot convert f ... to type Pessoa' e o erro do literal promovido vêm sem explicação Deveria: Explicação específica para o caso (ex.: passar f.Pessoa; 'a ordem é (int, error)'; i++ é comando, não expressão) (Visto por 4 agentes.) **Corrigido:** Oito explicações novas no glossário do Go, conferidas com mensagens reais.
154. **Erro em exemplo de capítulo cita './main.go:14:3', linha que não existe no trecho mostrado.** _go/chapter:funcoes › 'Resultados com nome' (exemplo Soma, botão Compilar)_ Acontece: 'main.go:5 result parameter total not in scope at return / ./main.go:14:3: inner declaration of var total int' — o trecho tem 10 linhas; o título usa a numeração do trecho (5) e a segunda linha a do arquivo gerado (14). Também não há explicação em português. Deveria: Renumerar também as posições secundárias da mensagem (seria linha 3) e explicar o erro. **Corrigido:** A segunda posição da mensagem usa a linha do bloco, e a contagem errada em blocos que terminam em função foi corrigida.
155. **Refatoração 'sem for {' é aprovada com `for true {` ou `for ; ; {`.** _go/exercise:passos-ate-um_ Acontece: 'Todos os 5 testes passaram.' O enunciado pede 'com a condição no próprio for' e sem o laço que repete para sempre Deveria: Recusar também `for true` e `for ;;` **Corrigido:** For true, for ; ; e recursão também são recusados.
156. **Enunciado chama nil de 'a interface vazia', termo que em Go significa interface{}/any.** _go/exercise:para-texto_ Acontece: 'nil, a interface vazia, vira vazio;' Deveria: 'nil, uma interface sem valor nenhum, vira vazio' ('interface vazia' é interface{}, como o capítulo ensina em 'any') **Corrigido:** O enunciado diz "uma interface sem nenhum valor dentro".
157. **Capítulo ensina errors.AsType sem avisar que os módulos do app (go 1.25) não o aceitam.** _go/chapter:erros ('errors.Is e errors.As') e go/playground_ Acontece: Roda, mas com 'aviso do go vet · linha 14: errors.AsType requires go1.26 or later (module is go1.25)', em inglês e sem explicação. O texto só diz 'O Go 1.26 trouxe uma forma mais curta, errors.AsType' Deveria: Avisar, como faz o capítulo Structs para o literal promovido do Go 1.27, que os módulos do app declaram 1.25 **Corrigido:** O capítulo avisa que os módulos do app declaram go 1.25.
158. **Não há como rodar um exemplo ou o Rascunho com -race.** _go/chapter:mutexes, go/playground_ Acontece: O texto manda 'compile ou teste com -race', mas Executar usa go build sem detector: sai só um número errado e 'Terminou'/'Executado'. Só os exercícios do capítulo usam -race. Deveria: Opção 'Executar com -race' nos blocos do capítulo de mutexes e no Rascunho, para o aluno ver o WARNING: DATA RACE. **Corrigido:** Há um bloco com -race no capítulo, e "// go run -race" na primeira linha liga o detector no Rascunho.
159. **Explicação de 'Todas as goroutines travadas' não cita mutex, nem no capítulo de mutexes.** _go/exercise:unlock-esquecido, go/exercise:saque (teste 'Saques simples')_ Acontece: 'um envio num canal sem buffer que ninguém recebe, um range num canal que nunca é fechado, ou um wg.Wait() com Done faltando'. Nenhuma menção a Lock sem Unlock ou Lock repetido, que é o caso na tela. Deveria: Incluir o caso do sync.Mutex (e, se o dump disser sync.Mutex.Lock, mostrar só ele). **Corrigido:** Um Lock que nunca volta tem explicação própria e a linha dele.
160. **Exercício de mutex com receptor por valor não recebe o aviso de cópia do go vet.** _go/exercise:contador-seguro_ Acontece: Só 'o valor final ESPERADO 10000 OBTIDO 0'; nada sobre a struct e o mutex serem copiados, embora o capítulo diga que o go vet avisa e o bloco de exemplo mostre o aviso. Deveria: Mostrar o aviso do go vet (copylocks / escrita em cópia) também nos exercícios. **Corrigido:** O corretor roda o go vet inteiro e mostra o mutex copiado como aviso.

### Shell (6)

161. **Prévia dos arquivos da pasta corta linhas e não dá para ver o resto.** _Shell_ Acontece: As linhas são cortadas: "daemon:1:1:Serviços do sistema:/var/root:/" — o campo do shell, que o exercício pede, não aparece sem rolar na horizontal. Deveria: Quebrar linha, ou deixar evidente a rolagem / permitir alargar o painel. (Visto por 2 agentes.) **Corrigido:** A prévia dos arquivos quebra a linha.
162. **Capítulo 'Olá, shell' diz que 'o app roda em inglês' com o app em português.** _shell/chapter:ola-shell, seção printf_ Acontece: 'Os números aqui usam ponto porque o app roda em inglês; num Terminal em português, printf '%.2f' 3.14 dá invalid number'. Para quem está com o app em pt-BR a frase parece errada. Deveria: Dizer que os scripts dentro do app rodam com a localidade C/inglês, independente do idioma da interface. **Corrigido:** O texto explica que os scripts rodam com a localidade do inglês, seja qual for o idioma do app.
163. **Exemplos do capítulo rodam com arquivos escondidos que o leitor não tem como saber quais são.** _shell/chapter:expansoes (globs; troca de extensão com *.txt); shell/chapter:arrays (fotos=(*.jpg) e "notas antigas.txt")_ Acontece: O bloco mostra só os echo, e a saída traz "a1.jpg a2.jpg b1.jpg b10.jpg", "c1.png", ".oculta.jpg". A linha que cria os arquivos ("mkdir fotos && cd fotos && touch a1.jpg ...") só aparece na cópia do Rascunho. O painel "Os exemplos" diz que a pasta tem access.log, app.log, notas.txt... Deveria: Mostrar a linha de preparo no bloco (ou listar os arquivos da pasta junto do exemplo); sem isso não dá para entender por que ?1.* casa o que casa. **Corrigido:** Os comandos que criam os arquivos agora aparecem nos blocos em que o texto não os descrevia.
164. **Exemplos "bash -x" e "set -x" dizem que dão um erro de propósito, mas rodam com sucesso.** _shell/chapter:robustez, seção Depurar com bash -x (2 blocos)_ Acontece: "Este exemplo dá um erro de propósito." -> "Terminou com código 0"; a saída de erro é só o rastro (+ nome=Ana...). Deveria: Sem legenda, ou "o rastro sai na saída de erro". **Corrigido:** A marca nova rastro tira a nota de erro dos exemplos com bash -x e set -x.
165. **"IPs no texto" diz só "em ordem" e recusa a ordem numérica de IPs.** _shell/exercise:ips-no-texto_ Acontece: 1 de 2 testes: "A saída é diferente": esperado 198.51.100.23 antes de 198.51.100.8 e 203.0.113.42 antes de .5 (ordem de texto) Deveria: O enunciado dizer "em ordem de texto (a do sort)", ou o teste aceitar a ordem numérica; o exemplo corta em "..." antes de mostrar a diferença **Corrigido:** O enunciado diz ordem de texto, e o exemplo mostra isso.
166. **muda-valor: troca por prefixo (porta mexe em porta_tls) passa nos 8 testes.** _shell/exercise:muda-valor_ Acontece: 'Todos os 8 testes passaram.' — o único teste de chave parecida é o de sufixo (banco/usuario_banco). Deveria: Um teste com uma chave que é prefixo de outra (porta e porta_tls, log e log_nivel) deveria reprovar: a segunda linha é alterada. **Corrigido:** Teste novo com porta e porta_tls, com resposta errada nos dois idiomas.

### Banco de dados (12)

167. **O Banco de bolso perde o banco ao fechar o app, sem aviso.** _Banco_ Acontece: Antes: '2 páginas · 1 tabela'. Depois: 'Um arquivo vazio: uma página, o cabeçalho do arquivo e a sqlite_schema vazia.' e '1 página · 0 tabelas', sem aviso. Também o histórico de comandos some. Deveria: Guardar o arquivo do laboratório entre sessões (o progresso das peças é guardado) ou avisar que ele é descartado ao sair. (Visto por 2 agentes.) **Corrigido:** O banco do laboratório (com o -wal) fica guardado e volta na próxima abertura; a lista de comandos recomeça. Trocar as peças ou o idioma também não perde mais o log.
168. **“Novo banco vazio” apaga tudo sem confirmar.** _Banco_ Acontece: O banco volta a '1 página · 0 tabelas' na hora, sem pergunta nem desfazer. O item fica logo abaixo de 'Exportar…'. Deveria: Pedir confirmação quando há dados (ou permitir desfazer). (Visto por 2 agentes.) **Corrigido:** Novo banco vazio pede confirmação quando o banco tem tabelas.
169. **Capítulos mandam para o laboratório errado (abrem Dois processos).** _Banco_ Acontece: O único atalho é 'Abrir Dois processos'; a seção 'No Banco de bolso' não tem botão para abrir o Banco de bolso nem para rodar os comandos. Deveria: 'Abrir Banco de bolso' nesse capítulo (ou os comandos como chips executáveis). (Visto por 2 agentes.) **Corrigido:** O botão do laboratório segue a leitura aberta: Tipos e ALTER TABLE abrem o Banco de bolso.
170. **Com peças do aluno que não chamam trace, o Banco de bolso mostra '0 páginas tocadas · 0 lidas do disco' e não acende páginas.** _database/pocket, Minhas peças (pager)_ Acontece: Rodapé '0 páginas tocadas · 0 lidas do disco'; a Referência mostra '2 páginas tocadas · 2 lidas do disco' para o mesmo caso. Nenhuma página acende. Deveria: Contar os acessos fora do código do aluno, ou avisar que a contagem depende das chamadas a trace. **Corrigido:** As páginas tocadas são contadas fora do pager do aluno, que não precisa chamar trace().
171. **Console do Banco de bolso é baixo demais enquanto o mapa de páginas sobra em branco.** _database/pocket_ Acontece: O histórico fica numa faixa de cerca de 170 a 270 px (menos com o aviso do SQLite e os botões de sugestão); o painel de baixo fica quase todo vazio. Deveria: Divisória arrastável ou console ocupando o espaço livre. **Corrigido:** Na janela estreita, o painel do arquivo só ocupa a altura do que mostra, e a sobra vai para o histórico.
172. **Exceção dentro da peça do aluno aparece com nomes internos minificados e sem linha.** _database/checkpoint:catalog (lista de passos do teste)_ Acontece: 'exceção: TypeError: undefined is not an object (evaluating 'b[at]')': 'b' e 'at' são do código pronto, o aluno não os vê, e não há 'Ir para a linha' como no erro de compilação. Deveria: Dizer em que linha da peça do aluno a chamada partiu (e/ou qual função pronta recebeu undefined). **Corrigido:** A exceção diz em que função pronta aconteceu, sem as variáveis de dentro dela, e mantém a linha do aluno quando o motor a informa.
173. **WAL: ordem dos bytes da soma dos quadros não é dita no enunciado nem testada (sempre big-endian passa).** _database/checkpoint:wal_ Acontece: 'Todos os 11 testes passaram.' O enunciado diz a ordem do cabeçalho ('em big-endian'), mas não a dos quadros. Um log aberto de um sqlite3 num Mac é little-endian (o enunciado da Recuperação diz isso). Deveria: Dizer 'as somas dos quadros usam wal.bigEndian' e testar um acréscimo num log little-endian. **Corrigido:** O enunciado diz que as somas seguem wal.bigEndian e que o cabeçalho novo o põe em true; um teste com log little-endian e duas respostas erradas cobram isso.
174. **Leitura 'Muitos leitores, um escritor' manda usar as conexões A e B do laboratório, mas o botão abre a Queda de energia.** _database/reading:leitores, painel 'Experimente no laboratório'_ Acontece: O único botão é 'Abrir a Queda de energia'. As conexões A e B ficam no Banco de bolso (aparecem depois de PRAGMA journal_mode = WAL), o que a leitura não diz. Deveria: Botão 'Abrir o Banco de bolso' e a frase dizendo para ligar o WAL antes. **Corrigido:** A leitura dos leitores abre o Banco de bolso e diz para rodar PRAGMA journal_mode = WAL antes de usar as conexões A e B.
175. **Queda de energia diz que o banco não sobreviveu sem mostrar o que ficou errado (saldos ou linhas).** _database/crash, Sem log_ Acontece: 'Os dados não batem com nenhuma transação: algo ficou pela metade.' e, logo abaixo, selo verde 'o integrity_check diz ok. account: 60 linhas'. Em lugar nenhum aparece o saldo que sumiu, e o 'ok' verde dentro da caixa vermelha confunde. Deveria: Mostrar as contas afetadas (esperado x encontrado, soma total) e dizer que o integrity_check só confere a estrutura. **Corrigido:** O veredito mostra as contas ou linhas que não batem e a soma dos saldos; o integrity_check ok aparece neutro, com o que ele não confere.
176. **No roteiro 'Um leitor que não espera', a explicação do integrity_check fala em quadros dos dois processos, mas só o sqlite3 gravou.** _database/processes, passo 10 do primeiro roteiro_ Acontece: 'O sqlite3 confere cada página do arquivo, com quadros dos dois processos nele.' Neste roteiro o banco só faz BEGIN, SELECT e COMMIT; os dois quadros do -wal vêm dos INSERT do sqlite3. Deveria: Texto próprio deste roteiro (o banco só leu). **Corrigido:** A nota do último passo diz que só o sqlite3 gravou neste roteiro.
177. **Comandos livres em Dois processos aparecem apagados, como passos que ainda não rodaram.** _database/processes, lista do roteiro_ Acontece: O comando, a saída e o erro ficam em cinza claro, iguais aos passos pendentes; a saída fica difícil de ler. Com o roteiro no passo 0 eles entram antes do passo 1, e a lista não rola sozinha até o que acabou de rodar. Deveria: Mostrar o comando executado com contraste normal e rolar até ele. **Corrigido:** Os comandos do aluno não ficam mais apagados, e a lista deixou de ser preguiçosa para a rolagem achar a linha que acabou de rodar.
178. **Mapa de páginas do Banco de bolso distingue o tipo de página só pela cor do ponto, com dois verdes quase iguais.** _database/pocket, vista Páginas_ Acontece: "folha de índice" (verde) e "interna de índice" (verde-azulado) só se diferenciam por um ponto de ~6 pt; o ladrilho não escreve o tipo (a árvore de acessibilidade e o help dizem, a tela não). Deveria: Forma ou letra diferente por tipo, além da cor **Corrigido:** Cada tipo de página tem forma própria no mapa e na legenda: círculo ou losango, cheio ou vazado, pontilhado na livre.

### Editor de texto (6)

179. **Editor de bolso: tecla que ele não tem só apita, e as seguintes viram comandos e estragam o texto.** _Editor_ Acontece: '/' é ignorado, 'o' e 's' rodam como comandos, o resto é digitado no arquivo: a linha 1 virou 'oma' e o editor ficou em INSERÇÃO. O único sinal é 'apito: o comando não pôde rodar' no histórico do painel lateral. A tela não diz quais comandos existem; a leitura 'O que falta para um Vim' diz que não há Visual nem busca. Deveria: Mensagem na linha de status ('busca (/) não existe neste editor') e engolir a linha até o &lt;CR>/&lt;Esc>; listar os comandos aceitos na própria tela. (Visto por 2 agentes.) **Corrigido:** Um comando do Vim que falta é lido inteiro, não muda o texto e a linha de status diz que ele não existe; um botão lista os comandos aceitos.
180. **Leitura 'O laço do editor' descreve o app como uma página web (keydown, preventDefault, &lt;pre>).** _editor/reading:loop_ Acontece: 'O Editor de bolso faz o mesmo, em escala menor, e recebe as teclas direto do keydown.' / 'Este curso, numa página' — mas este app é nativo de macOS, não há página nem keydown Deveria: Deixar claro que é como seria numa página, ou descrever o app nativo **Corrigido:** A leitura diz que o Editor de bolso é uma página da web mostrada pelo WebKit dentro do app de Mac.
181. **Trocar Referência/Minhas peças ou o Buffer no Editor de bolso zera o desfazer e o registrador.** _editor/pocket_ Acontece: O texto fica, mas 'Dá para desfazer' volta a '0 mudanças' e o registrador fica 'Vazio', sem aviso. A leitura diz que o Editor de bolso 'pode trocar a estrutura no meio de uma edição'. Deveria: Manter desfazer, registrador e cursor, ou avisar **Corrigido:** Trocar o buffer ou as peças mantém o desfazer, o cursor e o registrador.
182. **O texto do Editor de bolso não é exposto para acessibilidade (VoiceOver).** _editor/pocket_ Acontece: O editor é só um grupo 'Editor' sem conteúdo, linha de status nem modo; o painel lateral é lido, o texto não. Deveria: Expor texto, cursor e linha de status como área de texto **Corrigido:** Um campo escondido só de leitura leva o texto e o cursor à acessibilidade, e o modo e a mensagem viraram regiões de status; falta ouvir com o VoiceOver.
183. **Enunciado de Palavras sugere que forwardWord devolve false ao acabar o texto, mas o teste exige true.** _editor/checkpoint:words_ Acontece: 9/10: forwardWord(w,1,false,false) em ["um"] 0,0: 'ESPERADO { to: { row: 0, col: 2 }, ok: true } OBTIDO { ... ok: false }'. O enunciado diz 'devolvendo false quando saiu do texto' e 'Quando é false, o editor apita [...]: w na última palavra do texto termina no último caractere dela'. A dica 4 também não diz que, depois do primeiro inc(), acabar o texto devolve true (só a solução mostra). Deveria: Dizer que só o primeiro passo falha: se o texto acaba durante o pulo da palavra ou dos brancos, forwardWord devolve true; e que o exemplo do 'false' é com o cursor já no último caractere. **Corrigido:** O texto e a dica dizem quando forwardWord devolve false e quando devolve true no fim do texto.
184. **'Voltar ao meu texto' no fim do Desafio final (ou fechar o desafio) perde as mudanças não gravadas.** _editor/pocket, menu ⋯ > Desafio final_ Acontece: Volta o texto gravado (126 caracteres), sem a mudança e com o histórico zerado; nenhum aviso. Visto também com 'Voltar ao meu texto' depois dos 6 passos. O mesmo acontece ao só trocar de tela sem :w. Deveria: Devolver o buffer como estava (com o desfazer), ou avisar antes como o :q faz (E37). **Corrigido:** O fim do desafio devolve o texto não gravado, o cursor e o desfazer; Abrir arquivo avisa que toma o lugar do texto.

### Navegador (4)

185. **Teste da cascata recusa font-size arredondado como float de 32 bits, que o capítulo diz ser o que o WebKit faz.** _browser/checkpoint:cascade, teste "em, % e o 1/64 de pixel"; browser/reading:specified-computed-used_ Acontece: ESPERADO "font-size: 10.72"; OBTIDO "font-size: 10.720000267028809" (13 de 14). O enunciado só manda usar f32 no line-height e não diz nada sobre font-size; sem f32 passa. Deveria: O enunciado dizer explicitamente que font-size fica sem corte e sem f32, ou o teste aceitar o float de 32 bits. **Corrigido:** O enunciado e a leitura dizem que o font-size computado fica com o valor exato da conta, sem f32 nem corte em 1/64.
186. **Resultado esperado/obtido das árvores aparece como um array JSON numa linha só, com aspas escapadas.** _browser/checkpoint:boxes (e blocks)_ Acontece: ESPERADO ["block html", " block body", " block p", " text \"a\""] e OBTIDO no mesmo formato, quebrado no meio dos itens; o enunciado diz 'Os testes mostram a árvore de caixas uma caixa por linha, com dois espaços por nível' Deveria: uma caixa por linha, com a indentação, e de preferência a primeira linha diferente destacada **Corrigido:** Listas de textos aparecem uma linha por item, sem aspas, com a primeira linha diferente destacada.
187. **Aviso de sucesso da Navegação diz que o site é desenhado pelas 'suas peças' mesmo com só 7 de 12 feitas.** _browser/checkpoint:navigation (banner de todos os testes)_ Acontece: 'Abra o Navegador de bolso: cada página do site é desenhada pelas suas peças, do primeiro byte ao último pixel.' Ao lado a barra mostra '7 de 12 peças'; Tokenizador, Árvore, CSS, Seletores e Cascata continuam na referência Deveria: a frase só quando as 12 forem suas; senão dizer quantas ainda são a referência **Corrigido:** O fim da última parte só diz que o site é das suas peças quando as 12 são; senão conta quantas ainda são a referência.
188. **No Navegador de bolso, clicar num elemento não o marca na aba DOM.** _browser/pocket, aba DOM_ Acontece: O elemento ganha contorno azul nas duas páginas, mas a árvore DOM não destaca o nó nem rola até ele Deveria: destacar o nó selecionado na árvore e rolar até ele **Corrigido:** O elemento escolhido na página fica destacado na aba DOM e na aba Caixas, e o painel rola até ele.

### Projeção 3D (7)

189. **Etapa 10 desvia para “Do mapa ao globo”, que não existe na leitura nem no Projetor.** _Projeção_ Acontece: Em vez de 'ETAPA 11 DE 13' aparece 'DO MAPA AO GLOBO · ESTÁGIO 1 DE 4', sem as setas anterior/próxima. A saída é o botão 'Voltar à placa', embaixo, depois do cartão da aposta; depois de voltar, a seta leva à etapa 11. No estágio 4 não há botão de concluir, só 'Voltar à placa'. Deveria: Oferecer o desvio como opção explícita (um botão na etapa 10) ou avisar que é um extra, mantendo a navegação anterior/próxima. (Visto por 2 agentes.) **Corrigido:** A seta da etapa 10 leva à 11; o globo é um extra aberto por botão, com setas entre os estágios e um botão de concluir no último.
190. **Teste 'Os pontos que recebe ficam como estavam' reprova código que não altera a entrada e não mostra o valor de p.** _projection/checkpoint:plane, teste 8_ Acontece: O teste falha com 'toPanel(p, VIEW, { width: 1000, height: 400 }) Esperado [280, 50] Obtido [156.25, -34.375]', embora nada tenha sido alterado; o valor de p não aparece. Deveria: O teste de mutação deveria reprovar só mutação (comparando com o resultado da própria peça) e mostrar o valor de p. **Corrigido:** O teste confere só p e q depois das chamadas e mostra o valor de cada um; o de normalize tinha a mesma falha.
191. **Rótulos e pontos de vértices se amontoam e atravessam as faces na cena de duas peças.** _Projetor/etapa 8 (Visibilidade), "Duas peças: uma barra e um cubo" e "Dividir a barra em quatro"_ Acontece: Aparecem "16", "76", "45", "32" sobrepostos; pontos de cantos escondidos (3, 4, 5 do cubo/barra) ficam desenhados por cima das faces; as peças repetem os mesmos números; o selo de ordem "1"/"2" cobre vértices. Deveria: Rótulos só da peça selecionada (ou escondidos junto com as faces) e sem colisão: a cena serve justamente para ver o que está na frente. **Corrigido:** Só a peça escolhida mostra os números, os cantos cobertos por uma face pintada somem e nenhum número cai sobre outro nem sobre o selo de ordem.
192. **Número do vértice cola no valor de brilho da face: lê-se "70,35".** _etapa 9 (Luz), pintura "Luz"_ Acontece: O rótulo do canto "7" fica colado em "0,35" e a face parece ter brilho "70,35". Deveria: Valor da face afastado dos rótulos de vértice (ou rótulos de vértice ocultos nas faces com valor). **Corrigido:** Os números dos vértices guardam distância do brilho da face, e o brilho some na parede estreita demais para ele.
193. **Miniaturas "De cima" e "Elevação" cobrem a caixa do desenho principal.** _etapa 10 (A câmera), laboratório_ Acontece: A miniatura "De cima" tapa os vértices 2, 3, 7 e boa parte da caixa exatamente quando o aluno observa para onde ela foi. Deveria: Miniaturas fora da área do desenho, recolhíveis, ou o desenho enquadrado sem passar por baixo delas. **Corrigido:** Quando a caixa anda para um lado, as duas miniaturas passam para o outro; só um zoom muito grande ainda fica embaixo delas.
194. **Enunciado do recorte promete um aviso que as contas não mostram, e chama de "parte visível" a aresta não recortada.** _etapa 12 (O limite da câmera), painel de contas_ Acontece: Nenhum aviso aparece; o painel diz "parte visível (−0,7; −0,45; −1,17) → (1,1; 0,65; 3,2)", incluindo o ponto atrás do olho (e mostra t como se houvesse recorte). Deveria: Como diz o enunciado: "as contas avisam que um canto atrás do olho foi dividido"; sem recorte, não rotular como "parte visível". **Corrigido:** Sem recorte, a aresta aparece como inteira, sem t, e as contas avisam que um canto atrás do olho foi dividido.
195. **A resposta da aposta já está desenhada na tela antes de apostar (etapas 7 e 10).** _projection/welcome, etapas 7 e 10_ Acontece: Na 7 a altura já começa em 0 e o desenho mostra os 4 pontos rotulados '0/4, 1/5, 2/6, 3/7' junto da pergunta 'quantos pontos diferentes aparecem na tela?'. Na 10 o quadro 'Elevação' mostra '35,3°' junto da pergunta 'A que altura está a câmera?' (opção 'A cerca de 35,3°'). Deveria: Esconder o rótulo/valor (ou começar em outro estado) até a aposta ser feita. **Corrigido:** As etapas 5, 7 e 10 começam numa cena que não dá a resposta e mostram a resposta no desenho depois da aposta.

## Baixos (279)

### App inteiro (42)

196. **“Comparar” não compara: abre só a solução de referência.** _todos os cursos com editor_ Deveria: Mostrar os dois códigos lado a lado, ou renomear o botão para 'Ver a solução'. (Visto por 12 agentes.) **Corrigido:** O botão agora se chama Ver a solução, em todos os cursos.
197. **Linhas longas de código ficam cortadas nos capítulos, sem sinal de rolagem.** _Rust, Shell, SQL_ Deveria: Quebrar linhas como no SQL e mostrar o aviso inteiro. (Visto por 7 agentes.) **Corrigido:** O código comprido encolhe até um piso e depois rola de lado, com a borda esmaecida; os avisos quebram a linha.
198. **Código em linha e pares como “a / 24” quebram no meio entre duas linhas.** _vários cursos_ Deveria: Não quebrar trechos curtos de código em linha. (Visto por 7 agentes.) **Corrigido:** Trechos curtos de código com operador ou vírgula não quebram mais no meio; no Shell isso fica desligado, para os espaços não mudarem.
199. **Mensagens de execução em inglês com o app em português (motor, referência, disco).** _TCP e Banco_ Deveria: Mensagens no idioma do curso. (Visto por 3 agentes.) **Corrigido:** Os erros do motor e das funções de referência aparecem no idioma do app.
200. **Dica e rótulo das setas do topo ficam com o texto da tela anterior.** _TCP, Banco, Navegador_ Deveria: Ajuda e rótulo da tela atual. (Visto por 3 agentes.) **Corrigido:** As setas da barra têm id próprio da tela, e o rótulo e a dica acompanham a tela atual.
201. **Cartões Anterior/Próximo no fim da leitura com larguras e margens diferentes.** _Editor e Navegador_ Deveria: Cartões alinhados à coluna de texto, com a mesma largura. (Visto por 3 agentes.) **Corrigido:** Anterior e Próximo são dois cartões da mesma largura, alinhados à coluna de texto.
202. **Descrições cortadas com reticências em cartões e peças relacionadas.** _Navegador e Shell_ Deveria: mostrar a descrição inteira, como na visão geral (Visto por 3 agentes.) **Corrigido:** As descrições dos cartões aparecem inteiras.
203. **Faixa de “Minhas peças” mostra nomes de arquivo em inglês.** _Navegador e Banco_ Deveria: Caixas, Blocos, Linhas, Layout em linha, Pintura, Teste de clique, Navegação, como no resto do curso (Visto por 3 agentes.) **Corrigido:** As faixas de Minhas peças usam os títulos dos checkpoints.
204. **Títulos longos cortados na barra lateral.** _Go, SQL, TCP_ Deveria: Quebrar em duas linhas ou mostrar o título completo no hover. (Visto por 3 agentes.) **Corrigido:** Os títulos da barra lateral quebram em até duas linhas.
205. **Errar a previsão já mostra a resposta, e “Responder de novo” conta como resolvido.** _Rust e Shell_ Deveria: Distinguir "acertou depois de ver a resposta" ou só revelar a pedido. (Visto por 2 agentes.) **Corrigido:** Quem erra e responde de novo fica como acerto depois de ver a resposta, e não como acerto de primeira.
206. **O índice “Neste capítulo” não acompanha a rolagem.** _Go e Parsers_ Deveria: Destaque acompanhar a seção visível, ou não destacar. (Visto por 2 agentes.) **Corrigido:** O sumário do painel destaca a seção em leitura nos cursos de código, de peças e no Parsers; o SQL já fazia isso.
207. **Revisão vazia fica fora do centro da janela.** _Revisão_ Deveria: Centralizar no painel (falta .frame(maxWidth: .infinity) no ContentUnavailableView de ReviewView). (Visto por 2 agentes.) **Corrigido:** A revisão vazia fica no centro do painel.
208. **Checkpoint abre na aba Leitura e esconde o Enunciado.** _Editor e Navegador_ Deveria: abrir no Enunciado enquanto a peça não foi resolvida (Visto por 2 agentes.) **Corrigido:** O checkpoint abre no Enunciado enquanto a peça não foi resolvida.
209. **Texto do painel direito passa por baixo do botão de esconder.** _Projeção e TCP_ Deveria: Margem ou fundo sob o botão. (Visto por 2 agentes.) **Corrigido:** O painel direito tem borda firme sob o botão da barra.
210. **Interruptores e campos sem nome para o VoiceOver.** _vários_ Deveria: Todos com rótulo (Expressão, Passo, Rodar ao editar, Buffer, Comando SQL) (Visto por 2 agentes.) **Corrigido:** Expressão, Passo, Comando SQL e os outros campos e controles sem nome ganharam rótulo; Rodar ao editar já tinha.
211. **Destaque das palavras buscadas falta no Glossário, no subtítulo do capítulo e no título de laboratório.** _Parsers Glossário; shell/chapter Redirecionamento; sql 20 Locks_ Deveria: README: 'A tela aberta grifa as palavras buscadas, no texto e no código'. **Corrigido:** O grifo chega ao Glossário, aos títulos e subtítulos de capítulo e aos títulos de laboratório, exemplo e exercício do SQL.
212. **Esc não fecha a folha 'Comandos do modo vim'.** _Ajuda ▸ Comandos do modo vim_ Deveria: Esc fechar a folha. **Corrigido:** Esc fecha a folha do modo vim.
213. **⌘K com a folha do modo vim aberta abre a busca atrás da folha.** _Ajuda ▸ Comandos do modo vim_ Deveria: Desligar esses comandos com a folha aberta ou fechá-la antes. **Corrigido:** Com a folha aberta, o menu Curso, o Zerar e Todos os cursos da Ajuda ficam desligados.
214. **Sair pelo Histórico reabre em Todos os cursos, não no Histórico.** _Histórico_ Deveria: README: reabre na tela em que você estava. **Corrigido:** O app grava a página aberta e reabre nela.
215. **Visão geral de SQL e Parsers não segue o padrão dos outros cursos.** _sql/welcome, parsers/welcome_ Deveria: Mesma estrutura de Visão geral nos dez cursos. **Corrigido:** SQL e Parsers abrem com a mesma faixa dos outros cursos e ganharam o mapa das partes; os três atalhos e os recentes ficaram.
216. **Prefixo de curso não reconhecido ('3d:') vira 'Nada encontrado' sem explicar.** _busca global_ Deveria: Aceitar as siglas dos selos (3d, db, vi, web) e mostrar qual curso está filtrado. **Corrigido:** A busca aceita as siglas dos selos, mostra o selo do curso filtrado e diz em qual curso não achou.
217. **Painel de busca é translúcido demais: o título da página atravessa o campo.** _busca global_ Deveria: Fundo mais opaco ou escurecer a janela. **Corrigido:** O painel de busca ganhou um fundo a 85% atrás do vidro.
218. **Menu fica com dois idiomas misturados depois de trocar o idioma do app.** _barra de menus_ Deveria: Menus num idioma só, na medida do possível. (Conferi: teclado real.) **Corrigido:** Os menus do sistema só trocam na próxima abertura; o menu Idioma agora avisa isso depois da troca.
219. **Resumo de 'Revisar os pulados' apaga o resultado do resto do dia.** _review (fim)_ Deveria: Resumo do dia inteiro (13 + 1). **Corrigido:** A revisão dos pulados continua a do dia, e o resumo soma as duas.
220. **Diálogo 'Ver a solução antes de terminar?' não avisa que na revisão isso conta como erro.** _exercício em modo revisão_ Deveria: Dizer no diálogo que a revisão será marcada como erro. **Corrigido:** No modo revisão, o diálogo diz que ver a solução conta como erro e que o exercício volta amanhã.
221. **Perguntas do SQL aparecem cortadas em Pontos fracos e Histórico, sem como ler o resto.** _weak, history, library_ Deveria: Duas linhas, ou a pergunta inteira na dica. **Corrigido:** O título ocupa até duas linhas e aparece inteiro na dica.
222. **Capítulo aparece com número no SQL e sem número em Rust, Go e Shell nas listas.** _weak, history, review_ Deveria: Mesmo formato (os cursos de código numeram os capítulos na barra lateral). **Corrigido:** Rust, Go e Shell mostram o capítulo com número nas listas, como na barra lateral.
223. **Confirmação "Apagar anotação" fala do marcador ao contrário: diz "O marcador fica" sem haver marcador e omite quando há.** _Popover de anotação e Marcadores e notas_ Deveria: A frase sobre o marcador aparecer só quando há marcador, igual nos dois caminhos. **Corrigido:** A frase do marcador só aparece quando há marcador, igual nos dois diálogos.
224. **Caixa da anotação é pequena e fixa: nota longa aparece em 8 linhas.** _Popover de anotação_ Deveria: Caixa que cresce com o texto ou redimensionável. **Corrigido:** A caixa da anotação cresce com o texto, de 140 a 420 pontos.
225. **Enunciado de Rust/Go aparece recolhido em uma linha mesmo sobrando tela.** _rust/exercise:dividir (1440x900), go/exercise:media (730)_ Deveria: Mostrar o enunciado inteiro quando há espaço. **Corrigido:** O enunciado aparece inteiro quando cabe em um quarto da tela.
226. **Texto de ajuda do painel de testes cortado com reticências.** _exercícios de Editor, Rust e Go (730x732; Go também em 1590x732 com texto no máximo)_ Deveria: Texto inteiro (quebrar ou rolar). **Corrigido:** O texto de ajuda do painel de testes quebra a linha e rola quando falta altura.
227. **Folha "Modo vim" fica colada nas bordas na janela mínima.** _Ajuda ▸ Comandos do modo vim, janela 730x732_ Deveria: Margem lateral ou duas colunas que viram uma. **Corrigido:** A folha segue o tamanho da janela, com margem, e vira uma coluna quando fica estreita.
228. **Título da barra de ferramentas truncado e sem o nível pai na janela mínima.** _go/chapter:canais, shell/chapter:redirecionamento, editor/reading:structures, rust/playground, parsers/exercise (730)_ Deveria: Deixar o título inteiro, tirando o contador "8 de 10" antes. **Corrigido:** O caminho da barra tira o contador antes de encurtar o título, e a dica traz o texto inteiro.
229. **Termos e maiúsculas diferentes para os mesmos botões e colunas entre Shell e Database.** _telas de exercício de shell e database_ Deveria: Mesmos rótulos e mesma capitalização nos dois cursos **Corrigido:** Os botões e as colunas têm os mesmos nomes nos cursos; o Go mantém want e got, que são o costume da linguagem.
230. **Divisória entre editor e resultados só se ajusta arrastando.** _todas as telas divididas (CodeUI/Theme.swift, divider)_ Deveria: Alternativa por teclado (menu Visualizar) ou divisor ajustável pelo VoiceOver **Corrigido:** O divisor é ajustável pelo VoiceOver, com rótulo e valor.
231. **Interações que só existem com o mouse nas figuras.** _projection/reading:see-* (figura de arrastar A e B), Parsers (nós do rastro em Experimentar, caixas dos diagramas de sintaxe que levam à regra)_ Deveria: Controle deslizante/setas para A e B; caixas e nós como botões **Corrigido:** A e B ganharam controles deslizantes; os nós do rastro e as caixas dos diagramas são botões.
232. **Barra lateral do SQL e do Parsers marca o estado do exercício só com ícone, sem texto para o VoiceOver.** _barra lateral SQL e Parsers_ Deveria: "resolvido", "em andamento (1 de 8)", "não feito" **Corrigido:** A linha do exercício diz resolvido, em andamento (1 de 8) ou não feito.
233. **Texto pequeno em cinza terciário no tema claro fica abaixo de 4,5:1.** _legendas em tema claro (ex.: instrução de teclas sob o desenho do projetor de bolso, numeração de linhas, dicas de rodapé)_ Deveria: 4,5:1 ou mais **Corrigido:** O cinza terciário do tema claro escureceu e passa de 4,5:1 na janela e nos cartões, com teste.
234. **Testar/Executar/Responder desligados sem a ferramenta continuam com a dica de como usar, sem dizer o motivo.** _rust\|go exercise e playground com -toolchain missing/old_ Deveria: A mesma frase de falta nos botões da barra **Corrigido:** Desligados, os botões dizem o que falta.
235. **"Procurar de novo" e "Copiar o comando" não dão retorno quando nada muda.** _cartão de ferramenta ausente (CodeUI/OverviewView.swift, ToolchainMissing)_ Deveria: Uma confirmação curta **Corrigido:** Procurar de novo diz a hora e que o problema continua; Copiar confirma a cópia.
236. **Botão "Ocultar explicação" mantém a dica "Explicar este erro com o modelo do Mac".** _qualquer erro com o cartão de explicação aberto (-explain fake)_ Deveria: Dica condizente com o estado **Corrigido:** A dica do botão de explicação muda com o estado dele.
237. **Zerar um curso deixa o Histórico listando os exercícios como 'resolveu', e o diálogo não diz o que acontece com Revisão, Pontos fracos e Histórico.** _Learn Things > Zerar o progresso de Parsers…; history_ Deveria: Dizer no diálogo que sai da revisão/pontos fracos e que o histórico fica. **Corrigido:** Os oito diálogos dizem que o curso sai da Revisão e dos Pontos fracos e que o Histórico fica.

### Modo vim (4)

238. **Vim: a quebra de linha final conta como linha a mais, e G, dd, yyGp e } diferem do vim.** _todos os editores com vim_ Deveria: Mesmo resultado do vim: a quebra final não é uma linha. (Visto por 2 agentes.) **Corrigido:** A quebra final não conta como linha; conferido contra o vim da máquina.
239. **Vim: R, =, gu e gU são ignorados sem aviso, e o que se digita depois vira comando.** _todos os editores com vim_ Deveria: Um recado na faixa, como nos outros comandos ausentes (ex.: 'o modo Substituir não existe aqui'). A folha de comandos não promete R, = nem gu/gU, então não é erro do motor. (Visto por 2 agentes.) **Corrigido:** R, =, gu, gU, g~, gq, gw e g? mostram um recado e não deixam o resto virar comando.
240. **Com o vim ligado, a margem fica relativa e o erro diz 'linha 7': o aluno não acha o número.** _rust e go, exercício com erro de compilação_ Deveria: Mostrar o número absoluto nas linhas com marca de erro, ou avisar na folha do vim como desligar (Editar ▸ Numeração relativa). **Corrigido:** As linhas com marca mantêm o número real, e a folha diz como desligar a numeração relativa.
241. **Vim: o movimento de coluna {n}\| não existe.** _todos os editores_ Deveria: Ir à coluna n. **Corrigido:** O movimento {n}| existe e foi conferido contra o vim.

### TCP e HTTP (14)

242. **Espaço sobrando antes da vírgula depois de 2¹⁴.** _tcp/reading:real, "Opções do cabeçalho", item Window scaling_ Deveria: "até 2¹⁴, e leva" **Não procede:** A fonte não tem o espaço; é o kerning da SF entre o expoente e a vírgula, medido.
243. **Desafios: cartão de peça quebrada não diz qual peça, arquivo ou linha.** _tcp/challenges_ Deveria: Dizer "reassembler.ts, linha 8", como faz a Rede de bolso. **Corrigido:** A queda de uma peça num desafio agora diz o arquivo e a linha.
244. **Laço infinito na simulação: o aviso não diz em qual peça está.** _tcp/network com "Minhas peças"_ Deveria: Indicar a peça (ou a última chamada) e sugerir voltar para Referência. **Corrigido:** A mensagem de prazo nomeia a peça que estava rodando.
245. **Eventos em português misturam "DATA 1001" e "DATA 2001 + FIN" com a categoria "dados".** _tcp/network, lista de eventos e pacotes_ Deveria: Usar o mesmo termo, ex.: "dados 1001". **Corrigido:** DATA e DATA+FIN aparecem iguais no rótulo e no texto, nos dois idiomas.
246. **Evento "ana conexão encerrada" sem pontuação lê como frase errada.** _tcp/network, lista de eventos_ Deveria: "ana: conexão encerrada". **Corrigido:** O texto do evento diz que o aplicativo vê a conexão encerrada.
247. **Ao trocar para "Minhas peças" a linha selecionada fica meio escondida na lista de eventos.** _tcp/network, lista de eventos_ Deveria: Rolar até a linha selecionada. **Corrigido:** A lista de eventos se refaz a cada execução.
248. **Plural errado no resumo do Cliente HTTP: "1 perdidos, 1 retransmitidos".** _tcp/http-client, GET /livro com perda_ Deveria: "1 perdido, 1 retransmitido". **Corrigido:** Plurais em português de perdido e retransmitido corrigidos.
249. **Dica 1 de Requisição inteira mistura inglês: "Guarde um state".** _tcp/checkpoint:request, dicas_ Deveria: "Guarde um estado". **Corrigido:** A dica 1 do Request fala do campo state do mesmo jeito nos dois idiomas.
250. **Autocomplete corta a assinatura com "…" e não a mostra inteira em lugar nenhum.** _tcp/checkpoint:reassembler_ Deveria: Lista mais larga ou a assinatura completa no rodapé do item selecionado. **Corrigido:** A assinatura cortada na lista aparece inteira acima da descrição.
251. **Autocomplete dos métodos de ByteStream no TCP não traz documentação.** _tcp/checkpoint:reassembler_ Deveria: Descrição curta por método, como no Scanner do Parsers. **Corrigido:** O completar explica as peças prontas pelos comentários en/pt, e os métodos do ByteStream ganharam os seus.
252. **Na janela mínima os controles de reprodução do Emissor ficam fora da tela.** _tcp/sender, 730x732_ Deveria: Controles fixos ou acima dos gráficos. **Corrigido:** Com a tela estreita, o player do Emissor fica acima dos gráficos.
253. **Cliente HTTP mostra "Ol\xC3\xA1" no corpo da resposta.** _tcp/http-client_ Deveria: Mostrar "Olá" ou explicar na tela que são os bytes crus do UTF-8. **Corrigido:** Uma nota explica os bytes \xNN quando a mensagem tem algum.
254. **'When the parser is the border' é decalque de 'fronteira'.** _tcp/reading: Inside the request, 3º subtítulo_ Deveria: 'When the parser is the boundary' (ou 'the trust boundary'). **Corrigido:** Título da seção em inglês corrigido na leitura de mensagem HTTP.
255. **Desafios listam 'Request line' (peça de HTTP) como peça sua usada na pilha TCP.** _tcp/challenges_ Deveria: Só peças que a rede TCP realmente usa. **Corrigido:** As peças do HTTP não aparecem nem contam nos desafios de rede.

### SQL (52)

256. **Restaurar o exemplo deixa embaixo o erro ou o resultado do código antigo.** _SQL_ Deveria: Restaurar também limpar o resultado (Visto por 4 agentes.) **Corrigido:** Restaurar também apaga o resultado do código anterior.
257. **Colunas na ordem errada: a correção não diz que o problema é a ordem.** _guia de SQL_ Deveria: Dizer que as colunas estão em outra ordem (ou aceitar pelo nome); 'as colunas combined_flags e raw_flags' (Visto por 3 agentes.) **Corrigido:** Com as colunas trocadas de lugar, o corretor diz que a ordem está errada e mostra a esperada.
258. **Executar com o editor vazio não diz nada.** _SQL_ Deveria: Avisar que não há SQL para executar, ou desabilitar o botão. (Visto por 2 agentes.) **Corrigido:** Executar sem SQL avisa que o texto está vazio ou só tem comentários, e não entra no histórico.
259. **Consulta interrompida pelo aluno aparece como erro vermelho em inglês.** _SQL_ Deveria: Aviso neutro 'Consulta interrompida', sem marcar linha. (Visto por 2 agentes.) **Corrigido:** Uma consulta parada pelo aluno aparece como Consulta interrompida, em cinza e sem linha marcada.
260. **'Explicar plano' aparece em exemplo que não tem consulta para explicar.** _sql/chapter:c02, exemplo 'VALIDATE CONSTRAINT pega um lock mais fraco'_ Deveria: Esconder o botão quando não há consulta **Corrigido:** O Explicar plano só aparece quando há uma consulta que ele consegue medir.
261. **Salto de rolagem para trás no capítulo 1 (visto uma vez).** _sql/chapter:c01, por volta da seção 1.8_ Deveria: Rolagem estável **A confirmar:** o próprio agente marcou confiança baixa. **Não procede:** Não se repetiu; a causa conhecida, a página presa ao alvo do salto, já estava corrigida.
262. **c25 laboratório 'Contador por recontagem' não mostra o código do trigger que está rodando.** _sql/chapter:c25, 26.10, laboratório_ Deveria: Mostrar o CREATE FUNCTION do setup do laboratório. **Corrigido:** O texto agora mostra o trigger que o laboratório usa.
263. **c33 ex30 aceita consulta sem os filtros pedidos (índice não único / coberto sem predicado).** _sql/chapter:c33 exercício 30_ Deveria: Acrescentar um caso oculto (como no ex28) com índice único ou parcial que mude o resultado. **Corrigido:** O enunciado diz que o índice que cobre também não tem predicado, e dois casos conferem índices únicos e parciais.
264. **Contagem de diferenças confusa: as mesmas linhas são contadas três vezes (não aparecem / sobram / quase batem).** _vereditos de resultado errado no guia SQL (ex.: views 1 e 4, segurança 8)_ Deveria: Uma frase: '2 linhas diferem só na coluna receita'. Corrigir 'sobram (ou têm...)'. **Corrigido:** Cada linha entra numa frase só da mensagem do corretor.
265. **Capítulo 29 (Migrations) não tem o parágrafo de abertura que os outros capítulos têm.** _sql/chapter:c28_ Deveria: Um resumo em itálico como nos demais. **Corrigido:** Os 12 capítulos sem abertura ganharam um parágrafo.
266. **Exemplos longos ficam numa caixa com rolagem própria que prende a rolagem da página.** _sql/chapter:c26, 27.4 'Uma view de join que aceita INSERT e UPDATE'_ Deveria: Mostrar o exemplo inteiro ou só capturar a rolagem depois de clicar no editor. **A confirmar:** o próprio agente marcou confiança baixa. **Corrigido:** O código como veio no guia aparece inteiro; só o que o aluno acrescenta rola.
267. **Avisos do PostgreSQL misturam idiomas: 'WARNING:' seguido de 'DICA:'.** _sql/chapter:c29 exercício 10 (e saídas com NOTICE)_ Deveria: Um só rótulo de idioma (AVISO/DICA ou WARNING/HINT). **Corrigido:** Os rótulos dos avisos são sempre os do psql em inglês.
268. **Laboratório de idempotência usa a coluna 'chave', mas a tabela cobrancas do capítulo usa 'chave_idempotencia'.** _sql/chapter:c30, lab 'Duas requisições com a mesma chave de idempotência' (31.5)_ Deveria: Mesmo nome de coluna no lab e no texto (ou dizer que o lab usa um esquema próprio). **Corrigido:** O laboratório e a explicação usam chave_idempotencia, o nome da coluna do capítulo.
269. **Falha de exercício de índice mostra nome interno da coluna de verificação e fala em 'dados da loja'.** _sql/chapter:c30, exercício 11 (Índice para o keyset do autor)_ Deveria: Algo como 'o índice não basta: a consulta ainda lê mais de 40 páginas', sem nome de coluna interna. **Já estava:** A mensagem do c30-e11 já dizia quantas páginas a consulta leu.
270. **Correção de datas/fuso do capítulo de dialetos não testa outro TimeZone, ao contrário do exercício 14 do capítulo anterior.** _sql/chapter:c31 ex 17 e 18_ Deveria: Rodar também o caso em UTC, como no c30 ex14. **Corrigido:** C31-e17 e c31-e18 têm um caso em UTC, e a solução do e17 fixa o fuso de Brasília.
271. **Texto pede para olhar 'Buffers: shared hit', mas o exemplo mostra 'shared read'.** _sql/chapter:c32, 33.1 'Uma coluna, a tabela inteira'_ Deveria: "Buffers: shared hit/read=…". **Corrigido:** O texto explica o read da primeira execução.
272. **Em exercício de erro esperado resolvido, o editor marca a linha de vermelho como se houvesse erro.** _sql/chapter:c03 ex. 17 (e ex. 20)_ Deveria: Sem marcação de erro (ou em cor neutra) quando o erro era o objetivo. **Corrigido:** O erro pedido pelo exercício não marca mais a linha.
273. **Exercício 'Leia o plano' manda rodar uma consulta que o aluno precisa redigitar.** _sql/chapter:c04 ex. 13_ Deveria: Editor já preenchido (como no ex. 1) ou botão para copiar a consulta. **Corrigido:** Os três exercícios já vêm com a consulta no editor.
274. **Texto diz que a consulta sobre conjunto vazio devolve NULL 'no resto', mas a coluna soma_ou_zero vale 0.** _sql/chapter:c06, 6.1, exemplo 'Agregados sobre um conjunto vazio'_ Deveria: 'n = 0, NULL em soma, media e maior, e 0 em soma_ou_zero'. **Corrigido:** O texto diz que soma_ou_zero vale 0.
275. **Exercício 'De Porto Alegre a Recife' exige o caractere → como separador, que não existe no teclado.** _sql/chapter:c07 exercício 29_ Deveria: Aceitar '->' ou pedir um separador digitável. **Corrigido:** O separador do c07-e29 agora é ->, que se digita no teclado.
276. **Solução do 'Preveja o plano' só traz o EXPLAIN de 2 das 4 consultas e o código sai cortado na horizontal.** _sql/chapter:c07 exercício 16_ Deveria: As quatro consultas, visíveis sem rolar para o lado. **Corrigido:** A solução do c07-e16 traz as quatro consultas, em linhas curtas.
277. **'Marcar como feito' não pode ser desfeito.** _sql/chapter:c07 exercício 16_ Deveria: Alternar para 'Desmarcar'. **Corrigido:** Um exercício marcado como feito pode ser desmarcado.
278. **Texto cita o 'setup deste capítulo', que o aluno não vê em lugar nenhum.** _sql/chapter:c09 seções 9.1 e 9.6_ Deveria: Dizer 'os dados preparados para este capítulo' ou oferecer ver o script. **Corrigido:** O painel do capítulo abre o script do setup, e o c09 explica o termo.
279. **Depois de 'Copiar para o editor', o veredito antigo continua na tela.** _sql/chapter:c10 exercício 2_ Deveria: Limpar o veredito quando o conteúdo do editor é substituído. **Corrigido:** Copiar para o editor apaga o veredito e a saída do código anterior.
280. **Erro de SQL em exercício aparece duas vezes, em duas caixas vermelhas com o mesmo texto.** _sql/chapter:c10 exercício 3_ Deveria: Uma caixa só (veredito + SQLSTATE). **Corrigido:** O erro aparece uma vez, no veredito, com código, detalhe e dica.
281. **Ex.6 do cap. 9 pede 'pares distintos', mas os dados não têm repetidos: INTERSECT ALL passa igual.** _sql/chapter:c09 exercício 6_ Deveria: Incluir pares repetidos nos dados (ou um caso de teste) para a distinção importar. **Corrigido:** Um caso com acessos repetidos recusa INTERSECT ALL e EXISTS sem DISTINCT.
282. **Enunciado 'todas as leituras de meia hora' é ambíguo.** _sql/chapter:c08 exercício 24_ Deveria: 'sobre as leituras de um intervalo de meia hora' **Corrigido:** O enunciado agora fala das leituras de um intervalo de meia hora.
283. **Exercício 4: o 'Por quê' fala de tableoid, que não aparece na solução nem no enunciado.** _sql/chapter:c13, exercício 4_ Deveria: Dizer que a consulta de verificação usa tableoid::regclass, ou remover **Corrigido:** O texto explica que a consulta de verificação usa tableoid::regclass e o que ela mostra.
284. **Jargão em inglês no texto em português: 'O starter devolve zero linhas'.** _sql/chapter:c13, exercício 28, Por quê_ Deveria: 'O código inicial devolve zero linhas' (o enunciado já diz 'código inicial') **Corrigido:** "O starter" virou "O código inicial" nos três lugares em que aparecia.
285. **Exercício 15 pede INCLUDE mas aceita índice sem INCLUDE.** _sql/chapter:c14, exercício 15_ Deveria: Aceitar e comentar a diferença, ou exigir INCLUDE; ou suavizar o enunciado **Corrigido:** O corretor passou a exigir o INCLUDE e diz o motivo quando recusa o índice sem ele.
286. **Exemplo que roda sozinho mostra um grande espaço em branco e 'Executar' desabilitado, sem indicador de andamento.** _sql/chapter:c16 'Página profunda com OFFSET'_ Deveria: Indicador de execução no lugar reservado. **A confirmar:** o próprio agente marcou confiança baixa. **Já estava:** O exemplo já mostra o indicador e o botão Interromper enquanto roda; o espaço em branco não foi reproduzido.
287. **Texto manda rodar SELECT 'num exemplo vazio', que não existe na página.** _sql/chapter:c18, 18.1_ Deveria: Apontar o Editor SQL ou pôr um exemplo com esse SELECT **Corrigido:** O texto manda rodar o SELECT no Editor de consultas, que existe no app.
288. **Explicação da pergunta do relatório diz que FOR UPDATE 'travaria as tabelas inteiras' (com sum() o PostgreSQL nem aceita FOR UPDATE, e o lock é de linha).** _sql/chapter:c18, pergunta do relatório (18.7)_ Deveria: 'FOR UPDATE não é aceito com agregação e, sem ela, travaria todas as linhas lidas' **Corrigido:** A explicação diz que FOR UPDATE não é aceito com agregação e que, sem ela, travaria as linhas lidas.
289. **Veredito, resultado e solução somem quando o exercício sai da tela.** _sql/chapter:c19 (e demais capítulos)_ Deveria: Manter o veredito enquanto o capítulo estiver aberto **Corrigido:** O veredito, o resultado e a solução ficam guardados enquanto o capítulo estiver aberto.
290. **Exercício 3 (MVCC) aceita filtro 't_xmax &lt;> 0' no lugar do xid da transação atual.** _sql/chapter:c19, exercício 3_ Deveria: O setup poderia ter alguma tupla da página 0 já com t_xmax preenchido, para o filtro pedido importar **Corrigido:** O corretor confere também uma página que já tem outro t_xmax preenchido, e o filtro t_xmax <> 0 é recusado.
291. **Painel dos laboratórios chama a conexão observadora de 'terceira conexão' em laboratórios com 3 sessões (é a quarta).** _sql/chapter:c20, laboratório 'O incidente clássico' (e c18, cujo texto diz 'quarta conexão')_ Deveria: 'por outra conexão', e título próprio quando o painel mostra locks **Corrigido:** O painel fala de outra conexão e tem título próprio quando mostra locks.
292. **Enunciado confuso no exercício 15 de Locks: 'o painel do passo 4 mostra três linhas para a sessão C? Duas?'.** _sql/chapter:c20, exercício 15_ Deveria: 'quantas linhas o painel do passo 4 mostra? Quais modos...' **Corrigido:** O enunciado pergunta quantas linhas o painel do passo 4 mostra e quais são os modos.
293. **Recusa de exercício de plano cita um trecho interno ("on lojas") que não aparece no plano mostrado.** _sql/chapter:c21 ex. 14_ Deveria: Dizer em linguagem do aluno: "o plano ainda lê a tabela lojas" **Corrigido:** A recusa diz que o plano deveria ou não ter a leitura da tabela "lojas", em vez do trecho interno.
294. **Solução de referência de "Classifique as falhas" traz só o 6º comando.** _sql/chapter:c21 exercício 26_ Deveria: Os seis comandos com etapa e SQLSTATE ao lado, ou não oferecer "Copiar para o editor" **Corrigido:** A solução traz os seis comandos, cada um com a etapa e o SQLSTATE.
295. **SQL diz 'PostgreSQL embutido', mas o app exige o PostgreSQL 18 do Homebrew.** _sql/welcome (rodapé) e dica do seletor do banco_ Deveria: Dizer que é o PostgreSQL 18 instalado na máquina (README: 'do Homebrew'). **Corrigido:** A tela inicial e a dica do banco dizem PostgreSQL 18 instalado neste Mac.
296. **Abrir resultado em capítulo longo do SQL mostra primeiro o topo e demora muito a saltar para a seção.** _sql capítulo 20 pela busca_ Deveria: Abrir já na seção. **A confirmar:** medido com a VM carregada. **Corrigido:** O capítulo já abre na seção pedida, sem mostrar o topo antes.
297. **Lab de concorrência estreito mantém os cabeçalhos SESSÃO A / SESSÃO B sobre uma coluna única.** _sql/concurrency, 730x732_ Deveria: Sem os cabeçalhos no modo estreito, ou duas colunas. **Corrigido:** No modo estreito os cabeçalhos das sessões ficam empilhados, e cada passo diz de qual sessão é.
298. **Resultado de teste do SQL tem a dica repetida quatro vezes.** _sql/exercise:estoque-baixo com a solução_ Deveria: "11 linhas, em ordem" uma vez **Corrigido:** O leitor de tela ouve o resumo do resultado uma vez só, e não uma vez por coluna.
299. **Tempo do teste quebra em duas linhas quando o resultado é um erro.** _sql/exercise:faturamento-categoria, aba Testes_ Deveria: Duração sem quebra de linha **Corrigido:** A duração do teste não quebra mais de linha.
300. **Diagrama do esquema fica cortado à direita na janela padrão, com espaço vazio embaixo.** _sql/schema > Diagrama_ Deveria: Escalar o diagrama para caber ou quebrar em mais linhas **Corrigido:** O diagrama encolhe para caber na largura da janela padrão.
301. **Esquema da loja diz "8 tabelas do schema public, lidas do catálogo" e não mostra a tabela que o aluno criou em public.** _sql/schema_ Deveria: Listar a tabela nova ou dizer que só mostra as tabelas da loja **Corrigido:** A frase conta as tabelas realmente lidas do schema public, com as que o aluno criou.
302. **Restaurar o banco não dá retorno e deixa o resultado antigo na tela.** _menu do banco loja na barra lateral > Restaurar o banco… (visto no editor)_ Deveria: Confirmação visível e limpar/marcar o resultado anterior **Corrigido:** A faixa mostra o andamento e o fim da restauração, e o resultado antigo do editor e dos exemplos sai da tela.
303. **Contas exibidas em 'O tempo é acumulado' não fecham.** _sql/plan_ Deveria: Arredondar de modo que a subtração feche, ou mostrar três casas **Corrigido:** A explicação do tempo usa três casas decimais, e a subtração fecha.
304. **Sair do Lab de concorrência descarta sem aviso as sessões livres abertas e a linha do tempo.** _sql/concurrency (Livre)_ Deveria: Manter a linha do tempo ou avisar que as transações foram desfeitas **Corrigido:** A linha do tempo continua ao voltar, com um aviso de que as conexões foram fechadas e o que não tinha COMMIT foi desfeito.
305. **Versões da linha acumulam tuplas de execuções anteriores, fora de ordem.** _sql/concurrency_ Deveria: Destacar ou filtrar só as versões desta execução **Corrigido:** O painel mostra só as versões desta execução, na ordem em que foram criadas.
306. **pg_locks depois do roteiro abre uma tabela só com cabeçalho, sem dizer que não há locks.** _sql/concurrency_ Deveria: 'Nenhum lock: as duas transações terminaram' **Corrigido:** Sem locks, a janela diz isso em uma frase, em vez de mostrar só o cabeçalho.
307. **Seções da barra lateral têm um '· 1' / '· 0' solto no rótulo de acessibilidade.** _barra lateral do curso SQL_ Deveria: Rótulo sem o número interno, com estado aberto/fechado **Não procede:** O rótulo da seção não tem número; o 1 ou 0 parece ser o valor de aberto ou fechado que o sistema informa (não conferido com o VoiceOver).

### Parsers (32)

308. **Texto e demonstração usam expressões diferentes para a ambiguidade da subtração.** _parsers/chapter:gramaticas_ Deveria: A mesma expressão nos dois. **Corrigido:** O texto usa 8 - 3 - 2, que vale 3 ou 7, a mesma conta do diagrama.
309. **Link “Pratt (precedência de operadores)” quebra em duas linhas desalinhado.** _parsers/chapter:familias, tabela Top-down_ Deveria: Alinhar à esquerda como os demais. **Corrigido:** Links e botões de mais de uma linha alinham à esquerda, também nas referências e nos painéis.
310. **Laboratório do cursor: skipWs() mostra “undefined” como resultado.** _parsers/library, Laboratório do cursor_ Deveria: Mostrar “nada”, como os testes dos exercícios fazem. **Corrigido:** O laboratório mostra "nada" no método que não devolve valor.
311. **Assinatura de expect difere entre a ficha do método e o código do exercício (what x nome).** _parsers/exercise:scanner-expect (cartão MÉTODOS) e parsers/library_ Deveria: Mesmo nome de parâmetro, em português. **Corrigido:** Em português o parâmetro de expect se chama nome na assinatura, na documentação e no código.
312. **Seta dos testes de método do Scanner abre uma área vazia.** _parsers/exercise:scanner-expect (testes new Scanner(...))_ Deveria: Mostrar detalhes (ex.: a fita do cursor) ou não ter seta. **Não procede:** O módulo do Scanner foi descartado.
313. **Enunciado não avisa que os testes exigem a posição exata do erro.** _parsers/exercise:hora_ Deveria: Dizer que a posição do erro também é conferida. **Corrigido:** O primeiro exercício avisa que os testes conferem também a posição do erro.
314. **Arte do topo da Visão geral é só manchas borradas ilegíveis.** _parsers/welcome_ Deveria: Tokens legíveis, ou outro fundo. Pode ser efeito intencional; conferir em máquina real. **A confirmar:** o próprio agente marcou confiança baixa. **Corrigido:** A abertura borrada deu lugar à faixa dos outros cursos, junto com o item 215.
315. **Demonstração LL(1): para token fora da tabela, a mensagem fala de uma célula que não existe.** _parsers/chapter:ll1, demonstração_ Deveria: Dizer que o token não faz parte desta gramática (ou que o operador - não está nela). **Corrigido:** O LL(1) diz que o token não é da gramática e não tem coluna na tabela.
316. **"Para mexer" lista "Conflitos", que é um desenho parado.** _parsers/chapter:lr, painel direito_ Deveria: Chamar de figura, ou deixar alternar entre reduce e shift. **Corrigido:** A lista "Para mexer" deixou de fora os desenhos parados.
317. **Quadro "Árvores na pilha" fica quase todo vazio no começo da demonstração LR.** _parsers/chapter:lr, "Empilhar e reduzir"_ Deveria: Reservar menos altura ou pôr a tabela ao lado da pilha, para ver tabela e passo juntos. **Corrigido:** As tabelas e os itens do LR ficam logo abaixo do passo, e as árvores por último.
318. **Sugestão de correção da recursão à esquerda é sempre o mesmo exemplo fixo, que não bate com a gramática do aluno.** _parsers/grammar_ Deveria: Sugerir a partir da regra com problema, ou apresentar explicitamente como exemplo. **Corrigido:** O aviso reescreve as regras do aluno com repetição, e o exemplo fixo só aparece quando a troca simples não resolve.
319. **Rótulos das caixas do rastro em Experimentar são cortados para uma letra.** _parsers/exercise:posfixo, aba Experimentar (entrada f(1x))_ Deveria: Nome legível (ou abreviação explicada) nas caixas. **Corrigido:** O painel explica que numa caixa estreita só cabe o começo do nome da regra.
320. **Título em versalete transforma o identificador parseExpr em "PARSEEXPR".** _parsers/chapter:pratt, quadro "O CONTRATO DE PARSEEXPR"_ Deveria: Manter o identificador como no código (parseExpr). **Corrigido:** Os títulos menores saem sem caixa alta, e parseExpr aparece como se escreve.
321. **Demo de Earley culpa o token errado nas posições seguintes à do erro.** _parsers/chapter:generalizados, demo 'Conjuntos de Earley'_ Deveria: só na primeira posição vazia culpar o token anterior; nas demais, apontar o conjunto 3 **Corrigido:** Só o primeiro conjunto vazio culpa o token anterior; os seguintes dizem onde a leitura parou.
322. **Tooltip do gráfico packrat diz '1 níveis'.** _parsers/chapter:peg, gráfico 'Chamadas de regra'_ Deveria: '1 nível' **Corrigido:** "1 nível" no singular.
323. **Bancada escreve números enormes por extenso e corta o rótulo na árvore.** _parsers/bench_ Deveria: notação científica **Corrigido:** Valores muito grandes ou muito pequenos saem em notação científica, no rodapé e na árvore.
324. **Bancada mostra PROFUNDIDADE 0 quando há erro, com nós na árvore.** _parsers/bench_ Deveria: PROFUNDIDADE 2 ou '—' **Corrigido:** Com erro, a profundidade é a da árvore mais alta que ficou na tela.
325. **Ternário e atribuição: a gramática mostrada permite o que os testes rejeitam.** _parsers/exercise:pratt-ternario, painel GRAMÁTICA_ Deveria: anotar a restrição na gramática (ou usar nome '=' expr \| ternario) **Já estava:** A gramática já diz que à esquerda do = vai só um nome e que a comparação não encadeia.
326. **Fichas de métodos do TokenStream com texto sem contexto ('Iguais.', 'Mesmo papel:').** _parsers/exercise:calculadora (painel Métodos do TokenStream)_ Deveria: Dizer igual/mesmo papel a quê (ex.: 'Como no Scanner, mas sobre tokens') e descrever o que fazem **Corrigido:** A tabela do TokenStream diz o que cada método faz, em vez de "Iguais" e "Mesmo papel".
327. **Glossário não define termos centrais do curso.** _parsers/chapter:glossario_ Deveria: Incluir esses termos **Corrigido:** O glossário passou de 12 para 24 termos, com gramática, ambiguidade, precedência e recursão à esquerda.
328. **'Para mexer: Edição incremental' é uma figura estática, sem nada para mexer.** _parsers/chapter:producao_ Deveria: Controle para editar a folha/ver antes e depois, ou tirar da seção 'Para mexer' **Corrigido:** Mesma correção do 316: a lista só traz o que dá para mexer.
329. **Árvore da demo de recuperação de erros é lida pelo leitor de tela como a mesma frase repetida.** _parsers/chapter:producao (Três estratégias)_ Deveria: Um rótulo único para o desenho descrevendo os nós, ou rótulo por nó **Corrigido:** Cada árvore é um elemento só para o leitor de tela, com nome e os nós em ordem.
330. **Gramática da recuperação de erros não define nome nem numero.** _parsers/exercise:panico (Gramática)_ Deveria: Incluir as duas regras como nos outros exercícios **Corrigido:** A gramática define nome e numero, com o _; a do mini também define numero, e um teste confere todas.
331. **Lista do autocomplete mostra 8 itens sem indicar que há mais (no Scanner, skipWs e expectEnd ficam escondidos).** _parsers/exercise:hora_ Deveria: Barra de rolagem visível, contador ou lista um pouco mais alta. **Corrigido:** Com mais de 8 sugestões, a última linha aparece pela metade e mostra que a lista continua.
332. **Barra lateral não rola até o item selecionado.** _parsers/library (Biblioteca do Scanner) em 730x732_ Deveria: Rolar a lateral até a seleção. **Não procede:** Não se repete: numa janela de 730x732 a lateral rola até a Biblioteca, na abertura e na troca de tela.
333. **Exercício de Parsers usa outros padrões de barra, breadcrumb, enunciado e progresso.** _parsers/exercise:* comparado aos demais cursos_ Deveria: Um padrão só. **Corrigido:** Parsers e SQL passaram a usar o desenho que os outros oito cursos já dividiam: o caminho com seção e título na barra, "Módulo N · exercício n de N" sobre o título, o mesmo selo de estado, e o enunciado e as dicas no painel da direita, com uma faixa no alto quando ele está fechado. O SQL ganhou as setas de exercício anterior e próximo, e o rodapé de Parsers conta exercícios em vez de mostrar uma porcentagem. As três peças (`PathBar`, `PromptBanner` e `Pill`) são uma só, em `LearnUI`.
334. **'WHERE IT SHOWS UP' e 'WHERE IT’S USED' para o mesmo quadro.** _parsers: capítulos PEG and packrat, Combinators, Earley and GLR x Recursive descent, Table-driven LL(1), Pratt, LR_ Deveria: Um só rótulo. **Corrigido:** Em inglês o rótulo é "Where it’s used" nos oito lugares.
335. **'2 warnings' na gramática, mas a análise mostra um só aviso.** _parsers/grammar e barra lateral_ Deveria: Contagem igual aos cartões mostrados. **Corrigido:** O resumo conta os avisos que a tela mostra, um por tipo de problema.
336. **Título do exercício cortado na barra do topo com espaço sobrando.** _parsers/exercise: Lists and precise errors_ Deveria: Título inteiro. **Corrigido:** O título fica inteiro: antes de encurtá-lo saem a posição e o caminho.
337. **Diagramas de sintaxe anunciam só "Diagrama de sintaxe".** _parsers/exercise:* (inspetor, Gramática) e parsers/grammar_ Deveria: Rótulo com a regra em EBNF, ex. "numero: digito { digito }" **Corrigido:** O diagrama de sintaxe diz a regra em EBNF ao leitor de tela.
338. **Parsers restaura o código sem pedir confirmação, ao contrário do Shell.** _parsers/exercise:scanner-peek e parsers/grammar_ Deveria: Comportamento igual nos dois cursos. **Corrigido:** Restaurar o código inicial e a gramática original pede confirmação.
339. **Autocomplete depois de 'this.' oferece 'type', 'Comando' e 'let' com o método ainda sem a chave de fechar.** _parsers/exercise:scanner-peek_ Deveria: Só os membros da classe. **Corrigido:** Com um método ainda aberto, a leitura da classe para na primeira declaração de fora, e a lista só traz os membros.

### Rust (27)

340. **Explicações dos erros do rustc são genéricas ou falam de outro caso; E0368 e E0621 não têm explicação.** _Rust_ Deveria: Explicação citar &String/&str (um &str não vira &String; peça &str). No E0369 com ==, citar derive(PartialEq). (Visto por 8 agentes.) **Corrigido:** E0308, E0369 e E0106 ganharam os casos relatados (&str onde se pede &String, derive(PartialEq)), e há explicação nova para E0368 e E0621.
341. **Trecho sem fn main chega ao Rascunho sem recuo.** _Rust_ Deveria: Indentar com 4 espaços (o capítulo 1 ensina essa convenção) (Visto por 3 agentes.) **Corrigido:** O exemplo sem fn main chega ao Rascunho recuado com 4 espaços.
342. **Explicação de rustc --explain mostra "[shadowing]" com colchetes (link markdown não resolvido).** _rust/chapter:variaveis, cartão de erro E0384 > rustc --explain E0384_ Deveria: Texto sem os colchetes (ou link funcionando) **Corrigido:** Os links de referência do rustc --explain viram links comuns, sem colchetes.
343. **"Divisão com resto" pede para usar dividir em horas_e_minutos, mas não cobra.** _rust/exercise:tuplas_ Deveria: Item "PRECISA TER dividir", como em outros exercícios, ou enunciado dizer que é sugestão **Corrigido:** O exercício agora exige dividir dentro de horas_e_minutos.
344. **'Falta enfatizar(…)' quando o aluno chamou enfatizar uma vez; contador fica 0/3 com os testes passando.** _rust/exercise:enfatizar_ Deveria: Dizer 'chame enfatizar duas vezes' no título/banner e não mostrar 0/3. **Corrigido:** Uma recusa por palavra que falta leva os testes que passaram: a contagem é a real e a frase diz o que falta.
345. **Extrato em 'Conta em centavos' usa ponto decimal em reais no curso em português.** _rust/exercise:conta_ Deveria: R$ 74,50, ou avisar que o ponto é proposital para simplificar. **Corrigido:** O extrato em português usa vírgula (R$ 74,50), no exercício e no projeto do banco no Rascunho.
346. **Frase sobre 'métodos que o Option tem' cita is_ok/is_err, que Option não tem.** _rust/chapter:erros, seção 'unwrap e expect'_ Deveria: Dizer que são os equivalentes de is_some()/is_none(): 'Como no Option, há unwrap_or...; is_ok() e is_err() fazem o papel de is_some() e is_none().' **Corrigido:** O texto compara is_ok e is_err com is_some e is_none do Option.
347. **'Limpar a fila' pede retain mas aceita laço com remove(i) por índice.** _rust/exercise:limpar-fila_ Deveria: O enunciado diz 'Use retain no próprio vetor'; exigir retain (PRECISA TER), como outros exercícios fazem. **Corrigido:** Retain passou a ser obrigatório; o laço com remove(i) é recusado.
348. **Painel de detalhe fica em branco após novo teste se a linha 'aviso' estava selecionada.** _painel de resultados (placar-fechado)_ Deveria: Selecionar o primeiro teste. **Corrigido:** Quando os avisos somem, o painel volta ao primeiro teste.
349. **Mensagem de restrição 'O código usa as' fica ilegível em português: 'as' parece o artigo.** _rust/exercise:conversao-segura (e demais refatorações com 'Sem usar')_ Deveria: Formatar como código: 'O código usa `as`, …' (como já se faz com `From` na linha de baixo). **Corrigido:** A palavra da regra aparece como código no selo, no resumo e nos avisos; as que são frases ficam como texto.
350. **Explicação do E0106 chama lifetime de 'tempo de vida', termo que o curso não usa.** _painel de erros E0106 (rust/exercise:antes-do-separador, exemplo do capítulo lifetimes)_ Deveria: Usar 'lifetime' (ou apresentar os dois juntos). **Corrigido:** A explicação do E0106 fala em lifetime, como o curso.
351. **Enunciado de nomes_com_inicial enterra o pedido de devolver em maiúsculas.** _rust/exercise:estatisticas_ Deveria: 'Devolve em MAIÚSCULAS, na ordem original, os nomes que começam…; a comparação não diferencia maiúsculas…' **Corrigido:** O enunciado começa pelo que a função devolve: em maiúsculas e na ordem original.
352. **Diagrama depois de drop(data) escreve '0 Rc · None' dentro do heap, como se None estivesse guardado ali.** _rust/chapter:ponteiros-concorrencia, seção Weak e os ciclos_ Deveria: Algo como '0 Rc · 1 Weak (valor descartado)'. **Corrigido:** O desenho mostra 0 Rc · 1 Weak, e o título do passo diz que o valor foi descartado.
353. **Exercícios trazem fn main com println!, mas não há como executá-lo na tela do exercício.** _rust/exercise:* de código (maior-generico, bichos, ponto-na-tela etc.)_ Deveria: Um 'Executar' (ou mostrar a saída do main) no exercício. **Corrigido:** O exercício com main tem Abrir no Rascunho, na barra e no menu, e pergunta antes de trocar o que o aluno escreveu lá.
354. **Explicação manda "Insira drop(guard) e tente de novo", mas o código do exercício de previsão é somente leitura e não há como abri-lo no Rascunho.** _rust/exercise:guarda-viva_ Deveria: Um botão "Abrir no Rascunho" (ou permitir editar e rodar) nos exercícios de previsão. **Corrigido:** A explicação manda copiar o programa para o Rascunho e diz o que ele imprime com o drop(guard).
355. **Capítulo de testes diz que "obtido à esquerda, esperado à direita" é "a mesma ordem do painel dos exercícios", mas o painel mostra Esperado antes de Obtido.** _rust/chapter:testes (seção "O que a asserção observa") e painel de resultado dos exercícios_ Deveria: Ajustar a frase ou a ordem do painel. **Corrigido:** A frase não cita mais a ordem do painel: explica left e right na mensagem de falha.
356. **Desenho de memória de Vec&lt;Box&lt;dyn Forma>> coloca os Box (itens do Vec) na PILHA, embora eles fiquem no heap.** _rust/chapter:trait-objects (seção "O ponteiro gordo")_ Deveria: Desenhar o Vec na pilha apontando para o buffer no heap, com os dois Box dentro dele. **Corrigido:** O desenho agora é de dois Box guardados em variáveis, com o exemplo ao lado; o texto diz que os do Vec ficam no heap.
357. **Calculadora: o enunciado não diz que sobras como "2 3" ou "1.2.3" são erro de sintaxe.** _rust/exercise:proj-calculadora_ Deveria: Listar sobras e números malformados no enunciado. **Corrigido:** O enunciado lista sobras depois da expressão e números malformados.
358. **Título de teste com "re-polla".** _rust/exercise:combinar-futuros_ Deveria: "…e não consulta de novo quem já terminou" **Corrigido:** O título do teste diz que não consulta de novo quem já terminou.
359. **Resultado do Clippy é apresentado como execução do programa.** _rust/playground > Clippy_ Deveria: Selo/título próprios ("Analisado"), sem "rodou em 0 ms", e plural correto ("2 sugestões"). **Corrigido:** O Clippy tem selo e resumo próprios, com plural certo e sem tempo de execução; os avisos repetidos saíram.
360. **Capítulo diz que os cinco projetos do Rascunho têm dados de stdin, mas o Processador paralelo não tem.** _rust/chapter:projetos-praticos × rust/playground > Projetos práticos_ Deveria: Ajustar a frase. **Corrigido:** O capítulo diz que quatro projetos trazem entrada e que o Processador paralelo cria os próprios arquivos.
361. **Marcador de seção só existe ao passar o mouse: não há elemento para teclado/VoiceOver nem comando de menu.** _Capítulos e leituras (ex.: rust/chapter:ownership)_ Deveria: Ação de acessibilidade no título da seção, menu de contexto ou item de menu "Marcar esta seção". **Corrigido:** O título da seção ganhou a ação de marcar no VoiceOver e no menu de contexto.
362. **Refatoração: o motivo mostrado para 'mut' proibido é o mesmo de 'return' e não fala de mut.** _rust/exercise: Area without reassignment (lista WITHOUT e painel de erro)_ Deveria: Motivo próprio para mut (por exemplo, calcular numa expressão só, sem reatribuir). **Corrigido:** O motivo de mut fala de calcular numa expressão só, sem variável que muda de valor.
363. **Previsão sem a ferramenta manda à Visão geral sem link.** _rust/exercise:coluna-longa -toolchain missing, depois de responder_ Deveria: Link "Como instalar", como no capítulo **Corrigido:** Sem a ferramenta, a previsão tem o link Como instalar.
364. **Trocar de aba de módulo no Rascunho de Rust apaga o histórico de desfazer do arquivo.** _rust/playground_ Deveria: Guardar o histórico por arquivo, como os buffers do vim; CodeEditor.load chama removeAllActions. **Corrigido:** Cada arquivo do editor guarda o próprio desfazer; ele só recomeça se o texto mudou por fora.
365. **Nada no capítulo ou nas dicas diz que um intervalo invertido (a > b) já é vazio.** _rust/chapter:c04 (seção for) e rust/exercise:intervalo-fechado_ Deveria: Uma frase na seção for: `for i in 5..=1` não executa nenhuma volta (use .rev() para descer). **Corrigido:** A seção for e uma dica do exercício dizem que um intervalo invertido é vazio.
366. **Em 'Número como condição' a alternativa certa se denuncia pelo texto.** _rust/exercise:condicao_ Deveria: 'Não compila' seco (como em 'Quando converter?') ou justificativas em mais de uma alternativa. **Corrigido:** A alternativa certa ficou só Não compila, também em Escopo curto.

### Go (12)

367. **Selo diz 'Compilando' enquanto o programa já está rodando.** _go/playground_ Deveria: 'Executando' depois que a compilação termina. **Corrigido:** O selo diz Compilando e rodando durante toda a execução, no Go e no Rust.
368. **Painel de saída mantém a rolagem da execução anterior e esconde o status 'Terminou' e os tempos.** _go/playground_ Deveria: A cada execução o painel volta ao topo. **Já estava:** Cada execução limpa a saída anterior desde a correção dos médios, e o painel recomeça no topo; conferido só no código.
369. **Comentário ambíguo no exemplo do append: 'que a usou'.** _go/playground › exemplo 'O append que divide a memória'_ Deveria: 'escreve na mesma posição que `a` usou' ou 'que o append de a usou'. **Corrigido:** O comentário diz que b escreve na mesma posição que o append de cima usou.
370. **Visão geral sugere 'Começar: Laços' com o capítulo 5 (Funções) ainda não lido.** _go/welcome_ Deveria: Sugerir a leitura não feita (Funções) ou dizer 'Continuar'. **Corrigido:** A Visão geral sugere primeiro o capítulo anterior que ficou sem leitura.
371. **Refatoração do switch de tipos é aprovada com asserções de tipo em sequência, sem polimorfismo.** _go/exercise:sem-switch-de-tipo_ Deveria: Proibir também a asserção de tipo em Area **Corrigido:** A asserção de tipo passou a ser proibida no exercício.
372. **'Só os pares' aceita devolver a própria slice recebida quando não há ímpares.** _go/exercise:pares_ Deveria: Um caso só com pares que altere o resultado e confira que v não mudou. **Corrigido:** Um teste só com pares altera o resultado e confere que a slice recebida não mudou.
373. **Deadlock e outros 'fatal error' são chamados de pânico.** _go/chapter:canais (bloco Deadlock), Rascunho_ Deveria: Usar 'erro fatal' quando o runtime reporta fatal error. **Corrigido:** Um deadlock é chamado de erro fatal no resultado, no selo, no teste e no relatório do Explicar.
374. **Explicação do go vet cita *Contador e o pacote interno 'exercicio' em um exemplo sobre Placar.** _go/chapter:mutexes, 'Nunca copie um mutex'_ Deveria: Não citar um tipo que não existe no exemplo; no texto do app usar 'ponteiro' genérico e não expor o nome de pacote 'exercicio'. **Corrigido:** A explicação não cita Contador, e o nome do módulo exercicio saiu das mensagens.
375. **Explicação de operador não garantido fala em 'any' mesmo quando a restrição é comparable.** _go/exercise:maior-generico_ Deveria: Citar a restrição realmente usada, ou não citar. **Corrigido:** A explicação diz o que any e comparable garantem.
376. **No último exercício do curso não há botão para ir a um exercício pendente.** _go/exercise:permissoes_ Deveria: Botão 'Ir ao próximo pendente'. **Corrigido:** No último exercício há o botão Ir ao próximo pendente.
377. **Depois de trocar o idioma e voltar, o exercício mostra '0 of 2 tests' no selo e '2 tests, not run yet.' no painel.** _go/exercise: A forgotten calculation (selo ao lado do título x painel de testes)_ Deveria: Selo e painel coerentes (ambos com o resultado, ou ambos sem). **Corrigido:** O selo e o painel usam o mesmo resultado gravado depois da troca de idioma.
378. **Rascunho Go: import inexistente fica sem explicação e a mensagem manda usar 'go get', que o Rascunho não permite.** _go/playground_ Deveria: Explicar: o Rascunho só tem a biblioteca padrão e um arquivo. **Corrigido:** O import inexistente ganhou explicação: só a biblioteca padrão funciona no app, e o go get não serve aqui.

### Shell (24)

379. **“Código de saída” escrito de formas diferentes.** _Shell_ Deveria: Um só termo: 'Finished with status 127' (Visto por 2 agentes.) **Corrigido:** Status nos dois casos em inglês, e com código N nos dois em português.
380. **Erro aritmético com decimal não ganha explicação em português.** _shell/chapter:variaveis, exemplo preco=18.90_ Deveria: Caixa explicativa: a aritmética do bash é só de inteiros / o valor não é um número. **Corrigido:** O erro de conta com decimal ganhou explicação própria, nos dois idiomas.
381. **Exemplo diz que vazio.txt foi 'criado para o exemplo', mas o código não cria e o arquivo não existe no Rascunho.** _shell/chapter:condicionais, seção test e [ ]_ Deveria: Incluir ': > vazio.txt' no próprio bloco. **Corrigido:** O touch que cria o arquivo vazio agora aparece no bloco, e o texto o cita.
382. **'ESPERADO' fica em branco quando não se espera saída nenhuma.** _Resultado dos testes (saudar-todos 'Sem argumentos', sim-ou-nao, copia-de-seguranca)_ Deveria: Escrever '(nada)' também em ESPERADO. **Corrigido:** O esperado vazio também mostra (nada).
383. **'Conte sem laço' repete a mesma frase três vezes e entrega a resposta.** _shell/exercise:conte-sem-laco, painel 'SEM USAR'_ Deveria: Uma única frase para os três, deixando o grep -c para as dicas. **Corrigido:** O motivo não entrega mais o grep -c; mostrar uma frase só para as três palavras é o item 401.
384. **Saída enorme mostra só as 20 primeiras linhas e sugere laço infinito mesmo num laço que termina.** _shell/playground_ Deveria: Mostrar também as últimas linhas e citar o limite de tamanho. **Corrigido:** A saída interrompida mostra o começo e as últimas linhas, cita o tamanho e diz que pode ser um laço que não termina.
385. **Exemplo 'A variável sem aspas' se confunde com o notas.txt do curso.** _shell/playground, exemplo 'A variável sem aspas'_ Deveria: Usar um nome que não colida com os arquivos da pasta. **Corrigido:** O exemplo usa "minha lista.txt", que não se parece com nenhum arquivo da pasta.
386. **Painel diz 7 arquivos na pasta, o exemplo 'Olá, mundo' imprime 8.** _shell/playground_ Deveria: Excluir o script da contagem ou citá-lo no painel. **Corrigido:** O exemplo diz que a contagem inclui o próprio script.
387. **Teste '08 é 8, reprovado' passa mesmo com o script quebrando na conta.** _shell/exercise:situacao-do-aluno_ Deveria: Reprovar o teste se houver erro do bash na saída de erro. **Corrigido:** Um erro do bash reprova o teste que termina com 0 sem esperar erro, em todos os exercícios, e a tela mostra a linha.
388. **Janela na largura mínima some com o título do exercício no topo.** _Exercícios com a janela em 1060x732_ Deveria: Truncar o título em vez de removê-lo. **Corrigido:** Na janela mínima o título do exercício continua no caminho da barra, cortado se preciso.
389. **Explicação do erro "unexpected token }" não cita o caso de faltar o done.** _shell/exercise:tabuada_ Deveria: Citar também o bloco que não foi fechado (faltou done/fi antes da chave). **Corrigido:** A explicação cita o bloco de dentro que ficou sem done, fi ou esac.
390. **Teste de renomear diz que o arquivo antigo devia ser apagado.** _shell/exercise:troca-extensao, resultado do teste "txt para md"_ Deveria: "devia ter sido renomeado"; dizer para apagar, num exercício cujo lema é "Nada se perde", confunde. **Corrigido:** A frase diz que o script devia ter apagado o arquivo ou trocado o nome dele.
391. **Dica do erro "unbound variable" não vale para array vazio no bash 3.2.** _shell/chapter:arrays (exemplo set -u + extras=())_ Deveria: Citar o array vazio e a forma ${a[@]+"${a[@]}"}. **Corrigido:** O array vazio com set -u tem explicação própria, com a forma que funciona no bash 3.2.
392. **"Os testes passam" com o contador do exercício em 0/4 e a lista de testes escondida.** _shell/exercise:regiao-sem-vendas_ Deveria: Mostrar os testes passando e marcar separadamente a exigência que falta. **Corrigido:** Com uma palavra obrigatória faltando, os testes que passaram contam e aparecem.
393. **Diferença de saída não alinha linhas: um cabeçalho a mais pinta tudo de vermelho.** _resultado de testes (ex.: coluna-por-nome)_ Deveria: Alinhar (diff) e marcar só a linha sobrando. **Corrigido:** A comparação alinha as linhas e marca só as que faltam e as que sobram.
394. **Enunciado fala de arquivos 'na pasta' (medias.txt, nomes.txt) mas o painel não os lista.** _shell/exercise:notas-com-nome_ Deveria: Mostrar um exemplo dos dois arquivos no enunciado **Corrigido:** O enunciado mostra o começo dos dois arquivos.
395. **'As páginas mais pedidas' reprova saída certa que só não repete o alinhamento de espaços do uniq -c do macOS.** _shell/exercise:paginas-mais-pedidas_ Deveria: Ignorar espaços no começo das linhas neste exercício **Corrigido:** Os espaços antes da contagem não importam mais, aqui e em Arquivos por extensão, e o enunciado diz isso.
396. **'Linhas do meio' pede head e tail, mas aceita sed -n.** _shell/exercise:linhas-do-meio_ Deveria: Proibir sed/awk (como nos exercícios 'Sem usar') ou dizer que são só uma sugestão **Corrigido:** O exercício exige head e tail; uma resposta com sed -n é recusada.
397. **'Etapas' em bloco com mais de uma linha mostra só o último pipeline, sem avisar.** _shell/chapter:grep, segundo exemplo (grep ' 500 ' ... / grep '"POST' ... \| cut)_ Deveria: Dizer 'Etapas da última linha' ou destacar a linha que está sendo detalhada **Corrigido:** Com outros comandos antes do pipeline, o título diz Etapas do último comando.
398. **Resultado dos testes de arquivo diz 'Fora da pasta no fim:' para os arquivos apagados.** _shell/exercise:apagar-temporarios (painel do teste)_ Deveria: Algo como 'Não existem mais no fim: ...' ou 'Apagados: ...'. **Corrigido:** A nota separa os arquivos que não existem mais dos que não foram criados.
399. **Dica genérica de código de saída fala de grep num exercício sem grep.** _shell/exercise:renomear-recursivo, teste 'Um .jpg que já existe fica como está'_ Deveria: Neste caso o exit 1 vem do próprio script; o exemplo do grep confunde. **Corrigido:** O exemplo do grep só aparece quando o código usa grep.
400. **Avisos do ShellCheck aparecem em inglês no app em português.** _shell/playground (painel de saída)_ Deveria: Traduzir as mensagens mais comuns ou dizer que o ShellCheck responde em inglês. **Corrigido:** O Rascunho em português avisa que o ShellCheck responde em inglês; as mensagens não foram traduzidas.
401. **Lista WITHOUT repete a mesma explicação três vezes.** _shell/exercício Count without a loop (19 de 76)_ Deveria: Uma explicação só para os três **Corrigido:** As regras com o mesmo motivo aparecem juntas, com o motivo uma vez.
402. **Com o bash "ausente" o cartão diz "O Shell não está instalado" e não explica nada.** _shell/welcome -toolchain missing (estado só simulado: o macOS sempre tem /bin/bash)_ Deveria: "O /bin/bash não foi encontrado" e o que fazer **Corrigido:** O cartão diz que o /bin/bash não foi encontrado, por que isso importa e como resolver.

### Banco de dados (24)

403. **Resultado de SELECT corta as linhas sem como ver o resto.** _database/pocket_ Deveria: Permitir expandir ou rolar o resultado. **Corrigido:** O resultado do SELECT tem botão para mostrar até 200 linhas e recolher.
404. **Erro de chave duplicada sai colado e com 'Error:' em inglês.** _database/pocket_ Deveria: Separar as frases com ponto e explicar em português (a frase do SQLite pode vir citada). **Corrigido:** A chave repetida virou erro de SQL traduzido, com a frase do SQLite citada.
405. **Comando SQL válido mas não suportado aparece como erro de sintaxe.** _database/pocket_ Deveria: Dizer que o Banco de bolso não suporta o comando (e que o texto ficou sem aspa de fechamento). **Corrigido:** SQL sem suporte é recusado pelo nome, e o texto sem aspa final é apontado; LEFT JOIN rodava como junção comum.
406. **Plural e formato de número inconsistentes no mapa de páginas.** _database/pocket_ Deveria: '1 célula' e o mesmo separador de milhar em toda a tela. **Corrigido:** Plural e separador de milhar seguem as funções count e number.
407. **Depois de 'Novo banco vazio' com a aba Log aberta, os quadros antigos do WAL continuam na tela por alguns segundos.** _database/pocket, aba Log_ Deveria: Limpar o log junto com o banco. **A confirmar:** o próprio agente marcou confiança baixa. **Corrigido:** Novo banco limpa mapa, árvore e log antes de abrir.
408. **Valores dos testes aparecem como texto escapado e caracteres ilegíveis.** _checkpoints page, index e outros_ Deveria: Resumir sequências repetidas e mostrar o código do caractere (U+FFFD) em vez do glifo. **Corrigido:** Repetições viram "x" × 4055 e caracteres que não se veem saem pelo código, como \ufffd.
409. **Desenho 'A sua página' não mostra que o código errado sobrescreveu o cabeçalho do arquivo.** _database/checkpoint:page_ Deveria: Desenhar o que os bytes do aluno de fato contêm, ou marcar a região corrompida. **A confirmar:** o próprio agente marcou confiança baixa. **Corrigido:** O desenho avisa quando a página 1 não começa mais com SQLite format 3.
410. **Leitura de bytes diz que todo o formato do SQLite é big-endian.** _database/reading:bytes_ Deveria: Restringir ao arquivo do banco: os checksums do WAL podem usar palavras little-endian e o -shm usa a ordem nativa. **Corrigido:** Big-endian agora vale só para o arquivo do banco.
411. **Descrição do cabeçalho de página pula o primeiro bloco livre e o byte fragmentado.** _database/reading:paginas_ Deveria: Citar os campos ou dizer que há outros dois. **Corrigido:** A leitura cita o primeiro bloco livre e os bytes fragmentados.
412. **Legenda da figura de varint continua falando de 300 quando 127 ou 16.384 está escolhido.** _database/checkpoint:varint, enunciado_ Deveria: Legenda acompanhar o valor escolhido ou dizer que é o exemplo. **Corrigido:** A legenda diz que o 300 é o exemplo.
413. **Legenda da figura do checkpoint fica presa em 'Com o limite 3' quando se escolhe outro limite.** _database/checkpoint:backfill, painel Enunciado_ Deveria: Legenda que acompanha o limite escolhido, ou neutra. **Corrigido:** A legenda diz que o limite 3 é o exemplo.
414. **Valores '[0, 0]' somem do texto de acessibilidade dos enunciados do WAL, da Recuperação e do Checkpoint.** _database/checkpoint:wal, recovery, backfill (Enunciado)_ Deveria: O texto acessível incluir o código em linha. **Não procede:** Medido na árvore de acessibilidade com os três enunciados: o [0, 0] está no texto de todos.
415. **Junção: fechar o lado de dentro depois de montar a tabela de hash é pedido mas não é testado.** _database/checkpoint:join_ Deveria: O teste contar os closes do lado de dentro. **Corrigido:** Um teste novo conta o close do lado de dentro no open(), com resposta errada registrada.
416. **Depois de um ALTER feito por 'Este banco', o primeiro SELECT * do sqlite3 ainda mostra as colunas antigas.** _database/processes_ Deveria: O aluno espera ver a coluna nova de primeira; se for do sqlite3, explicar. **A confirmar:** o próprio agente marcou confiança baixa. **Corrigido:** É do sqlite3, reproduzido entre dois processos dele; a leitura Processos explica.
417. **Explicação da saída do wal_checkpoint é truncada de sentido: 'Ocupado 0, quadros no log, quadros copiados'.** _database/processes, passo 6 do primeiro roteiro_ Deveria: 'As colunas são: ocupado (0), quadros no log (2) e quadros copiados (1).' **Corrigido:** A nota do passo 6 nomeia as três colunas e os valores.
418. **'Uma coluna BLOB numa tabela STRICT recusa tudo o que recebe' não é exato: NULL é aceito.** _database/reading:tipos, seção 'O que o banco de bolso deixa de fora'_ Deveria: 'recusa todo valor que não seja NULL' **Corrigido:** A leitura diz que BLOB em STRICT recusa todo valor que não seja NULL.
419. **Selo '0 de 10 testes' contradiz o painel '10 testes, ainda sem rodar' depois de reabrir o checkpoint.** _database/checkpoint:varint_ Deveria: Um estado só (guardar o resultado ou dizer que é da última vez). **Corrigido:** O painel do checkpoint diz o resultado da última vez, o mesmo do selo.
420. **Número de células no singular aparece como '1 cells'.** _database/pocket, mapa de páginas (tooltip/rótulo de acessibilidade da página 1)_ Deveria: '1 cell' **Corrigido:** O mapa diz 1 cell e 1 célula.
421. **PID do processo formatado com separador de milhar.** _database/processes, inspetor 'THE PROCESSES'_ Deveria: 'pid 90868' **Corrigido:** O pid sai sem separador de milhar.
422. **Separador de milhar inconsistente nos mesmos números de bytes.** _database/pocket_ Deveria: Um formato só (4,096 em todo o texto em inglês) **Corrigido:** Os números de bytes usam um formato só em cada idioma.
423. **Mensagem de erro do Pocket Database gruda duas frases sem ponto.** _database/pocket_ Deveria: '... rowid 1. Nothing changed in the file.' **Corrigido:** As duas frases do erro agora têm ponto entre elas.
424. **Comentários das soluções quebram no meio da frase na janela da solução.** _database, janela 'Reference piece' (Varint)_ Deveria: Janela mais larga ou comentários com linhas mais curtas **Corrigido:** A folha da solução ficou mais larga (860).
425. **Diagrama 'Your page' mostra 122,332 bytes de ponteiros numa página de 4096.** _database/checkpoint Page, código inicial_ Deveria: Limitar ao tamanho da página ou dizer que o cabeçalho tem lixo **Corrigido:** O desenho para em 4.096 bytes e avisa que o cabeçalho tem valores inválidos.
426. **O código inicial, sem nada escrito, já ganha “1 de 11 testes”.** _database/checkpoint:wal_ Deveria: Nenhum teste passar com o código vazio. (Conferi: teclado real.) **Corrigido:** Nenhum teste do Banco passa mais com o código inicial, em nenhum checkpoint.

### Editor de texto (13)

427. **Exemplo do estado é incoerente: want 7 com cursor na linha 1, coluna 2 de 'um↵dois'.** _editor/reading:loop, 'O que o estado guarda'_ Deveria: Coluna 3 no exemplo (ou want 2) **Corrigido:** O exemplo agora fecha: cursor na linha 0, coluna 1, e want 3, porque o k veio da coluna 3 para uma linha mais curta.
428. **Tabela 'Quanto cada um custa' diz que no array de linhas 'onde começa a linha k' é só 'ler o array'.** _editor/reading:structures_ Deveria: 'somar as linhas anteriores' com 3 pontos, ou mudar o título da coluna para 'Achar a linha k' **Corrigido:** A coluna passou a se chamar 'Achar a linha k', que é o que o array de linhas faz com uma leitura.
429. **Botão 'Digitar uma letra' do gap buffer desativa sem dizer por quê.** _editor/reading:structures_ Deveria: Dizer que a frase de exemplo acabou (Recomeçar) **Corrigido:** Quando a frase de exemplo acaba, a nota embaixo dos botões diz isso e manda usar Recomeçar.
430. **Cartões das peças desalinhados na mesma fileira (alturas e topos diferentes).** _editor/welcome_ Deveria: Cartões com a mesma altura e alinhados pelo topo **Corrigido:** As peças do mapa da Visão geral ocupam a altura da fileira e alinham pelo topo; o mesmo no Navegador.
431. **Status do Editor de bolso em inglês: '6L written'.** _editor/pocket_ Deveria: '6L gravadas' (como o resto da interface) **Corrigido:** O :w responde '6L gravadas' (ou '1L gravada') com o app em português.
432. **Em 'Últimas teclas', a tecla de espaço aparece como uma caixa vazia.** _editor/pocket, painel_ Deveria: Mostrar &lt;Space> ou ␣ **Corrigido:** A tecla de espaço aparece como <Space> nas últimas teclas e no aviso da fita.
433. **Dica 2 de Palavras usa uma função cls() que não existe no arquivo do aluno.** _editor/checkpoint:words, 'Mostrar uma dica' duas vezes_ Deveria: Escrever charClass(w.char(), big) ou mandar definir const cls = () => ... **Corrigido:** A dica agora manda definir cls no começo de cada caminhada.
434. **Ao terminar a parte 4 o app diz 'O editor é seu' mesmo com 8 das 16 peças ainda na referência.** _editor/checkpoint:repeat, faixa de aprovação_ Deveria: Só dizer isso com as 16 prontas; senão, apontar a próxima peça que falta. **Corrigido:** O fim da parte 4 só diz 'O editor é seu' com as 16 peças prontas; senão conta as que faltam e cita a primeira.
435. **Rótulos em inglês (BEFORE, AFTER, CURSOR, COMMAND, TYPED) num capítulo em português.** _editor/reading:change, figura 'O desfazer e o ponto são a mesma ideia'_ Deveria: ANTES, DEPOIS, COMANDO, DIGITADO (ou mostrar como nomes de campo em minúsculas e fonte de código). **Corrigido:** Os rótulos da figura saem em português: antes, depois, comando, digitado.
436. **Detalhe do teste que falhou fica espremido abaixo das telas 'A sua' e 'Referência'.** _checkpoints do Editor, painel de resultados (janela 1440×900)_ Deveria: Dar mais altura à lista de passos ou pôr as duas telas lado a lado. **Corrigido:** As telas 'A sua' e 'Referência' ficam lado a lado quando cabem, e sobra altura para o passo que falhou.
437. **Enunciado de Trechos não diz o que fazer com um movimento inclusivo numa linha vazia (d$).** _editor/checkpoint:ranges_ Deveria: Uma frase: numa linha vazia o trecho inclusivo não tem caracteres (start = end). **Corrigido:** O enunciado diz que um movimento inclusivo numa linha vazia, como d$, dá um trecho vazio, com end igual a start.
438. **Mensagens da linha de status do Editor de bolso misturam inglês e português.** _editor/pocket_ Deveria: Traduzir (o Vim em pt_BR traduz essas mensagens) ou explicar embaixo. **Corrigido:** As três mensagens do editor (E37, E492 e a do :w) saem em português, com o código de erro do Vim.
439. **Abrir o painel da direita numa janela mínima leva vários segundos para acomodar, com o enunciado sumido.** _editor/checkpoint:lines, janela recém-reduzida de 1440 para 730_ Deveria: Transição imediata. **A confirmar:** medido com a VM carregada. **Não procede:** Medido de novo na VM com um app só aberto: em 0,6 s o painel e o enunciado já estão no lugar.

### Navegador (13)

440. **“Mostrar diferenças” desligado parece ligado e não tem rótulo.** _Navegador_ Deveria: Aparência de desabilitado e dica "Não há diferenças nesta página". (Visto por 2 agentes.) **Corrigido:** Sem diferenças o botão aparece desligado, e a dica diz que não há diferenças do WebKit na página.
441. **Rótulos "ESPERADO"/"OBTIDO" desalinhados quando o valor ocupa várias linhas.** _painel de testes (tokenizer)_ Deveria: Rótulo alinhado à primeira linha. **Corrigido:** Os rótulos esperado e obtido alinham na primeira linha do valor.
442. **O capítulo fala de "O tokenizador que você escreveu", mas vem antes do checkpoint do tokenizador.** _browser/reading:why-html-never-fails, seção "Duas máquinas"_ Deveria: "O tokenizador do próximo checkpoint" ou "que você vai escrever". **Corrigido:** O texto agora diz que o tokenizador é a primeira peça que o aluno vai escrever.
443. **Rodapé do último capítulo diz "começando pelo parser de css" (CSS em minúsculas).** _browser/reading:specified-computed-used, rodapé_ Deveria: "parser de CSS". **Corrigido:** O rodapé diz 'parser de CSS': só as siglas mantêm as maiúsculas no meio da frase.
444. **Ícone de status some no teste selecionado da lista (verde/âmbar sobre azul).** _painel de testes, linha selecionada com destaque azul_ Deveria: Ícone branco na linha selecionada. **Corrigido:** O ícone do teste fica branco na linha selecionada com destaque, também no CodeUI.
445. **Linhas longas na aba Tokens são cortadas sem reticências.** _browser/pocket, aba Tokens_ Deveria: Quebrar a linha ou truncar com "…", como na aba DOM. **A confirmar:** o próprio agente marcou confiança baixa. **Corrigido:** As linhas da aba Tokens quebram na largura do painel, e as muito longas terminam em reticências com o texto inteiro na dica.
446. **Texto do curso cita arquivo de ferramenta interna do repositório (tools/browser/paint.swift).** _browser/reading:a-list-to-paint ('O texto na lista') e browser/checkpoint:paint (enunciado)_ Deveria: não citar um script que o aluno não tem no app, ou explicar onde ele está **Corrigido:** A leitura e o enunciado não citam mais o script; dizem só que os pixels foram conferidos com os do WebKit.
447. **Aba Linhas corta o texto de cada linha na largura do painel.** _browser/pocket, aba Linhas_ Deveria: quebrar a linha ou mostrar o texto inteiro **Corrigido:** As linhas da aba Linhas quebram e mostram o texto inteiro.
448. **Na janela mínima o Navegador de bolso fica apertado: duas páginas de ~180 px e endereço cortado.** _browser/pocket com janela 1060x732_ Deveria: estreitar o painel ou alternar Motor/WebKit em vez de lado a lado **Corrigido:** Com menos de 520 px a página mostra um lado de cada vez, na largura toda, com um botão para trocar; a barra de endereço não mudou.
449. **Digitar um domínio na barra de endereço vira caminho dentro do site de bolso.** _browser/pocket, barra de endereço_ Deveria: dizer que o laboratório só abre o site do curso, sem reescrever o domínio como caminho **Corrigido:** Um domínio digitado na barra abre como site e leva à página que diz que o laboratório só abre o site do curso.
450. **Frase confusa sobre o que torna um host inválido.** _browser/checkpoint:navigation, terceiro parágrafo do enunciado_ Deveria: 'ou com @ (nomes de usuário não são aceitos)' **Corrigido:** A frase agora diz: ou com @ (o curso não aceita nome de usuário).
451. **Endereços de leitura recomendada são texto puro, não links.** _browser/reading:what-is-missing, 'Onde ler depois'_ Deveria: links que abrem no navegador do sistema **Corrigido:** Browser.engineering e html.spec.whatwg.org viraram links.
452. **Voltar no Navegador de bolso não restaura a posição de rolagem.** _browser/pocket_ Deveria: Voltar para onde a página estava, como um navegador faz (ou dizer no capítulo de Navegação que isso fica de fora). **Corrigido:** Voltar e avançar devolvem a página à posição de rolagem em que ela estava.

### Projeção 3D (22)

453. **O título da etapa pergunta uma coisa e a aposta pergunta outra (etapas 9 e 10).** _Projeção_ Deveria: A aposta responder à pergunta do título (ou haver as duas). (Visto por 2 agentes.) **Corrigido:** Os títulos das etapas 9, 10 e 11 passaram a fazer a mesma pergunta da aposta.
454. **Cena de duas peças repete os números de vértice 0–7, deixando rótulos ambíguos.** _projection/welcome etapas 9 e 10_ Deveria: Rotular só a peça selecionada ou distinguir os rótulos por peça. **Corrigido:** Em toda cena com mais de uma peça, só a escolhida mostra os números dos vértices.
455. **Rótulo 'P' encosta em 'mistura' e se lê 'p mistura' na barra Planta → isométrica.** _projection/welcome etapa 5, Planta → isométrica = 0,5_ Deveria: Separar os rótulos. **Corrigido:** P vai para o lado oposto à planta, e o nome da mistura para antes de cobri-lo.
456. **Figura da caixa com altura 0 não mostra os rótulos como o texto descreve e o '0' cai sobre as arestas.** _projection/reading:see-box, seção Altura zero_ Deveria: Mostrar '0/4' junto, fora das arestas, como no laboratório. **Corrigido:** Com altura 0 a figura mostra 0/4, 1/5, 2/6 e 3/7, fora das arestas.
457. **Passos de teste da caixa usam o nome interno 'flat', que não existe na peça do aluno.** _projection/checkpoint:box, teste 'Altura zero'_ Deveria: 'box(…, 0).vertices.slice(4)' ou definir flat no passo. **Corrigido:** O preparo de cada teste (const flat = box(4, 4, 0).vertices) aparece como passo, em todos os checkpoints; as funções auxiliares longas ficam de fora.
458. **'cosc' aparece como alternativa e nas contas sem ter sido definido.** _projection/welcome, Do mapa ao globo estágio 2_ Deveria: Explicar na pergunta que cosc é o cosseno do ângulo até o centro da vista. **Corrigido:** A pergunta diz que cosc é o cosseno do ângulo entre o lugar e o centro da vista.
459. **Toda aposta errada responde 'Quase. Veja a conta:'.** _projection/welcome, cartão Sua aposta_ Deveria: 'Não é isso. Veja a conta:' **Corrigido:** A resposta errada diz "Não é isso. Veja a conta:".
460. **Na folha da peça de referência os comentários quebram no meio e perdem o //.** _projection/checkpoint:plane, Mostrar a solução_ Deveria: Linhas de comentário mais curtas ou recuo de continuação. **Corrigido:** Os comentários das peças de referência têm no máximo 78 colunas e cabem na folha.
461. **A aposta da etapa 11 fala em caixa 'duas vezes mais longe', mas a cena mostra 376 e 475.** _projection/welcome etapa 11_ Deveria: Posicionar a caixa de longe ao dobro da profundidade para a previsão poder ser conferida na figura. **Já estava:** A explicação da aposta já diz que a caixa de longe da cena não está ao dobro e manda ler as duas profundidades; ao dobro ela sairia do desenho.
462. **"O segundo caso merece atenção" se refere ao terceiro botão ([0, 0, 0]).** _projection/reading:see-light, seção Comprimento 1_ Deveria: "O terceiro caso" (o segundo botão é [1.5, 0, 2]). **Corrigido:** O texto fala do terceiro caso, o de [0, 0, 0].
463. **"Nove vezes mais longe" sem dizer em relação a quê.** _projection/reading:see-perspective, depois da figura ortográfica_ Deveria: Dizer "leve o controle de 100 a 900: nove vezes mais longe…". **Corrigido:** O texto manda levar o controle de 100 a 900 antes de falar em nove vezes.
464. **Rótulos sobrepostos na figura A/B do globo: "B" em cima de "olho".** _projection/reading:globe, figura "de cima do polo / na tela"_ Deveria: Rótulos afastados. **Corrigido:** O olho foi para além dos nomes A e B, e a figura cresceu 12 pontos.
465. **Contas do painel mostram "23 − −66,9" e sinais de menos misturados.** _etapa 9, painel de contas com a vista girada; controle "Direção da luz"_ Deveria: "(23 − (−66,9))" ou "(23 + 66,9)" e o mesmo sinal de menos em toda a tela. **Corrigido:** O negativo depois de um sinal vai entre parênteses, e os controles usam o mesmo sinal de menos das contas.
466. **Rótulos longos desalinham os controles deslizantes do laboratório.** _etapas 10 e 11 (e Projetor), lista de controles_ Deveria: Coluna de rótulos com largura comum. **Corrigido:** Os nomes dos controles dividem uma coluna com a largura do mais longo.
467. **No mínimo da profundidade, o canto A sai do quadro "De lado" e o rótulo A se sobrepõe ao B em "Na tela".** _etapa 12, laboratório_ Deveria: Escala que mantenha A dentro do quadro e rótulos afastados. **Corrigido:** A escala da vista de lado mantém A no quadro de −2 a 4, e os nomes na tela se afastam.
468. **Título do globo fica "Dois lugares diferentes podem ocupar o mesmo pixel?" nos quatro estágios.** _etapa 10 → Do mapa ao globo, estágios 2, 3 e 4_ Deveria: Um título por estágio. **Corrigido:** Cada estágio do globo tem o seu título.
469. **Contas do globo mostram identificador interno "paraObservador" e "fração = t / prazo 1" quando a divisão daria mais de 1.** _globo, estágios 2 a 4, painel de contas_ Deveria: Nome em português ("para o observador"); indicar que a fração foi limitada a 1 ou omiti-la quando já está escondido. **Corrigido:** O nome virou "para o observador", e a fração só aparece antes do prazo, com a divisão por extenso.
470. **Valores longos são cortados no meio na lista de passos dos testes.** _projection/checkpoint:signal, passo "70 unidades a 10 por segundo"_ Deveria: Quebrar a linha em vez de elidir. **Corrigido:** Os valores longos dos passos quebram a linha.
471. **Controles deslizantes anunciam valores crus ao VoiceOver (35.26438968275467, -1.979763912310287).** _etapas 10–12 e Projetor de bolso_ Deveria: Mesmo texto formatado da tela como valor acessível. **Corrigido:** O controle anuncia ao VoiceOver o mesmo texto da tela.
472. **Projeção 3D não tem Visão geral, embora o cartão prometa 'Abre a visão geral do curso' e a Ajuda dos outros tenha esse padrão.** _projection/welcome_ Deveria: Ter Visão geral como os outros nove, ou ajustar o texto do cartão. **Corrigido:** O cartão diz que abre a primeira tela do curso.
473. **Rótulos de vértice cortados na borda de baixo do desenho.** _projection, trilha guiada, passo 13 de 13_ Deveria: Margem que caiba os rótulos **Corrigido:** Quando o número cairia fora do desenho, ele vai para o lado do vértice.
474. **Depois de apostar, as três opções ficam cinza-claro, quase ilegíveis, e não há 'Responder de novo'.** _projection/welcome, apostas das etapas 6, 7, 8, 9, 10, 12_ Deveria: Manter o contraste do resultado e permitir refazer. **Corrigido:** As opções mantêm o contraste depois da aposta, e há o botão "Responder de novo", que esconde a resposta outra vez.

