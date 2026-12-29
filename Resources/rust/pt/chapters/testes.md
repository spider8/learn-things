## Comece por uma pergunta

Uma caixa de correio aceita no máximo 10 mensagens. Ela deve aceitar uma nova mensagem quando já tem 9? E quando tem 10? Uma única troca de `<` por `<=` muda a segunda resposta. Um bom teste torna essa diferença visível.

Escreva primeiro a regra em palavras. Escolha a entrada que distingue dois comportamentos e calcule a resposta esperada sem chamar a própria função. Só então escreva o teste.

## Seu primeiro teste

Execute o bloco abaixo. A primeira linha pede ao app que compile com `rustc --test`. O Rust monta um programa que encontra as funções marcadas com `#[test]` e mostra o resultado de cada uma. A diretiva funciona também no Rascunho.

```rust,playground
// rustc --test
fn aceita(usadas: usize, capacidade: usize) -> bool {
    usadas < capacidade
}

#[test]
fn ultima_vaga() {
    assert!(aceita(9, 10));
}

#[test]
fn cheia() {
    assert!(!aceita(10, 10));
}
```

O que o `rustc --test` faz é trocar o `main` do programa por outro, escrito por ele, que chama cada função marcada. Um teste passa se a função terminar sem entrar em pânico, e é só isso: `assert!` é uma macro que entra em pânico quando a condição é falsa.

Cada teste roda na sua própria thread, vários ao mesmo tempo. Dois testes que gravam no mesmo arquivo se atrapalham, e nenhum pode contar com o que outro fez antes.

Abra no Rascunho. Mude `<` para `<=` e execute de novo. Só `cheia` deve falhar. Leia o nome, a linha e a expressão que falhou. Restaure a comparação e acrescente um caso para uma caixa de capacidade zero.

## O que a asserção observa

`assert!` recebe uma condição. `assert_eq!` compara dois valores e mostra ambos quando diferem. Aqui escrevemos o obtido à esquerda e o esperado à direita. Na mensagem de falha, `left` é o que o código deu e `right`, o que se esperava. `assert_ne!` confirma que os valores diferem.

Uma operação pode devolver o resultado certo e deixar o objeto no estado errado. Ao remover o último item, confira tanto o retorno quanto o que sobrou.

```rust
// rustc --test
#[test]
fn tirar_ultimo() {
    let mut fila = vec![4, 8];
    let ultimo = fila.pop();
    assert_eq!(ultimo, Some(8));
    assert_eq!(fila, [4]);
}
```

```memoria
--- vec![4, 8]
tirar_ultimo
  fila: -> a  len 2
heap
  a: [4 8]
--- pop()
tirar_ultimo
  fila: -> a  len 1
  ultimo: Some(8)
heap
  a: [4 ·]
```

O ponto indica espaço fora do comprimento atual. `pop` diminui o comprimento e preserva a capacidade. Um teste de comportamento só precisa conferir o que a operação promete.

## Testes unitários no módulo

`#[cfg(test)]` inclui o módulo quando o compilador cria a suíte de testes. O módulo filho pode chamar funções privadas do pai com `use super::*;`. Mantenha os dados de preparação dentro de cada teste, já que eles rodam juntos e em qualquer ordem.

```rust
// rustc --test
fn porta(s: &str) -> Result<u16, &'static str> {
    s.parse::<u16>().map_err(|_| "inválida")
}

#[cfg(test)]
mod testes {
    use super::*;

    #[test]
    fn limites() {
        for (entrada, esperado) in [("0", Ok(0)), ("65535", Ok(65535)), ("65536", Err("inválida"))] {
            assert_eq!(porta(entrada), esperado, "entrada = {entrada}");
        }
    }

    #[test]
    fn vazia() {
        assert_eq!(porta(""), Err("inválida"));
    }
}
```

## Erros esperados

Quando a função promete `Err`, compare a variante de erro diretamente. Reserve `#[should_panic]` para um pânico previsto pelo contrato. O trecho em `expected` evita que outro pânico faça o teste passar por acidente.

```rust
// rustc --test
#[test]
#[should_panic(expected = "fila vazia")]
fn sem_item() {
    let mut fila: Vec<u8> = Vec::new();
    fila.pop().expect("fila vazia");
}
```

## Teste o próprio teste

Imagine que a função de capacidade sempre devolvesse `true`. Qual teste perceberia? E se ela recusasse uma caixa com oito mensagens? Um teste só enxerga as entradas que ele usa. Escolha as suas e veja quais versões erradas escapam:

```figure boundary-mutants
Escolha as entradas do teste e veja que versões erradas ele deixa passar.
```

Os erros de comparação moram na **fronteira**, o ponto em que a resposta muda. Dez entradas no meio da faixa dão a mesma resposta em todas as versões. Uma de cada lado da fronteira vale mais que as dez.

Há um engano que nenhuma entrada conserta: calcular o esperado com a própria função, como em `assert_eq!(aceita(9, 10), aceita(9, 10))`. As duas contas erram juntas, e o teste nunca falha. O esperado é um valor escrito por você, a partir da regra.

Nos exercícios, a função recebida como parâmetro pode conter um desses defeitos. O tipo `fn(usize, usize) -> bool` aceita uma função com duas entradas e uma saída booleana. Use asserções dentro da função de verificação. O corretor a chama com uma implementação correta e depois com versões erradas.

## Do Rascunho ao Cargo

Fora do app, crie uma biblioteca com `cargo new --lib correio`. Coloque a função do primeiro exemplo em `src/lib.rs` com `pub fn aceita`. Mantenha os testes unitários junto dela. Um arquivo em `tests/` é compilado como uma crate separada e enxerga a API pública, como um cliente da biblioteca. Crie `tests/capacidade.rs` com este conteúdo.

```rust,ignore
use correio::aceita;

#[test]
fn sem_espaco() {
    assert!(!aceita(0, 0));
}
```

```console
$ cd correio
$ cargo test
$ cargo test cheia
$ cargo test --test capacidade
```

O primeiro comando de teste roda a suíte. O segundo filtra pelo nome. O último seleciona o arquivo de integração. O que vem depois de `--` vai para o programa de testes. `cargo test -- --test-threads=1` roda um teste de cada vez, e `cargo test -- --nocapture` mostra o que os testes que passam imprimem, que normalmente fica escondido.

O `cargo test` roda ainda uma terceira coisa: os exemplos da documentação. Um bloco de código dentro de um comentário `///` é compilado e executado como um teste, e assim o exemplo que o leitor copia não envelhece sem ninguém ver:

```rust,ignore
/// Diz se ainda cabe uma mensagem.
///
/// ```
/// use correio::aceita;
/// assert!(aceita(9, 10));
/// ```
pub fn aceita(usadas: usize, capacidade: usize) -> bool {
    usadas < capacidade
}
```

Experimente mudar a regra, observar uma falha e só então consertar. Guarde o caso que encontrou o defeito como teste de regressão.
