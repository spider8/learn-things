## Dois tipos de erro

Algumas falhas são defeitos do programa: um índice fora da lista, uma conta que nunca deveria dar zero. Outras fazem parte do mundo: o usuário digita "doze" onde se esperava um número, o arquivo não existe, a rede caiu. Muitas linguagens tratam as duas com exceções. Rust separa:

- um **pânico** é para o que não tem conserto: o programa para e mostra onde;
- um **`Result`** é para o que pode dar errado e deve ser tratado: a função devolve o sucesso ou o erro, e quem chama decide o que fazer.

O pânico já apareceu: `v[10]` numa lista de três itens, `&text[..4]` no meio de uma letra. Ele também pode ser chamado de propósito, com `panic!`:

```rust,should_panic
fn main() {
    let stock = 0;
    if stock == 0 {
        panic!("o estoque não pode chegar a zero aqui");
    }
}
```

Um pânico não larga tudo no chão. Depois de mostrar a mensagem, ele **desmonta a pilha**: sai de cada função, da mais nova para a mais velha, e descarta os valores delas, como se cada uma tivesse chegado ao fim. A memória é devolvida e os arquivos são fechados. O `Notice` do capítulo *Ownership*, que imprime uma linha ao ser descartado, deixa ver isso:

```rust,should_panic
# struct Notice(&'static str);
# impl Drop for Notice {
#     fn drop(&mut self) {
#         println!("adeus, {}", self.0);
#     }
# }
fn divide(total: i32, parts: i32) -> i32 {
    let _bill = Notice("a conta");
    total / parts
}

fn main() {
    let _till = Notice("o caixa");
    println!("{}", divide(100, 0));
}
```

A mensagem fala da divisão por zero, e ainda assim aparecem `adeus, a conta` e `adeus, o caixa`. No fim o programa sai com o código 101, que é como o terminal ou outro programa fica sabendo. Rodar com a variável `RUST_BACKTRACE=1` mostra a lista das chamadas até o ponto do pânico. Num programa com várias threads, só a que entrou em pânico para, e quem espera por ela com `join` recebe um `Err`. Um projeto também pode desligar a limpeza, com `panic = "abort"` no `Cargo.toml`: o executável fica menor, e o programa acaba na hora.

## Result

`Result` é um enum da biblioteca padrão, com duas variantes, e está no prelúdio:

```rust,ignore
enum Result<T, E> {
    Ok(T),
    Err(E),
}
```

`T` é o tipo do valor quando dá certo e `E` o do erro. O `parse`, que transforma texto em número, devolve um `Result`, porque nem todo texto é um número:

```rust
fn main() {
    for text in ["42", "4x2", ""] {
        match text.parse::<i32>() {
            Ok(n) => println!("{text:?} vira {n}"),
            Err(e) => println!("{text:?} não é número: {e}"),
        }
    }
}
```

O `::<i32>` diz em que tipo o texto deve virar. O erro `e` é um `ParseIntError`, que sabe se descrever: dígito inválido, texto vazio, número grande demais para o tipo.

Assim como o `Option`, um `Result` não deixa usar o valor sem antes passar pelo caso do erro. E o compilador avisa quando um `Result` é jogado fora sem ser olhado:

```rust,aviso
fn main() {
    "12".parse::<i32>();
}
```

## unwrap e expect

Tratar todo erro com `match` fica longo. Quando um erro não deveria acontecer, ou num teste ou protótipo, há dois atalhos. `unwrap` devolve o valor do `Ok` e entra em pânico no `Err`; `expect` faz o mesmo, mas com uma mensagem sua no pânico:

```rust,should_panic
fn main() {
    let age: u32 = "trinta".parse().expect("a idade precisa ser um número");
    println!("{age}");
}
```

A mensagem do `expect` diz o que se esperava, o que ajuda a achar o defeito. Num programa de verdade, prefira-o ao `unwrap`, e prefira os dois a um `match` só quando o erro realmente significar um defeito. Um texto que o usuário digitou não é esse caso.

