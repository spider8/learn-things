use std::io::{self, BufRead};
use playground::QuadroTarefas;

fn main() {
    let mut quadro = QuadroTarefas::new();
    for linha in io::stdin().lock().lines().map_while(Result::ok) {
        let linha = linha.trim();
        if let Some(titulo) = linha.strip_prefix("add ") {
            if let Some(id) = quadro.adicionar(titulo) {
                println!("criada #{id}: {titulo}");
            }
        } else if let Some(raw) = linha.strip_prefix("done ") {
            if let Ok(id) = raw.trim().parse::<u32>() {
                println!("concluída #{id}: {}", quadro.concluir(id));
            }
        } else if let Some(raw) = linha.strip_prefix("rm ") {
            if let Ok(id) = raw.trim().parse::<u32>() {
                println!("removida #{id}: {}", quadro.remover(id));
            }
        }
    }
    let salvo = quadro.exportar();
    println!("--- Texto exportado ---\n{salvo}");
    let recarregado = QuadroTarefas::importar(&salvo).unwrap();
    println!("Pendentes após recarregar: {}", recarregado.pendentes().len());
}
