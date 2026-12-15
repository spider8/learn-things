# Explique meu erro

Quando o código não compila ou um teste falha, um botão **Explicar** pede ao modelo de linguagem
do próprio Mac (o framework FoundationModels, o mesmo do Apple Intelligence) uma explicação em
linguagem simples: o que a mensagem quer dizer, onde no código do aluno está a causa e o que olhar
para consertar. A resposta chega aos poucos, no idioma do app (português ou inglês), num cartão
logo abaixo do erro. Nada sai do Mac.

O que motivou: os erros dos seis cursos são escritos para quem já programa. Um `E0382 borrow of
moved value` do Rust, um `42803 grouping_error` do PostgreSQL ou um `ParseError na posição 7` dizem
o que aconteceu, mas não por quê, e o aluno iniciante trava aí. O glossário de erros do Rust, Go e
Shell cobre os casos mais comuns, com texto escrito à mão; a explicação do modelo cobre o resto,
olhando o código de verdade.

## Onde aparece

Só nos exercícios, e só onde a falha é do código do aluno:

| Curso | Erro de compilação | Teste que falhou |
|---|---|---|
| Rust, Go, Shell (`CodeUI/TestPanel`) | a lista de erros que ocupa o painel quando o arquivo não compila (ou o `bash -n` recusa) | o detalhe do teste escolhido, quando falhou ou passou do tempo |
| SQL (`SQLUI/Exercises/TestResultsView`) | o aviso "Erro de sintaxe na linha N" / "Seu código gerou um erro" | o detalhe aberto de um teste que falhou, ao lado de "Abrir no Experimentar" |
| SQL, guia (`GuideVerdictBanner`) | a faixa vermelha de Verificar, quando o motivo é um erro do PostgreSQL | a mesma faixa, quando o resultado não bate |
| Parsers (`TestResultsView`) | a faixa "O código não compila" | o detalhe aberto de um teste que falhou |
| TCP (`TCPUI/TestPanel`) | o aviso "O arquivo não compila" | o detalhe do teste escolhido, quando falhou ou passou do tempo |

Não aparece:
- **Palavra proibida** (Rust, Go, Shell) e **regra proibida** (SQL): o aviso já diz o que fazer.
- **Falha do app** ("O app não conseguiu rodar os testes"): não é erro do aluno, e o modelo
  inventaria uma causa no código.
- **Previsões, Rascunho, exemplos de capítulo, laboratórios e Experimentar**: não têm enunciado
  nem teste, e a explicação ficaria solta. Pode entrar depois (veja "Fora do escopo").
- **Modo revisão**: aparece igual. A revisão é justamente refazer sem a solução, e a explicação
  não a entrega (veja "O que vai no pedido").

## O botão

- Um botão pequeno com o símbolo `sparkles` e o texto **Explicar** / **Explain**, com a dica
  "Explicar este erro com o modelo do Mac" / "Explain this error with the Mac's on-device model".
  Fica junto do "Ir para a linha N" e no estilo dos botões vizinhos. Como ficou em cada tela:
  - Rust, Go e Shell: à direita da frase que abre a lista de erros de compilação; no teste que
    falhou, abaixo do que o teste disse (`.bordered`, `.small`).
  - SQL, prática: link à esquerda do "Ir para a linha" no aviso de erro; no teste aberto, ao lado
    de "Abrir no Experimentar" e "Ir para a linha".
  - SQL, guia: link na faixa vermelha de Verificar, ao lado de "Mostrar o esperado".
  - Parsers: na faixa "O código não compila", antes do "Ir para a linha"; no teste aberto, ao
    lado de "Abrir no Experimentar".
  - TCP: link ao lado do "Ir para a linha" no aviso de compilação; no teste escolhido, entre a
    fita (nos checkpoints que a têm) e a lista de passos.
- Um clique abre o cartão da explicação logo abaixo do erro, dentro do mesmo painel, e começa a
  gerar. Enquanto o cartão está aberto, o botão vira **Ocultar explicação**.
- Sem atalho de teclado nem item de menu nesta versão: o menu Exercício de cada curso chega por
  `focusedSceneValue`, um item novo nos quatro custa mais que o botão vale. Fica em "Fora do
  escopo".
