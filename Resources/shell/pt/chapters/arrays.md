## Uma lista numa variável

Uma variável comum guarda um texto. Um **array** guarda uma lista de textos, cada um na sua posição, e cada item continua inteiro, com espaços e tudo. Você cria a lista entre parênteses e lê um item pelo índice, que começa em zero:

```bash
frutas=(maçã banana "fruta do conde")
echo "primeira: ${frutas[0]}"
echo "terceira: ${frutas[2]}"
echo "quantas: ${#frutas[@]}"
echo "sem índice: $frutas"
```

As chaves são obrigatórias: `$frutas[0]` seria o primeiro item seguido do texto `[0]`. E o nome sozinho, `$frutas`, é só o primeiro item, um engano comum quando um array chega onde se esperava uma variável comum.

## "${a[@]}" e ${a[*]}

Para usar a lista inteira, as duas formas são as mesmas do capítulo de argumentos, e se comportam do mesmo jeito. `"${frutas[@]}"`, com aspas, vira um argumento para cada item, intacto. Sem aspas, os itens passam pela divisão em palavras. `"${frutas[*]}"` junta tudo num texto só:

```bash
frutas=(maçã banana "fruta do conde")
printf '[%s]\n' "${frutas[@]}"
echo ---
printf '[%s]\n' ${frutas[@]}
echo ---
printf '[%s]\n' "${frutas[*]}"
```

O laço sobre um array é, então, o mesmo laço sobre os argumentos:

```bash
frutas=(maçã banana "fruta do conde")
for fruta in "${frutas[@]}"; do
  echo "Gosto de $fruta."
done
```

A semelhança não é coincidência: os argumentos do script são o array que o bash cria sozinho. `lista=("$@")` copia os argumentos para um array seu, e a cópia não muda quando você usa `shift` ou `set --`.

## Mudar a lista

`+=( )` acrescenta itens no fim, e `a[i]=valor` troca um item. `unset 'a[i]'` apaga um, sem renumerar os outros: os índices de um array do bash podem ter buracos, e `"${!a[@]}"` lista os que existem.

```bash
fila=(ana bruno)
fila+=(carla davi)
fila[1]=BRUNO
echo "${fila[*]} (${#fila[@]})"
unset 'fila[0]'
echo "${fila[*]} (${#fila[@]})"
echo "índices: ${!fila[*]}"
```

As aspas em `unset 'fila[0]'` impedem que o `[0]` seja lido como um glob, caso exista um arquivo chamado `fila0`.

Um pedaço da lista sai com a mesma sintaxe do pedaço de texto do capítulo de expansões, `${a[@]:início:tamanho}`, contando em itens:

```bash
semana=(dom seg ter qua qui sex sab)
echo "${semana[@]:1:5}"
echo "${semana[@]:5}"
echo "último: ${semana[${#semana[@]}-1]}"
for i in "${!semana[@]}"; do
  printf '%s=%s ' "$i" "${semana[$i]}"
done
echo
```

Do bash 4.3 em diante, `${semana[-1]}` é o último item. No 3.2, um índice negativo dá `bad array subscript`; a conta com `${#semana[@]}-1` funciona em todos, desde que a lista não tenha buracos. Depois de um `unset`, use `${semana[@]: -1}`, com o espaço antes do `-`: ele pega o último item que existe. Para voltar a ter uma lista sem buracos, refaça o array a partir dos itens: `fila=("${fila[@]}")` renumera tudo a partir do zero.

```figure array-cells
As casas do array a cada comando. Depois de um unset sobra um buraco, e o tamanho já não diz qual é a última casa.
```

## Arrays a partir de um comando

Uma saída de comando vira array de três jeitos, e cada um serve a um caso. Para uma linha só, dividida em campos, o `read -a` guarda cada campo num item; com `IFS=,`, os campos de um CSV:

```bash
IFS=, read -r -a colunas < vendas.csv
echo "${#colunas[@]} colunas: ${colunas[*]}"
echo "a quarta é ${colunas[3]}"
```

Para várias linhas, um item por linha, o caminho seguro é o `while read` do capítulo de laços, acrescentando cada linha ao array:

```bash
vendas=()
while IFS= read -r linha; do
  vendas+=("$linha")
done < <(grep ,Sul, vendas.csv)
echo "${#vendas[@]} vendas no Sul"
echo "a primeira: ${vendas[0]}"
```

O atalho é dividir a saída nas quebras de linha, trocando o `IFS` só durante a atribuição. O `$'\n'`, do capítulo de variáveis, é a quebra de linha escrita como texto. Ele funciona, mas cada linha ainda passa pelo glob: uma linha com `*` vira nomes de arquivo. Use quando você conhece os dados:

```bash
IFS=$'\n'
nomes=($(cut -d: -f4 usuarios.txt))
IFS=$' \t\n'
echo "${#nomes[@]} nomes; o terceiro é ${nomes[2]}"
```

No bash 4, `mapfile -t vendas < arquivo` faz o mesmo que o laço numa linha só. No 3.2 do macOS, `mapfile` não existe, e o laço é a forma que funciona nos dois.

## Arquivos com espaço no nome

A lista de arquivos é onde os arrays mais fazem diferença. Guardada num texto, ela não tem como saber onde um nome termina e o outro começa; num array, cada nome é um item:

```bash
mkdir fotos && cd fotos && touch praia.jpg "minhas férias.jpg" serra.jpg
fotos=(*.jpg)
echo "${#fotos[@]} fotos"
for foto in "${fotos[@]}"; do
  echo "[$foto]"
done
```

O mesmo vale para montar os argumentos de um comando aos poucos. Em vez de juntar opções e nomes num texto, junte num array e passe com `"${a[@]}"`:

```bash,erro:No such file or directory
cp notas.txt "notas antigas.txt"
arquivos="notas.txt notas antigas.txt"
grep -c ana $arquivos
echo ---
opcoes=(-c -i)
arquivos=(notas.txt "notas antigas.txt")
grep "${opcoes[@]}" ana "${arquivos[@]}"
```

## Sem arrays associativos

Do bash 4 em diante existem os arrays **associativos**, em que o índice é um texto: `declare -A idade` e depois `idade[ana]=31`. No bash 3.2 do macOS, `declare -A` dá `invalid option`. Há duas saídas comuns.

Para poucos pares fixos, duas listas na mesma ordem, percorridas pelos índices:

```bash
nomes=(ana bruno carla)
cidades=(Recife Curitiba Manaus)
for i in "${!nomes[@]}"; do
  echo "${nomes[$i]} mora em ${cidades[$i]}"
done
```

Para chaves e valores que vêm de um arquivo, deixe os dados no arquivo e procure quando precisar. Uma função com um `awk` curto faz o papel de `config[porta]`:

```bash
valor_de() {
  awk -v chave="$1" '$1 == chave { print $3 }' servidor.conf
}
echo "porta: $(valor_de porta)"
echo "banco: $(valor_de banco)"
```

Um último cuidado do bash 3.2: com `set -u`, que o próximo capítulo apresenta, `"${a[@]}"` de um array **vazio** dá `unbound variable` e encerra o script. Do bash 4.4 em diante isso deixou de acontecer. A forma `${a[@]+"${a[@]}"}` funciona nos dois: ela só expande o array quando ele tem algum item.

```bash,falha,erro:unbound variable
set -u
extras=()
echo "quantos: ${#extras[@]}"
echo "com o +: [${extras[@]+"${extras[@]}"}]"
echo "sem o +: [${extras[@]}]"
echo "esta linha não roda"
```
