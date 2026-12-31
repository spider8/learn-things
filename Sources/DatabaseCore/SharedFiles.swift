import Darwin
import Foundation
import JavaScriptCore
import LearnCore
import Synchronization

/// A POSIX byte-range lock, as `fcntl` sees it.
public enum ByteLock: Int, Sendable, Hashable {
    case shared = 1, exclusive = 2
}

/// The three files of a database in WAL mode, opened by this process the way SQLite opens them on
/// Unix: the database with the SHARED lock (which keeps the last one to leave from deleting the
/// others' log), the `-wal`, and the `-shm` mapped into memory, with byte locks on bytes 120 to
/// 128.
///
/// `fcntl` locks belong to the process, not to the descriptor: closing *any* descriptor of the file
/// releases them all. So each file is opened only once, and the SQLite on this side (`import
/// SQLite3`) never opens these files; the other process is `/usr/bin/sqlite3`.
public final class SharedFiles: @unchecked Sendable {
    public let database: URL
    /// This process was the first to open the `-shm` and zeroed it: the index will be rebuilt from
    /// the `-wal`.
    public let first: Bool
    private let db: Int32
    private let wal: Int32
    private let shm: Int32
    private var regions: [Int: UnsafeMutableRawPointer] = [:]
    private var held: [Int: ByteLock] = [:]
    private var closed = false
    private let lock = NSLock()

    /// Where SQLite puts the locks in the `-shm` and in the database file (os.c and os_unix.c).
    public static let shmLocks = 120
    public static let deadMansSwitch = 128
    static let pendingByte: off_t = 0x4000_0000
    static let sharedFirst: off_t = pendingByte + 2
    static let sharedSize: off_t = 510
    static let region = 32768

    public enum Failure: Error, CustomStringConvertible {
        case open(String, Int32)
        case busy(String)

        public var description: String {
            switch self {
            case let .open(file, code): "\(file): \(String(cString: strerror(code)))"
            case let .busy(what): what
            }
        }
    }

