import Byte
import File_System
public import Rule_Model
import Source_Linter
public import Source_Measurement

extension Rule.Source.Application {
    /// The Swift paths of `subject`, as it lists them, whose files say that a
    /// program writes them (`// swift-format-ignore-file` before the first
    /// token). swift-linter does not read them, so its measurement and its
    /// requirement leave them out. A file that cannot be read is not counted
    /// as generated: the linter then reads it or the measurement fails.
    public static func generated(in subject: Rule_Model::Rule.Source.Subject) -> Swift.Set<Swift.String> {
        var generated: Swift.Set<Swift.String> = []
        for path in subject.paths(of: .swift) {
            let absolute =
                path.hasPrefix("/")
                ? path
                : (subject.root.hasSuffix("/") ? subject.root + path : subject.root + "/" + path)
            let parsed: File.Path
            do { parsed = try File.Path(absolute) } catch { continue }
            let bytes: [Swift.UInt8]
            do throws(Either<File.System.Read.Full.Error, Never>) {
                bytes = try File.System.Read.Full.read(from: parsed) { span in
                    var result: [Swift.UInt8] = []
                    result.reserveCapacity(span.count)
                    for index in span.indices { result.append(Swift.UInt8(bitPattern: span[index])) }
                    return result
                }
            } catch { continue }
            if Rule_Model::Rule.Source.Subject.isGenerated(bytes) { generated.insert(path) }
        }
        return generated
    }
}
