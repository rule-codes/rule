public import Rule_Model

extension Rule {
    /// The application's typed GitHub effect surface: the Process-based
    /// `gh api` transport and the operations composed over it. The domain
    /// owns every contract (`Rule.Repository.Policy.Client`, the wave
    /// client protocols); this namespace owns only their execution.
    public enum GitHub {}
}
