// Compara antes de subtrair, e o total faz a própria conta.
const TEMPO_DE_FORNO: u32 = 40;
const MINUTOS_POR_CAMADA: u32 = 3;
fn minutos_restantes(no_forno: u32) -> u32 {
    if no_forno >= TEMPO_DE_FORNO { 0 } else { TEMPO_DE_FORNO - no_forno }
}
fn tempo_de_preparo(camadas: u32) -> u32 { MINUTOS_POR_CAMADA * camadas }
fn tempo_total(camadas: u32, no_forno: u32) -> u32 { MINUTOS_POR_CAMADA * camadas + no_forno }
fn main() {
    println!("{} {}", minutos_restantes(40), tempo_total(3, 40));
}
