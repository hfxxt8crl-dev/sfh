import Foundation

/// Stores the save blob produced by the C++ core. The core validates it (magic, checksum, version) on import.
enum SaveStore {
    private static var url: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("save.bin")
    }

    static func load(into game: OpaquePointer) {
        guard let data = try? Data(contentsOf: url) else { return }
        let ok = data.withUnsafeBytes { raw -> Int32 in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return nge_save_import(game, base, Int32(data.count))
        }
        if ok == 0 { try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("corrupt")) }   // keep the bad file for inspection
    }

    static func save(from game: OpaquePointer) {
        var buf = [UInt8](repeating: 0, count: 256)
        let n = Int(nge_save_export(game, &buf, 256))
        guard n > 0 else { return }
        try? Data(buf[0..<n]).write(to: url, options: .atomic)
    }
}
