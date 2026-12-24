#if Command
    internal import Rule

    extension Rule.Fork.Eval {
        package enum Probe {}
    }

    extension Rule.Fork.Eval.Probe {
        package static let variable = "RULE_FORK_EVAL"

        package static let source = #"""
            #define _GNU_SOURCE
            #include <errno.h>
            #include <stddef.h>
            #include <stdint.h>
            #include <stdio.h>
            #include <stdlib.h>
            #include <sys/resource.h>
            #include <time.h>
            #include <unistd.h>
            static uint64_t calls;
            static struct timespec started;
            #define COUNT __atomic_fetch_add(&calls, 1, __ATOMIC_RELAXED)
            #if defined(__APPLE__)
            #include <libproc.h>
            typedef void(malloc_logger_t)(uint32_t, uintptr_t, uintptr_t, uintptr_t, uintptr_t, uint32_t);
            extern malloc_logger_t *malloc_logger;
            static malloc_logger_t *before;
            static void count(uint32_t type, uintptr_t a, uintptr_t b, uintptr_t c, uintptr_t result, uint32_t skip) {
                if (type & 2) COUNT;
                if (before) before(type, a, b, c, result, skip + 1);
            }
            static void begin(void) { before = malloc_logger; malloc_logger = count; }
            static uint64_t instructions(void) {
                struct rusage_info_v4 info;
                return proc_pid_rusage(getpid(), RUSAGE_INFO_V4, (rusage_info_t *)&info) ? 0 : info.ri_instructions;
            }
            #else
            extern void *__libc_malloc(size_t);
            extern void *__libc_calloc(size_t, size_t);
            extern void *__libc_realloc(void *, size_t);
            extern void *__libc_memalign(size_t, size_t);
            void *malloc(size_t size) { COUNT; return __libc_malloc(size); }
            void *calloc(size_t count, size_t size) { COUNT; return __libc_calloc(count, size); }
            void *realloc(void *old, size_t size) { COUNT; return __libc_realloc(old, size); }
            void *aligned_alloc(size_t alignment, size_t size) { COUNT; return __libc_memalign(alignment, size); }
            int posix_memalign(void **out, size_t alignment, size_t size) {
                COUNT;
                void *block = __libc_memalign(alignment, size);
                if (block == NULL) return ENOMEM;
                *out = block;
                return 0;
            }
            static void begin(void) {}
            static uint64_t instructions(void) { return 0; }
            #endif
            static uint64_t nanoseconds(struct timeval time) { return (uint64_t)time.tv_sec * 1000000000 + (uint64_t)time.tv_usec * 1000; }
            __attribute__((constructor)) static void start(void) { clock_gettime(CLOCK_MONOTONIC, &started); begin(); }
            __attribute__((destructor)) static void end(void) {
                uint64_t total = calls;
                const char *path = getenv("RULE_FORK_EVAL");
                if (path == NULL) return;
                struct rusage usage;
                struct timespec now;
                getrusage(RUSAGE_SELF, &usage);
                clock_gettime(CLOCK_MONOTONIC, &now);
                uint64_t wall = (uint64_t)(now.tv_sec - started.tv_sec) * 1000000000 + (uint64_t)now.tv_nsec - (uint64_t)started.tv_nsec;
                uint64_t done = instructions();
                FILE *file = fopen(path, "a");
                if (file == NULL) return;
                fprintf(file, "{\"allocations\":%llu,\"instructions\":%llu,\"cpu\":%llu,\"wall\":%llu}\n", (unsigned long long)total,
                    (unsigned long long)done, (unsigned long long)(nanoseconds(usage.ru_utime) + nanoseconds(usage.ru_stime)), (unsigned long long)wall);
                fclose(file);
            }
            """#
    }
#endif
