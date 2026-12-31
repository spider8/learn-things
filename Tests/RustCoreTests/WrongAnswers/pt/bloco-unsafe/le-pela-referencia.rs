fn read_ref(value: &i32) -> i32 {
    *value
}

fn main() {
    let n = 42;
    println!("{}", read_ref(&n));
}
