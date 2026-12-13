// Implemente sem estourar: pare nos limites, ou dê a volta onde o enunciado pede.

fn aumentar(volume: u8, passo: u8) -> u8 {
    volume + passo
}

fn diminuir(volume: u8, passo: u8) -> u8 {
    volume - passo
}

fn proxima_cor(cor: u8) -> u8 {
    cor + 1
}

fn main() {
    println!("{}", aumentar(250, 10));
}
