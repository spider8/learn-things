<h1 align="center">Aprenda shell</h1>

<p align="center"><em>shell script com o bash que já vem no seu Mac</em></p>

<p align="center"><a href="README.md">English</a> · <strong>Português</strong></p>

<p align="center">
Um curso de shell script para macOS: capítulos curtos cujos exemplos rodam onde você lê,<br>
guias de grep, sed, awk e das outras ferramentas de texto, e exercícios cujos testes rodam o seu script<br>
com o <code>/bin/bash</code> 3.2 e as ferramentas BSD de <code>/usr/bin</code>, as que todo Mac já tem.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/bash-3.2-4EAA25?logo=gnubash&logoColor=white" alt="bash 3.2">
</p>

Faz parte do [Learn Things](../../../README.pt-BR.md), dez cursos práticos num app de macOS.

![O capítulo Arrays: um exemplo com o botão Executar, a lista de capítulos na barra lateral e as seções e os exercícios do capítulo no painel](../../screenshots/pt-BR/shell.png)

## O que tem dentro

- **11 capítulos** sobre a linguagem, de *Olá, shell* a *Scripts robustos*, passando por variáveis e aspas, argumentos do script, condicionais, laços, funções, expansões, redirecionamento e pipes, processos, sinais e jobs, e arrays.
- **9 guias a fundo**, um por família de ferramentas de texto: `grep`, expressões regulares, `cut`/`paste`/`join`, `sort`/`uniq`, `tr`/`wc`/`head`/`tail`, `sed`, `awk`, `find`/`xargs` e *Receitas*, doze tarefas reais com os arquivos do curso, cada uma um pipeline. Todo guia termina com uma cola.
- **311 exemplos que rodam na página**, 35 deles feitos para falhar ou para imprimir um erro, porque é disso que o parágrafo trata. Quando um bloco termina num pipeline, **Etapas** mostra o que sai depois de cada comando.
- **47 figuras** que você percorre passo a passo ou preenche, em todo capítulo e em todo guia, menos em *Receitas*: como uma linha é cortada em argumentos, o que o `fork` copia, um pipe que enche, o `sed` e o `awk` passando por um arquivo linha a linha.
- **97 exercícios**, de quatro a sete por capítulo e por guia, de quatro tipos: 37 **Escreva**, 23 **Conserte**, 28 **Preveja** e 9 **Refatore**. Os 69 em que você escreve somam 306 testes, e cada um roda o seu script com argumentos, entrada padrão e arquivos próprios.
- **7 arquivos de exemplo** por idioma (o log de um servidor web, o log de um app, notas, um poema, um CSV de vendas, um arquivo de configuração e uma lista de usuários no formato do `passwd`), os mesmos dados nos capítulos, nos exercícios e no Rascunho.
- **26 explicações de erro** para as mensagens que o bash e as ferramentas BSD mais imprimem: `command not found`, `unbound variable`, `bad substitution`, um recurso do bash 4 no bash 3.2, fim de linha do Windows, erros de sintaxe do `sed` e do `awk` e as outras. Cada uma aparece embaixo da mensagem original.
- **Rascunho:** um script só seu, com argumentos, entrada padrão e os arquivos de exemplo, e os avisos do ShellCheck quando ele está instalado.

## Capítulos e guias

Um capítulo é uma coluna estreita de texto com blocos de código no meio. Um bloco com **Executar** vai para o bash numa pasta temporária nova, com os arquivos de exemplo do curso, e a saída, a saída de erro e o código de saída aparecem embaixo dele. **Abrir no Rascunho** copia o bloco para o Rascunho. O painel da direita lista as seções do capítulo e os exercícios dele.

![O guia Receitas com Etapas aberto no primeiro pipeline, que acha os cinco IPs que mais acessam o access.log: o que sai depois de cada comando, do cut ao head -5](../../screenshots/pt-BR/courses/shell/guide.png)

**Etapas** roda o último pipeline do bloco um pedaço de cada vez: o primeiro comando sozinho, depois os dois primeiros, e assim por diante, para você ver os dados mudarem de forma a cada `|`. O botão só aparece quando as etapas do código que roda batem com o código da página.

