// Implemente os quatro métodos. O campo fica privado: a única forma de
// criar uma Temperatura é pelas funções do módulo, que recusam o impossível.

mod clima {
    pub struct Temperatura {
        celsius: f64,
    }

    impl Temperatura {
        pub fn de_celsius(graus: f64) -> Option<Temperatura> {
            None
        }

        pub fn de_fahrenheit(graus: f64) -> Option<Temperatura> {
            None
        }

        pub fn celsius(&self) -> f64 {
            0.0
        }

        pub fn fahrenheit(&self) -> f64 {
            0.0
        }
    }
}

fn main() {
    match clima::Temperatura::de_celsius(25.0) {
        Some(t) => println!("{:.1} °C = {:.1} °F", t.celsius(), t.fahrenheit()),
        None => println!("temperatura impossível"),
    }
}
