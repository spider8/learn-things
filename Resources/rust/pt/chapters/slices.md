## Um pedaço de outra coisa

Imagine uma função que acha a primeira palavra de um texto. Com o que vimos até aqui, ela poderia devolver a posição onde a palavra termina:

```rust
fn fim_da_primeira(texto: &String) -> usize {
    for (i, byte) in texto.bytes().enumerate() {
        if byte == b' ' {
            return i;
        }
    }
    texto.len()
}

fn main() {
    let mut frase = String::from("olá mundo");
    let fim = fim_da_primeira(&frase);
    frase.clear();          // esvazia o texto
    println!("{fim}");      // 4, que não quer dizer mais nada
}
```

O número compila e roda, mas não tem ligação nenhuma com o texto. Depois do `clear`, ele continua valendo 4 e aponta para uma palavra que não existe. Quem chamou precisa lembrar de não mexer na frase enquanto usa o número, e o compilador não ajuda.

Uma **slice** resolve isso. Ela é uma referência para um trecho contínuo de outra coisa: alguns bytes de um `String`, alguns itens de um array. Por ser uma referência, as regras do capítulo anterior valem para ela, e o compilador passa a vigiar o trecho.

## Slices de texto

Um trecho de um `String` se escreve com um intervalo entre colchetes, depois de um `&`:

```rust,playground
let frase = String::from("olá mundo");
let mundo = &frase[5..10];
let inicio = &frase[..4];     // do começo até antes do byte 4
let resto = &frase[5..];      // do byte 5 até o fim
let tudo = &frase[..];
println!("{mundo} | {inicio} | {resto} | {tudo}");
```

Repare nos números: `olá` ocupa 4 bytes, porque o `á` ocupa dois, e por isso `mundo` começa no byte 5. Os intervalos de uma slice contam **bytes**, não letras.

```memoria
main
  frase: -> a  len 10, cap 10
  mundo: -> a[5]  do byte 5, len 5
heap
  a: [o l C3 A1 · m u n d o]
```

Cada quadrado do heap é um byte. O `á` ocupa dois, que em hexadecimal são `C3` e `A1`, e o `·` é o espaço.

A slice guarda só duas coisas: onde o trecho começa e quantos bytes ele tem. Ela não é dona de nada. Os bytes continuam no `String`, e quem libera a memória é `frase`.

O tipo de uma slice de texto é `&str`. Com ele, a primeira palavra vira uma função que devolve o próprio trecho:

```rust,compile_fail,E0502
fn primeira_palavra(texto: &String) -> &str {
    for (i, byte) in texto.bytes().enumerate() {
        if byte == b' ' {
            return &texto[..i];
        }
    }
    &texto[..]
}

fn main() {
    let mut frase = String::from("olá mundo");
    let palavra = primeira_palavra(&frase);
    frase.clear();
    println!("{palavra}");
}
```

Agora o mesmo engano não compila. `palavra` empresta a `frase`, e `clear` precisa de um empréstimo mutável enquanto `palavra` ainda vai ser usada: o E0502 do capítulo anterior. O erro que antes aparecia só rodando, com um número sem sentido, virou um erro de compilação.

## Um texto entre aspas é uma &str

Um texto escrito direto no código, como `"olá"`, também é uma `&str`. Os bytes dele ficam dentro do próprio executável, e a variável guarda uma slice que aponta para lá. Por isso ele é imutável: não há `String` dono para alterar.

```rust
let saudacao: &str = "bom dia";
println!("{saudacao} tem {} bytes", saudacao.len());
```

Daí sai uma regra prática para parâmetros: uma função que só lê texto deve pedir `&str`, e não `&String`. Ela passa a aceitar os dois. Um `&String` vira `&str` sozinho quando é passado para quem pede `&str`, porque o compilador sabe converter um no outro. O contrário não acontece.

```rust
fn gritar(texto: &str) -> String {
    texto.to_uppercase()
}

fn main() {
    let nome = String::from("ferris");
    println!("{}", gritar(&nome));       // &String vira &str
    println!("{}", gritar("caranguejo")); // já é &str
    println!("{}", gritar(&nome[..3]));  // uma slice qualquer
}
```

