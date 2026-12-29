## O que o compilador não consegue provar

Pegar as duas metades de uma lista e alterar as duas é seguro: elas não têm nenhum item em comum. Mas escreva isso com índices e o compilador recusa.

```rust,compile_fail,E0499
fn main() {
    let mut dados = [10, 20, 30, 40];
    let esq = &mut dados[..2];
    let dir = &mut dados[2..];
    esq[0] += 1;
    dir[1] += 5;
}
```

Ele olha a assinatura da indexação, que pede `dados` inteiro emprestado, e não faz a conta de que `..2` e `2..` não se encontram. O verificador só aceita o que consegue **provar**, e alguns programas corretos ficam de fora. Dividir uma lista, montar uma estrutura com ponteiros próprios e chamar uma função escrita em C são os casos mais comuns.

Para eles existe o `unsafe`, em que a prova passa a ser sua. O `Vec`, o `Rc`, o `RefCell` e o `Mutex` são feitos assim por dentro, e é por isso que você os usa sem escrever a palavra.

## Os cinco superpoderes de `unsafe`

Um bloco `unsafe` **não desliga** o borrow checker. Ele apenas libera cinco operações extras:

- Desreferenciar ponteiros crus (`*const T` e `*mut T`).
- Chamar funções ou métodos marcados como `unsafe fn` (incluindo FFI em C).
- Acessar ou modificar variáveis `static mut` (na edição 2024, criar uma referência a uma delas é recusado por padrão; prefira `Mutex` ou um tipo atômico).
- Implementar uma `unsafe trait` (como `Send` ou `Sync`).
- Ler campos de uma `union`.

Tentar desreferenciar um ponteiro cru fora de `unsafe` falha na compilação com `E0133`:

```rust,compile_fail,E0133
fn main() {
    let x = 10;
    let p: *const i32 = &x;
    println!("{}", *p);
}
```

Repare no que ficou de fora do erro: **criar** o ponteiro é livre. Um ponteiro cru pode ser nulo, velho ou apontar para o meio do nada, e só segui-lo é que exige cuidado.

## Comportamento indefinido

Nas cinco operações, quem garante as regras é você. Quebrá-las é **comportamento indefinido** (*undefined behavior*): o compilador otimiza supondo que isso nunca acontece, e o programa pode funcionar hoje, dar outro resultado amanhã ou corromper memória longe dali. Não há pânico para avisar.

Estas são as regras que mais se quebram:

- ler memória já liberada, ou além do fim da alocação;
- ler um valor que nunca foi escrito;
- seguir um ponteiro nulo ou desalinhado;
- criar um valor que o tipo não admite, como um `bool` que não é 0 nem 1;
- alterar o mesmo dado em duas threads sem trava;
- ter duas `&mut` vivas para o mesmo lugar.

A última surpreende, porque nada de estranho acontece na memória. Abra este programa no Rascunho e rode-o em Depuração e depois em Release:

```rust,playground
#[inline(never)]
fn gravar(a: &mut i32, b: &mut i32) -> i32 {
    *a = 1;
    *b = 2;
    *a
}

fn main() {
    let mut n = 0;
    let p = &raw mut n;
    // SAFETY: nenhuma! As duas referências apontam para o mesmo `n`.
    let lido = unsafe { gravar(&mut *p, &mut *p) };
    println!("{lido} {n}");
}
```

Em Depuração sai `2 2`. Em Release sai `1 2`: a função devolveu 1 de um lugar em que a memória tem 2. O otimizador fez o certo. Duas `&mut` nunca apontam para o mesmo lugar, então escrever em `*b` não pode ter mudado `*a`, e ele devolveu o 1 que acabara de gravar sem ler de novo. Quem mentiu foi o `unsafe`.

Um teste que passa não prova nada aqui. Para procurar esse tipo de defeito existe o **Miri**, que executa o programa passo a passo conferindo cada acesso (`cargo +nightly miri run`). Duas `&mut` para o mesmo lugar são um dos defeitos que ele acusa. Ele só vê o que rodou, então vale a pena usá-lo junto com os testes.

## Uma abstração segura

O jeito idiomático de usar `unsafe` é isolar o trecho mínimo dentro de uma função **segura** que valida todas as pré-condições antes e documenta a prova num comentário `// SAFETY:`.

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

O bloco faz a conta que o verificador não sabe fazer. Arraste o `meio`, passe do fim da lista e depois tire o `assert!`:

```figure split-at-mut
O `assert!` é o que torna o `unsafe` de dentro seguro para quem está fora.
```

Quem chama `dividir_mut` não precisa escrever `unsafe`, e nenhum valor de `meio` consegue quebrar as regras: ou as duas metades são válidas, ou há um pânico antes. Uma função assim se chama *sound*. Sem o `assert!` ela seria *unsound*: um programa sem nenhum `unsafe` escrito poderia chamá-la com 5 e corromper memória. O defeito seria dela, e não de quem chamou, e essa é a pergunta com que se revisa todo bloco `unsafe`: *existe algum uso seguro que quebre as regras?*

Às vezes a função não tem como conferir, ou conferir custa caro. Aí ela se declara `unsafe fn` e escreve na documentação, sob o título `# Safety`, o que quem chama precisa garantir. A palavra troca de lado: num **bloco** `unsafe`, quem escreveu o bloco garante; numa **`unsafe fn`**, quem chama garante. A `from_raw_parts_mut` é uma delas.

A biblioteca padrão já oferece `dividir_mut` com o nome de `split_at_mut`. Em código de verdade, use a dela.

## Conversar com C

Uma função escrita em C não tem empréstimos nem lifetimes, e o compilador não vê o corpo dela. Você a declara num bloco `extern`, e a declaração inteira é `unsafe` porque só você pode garantir que os tipos estão certos:

```rust
use std::ffi::{CStr, c_char};

unsafe extern "C" {
    safe fn fabs(x: f64) -> f64;
    fn strlen(texto: *const c_char) -> usize;
}

fn tamanho(texto: &CStr) -> usize {
    // SAFETY: um `CStr` termina em zero e fica vivo durante a chamada.
    unsafe { strlen(texto.as_ptr()) }
}

fn main() {
    println!("{} {}", fabs(-3.5), tamanho(c"café"));
}
```

Marcada com `safe`, `fabs` pode ser chamada de qualquer lugar: ela tira o sinal de um `f64`, e tem resposta para todos, até para `NaN` e infinito. Já `strlen` anda pela memória até achar um byte zero, e um ponteiro qualquer a faria ler o que não deve. Por isso ela continua `unsafe`, e `tamanho` é a abstração segura em volta.

O `safe` é uma promessa sua, e o compilador não a confere. A `abs`, irmã da `fabs` para inteiros, parece merecê-lo também, e não merece: o positivo de `i32::MIN` seria 2147483648, um a mais do que um `i32` guarda, e o padrão do C deixa esse caso indefinido. Neste Mac a chamada devolve o próprio −2147483648, e o `man abs` registra isso em BUGS; outro compilador pode fazer outra coisa. O `abs` do Rust não tem esse buraco: em `i32::MIN` ele entra em pânico em modo de depuração, e o `checked_abs` devolve `None`.

A fronteira muda também os tipos. Um `&str` leva o comprimento junto e não termina em zero, e o C espera o contrário: para textos usa-se `CStr`, que o literal `c"café"` cria, e para uma slice passam-se duas coisas, o ponteiro e o número de itens. O resultado acima é `3.5 5`, porque `strlen` conta bytes e o `é` ocupa dois.
