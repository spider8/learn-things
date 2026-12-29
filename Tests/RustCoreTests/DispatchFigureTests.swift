import LearnCore
import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct DispatchFigureTests {
    /// Lê as duas tabelas na memória, como o rustc do curso as monta.
    @Test(arguments: AppLanguage.allCases)
    func theTableHasTheRowsOfTheFigure(_ lang: AppLanguage) async throws {
        let shapes = DynShape.all(lang), name = lang.t("name", "nome")
        let types = shapes.map { shape in
            """
            struct \(shape.type)(f64);
            impl Shape for \(shape.type) {
                fn \(name)(&self) -> &str { "\(shape.type)" }
                fn area(&self) -> f64 { \(shape.formula) }
            }
            """
        }
        let shows = shapes.map { "show(&\($0.type)(\($0.field)), <\($0.type) as Shape>::area as fn(&\($0.type)) -> f64 as usize);" }
        let printed = try await RustProbe.lines("""
        #![allow(unused)]
        use std::f64::consts::PI;
        trait Shape { fn \(name)(&self) -> &str; fn area(&self) -> f64; }
        \(types.joined(separator: "\n"))

        fn show(shape: &dyn Shape, area: usize) {
            let (_, table): (usize, *const [usize; 5]) = unsafe { std::mem::transmute(shape) };
            let rows = unsafe { *table };
            println!("{} {} {} {:.2} {}", rows[0], rows[1], rows[2], shape.area(), size_of_val(shape));
        }

        fn main() { \(shows.joined(separator: "\n")) println!("{}", size_of::<Box<dyn Shape>>()); }
        """)
        #expect(printed == shapes.map { "\($0.rows[0].value) \($0.rows[1].value) \($0.rows[2].value) \($0.result) 8" } + ["16"])
        #expect(shapes.allSatisfy { $0.rows.filter(\.isMethod).map(\.name) == [name, "area"] })
    }
}
