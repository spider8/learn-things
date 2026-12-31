use playground::Temperature;

fn main() {
    let t = Temperature::celsius(25.0);
    println!("{:.1} °C = {:.1} °F", t.as_celsius(), t.as_fahrenheit());
}
