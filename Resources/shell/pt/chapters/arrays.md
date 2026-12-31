## Uma lista numa variável

Uma variável comum guarda um texto. Um **array** guarda uma lista de textos, cada um na sua posição, e cada item continua inteiro, com espaços e tudo. Você cria a lista entre parênteses e lê um item pelo índice, que começa em zero:

```bash
fruits=(maçã banana "fruta do conde")
echo "primeira: ${fruits[0]}"
echo "terceira: ${fruits[2]}"
echo "quantas: ${#fruits[@]}"
echo "sem índice: $fruits"
```

As chaves são obrigatórias: `$fruits[0]` seria o primeiro item seguido do texto `[0]`. E o nome sozinho, `$fruits`, é só o primeiro item, um engano comum quando um array chega onde se esperava uma variável comum.

## "${a[@]}" e ${a[*]}

Para usar a lista inteira, as duas formas são as mesmas do capítulo de argumentos, e se comportam do mesmo jeito. `"${fruits[@]}"`, com aspas, vira um argumento para cada item, intacto. Sem aspas, os itens passam pela divisão em palavras. `"${fruits[*]}"` junta tudo num texto só:

```bash
fruits=(maçã banana "fruta do conde")
printf '[%s]\n' "${fruits[@]}"
echo ---
printf '[%s]\n' ${fruits[@]}
echo ---
printf '[%s]\n' "${fruits[*]}"
```

O laço sobre um array é, então, o mesmo laço sobre os argumentos:

```bash
fruits=(maçã banana "fruta do conde")
for fruit in "${fruits[@]}"; do
  echo "Gosto de $fruit."
done
```

A semelhança não é coincidência: os argumentos do script são o array que o bash cria sozinho. `list=("$@")` copia os argumentos para um array seu, e a cópia não muda quando você usa `shift` ou `set --`.

## Mudar a lista

`+=( )` acrescenta itens no fim, e `a[i]=value` troca um item. `unset 'a[i]'` apaga um, sem renumerar os outros: os índices de um array do bash podem ter buracos, e `"${!a[@]}"` lista os que existem.

```bash
queue=(ana bruno)
queue+=(carla davi)
queue[1]=BRUNO
echo "${queue[*]} (${#queue[@]})"
unset 'queue[0]'
echo "${queue[*]} (${#queue[@]})"
echo "índices: ${!queue[*]}"
```

As aspas em `unset 'queue[0]'` impedem que o `[0]` seja lido como um glob, caso exista um arquivo chamado `queue0`.

Um pedaço da lista sai com a mesma sintaxe do pedaço de texto do capítulo de expansões, `${a[@]:start:length}`, contando em itens:

```bash
week=(dom seg ter qua qui sex sab)
echo "${week[@]:1:5}"
echo "${week[@]:5}"
echo "último: ${week[${#week[@]}-1]}"
for i in "${!week[@]}"; do
  printf '%s=%s ' "$i" "${week[$i]}"
done
echo
```

Do bash 4.3 em diante, `${week[-1]}` é o último item. No 3.2, um índice negativo dá `bad array subscript`; a conta com `${#week[@]}-1` funciona em todos, desde que a lista não tenha buracos. Depois de um `unset`, use `${week[@]: -1}`, com o espaço antes do `-`: ele pega o último item que existe. Para voltar a ter uma lista sem buracos, refaça o array a partir dos itens: `queue=("${queue[@]}")` renumera tudo a partir do zero.

```figure array-cells
As casas do array a cada comando. Depois de um unset sobra um buraco, e o tamanho já não diz qual é a última casa.
```

## Arrays a partir de um comando

Uma saída de comando vira array de três jeitos, e cada um serve a um caso. Para uma linha só, dividida em campos, o `read -a` guarda cada campo num item; com `IFS=,`, os campos de um CSV:

```bash
IFS=, read -r -a columns < sales.csv
echo "${#columns[@]} colunas: ${columns[*]}"
echo "a quarta é ${columns[3]}"
```

Para várias linhas, um item por linha, o caminho seguro é o `while read` do capítulo de laços, acrescentando cada linha ao array:

```bash
sales=()
while IFS= read -r line; do
  sales+=("$line")
done < <(grep ,Sul, sales.csv)
echo "${#sales[@]} vendas no Sul"
echo "a primeira: ${sales[0]}"
```

O atalho é dividir a saída nas quebras de linha, trocando o `IFS` só durante a atribuição. O `$'\n'`, do capítulo de variáveis, é a quebra de linha escrita como texto. Ele funciona, mas cada linha ainda passa pelo glob: uma linha com `*` vira nomes de arquivo. Use quando você conhece os dados:

```bash
IFS=$'\n'
names=($(cut -d: -f4 users.txt))
IFS=$' \t\n'
echo "${#names[@]} nomes; o terceiro é ${names[2]}"
```

No bash 4, `mapfile -t sales < file` faz o mesmo que o laço numa linha só. No 3.2 do macOS, `mapfile` não existe, e o laço é a forma que funciona nos dois.

## Arquivos com espaço no nome

A lista de arquivos é onde os arrays mais fazem diferença. Guardada num texto, ela não tem como saber onde um nome termina e o outro começa; num array, cada nome é um item:

```bash
mkdir photos && cd photos && touch beach.jpg "summer trip.jpg" hills.jpg
photos=(*.jpg)
echo "${#photos[@]} fotos"
for photo in "${photos[@]}"; do
  echo "[$photo]"
done
```

O mesmo vale para montar os argumentos de um comando aos poucos. Em vez de juntar opções e nomes num texto, junte num array e passe com `"${a[@]}"`:

```bash,erro:No such file or directory
cp grades.txt "old grades.txt"
files="grades.txt old grades.txt"
grep -c ana $files
echo ---
options=(-c -i)
files=(grades.txt "old grades.txt")
grep "${options[@]}" ana "${files[@]}"
```

## Sem arrays associativos

Do bash 4 em diante existem os arrays **associativos**, em que o índice é um texto: `declare -A age` e depois `age[ana]=31`. No bash 3.2 do macOS, `declare -A` dá `invalid option`. Há duas saídas comuns.

Para poucos pares fixos, duas listas na mesma ordem, percorridas pelos índices:

```bash
names=(ana bruno carla)
cities=(Recife Curitiba Manaus)
for i in "${!names[@]}"; do
  echo "${names[$i]} mora em ${cities[$i]}"
done
```

Para chaves e valores que vêm de um arquivo, deixe os dados no arquivo e procure quando precisar. Uma função com um `awk` curto faz o papel de `config[port]`:

```bash
value_of() {
  awk -v key="$1" '$1 == key { print $3 }' server.conf
}
echo "porta: $(value_of port)"
echo "banco: $(value_of database)"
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
