#if Command
    package import File_System
    package import Rule
    package import Source_Profile
    import Synchronization

    extension Rule.Source {
        package final class Digests: Sendable {

            // SAFETY: guards file digest entries; digest(of:compute:) is a synchronous API around a synchronous compute closure.
            private let state = Mutex(State())

            package init() {}
        }
    }

    extension Rule.Source.Digests {
        package static let shared = Rule.Source.Digests()

        private struct Entry: Sendable {
            let fingerprint: Swift.String
            let digest: Rule::Rule.Source.Profile.Digest
        }

        private struct State: Sendable {
            var entries: [Swift.String: Entry] = [:]
            var store: File.Path?
        }

        package static let record = "digests"

        package func keep(in directory: File.Directory) {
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

        package func digest<Failure: Swift.Error>(
            of file: File.Path,
            compute: () throws(Failure) -> Rule::Rule.Source.Profile.Digest
        ) throws(Failure) -> Rule::Rule.Source.Profile.Digest {
            let path = "\(file)"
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
#endif
