fn pedido(s: &str) -> Result<(&str, u16), &'static str> {
    Err("formato")
}

fn main() {
    println!("{:?}", pedido("kiwi:3"));
}
