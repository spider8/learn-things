/// The hash join of `c24-x12`: which bits of the customer's hash choose the bucket and the batch,
/// with each `work_mem`. Measured on `ord` × `cust`.
package enum HashBatches: CaseIterable, Sendable {
    case kB64, kB256, kB512, MB1

    package var workMem: String {
        switch self {
        case .kB64: "64kB"
        case .kB256: "256kB"
        case .kB512: "512kB"
        case .MB1: "1MB"
        }
    }
    package var batches: Int { [8, 4, 2, 1][index] }
    package var buckets: Int { [8_192, 16_384, 32_768, 32_768][index] }
    package var memory: Int { [164, 324, 648, 1_038][index] }
    package var temporaryPages: Int { [748, 639, 425, 0][index] }
    private var index: Int { Self.allCases.firstIndex(of: self)! }

    package var bucketBits: Int { buckets.trailingZeroBitCount }
    package var batchBits: Int { batches.trailingZeroBitCount }

    /// The low ones give the bucket, and the following ones, the batch.
    package func batch(_ customer: Int) -> Int { Int(UInt32(bitPattern: PostgresHash.int4(customer)) >> UInt32(bucketBits)) & (batches - 1) }
    package func bucket(_ customer: Int) -> Int { Int(UInt32(bitPattern: PostgresHash.int4(customer))) & (buckets - 1) }

    package static let customers = Array(1...12)
}
