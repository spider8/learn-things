# Auditoria de conteúdo do Learn Things

14 de dezembro de 2026 · Revisão `8f95ee8` · Português do Brasil e inglês

## Situação das correções · 14 de dezembro de 2026

Os 32 pontos foram corrigidos em PT e EN e integrados ao `main`. Cada erro reproduzível (A1–A6, M4–M7, M9, M11, M14, M24) ganhou primeiro um teste ou resposta errada que falhava, e só depois a correção.

| Curso | Itens | Decisões que valem conferir |
|---|---|---|
| Parsers | A1, M13, M14, M15, M22 | `-test` agora grava o progresso numa pasta temporária; o `ProgressStore` passou para o `ParsersCore` para ser testável. |
| Shell | A2, M4, M5, M18, M23 | Renomear não sobrescreve: avisa no stderr, segue e sai com 1. O corretor exige stderr vazio da solução de referência. |
| TCP/HTTP | A3, M16, M17 | HEAD tratado no `webApp` do curso; as respostas 400/500 que o próprio aluno escreve ainda levam corpo. |
| Go | A4, A5, M11, M12, M18, M23 | `somar` virou variável do pacote para o teste provar que as metades rodam juntas. |
| Rust | A6, M6–M10, M18, M19, M24 | Porcentagem arredonda metade para cima em inteiros; títulos com quebra de linha são normalizados, não recusados. |
| SQL | M1, M2, M20, M21, M23 | As alternativas são reordenadas na extração; a chave gravada continua a letra original, então respostas salvas não se perdem. |
| App e README | M3, B1, B2 | O cartão mostra Começar, Continuar ou Revisar conforme leitura, tentativa e conclusão. |

Depois, no mesmo dia: o cartão do SQL em Todos os cursos ganhou a segunda conta, a dos exercícios do guia (`CourseSummary.secondary`, lida por `Guide.exerciseIDs` sem decodificar o texto do guia); o curso só aparece como Revisar com as duas completas.

Conferência visual na VM, 14 de dezembro de 2026: os cartões de Todos os cursos (Começar, Continuar e, com o TCP todo resolvido, Revisar), a barra lateral e a Visão geral do SQL no tamanho padrão e no mínimo, as letras de uma pergunta do SQL antes e depois de responder, e a resposta a HEAD no Cliente HTTP do TCP, em inglês e português. A captura do Go entrou no README. Achado novo, corrigido em seguida: o inglês do guia de SQL usava ponto como separador de milhar em quatro lugares (a alternativa "5.000" do capítulo 5 e a tabela de faixas de OID do capítulo 33). Eram textos sem letras, que o `tools/sql/i18n.mjs` copiava do português sem traduzir; agora um número com ponto de milhar também é texto traduzível.

Duas leituras que esta auditoria não cobria, feitas no mesmo dia. Os 31 laboratórios de várias sessões do SQL: as gravações batem com as notas de cada passo, e quatro trechos da prosa em volta estavam errados (o capítulo que explica o EvalPlanQual, a última espera do `CREATE INDEX CONCURRENTLY`, que `ALTER TABLE` espera o `pg_dump` e uma frase sem verbo). As cerca de 300 passagens do guia que falam de outros sistemas, conferidas nas documentações oficiais e, no SQLite, rodando: dez estavam desatualizadas ou erradas (`EXCEPT` no Oracle 21c, `UPDATE` leve do ClickHouse 25.7, pool do Prisma 7, modo estrito do MySQL em MyISAM, `UPDATE … RETURNING` na MariaDB 13, versões do RCSI com Accelerated Database Recovery, funções SQL/JSON do MySQL, armazenamento por coluna do DuckDB, separação de armazenamento no Redshift). Todas viraram correções em `tools/sql/native.mjs` (hoje dentro do `guide.html`), com o inglês atualizado. O "Zerar o progresso" do TCP, nunca clicado antes, foi usado na VM: apaga o progresso do idioma aberto e deixa o outro.

## Parecer

Identifiquei **32 pontos de revisão** nos seis cursos e nos textos compartilhados. Classifiquei 6 como prioridade alta, 24 como média e 2 como baixa. A lista reúne erros reproduzidos, instruções ambíguas e oportunidades didáticas.

