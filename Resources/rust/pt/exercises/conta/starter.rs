// Implemente a conta. Os valores são em centavos.

struct Conta {
    titular: String,
    saldo: i64,
}

impl Conta {
    fn new(titular: &str) -> Self {
        Conta { titular: String::new(), saldo: -1 }
    }

    fn depositar(&mut self, centavos: i64) {
    }

    fn sacar(&mut self, centavos: i64) -> bool {
        false
    }

    fn extrato(&self) -> String {
        String::new()
    }
}

fn main() {
    let mut conta = Conta::new("Ana");
    conta.depositar(10_000);
    let deu = conta.sacar(2_550);
    println!("{} (saque: {deu})", conta.extrato());
}
