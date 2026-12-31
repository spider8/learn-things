import Foundation

/// O join entre `customers_g` e `orders_g` do capítulo 15, visto pelo planner: quanto custa cada método conforme o
/// número de clientes que passam no filtro. Os custos são do servidor, um ponto por tamanho; `PlannerFigureTests` mede
/// todos de novo.
public enum JoinCosts {
    public enum Method: String, CaseIterable, Sendable { case nestedLoop = "Nested Loop", hashJoin = "Hash Join" }

    public struct Point: Sendable { public let rows: Int, hash: Double, nested: Double }

    public static let points: [Point] = [
        (20, 6513, 2731), (50, 6514, 3302), (100, 6514, 4169), (150, 6515, 4947), (200, 6516, 5654), (250, 6516, 6296),
        (300, 6517, 6879), (400, 6518, 7916), (500, 6519, 8801), (700, 6522, 10243), (1000, 6526, 11026), (1500, 6532, 11291),
        (2000, 6538, 11556), (3000, 6551, 12086), (5000, 6576, 13146), (7000, 6601, 14206), (10000, 6638, 15796), (20000, 6763, 21096),
    ].map { Point(rows: $0.0, hash: $0.1, nested: $0.2) }

    /// O custo entre dois pontos medidos, em linha reta.
    public static func cost(_ method: Method, rows: Double) -> Double {
        let value = { (p: Point) in method == .hashJoin ? p.hash : p.nested }
        let next = min(max(points.firstIndex { Double($0.rows) >= rows } ?? points.count - 1, 1), points.count - 1)
        let a = points[next - 1], b = points[next]
        let part = (rows - Double(a.rows)) / Double(b.rows - a.rows)
        return value(a) + (value(b) - value(a)) * part
    }

    public static func choice(rows: Double) -> Method { cost(.nestedLoop, rows: rows) < cost(.hashJoin, rows: rows) ? .nestedLoop : .hashJoin }

    /// Onde as duas curvas se encontram.
    public static let crossing = (20...20_000).first { choice(rows: Double($0)) == .hashJoin }!

    /// `city = 'Cidade 07' AND state = 'SC'`: o que o planner espera sem e com estatística do par, e o que existe.
    public static let blindRows = 189, informedRows = 2003, realRows = 2000
    /// As linhas que o join devolve, e as que o planner espera sem a estatística.
    public static let joined = 4134, joinedGuess = 378

    /// As páginas que cada método lê quando roda com os 2.000 clientes.
    public static func pages(_ method: Method) -> Int { method == .nestedLoop ? 10_933 : 2_497 }
    public static func innerRuns(_ method: Method) -> Int { method == .nestedLoop ? realRows : 1 }

    /// Os primeiros clientes que o `Seq Scan` entrega, com os pedidos de cada um.
    public static let first: [(client: Int, orders: Int)] = [(7, 413), (57, 97), (107, 64)]
}

/// As 100 mil linhas de `customers_g` numa grade de cidade por UF, e quantas o planner espera em cada célula conforme o
/// que foi coletado.
public enum CityStateGrid {
    public enum Knowledge: String, CaseIterable, Sendable { case columns, dependencies, mcv, table }

    public static let states = ["SP", "RJ", "MG", "PR", "RS", "BA", "PE", "SC", "GO", "DF"]
    public static let rows = 100_000, cities = 50, perCity = 2_000

    public static func name(_ city: Int) -> String { "Cidade " + (city < 10 ? "0" : "") + "\(city)" }
    /// Cada cidade mora numa UF só.
    public static func state(of city: Int) -> Int { city % states.count }

    /// - Parameters:
    ///   - city: de 0 a 49.
    ///   - state: a posição em `states`.
    public static func count(_ knowledge: Knowledge, city: Int, state: Int) -> Int {
        let real = self.state(of: city) == state
        switch knowledge {
        // 2% das linhas são da cidade e 10% são da UF.
        case .columns: return rows / cities / states.count
        // A cidade determina a UF: vale a fração da cidade, seja qual for a UF pedida.
        case .dependencies: return perCity
        // A lista guarda os 50 pares que existem; um par fora dela recebe o mínimo.
        case .mcv: return real ? perCity : 1
        case .table: return real ? perCity : 0
        }
    }
}

/// A conta que o PostgreSQL faz na 6ª execução de um statement preparado: o plano genérico entra se custar menos que a
/// média dos cinco customizados. O preço de planejar entra só nos customizados.
public struct PlanCacheRule: Equatable, Sendable {
    public enum Status: String, CaseIterable, Sendable {
        case entregue, pago, pendente, estornado

        /// O custo e as linhas esperadas de `SELECT sum(value) FROM orders_g WHERE status = …`, com o valor à vista.
        public var cost: Double {
            switch self {
            case .entregue: 4607
            case .pago: 1972
            case .pendente: 1856
            case .estornado: 273
            }
        }
        public var expected: Int {
            switch self {
            case .entregue: 180_307
            case .pago: 11_953
            case .pendente: 7_527
            case .estornado: 213
            }
        }
        public var real: Int {
            switch self {
            case .entregue: 180_000
            case .pago: 12_000
            case .pendente: 7_800
            case .estornado: 200
            }
        }
        public var node: String {
            switch self {
            case .entregue: "Seq Scan"
            case .pago, .pendente: "Bitmap Heap Scan"
            case .estornado: "Index Scan"
            }
        }
    }

    public static let genericCost = 2970.0, genericRows = 50_000, genericNode = "Bitmap Heap Scan"
    public static let planningCost = 5.0

    public var runs: [Status]

    public init(_ runs: [Status]) { self.runs = runs }

    public var average: Double { runs.reduce(0) { $0 + $1.cost } / Double(runs.count) + Self.planningCost }
    public var goesGeneric: Bool { Self.genericCost < average }
}

