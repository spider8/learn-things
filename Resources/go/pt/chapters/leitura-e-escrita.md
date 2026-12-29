## Ler é encher um balde

Um arquivo pode ter 3 bytes ou 30 gigabytes, e os dados de uma conexão de rede chegam aos poucos, quando chegam. Se cada um desses lugares tivesse a sua própria forma de ler, cada programa teria de ser escrito várias vezes. O Go resolve isso com uma interface de um método só:

```go,ignore
type Reader interface {
	Read(p []byte) (n int, err error)
}
```

Quem lê traz o balde: uma slice de bytes com o tamanho que quiser. O `Read` escreve dentro dela e devolve `n`, quantos bytes colocou. Assim a memória usada é a do balde, e não a do arquivo: um balde de 32 KB serve para copiar 30 GB. O `strings.NewReader` transforma um texto num `io.Reader`, e é prático para testar:

```go
r := strings.NewReader("um dois")
b := make([]byte, 3)
for {
	n, err := r.Read(b)
	fmt.Printf("%d %q\n", n, b[:n])
	if err == io.EOF {
		break
	}
}
```

O texto tem 7 bytes e o balde tem 3, então são três leituras com dados, a última só com 1 byte. A quarta não traz nada e devolve `io.EOF`, um erro que significa "acabou" (*end of file*). Ele não é uma falha: é a forma de o `Read` dizer que não há mais o que ler, e todo laço de leitura termina nele.

```figure reader-buffer
O `Read` enche o balde com o que houver, que pode ser menos do que cabe.
```

Repare no pedaço do balde que não foi usado. O `Read` não limpa nada, e o que sobrou da leitura anterior continua lá. Por isso o que vale é sempre `b[:n]`, e nunca `b` inteiro. E um `n` menor que o balde não quer dizer que acabou: pela rede, é comum vir metade agora e metade daqui a pouco. Quando você precisa do balde cheio, `io.ReadFull(r, b)` repete o `Read` até encher.

## Os bytes antes do erro

O contrato do `Read` tem um detalhe que derruba muito código: ele pode devolver dados e erro **na mesma chamada**. Uma fonte tem o direito de entregar os últimos bytes já com `io.EOF`, ou os que conseguiu ler antes de a rede cair. Quem olha o erro primeiro joga esses bytes fora:

```go
type apressada struct{ texto string }

func (a *apressada) Read(p []byte) (int, error) {
	n := copy(p, a.texto)
	a.texto = a.texto[n:]
	if a.texto == "" {
		return n, io.EOF
	}
	return n, nil
}

r := &apressada{"um dois"}
b := make([]byte, 4)
total := 0
for {
	n, err := r.Read(b)
	if err != nil {
		break
	}
	total += n
}
fmt.Println("contei", total, "de 7")
```

A segunda leitura trouxe 3 bytes junto com o `io.EOF`, e o `break` saiu antes da soma. A ordem certa é usar os `n` bytes e só depois olhar o erro. Trocar a linha `total += n` para antes do `if` conserta o programa, e continua valendo para as fontes que devolvem o `io.EOF` sozinho.

Falta separar o fim da falha. Se o erro for `io.EOF`, deu tudo certo; qualquer outro precisa subir para quem chamou. É por isso que o laço completo tem dois `if`:

```go
func Contar(r io.Reader) (int, error) {
	b := make([]byte, 4)
	total := 0
	for {
		n, err := r.Read(b)
		total += n
		if err == io.EOF {
			return total, nil
		}
		if err != nil {
			return total, err
		}
	}
}

fmt.Println(Contar(strings.NewReader("um dois")))
```

Na prática, você raramente escreve esse laço. O `io.ReadAll(r)` lê tudo para a memória, e o `io.Copy(destino, r)` leva de um lado ao outro com um balde de 32 KB, e os dois já tratam o `io.EOF`. Mas é esse contrato que está por baixo deles, e ele aparece no dia em que você implementa um `Read` seu.

## Linha por linha

Muito texto vem em linhas, e o balde não respeita linhas: ele corta onde encheu. Juntar os pedaços à mão é trabalhoso, e o `bufio.Scanner` faz isso. Cada `Scan` anda até a próxima linha e devolve `false` quando não há mais nenhuma; o `Text` dá a linha atual, sem a quebra:

