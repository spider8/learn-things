## Três jeitos de imprimir

O pacote `fmt` tem três funções de impressão que você vai usar o tempo todo:

- `fmt.Println` imprime os valores separados por espaço e termina com uma quebra de linha.
- `fmt.Print` imprime os valores sem quebra de linha no fim, e só põe espaço entre dois valores quando nenhum deles é texto.
- `fmt.Printf` recebe um **modelo** e preenche as lacunas com os valores, na ordem.

```go
nome := "Rita"
idade := 32
fmt.Println("nome:", nome, "idade:", idade)
fmt.Print("sem ", "quebra ", "de linha")
fmt.Print("\n")
fmt.Printf("%s tem %d anos\n", nome, idade)
```

Cada `%` no modelo do `Printf` é um **verbo**: diz como o valor correspondente vira texto. O `Printf` não acrescenta quebra de linha: o `\n` no fim do modelo é você quem escreve.

## Os verbos

Os mais comuns:

| Verbo | Mostra | Exemplo |
|---|---|---|
| `%v` | qualquer valor, no formato padrão | `42`, `true`, `[1 2 3]` |
| `%d` | inteiro em decimal | `42` |
| `%f` | número com casas decimais | `3.141593` |
| `%.2f` | com duas casas | `3.14` |
| `%s` | texto | `Rita` |
| `%q` | texto entre aspas, com escapes | `"Rita"` |
| `%t` | `bool` | `true` |
| `%T` | o **tipo** do valor | `float64` |
| `%%` | um sinal de porcento | `%` |

O `%v` funciona com qualquer coisa e é o que o `Println` usa por baixo. O `%T` é ótimo para tirar dúvidas sobre o que o compilador deduziu:

```go
preco := 9.9
quantidade := 3
fmt.Printf("%v é %T e %v é %T\n", preco, preco, quantidade, quantidade)
fmt.Printf("total: %.2f\n", preco*float64(quantidade))
fmt.Printf("%q\n", "com \"aspas\" e\ttab")
fmt.Printf("desconto de 10%%\n")
```

Um número entre o `%` e a letra define a **largura** mínima. O valor é alinhado à direita, e com um `-` na frente, à esquerda. Com isso dá para montar tabelas simples:

```go
fmt.Printf("%-8s|%6s\n", "item", "preço")
fmt.Printf("%-8s|%6.2f\n", "café", 4.5)
fmt.Printf("%-8s|%6.2f\n", "pão", 0.75)
fmt.Printf("%03d\n", 7) // zeros à esquerda
```

## Sprintf monta o texto sem imprimir

Toda função de impressão tem uma irmã com `S` na frente (de *string*), que devolve o texto em vez de escrevê-lo na tela. O `fmt.Sprintf` é como se monta texto formatado em Go:

```go
item := "café"
preco := 4.5
linha := fmt.Sprintf("%s: R$ %.2f", item, preco)
fmt.Println(len(linha), linha)
```

Existe também `fmt.Errorf`, que monta uma mensagem de erro do mesmo jeito. Ela volta no capítulo sobre erros.

## O go vet confere os verbos

O compilador não olha dentro do texto do modelo: para ele, `"%d"` é um texto como outro qualquer. Um verbo trocado compila e, quando roda, imprime uma marcação de erro no meio da saída:

```go,aviso
nome := "Rita"
fmt.Printf("olá, %d\n", nome)
```

O `%!d(string=Rita)` quer dizer: o verbo `%d` recebeu um valor do tipo `string`. É aqui que entra o `go vet`, que conhece os verbos do `fmt` e aponta o problema antes de o programa rodar. Neste app, o aviso aparece no editor. Nos exercícios, o `go test` roda essa parte do `go vet` antes dos testes, e um verbo errado impede os testes de rodar.

## Texto são bytes

Uma `string` em Go é uma sequência de **bytes**, imutável, normalmente com texto em UTF-8. No UTF-8, as letras sem acento ocupam um byte cada, e letras acentuadas, emojis e outros símbolos ocupam de dois a quatro. O `len` conta bytes, e não letras:

```go
fmt.Println(len("Go"))
fmt.Println(len("pão"))
fmt.Println(len("🐹"))
```

Indexar uma `string` com `[i]` também devolve um byte, do tipo `byte` (que é `uint8`). Para texto só com letras sem acento, isso coincide com a letra; para o resto, você pega um pedaço de uma letra:

```go
s := "pão"
fmt.Println(s[0], s[1], s[2])
fmt.Printf("%c %x\n", s[0], s[1])
```

O `p` é o byte 112. O `ã` ocupa dois bytes, `c3` e `a3` em hexadecimal, e nenhum dos dois, sozinho, é uma letra.

## Runas

Para falar de letras, Go tem a **runa**: o tipo `rune`, que é um `int32` com o número Unicode de um caractere. Um literal de runa usa aspas simples:

```go
letra := 'ã'
fmt.Println(letra)
fmt.Printf("%c %T %U\n", letra, letra, letra)
```

Duas formas de contar letras em vez de bytes: converter o texto para uma lista de runas, `[]rune(s)`, ou usar o pacote `unicode/utf8`, que conta sem criar a lista:

```go
s := "ação"
fmt.Println(len(s), len([]rune(s)), utf8.RuneCountInString(s))
```

Uma runa nem sempre é o que o leitor enxerga como um caractere. Alguns emojis são um desenho só na tela, feito de várias runas:

```go
familia := "👨‍👩‍👧"
fmt.Println(len(familia), utf8.RuneCountInString(familia))
```

São três pessoas e dois caracteres invisíveis que as juntam: cinco runas, em 18 bytes. Para texto comum em português, contar runas costuma bastar.

O capítulo sobre laços mostra o `for range` sobre um texto, que anda de runa em runa e é o jeito comum de percorrer letras.

## Juntar e transformar

O `+` junta textos. Como uma `string` é imutável, cada `+` cria um texto novo, o que é perfeitamente bom para poucas partes. Para montar um texto grande aos poucos, dentro de um laço, existe o `strings.Builder`, que vai juntando as partes sem criar um texto novo a cada passo. O pacote `strings` tem as operações do dia a dia:

```go
nome := "  Rita Lee  "
limpo := strings.TrimSpace(nome)
fmt.Println(strings.ToUpper(limpo))
fmt.Println(strings.Contains(limpo, "Lee"), strings.HasPrefix(limpo, "Ri"))
fmt.Println(strings.Repeat("=", 10))
fmt.Println(strings.ReplaceAll("a-b-c", "-", "/"))
```

Para converter entre texto e número, use o pacote `strconv`. O `strconv.Itoa` escreve um número como texto; o caminho de volta, `strconv.Atoi`, pode falhar, e fica para o capítulo de erros. Uma conversão `string(65)` não faz o que parece: ela cria o texto com a runa de número 65, `"A"`, e o `go vet` avisa sobre isso.

```go
n := 42
texto := strconv.Itoa(n)
fmt.Println(texto + "!")
fmt.Println(fmt.Sprint(n) + "?")
```
