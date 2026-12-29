## Quanto tempo uma referência vale

O capítulo *Referências e empréstimos* deixou uma regra: uma referência nunca pode apontar para um valor que já foi descartado. O compilador garante isso comparando quanto tempo cada coisa vive. Esse tempo, do momento em que uma referência é criada até o último uso, é o *lifetime* dela.

Na maior parte do código, o compilador descobre os lifetimes sozinho e você nem os vê. Quando um valor morre antes de uma referência para ele, o erro é o E0597:

```rust,compile_fail,E0597
fn main() {
    let r;
    {
        let x = 5;
        r = &x;
    }
    println!("{r}");
}
```

`x` vive só até o fim do bloco interno, e `r` é usada depois disso. Se o programa rodasse, `r` apontaria para um lugar da pilha que pode já guardar outra coisa.

## Funções que devolvem referências

O caso que pede ajuda sua é o de uma função que recebe referências e devolve uma. Esta devolve o mais longo de dois textos:

```rust,compile_fail,E0106
fn mais_longo(a: &str, b: &str) -> &str {
    if a.len() >= b.len() { a } else { b }
}

fn main() {
    println!("{}", mais_longo("abacaxi", "uva"));
}
```

O compilador não sabe se a referência devolvida vem de `a` ou de `b`; depende do que estiver no texto ao rodar. Sem saber, ele não consegue conferir, em quem chama, se o resultado é usado depois de algum dos dois morrer. A assinatura precisa dizer.

Um lifetime se escreve com um apóstrofo e um nome curto, por costume `'a`, declarado entre `<` e `>` como um genérico:

```rust
fn mais_longo<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.len() >= b.len() { a } else { b }
}

fn main() {
    let fruta = String::from("abacaxi");
    let resultado;
    {
        let outra = String::from("uva");
        resultado = mais_longo(fruta.as_str(), outra.as_str());
        println!("{resultado}");
    }
}
```

A assinatura diz: existe um tempo `'a` em que `a` e `b` valem, e a referência devolvida vale por esse mesmo tempo. Na prática, o resultado vale enquanto **os dois** valerem, o mais curto deles. Usar o resultado depois que um dos textos morreu não compila, mesmo que, neste caso, ele fosse o outro:

```rust,compile_fail,E0597
fn mais_longo<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.len() >= b.len() { a } else { b }
}

fn main() {
    let fruta = String::from("abacaxi");
    let resultado;
    {
        let outra = String::from("uva");
        resultado = mais_longo(fruta.as_str(), outra.as_str());
    }
    println!("{resultado}");
}
```

Anotar um lifetime não muda quanto tempo nada vive. É uma descrição da relação entre as referências, que o compilador usa para conferir as duas pontas: o corpo da função precisa cumprir o que a assinatura diz, e quem chama precisa respeitá-la.

## Ligar só o que é preciso

Se a referência devolvida só pode vir de um dos parâmetros, só ele leva o `'a`. O outro fica livre e pode morrer antes:

```rust,playground
fn antes_de<'a>(texto: &'a str, separador: &str) -> &'a str {
    match texto.find(separador) {
        Some(i) => &texto[..i],
        None => texto,
    }
}

fn main() {
    let linha = String::from("nome=Ana");
    let chave;
    {
        let separador = String::from("=");
        chave = antes_de(&linha, &separador);
    }
    println!("{chave}");
}
```

Ligar tudo ao mesmo `'a` "por garantia" deixaria a função mais restrita que o necessário: com `separador: &'a str`, este `main` não compilaria.

Compare as duas funções lado a lado. Troque a assinatura e mude o `println!` de lugar, e repare até onde vai o `'a`:

```figure lifetime-overlap
`'a` é o trecho em que as referências amarradas valem. O resultado tem de caber nele.
```

## Quando não é preciso escrever

Os primeiros programas deste curso devolveram referências sem nenhum `'a`, como `primeira_palavra(texto: &str) -> &str`. O compilador aplica três regras, chamadas de *elisão*, que cobrem os casos comuns:

1. Cada parâmetro que é referência ganha o seu lifetime.
2. Se há exatamente um lifetime entre os parâmetros, como quando só um deles é referência, a saída ganha esse lifetime.
3. Num método com `&self` ou `&mut self`, a saída ganha o lifetime de `self`.

Se depois das regras a saída continua sem lifetime, é o E0106, e você escreve. Foi o que aconteceu com `mais_longo`: duas referências de entrada, nenhuma regra decide.

