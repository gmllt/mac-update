import Foundation
import Darwin

/// Shared by GUI and CLI. flock is released by the OS if the process exits.
public final class OperationLock {
    private var descriptor: Int32 = -1
    public init() {}
    public func acquire(directory: URL) throws -> Bool {
        guard descriptor == -1 else { return false }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let fd = open(directory.appendingPathComponent("operation.lock").path, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        if flock(fd, LOCK_EX | LOCK_NB) != 0 { close(fd); return false }
        descriptor = fd
        return true
    }
    public func release() { if descriptor >= 0 { flock(descriptor, LOCK_UN); close(descriptor); descriptor = -1 } }
    deinit { release() }
}
