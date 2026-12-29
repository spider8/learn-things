fn count_down(n: u32) -> Vec<u32> {
    let mut numbers = Vec::new();
    let mut i = n;
    while i != u32::MAX {
        numbers.push(i);
        i -= 1;
    }
    numbers
}

fn main() {
    println!("{:?}", count_down(3));
}
