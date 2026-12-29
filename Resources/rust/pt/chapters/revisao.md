## Uma estação por linha

Você recebe leituras como `Sol,12` e `Lua,-3`. Uma estação pode aparecer várias vezes. No fim, precisamos dos totais por nome, em ordem alfabética, ou do número da primeira linha inválida. Antes de escrever código, escolha quais partes dos dados precisam continuar vivas.

Neste capítulo os exercícios são independentes. Cada um retoma uma decisão do mesmo relatório. Faça uma tentativa sem abrir as dicas e depois compare sua solução com a de referência.

## Onde termina o empréstimo?

Um nome já existe na entrada. Enquanto ela estiver viva, podemos trabalhar com uma slice. `split_once` encontra a primeira vírgula e devolve os dois lados em um `Option`. `trim` também devolve uma slice.

```rust
fn main() {
    let entrada = String::from("Sol,12");
    let (nome, numero) = entrada.split_once(',').unwrap();
    println!("{nome} => {numero}");
}
```

```memoria
main
  entrada: -> a  String
  nome: -> a[0]  len 3
  numero: -> a[4]  len 2
heap
  a: [S o l , 1 2]
```

Experimente inserir `drop(entrada);` antes do `println!`. O que o E0505 protege? Se o relatório precisar sobreviver ao texto de entrada, escolha `String` para as chaves e faça a cópia quando guardar o nome.

## O primeiro erro importa

O `unwrap` acima depende de uma constante conhecida. Dados recebidos podem ter campos vazios, números inválidos ou vírgulas extras. Dê a cada falha um nome e defina qual aparece primeiro.

```rust
#[derive(Debug)]
enum Erro { SemVirgula, NomeVazio, Numero }

fn ler(linha: &str) -> Result<(&str, i32), Erro> {
    let (nome, numero) = linha.split_once(',').ok_or(Erro::SemVirgula)?;
    let nome = nome.trim();
    if nome.is_empty() {
        return Err(Erro::NomeVazio);
    }
    let valor = numero.trim().parse().map_err(|_| Erro::Numero)?;
    Ok((nome, valor))
}

fn main() {
    for linha in ["Sol,12", " ,x", "Lua,1,2", "Sol"] {
        println!("{:?}", ler(linha));
    }
}
```

O segundo caso viola duas regras. Verificamos o nome antes do número, por isso sai `NomeVazio`. A ordem das verificações é uma decisão, e quem lê a mensagem de erro percebe. Troque a linha e veja onde ela para:

```figure line-to-record
Cada linha para na primeira regra que ela quebra.
```

Agora imagine uma sequência de linhas. Em `lines().enumerate()` o índice começa em zero. Calcule a linha visível antes de descartar linhas em branco.

## Agregar e ordenar

Uma tabela `HashMap` junta chaves repetidas, mas a ordem de iteração pode variar. Uma opção é coletar pares em um vetor e ordená-los uma vez, no fim. Outra é usar `BTreeMap`, que guarda as chaves sempre em ordem.

As duas pagam pela ordem em momentos diferentes. O `BTreeMap` procura o lugar da chave a cada leitura, descendo por uma árvore: numa medição, foram umas 13 comparações por linha com mil estações e 30 com um milhão. O `HashMap` acha a chave quase direto, e a conta de ordenar vem uma vez só. Para um relatório que sai no fim, os dois servem. Quando alguém consulta a lista em ordem enquanto ela muda, ou quer só um intervalo de nomes (`range`), o `BTreeMap` é a escolha. Compare a saída para dois conjuntos de leituras em ordens diferentes.

```rust
use std::collections::BTreeMap;

fn main() {
    let mut totais = BTreeMap::new();
    for (nome, n) in [("Sol", 12), ("Lua", -3), ("Sol", 8)] {
        *totais.entry(nome).or_insert(0_i64) += i64::from(n);
    }
    for (nome, total) in totais {
        println!("{nome}={total}");
    }
}
```

Para testar, escolha pelo menos duas estações em ordem inversa, uma repetida e uma leitura negativa. Qual erro escaparia se a entrada tivesse uma estação só?

## Uma última revisão

No exercício final, combine leitura, validação e soma em uma única função. No Rascunho, guarde a solução e acrescente `// rustc --test` na primeira linha. Escreva um teste que falhe quando o programa pula uma linha inválida e outro que detecte uma soma feita em `i32`. Confira se cada um falha ao introduzir o defeito correspondente.

Ao revisar, explique por que cada tipo foi escolhido. De onde vem a memória de cada nome? Onde o erro ganha o número da linha? Quem define a ordem da saída? Se você consegue mudar uma dessas escolhas e prever os testes afetados, já consegue levar o mesmo raciocínio para um projeto com Cargo.
