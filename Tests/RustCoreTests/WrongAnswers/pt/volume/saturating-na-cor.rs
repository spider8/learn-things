// A cor para em 255 em vez de dar a volta.
fn aumentar(volume: u8, passo: u8) -> u8 { volume.saturating_add(passo) }
fn diminuir(volume: u8, passo: u8) -> u8 { volume.saturating_sub(passo) }
fn proxima_cor(cor: u8) -> u8 { cor.saturating_add(1) }
