enum Entrega {
    Moto,
    Carro,
    Bicicleta,
}

fn prazo_em_minutos(e: &Entrega) -> u32 {
    match e {
        Entrega::Moto => 30,
        Entrega::Carro => 45,
        Entrega::Bicicleta => 50,
    }
}

fn taxa_em_centavos(e: &Entrega) -> u32 {
    match e {
        Entrega::Moto => 800,
        Entrega::Carro => 1_200,
        outra if matches!(outra, Entrega::Bicicleta) => 500,
        _outra => 0,
    }
}

fn main() {
    let pedido = Entrega::Bicicleta;
    println!("{} min, {} centavos", prazo_em_minutos(&pedido), taxa_em_centavos(&pedido));
}
