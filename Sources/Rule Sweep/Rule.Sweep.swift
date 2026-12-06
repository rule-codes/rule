public import Rule_Model

extension Rule {
    /// The fleet sweep: every public repository of the organization at the head of its main, built and tested on
    /// one platform as the parts of a plan, and linted. Its values are what the sweep's steps read and write in
    /// their work directory: `heads.json`, `graph.json`, `plan.json`, `results.jsonl`, `timing.json` and the lint's
    /// lines, in the shapes `census record` reads.
    public enum Sweep {}
}
