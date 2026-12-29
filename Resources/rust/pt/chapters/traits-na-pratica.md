## De quem é a implementação

No capítulo anterior, um `Ponto` ganhou um `Display`. O passo seguinte de muita gente é dar um a uma lista, e ele bate numa parede:

```rust,compile_fail,E0117
use std::fmt;

impl fmt::Display for Vec<i32> {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{} números", self.len())
    }
}

fn main() {}
```

O E0117 é a **regra do órfão**: para escrever `impl Trait for Tipo`, a trait ou o tipo tem de ser do seu crate. `Display` e `Vec` são os dois da biblioteca padrão, e a implementação ficaria sem dono, órfã.

```figure orphan-rule
Toque numa casa: só a de duas coisas de fora é recusada.
```

A saída é o newtype do capítulo *Structs e métodos*. Uma struct de um campo só, em volta do tipo de fora, é um tipo seu:

```rust
use std::fmt;

struct Lista(Vec<i32>);

impl fmt::Display for Lista {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        for (i, numero) in self.0.iter().enumerate() {
            if i > 0 {
                write!(f, ", ")?;
            }
            write!(f, "{numero}")?;
        }
        Ok(())
    }
}

fn main() {
    println!("{}", Lista(vec![7, 9, 4]));
}
```

O embrulho não ocupa memória a mais. O preço é outro: `Lista` não tem os métodos do `Vec`, e quem precisa deles vai pelo campo, `self.0`.

## Tipos associados

A trait `Iterator`, a de tudo o que um `for` percorre, tem uma linha que ainda não apareceu:

```rust
struct Contagem {
    resta: u32,
}

impl Iterator for Contagem {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        if self.resta == 0 {
            return None;
        }
        self.resta -= 1;
        Some(self.resta + 1)
    }
}

fn main() {
    let contagem = Contagem { resta: 3 };
    for n in contagem {
        print!("{n} ");   // 3 2 1
    }
    println!();
}
```

`type Item` é um **tipo associado**: a trait deixa um tipo em aberto, e cada implementação o preenche. Parece com um genérico, e a diferença está em quantas vezes se pode responder. `From<T>` é genérica, e `From<f64>` e `From<i32>` são duas traits diferentes. Um tipo pode implementar as duas:

```rust
struct Celsius(f64);

impl From<f64> for Celsius {
    fn from(graus: f64) -> Self {
        Celsius(graus)
    }
}

impl From<i32> for Celsius {
    fn from(graus: i32) -> Self {
        Celsius(f64::from(graus))
    }
}

fn main() {
    println!("{} {}", Celsius::from(36.5).0, Celsius::from(20).0);
}
```

Já `Iterator` é uma trait só, e um tipo responde uma vez só o que ele percorre:

```rust,compile_fail,E0119
struct Dado;

impl Iterator for Dado {
    type Item = u8;
    fn next(&mut self) -> Option<u8> {
        Some(4)
    }
}

impl Iterator for Dado {
    type Item = String;
    fn next(&mut self) -> Option<String> {
        Some(String::from("quatro"))
    }
}

fn main() {}
```

O E0119 diz *conflicting implementations of trait `Iterator` for type `Dado`*: duas implementações da mesma trait para o mesmo tipo. O `From` escapa porque `From<f64>` e `From<i32>` são duas traits diferentes.

O ganho é de quem usa. Como só há uma resposta, `contagem.next()` já tem um tipo certo, e ninguém precisa escrevê-lo. Use um tipo associado quando a resposta depende só do tipo que implementa, e um genérico quando faz sentido haver várias. Para exigir uma resposta, o sinal é `=`: `impl Iterator<Item = u32>` é "qualquer coisa que percorra `u32`".

## Implementações para todos

Implementar `Display` dá de presente o `to_string()`. O presente é uma linha da biblioteca padrão, `impl<T: Display> ToString for T`: para todo tipo `T` que tenha `Display`, aqui está `ToString`. Isso se chama implementação *blanket*, um cobertor, e você pode escrever a sua:

```rust
use std::fmt::Display;

trait Gritar {
    fn gritar(&self) -> String;
}

impl<T: Display> Gritar for T {
    fn gritar(&self) -> String {
        self.to_string().to_uppercase() + "!"
    }
}

fn main() {
    println!("{} {} {}", "oi".gritar(), 42.gritar(), 'x'.gritar());
}
```

