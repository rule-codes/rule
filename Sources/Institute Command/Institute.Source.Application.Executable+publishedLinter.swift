import FIPS_180_4
import Institute_Model
import Institute_Planner
import Institute_Source

extension Institute.Source.Application.Executable {
    /// The linter runner published with the planner that runs this process,
    /// as the release asset the preparation fetches and checks.
    static func publishedLinter() throws(Institute.Error) -> Self {
        let linter = try Institute.Planner.Linter.running()
        return Institute.Source.Application.release(
            name: linter.name,
            digest: linter.digest,
            base: Institute.Planner.Linter.base
        )
    }
}
