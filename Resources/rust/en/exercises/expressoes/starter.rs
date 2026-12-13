// Make it compile without using return: the last expression is the function's value.

fn rectangle_area(width: u32, height: u32) -> u32 {
    width * height;
}

fn square(x: i64) -> i64 {
    let y = x * x;
}

fn main() {
    println!("{} {}", rectangle_area(3, 4), square(-5));
}
