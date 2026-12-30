# Revisão completa dos dez cursos (dezembro de 2026)

Entre a versão 0.6.0, de 23 de dezembro, e o fim do mês, os dez cursos foram revistos inteiros: o texto,
os desenhos, os exercícios e as telas. Este documento diz como isso foi feito, o que mudou, o que ficou
sem prova e o que falta decidir. O que o aluno percebe está no `CHANGELOG.md`, e as regras que saíram dos
defeitos, no `gotchas.md` e em `docs/gotchas/`.

## Como foi feita

1. **Leitura.** Cada curso foi lido do começo ao fim, com três perguntas: isto é verdade, isto explica o
   porquê, e isto se entende sem um desenho? As afirmações foram conferidas nas ferramentas de verdade
   (rustc, go, o bash do sistema, PostgreSQL 18, sqlite3, Vim, WebKit, Bison), e não de memória.
2. **Correção.** Cada curso ganhou figuras que andam passo a passo, os capítulos que faltavam e exercícios
   para o que só era explicado. Os valores das figuras saem do motor do curso ou de uma ferramenta de
   verdade, e há testes que comparam os dois.
3. **Uso.** O app foi percorrido tela por tela, como um aluno o usaria, respondendo os exercícios errado e
   depois certo. Os achados foram corrigidos e conferidos de novo no app, em até quatro rodadas. Foram
   mais de 460 achados. Uma última rodada ainda estava em andamento quando este texto foi escrito, em 30
   de dezembro, e o que ela achar não está aqui.
4. **Defeitos de propósito.** Em Parsers, Projeção 3D, TCP, HTTP e Go, as soluções oficiais foram
   estragadas de umas 30 mil maneiras. Cada versão que dava resultado errado e passava virou um caso de
   teste. No SQL, o mesmo foi feito trocando pedaços das soluções: foram 1.072 respostas só nos capítulos 1
   a 11.
   Em Shell, Rust, Banco de dados, Editor e Navegador foram mais 22 mil versões, e 548 das que passavam
   agora são recusadas.

## O que mudou por curso

Os números são os de hoje; entre parênteses, os da 0.6.0.

| Curso | Capítulos ou leituras | Exercícios ou peças | Figuras nativas | O que mais mudou |
|---|---|---|---|---|
| Rust | 27 (25) | 141 (121) | 50 (0) | `Traits na prática` e `unsafe` são capítulos novos; 75 erros explicados (31) |
| Go | 21 (17) | 115 (76) | 56 (0) | leitura e escrita, concorrência, iteradores e runtime; 108 erros explicados (51) |
| Shell | 20 (19) | 97 (76) | 47 (0) | capítulo de processos; o teste só cobra o código de saída que o enunciado pede |
| SQL | 33 (33) | 755 no guia (734) e 34 de prática | 149 (1) | os comandos de transação do script valem; constraint, índice e permissão se corrigem pelo efeito |
| Parsers | 17 (15) | 32 (25), com 1.113 testes (720) | 42 (19) | o lexer e o autômato LR; exercícios de tabelas e autômatos |
| TCP e HTTP | 14 (10) | 13 peças (12) e 3 opcionais | 45 (16) | congestionamento, cache, TLS e o caminho até a internet; a peça da conexão persistente |
| Banco de dados | 15 (13) | 19 peças e 7 desafios (5) | 67 (42) | cache de páginas e transações; três afirmações falsas sobre consultas e quedas |
| Editor de texto | 11 (8) | 16 peças, com 141 testes (132) | 48 (23) | piece tree, pintura da tela e como se anda no texto; desafio final de 10 etapas (6) |
| Navegador | 12 (8) | 12 peças | 31 (5) | tokenizador, folha de estilo, o custo de uma mudança e o endereço |
| Projeção 3D | 17 (14) | 13 peças, com 123 testes (103) | 44 (21) | rotação, z-buffer e a quarta coordenada; a Visão geral que os outros cursos já tinham |

São 579 figuras nativas (eram 127) e 1.900 testes em Swift (eram 1.137).

No que é comum aos dez cursos:

- **O lugar da leitura.** Mudar a letra, a largura ou o idioma mantém a linha que estava no alto da tela.
- **Texto grande.** Há testes que abrem as telas de cada curso na menor janela, de 100% a 200%, e que
  procuram controles que cobrem outros. Antes, só as figuras eram medidas, uma a uma.
- **O começo do curso.** A Visão geral leva à primeira leitura não lida, e não direto ao exercício.
- **Atalhos.** ⌘[ e ⌘] andam pela barra lateral em todos os cursos, com os capítulos no meio.

## O que ficou de fora ou sem prova

- **VoiceOver.** O que as figuras dizem foi conferido pela árvore de acessibilidade, num teste. O leitor de
  tela não foi usado de ponta a ponta.
- **Serde e Tokio.** Os exemplos dos dois precisam baixar crates e nunca foram compilados aqui. O capítulo
  diz por que eles não têm o botão Executar e como rodá-los no Rascunho, com internet.
- **Modo Vim.** 16 comandos da lista de casos do Editor ainda divergem do Vim. Estão em `docs/modo-vim.md`.
- **Capítulo 17 do SQL.** O app parou duas vezes ali. Não se repetiu, e a causa não foi achada. Depois, com
  o capítulo inteiro montado, foram medidas 1.281 interações num idioma e 1.417 no outro: a mais lenta
  levou 0,39 s e 0,53 s.
- **Barra lateral.** Numa sessão longa, ela deixou de responder a parte dos cliques até o app ser reaberto.
  Aconteceu uma vez, e três tentativas de repetir não conseguiram.
- **SQL.** O arquivo que um `COPY … TO` escreve fica no disco, as sequências avançam mesmo com o script
  desfeito, e um advisory lock de sessão pego no Editor pode fazer um exercício esperar.
- **Desafios do Banco de dados.** Os que rodam por muito tempo não têm um botão de parar; o Banco de bolso
  tem.
- **Rolagem.** No segundo seguinte a uma mudança de largura, a página pode puxar de volta quem gira a roda
  do mouse. A última rodada também viu a página pular e voltar a cada ⌘+ ou ⌘−.

## O que fica para o dono do projeto decidir

1. **Cercar o Rascunho do Shell.** A pasta e o `HOME` são temporários, mas `rm` com um caminho completo, ou
   com `..`, alcança arquivos de verdade. O texto agora diz isso. Fechar de fato pede uma sandbox, que
   também tiraria do aluno parte do que ele pode experimentar.
2. **As 16 diferenças do Vim.** Corrigir todas ou aceitar as raras, como `d3wG5.gg.`.
3. **As capturas de tela.** Várias do README e das páginas dos cursos mostram telas de antes da revisão.
