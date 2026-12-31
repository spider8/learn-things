#[derive(Debug, PartialEq)]
enum List {
    Item(i32, Box<List>),
    End,
}

use List::{End, Item};

fn from_slice(values: &[i32]) -> List {
    match values {
        [] => End,
        [first, rest @ ..] => Item(*first, Box::new(from_slice(rest))),
    }
}

fn length(list: &List) -> usize {
    match list {
        Item(_, rest) => 1 + length(rest),
        End => 0,
    }
}

fn sum(list: &List) -> i32 {
    match list {
        Item(value, rest) => value + sum(rest),
        End => 0,
    }
}

fn main() {
    let list = from_slice(&[4, 8, 15]);
    println!("{:?}", list);
    println!("{} itens, soma {}", length(&list), sum(&list));
}
