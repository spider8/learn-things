# Piece table
concept: o texto como uma lista de pedaços de duas strings: uma nunca muda, a outra só cresce
role: o buffer que o editor usa

Uma **piece table** nunca muda o texto que abriu. Ela guarda duas strings: `original`, o arquivo como foi lido, e `added`, tudo o que foi digitado depois, que só cresce no fim. O texto que você vê é uma lista de **pedaços**, cada um apontando para um trecho de uma das duas strings: `{ source, start, length }`.

Abrir `'um dois tres'` dá um pedaço só, o original inteiro. Digitar `' e'` depois de `um` acrescenta `' e'` em `added` e divide aquele pedaço em três: `um` do original, ` e` de `added`, e o resto do original. Apagar nunca tira caracteres de nenhuma das duas strings: só corta os pedaços que tocam o trecho, ficando com o que está fora dele, de um lado ou dos dois. Um pedaço sem nada fora do trecho sai da lista: nenhum pedaço tem tamanho 0.

Escreva `length`, `insert`, `delete` e `slice`. Dois detalhes importam. Um arquivo vazio não tem pedaço nenhum, e uma inserção vazia não muda nada. E digitar várias letras em sequência precisa **aumentar o último pedaço** em vez de fazer um pedaço por tecla: quando a inserção cai no fim de um pedaço de `added` que termina exatamente onde `added` termina, esse pedaço só fica mais longo.

Os testes desenham as duas strings, com os pedaços embaixo.

## Hints
- `length` é a soma dos tamanhos dos pedaços. `slice` percorre os pedaços com a posição corrente, e tira de cada um a parte que cai entre `from` e `to`.
- Em `insert`, percorra os pedaços subtraindo os tamanhos enquanto `at` passar do fim do pedaço atual. Você para com o índice do pedaço e uma posição dentro dele: `0`, o tamanho inteiro, ou algo no meio.
- Uma posição no meio de um pedaço o troca por três: a parte da esquerda, o pedaço novo, a parte da direita. A parte da direita começa em `piece.start + posição`.
- Em `delete`, monte uma lista nova. Um pedaço todo fora do trecho fica como está; um pedaço que atravessa `from` fica com a parte da esquerda, e um que atravessa `to` fica com a parte da direita. Um pedaço pode fazer os dois.

## Reading: Nada é sobrescrito
A piece table vem do Bravo, o editor escrito no Xerox PARC nos anos 1970, e as primeiras versões do Microsoft Word guardavam documentos do mesmo jeito. Em 1998 Charles Crowley mediu as opções em *Data Structures for Text Sequences* e concluiu a favor dela.

Em 2018 o VS Code trocou o array de linhas por uma piece table guardada numa árvore balanceada, para abrir arquivos de centenas de megabytes sem copiá-los: o original pode ficar onde foi lido. Como nada é sobrescrito, desfazer pode custar tão pouco quanto guardar a lista antiga de pedaços.

Isso só vale se um pedaço nunca mudar depois de criado. O jeito mais simples de aumentar o último pedaço é somar no `length` dele, e aí quem guardou a lista de antes vê o pedaço crescer junto: depois de inserir `' e'` e digitar `' mais'`, a lista antiga leria `um e mais dois tres`. Um editor que desfaz pela lista põe um pedaço novo, mais comprido, no lugar do velho. O desfazer deste curso guarda o texto, e por isso as duas formas passam nos testes.

O editor deste curso roda na sua piece table quando você termina esta peça, com o índice das linhas da próxima por cima.

## Rules
- `original` nunca muda; `added` só cresce no fim.
- Um pedaço é `{ source, start, length }` sobre uma das duas strings.
- Uma inserção no meio de um pedaço o divide em três.
- Digitar em sequência aumenta o último pedaço em vez de acrescentar um por tecla.
