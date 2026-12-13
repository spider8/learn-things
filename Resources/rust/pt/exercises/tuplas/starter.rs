// Implemente as três funções; cada uma devolve uma tupla.

fn dividir(dividendo: u32, divisor: u32) -> (u32, u32) {
    (0, 0)
}

fn ponto_medio(a: (f64, f64), b: (f64, f64)) -> (f64, f64) {
    (0.0, 0.0)
}

fn horas_e_minutos(minutos: u32) -> (u32, u32) {
    (0, 0)
}

fn main() {
    let (q, r) = dividir(17, 5);
    println!("17 / 5 = {q}, resto {r}");
    println!("{:?}", ponto_medio((0.0, 0.0), (4.0, 2.0)));
    println!("{:?}", horas_e_minutos(135));
}
