import Byte
import FIPS_180_4
import File_System
import GitHub
import Rule_CI_Model
import Rule_Model

extension Rule.CI.Command.Source {
    /// The ratchet's counts of commits that were measured before, kept in
    /// the tools directory so that a commit is measured once.
    ///
    /// A count is kept under the repository, the commit and the measurer
    /// (``Rule/Source/Application/measurer(of:bundle:)``): the policy
    /// revision, the tools and the bundle's rules. When any of them changes
    /// the key changes, and the commit is measured again. Only the counts
    /// of a commit as Git has it are kept, never those of a working tree.
    enum Record {}
}

extension Rule.CI.Command.Source.Record {
    /// The directory of the kept counts in a tools directory.
    static let directory = "counts"

    /// The name of the file that keeps the counts of `revision` of
    /// `repository` as `measurer` measures them.
    static func name(
        repository: GitHub::GitHub.Repository.Slug,
        revision: Swift.String,
        measurer: Swift.String
    ) -> Swift.String {
        let text = ["\(repository)", revision, measurer].joined(separator: "\u{0}")
        return NIST.FIPS.`180`.`4`.SHA256.digest(Swift.Array(text.utf8).map(Byte.init(_:))).hex
    }

    /// The kept counts of `revision`, or `nil` when there are none.
    static func counts(
        of repository: GitHub::GitHub.Repository.Slug,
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

    /// Keeps `counts` as the counts of `revision`. A record that cannot be
    /// written is left out: the commit is then measured again next time.
    static func keep(
        _ counts: [Swift.String: Swift.Int],
        of repository: GitHub::GitHub.Repository.Slug,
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

    /// `counts` as the record writes them: the line `counts`, then one
    /// line `rule<TAB>count` for each rule, sorted by rule.
    static func text(_ counts: [Swift.String: Swift.Int]) -> Swift.String {
        "counts\n"
            + counts.keys.sorted().compactMap { rule -> Swift.String? in
                guard let count = counts[rule], !rule.contains("\t"), !rule.contains("\n") else { return nil }
                return "\(rule)\t\(count)\n"
            }.joined()
    }

    /// The counts `text` records, or `nil` when it is not a record.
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
        repository: GitHub::GitHub.Repository.Slug,
        revision: Swift.String,
        measurer: Swift.String,
        in tools: File.Directory?
    ) -> File? {
        guard let tools else { return nil }
        let name = Self.name(repository: repository, revision: revision, measurer: measurer)
        return tools[directory: File.Path.Component(unchecked: Self.directory)][file: File.Path.Component(unchecked: name)]
    }
}
