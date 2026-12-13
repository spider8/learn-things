macro_rules! local_double {
    ($v:expr) => {{
        let x = 10;
        $v * 2 + x
    }};
}

fn main() {
    let x = 3;
    let y = local_double!(x);
    println!("{x} {y}");
}