- **Mac que nunca vai ter o modelo** (`deviceNotEligible`: Mac Intel, máquina virtual): o botão
  não aparece. Um botão que só abre "não dá" para sempre é ruído na tela de todo exercício.
- Nos outros casos de indisponível o botão aparece, e o cartão explica por que não dá e o que
  fazer (próxima seção). Quem ligar o Apple Intelligence descobre a função sem reabrir o app.

## Quando o modelo não está disponível

A disponibilidade é lida de `SystemLanguageModel.default.availability` a cada clique (é barato e
muda com o app aberto: o modelo termina de baixar, o aluno liga o Apple Intelligence). O cartão
mostra uma mensagem clara, com ícone `exclamationmark.triangle` em âmbar, e nunca um erro cru:

| Situação | Mensagem (pt) | Ação |
|---|---|---|
| `appleIntelligenceNotEnabled` | O Apple Intelligence está desligado. Ligue em Ajustes do Sistema › Apple Intelligence e Siri para o modelo do Mac explicar erros. | botão "Abrir Ajustes" (abre o painel do Apple Intelligence) e "Tentar de novo" |
| `modelNotReady` | O modelo do Mac ainda está sendo baixado ou preparado. Tente de novo em alguns minutos. | "Tentar de novo" |
| idioma do app sem suporte (`supportsLocale` falso para `pt-BR` ou `en`) | O modelo do Mac não responde em português neste Mac. Troque o idioma do app para inglês para ver a explicação. | nenhuma |
| erro na geração: contexto estourado (`exceededContextWindowSize`) | O erro e o código são longos demais para o modelo do Mac. Tente com um erro de cada vez. | "Tentar de novo" |
| `guardrailViolation` ou `refusal` | O modelo do Mac não quis responder sobre este código. | nenhuma |
| `rateLimited`, `concurrentRequests` | O modelo do Mac está ocupado. Tente de novo em instantes. | "Tentar de novo" |
| `assetsUnavailable` e qualquer outro erro | O modelo do Mac não conseguiu responder agora. | "Tentar de novo" |

Os erros de geração chegam como `LanguageModelSession.GenerationError` no macOS 26 e como
`LanguageModelError` no 27 (o primeiro está obsoleto no SDK do 27); os dois são convertidos no
mesmo `ExplainProblem`. Os textos em inglês seguem o mesmo sentido. A mensagem é guardada como **dado** (o caso do enum),
e o texto é escolhido ao desenhar: trocar o idioma com o cartão aberto troca a mensagem (gotcha
"Idioma não vai num `@State`").

## O que vai no pedido

O pedido tem duas partes, montadas por uma função pura no `LearnCore` (testável sem o modelo):

**Instruções** (fixas por idioma e curso):
- Você é um tutor paciente de um curso de *Rust / Go / shell script / SQL (PostgreSQL) /
  TypeScript* para iniciantes. Responda em português do Brasil (ou em inglês).
- Explique em linguagem simples o que o erro quer dizer e qual é a causa provável **no código do
  aluno**, citando a linha.
- Diga o que olhar ou mudar, mas **não escreva a solução inteira**: no máximo uma linha de código
  de exemplo. O objetivo é o aluno consertar sozinho.
- Até 150 palavras, em Markdown simples (parágrafos, `código` em linha, no máximo uma lista).
- Se não tiver certeza da causa, diga isso em vez de inventar.

**Pedido**, nesta ordem e com estes limites (o modelo do Mac tem 4.096 tokens de contexto, entrada
e saída juntas; o pedido fica em até ~6.000 caracteres, cerca de 2.000 tokens):
1. **O exercício**: título e enunciado sem Markdown, cortado em 800 caracteres.
2. **O código do aluno**, com número de linha (`12 │ …`). Até 120 linhas; se passar, vão 40 linhas
   em volta da linha do erro (ou o começo do arquivo, se o erro não tem linha), com `…` marcando o
   corte.
