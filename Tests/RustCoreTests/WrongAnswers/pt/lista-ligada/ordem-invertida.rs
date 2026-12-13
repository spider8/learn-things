#[derive(Debug, PartialEq)]
enum Lista {
    Item(i32, Box<Lista>),
    Fim,
}

use Lista::{Fim, Item};

// Monta de trás para frente.
fn de(valores: &[i32]) -> Lista {
    let mut lista = Fim;
    for v in valores {
        lista = Item(*v, Box::new(lista));
    }
    lista
}

fn tamanho(lista: &Lista) -> usize {
    match lista {
        Item(_, resto) => 1 + tamanho(resto),
        Fim => 0,
    }
}

fn soma(lista: &Lista) -> i32 {
    match lista {
        Item(valor, resto) => valor + soma(resto),
        Fim => 0,
    }
}

fn main() {}
