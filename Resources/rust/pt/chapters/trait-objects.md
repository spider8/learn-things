## Despacho estático e despacho dinâmico

Quando você escreve `fn mostrar<T: Resumo>(item: &T)` (ou `item: &impl Resumo`), o compilador gera uma cópia especializada da função para cada tipo concreto. Isso é **despacho estático**: rápido e sem ponteiro extra, mas um `Vec<T>` só pode guardar um único tipo `T` por vez.

Para guardar tipos diferentes na mesma coleção, como botões, gráficos e textos na mesma tela, usamos um **trait object**: `&dyn Resumo` ou `Box<dyn Resumo>`. O método concreto é descoberto em tempo de execução através de uma tabela de funções (*vtable*).

```rust,playground
trait Forma {
    fn nome(&self) -> &str;
    fn area(&self) -> f64;
}

struct Quadrado(f64);
struct Circulo(f64);

impl Forma for Quadrado {
    fn nome(&self) -> &str { "quadrado" }
    fn area(&self) -> f64 { self.0 * self.0 }
}

impl Forma for Circulo {
    fn nome(&self) -> &str { "círculo" }
    fn area(&self) -> f64 { std::f64::consts::PI * self.0 * self.0 }
}

fn main() {
    let formas: Vec<Box<dyn Forma>> = vec![
        Box::new(Quadrado(3.0)),
        Box::new(Circulo(2.0)),
    ];
    for f in &formas {
        println!("{}: {:.2}", f.nome(), f.area());
    }
}
```

## O ponteiro gordo (`data` + `vtable`)

Um ponteiro comum como `Box<i32>` ocupa 1 palavra de memória (8 bytes em 64 bits). Já `Box<dyn Forma>` ocupa **2 palavras** (16 bytes): um ponteiro para os dados no heap e um ponteiro para a *vtable* daquele tipo concreto.

No exemplo acima, os dois `Box` são itens do `Vec` e ficam no buffer dele, no heap. Guardados em variáveis, eles ficam na pilha, e dá para ver as duas palavras de cada um:

```rust
# trait Forma {
#     fn nome(&self) -> &str;
#     fn area(&self) -> f64;
# }
# struct Quadrado(f64);
# struct Circulo(f64);
# impl Forma for Quadrado {
#     fn nome(&self) -> &str { "quadrado" }
#     fn area(&self) -> f64 { self.0 * self.0 }
# }
# impl Forma for Circulo {
#     fn nome(&self) -> &str { "círculo" }
#     fn area(&self) -> f64 { std::f64::consts::PI * self.0 * self.0 }
# }
let a: Box<dyn Forma> = Box::new(Quadrado(3.0));
let b: Box<dyn Forma> = Box::new(Circulo(2.0));
println!("{} {:.2}, {} {:.2}", a.nome(), a.area(), b.nome(), b.area());
println!("{} bytes", size_of_val(&a)); // o ponteiro gordo, não o quadrado
```

O programa não sabe, ao compilar, que tipo há atrás de `b`. Como a chamada `b.area()` acha a função do círculo? Siga-a, e compare com `a.area()` e com a versão genérica:

```figure vtable-dispatch
Um `dyn` leva junto a tabela do tipo, e a chamada passa por ela.
```

A tabela existe uma vez para cada par de tipo e trait, no executável, por mais valores que o programa crie. Ela não fica dentro do valor: um `Quadrado` continua com os 8 bytes do seu `f64`, e só quem o olha por um `dyn` carrega o segundo ponteiro. Em C++ é o contrário, o ponteiro para a tabela mora em cada objeto.

As três primeiras linhas servem para descartar. Quando `b` sai de escopo, o `Box` precisa liberar um valor cujo tipo ele não conhece: a tabela diz que função chamar antes e quantos bytes devolver. Em `Quadrado` e `Circulo` não há nada a descartar, e a entrada `drop` fica vazia. A ordem das linhas é escolha do compilador, e nenhum programa deve contar com ela.

O preço de uma chamada por `dyn` é ler a tabela e saltar para um endereço que só se conhece ao rodar. São poucos nanossegundos, e quase sempre não aparecem. O que pesa mais é o que se perde: na versão genérica o compilador vê o corpo de `area` e pode colá-lo no lugar da chamada, e a partir daí simplificar a conta toda. Num laço que soma a área de milhões de formas, isso faz diferença.

## Compatibilidade com `dyn` (`E0038`)

Nem toda trait pode virar `dyn Trait`. A tabela tem de ter uma linha fixa para cada método, e quem chama só conhece a trait. Cada recusa vem de uma dessas duas coisas:

- **Devolver `Self` por valor**: quem chama teria de reservar lugar para um valor cujo tamanho não conhece.
- **Método genérico** (`fn ler<T>(&self, x: T)`): cada `T` é uma função diferente, e a tabela precisaria de uma linha para cada tipo possível.
- **`async fn`**: cada tipo devolve um futuro diferente, com outro tamanho. É o mesmo problema do `Self`.
- **Função sem `self`** (`fn novo() -> i32`): sem objeto não há de onde ler a tabela.

Em todos esses casos o compilador recusa com `E0038`:

```rust,compile_fail,E0038
trait Clonavel {
    fn duplicar(&self) -> Self;
}

fn usar(x: &dyn Clonavel) {
    let _ = x.duplicar();
}

fn main() {}
```

Para tornar a trait compatível com `dyn`, evite `Self` por valor nos métodos despachados dinamicamente (devolva `Box<dyn Trait>`), ou restrinja o método problemático com `where Self: Sized`. Isso tira o método da tabela: a trait volta a servir para `dyn`, e ele só pode ser chamado em tipos concretos.

Há ainda um `'static` escondido: `Box<dyn Forma>` quer dizer `Box<dyn Forma + 'static>`, um valor que não guarda referência emprestada. Se o seu tipo guarda um `&'a str`, escreva `Box<dyn Forma + 'a>`, com o lifetime do que ele empresta.

## Quando escolher `enum`, genéricos ou `dyn Trait`

As três formas resolvem "vários tipos, um comportamento", e diferem em quem pode acrescentar um tipo e no que se paga por isso:

| | `enum` | genérico | `dyn Trait` |
|---|---|---|---|
| Quem cria um tipo novo | só o seu crate | qualquer um | qualquer um |
| Tipos misturados numa lista | sim | não | sim |
| Tamanho de cada item | o da maior variante | o do próprio tipo | 16 bytes, mais o valor no heap |
| Custo da chamada | um `match` | direta, pode sumir | uma leitura da tabela |
| Código gerado | um só | uma cópia por tipo | um só |
| Caso esquecido | o `match` não compila | não se aplica | não se aplica |

- Use **genéricos (`impl Trait`)** quando o conjunto de tipos é conhecido na compilação e desempenho importa.
- Use **`enum`** quando todas as variantes são conhecidas no seu crate, como em `Token`: sem heap e com `match` exaustivo.
- Use **`Box<dyn Trait>` ou `&dyn Trait`** quando a coleção precisa ser extensível por quem chama, ou para unificar erros variados como `Result<T, Box<dyn std::error::Error>>`.
