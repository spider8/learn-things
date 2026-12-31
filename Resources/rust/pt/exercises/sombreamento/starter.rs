// Faça compilar com sombreamento: um let novo para cada etapa, sem mut.

fn read_number(text: &str) -> i32 {
    let input = text;
    input = input.trim();
    input = input.parse::<i32>().unwrap();
    input
}

fn main() {
    println!("{}", read_number("  42 "));
}
