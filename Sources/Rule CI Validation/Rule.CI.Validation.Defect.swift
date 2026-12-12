import GitHub
public import Rule

import struct Swift.String

extension Rule.CI.Validation {
    public enum Defect: Swift.Error, Sendable, Equatable {
        case unreadableSubject(root: String)

        case unreadableFile(path: String)

        case missingSupportFile(path: String)
    }
}

extension Rule.CI.Validation.Defect {

    public var message: String {
        switch self {
        case .unreadableSubject(let root):
            "subject root is not a readable directory: \(root)"

        case .unreadableFile(let path):
            "file could not be read: \(path)"

        case .missingSupportFile(let path):
            "required support file is missing: \(path)"
        }
    }

    public static var exitCode: Int32 { 2 }
}
