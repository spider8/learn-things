enum Entrega {
    Moto,
    Carro,
    Bicicleta,
}

// O _ esconde a bicicleta num valor que não é o dela.
fn prazo_em_minutos(e: &Entrega) -> u32 {
    match e {
        Entrega::Moto => 30,
        _ => 45,
    }
}

fn taxa_em_centavos(e: &Entrega) -> u32 {
    match e {
        Entrega::Moto => 800,
        _ => 1_200,
    }
}

fn main() {}
