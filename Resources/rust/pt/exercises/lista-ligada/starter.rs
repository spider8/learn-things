// Implemente as funções da lista encadeada. A recursão é o caminho natural.

#[derive(Debug, PartialEq)]
enum Lista {
    Item(i32, Box<Lista>),
    Fim,
}

use Lista::{Fim, Item};

fn de(valores: &[i32]) -> Lista {
    Fim
}

fn tamanho(lista: &Lista) -> usize {
    0
}

fn soma(lista: &Lista) -> i32 {
    0
}

fn main() {
    let lista = de(&[4, 8, 15]);
    println!("{:?}", lista);
    println!("{} itens, soma {}", tamanho(&lista), soma(&lista));
}
