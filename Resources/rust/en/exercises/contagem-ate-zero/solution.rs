fn count_down(n: u32) -> Vec<u32> {
    let mut numbers = Vec::new();
    for i in (0..=n).rev() {
        numbers.push(i);
    }
    numbers
}

fn main() {
    println!("{:?}", count_down(3));
}
