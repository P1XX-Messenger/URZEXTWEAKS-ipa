import Foundation
import SQLite3

// MARK: - Query-free Manifest.db reader

enum FullBackupManifestDirectReader {

    // MARK: - Public API

    static func listFiles(backupDir: URL) throws -> [FullBackupFileEntry] {
        try ensureNoWAL(backupDir: backupDir)
        let db = try ParsedDatabase(backupDir: backupDir)
        let root = try db.filesTableRootPage()
        var out: [FullBackupFileEntry] = []
        try db.walkTable(rootPage: root) { values, _ in
            let padded = values + Array(repeating: SQLiteValue.null, count: max(0, 5 - values.count))
            guard case .text(let fileID) = padded[0],
                  case .text(let domain) = padded[1],
                  case .text(let relativePath) = padded[2] else { return }
            let flags: Int64
            if case .int(let v) = padded[3] { flags = v } else { flags = 0 }
            let blobSize: Int64
            if case .blob(let data) = padded[4] { blobSize = Int64(data.count) } else { blobSize = 0 }
            out.append(FullBackupFileEntry(
                fileID: fileID, domain: domain, relativePath: relativePath,
                flags: Int(flags), blobSize: blobSize
            ))
        }
        out.sort { ($0.domain, $0.relativePath) < ($1.domain, $1.relativePath) }
        print("[FullBackup] Manifest.db (direct read): \(out.count) file(s) in \(backupDir.lastPathComponent)")
        return out
    }

    static func fileBlob(backupDir: URL, fileID: String) -> Data? {
        guard (try? ensureNoWAL(backupDir: backupDir)) != nil else { return nil }
        guard let db = try? ParsedDatabase(backupDir: backupDir),
              let root = try? db.filesTableRootPage() else { return nil }
        var hit: Data? = nil
        try? db.walkTable(rootPage: root) { values, _ in
            guard hit == nil, values.count >= 5,
                  case .text(let id) = values[0], id == fileID,
                  case .blob(let data) = values[4] else { return }
            hit = data
        }
        return hit
    }

    static func enumerateFileBlobs(backupDir: URL, _ body: (String, Data) -> Void) throws {
        try ensureNoWAL(backupDir: backupDir)
        let db = try ParsedDatabase(backupDir: backupDir)
        let root = try db.filesTableRootPage()
        try db.walkTable(rootPage: root) { values, _ in
            guard values.count >= 5,
                  case .text(let fileID) = values[0],
                  case .blob(let data) = values[4] else { return }
            body(fileID, data)
        }
    }

    static func validateManifest(backupDir: URL) -> Result<Void, FullBackupManifestError> {
        do {
            try ensureNoWAL(backupDir: backupDir)
            let db = try ParsedDatabase(backupDir: backupDir)
            _ = try db.filesTableRootPage()
            return .success(())
        } catch let error as FullBackupManifestError {
            return .failure(error)
        } catch {
            return .failure(FullBackupManifestError(message: manifestMessage("Manifest.db is not a SQLite database.")))
        }
    }

    // MARK: - WAL sidecars
    static func closeSQLite(_ handle: OpaquePointer) {
        if sqlite3_close(handle) == SQLITE_OK { return }
        print("[FullBackup] sqlite3_close returned SQLITE_BUSY — closing with sqlite3_close_v2")
        sqlite3_close_v2(handle)
    }