A trait é sua, então a regra do órfão deixa, e o texto, o número e a letra ganharam o método de uma vez. A regra vale sem exceção: um tipo com `Display` não pode ter um `Gritar` só dele, porque seriam duas respostas para a mesma pergunta, E0119 de novo.

`From` e `Into` são ligados do mesmo jeito. `Into` é a mesma conversão vista do outro lado: `Celsius::from(20)` e `let c: Celsius = 20.into()` fazem a mesma coisa. A biblioteca tem um `Into` para tudo o que tem `From`, e é por isso que se implementa sempre o `From`. O `Into` aparece mais em parâmetros, quando a função aceita o que der para converter:

```rust
fn cadastrar(nome: impl Into<String>) -> String {
    let nome: String = nome.into();
    format!("{nome} entrou")
}

fn main() {
    println!("{}", cadastrar("Ana"));
    println!("{}", cadastrar(String::from("Rui")));
}
```

## Operadores são traits

Somar dois números com `+` parece parte da linguagem, mas é uma trait, `std::ops::Add`. Implementá-la dá o `+` a um tipo seu:

```rust,playground
use std::ops::Add;

#[derive(Debug, Clone, Copy, PartialEq)]
struct Ponto {
    x: i32,
    y: i32,
}

impl Add for Ponto {
    type Output = Ponto;

    fn add(self, outro: Ponto) -> Ponto {
        Ponto { x: self.x + outro.x, y: self.y + outro.y }
    }
}

fn main() {
    let a = Ponto { x: 1, y: 2 };
    let b = Ponto { x: 10, y: 20 };
    println!("{:?}", a + b);
    println!("{}", a + b == Ponto { x: 11, y: 22 });
}
```

`Output` é um tipo associado: o que a soma devolve. O `==` veio do `derive`, que escreveu um `PartialEq`. Cada operador tem a sua trait, e o compilador troca um pelo outro:

```figure operator-to-method
Escolha um operador e veja a chamada de método em que ele vira.
```

O lado direito não precisa ser do mesmo tipo. `Add` é genérica nele, e quando você não diz nada vale o próprio tipo. Para multiplicar um ponto por um número, a implementação é `impl Mul<i32> for Ponto`, e um tipo pode ter várias dessas, uma por lado direito.

Um operador esconde uma chamada de função, e quem lê confia no que o símbolo quer dizer. Use quando a conta for mesmo uma conta: dinheiro, pontos, durações. Um `+` que põe um item numa lista ou grava num arquivo compila do mesmo jeito, e um método com nome diria muito mais.

## Devolver uma trait

`impl Trait` também serve no lugar do tipo que a função devolve:

```rust
fn quadrados(ate: u32) -> impl Iterator<Item = u32> {
    (1..=ate).map(|n| n * n)
}

fn main() {
    for q in quadrados(4) {
        print!("{q} ");   // 1 4 9 16
    }
    println!();
}
```

O `map` recebe uma conta e devolve um iterador que a faz em cada item; o capítulo *Closures e iteradores* trata dele. O tipo desse iterador inclui o da closure `|n| n * n`, que não tem nome, e por isso a assinatura completa nem poderia ser escrita. `impl Iterator<Item = u32>` diz o que importa: há um tipo, ele percorre `u32`, e qual é fica por conta da função.

Num parâmetro, quem escolhe o tipo é quem chama. No retorno, é a função, e ela escolhe **um**. Dois caminhos com tipos diferentes não servem, mesmo que os dois sejam iteradores:

```rust,compile_fail,E0308
fn contar(subindo: bool) -> impl Iterator<Item = u32> {
    if subindo { 1..=3 } else { (1..=3).rev() }
}

fn main() {
    for n in contar(true) {
        print!("{n} ");
    }
}
```

O compilador precisa saber quanto espaço o valor ocupa, e cada tipo tem o seu tamanho. Quando a escolha só pode ser feita ao rodar, a resposta é o `dyn`, do capítulo *Trait objects*.

## Resumo

- `impl Trait for Tipo` exige que a trait ou o tipo seja do seu crate (E0117). Um newtype resolve quando nenhum é.
- Tipo associado: uma resposta por implementação, como `Item`. Genérico: várias, como em `From<T>`. Duas para a mesma pergunta é E0119.
- `impl<T: Display> MinhaTrait for T` vale para todo tipo com `Display`. Implemente `From` e o `Into` vem junto.
- `a + b` é `Add::add(a, b)`. Cada operador é uma trait que um tipo seu pode ter.
- `-> impl Trait` devolve um tipo que a função escolhe e não nomeia: um só para todos os caminhos.
