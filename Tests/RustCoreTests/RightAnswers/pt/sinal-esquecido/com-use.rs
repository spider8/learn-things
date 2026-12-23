enum Entrega {
    Moto,
    Carro,
    Bicicleta,
}

use Entrega::*;

fn prazo_em_minutos(e: &Entrega) -> u32 {
    match e {
        Moto => 30,
        Carro => 45,
        Bicicleta => 50,
    }
}

fn taxa_em_centavos(e: &Entrega) -> u32 {
    match e {
        Moto => 800,
        Carro => 1_200,
        Bicicleta => 500,
    }
}

fn main() {
    let pedido = Bicicleta;
    println!("{} min, {} centavos", prazo_em_minutos(&pedido), taxa_em_centavos(&pedido));
}
