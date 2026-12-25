#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var structure: [Self] {
            [
                .`file name nested path`,
                .`forbidden license header`,
                .`suppression reason required`,
                .`windows path name`,
                .`bare file name`,
                .`empty source file`,
                .`extension file naming`,
                .forwarder,
                .`frozen caseless enum`,
                .`hoisted protocol alias`,
                .`minimal type body`,
                .`protocol sentinel under generic front door`,
                .`raw html tag element`,
                .`single type per file`,
                .`throwing wrapper init`,
                .`type transform placement`,
                .`wrapper backing exposed`,
                .`comment in source`,
            ]
        }
    }
#endif