```go
texto := "pão\ncafé\n\nleite"
s := bufio.NewScanner(strings.NewReader(texto))
for s.Scan() {
	fmt.Printf("%q\n", s.Text())
}
if err := s.Err(); err != nil {
	fmt.Println("parou no meio:", err)
}
```

O `Scan` devolve `false` nos dois casos, no fim e na falha, e o laço termina igual. Quem diz a diferença é o `s.Err()`, que devolve `nil` quando foi o fim. Esquecê-lo é o defeito mais comum com o `Scanner`: um arquivo cortado pela metade passa por um arquivo inteiro.

Ele também tem um limite. O `Scanner` guarda a linha inteira num balde que cresce até 64 KB, e uma linha que não cabe ali faz o `Scan` parar com erro:

```go
s := bufio.NewScanner(strings.NewReader(strings.Repeat("a", 70_000)))
fmt.Println(s.Scan(), s.Err())
```

Se as suas linhas podem ser maiores, `s.Buffer(nil, 1_000_000)` antes do primeiro `Scan` aumenta o limite. E `s.Split(bufio.ScanWords)` troca a unidade: em vez de linhas, palavras.

## Arquivos

O `os.Open` abre um arquivo para leitura e devolve um `*os.File`, que é um `io.Reader`. Tudo o que você viu até aqui vale para ele:

```go
os.WriteFile("lista.txt", []byte("pão\ncafé\n"), 0o644)

f, err := os.Open("lista.txt")
if err != nil {
	fmt.Println(err)
	return
}
defer f.Close()

s := bufio.NewScanner(f)
for s.Scan() {
	fmt.Println("-", s.Text())
}
fmt.Println(s.Err())
```

O `0o644` são as permissões do arquivo novo: o dono lê e escreve, os outros só leem. O `defer f.Close()` vem logo depois de conferir o erro, e nessa ordem: se a abertura falhou, não há o que fechar. Cada arquivo aberto ocupa um lugar numa tabela do sistema, que tem limite, e um servidor que esquece de fechar para de conseguir abrir arquivos depois de algumas horas.

Quando o arquivo não existe, o erro embrulha `os.ErrNotExist`, e o `errors.Is` o reconhece:

```go
_, err := os.Open("nao-existe.txt")
fmt.Println(err)
fmt.Println(errors.Is(err, os.ErrNotExist))
```

Para arquivos pequenos, `os.ReadFile` e `os.WriteFile` abrem, leem ou escrevem tudo e fecham numa chamada só. O `os.WriteFile` apaga o que havia antes, e o `os.Create`, que abre para escrita, também.

## Escrever, e o que fica no caminho

O outro lado é o `io.Writer`, que você já viu em interfaces: `Write(p []byte) (n int, err error)`. O contrato dele é mais simples, porque não existe escrita pela metade sem erro: se `n` for menor que `len(p)`, `err` não pode ser `nil`. O `fmt.Fprintf` formata direto para qualquer `Writer`.

Cada `Write` num arquivo é um pedido ao sistema operacional, que custa bem mais do que copiar alguns bytes na memória. Quem escreve mil linhas curtas faz mil pedidos. O `bufio.NewWriter` põe um balde de 4 KB na frente: as escritas enchem o balde, e só o balde cheio vai para o arquivo. O que ele cobra por isso é uma linha a mais no fim:

```go
f, err := os.Create("saida.txt")
if err != nil {
	fmt.Println(err)
	return
}
defer f.Close()

w := bufio.NewWriter(f)
fmt.Fprintln(w, "primeira linha")

antes, _ := os.ReadFile("saida.txt")
fmt.Println("antes do Flush:", len(antes), "bytes")

if err := w.Flush(); err != nil {
	fmt.Println(err)
}
depois, _ := os.ReadFile("saida.txt")
fmt.Println("depois do Flush:", len(depois), "bytes")
```

Sem o `Flush`, o último balde nunca chega ao arquivo, e nada avisa: o `Close` do arquivo não sabe que existe um `bufio.Writer` na frente dele. O erro do `Flush` também conta. É nele que aparece o disco cheio, já que os `Fprintln` de antes só escreveram na memória.

