// Implement the four methods. The field stays private: the only way to
// create a Temperature is through the module's functions, which reject the impossible.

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
        None => println!("impossible temperature"),
    }
}
