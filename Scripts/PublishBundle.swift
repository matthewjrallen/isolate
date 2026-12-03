import Darwin
import Foundation

let staged = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let destination = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
// A release folder is identified by the app bundle it contains.
let existingBundle = CommandLine.arguments.count == 4
    ? destination.appendingPathComponent(CommandLine.arguments[3], isDirectory: true)
    : destination

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

// The staging and destination directories are on the same volume. A failed rename
// leaves the old app in place. A successful swap leaves it inside staging for cleanup.
if renamex_np(staged.path, destination.path, UInt32(RENAME_EXCL)) != 0 {
    guard errno == EEXIST else { fail("Could not publish Isolate: \(String(cString: strerror(errno)))") }
    guard let values = try? destination.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
          values.isDirectory == true, values.isSymbolicLink == false,
          Bundle(url: existingBundle)?.bundleIdentifier == "com.isolate.macos" else {
        fail("Refusing to replace an unrelated item at \(destination.path)")
    }
    guard renamex_np(staged.path, destination.path, UInt32(RENAME_SWAP)) == 0 else {
        fail("Could not replace Isolate: \(String(cString: strerror(errno)))")
    }
}