/// O que o `ANALYZE` guardou de duas colunas de `orders_g`, e a estimativa que sai dali: o histograma de `value` e a
/// lista dos mais comuns de `customer_id`. A amostra é a de uma instalação; a conta é a do servidor.
public enum OrderStatistics {
    public static let rows = 200_000

    public static let bounds: [Double] = [
        1.01, 10.94, 20.32, 30.61, 41.07, 51.65, 62.59, 72.88, 83.62, 93.07, 104.16, 113.78, 124.15, 134.56, 143.87, 153.57, 163.89, 173.79, 184.01, 194.36,
        204.18, 213.53, 223.67, 234.30, 244.09, 254.74, 266.01, 276.21, 286.11, 295.92, 306.13, 315.84, 326.02, 336.03, 345.13, 355.18, 364.99, 374.95, 384.66, 393.75,
        403.50, 413.67, 423.11, 433.16, 442.19, 451.98, 462.70, 472.40, 482.16, 492.05, 501.55, 511.99, 521.87, 531.14, 540.71, 551.24, 562.13, 572.52, 582.66, 592.15,
        601.99, 610.99, 621.57, 631.57, 641.38, 651.26, 660.64, 671.59, 681.63, 691.39, 701.19, 711.29, 721.61, 731.48, 741.60, 751.80, 761.29, 771.21, 780.99, 790.19,
        799.34, 809.69, 819.23, 830.22, 839.83, 850.60, 861.96, 871.73, 881.64, 891.35, 901.18, 910.96, 920.91, 931.33, 941.34, 951.08, 960.54, 970.49, 980.14, 990.26,
        1000.86,
    ]

    public struct Cut: Equatable, Sendable {
        /// Os baldes inteiros à esquerda do valor, e quanto do balde seguinte ele corta.
        public let full: Int
        public let part: Double
        public let estimate: Int
    }

    /// `value < x`: baldes inteiros, mais a fração do balde cortado.
    public static func below(_ x: Double, bounds: [Double] = bounds) -> Cut {
        let buckets = bounds.count - 1
        guard x > bounds[0] else { return Cut(full: 0, part: 0, estimate: 0) }
        guard x < bounds[buckets] else { return Cut(full: buckets, part: 0, estimate: rows) }
        let full = bounds.lastIndex { $0 <= x }!
        let part = (x - bounds[full]) / (bounds[full + 1] - bounds[full])
        return Cut(full: full, part: part, estimate: Int(((Double(full) + part) / Double(buckets) * Double(rows)).rounded()))
    }

    /// Quantas linhas têm `value < x`: os valores vão de 1,00 a 1.000,99, de centavo em centavo, com duas linhas em cada.
    public static func realBelow(_ x: Double) -> Int { min(max(Int(((x - 1) * 100).rounded()), 0), 100_000) * 2 }

    // MARK: customer_id

    /// Os 100 clientes mais comuns da amostra, com quantas das 30 mil linhas lidas eram de cada um.
    public static let common: [Int: Int] = [
        1: 632, 2: 172, 3: 117, 4: 93, 5: 82, 7: 67, 6: 66, 9: 51, 14: 46, 19: 44, 8: 43, 12: 43, 11: 42, 10: 39,
        13: 38, 18: 36, 28: 35, 15: 33, 23: 33, 29: 32, 24: 31, 26: 31, 17: 30, 30: 28, 16: 27, 20: 27, 22: 27, 31: 26,
        34: 25, 21: 23, 41: 21, 51: 21, 35: 20, 42: 20, 46: 20, 62: 20, 38: 19, 58: 19, 59: 19, 32: 18, 33: 18, 50: 18,
        54: 18, 25: 17, 36: 17, 47: 17, 49: 17, 55: 17, 82: 17, 27: 16, 44: 16, 60: 16, 65: 16, 78: 16, 84: 16, 40: 15,
        43: 15, 45: 15, 61: 15, 70: 15, 71: 15, 73: 15, 95: 15, 72: 14, 74: 14, 88: 14, 37: 13, 52: 13, 56: 13, 63: 13,
        64: 13, 67: 13, 123: 13, 229: 13, 75: 12, 80: 12, 109: 12, 110: 12, 114: 12, 115: 12, 129: 12, 138: 12, 39: 11, 48: 11,
        53: 11, 57: 11, 93: 11, 97: 11, 103: 11, 104: 11, 111: 11, 118: 11, 134: 11, 154: 11, 160: 11, 195: 11, 220: 11, 234: 11,
        66: 10, 68: 10,
    ]
    public static let sampled = 30_000
    /// `n_distinct` = -0,22137: a fração das linhas que o `ANALYZE` acha que são clientes diferentes.
    public static let distinct = 0.22137 * Double(rows)

    /// Quantos pedidos cada cliente tem. O cliente é o cubo de um número espalhado por igual entre 0 e 1.
    public static let orders: [Int] = {
        var counts = [Int](repeating: 0, count: 100_001)
        for k in 0..<rows { counts[1 + Int((pow(Double(k) / Double(rows), 3) * 100_000).rounded(.down))] += 1 }
        return counts
    }()

    /// - full: com `SET STATISTICS 1000`, a amostra é a tabela inteira e a lista tem mil clientes, todos com a conta exata.
    public static func expected(client: Int, full: Bool) -> Int {
        if full { return orders[client] >= 15 ? orders[client] : 2 }
        if let count = common[client] { return Int((Double(count) / Double(sampled) * Double(rows)).rounded()) }
        let rest = 1 - Double(common.values.reduce(0, +)) / Double(sampled)
        return Int((rest / (distinct - Double(common.count)) * Double(rows)).rounded())
    }
}
