fn trocar<T>(itens: &mut [T], i: usize, j: usize) -> bool {
    let _ = (itens, i, j);
    false
}

fn main() {
    let mut v = [10, 20, 30];
    trocar(&mut v, 0, 2);
    println!("{v:?}");
}
