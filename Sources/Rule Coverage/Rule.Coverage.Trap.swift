#if Command
    internal import Rule

    extension Rule.Coverage {
        package enum Trap {}
    }

    extension Rule.Coverage.Trap {
        package static let source = """
            #include <signal.h>
            extern int __llvm_profile_write_file(void) __attribute__((weak));
            static const int numbers[] = {SIGILL, SIGTRAP, SIGABRT};
            static struct sigaction previous[3];
            static void written(int number) {
                if (__llvm_profile_write_file) __llvm_profile_write_file();
                for (int i = 0; i < 3; i++)
                    if (numbers[i] == number) sigaction(number, &previous[i], 0);
                raise(number);
            }
            __attribute__((constructor)) static void installed(void) {
                struct sigaction action = {.sa_handler = written};
                sigemptyset(&action.sa_mask);
                for (int i = 0; i < 3; i++) sigaction(numbers[i], &action, &previous[i]);
            }

            """
    }
#endif
