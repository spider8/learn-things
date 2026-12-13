fn evens(a: i16, b: i16) -> usize {
    let mut i = a as i32;
    let mut n = 0;
    while i <= b as i32 {
        if i % 2 == 0 { n += 1; }
        i += 1;
    }
    n
}

fn main() {
    println!("{}", evens(-2, 2));
}
