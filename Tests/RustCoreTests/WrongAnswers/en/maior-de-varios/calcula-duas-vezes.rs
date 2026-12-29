macro_rules! largest {
    ($only:expr) => { $only };
    ($first:expr, $($rest:expr),+) => {{
        if $first > largest!($($rest),+) { $first } else { largest!($($rest),+) }
    }};
}

fn main() {
    println!("{}", largest!(3, 9, 4));
}
