fn main() {
    let mut cidades = vec![String::from("Recife"), String::from("Belém")];
    let primeira = &cidades[0];
    println!("primeira: {primeira}");
    cidades.push(String::from("Manaus"));
    println!("{} cidades", cidades.len());
}
