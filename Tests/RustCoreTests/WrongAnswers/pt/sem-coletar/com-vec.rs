fn first(v: &[i32]) -> Option<i32> {
    let mut all = vec![];
    for &x in v {
        if x % 7 == 0 { all.push(x); }
    }
    all.first().copied()
}

fn main() {}
