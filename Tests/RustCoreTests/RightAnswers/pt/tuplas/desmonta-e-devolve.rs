fn dividir(dividendo: u32, divisor: u32) -> (u32, u32) {
    (dividendo / divisor, dividendo % divisor)
}

fn ponto_medio(a: (f64, f64), b: (f64, f64)) -> (f64, f64) {
    let (x1, y1) = a;
    let (x2, y2) = b;
    ((x1 + x2) / 2.0, (y1 + y2) / 2.0)
}

fn horas_e_minutos(minutos: u32) -> (u32, u32) {
    let (horas, resto) = dividir(minutos, 60);
    (horas, resto)
}

fn main() {
    let (q, r) = dividir(17, 5);
    println!("17 / 5 = {q}, resto {r}");
    println!("{:?}", ponto_medio((0.0, 0.0), (4.0, 2.0)));
    println!("{:?}", horas_e_minutos(135));
}