    public init(database: URL) throws {
        self.database = database
        func open(_ path: String) throws -> Int32 {
            let fd = Darwin.open(path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
            if fd < 0 { throw Failure.open(path, errno) }
            return fd
        }
        db = try open(database.path)
        wal = try open(database.path + "-wal")
        shm = try open(database.path + "-shm")
        // The database file's SHARED lock, like unixLock: the PENDING byte shared on the way
        // through, so as not to get in while someone waits for an EXCLUSIVE lock.
        guard Self.setLock(db, Int16(F_RDLCK), Self.pendingByte, 1),
              Self.setLock(db, Int16(F_RDLCK), Self.sharedFirst, Self.sharedSize) else {
            [db, wal, shm].forEach { Darwin.close($0) }
            throw Failure.busy(AppLanguage.current.t("the database file is locked by another process", "outro processo travou o arquivo do banco"))
        }
        _ = Self.setLock(db, Int16(F_UNLCK), Self.pendingByte, 1)
        // The "someone is here" lock (DMS), like unixLockSharedMemory: with nobody, this one is the
        // first, takes the lock alone and zeroes the -shm; with someone, only shares it.
        var probe = flock(l_start: off_t(Self.deadMansSwitch), l_len: 1, l_pid: 0, l_type: Int16(F_WRLCK), l_whence: Int16(SEEK_SET))
        _ = fcntl(shm, F_GETLK, &probe)
        var first = false
        if probe.l_type == Int16(F_UNLCK) {
            if Self.setLock(shm, Int16(F_WRLCK), off_t(Self.deadMansSwitch), 1) {
                _ = ftruncate(shm, 3)
                first = true
            }
        } else if probe.l_type == Int16(F_WRLCK) {
            [db, wal, shm].forEach { Darwin.close($0) }
            throw Failure.busy(AppLanguage.current.t("another process is setting up the -shm", "outro processo está preparando o -shm"))
        }
        guard Self.setLock(shm, Int16(F_RDLCK), off_t(Self.deadMansSwitch), 1) else {
            [db, wal, shm].forEach { Darwin.close($0) }
            throw Failure.busy(AppLanguage.current.t("another process is setting up the -shm", "outro processo está preparando o -shm"))
        }
        self.first = first
    }

    deinit { close() }

    /// Releases everything: unmaps the `-shm` and closes the three files, which releases the locks.
    public func close() {
        lock.lock()
        defer { lock.unlock() }
        guard !closed else { return }
        closed = true
        for (_, pointer) in regions { munmap(pointer, Self.region) }
        regions.removeAll()
        held.removeAll()
        [db, wal, shm].forEach { Darwin.close($0) }
    }

    // MARK: What the screen asks

    /// The lock this process holds on byte `byte` of the `-shm`.
    public func ours(_ byte: Int) -> ByteLock? {
        lock.lock()
        defer { lock.unlock() }
        if byte == Self.deadMansSwitch { return closed ? nil : .shared }
        return held[byte - Self.shmLocks]
    }

    /// The lock another process holds on byte `byte` of the `-shm`, through `F_GETLK`. It reports a
    /// single lock: with two other processes, one of the two.
    public func theirs(_ byte: Int) -> (lock: ByteLock, pid: Int32)? {
        lock.lock()
        defer { lock.unlock() }
        guard !closed else { return nil }
        var probe = flock(l_start: off_t(byte), l_len: 1, l_pid: 0, l_type: Int16(F_WRLCK), l_whence: Int16(SEEK_SET))
        guard fcntl(shm, F_GETLK, &probe) == 0, probe.l_type != Int16(F_UNLCK) else { return nil }
        return (probe.l_type == Int16(F_WRLCK) ? .exclusive : .shared, probe.l_pid)
    }

    // MARK: What JavaScript calls

    /// Puts `__host` in the context: `db` and `wal` as byte files, `shm` with the blocks and the
    /// locks, and `first`.
    func install(into ctx: JSContext) {
        let host = JSValue(newObjectIn: ctx)!
        host.setObject(file(db, in: ctx), forKeyedSubscript: "db" as NSString)
        host.setObject(file(wal, in: ctx), forKeyedSubscript: "wal" as NSString)
        let map: @convention(block) (Int) -> JSValue? = { [weak self] i in self?.region(i, in: JSContext.current()) }
        let shared: @convention(block) (Int) -> Bool = { [weak self] i in self?.take(i, .shared) ?? false }
        let exclusive: @convention(block) (Int) -> Bool = { [weak self] i in self?.take(i, .exclusive) ?? false }
        let unlock: @convention(block) (Int) -> Void = { [weak self] i in self?.release(i) }
        let barrier: @convention(block) () -> Void = { atomicMemoryFence(ordering: .sequentiallyConsistent) }
        host.setObject(map, forKeyedSubscript: "map" as NSString)
        host.setObject(barrier, forKeyedSubscript: "barrier" as NSString)
        host.setObject(shared, forKeyedSubscript: "shared" as NSString)
        host.setObject(exclusive, forKeyedSubscript: "exclusive" as NSString)
        host.setObject(unlock, forKeyedSubscript: "unlock" as NSString)
        host.setObject(first, forKeyedSubscript: "first" as NSString)
        ctx.setObject(host, forKeyedSubscript: "__host" as NSString)
        // The blocks are kept on the JavaScript side: the same Uint8Array on every request.
        ctx.evaluateScript("""
            __host.shm = {
              blocks: [],
              block(i) { return this.blocks[i] || (this.blocks[i] = __host.map(i)); },
              barrier() { __host.barrier(); },
              locks: { shared: i => __host.shared(i), exclusive: i => __host.exclusive(i), unlock: i => __host.unlock(i) },
            };
            """)
    }

    func uninstall(from ctx: JSContext) {
        ctx.evaluateScript("__host = undefined;")
    }

    private func file(_ fd: Int32, in ctx: JSContext) -> JSValue {
        let object = JSValue(newObjectIn: ctx)!
        let size: @convention(block) () -> Double = {
            var info = stat()
            return fstat(fd, &info) == 0 ? Double(info.st_size) : 0
        }
        let read: @convention(block) (Int, Int) -> JSValue? = { offset, length in
            var bytes = [UInt8](repeating: 0, count: max(length, 0))
            let got = bytes.withUnsafeMutableBytes { pread(fd, $0.baseAddress, length, off_t(offset)) }
            return Self.array(Array(bytes.prefix(max(got, 0))), in: JSContext.current())
        }
        let write: @convention(block) (Int, JSValue) -> Void = { offset, value in
            guard let bytes = Self.bytes(of: value) else { return }
            _ = bytes.withUnsafeBytes { pwrite(fd, $0.baseAddress, bytes.count, off_t(offset)) }
        }
        let sync: @convention(block) () -> Void = { _ = fsync(fd) }
        let truncate: @convention(block) (Int) -> Void = { _ = ftruncate(fd, off_t($0)) }
        object.setObject(size, forKeyedSubscript: "size" as NSString)
        object.setObject(read, forKeyedSubscript: "read" as NSString)
        object.setObject(write, forKeyedSubscript: "write" as NSString)
        object.setObject(sync, forKeyedSubscript: "sync" as NSString)
        object.setObject(truncate, forKeyedSubscript: "truncate" as NSString)
        return object
    }

    /// Block `i` of the `-shm` mapped into memory, like SQLite's xShmMap: a Uint8Array that sees
    /// the same bytes sqlite3 sees, with no copy.
    private func region(_ i: Int, in ctx: JSContext?) -> JSValue? {
        guard let ctx, i >= 0 else { return nil }
        lock.lock()
        defer { lock.unlock() }
        guard !closed else { return nil }
        let pointer: UnsafeMutableRawPointer
        if let mapped = regions[i] {
            pointer = mapped
        } else {
            var info = stat()
            let need = off_t((i + 1) * Self.region)
            if fstat(shm, &info) == 0, info.st_size < need { _ = ftruncate(shm, need) }
            let mapped = mmap(nil, Self.region, PROT_READ | PROT_WRITE, MAP_SHARED, shm, off_t(i * Self.region))
            guard let mapped, mapped != MAP_FAILED else { return nil }
            regions[i] = mapped
            pointer = mapped
        }
        var exception: JSValueRef?
        guard let array = JSObjectMakeTypedArrayWithBytesNoCopy(ctx.jsGlobalContextRef, kJSTypedArrayTypeUint8Array, pointer,
                                                                Self.region, nil, nil, &exception) else { return nil }
        return JSValue(jsValueRef: array, in: ctx)
    }

    private func take(_ i: Int, _ kind: ByteLock) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !closed, (0..<8).contains(i) else { return false }
        guard Self.setLock(shm, Int16(kind == .shared ? F_RDLCK : F_WRLCK), off_t(Self.shmLocks + i), 1) else { return false }
        held[i] = kind
        return true
    }

