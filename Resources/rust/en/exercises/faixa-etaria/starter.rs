fn group(age: u32) -> &'static str {
    match age {
        0..=12 => "child",
        0..=17 => "minor",
        13..=19 => "teen",
        _ => "adult",
    }
}

fn main() {
    println!("{}", group(17));
}
