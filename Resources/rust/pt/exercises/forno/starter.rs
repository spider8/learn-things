// Implemente as três funções usando as constantes.

const TEMPO_DE_FORNO: u32 = 40;
const MINUTOS_POR_CAMADA: u32 = 3;

fn minutos_restantes(no_forno: u32) -> u32 {
    TEMPO_DE_FORNO - no_forno
}

fn tempo_de_preparo(camadas: u32) -> u32 {
    0
}

fn tempo_total(camadas: u32, no_forno: u32) -> u32 {
    0
}

fn main() {
    println!("faltam {} minutos", minutos_restantes(30));
    println!("preparo: {} minutos", tempo_de_preparo(4));
    println!("até agora: {} minutos", tempo_total(4, 30));
}
