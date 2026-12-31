// Implemente as funções da lista encadeada. A recursão é o caminho natural.

#[derive(Debug, PartialEq)]
enum List {
    Item(i32, Box<List>),
    End,
}

use List::{End, Item};

fn from_slice(values: &[i32]) -> List {
    End
}

fn length(list: &List) -> usize {
    0
}

fn sum(list: &List) -> i32 {
    0
}

fn main() {
    let list = from_slice(&[4, 8, 15]);
    println!("{:?}", list);
    println!("{} itens, soma {}", length(&list), sum(&list));
}
