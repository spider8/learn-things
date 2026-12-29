macro_rules! largest {
    ($first:expr, $($rest:expr),+) => {{
        let a = $first;
        let b = largest!($($rest),+);
        if a > b { a } else { b }
    }};
    ($only:expr) => { $only };
}

fn main() {
    println!("{}", largest!(3, 9, 4));
}
