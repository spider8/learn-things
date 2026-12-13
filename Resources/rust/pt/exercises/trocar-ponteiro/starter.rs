fn trocar<T>(fatia: &mut [T], i: usize, j: usize) -> bool {
    let _ = (fatia, i, j);
    false
}

fn main() {
    let mut v = [10, 20, 30];
    trocar(&mut v, 0, 2);
    println!("{v:?}");
}