Os guias foram escritos para as ferramentas como elas são no macOS. Onde a versão BSD difere da GNU, que a maioria dos tutoriais supõe, o guia avisa e mostra o que funciona no Mac: `sed -i ''` e o erro que a forma GNU dá, o `a\` com o texto na linha seguinte, a falta do `head -n -2`, o `\d` que o `grep` aceita e o `sed` lê como um `d` qualquer, o `awk` que conta bytes onde o gawk conta letras. Os capítulos fazem o mesmo com o que o bash 4 tem e o 3.2 não, como `declare -A`, `mapfile` e `${nome,,}`.

## Exercícios

Cada exercício é um arquivo `.sh`. **Testar** (⌘↩) confere a sintaxe com `bash -n` primeiro; um erro de sintaxe para tudo ali, na linha de que o bash reclamou, e nenhum teste roda. Depois, cada teste roda o script numa pasta temporária própria, com os seus argumentos, entrada padrão e arquivos, todos ao mesmo tempo, cada um com um limite de 3 segundos, então um laço sem fim num teste não segura os outros. Um teste pode conferir o que o script imprime, um trecho do que ele escreve na saída de erro, o código de saída, os arquivos que ele deixa na pasta e os que ele devia ter apagado. Um teste que falha mostra o que era esperado e o que saiu.

![O exercício Conserte O ranking da prova final, rodado com o script inicial: um teste que falhou, com a saída esperada e a obtida lado a lado](../../screenshots/pt-BR/courses/shell/exercise.png)

As dicas abrem uma de cada vez. **Mostrar a solução** pergunta antes e mostra o script de referência, que você pode comparar com o seu ou carregar no editor. **Explicar**, ao lado de um teste que falhou ou de um erro de sintaxe, pede ao modelo do próprio Mac que explique o problema em palavras simples.

| | Capítulo | Exercícios |
|---|---|---|
| 1 | Olá, shell | Olá, shell *(escreva)* · Tabela de preços *(escreva)* · Falhe direito *(conserte)* · O que sai? *(preveja)* · Quatro códigos *(preveja)* |
| 2 | Variáveis e aspas | Repita a linha *(escreva)* · Total do pedido *(conserte)* · Média das notas *(escreva)* · Onde o nome termina *(preveja)* · O que o filho vê *(preveja)* |
| 3 | Argumentos do script | Cumprimente todos *(escreva)* · Cópia de segurança *(conserte)* · Lista com título *(escreva)* · Quantos argumentos? *(preveja)* |
| 4 | Condicionais | Arquivo ou pasta? *(conserte)* · Sim ou não *(escreva)* · Situação do aluno *(escreva)* · Texto, número ou padrão *(preveja)* |
| 5 | Laços | Nomes dos usuários *(conserte)* · Valor da configuração *(escreva)* · Conte sem laço *(refatore)* · Quanto vale n? *(preveja)* · O laço que para na primeira *(conserte)* · Uma cabeça com opções *(escreva)* |
| 6 | Funções | O shell de cada usuário *(escreva)* · A tabuada que para cedo *(conserte)* · A mensagem que entrou no total *(conserte)* · O contador que não conta *(preveja)* · De quem é a variável *(preveja)* |
| 7 | Expansões | Um arquivo, três cortes *(preveja)* · Trocar a extensão *(escreva)* · Fotos numeradas *(conserte)* · Só o nome *(refatore)* · Cada um na sua fase *(preveja)* · Arquivos escondidos *(escreva)* |
| 8 | Redirecionamento e pipes | A ordem dos redirecionamentos *(preveja)* · Gerar a configuração *(escreva)* · As queixas que escaparam do log *(conserte)* · Sem o cat *(refatore)* · O código de cada parte *(preveja)* |
| 9 | Processos, sinais e jobs | Dentro e fora *(preveja)* · O código de quem foi morto *(preveja)* · Conferir em paralelo *(escreva)* · O Ctrl-C que não para *(conserte)* |
| 10 | Arrays | Quantos itens? *(preveja)* · Ao contrário *(escreva)* · A coluna pelo nome *(escreva)* · A lista que se partiu *(conserte)* |
| 11 | Scripts robustos | Onde o set -e para *(preveja)* · A região que derruba o script *(conserte)* · Funciona no Linux, quebra no Mac *(conserte)* · A soma da coluna *(escreva)* · Um TERM no meio do caminho *(preveja)* · Ordenar sem perder o arquivo *(conserte)* · Um de cada vez *(escreva)* |
| Guia 1 | grep: buscar linhas | Acessos de um IP *(escreva)* · Tem ERROR no log? *(conserte)* · Antes da queda *(escreva)* · Sem o wc *(refatore)* · Zero, mas com qual código? *(preveja)* |
| Guia 2 | Expressões regulares | Datas no texto *(escreva)* · E-mails no texto *(escreva)* · IPs no texto *(conserte)* · Até qual aspa? *(preveja)* · O asterisco casa com nada *(preveja)* |
| Guia 3 | cut, paste e colunas | Três espaços *(preveja)* · Logins numa linha *(escreva)* · A extensão do arquivo *(conserte)* · Média com nome *(escreva)* |
| Guia 4 | sort e uniq: ordenar e contar | Sem o uniq *(refatore)* · As páginas mais pedidas *(escreva)* · O ranking da prova final *(conserte)* · Só numa região *(escreva)* · uniq sem sort *(preveja)* |
| Guia 5 | tr, wc, head e tail | Quantas linhas? *(preveja)* · Quantos registros? *(conserte)* · Linhas do meio *(escreva)* · A faixa que passa do fim *(preveja)* · Minúsculas sem o cat *(refatore)* |
| Guia 6 | sed: editar o fluxo | p sem -n *(preveja)* · Trocar um valor da configuração *(escreva)* · Datas no formato brasileiro *(escreva)* · O bloco do banco, sem laço *(refatore)* |
| Guia 7 | awk: colunas e contas | Mudar um campo *(preveja)* · Ações por usuário *(escreva)* · A região do argumento *(conserte)* · O total sem laço *(refatore)* |
| Guia 8 | find e xargs: arquivos em lote | xargs de dois em dois *(preveja)* · Apagar os temporários *(conserte)* · Arquivos por extensão *(escreva)* · Sem contar a lixeira *(escreva)* · De .jpeg para .jpg *(escreva)* |
| Guia 9 | Receitas | Relatório por produto *(escreva)* · O relatório errado *(conserte)* · O pedido mais lento de cada usuário *(escreva)* · Do log para CSV, sem laço *(refatore)* · Logins por shell *(escreva)* |

Num exercício **Preveja**, o script é só para ler, e você escolhe uma de quatro respostas. **Responder** mostra se você acertou, por quê, e o que o bash fez quando rodou o script de verdade. As previsões voltam na revisão do dia e se respondem ali mesmo, com as teclas 1 a 4.

![O exercício Preveja A ordem dos redirecionamentos, respondido errado: a resposta certa, a explicação e o que o bash imprimiu](../../screenshots/pt-BR/courses/shell/predict.png)

Num exercício **Refatore**, o script já funciona e precisa continuar funcionando sem uma certa palavra, como `cat`, `wc`, `uniq` ou um laço `while`. A palavra só conta fora de comentários, de textos entre aspas e de here documents; quando ela aparece, o script nem roda, e cada linha que a usa vem listada com o motivo e um botão que leva até ela.

![O exercício Refatore Sem o wc, recusado: a linha que ainda usa o wc e por que o grep -c basta](../../screenshots/pt-BR/courses/shell/refactor.png)

## Rascunho

![O Rascunho rodando o exemplo Olá, mundo, com a saída embaixo do editor e o painel com os exemplos e os arquivos da pasta](../../screenshots/pt-BR/courses/shell/playground.png)

O Rascunho roda um script com os argumentos e a entrada padrão que você digitar. Ele roda numa pasta temporária nova, com os arquivos de exemplo, que também é o `HOME` e é apagada no fim: um `rm` num nome simples ou em `~/…` fica nela. **A pasta não é uma cerca:** o script roda com as suas permissões, e um caminho completo (`/Users/…`) ou um `..` alcança os seus arquivos de verdade. O `bash -n` confere a sintaxe antes, e o script é interrompido depois de 5 segundos. Seis exemplos ficam a um clique no painel, de *Olá, mundo* a *A variável sem aspas*. Script, entrada e argumentos ficam salvos entre uma abertura e outra.

O ShellCheck é opcional. O app procura por ele em `/opt/homebrew/bin`, `/usr/local/bin` e `/opt/local/bin`, porque um app aberto pelo Finder não herda o `PATH` do Terminal; quando o encontra, os avisos dele aparecem ao lado das linhas que apontam, com um link para a wiki do ShellCheck. Sem ele, o curso funciona igual, o Rascunho mostra só os erros do próprio bash, e a Visão geral diz que o ShellCheck não foi encontrado e como instalar (`brew install shellcheck`). Os exercícios nunca usam o ShellCheck.

Todo script, no Rascunho, nos exemplos e nos testes, recebe um ambiente montado do zero: `PATH=/usr/bin:/bin:/usr/sbin:/sbin`, `LANG=en_US.UTF-8` e a pasta da rodada como `HOME` e `TMPDIR`. Nada do Homebrew entra no `PATH`, então um script que depende de ferramentas GNU no seu Terminal pode se comportar diferente aqui, como se comportaria em outro Mac.

## Como é conferido

Os testes do Learn Things conferem, em inglês e em português, que:

- a solução de referência de cada um dos 69 exercícios com testes passa em todos, e não escreve nada na saída de erro onde o teste não espera nada ali;
- cada script inicial falha: um **Conserte** pode nem passar pela sintaxe, e então o primeiro erro dele tem explicação; um **Refatore** é recusado pela palavra proibida e passa nos testes quando essa checagem está desligada;
- 225 respostas erradas plausíveis por idioma, espalhadas pelos 69 exercícios, falham em pelo menos um teste ou são recusadas, com os mesmos nomes de arquivo nos dois idiomas;
- a resposta certa de cada uma das 28 previsões é o que o bash imprime para aquele script, e a posição da resposta certa varia;
- cada um dos 311 exemplos dos capítulos faz o que a linha de abertura diz (código 0 e nada na saída de erro, uma falha, ou o erro citado), e a última etapa de todo pipeline imprime o mesmo que o bloco inteiro;
- as figuras concordam com as ferramentas do Mac: as mesmas linhas e os mesmos padrões passam pela figura e pelo bash, `grep`, `sort`, `sed`, `awk`, `find` e `xargs` do sistema;
- um erro de sintaxe para a rodada na linha certa, erros durante a execução apontam a linha deles, e um script que nunca termina é interrompido junto com todo o grupo de processos;
- os dois idiomas têm os mesmos capítulos, seções, exemplos, exercícios, testes, dicas e explicações de erro, com nomes de arquivo em inglês no curso em inglês e sem palavras que sobraram do outro idioma.

As checagens de paridade e de sobras são as mesmas do Rust e do Go, e os limites de processo, os de todos os cursos de programação. O resto é só do Shell:

```bash
swift test --filter ShellCoreTests
```

## Como é feito

O Shell divide as telas com o Rust e o Go: o leitor de capítulos, o editor e o painel de testes dos exercícios, o Rascunho e o modelo do curso ficam no [`CodeUI`](../../../Sources/CodeUI), e quem roda os processos, cada script no seu próprio grupo de processos, com limite de tempo e de saída, fica no [`CodeCore`](../../../Sources/CodeCore). O que é do bash fica no [`ShellCore`](../../../Sources/ShellCore): a ferramenta e o ambiente dela, quem roda exemplos, testes e etapas, quem divide o pipeline, a leitura das mensagens do bash e do ShellCheck, o glossário de erros e o realce. O [`ShellUI`](../../../Sources/ShellUI) guarda os textos do curso, o Rascunho dele e as figuras. O conteúdo fica em [`Resources/shell`](../../../Resources/shell), uma pasta por idioma com os mesmos ids, e as respostas erradas em [`Tests/ShellCoreTests/WrongAnswers`](../../../Tests/ShellCoreTests/WrongAnswers).
