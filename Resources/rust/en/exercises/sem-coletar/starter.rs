fn first(v: &[i32]) -> Option<i32> {
    let all: Vec<_> = v.iter().copied().filter(|x| x % 7 == 0).collect();
    all.first().copied()
}

fn main() {
    println!("{:?}", first(&[2, 14, 7]));
}