Como no `Option`, há o `unwrap_or(value)`, que troca o erro por um valor padrão. E `is_ok()` e `is_err()` dizem qual variante é, como `is_some()` e `is_none()` fazem no `Option`.

## Passar o erro adiante com ?

Muitas vezes, a função que encontra o erro não é a que sabe o que fazer com ele. Ela devolve um `Result` também, e o erro sobe para quem chamou:

```rust
use std::num::ParseIntError;

fn add(a: &str, b: &str) -> Result<i32, ParseIntError> {
    let x: i32 = match a.trim().parse() {
        Ok(n) => n,
        Err(e) => return Err(e),
    };
    let y: i32 = match b.trim().parse() {
        Ok(n) => n,
        Err(e) => return Err(e),
    };
    Ok(x + y)
}

fn main() {
    println!("{:?}", add("2", " 40 "));
    println!("{:?}", add("2", "quarenta"));
}
```

Esse `match` que devolve o erro ou continua com o valor é tão comum que tem um operador. O `?` depois de um `Result` faz exatamente isso: no `Ok`, entrega o valor; no `Err`, sai da função devolvendo o erro.

```rust,playground
use std::num::ParseIntError;

fn add(a: &str, b: &str) -> Result<i32, ParseIntError> {
    let x: i32 = a.trim().parse()?;
    let y: i32 = b.trim().parse()?;
    Ok(x + y)
}

fn main() {
    println!("{:?}", add("2", " 40 "));
    println!("{:?}", add("2", "quarenta"));
}
```

```figure question-mark-climbs
No `Err`, o `?` sai da função na hora e entrega o erro a quem chamou.
```

O `?` só funciona numa função que também devolve `Result` (ou `Option`, para um `Option`): ele precisa de um lugar para onde mandar o erro. No `main`, que não devolve nada, ele não compila:

```rust,compile_fail,E0277
fn main() {
    let n: i32 = "5".parse()?;
    println!("{n}");
}
```

Ou o `main` trata o erro com `match`, ou passa a devolver um `Result`. Quando o `main` devolve um `Err`, o programa termina com código de erro e mostra o erro:

```rust
use std::num::ParseIntError;

fn main() -> Result<(), ParseIntError> {
    let n: i32 = "5".parse()?;
    println!("{n}");
    Ok(())
}
```

O `Ok(())` é o sucesso sem valor: `()` é a tupla vazia, o "nada" que uma função sem retorno devolve. Com um texto que não é número, a saída seria `Error: ParseIntError { kind: InvalidDigit }`, e o código, 1. Repare que é o formato do `{:?}`, o `Debug`, e não o do `{}`: um tipo de erro seu que possa sair do `main` precisa de um `Debug` que dê para ler.

## Um tipo de erro seu

O erro de uma função pode ter mais de uma causa, e quem chama pode querer tratar cada uma de um jeito. Um enum descreve isso bem:

```rust
use std::num::ParseIntError;

enum SignupError {
    EmptyName,
    InvalidAge(ParseIntError),
    Underage(u32),
}

fn sign_up(name: &str, age: &str) -> Result<String, SignupError> {
    if name.trim().is_empty() {
        return Err(SignupError::EmptyName);
    }
    let age: u32 = age.trim().parse().map_err(SignupError::InvalidAge)?;
    if age < 18 {
        return Err(SignupError::Underage(age));
    }
    Ok(format!("{name}, {age} anos"))
}

fn main() {
    for (name, age) in [("Ana", "31"), ("", "40"), ("Rui", "x"), ("Bia", "15")] {
        match sign_up(name, age) {
            Ok(record) => println!("cadastrado: {record}"),
            Err(SignupError::EmptyName) => println!("falta o nome"),
            Err(SignupError::InvalidAge(e)) => println!("idade {age:?}: {e}"),
            Err(SignupError::Underage(n)) => println!("{name} tem só {n} anos"),
        }
    }
}
```