```figure elision-rules
As três regras, uma de cada vez.
```

Repare que nenhuma das três olha o corpo da função. Elas são um palpite sobre a assinatura, e o corpo é conferido depois contra o que elas escreveram.

## Structs que guardam referências

Uma struct pode guardar uma referência em vez de um valor próprio, desde que diga por quanto tempo:

```rust
struct Citacao<'a> {
    trecho: &'a str,
}

impl<'a> Citacao<'a> {
    fn primeira_frase(texto: &'a str) -> Citacao<'a> {
        let fim = texto.find('.').map_or(texto.len(), |i| i + 1);
        Citacao { trecho: &texto[..fim] }
    }
}

fn main() {
    let livro = String::from("Era uma vez. Fim.");
    let c = Citacao::primeira_frase(&livro);
    println!("{}", c.trecho);
}
```

`Citacao<'a>` quer dizer que uma citação não pode viver mais que o texto de onde saiu. A citação não copia nada: ela aponta para dentro do `String` do livro.

```memoria
main
  livro: -> a  len 17, cap 17
  c: -> a[0]  trecho, len 12
heap
  a: [E r a · u m a · v e z . · F i m .]
```

Se o livro for descartado antes da citação ser usada, é de novo o E0597. A struct carrega a mesma regra de qualquer referência.

Num método dessa struct, a regra 3 pode escrever menos do que você queria. Este devolve um pedaço do texto:

```rust,compile_fail,E0597
struct Citacao<'a> {
    trecho: &'a str,
}

impl<'a> Citacao<'a> {
    fn inicio(&self) -> &str {
        &self.trecho[..3]
    }
}

fn main() {
    let livro = String::from("Era uma vez. Fim.");
    let inicio;
    {
        let c = Citacao { trecho: &livro };
        inicio = c.inicio();
    }
    println!("{inicio}");
}
```

O livro continua vivo, e mesmo assim não compila. Sem lifetime escrito, a saída ganhou o de `&self`: o resultado ficou preso à citação `c`, que morre no `}`, quando na verdade ele aponta para dentro do livro. Diga de onde ele vem, com `fn inicio(&self) -> &'a str`, e o programa compila. O `'a` é o do texto, e a citação pode ir embora.

## 'static

Um lifetime tem nome reservado: `'static`, o de algo que vale até o fim do programa. Todo texto entre aspas é um `&'static str`, porque os bytes ficam dentro do próprio executável:

```rust
fn saudacao(hora: u32) -> &'static str {
    if hora < 12 { "bom dia" } else { "boa tarde" }
}

fn main() {
    println!("{}", saudacao(9));
}
```

A palavra aparece também como restrição, em `T: 'static`, e ali quer dizer outra coisa. Ela não pede que o valor dure o programa todo: pede que ele **não guarde referência emprestada**, para que quem o recebe possa ficar com ele o tempo que quiser.

```rust,compile_fail,E0597
fn guardar<T: 'static>(_valor: T) {}

fn main() {
    let nome = String::from("Ana");
    guardar(5);
    guardar(nome.clone());
    guardar(&nome);
}
```

O número e o `String` passam, mesmo criados agora e descartados logo depois. A referência `&nome` não, porque ela depende de uma variável do `main`. É a restrição que `thread::spawn` faz ao que uma thread leva consigo, e você a verá no capítulo *Threads e comunicação*.

Quando o compilador sugere `'static` para resolver um erro, desconfie. Quase sempre o problema é uma referência para algo que morre cedo, e a saída é devolver um valor com dono (um `String` em vez de `&str`) ou fazer o valor viver mais, não prometer que ele dura para sempre.

## Resumo

- O lifetime de uma referência é o tempo em que ela é usada; ela não pode durar mais que o valor.
- Uma função que devolve uma referência e recebe mais de uma precisa dizer de qual ela vem: `fn f<'a>(x: &'a str, y: &'a str) -> &'a str`.
- Anotações descrevem relações, não mudam quanto nada vive. Ligue só os parâmetros de onde a saída pode vir.
- Com uma referência de entrada, ou com `&self`, as regras de elisão escrevem o lifetime por você.
- Uma struct com referência leva um lifetime: `struct Citacao<'a>`. Um método que devolve um pedaço do texto, e não da struct, diz `-> &'a str`.
- `'static` é o do texto entre aspas, e `T: 'static` quer dizer "não guarda nada emprestado". Não é conserto para um empréstimo curto.
