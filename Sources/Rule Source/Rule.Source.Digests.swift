public import File_System
public import Rule_Model
public import Source_Profile
import Synchronization

extension Rule.Source {
    /// The SHA-256 digests of the files a lint has hashed, kept so that a
    /// file that has not changed is not hashed again: not in the same run,
    /// and not in a later run that keeps its tools in the same directory.
    ///
    /// A digest is reused only while the file's metadata is what it was
    /// when it was hashed: the same device and inode, the same size, and
    /// the same times of last modification and last change, to the
    /// nanosecond. Writing to the file, replacing it, or changing its mode
    /// changes the time of last change, which no program can set back, so
    /// a changed tool is hashed again and checked against its pin as before.
    public final class Digests: Sendable {
        /// The record every hash of this process goes through.
        public static let shared = Digests()

        private struct Entry: Sendable {
            let fingerprint: Swift.String
            let digest: Rule_Model::Rule.Source.Profile.Digest
        }

        private struct State: Sendable {
            var entries: [Swift.String: Entry] = [:]
            var store: File.Path?
        }

        private let state = Mutex(State())

        public init() {}

        /// The name of the record in a tools directory.
        public static let record = "digests"

        /// Keeps the record in `directory` from now on, and reads the digests
        /// an earlier run left there. A record that cannot be read is ignored.
        public func keep(in directory: File.Directory) {
            let store = directory[file: File.Path.Component(unchecked: Self.record)].path
            let read = Self.read(store)
            state.withLock { state in
                guard state.store != store else { return }
                state.store = store
                for (path, entry) in read where state.entries[path] == nil {
                    state.entries[path] = entry
                }
            }
        }

        /// The digest of the file at `path`: the one kept for it while its
        /// metadata is unchanged, else `compute()`, which is then kept.
        public func digest<Failure: Swift.Error>(
            of path: Swift.String,
            compute: () throws(Failure) -> Rule_Model::Rule.Source.Profile.Digest
        ) throws(Failure) -> Rule_Model::Rule.Source.Profile.Digest {
            guard let before = Self.fingerprint(path) else { return try compute() }
            if let kept = state.withLock({ $0.entries[path] }), kept.fingerprint == before {
                return kept.digest
            }
            let digest = try compute()
            guard Self.fingerprint(path) == before else { return digest }
            let snapshot: (entries: [Swift.String: Entry], store: File.Path?) = state.withLock { state in
                state.entries[path] = .init(fingerprint: before, digest: digest)
                return (state.entries, state.store)
            }
            if let store = snapshot.store { Self.write(snapshot.entries, to: store) }
            return digest
        }

        /// The metadata a kept digest depends on, or `nil` when the file
        /// cannot be inspected.
        static func fingerprint(_ path: Swift.String) -> Swift.String? {
            let parsed: File.Path
            do { parsed = try File.Path(path) } catch { return nil }
            let info: File.System.Metadata.Info
            do throws(Kernel.File.Stats.Error) {
                info = try File.System.Stat.info(at: parsed)
            } catch {
                return nil
            }
            let modification = info.times.modification
            let change = info.times.change
            return [
                "\(info.device)",
                "\(info.inode)",
                "\(info.size)",
                "\(modification.seconds).\(modification.nanoseconds)",
                "\(change.seconds).\(change.nanoseconds)",
            ].joined(separator: " ")
        }

        private static func read(_ store: File.Path) -> [Swift.String: Entry] {
            let text: Swift.String
            do throws(Either<File.System.Read.Full.Error, Never>) {
                text = try File.System.Read.Full.read(from: store) { span in
                    var bytes: [Swift.UInt8] = []
                    bytes.reserveCapacity(span.count)
                    for index in span.indices { bytes.append(Swift.UInt8(bitPattern: span[index])) }
                    return Swift.String(decoding: bytes, as: Swift.UTF8.self)
                }
            } catch {
                return [:]
            }
            var entries: [Swift.String: Entry] = [:]
            for line in text.split(separator: "\n") {
                let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
                guard fields.count == 3, !fields[0].isEmpty, fields[2].count == 64 else { continue }
                entries[Swift.String(fields[0])] = .init(
                    fingerprint: Swift.String(fields[1]),
                    digest: .init(Swift.String(fields[2]))
                )
            }
            return entries
        }

        private static func write(_ entries: [Swift.String: Entry], to store: File.Path) {
            let text = entries.keys.sorted().compactMap { path -> Swift.String? in
                guard let entry = entries[path], !path.contains("\t"), !path.contains("\n"),
                    fingerprint(path) == entry.fingerprint
                else { return nil }
                return path + "\t" + entry.fingerprint + "\t" + entry.digest.hex + "\n"
            }.joined()
            do throws(File.System.Write.Atomic.Error) {
                try File(store).write.atomic(text)
            } catch {}
        }
    }
}
