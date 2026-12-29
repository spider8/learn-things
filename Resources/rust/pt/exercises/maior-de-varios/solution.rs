macro_rules! maior {
    ($unico:expr) => { $unico };
    ($primeiro:expr, $($resto:expr),+) => {{
        let a = $primeiro;
        let b = maior!($($resto),+);
        if a > b { a } else { b }
    }};
}

fn main() {
    println!("{}", maior!(3, 9, 4));
}
