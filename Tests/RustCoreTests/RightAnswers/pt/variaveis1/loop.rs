// O mesmo contador, com loop e break.
fn count_to(n: u32) -> u32 {
    let mut counter = 0;
    loop {
        if counter == n {
            break counter;
        }
        counter += 1;
    }
}
