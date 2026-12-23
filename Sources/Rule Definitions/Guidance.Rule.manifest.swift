#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var manifest: [Self] {
            [
                .`no primary target`,
                .`product name`,
                .`stratum target`,
                .`trait conditional product dependency`,
                .`markdown file`,
                .`target import edge`,
                .`target kind`,
                .`test support dependency`,
                .`unnamed product trait`,
                .`unused package dependency`,
                .`package name affix`,
                .`package readme`,
                .`package cycle`,
                .`standard name`,
                .`ui test target`,
                .`file kind`,
                .`nested library package`,
                .`bare string dependency`,
                .`test target naming`,
                .`unimported product`,
                .`trait consistency`,
                .`declarative manifest`,
                .`default isolation`,
                .`foundation integration leaf target`,
                .`path dependency`,
                .`platform floor`,
                .`package policy revision 1`,
                .`commercial license`,
                .`agpl license`,
                .`canonical settings tail`,
                .`default trait`,
                .`foreign package`,
                .`repository name`,
            ]
        }
    }
#endif
