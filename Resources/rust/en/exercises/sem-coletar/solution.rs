fn first(v: &[i32]) -> Option<i32> {
    v.iter().copied().find(|x| x % 7 == 0)
}

fn main() {
    println!("{:?}", first(&[2, 14, 7]));
}
