struct Registro {
    nome: String,
    ativo: bool,
    pontos: i32,
}

fn escapar_string(s: &str) -> String {
    let _ = s;
    String::new()
}

fn para_json(r: &Registro) -> String {
    let _ = (&r.nome, r.ativo, r.pontos);
    String::new()
}

fn main() {
    let r = Registro { nome: "Ana".into(), ativo: true, pontos: 10 };
    println!("{}", para_json(&r));
}
