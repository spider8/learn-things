// Implemente: porcentagem arredondada, e 0 quando o total é zero.

fn porcentagem(parte: u32, total: u32) -> u32 {
    parte * 100 / total
}

fn main() {
    println!("{}%", porcentagem(2, 3));
}
