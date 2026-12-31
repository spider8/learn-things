// Implemente os quatro métodos. O campo fica privado: a única forma de
// criar uma Temperature é pelas funções do módulo, que recusam o impossível.

mod weather {
    pub struct Temperature {
        celsius: f64,
    }

    impl Temperature {
        pub fn from_celsius(degrees: f64) -> Option<Temperature> {
            None
        }

        pub fn from_fahrenheit(degrees: f64) -> Option<Temperature> {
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
    match weather::Temperature::from_celsius(25.0) {
        Some(t) => println!("{:.1} °C = {:.1} °F", t.celsius(), t.fahrenheit()),
        None => println!("temperatura impossível"),
    }
}