3. **O que deu errado**, conforme o caso:
   - *Não compilou*: até 3 erros (nível `error`), cada um com código (`E0382`, `42601`), mensagem e
     linha; no Rust/Go/Shell, o `rendered` (o trecho com a marca na coluna), cortado em 1.500
     caracteres no total. Avisos ficam de fora.
   - *Teste falhou*: o nome do teste, o que ele chama (`fn dobro`, `$ bash conta.sh -v`), esperado e
     obtido, a mensagem do teste ou do pânico com a linha, a saída de erro (cortada em 600
     caracteres), e as diferenças de saída/código de saída/arquivos que o painel já mostra. No SQL,
     as primeiras 10 linhas de esperado e obtido, como texto tabular. No TCP, o primeiro passo que
     falhou e o que se esperava dele.
   - *Passou do tempo*: o nome do teste e o limite, com a pista de laço infinito que o curso já dá.

**Fica de fora, de propósito:** a solução de referência (o modelo a entregaria), as dicas (o aluno
escolhe quando vê-las), o código dos testes além do que o painel mostra, e o progresso. A busca ⌘K
segue a mesma regra: nada que vire atalho para a resposta.

Cada curso converte o resultado dele (`SuiteOutcome`/`TestResult` do CodeCore, `TestOutcome` do
SQLCore e do ParsersCore, `TestResult` do TCPCore) num `ErrorReport` comum, no módulo de núcleo do
curso, para os testes alcançarem.

## A resposta

- **Aos poucos**: `LanguageModelSession.streamResponse(to:)`; cada parcial substitui o texto do
  cartão, desenhado com o `MarkdownText` do LearnUI. Enquanto gera, um `ProgressView` pequeno e o
  botão **Parar**.
- **Uma sessão nova a cada pedido**, sem histórico: cada erro é independente, e um histórico
  comeria o contexto.
- **Uma explicação por vez no app.** Pedir outra cancela a anterior.
- O cartão é uma superfície discreta (`card`, como o `Notice`), não vidro, com o título
  "Explicação" e, no rodapé, em cinza: "Gerada pelo modelo do Mac, sem internet. Pode errar:
  confira com a mensagem original." Depois de terminar, **Explicar de novo** gera outra.
- **Quando some**: ao rodar os testes de novo (o erro pode não existir mais), ao trocar de
  exercício, ao trocar o idioma (a explicação foi gerada no outro idioma; o botão volta) e ao
  escolher outro teste na lista (cada teste tem o seu erro). Editar o código **não** apaga: o aluno
  lê a explicação enquanto conserta. Isso vale também para a rodada que a edição dispara sozinha
  ("Rodar ao editar" do Parsers, e a nova rodada depois de uma que já passou em algo nos outros
  cursos): só a rodada que o aluno pede fecha a explicação. Se a rodada automática conserta o
  teste, a explicação some com o erro.
- **Nada é gravado.** A explicação não vai para o progresso, para o diário de estudo nem para o
  disco. Pedir uma explicação não conta como dica nos pontos fracos: é ler melhor o erro, e não
  ver parte da resposta.

## Privacidade

- Só `SystemLanguageModel` (no aparelho). O SDK do macOS 27 tem também o
  `PrivateCloudComputeLanguageModel`, que manda o pedido para servidores da Apple: **não é usado**.
  Um teste lê o código-fonte e falha se esse nome aparecer em `Sources/`.
- Nenhuma chamada de rede, nenhum log com o código do aluno, nada gravado (seção anterior).
- O rodapé do cartão diz "sem internet", e o README conta como a função funciona.

## Testar sem o Apple Intelligence

A VM não tem Apple Intelligence (é `deviceNotEligible`), e o Mac do Anderson não deve abrir o app
para teste. Para ver cada estado na tela:

- Argumento de lançamento **`-explain <estado>`** (campo novo em `LaunchOptions`, com caso em
  `LaunchOptionsTests`): `off` (Apple Intelligence desligado), `not-ready`, `language`,
  `ineligible`, `error` e `fake`. O `fake` responde com um texto fixo do idioma do app, uma
  palavra a cada 40 ms, para ver o cartão sendo preenchido, o Parar e o Explicar de novo.
- Os testes cobrem: a montagem do pedido (instruções no idioma certo e com o nome da linguagem,
  enunciado e código cortados nos limites, janela em volta da linha do erro, até 3 erros, sem
  solução nem dicas, teste que falhou com esperado/obtido), a conversão do resultado de cada curso
  em `ErrorReport`, o mapa de disponibilidade e de erros para as mensagens nos dois idiomas, e o
  fluxo do modelo da explicação com um modelo falso (parciais chegam em ordem, Parar cancela,
  um segundo pedido cancela o primeiro, indisponível não chama o modelo).
