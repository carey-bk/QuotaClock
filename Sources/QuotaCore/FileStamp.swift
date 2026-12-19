import Foundation

/// Tells whether a file was written again, without opening it.
public struct FileStamp: Equatable, Sendable {
    let inode: UInt64
    let size: Int64
    let seconds: Int
    let nanoseconds: Int
    /// Nil when there is no such file.
    public static func read(_ url: URL) -> Self? {
        var info = stat()
        guard stat(url.path, &info) == 0 else { return nil }
        return Self(inode: info.st_ino, size: info.st_size, seconds: info.st_mtimespec.tv_sec, nanoseconds: info.st_mtimespec.tv_nsec)
    }
}