## Structs em JSON

Para mandar uma struct a outro programa, ela precisa virar texto num formato que os dois conheçam. O mais comum é o **JSON**, com pares de chave e valor entre chaves. O pacote `encoding/json` faz a conversão, e o `json.Marshal` devolve os bytes:

```go
type Livro struct {
	Titulo  string
	Paginas int
}

b, err := json.Marshal(Livro{"Duna", 412})
fmt.Println(string(b), err)
```

Cada campo virou uma chave com o nome dele. Só que quem lê o JSON costuma esperar outro nome, em minúsculas e às vezes com `_`. Você não pode escrever o campo em minúscula, porque o `encoding/json` é outro pacote e só enxerga o que é exportado. A saída é a **tag**, aquele texto depois do tipo que o compilador guarda sem usar:

```figure json-fields
Mude cada campo e veja o que o `json.Marshal` escreve.
```

O pacote lê as tags com o programa rodando, por um mecanismo chamado *reflexão*, que permite a um programa perguntar a um valor quais são os seus campos. Por isso o compilador não ajuda aqui: uma tag com o nome errado compila, e só aparece quando o outro lado não acha o campo. O `go vet` pega os erros de escrita, como as aspas que faltam.

A tag aceita opções depois de uma vírgula. A mais usada é `omitempty`, que deixa o campo de fora quando ele está vazio, e o nome `-` o deixa de fora sempre:

```go
type Conta struct {
	Email string `json:"email"`
	Nome  string `json:"nome,omitempty"`
	Senha string `json:"-"`
}

b, _ := json.Marshal(Conta{Email: "ana@exemplo.com", Senha: "segredo"})
fmt.Println(string(b))
```

## JSON que vem de fora

Na volta, o `json.Unmarshal` recebe os bytes e um **ponteiro** para onde guardar. Sem o `&`, ele teria só uma cópia para preencher, e por isso devolve erro. Antes de executar, preveja o que fica em `Paginas`:

```go
type Livro struct {
	Titulo  string `json:"titulo"`
	Paginas int    `json:"paginas"`
}

var l Livro
err := json.Unmarshal([]byte(`{"titulo": "Duna", "editora": "Aleph"}`), &l)
fmt.Printf("%+v %v\n", l, err)

err = json.Unmarshal([]byte(`{"titulo": "Duna", "paginas": "muitas"}`), &l)
fmt.Println(err)
```

A chave `editora`, que a struct não tem, foi ignorada. A chave `paginas`, que faltou, deixou o campo com o valor zero. Nenhum dos dois é erro, e isso é de propósito: assim um programa antigo continua lendo o JSON de um novo, que ganhou campos. Erro mesmo é o texto malformado ou o valor de outro tipo, como na segunda leitura.

O preço é seu: o `encoding/json` confere a forma, e não o sentido. Um livro com zero página pode ser um livro que veio sem o campo. Depois do `Unmarshal`, confira o que o seu programa exige antes de confiar nos dados. Se você precisa distinguir "veio zero" de "não veio", use um ponteiro no campo, `*int`, que fica `nil` quando a chave falta.

## Peça um Reader, não um arquivo

Uma função que recebe o nome de um arquivo só serve para arquivos, e testá-la exige criar um. Se ela recebe um `io.Reader`, serve para um arquivo, uma resposta da rede, um texto na memória ou a saída de outro programa, e o teste vira uma linha:

```go
func Soma(r io.Reader) (int, error) {
	s := bufio.NewScanner(r)
	total := 0
	for s.Scan() {
		n, err := strconv.Atoi(s.Text())
		if err != nil {
			return 0, fmt.Errorf("somando: %w", err)
		}
		total += n
	}
	return total, s.Err()
}

fmt.Println(Soma(strings.NewReader("10\n20\n12")))
fmt.Println(Soma(strings.NewReader("10\nvinte")))
```

A regra que sai daqui: quem abre fecha, e quem processa só pede o método que usa. A `main` abre o arquivo, faz o `defer f.Close()` e passa o `f` adiante. A função que faz a conta nem sabe que existe um arquivo.