O `map_err` transforma o erro de um `Result` e deixa o `Ok` como está. Aqui, ele embrulha o `ParseIntError` na variante `InvalidAge`, e o `?` então devolve um `SignupError`, que é o tipo de erro da função. O capítulo *Genéricos e traits* mostra como ensinar o `?` a fazer essa conversão sozinho.

## Qualquer erro serve

Um enum obriga a listar cada causa. Num programa que só vai mostrar o erro e sair, isso é trabalho sem uso. A biblioteca padrão tem um tipo que guarda qualquer erro, `Box<dyn Error>`, e o `?` converte para ele sozinho:

```rust,playground
use std::error::Error;

fn final_price(price: &str, quantity: &str) -> Result<f64, Box<dyn Error>> {
    let price: f64 = price.parse()?;            // ParseFloatError
    let quantity: u32 = quantity.parse()?;  // ParseIntError
    if quantity == 0 {
        return Err("a quantidade é zero".into());
    }
    Ok(price * f64::from(quantity))
}

fn main() -> Result<(), Box<dyn Error>> {
    println!("{}", final_price("2.5", "4")?);
    for (price, quantity) in [("dois", "4"), ("2.5", "x"), ("2.5", "0")] {
        if let Err(error) = final_price(price, quantity) {
            println!("{error}");
        }
    }
    Ok(())
}
```

Leia `Box<dyn Error>` como "um erro, de um tipo que só se conhece ao rodar"; o capítulo *Trait objects* explica o `dyn`. `Error` é uma trait, um comportamento que um tipo declara ter: ela pede que o erro saiba se mostrar com `{}` e com `{:?}`, e pode dizer qual outro erro o causou, no método `source`. Os erros da biblioteca padrão já a têm.

O preço é que quem recebe não sabe mais o que pode ter dado errado, e só lhe resta mostrar a mensagem. Daí o costume: numa biblioteca, um enum, para quem chama decidir; no programa que a usa, `Box<dyn Error>`. Dois crates muito usados ajudam em cada lado: o `thiserror` escreve o código repetitivo do enum, e o `anyhow` traz um tipo parecido com o `Box<dyn Error>` que ainda guarda em que passo o erro aconteceu.

## Option e Result se convertem

Os dois aparecem juntos o tempo todo, e há métodos para passar de um ao outro:

```rust
fn main() {
    let grades = [7, 4, 9];
    let first_low: Result<&i32, &str> = grades.iter().find(|n| **n < 5).ok_or("nenhuma nota baixa");
    println!("{first_low:?}");

    let number: Option<i32> = "12a".parse().ok();
    println!("{number:?}");
}
```

`ok_or(error)` transforma um `Option` em `Result`, usando o erro dado no lugar do `None`. `ok()` faz o caminho contrário e descarta o erro. O `|n| **n < 5` é uma *closure*, uma função curta escrita no lugar; elas têm um capítulo só delas.

## Quando entrar em pânico

Uma regra que serve na maior parte dos casos:

- O erro depende de algo de fora do programa (o que o usuário digitou, um arquivo, a rede)? Devolva `Result`. Ele vai acontecer, e quem chama precisa decidir o que fazer.
- O erro significa que o próprio programa está errado (uma condição que o código garante e que mesmo assim falhou)? Um pânico, com `expect` e uma mensagem que diga o que se esperava, mostra o defeito onde ele está.

## Resumo

- Pânico para defeitos, `Result<T, E>` para falhas que fazem parte do mundo. O pânico desmonta a pilha e descarta os valores antes de acabar com o programa.
- `match` trata os dois casos; `unwrap` e `expect` entram em pânico no `Err`.
- `?` devolve o erro para quem chamou e só funciona numa função que também devolve `Result` (ou `Option`).
- Um enum de erro descreve as causas possíveis; `map_err` converte um erro em outro. `Box<dyn Error>` aceita qualquer erro.
- `ok_or` passa de `Option` para `Result`, e `ok` volta.
