// Devolve (resto, quociente).
fn dividir(dividendo: u32, divisor: u32) -> (u32, u32) { (dividendo % divisor, dividendo / divisor) }
fn ponto_medio(a: (f64, f64), b: (f64, f64)) -> (f64, f64) { ((a.0 + b.0) / 2.0, (a.1 + b.1) / 2.0) }
fn horas_e_minutos(minutos: u32) -> (u32, u32) { dividir(minutos, 60) }