    private func release(_ i: Int) {
        lock.lock()
        defer { lock.unlock() }
        guard !closed, (0..<8).contains(i) else { return }
        _ = Self.setLock(shm, Int16(F_UNLCK), off_t(Self.shmLocks + i), 1)
        held[i] = nil
    }

    /// `F_SETLK`: never waits. False when another process doesn't allow it.
    private static func setLock(_ fd: Int32, _ type: Int16, _ start: off_t, _ length: off_t) -> Bool {
        var request = flock(l_start: start, l_len: length, l_pid: 0, l_type: type, l_whence: Int16(SEEK_SET))
        return fcntl(fd, F_SETLK, &request) == 0
    }

    // MARK: Bytes between Swift and JavaScript

    static func array(_ bytes: [UInt8], in ctx: JSContext?) -> JSValue? {
        guard let ctx else { return nil }
        var exception: JSValueRef?
        guard let array = JSObjectMakeTypedArray(ctx.jsGlobalContextRef, kJSTypedArrayTypeUint8Array, bytes.count, &exception) else { return nil }
        if !bytes.isEmpty, let pointer = JSObjectGetTypedArrayBytesPtr(ctx.jsGlobalContextRef, array, &exception) {
            bytes.withUnsafeBytes { pointer.copyMemory(from: $0.baseAddress!, byteCount: bytes.count) }
        }
        return JSValue(jsValueRef: array, in: ctx)
    }

    static func bytes(of value: JSValue) -> [UInt8]? {
        guard let ctx = value.context else { return nil }
        let ref = ctx.jsGlobalContextRef
        var exception: JSValueRef?
        guard let object = JSValueToObject(ref, value.jsValueRef, &exception),
              let pointer = JSObjectGetTypedArrayBytesPtr(ref, object, &exception) else { return nil }
        let count = JSObjectGetTypedArrayByteLength(ref, object, &exception)
        let offset = JSObjectGetTypedArrayByteOffset(ref, object, &exception)
        return Array(UnsafeRawBufferPointer(start: pointer.advanced(by: offset), count: count))
    }
}