- **O caminho real, com o modelo do Mac respondendo, não tem como ser visto na VM**: só os testes
  e, se o Anderson quiser, um clique dele no Mac dele.

## Onde fica o código

- `LearnCore/ErrorExplanation.swift`: `ErrorReport` (curso, exercício, enunciado, código, falha),
  `ExplainPrompt` (instruções e pedido), `ExplainAvailability` e `ExplainProblem` com os textos.
- `LearnCore/ErrorExplainer.swift`: o modelo `@Observable` (gerando, pronto, parado, problema;
  texto parcial; parar) e o protocolo `ExplanationModel`, com a implementação do FoundationModels
  e a roteirizada do `-explain`.
- `LearnUI/ExplainViews.swift`: `ExplainButton` e `ExplanationCard`.
- O `ErrorExplainer` é criado uma vez pelo app e posto no ambiente, como o idioma.
- Em cada curso: a conversão para `ErrorReport` no módulo de núcleo (`CodeCore/ErrorReport+Code`,
  `SQLCore/SQL/ErrorReport+SQL`, `ParsersCore/ErrorReport+Parsers`, `TCPCore/ErrorReport+TCP`), e o
  botão e o cartão nas telas da tabela de "Onde aparece". A sessão de cada exercício dá o
  `explainScope` (curso, exercício e número da rodada pedida), aplicado com `.explainScope` na tela
  do exercício.

## Fases

1. **Núcleo e cursos de programação:** `ErrorReport`, `ExplainPrompt`, `ErrorExplainer`, o
   `-explain`, `ExplainButton` e `ExplanationCard`; Rust, Go e Shell (erro de compilação e teste
   que falhou). Testes do pedido, da disponibilidade e do fluxo. Na VM: os estados `fake`, `off`,
   `not-ready`, `language` e `ineligible` (sem botão) num exercício de cada curso; escuro e claro,
   padrão e mínimo, en e pt.
2. **SQL e Parsers:** exercícios da prática, guia do SQL e Parsers, com as conversões e os testes
   delas. Na VM, com o PostgreSQL no ar: erro de sintaxe, erro de execução e resultado que não bate
   no SQL; não compila e teste rejeitado no Parsers.
3. **TCP e fechamento:** checkpoints do TCP e do HTTP; README nos dois idiomas, `gotchas.md`,
   `PLANO.md` e a nota da skill.

## Fora do escopo

- Explicar no Rascunho, nos exemplos dos capítulos, nas previsões e nos laboratórios.
- Item de menu e atalho de teclado.
- Conversar com o modelo (perguntar de novo sobre a mesma explicação).
- Guardar explicações, ou contar o pedido no diário de estudo.
- Usar o Private Cloud Compute ou qualquer modelo fora do Mac.
- Escolher o modelo de outro fornecedor quando o da Apple não existe.

## Decisões

Aprovadas como recomendadas, em 14 de dezembro de 2026.

1. **Onde fica o botão?** Recomendo ao lado de cada erro, junto do "Ir para a linha", e a
   explicação num cartão logo abaixo, no mesmo painel. No painel da direita (inspector) ela
   ficaria longe do erro e escondida quando o painel está fechado.
2. **Mac sem o modelo (`deviceNotEligible`): esconder o botão?** Recomendo esconder. Nos outros
   casos de indisponível, mostrar e explicar no cartão.
3. **Mandar a solução de referência para o modelo dar uma explicação melhor?** Recomendo que não:
   o modelo pequeno a copiaria na resposta. Só enunciado, código do aluno e o erro.
4. **Pedir uma explicação conta como dica no diário (pontos fracos)?** Recomendo que não.
5. **A explicação some ao editar o código?** Recomendo que não; some ao rodar de novo, ao trocar
   de teste, de exercício ou de idioma.
6. **SQL do guia (Verificar) entra junto?** Recomendo que sim, na fase 2: é o mesmo aluno
   travado no mesmo tipo de erro.
