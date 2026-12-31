fn main() {
    let mut cities = vec![String::from("Recife"), String::from("Belém")];
    let first = &cities[0];
    println!("primeira: {first}");
    cities.push(String::from("Manaus"));
    println!("{} cidades", cities.len());
}
