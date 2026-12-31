// Usa um Vec, que também quebra a recursão, mas não é o que os testes constroem.
struct Folder {
    name: String,
    inside: Vec<Folder>,
}

fn path(folder: &Folder) -> String {
    match folder.inside.first() {
        Some(sub) => format!("{}/{}", folder.name, path(sub)),
        None => folder.name.clone(),
    }
}

fn main() {}
