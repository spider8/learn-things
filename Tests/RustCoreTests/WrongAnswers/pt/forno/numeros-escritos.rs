// 40 e 3 escritos à mão: as constantes TEMPO_DE_FORNO e MINUTOS_POR_CAMADA sobram.
const TEMPO_DE_FORNO: u32 = 40;
const MINUTOS_POR_CAMADA: u32 = 3;
fn minutos_restantes(no_forno: u32) -> u32 { 40u32.saturating_sub(no_forno) }
fn tempo_de_preparo(camadas: u32) -> u32 { camadas * 3 }
fn tempo_total(camadas: u32, no_forno: u32) -> u32 { tempo_de_preparo(camadas) + no_forno }
