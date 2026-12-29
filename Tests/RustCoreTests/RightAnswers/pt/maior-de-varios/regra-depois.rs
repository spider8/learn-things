macro_rules! maior {
    ($primeiro:expr, $($resto:expr),+) => {{
        let a = $primeiro;
        let b = maior!($($resto),+);
        if a > b { a } else { b }
    }};
    ($unico:expr) => { $unico };
}

fn main() {
    println!("{}", maior!(3, 9, 4));
}
