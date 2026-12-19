// Programmi esterni (hdiutil, tar, ditto, xattr), lanciati senza shell: argomenti passati così come sono.
// Solo Foundation.

import Foundation

enum Shell {
    struct Result {
        let status: Int32
        let output: String
    }

    /// Esegue e aspetta. stdout e stderr insieme. Lancia se il programma non parte o supera `timeout`.
    @discardableResult
    static func run(_ path: String, _ args: [String], timeout: TimeInterval = 120) throws -> Result {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        p.standardInput = FileHandle.nullDevice
        try p.run()
        let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        killer.cancel()
        return Result(status: p.terminationStatus, output: String(decoding: data, as: UTF8.self))
    }

    /// Come `run`, ma lancia se l'uscita non è 0, con il messaggio del programma.
    @discardableResult
    static func check(_ path: String, _ args: [String], timeout: TimeInterval = 120) throws -> String {
        let r = try run(path, args, timeout: timeout)
        guard r.status == 0 else {
            let name = (path as NSString).lastPathComponent
            let msg = r.output.trimmingCharacters(in: .whitespacesAndNewlines)
            throw SpinaError.command("\(name): \(msg.isEmpty ? "exit \(r.status)" : msg)")
        }
        return r.output
    }
}
