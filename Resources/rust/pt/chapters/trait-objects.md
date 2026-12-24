## Despacho estático e despacho dinâmico

Quando você escreve `fn mostrar<T: Resumo>(item: &T)` (ou `item: &impl Resumo`), o compilador gera uma cópia especializada da função para cada tipo concreto. Isso é **despacho estático**: rápido e sem ponteiro extra, mas um `Vec<T>` só pode guardar um único tipo `T` por vez.

Para guardar tipos diferentes na mesma coleção — como botões, gráficos e textos na mesma tela — usamos um **trait object**: `&dyn Resumo` ou `Box<dyn Resumo>`. O método concreto é descoberto em tempo de execução através de uma tabela de funções (*vtable*).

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

Um ponteiro comum como `Box<i32>` ocupa 1 palavra de memória (8 bytes em 64 bits). Já `Box<dyn Forma>` ocupa **2 palavras** (16 bytes): um ponteiro para os dados no heap e um ponteiro para a *vtable* daquele tipo concreto. Há uma vtable por par de tipo e trait, no executável, e não uma por valor: ela traz o endereço de cada método, o tamanho e o alinhamento do tipo e a função que o descarta, que é como o `Box` sabe quanto liberar.

No exemplo acima, os dois `Box` são itens do `Vec` e ficam no buffer dele, no heap. Guardados em variáveis, eles ficam na pilha, e dá para ver as duas palavras de cada um:

```rust
# trait Forma {
#     fn area(&self) -> f64;
# }
# struct Quadrado(f64);
# struct Circulo(f64);
# impl Forma for Quadrado {
#     fn area(&self) -> f64 { self.0 * self.0 }
# }
# impl Forma for Circulo {
#     fn area(&self) -> f64 { std::f64::consts::PI * self.0 * self.0 }
# }
let a: Box<dyn Forma> = Box::new(Quadrado(3.0));
let b: Box<dyn Forma> = Box::new(Circulo(2.0));
println!("{:.2} {:.2}", a.area(), b.area());
println!("{} bytes", size_of_val(&a)); // o ponteiro gordo, não o quadrado
```

```memoria
main
  a: -> q  + vtable(Quadrado)
  b: -> c  + vtable(Circulo)
heap
  q: [3.0]
  c: [2.0]
```

Por causa desse ponteiro duplo, `&dyn Trait` e `Box<dyn Trait>` têm tamanho conhecido na pilha mesmo que `Quadrado` e `Circulo` tenham tamanhos totalmente diferentes.

## Compatibilidade com `dyn` (`E0038`)

Nem toda trait pode virar `dyn Trait`. Se um método devolve `Self` por valor, recebe parâmetros genéricos (`fn ler<T>(&self, x: T)`), é `async` ou não tem `self` (`fn novo() -> i32`), o compilador não tem como preencher uma entrada fixa na *vtable* e recusa com `E0038`.

```rust,compile_fail,E0038
trait Clonavel {
    fn duplicar(&self) -> Self;
}

fn usar(x: &dyn Clonavel) {
    let _ = x.duplicar();
}

fn main() {}
```

Para tornar a trait compatível com `dyn`, evite `Self` por valor nos métodos despachados dinamicamente (devolva `Box<dyn Trait>`), ou restrinja o método problemático com `where Self: Sized` para que ele só possa ser chamado em tipos concretos.

## Quando escolher `enum`, genéricos ou `dyn Trait`

- Use **genéricos (`impl Trait`)** quando o conjunto de tipos é conhecido na compilação e desempenho importa.
- Use **`enum`** quando todas as variantes são fechadas e conhecidas no seu crate (como `Token` ou `Forma` fixa) — sem heap e com `match` exaustivo.
- Use **`Box<dyn Trait>` ou `&dyn Trait`** quando a coleção precisa ser extensível por quem chama, ou para unificar erros variados como `Result<T, Box<dyn std::error::Error>>`.
