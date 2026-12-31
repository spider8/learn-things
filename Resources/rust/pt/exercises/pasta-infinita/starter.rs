// Faça compilar: uma Folder contém outra Folder.

struct Folder {
    name: String,
    inside: Option<Folder>,
}

fn path(folder: &Folder) -> String {
    match &folder.inside {
        Some(sub) => format!("{}/{}", folder.name, path(sub)),
        None => folder.name.clone(),
    }
}

fn main() {
    let photos = Folder { name: String::from("photos"), inside: None };
    println!("{}", path(&photos));
}
