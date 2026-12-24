## Dois tipos de erro

Algumas falhas são defeitos do programa: um índice fora da lista, uma conta que nunca deveria dar zero. Outras fazem parte do mundo: o usuário digita "doze" onde se esperava um número, o arquivo não existe, a rede caiu. Muitas linguagens tratam as duas com exceções. Rust separa:

- um **pânico** é para o que não tem conserto: o programa para e mostra onde;
- um **`Result`** é para o que pode dar errado e deve ser tratado: a função devolve o sucesso ou o erro, e quem chama decide o que fazer.

O pânico já apareceu: `v[10]` numa lista de três itens, `&texto[..4]` no meio de uma letra. Ele também pode ser chamado de propósito, com `panic!`:

```rust,should_panic
fn main() {
    let estoque = 0;
    if estoque == 0 {
        panic!("o estoque não pode chegar a zero aqui");
    }
}
```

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
    for texto in ["42", "4x2", ""] {
        match texto.parse::<i32>() {
            Ok(n) => println!("{texto:?} vira {n}"),
            Err(e) => println!("{texto:?} não é número: {e}"),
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
    let idade: u32 = "trinta".parse().expect("a idade precisa ser um número");
    println!("{idade}");
}
```

A mensagem do `expect` diz o que se esperava, o que ajuda a achar o defeito. Num programa de verdade, prefira-o ao `unwrap`, e prefira os dois a um `match` só quando o erro realmente significar um defeito. Um texto que o usuário digitou não é esse caso.

Como no `Option`, há o `unwrap_or(valor)`, que troca o erro por um valor padrão. E `is_ok()` e `is_err()` dizem qual variante é, como `is_some()` e `is_none()` fazem no `Option`.

## Passar o erro adiante com ?

Muitas vezes, a função que encontra o erro não é a que sabe o que fazer com ele. Ela devolve um `Result` também, e o erro sobe para quem chamou:

```rust
use std::num::ParseIntError;

fn somar(a: &str, b: &str) -> Result<i32, ParseIntError> {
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
    println!("{:?}", somar("2", " 40 "));
    println!("{:?}", somar("2", "quarenta"));
}
```

Esse `match` que devolve o erro ou continua com o valor é tão comum que tem um operador. O `?` depois de um `Result` faz exatamente isso: no `Ok`, entrega o valor; no `Err`, sai da função devolvendo o erro.

```rust,playground
use std::num::ParseIntError;

fn somar(a: &str, b: &str) -> Result<i32, ParseIntError> {
    let x: i32 = a.trim().parse()?;
    let y: i32 = b.trim().parse()?;
    Ok(x + y)
}

fn main() {
    println!("{:?}", somar("2", " 40 "));
    println!("{:?}", somar("2", "quarenta"));
}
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

O `Ok(())` é o sucesso sem valor: `()` é a tupla vazia, o "nada" que uma função sem retorno devolve.

## Um tipo de erro seu

O erro de uma função pode ter mais de uma causa, e quem chama pode querer tratar cada uma de um jeito. Um enum descreve isso bem:

```rust
use std::num::ParseIntError;

enum ErroDeCadastro {
    NomeVazio,
    IdadeInvalida(ParseIntError),
    MenorDeIdade(u32),
}

fn cadastrar(nome: &str, idade: &str) -> Result<String, ErroDeCadastro> {
    if nome.trim().is_empty() {
        return Err(ErroDeCadastro::NomeVazio);
    }
    let idade: u32 = idade.trim().parse().map_err(ErroDeCadastro::IdadeInvalida)?;
    if idade < 18 {
        return Err(ErroDeCadastro::MenorDeIdade(idade));
    }
    Ok(format!("{nome}, {idade} anos"))
}

fn main() {
    for (nome, idade) in [("Ana", "31"), ("", "40"), ("Rui", "x"), ("Bia", "15")] {
        match cadastrar(nome, idade) {
            Ok(ficha) => println!("cadastrado: {ficha}"),
            Err(ErroDeCadastro::NomeVazio) => println!("falta o nome"),
            Err(ErroDeCadastro::IdadeInvalida(e)) => println!("idade {idade:?}: {e}"),
            Err(ErroDeCadastro::MenorDeIdade(n)) => println!("{nome} tem só {n} anos"),
        }
    }
}
```

O `map_err` transforma o erro de um `Result` e deixa o `Ok` como está. Aqui, ele embrulha o `ParseIntError` na variante `IdadeInvalida`, e o `?` então devolve um `ErroDeCadastro`, que é o tipo de erro da função. O capítulo de traits mostra como ensinar o `?` a fazer essa conversão sozinho.

## Option e Result se convertem

Os dois aparecem juntos o tempo todo, e há métodos para passar de um ao outro:

```rust
fn main() {
    let notas = [7, 4, 9];
    let primeira_baixa: Result<&i32, &str> = notas.iter().find(|n| **n < 5).ok_or("nenhuma nota baixa");
    println!("{primeira_baixa:?}");

    let numero: Option<i32> = "12a".parse().ok();
    println!("{numero:?}");
}
```

`ok_or(erro)` transforma um `Option` em `Result`, usando o erro dado no lugar do `None`. `ok()` faz o caminho contrário e descarta o erro. O `|n| **n < 5` é uma *closure*, uma função curta escrita no lugar; elas têm um capítulo só delas.

## Quando entrar em pânico

Uma regra que serve na maior parte dos casos:

- O erro depende de algo de fora do programa (o que o usuário digitou, um arquivo, a rede)? Devolva `Result`. Ele vai acontecer, e quem chama precisa decidir o que fazer.
- O erro significa que o próprio programa está errado (uma condição que o código garante e que mesmo assim falhou)? Um pânico, com `expect` e uma mensagem que diga o que se esperava, mostra o defeito onde ele está.

## Resumo

- Pânico para defeitos, `Result<T, E>` para falhas que fazem parte do mundo.
- `match` trata os dois casos; `unwrap` e `expect` entram em pânico no `Err`.
- `?` devolve o erro para quem chamou e só funciona numa função que também devolve `Result` (ou `Option`).
- Um enum de erro descreve as causas possíveis; `map_err` converte um erro em outro.
- `ok_or` passa de `Option` para `Result`, e `ok` volta.
