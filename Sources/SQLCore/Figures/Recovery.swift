/// Voltar a um instante: o backup de onde se parte, o WAL que falta aplicar e onde a recuperação para.
package struct Recovery: Hashable, Sendable {
    /// O acidente fecha a semana; o tempo é contado em minutos desde o primeiro backup.
    package static let day = 24 * 60, accident = 7 * day
    /// Os números do capítulo: 2 TB a 400 MB/s, e 600 GB de WAL por semana a 120 MB/s.
    package static let base = 2.0 * 1024 * 1024, copySpeed = 400.0, weekOfWAL = 600.0 * 1024, replaySpeed = 120.0
    package static let targets = [-3 * day, -2 * day, -day - 60, -12 * 60, -60, -1, 1]

    package var backupEvery = 7
    package var target = -1
    /// O dia de WAL que sumiu do arquivo.
    package var missingDay: Int?

    package init() {}

    package var goal: Int { Self.accident + target }
    package var backups: [Int] { stride(from: 0, to: 7, by: backupEvery).map { $0 * Self.day } }
    package var start: Int { backups.last { $0 <= goal } ?? 0 }

    /// Até onde o WAL deixa chegar.
    package var reached: Int {
        guard let missingDay, (missingDay + 1) * Self.day > start, missingDay * Self.day < goal else { return goal }
        return max(start, missingDay * Self.day)
    }

    package var bringsAccident: Bool { reached >= Self.accident }
    package var copyHours: Double { Self.base / Self.copySpeed / 3600 }
    package var replayHours: Double { Double(reached - start) / Double(Self.accident) * Self.weekOfWAL / Self.replaySpeed / 3600 }
}