O app ensina bem quando deixa o aluno prever um resultado, executar o código e entender a diferença. O maior problema aparece quando o próprio corretor ou laboratório contradiz a aula. **Eu corrigiria primeiro a comparação numérica de Parsers, os scripts de renomeação em Shell e a simulação de HTTP.** O primeiro aprova resultados incorretos, os scripts podem substituir arquivos ao serem reutilizados e o simulador demonstra uma regra de protocolo ao contrário.

A segunda prioridade é aproximar a nota do objetivo da aula. Uma soma sequencial recebe aprovação no exercício de goroutines. Em Rust, o aluno pode omitir a notificação que o exercício de futuros pede e ainda passar. Esses casos mostram por que vale testar também uma resposta deliberadamente incompleta.

## Alcance e método

As contagens abaixo são por idioma. Cada versão tem **119 capítulos, guias ou leituras** e **344 atividades nos cartões da biblioteca**. O guia de SQL acrescenta 734 exercícios dentro dos capítulos. Eles ficam fora dos 344, assim como perguntas, laboratórios e desafios.

| Curso | Leituras | Atividades no cartão | O que merece ser mantido |
|---|---:|---:|---|
| Go | 17 | 76 | Em [Saques](../Resources/go/pt/exercises/saque/main_test.go#L18), mil goroutines disputam o mesmo saldo. O teste verifica o total de sucessos e o saldo final. |
| Rust | 25 | 121 | No [processador paralelo](../Resources/rust/pt/exercises/proj-processador/tests.rs#L17), o teste confere a identidade das threads, a distribuição dos arquivos e o resultado. |
| Shell | 10 capítulos e 9 guias | 76 | [Previsões e pipelines](../Tests/ShellCoreTests/CourseTests.swift#L130) confrontam a resposta com o Bash real e a última etapa com a execução completa. |
| SQL | 33 | 34 | [O PostgreSQL executa as soluções](../Tests/SQLCoreTests/DatabaseTests.swift#L65). Há 167 casos na prática separada e 694 exercícios com verificação automática no guia. Os outros 40 do guia são manuais. |
| Parsers | 15 | 25 | Dos 686 casos, 315 exigem rejeitar uma entrada e 263 conferem a posição do erro. Isso ensina a localizar uma falha de sintaxe. |
| TCP/HTTP | 5 de TCP e 5 de HTTP | 12 peças | [O parser de requisições](../Resources/tcp/pt/http/checkpoints/request/tests.ts#L73) recebe dados fragmentados, inclusive byte a byte, com corpos binários e parciais. |

A revisão ocorreu em paralelo por curso. Os 733 arquivos JSON em `Resources` foram lidos sem erros de sintaxe ou chaves repetidas. A ordem e os identificadores das leituras e atividades principais coincidiram em PT e EN. A revisão editorial foi por amostragem, com foco nas explicações, dicas, gabaritos e mensagens que afetam o que o aluno aprende. Examinei os textos da interface no código e em capturas da documentação. Não houve inspeção visual de todas as telas nem teste com alunos.

Um exemplo de orientação que funciona bem é a [abertura do capítulo de JOINs](screenshots/pt-BR/sql.png). Ela anuncia 11 seções, 60 exemplos, 30 exercícios e 3 perguntas. Os quatro números coincidem com o conteúdo atual. A primeira consulta mostra como 30 clientes e 34 produtos geram 1.020 pares, dando ao aluno um resultado concreto para comparar com um JOIN filtrado. Vale repetir esse formato nos capítulos longos dos outros cursos.

As reproduções usaram cópias temporárias dos exercícios e os mecanismos do projeto. Os links apontam para a versão PT quando o problema também ocorre em EN. Os exemplos de transferência, arquivos e rede foram executados com dados de teste. As prioridades abaixo são recomendações editoriais.

## Prioridade alta · corrigir primeiro

### A1 · Parsers aprova um resultado infinito para uma resposta finita

O [comparador numérico](../Resources/parsers/js/shared.js#L37) usa a tolerância relativa até quando um dos valores é infinito. Assim, ambos os lados da comparação viram infinito. O [corretor](../Resources/parsers/js/harness.js#L47) considera o teste aprovado.

**Reprodução.** Em [Binário](../Resources/parsers/pt/exercises.json#L255), mantive a validação da entrada e troquei apenas o primeiro `return v;` por `return Infinity;`. Passaram **13 de 13 testes nos dois idiomas**, inclusive a entrada `0`.

**Correção e aceite.** Depois dos casos de igualdade exata e de `NaN`, exigir que os dois números sejam finitos antes de aplicar a tolerância. Rejeitar infinito contra zero, infinito de sinal oposto e infinito dentro de listas. Preservar a tolerância de arredondamento para números finitos.

### A2 · Shell substitui arquivos existentes sem aviso

Em uma pasta temporária, [Trocar a extensão](../Resources/shell/pt/exercises/troca-extensao/solution.sh#L9) substituiu o conteúdo de `a.md` pelo de `a.txt` e renomeou o diretório `pasta.txt` para `pasta.md`. [De .jpeg para .jpg](../Resources/shell/pt/exercises/renomear-recursivo/solution.sh#L3) substituiu `a.jpg` por `a.jpeg`. Ambos terminaram com código 0.

**Risco.** O laboratório usa arquivos temporários. A perda de conteúdo passa a ser relevante quando o aluno reutiliza o gabarito em uma pasta própria. Os enunciados deixam a política de colisão em aberto.

**Correção e aceite.** Especificar que apenas arquivos regulares devem mudar e que um destino existente deve ser preservado. Testar origem e destino com conteúdos distintos, um diretório com a extensão procurada e uma falha de movimentação. Só anunciar sucesso depois de confirmar a troca.

### A3 · A resposta a HEAD contém o mesmo corpo de GET

A [leitura](../Resources/tcp/pt/http/readings/http-respostas.md#L29) explica corretamente a [regra de HEAD na RFC 9110](https://www.rfc-editor.org/rfc/rfc9110.html#section-9.3.2). O [servidor da rede de bolso](../Resources/tcp/js/net.ts#L219) escreve o corpo mesmo assim. No cenário `http-custom`, enviei `HEAD / HTTP/1.1` com `Host: web` e repeti com `GET`. Nos dois métodos recebi 200 e **226 bytes de corpo em PT, 231 em EN**.

**Correção e aceite.** Em HEAD, manter os cabeçalhos aplicáveis e enviar zero bytes de corpo. Informar o método ao [leitor da resposta](../Sources/TCPUI/HTTPLab.swift#L83) para que um [Content-Length legítimo](../Sources/TCPCore/HTTPMessage.swift#L143) não gere o aviso de corpo incompleto. Testar a página inicial, um recurso inexistente e a rota de streaming.

### A4 · Go ensina uma regra incompleta sobre canais fechados

O [capítulo de canais](../Resources/go/pt/chapters/canais.md#L86) diz que, após o fechamento, a leitura devolve zero imediatamente. O exemplo logo abaixo imprime primeiro `7 true` e só depois `0 false`. É a diferença entre um canal fechado com dados pendentes e um canal fechado já vazio, conforme a [especificação de Go](https://go.dev/ref/spec#Receive_operator).

**Texto sugerido.** “Depois de fechar o canal, ainda é possível receber os valores que ficaram no buffer. Quando ele esvazia, cada leitura devolve o valor zero do tipo e `ok == false`.” Manter o exemplo e pedir ao aluno que preveja as duas linhas. Também convém qualificar a [regra sobre deadlock](../Resources/go/pt/chapters/canais.md#L64). No próprio exemplo de um único envio antes da leitura, capacidade 1 já basta para o programa terminar.

### A5 · Go aceita a soma sem concorrência

[Somar em duas metades](../Resources/go/pt/exercises/soma-paralela/exercise.json#L5) pede duas goroutines e um canal. Substituir o corpo incompleto por `return somar(v)` em PT ou `return sum(v)` em EN passou nos [três testes](../Resources/go/pt/exercises/soma-paralela/main_test.go#L6). Todos conferem o total.

**Correção e aceite.** Tornar a função de soma parcial substituível pelo teste. Verificar que as duas metades começaram antes de liberar os resultados, com prazo para encerrar uma implementação sequencial. Para avaliar o uso do canal, pedir uma interface que o exponha ou distinguir no feedback os requisitos revisados pelo aluno. Incluir a versão sequencial no conjunto de respostas erradas.

### A6 · Rust aceita um Future que nunca notifica o executor

O [enunciado](../Resources/rust/pt/exercises/executar-futuro/exercise.json#L5) exige `wake_by_ref()`. Removendo só essa chamada, os [dois testes](../Resources/rust/pt/exercises/executar-futuro/tests.rs#L3) passaram em PT e EN. O [laço de referência](../Resources/rust/pt/exercises/executar-futuro/solution.rs#L24) usa `Waker::noop()` e consulta o futuro de novo sem aguardar a notificação.

**Correção e aceite.** Testar `poll` diretamente com um waker que conte notificações. Exigir a notificação a cada espera prevista pelo enunciado e reprovar a versão sem ela. Identificar o [executor do capítulo](../Resources/rust/pt/chapters/async-tokio.md#L25) como demonstração de consulta repetida. A [documentação de Future](https://doc.rust-lang.org/std/future/trait.Future.html#tymethod.poll) explica por que um executor deve aguardar o aviso.

## Prioridade média · alinhar enunciado, exemplo e gabarito

### SQL

**M1 · Ordenação ignorada em “O shard de São Paulo”.** O [exercício c17-e16](../tools/sql/sources/guide.html#L15107) pede percentual decrescente. A solução termina em `GROUP BY c.uf` e o conteúdo entregue tem `ordered=false`. O [corretor](../Sources/SQLCore/SQL/Compare.swift#L114) ignora a ordem nesse modo. A distribuição calculada a partir da [base do curso](../Resources/sql/database.json) mostra um empate real entre MG e RS, com 17 pedidos cada. Especificar desempate por UF, acrescentar `ORDER BY pct DESC, uf ASC`, ativar a conferência e testar uma resposta crescente. O [manual do PostgreSQL](https://www.postgresql.org/docs/18/queries-order.html) explica por que a ordem sem classificação explícita é indefinida.

**M2 · Quantidade ou valor nos dois pedidos mais recentes?** Em [ultimos-pedidos](../tools/sql/sources/exercises.mjs), “total de itens” sugere uma contagem. A solução soma quantidade vezes preço unitário. No [caso de teste](../tools/sql/sources/exercises.mjs) com duas unidades de 89,90, o resultado é 179,80. Pedir “valor total dos itens de cada pedido, somando quantidade × preço unitário, ou zero se não houver itens”. Ajustar também o [texto inglês](../tools/sql/translations/en/exercises.json#L1028).

**M3 · A documentação promete reversão de todas as alterações.** Os [textos em português](../README.pt-BR.md#L30) e [inglês](../README.md#L30) dizem que todos os exemplos são desfeitos. Há cinco exemplos com `mode=commit` no [capítulo 28](../tools/sql/sources/guide.html#L25348), de `c28-x27` a `x29`, mais `x33` e `x34`. O [executor](../Sources/SQLCore/SQL/ScriptRunner.swift#L72) também identifica scripts que gerenciam transações. Reutilizar a distinção que a [interface já faz](../Sources/SQLUI/Chapter/ExampleCard.swift#L76). Sugestão para o README — “A maioria dos exemplos é desfeita ao final. Confira o aviso de cada bloco para saber se as alterações ficam no banco do curso.”

### Shell

**M4 · Notas decimais com zero à esquerda.** Em [Situação do aluno](../Resources/shell/pt/exercises/situacao-do-aluno/solution.sh#L4), `070` resultou em recuperação, `0101` passou com código 0 e `08` produziu três diagnósticos aritméticos. A [dica](../Resources/shell/pt/exercises/situacao-do-aluno/exercise.json#L7) aceita sequências de dígitos, mas o [Bash interpreta o zero inicial como octal](https://www.gnu.org/software/bash/manual/bash.pdf#page=114). Validar os dígitos, normalizar em base 10 e conferir a faixa. Esperar aprovação para 070, erro de faixa para 0101 e reprovação sem diagnóstico para 08.

**M5 · O valor de configuração muda durante a substituição.** Em [Trocar um valor](../Resources/shell/pt/exercises/muda-valor/solution.sh#L11), trocar `nome = loja` pelo valor `P&D` gravou `nome = Pnome = lojaD` com código 0. O `&` foi interpretado pelo sed. Tratar a chave e o novo valor como texto literal, explicar os escapes e incluir nos testes `&`, barra invertida, o delimitador `|` e caminhos com `/`.

### Rust

**M6 · O projeto bancário pode debitar antes de falhar.** O [enunciado](../Resources/rust/pt/exercises/proj-banco/exercise.json#L5) pede transferência atômica. Com origem igual a 1 e destino igual a `i64::MAX`, transferir 1 em depuração causou estouro no [crédito](../Resources/rust/pt/exercises/proj-banco/solution.rs#L64). Ao capturar o pânico, a origem estava em zero, o destino intacto e o histórico sem a transferência. Verificar o crédito com `checked_add` antes de modificar as contas. Testar que a falha devolve erro, preserva ambos os saldos e mantém o histórico. Aplicar a mesma validação ao depósito.

**M7 · Fibonacci calcula uma posição além da pedida.** [O laço](../Resources/rust/pt/exercises/fibonacci/solution.rs#L4) calcula F94 para devolver F93 e falhou por estouro em depuração. F93 vale `12_200_160_415_121_876_738` e cabe em `u64`. O [maior teste](../Resources/rust/pt/exercises/fibonacci/tests.rs#L29) usa 90. Documentar a faixa até 93, tratar zero, iterar de 1 até antes de n e devolver o termo atual. Atualizar as dicas e testar 0, 1, 92 e 93.

**M8 · Arredondamento nos empates.** A [solução](../Resources/rust/pt/exercises/porcentagem/solution.rs#L5) retornou 14 e 28 para 29/200 e 57/200. Os percentuais exatos são 14,5 e 28,5. O [enunciado](../Resources/rust/pt/exercises/porcentagem/exercise.json#L5) não define o empate e a dica usa `.round()`. Se a intenção for arredondar metades para cima, explicitar o critério e calcular em inteiros com intermediários `u64`, preservando o caso de total zero. Para manter o foco em conversões, vale mostrar as duas abordagens e explicar a diferença.

**M9 · Uma tarefa válida não sobrevive à exportação.** O [gabarito](../Resources/rust/pt/exercises/proj-tarefas/solution.rs#L19) aceita o título `A\nB` com uma quebra de linha interna. A [exportação](../Resources/rust/pt/exercises/proj-tarefas/solution.rs#L48) cria duas linhas e a reimportação devolve `Err(2)`. Definir se quebras internas são rejeitadas ou normalizadas. Para todo título aceito, testar a ida e volta preservando ID, estado e título normalizado.

**M10 · Dicas em inglês usam nomes ausentes no arquivo inicial.** Em [Parallel processor](../Resources/rust/en/exercises/proj-processador/exercise.json#L7), a dica usa `files` e o [parâmetro](../Resources/rust/en/exercises/proj-processador/starter.rs#L12) é `arquivos`. Em [Heterogeneous rule pipeline](../Resources/rust/en/exercises/despacho-dinamico/exercise.json#L8), a dica usa `amount` e o [parâmetro](../Resources/rust/en/exercises/despacho-dinamico/starter.rs#L16) é `valor`. Copiar as expressões resulta em `E0425`. Alinhar os identificadores do código inicial, das dicas e da solução em EN e compilar os trechos sugeridos no escopo real.

### Go

**M11 · Reunião de duração zero aparece como conflito.** [Sobrepoe](../Resources/go/pt/exercises/intervalo/solution.go#L15) devolveu `true` para `[570,570)` dentro de `[540,600)`. A primeira reunião não ocupa minuto algum. O [enunciado](../Resources/go/pt/exercises/intervalo/exercise.json#L5) não exclui esse caso. Explicitar a precondição de duração positiva ou comparar o maior início com o menor fim. Incluir o intervalo vazio nos dois sentidos.

**M12 · Frete sem else pede uma refatoração diferente da demonstrada.** O [texto e o motivo da restrição](../Resources/go/pt/exercises/frete/exercise.json#L5) pedem um retorno por regra. As dicas e a [solução](../Resources/go/pt/exercises/frete/solution.go#L5) fazem um retorno antecipado, ajustam a tarifa e retornam no fim. Uma instrução coerente seria “Retorne zero imediatamente se o peso não for positivo. Calcule a tarifa e o adicional sem usar else.”

### Parsers

**M13 · A tabela de consulta ensina que o cursor sempre avança.** A [tabela](../Resources/parsers/pt/library-page.json#L39) reúne `next()` e `skipWs()`. No [Scanner](../Resources/parsers/js/scanner.js#L71), o primeiro consome um caractere ou lança erro no fim. O [segundo](../Resources/parsers/js/scanner.js#L112) consome zero ou mais espaços, tabulações e quebras de linha. Separar as linhas e mostrar a posição antes e depois de `skipWs()` em `abc` e em `  abc`. Isso ajuda a prevenir laços que repetem sem avançar.

**M14 · O gabarito de JSON perde uma chave.** [O contrato](../Resources/parsers/pt/exercises.json#L3263) promete resultado equivalente a `JSON.parse`. Para `{"__proto__":1}`, a [solução](../Resources/parsers/pt/exercises.json#L3273) retornou um objeto sem chaves próprias. Criar propriedades de dados próprias e enumeráveis ao ler os pares. Comparar as chaves e os valores com o resultado esperado, inclusive em objetos aninhados.

**M15 · O identificador da minilinguagem tem outra regra.** A [gramática](../Resources/parsers/pt/exercises.json#L5381) remete à [calculadora](../Resources/parsers/pt/exercises.json#L3048), que exige uma letra inicial. Já o código da minilinguagem aceita `let _x=1; print _x;` e produz `["1"]`. Escrever explicitamente a regra da minilinguagem e incluir esse caso em ambas as atividades para deixar clara a diferença.

### TCP/HTTP

**M16 · O texto mistura as regras do exercício e as do protocolo.** A [leitura da linha de pedido](../Resources/tcp/pt/http/checkpoints/requestline/checkpoint.json#L14) dá a entender que `*` seria recusado, mas o [teste](../Resources/tcp/pt/http/checkpoints/requestline/tests.ts#L83) pede `OPTIONS *`. Explicar separadamente que a versão aceita é HTTP/1.1 e que o exercício aceita qualquer alvo não vazio sem espaços. Nos [cabeçalhos](../Resources/tcp/pt/http/checkpoints/headers/checkpoint.json#L6), indicar que tolerar espaços antes do nome é uma simplificação cobrada pelo [teste](../Resources/tcp/pt/http/checkpoints/headers/tests.ts#L35). A [gramática da RFC 9112](https://www.rfc-editor.org/rfc/rfc9112.html#section-5) começa pelo nome do campo.

**M17 · O exemplo de trailer menciona dois cursos sem identificar a referência.** O [texto de Chunked](../Resources/tcp/pt/http/checkpoints/chunked/checkpoint.json#L14) alterna entre SHA-256 e tamanho total. A [simulação local](../Resources/tcp/js/net.ts#L261) envia apenas `X-Content-Length`. Dizer “Na Rede de bolso, o servidor soma os bytes enviados e inclui o total no trailer X-Content-Length”. Se a comparação com outro curso for importante, identificá-lo pelo nome.

## Interface e documentação

| Prioridade | O que o aluno encontra | Ajuste recomendado |
|---|---|---|
| Média · M18 | [Go](../Sources/GoUI/GoCourse.swift#L56), [Rust](../Sources/RustUI/RustCourse.swift#L44) e [Shell](../Sources/ShellUI/ShellCourse.swift#L42) prometem Executar em cada bloco. Por idioma há 10 blocos Go, 9 Rust e 1 Bash marcados com `ignore`. A [barra do bloco](../Sources/CodeUI/CodeBlock.swift#L37) aparece apenas em exemplos executáveis. | Explicar que trechos ilustrativos servem para leitura, que alguns exemplos oferecem Compilar e que as 67 atividades de previsão usam [Responder](../Sources/CodeUI/ExerciseSession.swift#L156). |
| Média · M19 | A [visão geral de Rust](../Sources/RustUI/RustCourse.swift#L37) promete funcionamento integral sem internet. O [Rascunho com Cargo](../Sources/RustCore/RustRunner.swift#L185) só força o modo offline quando não há dependências externas. | Dizer que os exercícios locais funcionam offline com a ferramenta instalada. Projetos Cargo podem precisar de conexão para baixar dependências, como no [exemplo de Serde](../Resources/rust/pt/chapters/arquivos-json.md#L45). |
| Média · M20 | A [biblioteca](../Sources/SQLUI/SQLCourse.swift#L14) conta 34 exercícios de SQL. A [barra interna](../Sources/SQLUI/CourseModel.swift#L187) soma esses 34 a 33 capítulos. As 734 atividades do guia ficam fora dos dois cálculos, embora [gravem o estado de resolução](../Sources/SQLUI/Chapter/GuideExerciseCard.swift#L253). | Identificar o cartão como “Prática · 34 exercícios”, separar o progresso do guia e trocar [“Todos os exercícios resolvidos”](../Sources/SQLUI/OverviewView.swift#L137) por “Você concluiu os 34 exercícios de prática”. |
| Média · M21 | A [confirmação de SQL](../Sources/SQLUI/ContentView.swift#L68) descreve o que será apagado, mas omite que [o arquivo é compartilhado](../Sources/SQLUI/ProgressStore.swift#L80) entre PT e EN. Nos [cursos de programação](../Sources/CodeUI/CourseHost.swift#L98), a mensagem avisa que o outro idioma fica preservado. | Antes da confirmação, mostrar “Isso apaga o progresso de SQL em português e inglês. O banco loja permanece intacto.” |
| Média · M22 | O [README](../README.pt-BR.md#L75) apresenta `-test` como uma forma de executar exercícios sem afetar o progresso. Em [Parsers](../Sources/ParsersUI/ParsersCourse.swift#L30), a abertura usa o [arquivo normal](../Sources/ParsersUI/CourseModel.swift#L154) e [registra a rota](../Sources/ParsersUI/ParsersCourse.swift#L63). | Documentar os cursos compatíveis ou implementar a abertura temporária em Parsers. Testar se o arquivo original permanece idêntico. Constatação por leitura do código, sem alterar progresso pessoal. |
| Baixa · B1 | Os [dois](../README.md#L19) [READMEs](../README.pt-BR.md#L19) dizem que o app abre na biblioteca. Sem rota explícita, o [app recupera o último curso](../Sources/LearnThings/Library.swift#L32). | Explicar a primeira abertura, a retomada e o atalho ⌃⌘0. Incluir uma captura de Go para completar os seis cursos ilustrados. |
| Baixa · B2 | O cartão mostra [Começar ou Continuar](../Sources/LearnThings/LibraryView.swift#L217) conforme o [número de acertos](../Sources/LearnUI/CourseHost.swift#L74). Quem já leu um capítulo ou salvou código sem resolver a primeira atividade ainda vê Começar. [O clique](../Sources/LearnThings/LibraryView.swift#L191) abre o curso e pode restaurar uma tela diferente da atividade indicada. | Considerar leitura e tentativa ao indicar retomada. Distinguir “Retomar última tela” de “Próximo exercício sugerido”. Para um curso concluído, oferecer “Revisar”. |

## Duas oportunidades didáticas

**M23 · Variar a posição da resposta correta.** Nas 142 perguntas de SQL, cada uma com quatro opções, a correta é A uma vez, B em 81, C em 59 e D uma vez. Marcar sempre B rende **57% de acerto**. A distribuição se repete em inglês. A [interface](../Sources/SQLUI/Chapter/QuizCard.swift#L30) mostra a ordem do arquivo e [salva a chave escolhida](../Sources/SQLUI/ProgressStore.swift#L103). Nas previsões de Go, a primeira opção nunca é a correta em 20 perguntas. Em Shell, a última nunca é a correta em 18.

Revisar a distribuição ao publicar o conteúdo. Para manter respostas antigas, separar o identificador salvo da letra exibida, usar uma ordem estável por pergunta nos dois idiomas e verificar se a explicação cita uma letra específica. A concentração é mensurável. Seu efeito sobre o comportamento dos alunos ainda precisaria ser observado.

**M24 · Conectar os capítulos de JSON em Rust e Parsers.** O [exemplo de Rust](../Resources/rust/pt/chapters/arquivos-json.md#L74) mostra alguns escapes e o [exercício](../Resources/rust/pt/exercises/json-escapar/exercise.json#L5) acrescenta tabulação. O [gabarito](../Resources/rust/pt/exercises/json-escapar/solution.rs#L7) atende à lista pedida, mas deixa passar um retorno de carro literal. Para a entrada `A\rB` com esse caractere, um leitor JSON rejeitou a saída nos dois idiomas. A [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259.html#section-7) exige escapar os caracteres de controle de U+0000 a U+001F.

Identificar o exemplo como um subconjunto didático ou completar os escapes. Como atividade de revisão, pedir que o aluno serialize um texto em Rust, passe o resultado ao parser de JSON e confira se recuperou o valor original. Incluir aspas, tabulação, retorno de carro e um caractere acentuado.

## Ordem sugerida para as próximas revisões

1. **Conter os erros reproduzíveis.** Transformar A1 a A6 em casos de regressão. Cada teste deve demonstrar o erro atual e passar após a correção. Reaproveitar os testes de [respostas erradas de Parsers](../Tests/ParsersCoreTests/WrongAnswerTests.swift#L29) e o padrão de [Shell](../Tests/ShellCoreTests/CourseTests.swift#L99).
2. **Revisar as instruções junto com as soluções.** Para cada atividade, conferir se a dica compila no arquivo inicial, se o gabarito satisfaz as regras e se ao menos uma resposta plausível que ignora o conceito é rejeitada. Em SQL, sincronizar as fontes, as traduções e os arquivos gerados.
3. **Testar a experiência de quem retoma o curso.** Fazer uma tentativa sem acerto, mudar o idioma e voltar à biblioteca. Conferir os rótulos, a tela aberta e o que o diálogo de exclusão promete. Usar perfis descartáveis para validar a exclusão.
4. **Preservar a diversidade de atividades.** Manter previsão, implementação, depuração e refatoração. Usar os erros mais frequentes para escolher exemplos de revisão. O material atual já oferece casos suficientes para essa etapa.

## Verificações executadas

- A leitura estrutural cobriu todos os JSON em `Resources` e os índices bilíngues das seis trilhas. No guia SQL, foram contados 1.451 exemplos, 734 exercícios, 142 perguntas e 31 blocos de laboratório por idioma.
- `node tools/sql/i18n.mjs check` confirmou a sincronização das traduções e verificou 687 textos de interface. O comando confere a correspondência entre as versões. A clareza do enunciado ainda depende de revisão editorial.
- Em Node, com Sucrase e os scripts do app, as soluções de referência passaram em 686 de 686 casos de Parsers e 165 de 165 de TCP/HTTP em cada idioma. Os testes adicionais de A1 e A3 expuseram lacunas fora desse conjunto.
- A suíte Swift (`swift test`) passou inteira na revisão `8f95ee8`: 28 testes do SQL com PostgreSQL real, em 306 s, e os demais alvos em uma segunda execução com saída 0 e nenhuma falha. Esse resultado confirma que nenhuma das reproduções acima é coberta pelos testes atuais. A1, A5 e A6 passam justamente porque falta um caso de resposta errada.
- As reproduções isoladas usaram Go, Rust em modo de depuração, Bash do macOS e arquivos temporários. Os achados sobre rótulos e rotas vêm da leitura das condições que selecionam os textos e as telas.
