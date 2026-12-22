// The same counter, with while.
fn count_to(n: u32) -> u32 {
    let mut counter: u32 = 0;
    while counter < n {
        counter = counter + 1;
    }
    counter
}
