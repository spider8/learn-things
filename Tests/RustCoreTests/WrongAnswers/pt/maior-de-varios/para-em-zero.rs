macro_rules! maior {
    ($_unico:expr) => { 0 };
    ($primeiro:expr, $($resto:expr),+) => {{
        let a = $primeiro;
        let b = maior!($($resto),+);
        if a > b { a } else { b }
    }};
}

fn main() {
    println!("{}", maior!(3, 9, 4));
}
