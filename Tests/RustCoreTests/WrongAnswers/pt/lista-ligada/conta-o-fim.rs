#[derive(Debug, PartialEq)]
enum Lista {
    Item(i32, Box<Lista>),
    Fim,
}

use Lista::{Fim, Item};

fn de(valores: &[i32]) -> Lista {
    match valores {
        [] => Fim,
        [primeiro, resto @ ..] => Item(*primeiro, Box::new(de(resto))),
    }
}

// Conta o Fim como um item.
fn tamanho(lista: &Lista) -> usize {
    match lista {
        Item(_, resto) => 1 + tamanho(resto),
        Fim => 1,
    }
}

fn soma(lista: &Lista) -> i32 {
    match lista {
        Item(valor, resto) => valor + soma(resto),
        Fim => 0,
    }
}

fn main() {}