```figure three-strings
Onde ficam os bytes de cada texto, e o que chega a uma função que pede `&str`.
```

A `primeira_palavra` lá de cima melhora com a mesma regra. Trocando o parâmetro por `texto: &str`, o corpo não muda em nada, e ela passa a aceitar também um texto entre aspas e o resultado de outro corte.

Às vezes uma função devolve o texto como veio na maioria dos casos e uma cópia alterada nos outros. Para isso a biblioteca padrão tem o `Cow<str>`, um tipo que é uma `&str` ou um `String`, conforme o que aconteceu; um dos programas do playground mostra um.

## Cortar no meio de uma letra

Como os intervalos contam bytes, dá para pedir um corte que cai no meio de uma letra de dois bytes:

```figure slice-cutter
Arraste o começo e o fim. A slice é um endereço e um tamanho em bytes.
```

Rust não deixa uma `&str` com UTF-8 inválido existir, então o programa entra em pânico:

```rust,should_panic
let ceu = String::from("céu");
let pedaco = &ceu[0..2];   // o é ocupa os bytes 1 e 2
println!("{pedaco}");
```

A mensagem diz exatamente isso: *end byte index 2 is not a char boundary*. Em texto que vem de fora, como o que o usuário digita, não corte por posições fixas. Procure os limites com métodos que entendem letras, como `split_whitespace`, `find` ou `chars`, que aparecem no capítulo *Vec, String e HashMap*.

Pela mesma razão, não existe `texto[0]` para pegar a primeira letra. Uma posição em bytes não diz onde uma letra começa, e o compilador recusa o índice:

```rust,compile_fail,E0277
let nome = String::from("Ágata");
let primeira = nome[0];
println!("{primeira}");
```

O E0277 diz que *the type `str` cannot be indexed by `{integer}`*. Para a primeira letra, `nome.chars().next()`, que vai fazer sentido no capítulo *Enums e match*.

"Letra", aqui, é um jeito de falar. Há três níveis: o byte, que é o que os intervalos contam; o `char`, que é o que o `chars` percorre; e o desenho que a pessoa vê na tela, chamado *grafema*, que pode juntar vários `char`:

```rust
let familia = "👨‍👩‍👧";
let acento = "e\u{301}";     // um e seguido de um acento solto
println!("{} bytes, {} chars: {familia}", familia.len(), familia.chars().count());
println!("{} bytes, {} chars: {acento}", acento.len(), acento.chars().count());
```

A família é um desenho só, feito de 5 `char` e 18 bytes. A biblioteca padrão para no `char`; quem precisa contar ou cortar o que o leitor vê, como um editor de texto, usa o crate `unicode-segmentation`.

## Slices de arrays

Arrays e `Vec` também têm slices, do tipo `&[T]`: `&[i32]` é um trecho de inteiros, venha ele de onde vier.

```rust
fn soma(valores: &[i32]) -> i32 {
    let mut total = 0;
    for v in valores {
        total += v;
    }
    total
}

fn main() {
    let notas = [7, 9, 4, 10, 6];
    println!("todas: {}", soma(&notas));
    println!("do meio: {}", soma(&notas[1..4]));
    let lista = vec![1, 2, 3];
    println!("de um Vec: {}", soma(&lista));
}
```

É o mesmo raciocínio do `&str`: uma função que recebe `&[i32]` aceita um array inteiro, um trecho dele ou um `Vec`, sem copiar nada. O `for v in valores` percorre a slice dando uma referência para cada item, e o `+=` sabe somar um `&i32` a um `i32`.

Um índice fora da slice, aqui também, é pânico, e não leitura de memória alheia. `&notas[3..9]` num array de 5 itens termina com *range end index 9 out of range*.

## Resumo

- Uma slice é uma referência para um trecho contínuo: `&str` para texto, `&[T]` para itens.
- Ela guarda o começo e o tamanho, e empresta de quem é dono dos dados.
- Os intervalos contam bytes, e um corte no meio de uma letra é pânico.
- Texto entre aspas é `&str`. Parâmetros que só leem texto pedem `&str`; os que só leem itens pedem `&[T]`.
