## Cinco projetos de ponta a ponta

Aprender sintaxe em exercícios isolados é o primeiro passo. Construir programas completos exige juntar decisões de tipos, modelagem de erros, coleções, módulos e testes no mesmo lugar.

Neste capítulo você implementa o núcleo testável de cinco projetos práticos. No **Rascunho**, a categoria **Projetos práticos** traz cada um deles montado como projeto Cargo completo com `lib.rs`, `main.rs` e testes unitários, pronto para rodar, alterar e exportar para o seu terminal. Quatro já vêm com dados na aba **Entrada (stdin)**; o Processador paralelo não lê a entrada, porque cria os próprios arquivos.

## 1. Calculadora de terminal

Uma calculadora confiável separa a leitura do texto da avaliação matemática. Primeiro quebramos a entrada em peças (*tokens*): números, operadores (`+`, `-`, `*`, `/`) e parênteses. Depois aplicamos a precedência natural: multiplicação e divisão antes de soma e subtração, respeitando parênteses e sinal negativo unário.

```rust,playground
#[derive(Debug, PartialEq)]
enum Token { Num(f64), Mais, Menos, Vezes, Div, Abre, Fecha }

fn tokenizar(entrada: &str) -> Result<Vec<Token>, String> {
    let mut out = Vec::new();
    let bytes = entrada.as_bytes();
    let mut i = 0;
    while i < bytes.len() {
        match bytes[i] {
            b' ' | b'\t' => i += 1,
            b'+' => { out.push(Token::Mais); i += 1; }
            b'-' => { out.push(Token::Menos); i += 1; }
            b'*' => { out.push(Token::Vezes); i += 1; }
            b'/' => { out.push(Token::Div); i += 1; }
            b'(' => { out.push(Token::Abre); i += 1; }
            b')' => { out.push(Token::Fecha); i += 1; }
            b'0'..=b'9' | b'.' => {
                let inicio = i;
                while i < bytes.len() && (bytes[i].is_ascii_digit() || bytes[i] == b'.') {
                    i += 1;
                }
                let n: f64 = entrada[inicio..i].parse().map_err(|_| "número inválido".to_string())?;
                out.push(Token::Num(n));
            }
            _ => return Err(format!("entrada inesperada: {}", entrada[i..].chars().next().unwrap())),
        }
    }
    Ok(out)
}

fn main() {
    println!("{:?}", tokenizar("(2 + 3) * 4.5"));
}
```

O laço anda byte a byte, e só avança por bytes ASCII. Por isso `i` está sempre no começo de um caractere, e `entrada[i..]` nunca corta uma letra ao meio na hora de montar o erro.

Na avaliação, cada nível de precedência ganha uma função. `expressao` cuida de `+` e `-`, `termo` cuida de `*` e `/`, e `fator` lê um número ou um parêntese. Cada uma pede os seus dois lados à função de baixo, e é só isso que faz `2 + 3 * 4` dar 14: quando `expressao` pede o que vem depois do `+`, `termo` já devolve `3 * 4` pronto.

Operadores da mesma precedência agrupam da esquerda para a direita: `10 - 3 - 2` é `(10 - 3) - 2`, ou seja, 5. Uma função que lê o primeiro termo e chama a si mesma para o resto calcula `10 - (3 - 2)`, que é 9; um laço que acumula o resultado acerta.

```figure expression-eval
Cada função cuida de um nível de precedência.
```

Separar a análise léxica da avaliação deixa os testes muito mais claros: um erro de divisão por zero nunca se confunde com um parêntese sem fechar.

## 2. Sistema bancário

Em sistemas financeiros, ponto flutuante (`f64`) acumula erros de arredondamento. Dez centavos não têm escrita exata em binário, como um terço não tem em decimal: somar `0.1` dez vezes dá `0.9999999999999999`, e comparar esse total com `1.0` dá falso. Guardamos saldos e movimentações em centavos inteiros (`i64`) e validamos todas as regras antes de alterar qualquer conta: valor estritamente positivo, contas existentes, origem diferente do destino e saldo suficiente.

```rust
use std::collections::BTreeMap;

#[derive(Debug, PartialEq, Eq)]
enum Movimento { Deposito(i64), Saque(i64), Transferencia { de: String, para: String, valor: i64 } }

fn main() {
    let mut saldos = BTreeMap::from([("Ana".to_string(), 10_000_i64), ("Bia".to_string(), 2_500)]);
    let (de, para, valor) = ("Ana", "Bia", 3_000);
    let pode = valor > 0
        && de != para
        && saldos.contains_key(para)
        && saldos.get(de).is_some_and(|&saldo| saldo >= valor);
    if pode {
        *saldos.get_mut(de).unwrap() -= valor;
        *saldos.get_mut(para).unwrap() += valor;
    }
    let historico = [
        Movimento::Deposito(10_000),
        Movimento::Saque(500),
        Movimento::Transferencia { de: de.into(), para: para.into(), valor },
    ];
    println!("{saldos:?} | {historico:?}");
}
```

