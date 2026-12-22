// Limita o tempo de forno, e o preparo reaproveita o total.
const TEMPO_DE_FORNO: u32 = 40;
const MINUTOS_POR_CAMADA: u32 = 3;
fn minutos_restantes(no_forno: u32) -> u32 { TEMPO_DE_FORNO - no_forno.min(TEMPO_DE_FORNO) }
fn tempo_de_preparo(camadas: u32) -> u32 { tempo_total(camadas, 0) }
fn tempo_total(camadas: u32, no_forno: u32) -> u32 { camadas * MINUTOS_POR_CAMADA + no_forno }
fn main() {
    for camadas in 3..5 {
        println!("{}", tempo_de_preparo(camadas));
    }
}
