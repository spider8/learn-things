#[derive(Debug, PartialEq)]
enum List {
    Item(i32, Box<List>),
    End,
}

use List::{End, Item};

// Monta de trás para frente.
fn from_slice(values: &[i32]) -> List {
    let mut list = End;
    for v in values {
        list = Item(*v, Box::new(list));
    }
    list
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

fn main() {}