O exemplo confere as duas contas antes de debitar a origem: se a de destino não existir, nenhum saldo muda. Conferir tudo antes de mexer em qualquer coisa é o que faz a transferência acontecer inteira ou não acontecer:

```figure atomic-transfer
Confira tudo antes de mexer em qualquer saldo.
```

Os `unwrap` não falham porque `pode` já garantiu que as duas existem. No exercício há mais uma conferência, a do crédito que passaria do maior `i64`.

## 3. Analisador de texto

Contar palavras em textos reais exige respeito a Unicode: letras acentuadas como `É` e `é` devem ser tratadas juntas usando `to_lowercase()` em vez de `to_ascii_lowercase()`, e pontuação nas pontas precisa sair antes da contagem.

```rust
use std::collections::HashMap;

fn main() {
    let texto = "Água, água! Café e água.";
    let mut freq: HashMap<String, usize> = HashMap::new();
    for bruta in texto.split_whitespace() {
        let limpa: String = bruta
            .trim_matches(|c: char| !c.is_alphanumeric())
            .to_lowercase();
        if !limpa.is_empty() {
            *freq.entry(limpa).or_insert(0) += 1;
        }
    }
    let mut ranking: Vec<_> = freq.into_iter().collect();
    ranking.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    println!("{ranking:?}");
}
```

Ordenar por frequência decrescente com desempate alfabético (`then_with`) garante resultado determinístico em qualquer execução.

## 4. Gerenciador de tarefas

Um gerenciador útil sobrevive ao fechamento do programa. Em vez de inventar um formato binário frágil, um formato textual simples, com uma linha por tarefa e campos separados por `|`, é legível por humanos, fácil de depurar e simples de testar em ida e volta (*round-trip*).

```rust
#[derive(Debug, PartialEq, Eq)]
struct Tarefa { id: u32, feita: bool, titulo: String }

fn serializar(t: &Tarefa) -> String {
    format!("{}|{}|{}", t.id, if t.feita { "x" } else { " " }, t.titulo)
}

fn main() {
    let t = Tarefa { id: 1, feita: true, titulo: "Escrever testes".into() };
    println!("{}", serializar(&t));
}
```

Manter o próximo ID crescendo mesmo após remoções evita reaproveitar identificadores antigos por acidente. Este formato não guarda o próximo ID: ao importar, ele recomeça do maior que está no arquivo mais um, e o ID de uma última tarefa removida antes de salvar volta a ser usado. Se isso importar, grave o contador numa linha própria.

## 5. Processador paralelo de arquivos

Quando há vários arquivos independentes para inspecionar, dividir a lista em lotes e processar cada lote em uma thread reduz o tempo total em máquinas com vários núcleos. Com `thread::spawn` e `JoinHandle`, cada trabalhadora devolve um resumo parcial sem precisar disputar um `Mutex` a cada linha lida.

```rust
use std::thread;

fn main() {
    let arquivos = [("a.txt", "um dois\ntrês"), ("b.txt", "quatro cinco seis"), ("c.txt", "sete")];
    let por_lote = arquivos.len().div_ceil(2); // no máximo dois lotes
    let mut handles = Vec::new();
    for lote in arquivos.chunks(por_lote) {
        let lote = lote.to_vec();
        handles.push(thread::spawn(move || {
            let mut parcial = Vec::new();
            for (nome, conteudo) in lote {
                parcial.push((nome, conteudo.split_whitespace().count()));
            }
            parcial
        }));
    }
    let mut totais: Vec<_> = handles.into_iter().flat_map(|h| h.join().unwrap()).collect();
    totais.sort_by_key(|(nome, _)| *nome);
    println!("{totais:?}");
}
```

Repare no padrão: cada thread recebe um lote só dela, e só no final reunimos e ordenamos o relatório.

O tamanho do lote é a divisão arredondada **para cima**, porque para baixo sobrariam arquivos. O arredondamento tem um efeito que surpreende: às vezes saem menos lotes do que as threads pedidas.

```figure chunks-to-threads
Lotes de `teto(arquivos / threads)`: às vezes sobra thread.
```

Isso não é erro, e uma lista vazia pede cuidado: `chunks(0)` entra em pânico, então trate zero arquivos antes de dividir.
