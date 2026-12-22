// Usa a constante na conta, mas repete o 40 na comparação.
const TEMPO_DE_FORNO: u32 = 40;
const MINUTOS_POR_CAMADA: u32 = 3;
fn minutos_restantes(no_forno: u32) -> u32 { if no_forno > 40 { 0 } else { TEMPO_DE_FORNO - no_forno } }
fn tempo_de_preparo(camadas: u32) -> u32 { camadas * MINUTOS_POR_CAMADA }
fn tempo_total(camadas: u32, no_forno: u32) -> u32 { tempo_de_preparo(camadas) + no_forno }
