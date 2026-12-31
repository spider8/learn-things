fn safe_swap<T>(slice: &mut [T], i: usize, j: usize) -> bool {
    let _ = (slice, i, j);
    false
}

fn main() {
    let mut v = [10, 20, 30];
    safe_swap(&mut v, 0, 2);
    println!("{v:?}");
}
