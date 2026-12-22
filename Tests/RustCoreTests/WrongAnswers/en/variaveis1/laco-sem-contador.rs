// The loop is still there, but it counts nothing: the declaration was not fixed.
fn count_to(n: u32) -> u32 {
    let counter = 0;
    for _ in 0..n {
        let _ = counter + 1;
    }
    n
}