    private static func checkpointRow(handle: OpaquePointer, mode: String) -> (busy: Int32, log: Int32, checkpointed: Int32)? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(handle, "PRAGMA wal_checkpoint(\(mode))", -1, &stmt, nil) == SQLITE_OK, let stmt else { return nil }
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        return (sqlite3_column_int(stmt, 0), sqlite3_column_int(stmt, 1), sqlite3_column_int(stmt, 2))
    }

    static func checkpointWALIfNeeded(backupDir: URL) -> Bool {
        let fm = FileManager.default
        let walURL = backupDir.appendingPathComponent("Manifest.db-wal")
        let shmURL = backupDir.appendingPathComponent("Manifest.db-shm")
        guard fm.fileExists(atPath: walURL.path) || fm.fileExists(atPath: shmURL.path) else { return true }
        let dbPath = backupDir.appendingPathComponent("Manifest.db").path
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOMUTEX
        guard dbPath.withCString({ sqlite3_open_v2($0, &handle, flags, nil) }) == SQLITE_OK,
              let handle else {
            if let handle { closeSQLite(handle) }
            print("[FullBackup] WAL checkpoint: Manifest.db could not be opened for checkpointing")
            return false
        }
        if let passive = checkpointRow(handle: handle, mode: "PASSIVE") {
            print("[FullBackup] WAL checkpoint (PASSIVE): busy=\(passive.busy) log=\(passive.log) checkpointed=\(passive.checkpointed)")
        }
        if let truncate = checkpointRow(handle: handle, mode: "TRUNCATE") {
            print("[FullBackup] WAL checkpoint (TRUNCATE): busy=\(truncate.busy) log=\(truncate.log) checkpointed=\(truncate.checkpointed)")
        }
        let proof = checkpointRow(handle: handle, mode: "PASSIVE")
        if let proof {
            print("[FullBackup] WAL checkpoint (PASSIVE proof): busy=\(proof.busy) log=\(proof.log) checkpointed=\(proof.checkpointed)")
        }
        closeSQLite(handle)
        guard let proof, proof.busy == 0, proof.checkpointed == proof.log else {
            print("[FullBackup] WAL checkpoint: checkpoint did not complete — not reading the manifest")
            return false
        }
        let gone = !fm.fileExists(atPath: walURL.path) && !fm.fileExists(atPath: shmURL.path)
        if !gone {
            print("[FullBackup] WAL checkpoint: sidecars survive the checkpoint (another connection is open) — manifest is complete, reading anyway")
        }
        return true
    }

    static func ensureNoWAL(backupDir: URL) throws {
        guard checkpointWALIfNeeded(backupDir: backupDir) else {
            throw FullBackupManifestError(message: manifestMessage("Manifest.db has uncheckpointed WAL data — the backup may be incomplete."))
        }
    }

    // MARK: - Messages (translated via WTLang)

    static func manifestMessage(_ key: String) -> String {
        WTLangStore.shared.tr(key)
    }

    static func manifestMessage(_ key: String, _ args: CVarArg...) -> String {
        String(format: WTLangStore.shared.tr(key), arguments: args)
    }

    // MARK: - SQLite values

    enum SQLiteValue {
        case null
        case int(Int64)
        case float(Double)
        case text(String)
        case blob(Data)
    }

    // MARK: - Parsed database file

    struct ParsedDatabase {
        let data: Data
        let pageSize: Int
        let reserved: Int
        let usable: Int
        let encoding: String.Encoding
        let isUTF16LE: Bool
        let pageCount: Int

        init(backupDir: URL) throws {
            let url = backupDir.appendingPathComponent("Manifest.db")
            guard FileManager.default.fileExists(atPath: url.path) else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is missing from this backup."))
            }
            guard let data = try? Data(contentsOf: url) else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db could not be opened read-only."))
            }
            guard !data.isEmpty else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is empty (0 bytes)."))
            }
            guard data.count >= 100 else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is too small to be a SQLite database."))
            }
            guard data.prefix(16) == Data("SQLite format 3\0".utf8) else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is not a SQLite database."))
            }
            let rawPageSize = Int(data.beUInt16(at: 16))
            let pageSize = rawPageSize == 1 ? 65536 : rawPageSize
            guard pageSize >= 512, pageSize <= 65536, pageSize & (pageSize - 1) == 0 else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is not a SQLite database."))
            }
            let reserved = Int(data[20])
            guard reserved < pageSize else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is not a SQLite database."))
            }
            let encodingCode = data.beUInt32(at: 56)
            let encoding: String.Encoding
            let isUTF16LE: Bool
            switch encodingCode {
            case 1: encoding = .utf8; isUTF16LE = false
            case 2: encoding = .utf16LittleEndian; isUTF16LE = true
            case 3: encoding = .utf16BigEndian; isUTF16LE = false
            default:
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is not a SQLite database."))
            }
            self.data = data
            self.pageSize = pageSize
            self.reserved = reserved
            self.usable = pageSize - reserved
            self.encoding = encoding
            self.isUTF16LE = isUTF16LE
            self.pageCount = data.count / pageSize
        }

        func page(_ number: Int) throws -> Data {
            guard number >= 1, number <= pageCount else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", number))
            }
            let start = (number - 1) * pageSize
            guard start + pageSize <= data.count else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", number))
            }
            return data.subdata(in: start..<(start + pageSize))
        }

        func filesTableRootPage() throws -> Int {
            var found: Int? = nil
            try walkTable(rootPage: 1) { values, _ in
                guard found == nil, values.count >= 4,
                      case .text(let type) = values[0], type == "table",
                      case .text(let name) = values[1], name == "Files",
                      case .int(let root) = values[3] else { return }
                found = Int(root)
            }
            guard let root = found, root >= 1, root <= pageCount else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db has no Files table."))
            }
            return root
        }

        func walkTable(rootPage: Int, handler: ([SQLiteValue], Int64) throws -> Void) throws {
            var stack: [Int] = [rootPage]
            while let pageNumber = stack.first {
                stack.removeFirst()
                let pg = try page(pageNumber)
                let base = pageNumber == 1 ? 100 : 0
                guard pg.count >= base + 8 else {
                    throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                }
                let type = pg[base]
                guard type == 0x05 || type == 0x0D else {
                    throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                }
                let headerSize = type == 0x05 ? 12 : 8
                let cellCount = Int(pg.beUInt16(at: base + 3))
                guard base + headerSize + 2 * cellCount <= pg.count else {
                    throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                }
                var cellPtrs: [Int] = []
                for i in 0..<cellCount {
                    cellPtrs.append(Int(pg.beUInt16(at: base + headerSize + 2 * i)))
                }
                if type == 0x05 {
                    var children: [Int] = []
                    for ptr in cellPtrs {
                        guard ptr >= base + headerSize, ptr + 4 <= pg.count else {
                            throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                        }
                        children.append(Int(pg.beUInt32(at: ptr)))
                    }
                    children.append(Int(pg.beUInt32(at: base + 8)))
                    stack.insert(contentsOf: children, at: 0)
                } else {
                    for ptr in cellPtrs {
                        guard ptr >= base + headerSize, ptr < pg.count else {
                            throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                        }
                        let (payload, rowid) = try readPayload(pageData: pg, cellOffset: ptr, pageNumber: pageNumber)
                        let values = try parseRecord(payload, pageNumber: pageNumber)
                        try handler(values, rowid)
                    }
                }
            }
        }

        func readPayload(pageData pg: Data, cellOffset: Int, pageNumber: Int) throws -> (Data, Int64) {
            var off = cellOffset
            let (payloadLength, next1) = try readVarint(pg, at: off, pageNumber: pageNumber)
            off = next1
            let (rowid, next2) = try readVarint(pg, at: off, pageNumber: pageNumber)
            off = next2
            let maxLocal = usable - 35
            if payloadLength <= maxLocal {
                guard off + payloadLength <= pg.count else {
                    throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                }
                return (pg.subdata(in: off..<(off + payloadLength)), Int64(rowid))
            }
            let minLocal = ((usable - 12) * 32 / 256) - 23
            var local = minLocal + (payloadLength - minLocal) % (usable - 4)
            if local > maxLocal { local = minLocal }
            guard off + local + 4 <= pg.count else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
            }
            var out = Data(pg.subdata(in: off..<(off + local)))
            let firstOverflow = Int(pg.beUInt32(at: off + local))
            guard firstOverflow != 0 else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
            }
            out.append(try readOverflow(firstPage: firstOverflow, totalLength: payloadLength, localLength: local))
            return (out, Int64(rowid))
        }

        func readOverflow(firstPage: Int, totalLength: Int, localLength: Int) throws -> Data {
            var out = Data()
            var remaining = totalLength - localLength
            var pageNumber = firstPage
            var seen: Set<Int> = []
            while remaining > 0 {
                guard pageNumber >= 1, pageNumber <= pageCount, !seen.contains(pageNumber) else {
                    throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                }
                seen.insert(pageNumber)
                let pg = try page(pageNumber)
                let next = Int(pg.beUInt32(at: 0))
                let take = min(remaining, usable - 4)
                guard 4 + take <= pg.count else {
                    throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                }
                out.append(pg.subdata(in: 4..<(4 + take)))
                remaining -= take
                if remaining > 0 && next == 0 {
                    throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                }
                pageNumber = next
            }
            return out
        }

        /// A record: varint header length, then one varint
        /// serial type per column, then the column values.
        func parseRecord(_ payload: Data, pageNumber: Int) throws -> [SQLiteValue] {
            let (headerLength, headerStart) = try readVarint(payload, at: 0, pageNumber: pageNumber)
            guard headerLength >= 1, headerLength <= payload.count else {
                throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
            }
            var serials: [Int] = []
            var p = headerStart
            while p < headerLength {
                let (serial, next) = try readVarint(payload, at: p, pageNumber: pageNumber)
                serials.append(serial)
                p = next
            }
            var values: [SQLiteValue] = []
            var pos = headerLength
            for serial in serials {
                switch serial {
                case 0:
                    values.append(.null)
                case 1, 2, 3, 4, 5, 6:
                    let n = [0, 1, 2, 3, 4, 6, 8][serial]
                    guard pos + n <= payload.count else {
                        throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                    }
                    values.append(.int(payload.beSignedInt(at: pos, byteCount: n)))
                    pos += n
                case 7:
                    guard pos + 8 <= payload.count else {
                        throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                    }
                    var bits: UInt64 = 0
                    for i in 0..<8 { bits = (bits << 8) | UInt64(payload[pos + i]) }
                    values.append(.float(Double(bitPattern: bits)))
                    pos += 8
                case 8:
                    values.append(.int(0))
                case 9:
                    values.append(.int(1))
                case 10, 11:
                    throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is not a SQLite database."))
                default:
                    if serial >= 12, serial % 2 == 0 {
                        let n = (serial - 12) / 2
                        guard pos + n <= payload.count else {
                            throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                        }
                        values.append(.blob(payload.subdata(in: pos..<(pos + n))))
                        pos += n
                    } else if serial >= 13 {
                        let n = (serial - 13) / 2
                        guard pos + n <= payload.count else {
                            throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                        }
                        let raw = payload.subdata(in: pos..<(pos + n))
                        guard let text = String(bytes: raw, encoding: encoding) ?? (isUTF16LE ? String(data: raw, encoding: .utf16LittleEndian) : nil) else {
                            throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                        }
                        values.append(.text(text))
                        pos += n
                    } else {
                        throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is not a SQLite database."))
                    }
                }
            }
            return values
        }

        /// SQLite varint: up to 9 bytes; the 9th byte
        /// contributes all 8 bits.
        func readVarint(_ data: Data, at offset: Int, pageNumber: Int) throws -> (Int, Int) {
            var result: UInt64 = 0
            var off = offset
            for i in 0..<9 {
                guard off < data.count else {
                    throw FullBackupManifestError(message: FullBackupManifestDirectReader.manifestMessage("Manifest.db is truncated or corrupt at page %d.", pageNumber))
                }
                let b = data[off]
                off += 1
                if i == 8 {
                    result = (result << 8) | UInt64(b)
                } else {
                    result = (result << 7) | UInt64(b & 0x7F)
                    if b & 0x80 == 0 { break }
                }
            }
            return (Int(bitPattern: UInt(result)), off)
        }
    }
}

// MARK: - Big-endian Data helpers (file-format reads only)

private extension Data {
    func beUInt16(at offset: Int) -> UInt16 {
        guard offset + 2 <= count else { return 0 }
        return (UInt16(self[offset]) << 8) | UInt16(self[offset + 1])
    }

    func beUInt32(at offset: Int) -> UInt32 {
        guard offset + 4 <= count else { return 0 }
        var v: UInt32 = 0
        for i in 0..<4 { v = (v << 8) | UInt32(self[offset + i]) }
        return v
    }

    /// Signed big-endian integer of 1, 2, 3, 4, 6 or 8
    /// bytes, sign-extended to Int64.
    func beSignedInt(at offset: Int, byteCount n: Int) -> Int64 {
        guard n > 0, offset + n <= count else { return 0 }
        var v: UInt64 = 0
        for i in 0..<n { v = (v << 8) | UInt64(self[offset + i]) }
        let shift = 64 - n * 8
        return Int64(bitPattern: v << shift) >> shift
    }
}
