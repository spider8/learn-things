// Uses a Vec, which also breaks the recursion, but it is not what the tests build.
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
