// Continua mudando a mesma variável, em vez de criar outra com let.
fn read_number(text: &str) -> i32 {
    let mut input = text;
    input = input.trim();
    input.parse().unwrap()
}
