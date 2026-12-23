#if Command
    import Byte
    import File_System
    import NIST_FIPS_180_4
    import Rule

    extension Rule.CI.Command.Source {
        enum Record {}
    }

    extension Rule.CI.Command.Source.Record {
        static let directory = "counts"

        static func name(
            repository: Rule::Rule.Repository.Slug,
            revision: Swift.String,
            measurer: Swift.String
        ) -> Swift.String {
            let text = ["\(repository)", revision, measurer].joined(separator: "\u{0}")
            return NIST.FIPS.`180-4`.SHA256.digest(Swift.Array(text.utf8).map(Byte.init(_:))).hex
        }

        static func counts(
            of repository: Rule::Rule.Repository.Slug,
            at revision: Swift.String,
            measurer: Swift.String,
            in tools: File.Directory?
        ) -> [Swift.String: Swift.Int]? {
            guard let file = Self.file(repository: repository, revision: revision, measurer: measurer, in: tools)
            else { return nil }
            let text: Swift.String
            do throws(Either<File.System.Read.Full.Error, Never>) {
                text = try File.System.Read.Full.read(from: file.path) { span in
                    var bytes: [Swift.UInt8] = []
                    bytes.reserveCapacity(span.count)
                    for index in span.indices { bytes.append(Swift.UInt8(bitPattern: span[index])) }
                    return Swift.String(decoding: bytes, as: Swift.UTF8.self)
                }
            } catch {
                return nil
            }
            return Self.parse(text)
        }

        static func keep(
            _ counts: [Swift.String: Swift.Int],
            of repository: Rule::Rule.Repository.Slug,
            at revision: Swift.String,
            measurer: Swift.String,
            in tools: File.Directory?
        ) {
            guard let tools,
                let file = Self.file(repository: repository, revision: revision, measurer: measurer, in: tools)
            else { return }
            let directory = tools[directory: File.Path.Component(unchecked: Self.directory)]
            do throws(File.System.Create.Directory.Error) {
                try File.System.Create.Directory.create(at: directory.path, intermediates: .created)
            } catch {
                return
            }
            do throws(File.System.Write.Atomic.Error) {
                try file.write.atomic(Self.text(counts))
            } catch {}
        }

        static func text(_ counts: [Swift.String: Swift.Int]) -> Swift.String {
            "counts\n"
                + counts.keys.sorted().compactMap { rule -> Swift.String? in
                    guard let count = counts[rule], !rule.contains("\t"), !rule.contains("\n") else { return nil }
                    return "\(rule)\t\(count)\n"
                }.joined()
        }

        static func parse(_ text: Swift.String) -> [Swift.String: Swift.Int]? {
            var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            guard lines.first == "counts", lines.last?.isEmpty == true else { return nil }
            lines.removeFirst()
            lines.removeLast()
            var counts: [Swift.String: Swift.Int] = [:]
            for line in lines {
                let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
                guard fields.count == 2, !fields[0].isEmpty, let count = Swift.Int(fields[1]), count >= 0,
                    counts[Swift.String(fields[0])] == nil
                else { return nil }
                counts[Swift.String(fields[0])] = count
            }
            return counts
        }

        private static func file(
            repository: Rule::Rule.Repository.Slug,
            revision: Swift.String,
            measurer: Swift.String,
            in tools: File.Directory?
        ) -> File? {
            guard let tools else { return nil }
            let name = Self.name(repository: repository, revision: revision, measurer: measurer)
            return tools[directory: File.Path.Component(unchecked: Self.directory)][file: File.Path.Component(unchecked: name)]
        }
    }
#endif
