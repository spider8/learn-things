## Macros declarativas (`macro_rules!`)

Enquanto funções recebem valores com tipos fixos, uma **macro** transforma código antes da verificação de tipos. Isso permite aceitar número variável de argumentos (como `vec![]` e `println!`) ou gerar implementações repetitivas.

```rust,playground
macro_rules! mapa {
    ( $( $chave:expr => $valor:expr ),* $(,)? ) => {{
        let mut m = std::collections::HashMap::new();
        $( m.insert($chave, $valor); )*
        m
    }};
}

fn main() {
    let notas = mapa! {
        "Ana" => 9,
        "Bia" => 10,
    };
    println!("Ana={}, total={}", notas["Ana"], notas.len());
}
```

Cada fragmento tem um especificador: `$x:expr` (expressão), `$n:ident` (identificador), `$t:ty` (tipo) ou `$tok:tt` (árvore de tokens). Macros declarativas são **higiênicas**: uma variável criada dentro da macro (como `m` acima) não colide com uma variável de mesmo nome no código de quem chamou. A higiene vale para variáveis locais; uma função ou um tipo declarado pela macro fica visível com o nome que ela escreveu.

Para gerar código complexo a partir de structs e enums (como `#[derive(Serialize)]`), existem também as **macros procedurais**, escritas em um crate separado com `proc-macro = true` no `Cargo.toml`.

> Prefira funções, genéricos e traits sempre que eles resolverem o problema. Recorra a macros quando precisar de aridade variável ou sintaxe que funções não expressam.

## Os cinco superpoderes de `unsafe`

O verificador de empréstimos do Rust rejeita alguns programas válidos quando não consegue provar estaticamente que são seguros (por exemplo, dividir um slice mutável em duas metades disjuntas ou conversar com código em C). Para esses casos, Rust oferece blocos `unsafe`.

Um bloco `unsafe` **não desliga** o borrow checker. Ele apenas libera cinco operações extras:

- Desreferenciar ponteiros crus (`*const T` e `*mut T`).
- Chamar funções ou métodos marcados como `unsafe fn` (incluindo FFI em C).
- Acessar ou modificar variáveis `static mut` (na edição 2024, criar uma referência a uma delas é recusado por padrão; prefira `Mutex` ou um tipo atômico).
- Implementar uma `unsafe trait` (como `Send` ou `Sync`).
- Ler campos de uma `union`.

Nessas operações, quem garante as regras é você. Quebrá-las é **comportamento indefinido** (*undefined behavior*): o compilador otimiza supondo que isso nunca acontece, e o programa pode funcionar hoje, dar outro resultado amanhã ou corromper memória longe dali. Não há pânico para avisar.

Tentar desreferenciar um ponteiro cru fora de `unsafe` falha na compilação com `E0133`:

```rust,compile_fail,E0133
fn main() {
    let x = 10;
    let p: *const i32 = &x;
    println!("{}", *p);
}
```

## Abstrações seguras sobre `unsafe`

O jeito idiomático de usar `unsafe` é isolar o trecho mínimo dentro de uma função **segura** que valida todas as pré-condições antes e documenta a prova num comentário `// SAFETY:`.

```memoria
main
  dados: -> buf  len 4
  esq: -> buf[0]  len 2 (&mut)
  dir: -> buf[2]  len 2 (&mut)
heap
  buf: [10 20 30 40]
```

```rust
fn dividir_mut(itens: &mut [i32], meio: usize) -> (&mut [i32], &mut [i32]) {
    assert!(meio <= itens.len());
    let ptr = itens.as_mut_ptr();
    let len = itens.len();
    // SAFETY: `meio <= len`, portanto as duas metades estão dentro da alocação
    // original e apontam para intervalos disjuntos da memória.
    unsafe {
        (
            std::slice::from_raw_parts_mut(ptr, meio),
            std::slice::from_raw_parts_mut(ptr.add(meio), len - meio),
        )
    }
}

fn main() {
    let mut dados = vec![10, 20, 30, 40];
    let (esq, dir) = dividir_mut(&mut dados, 2);
    esq[0] += 1;
    dir[1] += 5;
    println!("{dados:?}");
}
```

Quem chama `dividir_mut` não precisa escrever `unsafe`: a assinatura da função garante que as duas referências mutáveis devolvidas nunca apontam para o mesmo elemento. A biblioteca padrão já oferece essa função, `split_at_mut`; em código de verdade, use a dela.
