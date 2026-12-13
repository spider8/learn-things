struct Pasta {
    nome: String,
    dentro: Option<Box<Pasta>>,
}

fn caminho(pasta: &Pasta) -> String {
    match &pasta.dentro {
        Some(sub) => format!("{}/{}", pasta.nome, caminho(sub)),
        None => pasta.nome.clone(),
    }
}

fn main() {
    let fotos = Pasta { nome: String::from("fotos"), dentro: None };
    println!("{}", caminho(&fotos));
}
