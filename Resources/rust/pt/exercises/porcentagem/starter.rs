// Implemente: porcentagem arredondada, e 0 quando o total é zero.

fn percentage(part: u32, total: u32) -> u32 {
    part * 100 / total
}

fn main() {
    println!("{}%", percentage(2, 3));
}
