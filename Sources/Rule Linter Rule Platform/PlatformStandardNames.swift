#if Command
    internal let platformStandardNames: Swift::Set<Swift::String> = Swift::Set(
        platformStandardNameList.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(Swift::String.init)
    )

    private let platformStandardNameList: Swift::String = """
        ABDAY_1 ABDAY_2 ABDAY_3 ABDAY_4 ABDAY_5 ABDAY_6 ABDAY_7 ABMON_1 ABMON_10 ABMON_11 ABMON_12 ABMON_2 ABMON_3
        ABMON_4 ABMON_5 ABMON_6 ABMON_7 ABMON_8 ABMON_9 AF_ALG AF_APPLETALK AF_ASH AF_ATMPVC AF_ATMSVC AF_AX25
        AF_BLUETOOTH AF_BRIDGE AF_CAIF AF_CAN AF_DECnet AF_ECONET AF_FILE AF_IB AF_IEEE802154 AF_INET AF_INET6 AF_IPX
        AF_IRDA AF_ISDN AF_IUCV AF_KCM AF_KEY AF_LLC AF_LOCAL AF_MAX AF_MCTP AF_MPLS AF_NETBEUI AF_NETLINK AF_NETROM
        AF_NFC AF_PACKET AF_PHONET AF_PPPOX AF_QIPCRTR AF_RDS AF_ROSE AF_ROUTE AF_RXRPC AF_SECURITY AF_SMC AF_SNA
        AF_TIPC AF_UNIX AF_UNSPEC AF_VSOCK AF_WANPIPE AF_X25 AF_XDP AIO_ALLDONE AIO_CANCELED AIO_NOTCANCELED
        AIO_PRIO_DELTA_MAX AI_ADDRCONFIG AI_ALL AI_CANONNAME AI_NUMERICHOST AI_NUMERICSERV AI_PASSIVE AI_V4MAPPED
        ALT_DIGITS AM_STR AT_EACCESS AT_FDCWD AT_REMOVEDIR AT_SYMLINK_FOLLOW AT_SYMLINK_NOFOLLOW BC_BASE_MAX
        BC_DIM_MAX BC_SCALE_MAX BC_STRING_MAX BOOT_TIME BUS_ADRALN BUS_ADRERR BUS_MCEERR_AO BUS_MCEERR_AR BUS_OBJERR
        CHARCLASS_NAME_MAX CHAR_BIT CHAR_MAX CHAR_MIN CLD_CONTINUED CLD_DUMPED CLD_EXITED CLD_KILLED CLD_STOPPED
        CLD_TRAPPED CLOCKS_PER_SEC CLOCK_MONOTONIC CLOCK_PROCESS_CPUTIME_ID CLOCK_REALTIME CLOCK_THREAD_CPUTIME_ID
        CMSG_ALIGN CMSG_DATA CMSG_FIRSTHDR CMSG_LEN CMSG_NXTHDR CMSG_SPACE COLL_WEIGHTS_MAX C_IRGRP C_IROTH C_IRUSR
        C_ISBLK C_ISCHR C_ISCTG C_ISDIR C_ISFIFO C_ISGID C_ISLNK C_ISREG C_ISSOCK C_ISUID C_ISVTX C_IWGRP C_IWOTH
        C_IWUSR C_IXGRP C_IXOTH C_IXUSR DAY_1 DAY_2 DAY_3 DAY_4 DAY_5 DAY_6 DAY_7 DBL_DECIMAL_DIG DBL_DIG DBL_EPSILON
        DBL_HAS_SUBNORM DBL_MANT_DIG DBL_MAX DBL_MAX_10_EXP DBL_MAX_EXP DBL_MIN DBL_MIN_10_EXP DBL_MIN_EXP
        DBL_NORM_MAX DBL_TRUE_MIN DBM_INSERT DBM_REPLACE DEAD_PROCESS DECIMAL_DIG DELAYTIMER_MAX DT_BLK DT_CHR DT_DIR
        DT_FIFO DT_LNK DT_MQ DT_REG DT_SEM DT_SHM DT_SOCK DT_TMO DT_UNKNOWN D_FMT D_T_FMT EAI_AGAIN EAI_BADFLAGS
        EAI_FAIL EAI_FAMILY EAI_MEMORY EAI_NONAME EAI_OVERFLOW EAI_SERVICE EAI_SOCKTYPE EAI_SYSTEM ERA_D_FMT
        ERA_D_T_FMT ERA_T_FMT EXIT_FAILURE EXIT_SUCCESS EXPR_NEST_MAX FD_CLOEXEC FD_CLOFORK FD_CLR FD_ISSET FD_SET
        FD_SETSIZE FD_ZERO FE_ALL_EXCEPT FE_DFL_ENV FE_DIVBYZERO FE_DOWNWARD FE_INEXACT FE_INVALID FE_OVERFLOW
        FE_TONEAREST FE_TOWARDZERO FE_UNDERFLOW FE_UPWARD FILENAME_MAX FLT_DECIMAL_DIG FLT_DIG FLT_EPSILON
        FLT_EVAL_METHOD FLT_HAS_SUBNORM FLT_MANT_DIG FLT_MAX FLT_MAX_10_EXP FLT_MAX_EXP FLT_MIN FLT_MIN_10_EXP
        FLT_MIN_EXP FLT_NORM_MAX FLT_RADIX FLT_ROUNDS FLT_TRUE_MIN FNM_NOESCAPE FNM_NOMATCH FNM_NOSYS FNM_PATHNAME
        FNM_PERIOD FOPEN_MAX FPE_CONDTRAP FPE_FLTDIV FPE_FLTINV FPE_FLTOVF FPE_FLTRES FPE_FLTSUB FPE_FLTUND FPE_FLTUNK
        FPE_INTDIV FPE_INTOVF FP_ILOGB0 FP_ILOGBNAN FP_INFINITE FP_NAN FP_NORMAL FP_SUBNORMAL FP_ZERO FTW_CHDIR FTW_D
        FTW_DEPTH FTW_DNR FTW_DP FTW_F FTW_MOUNT FTW_NS FTW_PHYS FTW_SL FTW_SLN F_DUPFD F_DUPFD_CLOEXEC
        F_DUPFD_CLOFORK F_EXLCK F_GETFD F_GETFL F_GETLK F_GETLK64 F_GETOWN F_LOCK F_OFD_GETLK F_OFD_SETLK F_OFD_SETLKW
        F_OK F_RDLCK F_SETFD F_SETFL F_SETLK F_SETLK64 F_SETLKW F_SETLKW64 F_SETOWN F_SHLCK F_TEST F_TLOCK F_ULOCK
        F_UNLCK F_WRLCK GDBM_BACKUP_FAILED GDBM_BAD_AVAIL GDBM_BAD_BUCKET GDBM_BAD_DIR_ENTRY GDBM_BAD_FILE_OFFSET
        GDBM_BAD_HASH_ENTRY GDBM_BAD_HASH_TABLE GDBM_BAD_HEADER GDBM_BAD_MAGIC_NUMBER GDBM_BAD_OPEN_FLAGS
        GDBM_BLOCK_SIZE_ERROR GDBM_BSEXACT GDBM_BUCKET_CACHE_CORRUPTED GDBM_BYTE_SWAPPED GDBM_CACHESIZE
        GDBM_CACHE_AUTO GDBM_CANNOT_REPLACE GDBM_CANT_BE_READER GDBM_CANT_BE_WRITER GDBM_CENTFREE GDBM_CLOERROR
        GDBM_CLOEXEC GDBM_COALESCEBLKS GDBM_DIR_OVERFLOW GDBM_DUMP_FMT_ASCII GDBM_DUMP_FMT_BINARY GDBM_EMPTY_DATABASE
        GDBM_ERR_FILE_MODE GDBM_ERR_FILE_OWNER GDBM_ERR_REALPATH GDBM_ERR_SNAPSHOT_CLONE GDBM_ERR_USAGE GDBM_FAST
        GDBM_FASTMODE GDBM_FILE GDBM_FILE_CLOSE_ERROR GDBM_FILE_EOF GDBM_FILE_OPEN_ERROR GDBM_FILE_READ_ERROR
        GDBM_FILE_SEEK_ERROR GDBM_FILE_STAT_ERROR GDBM_FILE_SYNC_ERROR GDBM_FILE_TRUNCATE_ERROR GDBM_FILE_WRITE_ERROR
        GDBM_GETBLOCKSIZE GDBM_GETBUCKETSIZE GDBM_GETCACHEAUTO GDBM_GETCACHESIZE GDBM_GETCENTFREE GDBM_GETCOALESCEBLKS
        GDBM_GETDBFORMAT GDBM_GETDBNAME GDBM_GETDIRDEPTH GDBM_GETFLAGS GDBM_GETMAXMAPSIZE GDBM_GETMMAP
        GDBM_GETSYNCMODE GDBM_ILLEGAL_DATA GDBM_INSERT GDBM_ITEM_NOT_FOUND GDBM_MALFORMED_DATA GDBM_MALLOC_ERROR
        GDBM_META_MASK_MODE GDBM_META_MASK_OWNER GDBM_NEED_RECOVERY GDBM_NEWDB GDBM_NOLOCK GDBM_NOMMAP GDBM_NO_DBNAME
        GDBM_NO_ERROR GDBM_NUMSYNC GDBM_OPENMASK GDBM_OPT_ALREADY_SET GDBM_OPT_BADVAL GDBM_OPT_ILLEGAL GDBM_PREREAD
        GDBM_RCVR_BACKUP GDBM_RCVR_DEFAULT GDBM_RCVR_ERRFUN GDBM_RCVR_FORCE GDBM_RCVR_MAX_FAILED_BUCKETS
        GDBM_RCVR_MAX_FAILED_KEYS GDBM_RCVR_MAX_FAILURES GDBM_READER GDBM_READER_CANT_DELETE
        GDBM_READER_CANT_REORGANIZE GDBM_READER_CANT_STORE GDBM_REORGANIZE_FAILED GDBM_REPLACE GDBM_SETCACHEAUTO
        GDBM_SETCACHESIZE GDBM_SETCENTFREE GDBM_SETCOALESCEBLKS GDBM_SETMAXMAPSIZE GDBM_SETMMAP GDBM_SETSYNCMODE
        GDBM_SNAPSHOT_BAD GDBM_SNAPSHOT_ERR GDBM_SNAPSHOT_OK GDBM_SNAPSHOT_SAME GDBM_SNAPSHOT_SUSPICIOUS GDBM_SYNC
        GDBM_SYNCMODE GDBM_UNKNOWN_ERROR GDBM_UNKNOWN_UPDATE GDBM_VERSION_MAJOR GDBM_VERSION_MINOR GDBM_VERSION_PATCH
        GDBM_WRCREAT GDBM_WRITER GDBM_XVERIFY GLOB_ABORTED GLOB_APPEND GLOB_DOOFFS GLOB_ERR GLOB_MARK GLOB_NOCHECK
        GLOB_NOESCAPE GLOB_NOMATCH GLOB_NOSORT GLOB_NOSPACE GLOB_NOSYS GLOB_PERIOD HOST_NAME_MAX HUGE_VAL HUGE_VALF
        HUGE_VALL IF_NAMESIZE ILL_BADIADDR ILL_BADSTK ILL_COPROC ILL_ILLADR ILL_ILLOPC ILL_ILLOPN ILL_ILLTRP
        ILL_PRVOPC ILL_PRVREG IN6ADDR_ANY_INIT IN6ADDR_LOOPBACK_INIT IN6_ARE_ADDR_EQUAL IN6_IS_ADDR_LINKLOCAL
        IN6_IS_ADDR_LOOPBACK IN6_IS_ADDR_MC_GLOBAL IN6_IS_ADDR_MC_LINKLOCAL IN6_IS_ADDR_MC_NODELOCAL
        IN6_IS_ADDR_MC_ORGLOCAL IN6_IS_ADDR_MC_SITELOCAL IN6_IS_ADDR_MULTICAST IN6_IS_ADDR_SITELOCAL
        IN6_IS_ADDR_UNSPECIFIED IN6_IS_ADDR_V4COMPAT IN6_IS_ADDR_V4MAPPED INADDR_ALLHOSTS_GROUP INADDR_ALLRTRS_GROUP
        INADDR_ALLSNOOPERS_GROUP INADDR_ANY INADDR_BROADCAST INADDR_DUMMY INADDR_LOOPBACK INADDR_MAX_LOCAL_GROUP
        INADDR_NONE INADDR_UNSPEC_GROUP INET6_ADDRSTRLEN INET_ADDRSTRLEN INIT_PROCESS INT16_C INT16_MAX INT16_MIN
        INT32_C INT32_MAX INT32_MIN INT64_C INT64_MAX INT64_MIN INT8_C INT8_MAX INT8_MIN INTMAX_C INTMAX_MAX
        INTMAX_MIN INTPTR_MAX INTPTR_MIN INT_FAST16_MAX INT_FAST16_MIN INT_FAST32_MAX INT_FAST32_MIN INT_FAST64_MAX
        INT_FAST64_MIN INT_FAST8_MAX INT_FAST8_MIN INT_LEAST16_MAX INT_LEAST16_MIN INT_LEAST32_MAX INT_LEAST32_MIN
        INT_LEAST64_MAX INT_LEAST64_MIN INT_LEAST8_MAX INT_LEAST8_MIN INT_MAX INT_MIN IN_BADCLASS IN_CLASSA
        IN_CLASSA_HOST IN_CLASSA_MAX IN_CLASSA_NET IN_CLASSA_NSHIFT IN_CLASSB IN_CLASSB_HOST IN_CLASSB_MAX
        IN_CLASSB_NET IN_CLASSB_NSHIFT IN_CLASSC IN_CLASSC_HOST IN_CLASSC_NET IN_CLASSC_NSHIFT IN_CLASSD
        IN_EXPERIMENTAL IN_LOOPBACKNET IN_MULTICAST IOV_MAX IPC_CREAT IPC_EXCL IPC_NOWAIT IPC_PRIVATE IPC_RMID IPC_SET
        IPC_STAT IPPORT_BIFFUDP IPPORT_CMDSERVER IPPORT_DAYTIME IPPORT_DISCARD IPPORT_ECHO IPPORT_EFSSERVER
        IPPORT_EXECSERVER IPPORT_FINGER IPPORT_FTP IPPORT_LOGINSERVER IPPORT_MTP IPPORT_NAMESERVER IPPORT_NETSTAT
        IPPORT_RESERVED IPPORT_RJE IPPORT_ROUTESERVER IPPORT_SMTP IPPORT_SUPDUP IPPORT_SYSTAT IPPORT_TELNET
        IPPORT_TFTP IPPORT_TIMESERVER IPPORT_TTYLINK IPPORT_USERRESERVED IPPORT_WHOIS IPPORT_WHOSERVER IPPROTO_AH
        IPPROTO_BEETPH IPPROTO_COMP IPPROTO_DCCP IPPROTO_DSTOPTS IPPROTO_EGP IPPROTO_ENCAP IPPROTO_ESP
        IPPROTO_ETHERNET IPPROTO_FRAGMENT IPPROTO_GRE IPPROTO_HOPOPTS IPPROTO_ICMP IPPROTO_ICMPV6 IPPROTO_IDP
        IPPROTO_IGMP IPPROTO_IP IPPROTO_IPIP IPPROTO_IPV6 IPPROTO_L2TP IPPROTO_MAX IPPROTO_MH IPPROTO_MPLS
        IPPROTO_MPTCP IPPROTO_MTP IPPROTO_NONE IPPROTO_PIM IPPROTO_PUP IPPROTO_RAW IPPROTO_ROUTING IPPROTO_RSVP
        IPPROTO_SCTP IPPROTO_TCP IPPROTO_TP IPPROTO_UDP IPPROTO_UDPLITE IPV6_2292DSTOPTS IPV6_2292HOPLIMIT
        IPV6_2292HOPOPTS IPV6_2292PKTINFO IPV6_2292PKTOPTIONS IPV6_2292RTHDR IPV6_ADDRFORM IPV6_ADDR_PREFERENCES
        IPV6_ADD_MEMBERSHIP IPV6_AUTHHDR IPV6_AUTOFLOWLABEL IPV6_CHECKSUM IPV6_DONTFRAG IPV6_DROP_MEMBERSHIP
        IPV6_DSTOPTS IPV6_FREEBIND IPV6_HDRINCL IPV6_HOPLIMIT IPV6_HOPOPTS IPV6_IPSEC_POLICY IPV6_JOIN_ANYCAST
        IPV6_JOIN_GROUP IPV6_LEAVE_ANYCAST IPV6_LEAVE_GROUP IPV6_MINHOPCOUNT IPV6_MTU IPV6_MTU_DISCOVER
        IPV6_MULTICAST_ALL IPV6_MULTICAST_HOPS IPV6_MULTICAST_IF IPV6_MULTICAST_LOOP IPV6_NEXTHOP IPV6_ORIGDSTADDR
        IPV6_PATHMTU IPV6_PKTINFO IPV6_PMTUDISC_DO IPV6_PMTUDISC_DONT IPV6_PMTUDISC_INTERFACE IPV6_PMTUDISC_OMIT
        IPV6_PMTUDISC_PROBE IPV6_PMTUDISC_WANT IPV6_RECVDSTOPTS IPV6_RECVERR IPV6_RECVERR_RFC4884 IPV6_RECVFRAGSIZE
        IPV6_RECVHOPLIMIT IPV6_RECVHOPOPTS IPV6_RECVORIGDSTADDR IPV6_RECVPATHMTU IPV6_RECVPKTINFO IPV6_RECVRTHDR
        IPV6_RECVTCLASS IPV6_ROUTER_ALERT IPV6_ROUTER_ALERT_ISOLATE IPV6_RTHDR IPV6_RTHDRDSTOPTS IPV6_RTHDR_LOOSE
        IPV6_RTHDR_STRICT IPV6_RTHDR_TYPE_0 IPV6_RXDSTOPTS IPV6_RXHOPOPTS IPV6_TCLASS IPV6_TRANSPARENT
        IPV6_UNICAST_HOPS IPV6_UNICAST_IF IPV6_V6ONLY IPV6_XFRM_POLICY IP_ADD_MEMBERSHIP IP_ADD_SOURCE_MEMBERSHIP
        IP_BIND_ADDRESS_NO_PORT IP_BLOCK_SOURCE IP_CHECKSUM IP_DEFAULT_MULTICAST_LOOP IP_DEFAULT_MULTICAST_TTL
        IP_DROP_MEMBERSHIP IP_DROP_SOURCE_MEMBERSHIP IP_FREEBIND IP_HDRINCL IP_IPSEC_POLICY IP_LOCAL_PORT_RANGE
        IP_MAX_MEMBERSHIPS IP_MINTTL IP_MSFILTER IP_MTU IP_MTU_DISCOVER IP_MULTICAST_ALL IP_MULTICAST_IF
        IP_MULTICAST_LOOP IP_MULTICAST_TTL IP_NODEFRAG IP_OPTIONS IP_ORIGDSTADDR IP_PASSSEC IP_PKTINFO IP_PKTOPTIONS
        IP_PMTUDISC IP_PMTUDISC_DO IP_PMTUDISC_DONT IP_PMTUDISC_INTERFACE IP_PMTUDISC_OMIT IP_PMTUDISC_PROBE
        IP_PMTUDISC_WANT IP_PROTOCOL IP_RECVERR IP_RECVERR_RFC4884 IP_RECVFRAGSIZE IP_RECVOPTS IP_RECVORIGDSTADDR
        IP_RECVRETOPTS IP_RECVTOS IP_RECVTTL IP_RETOPTS IP_ROUTER_ALERT IP_TOS IP_TRANSPARENT IP_TTL IP_UNBLOCK_SOURCE
        IP_UNICAST_IF IP_XFRM_POLICY ITIMER_PROF ITIMER_REAL ITIMER_VIRTUAL LC_ADDRESS LC_ADDRESS_MASK LC_ALL
        LC_ALL_MASK LC_COLLATE LC_COLLATE_MASK LC_CTYPE LC_CTYPE_MASK LC_GLOBAL_LOCALE LC_IDENTIFICATION
        LC_IDENTIFICATION_MASK LC_MEASUREMENT LC_MEASUREMENT_MASK LC_MESSAGES LC_MESSAGES_MASK LC_MONETARY
        LC_MONETARY_MASK LC_NAME LC_NAME_MASK LC_NUMERIC LC_NUMERIC_MASK LC_PAPER LC_PAPER_MASK LC_TELEPHONE
        LC_TELEPHONE_MASK LC_TIME LC_TIME_MASK LDBL_DECIMAL_DIG LDBL_DIG LDBL_EPSILON LDBL_HAS_SUBNORM LDBL_MANT_DIG
        LDBL_MAX LDBL_MAX_10_EXP LDBL_MAX_EXP LDBL_MIN LDBL_MIN_10_EXP LDBL_MIN_EXP LDBL_NORM_MAX LDBL_TRUE_MIN
        LINE_MAX LIO_NOP LIO_NOWAIT LIO_READ LIO_WAIT LIO_WRITE LLONG_MAX LLONG_MIN LOGIN_NAME_MAX LOGIN_PROCESS
        LOG_ALERT LOG_AUTH LOG_AUTHPRIV LOG_CONS LOG_CRIT LOG_CRON LOG_DAEMON LOG_DEBUG LOG_EMERG LOG_ERR LOG_FAC
        LOG_FACMASK LOG_FTP LOG_INFO LOG_KERN LOG_LOCAL0 LOG_LOCAL1 LOG_LOCAL2 LOG_LOCAL3 LOG_LOCAL4 LOG_LOCAL5
        LOG_LOCAL6 LOG_LOCAL7 LOG_LPR LOG_MAIL LOG_MAKEPRI LOG_MASK LOG_NDELAY LOG_NEWS LOG_NFACILITIES LOG_NOTICE
        LOG_NOWAIT LOG_ODELAY LOG_PERROR LOG_PID LOG_PRI LOG_PRIMASK LOG_SYSLOG LOG_UPTO LOG_USER LOG_UUCP LOG_WARNING
        LONG_BIT LONG_MAX LONG_MIN L_ctermid L_tmpnam MAP_32BIT MAP_ABOVE4G MAP_ANON MAP_ANONYMOUS MAP_DENYWRITE
        MAP_EXECUTABLE MAP_FAILED MAP_FILE MAP_FIXED MAP_FIXED_NOREPLACE MAP_GROWSDOWN MAP_HUGETLB MAP_HUGE_MASK
        MAP_HUGE_SHIFT MAP_LOCKED MAP_NONBLOCK MAP_NORESERVE MAP_POPULATE MAP_PRIVATE MAP_SHARED MAP_SHARED_VALIDATE
        MAP_STACK MAP_SYNC MAP_TYPE MATH_ERREXCEPT MATH_ERRNO MB_CUR_MAX MB_LEN_MAX MCL_CURRENT MCL_FUTURE MCL_ONFAULT
        MM_APPL MM_CONSOLE MM_ERROR MM_FIRM MM_HALT MM_HARD MM_INFO MM_NOCON MM_NOMSG MM_NOSEV MM_NOTOK MM_NRECOV
        MM_NULLACT MM_NULLLBL MM_NULLMC MM_NULLSEV MM_NULLTAG MM_NULLTXT MM_OK MM_OPSYS MM_PRINT MM_RECOVER MM_SOFT
        MM_UTIL MM_WARNING MON_1 MON_10 MON_11 MON_12 MON_2 MON_3 MON_4 MON_5 MON_6 MON_7 MON_8 MON_9 MQ_PRIO_MAX
        MSG_BATCH MSG_CMSG_CLOEXEC MSG_CMSG_CLOFORK MSG_CONFIRM MSG_CTRUNC MSG_DONTROUTE MSG_DONTWAIT MSG_EOR
        MSG_ERRQUEUE MSG_FASTOPEN MSG_FIN MSG_MORE MSG_NOERROR MSG_NOSIGNAL MSG_OOB MSG_PEEK MSG_PROXY MSG_RST MSG_SYN
        MSG_TRUNC MSG_WAITALL MSG_WAITFORONE MSG_ZEROCOPY MS_ASYNC MS_INVALIDATE MS_SYNC M_1_PI M_2_PI M_2_SQRTPI M_E
        M_LN10 M_LN2 M_LOG10E M_LOG2E M_PI M_PI_2 M_PI_4 M_SQRT1_2 M_SQRT2 NEW_TIME NI_DGRAM NI_NAMEREQD NI_NOFQDN
        NI_NUMERICHOST NI_NUMERICSERV NL_ARGMAX NL_CAT_LOCALE NL_LANGMAX NL_MSGMAX NL_SETD NL_SETMAX NL_TEXTMAX
        OLD_TIME O_ACCMODE O_APPEND O_ASYNC O_CLOEXEC O_CLOFORK O_CREAT O_DIRECTORY O_DSYNC O_EXCL O_FSYNC O_NDELAY
        O_NOCTTY O_NOFOLLOW O_NONBLOCK O_RDONLY O_RDWR O_RSYNC O_SYNC O_TRUNC O_WRONLY PF_ALG PF_APPLETALK PF_ASH
        PF_ATMPVC PF_ATMSVC PF_AX25 PF_BLUETOOTH PF_BRIDGE PF_CAIF PF_CAN PF_DECnet PF_ECONET PF_FILE PF_IB
        PF_IEEE802154 PF_INET PF_INET6 PF_IPX PF_IRDA PF_ISDN PF_IUCV PF_KCM PF_KEY PF_LLC PF_LOCAL PF_MAX PF_MCTP
        PF_MPLS PF_NETBEUI PF_NETLINK PF_NETROM PF_NFC PF_PACKET PF_PHONET PF_PPPOX PF_QIPCRTR PF_RDS PF_ROSE PF_ROUTE
        PF_RXRPC PF_SECURITY PF_SMC PF_SNA PF_TIPC PF_UNIX PF_UNSPEC PF_VSOCK PF_WANPIPE PF_X25 PF_XDP PM_STR POLL_ERR
        POLL_HUP POLL_IN POLL_MSG POLL_OUT POLL_PRI POSIX_CLOSE_RESTART POSIX_FADV_DONTNEED POSIX_FADV_NOREUSE
        POSIX_FADV_NORMAL POSIX_FADV_RANDOM POSIX_FADV_SEQUENTIAL POSIX_FADV_WILLNEED POSIX_MADV_DONTNEED
        POSIX_MADV_NORMAL POSIX_MADV_RANDOM POSIX_MADV_SEQUENTIAL POSIX_MADV_WILLNEED POSIX_SPAWN_RESETIDS
        POSIX_SPAWN_SETPGROUP POSIX_SPAWN_SETSCHEDPARAM POSIX_SPAWN_SETSCHEDULER POSIX_SPAWN_SETSIGDEF
        POSIX_SPAWN_SETSIGMASK PRIO_MAX PRIO_MIN PRIO_PGRP PRIO_PROCESS PRIO_USER PROT_EXEC PROT_GROWSDOWN
        PROT_GROWSUP PROT_NONE PROT_READ PROT_WRITE PTHREAD_BARRIER_SERIAL_THREAD PTHREAD_CANCELED
        PTHREAD_CANCEL_ASYNCHRONOUS PTHREAD_CANCEL_DEFERRED PTHREAD_CANCEL_DISABLE PTHREAD_CANCEL_ENABLE
        PTHREAD_COND_INITIALIZER PTHREAD_CREATE_DETACHED PTHREAD_CREATE_JOINABLE PTHREAD_DESTRUCTOR_ITERATIONS
        PTHREAD_EXPLICIT_SCHED PTHREAD_INHERIT_SCHED PTHREAD_KEYS_MAX PTHREAD_MUTEX_ADAPTIVE_NP PTHREAD_MUTEX_DEFAULT
        PTHREAD_MUTEX_ERRORCHECK PTHREAD_MUTEX_ERRORCHECK_NP PTHREAD_MUTEX_INITIALIZER PTHREAD_MUTEX_NORMAL
        PTHREAD_MUTEX_RECURSIVE PTHREAD_MUTEX_RECURSIVE_NP PTHREAD_MUTEX_ROBUST PTHREAD_MUTEX_ROBUST_NP
        PTHREAD_MUTEX_STALLED PTHREAD_MUTEX_STALLED_NP PTHREAD_MUTEX_TIMED_NP PTHREAD_ONCE_INIT PTHREAD_PRIO_INHERIT
        PTHREAD_PRIO_NONE PTHREAD_PRIO_PROTECT PTHREAD_PROCESS_PRIVATE PTHREAD_PROCESS_SHARED
        PTHREAD_RWLOCK_DEFAULT_NP PTHREAD_RWLOCK_INITIALIZER PTHREAD_RWLOCK_PREFER_READER_NP
        PTHREAD_RWLOCK_PREFER_WRITER_NONRECURSIVE_NP PTHREAD_RWLOCK_PREFER_WRITER_NP PTHREAD_SCOPE_PROCESS
        PTHREAD_SCOPE_SYSTEM PTHREAD_STACK_MIN PTRDIFF_MAX PTRDIFF_MIN P_ALL P_PGID P_PID P_PIDFD P_tmpdir RAND_MAX
        REG_BADBR REG_BADPAT REG_BADRPT REG_EBRACE REG_EBRACK REG_ECOLLATE REG_ECTYPE REG_EEND REG_EESCAPE REG_ENOSYS
        REG_EPAREN REG_ERANGE REG_ERPAREN REG_ESIZE REG_ESPACE REG_ESUBREG REG_EXTENDED REG_ICASE REG_NEWLINE
        REG_NOERROR REG_NOMATCH REG_NOSUB REG_NOTBOL REG_NOTEOL REG_STARTEND RE_DUP_MAX RLIMIT_AS RLIMIT_CORE
        RLIMIT_CPU RLIMIT_DATA RLIMIT_FSIZE RLIMIT_LOCKS RLIMIT_MEMLOCK RLIMIT_MSGQUEUE RLIMIT_NICE RLIMIT_NLIMITS
        RLIMIT_NOFILE RLIMIT_NPROC RLIMIT_OFILE RLIMIT_RSS RLIMIT_RTPRIO RLIMIT_RTTIME RLIMIT_SIGPENDING RLIMIT_STACK
        RLIM_INFINITY RLIM_NLIMITS RLIM_SAVED_CUR RLIM_SAVED_MAX RTLD_BINDING_MASK RTLD_DEEPBIND RTLD_DEFAULT
        RTLD_GLOBAL RTLD_LAZY RTLD_LOCAL RTLD_NEXT RTLD_NODELETE RTLD_NOLOAD RTLD_NOW RUSAGE_CHILDREN RUSAGE_SELF R_OK
        SA_NOCLDSTOP SA_NOCLDWAIT SA_NODEFER SA_ONSTACK SA_RESETHAND SA_RESTART SA_SIGINFO SCHAR_MAX SCHAR_MIN
        SCHED_FIFO SCHED_OTHER SCHED_RR SCM_RIGHTS SCM_SRCRT SEEK_CUR SEEK_END SEEK_SET SEGV_ACCADI SEGV_ACCERR
        SEGV_ADIDERR SEGV_ADIPERR SEGV_BNDERR SEGV_CPERR SEGV_MAPERR SEGV_MTEAERR SEGV_MTESERR SEGV_PKUERR SEM_FAILED
        SEM_UNDO SEM_VALUE_MAX SHM_EXEC SHM_LOCK SHM_R SHM_RDONLY SHM_REMAP SHM_RND SHM_UNLOCK SHM_W SHRT_MAX SHRT_MIN
        SHUT_RD SHUT_RDWR SHUT_WR SIGEV_NONE SIGEV_SIGNAL SIGEV_THREAD SIGEV_THREAD_ID SIG_ATOMIC_MAX SIG_ATOMIC_MIN
        SIG_BLOCK SIG_DFL SIG_ERR SIG_HOLD SIG_IGN SIG_SETMASK SIG_UNBLOCK SIZE_MAX SI_ASYNCIO SI_ASYNCNL SI_DETHREAD
        SI_KERNEL SI_MESGQ SI_QUEUE SI_SIGIO SI_TIMER SI_TKILL SI_USER SOCK_CLOEXEC SOCK_CLOFORK SOCK_DCCP SOCK_DGRAM
        SOCK_NONBLOCK SOCK_PACKET SOCK_RAW SOCK_RDM SOCK_SEQPACKET SOCK_STREAM SOL_AAL SOL_ALG SOL_ATM SOL_BLUETOOTH
        SOL_CAIF SOL_DCCP SOL_DECNET SOL_ICMPV6 SOL_IP SOL_IPV6 SOL_IRDA SOL_IUCV SOL_KCM SOL_LLC SOL_MCTP SOL_MPTCP
        SOL_NETBEUI SOL_NETLINK SOL_NFC SOL_PACKET SOL_PNPIPE SOL_PPPOL2TP SOL_RAW SOL_RDS SOL_RXRPC SOL_SMC
        SOL_SOCKET SOL_TIPC SOL_TLS SOL_X25 SOL_XDP SO_ACCEPTCONN SO_BROADCAST SO_DEBUG SO_DONTROUTE SO_ERROR
        SO_KEEPALIVE SO_LINGER SO_OOBINLINE SO_RCVBUF SO_RCVLOWAT SO_RCVTIMEO SO_REUSEADDR SO_SNDBUF SO_SNDLOWAT
        SO_SNDTIMEO SO_TIMESTAMP SO_TIMESTAMPING SO_TIMESTAMPNS SO_TYPE SSIZE_MAX SS_DISABLE SS_ONSTACK STDERR_FILENO
        STDIN_FILENO STDOUT_FILENO ST_NOSUID ST_RDONLY S_IFBLK S_IFCHR S_IFDIR S_IFIFO S_IFLNK S_IFMT S_IFREG S_IFSOCK
        S_IRGRP S_IROTH S_IRUSR S_IRWXG S_IRWXO S_IRWXU S_ISBLK S_ISCHR S_ISDIR S_ISFIFO S_ISGID S_ISLNK S_ISREG
        S_ISSOCK S_ISUID S_ISVTX S_IWGRP S_IWOTH S_IWUSR S_IXGRP S_IXOTH S_IXUSR S_TYPEISMQ S_TYPEISSEM S_TYPEISSHM
        TCP_CC_INFO TCP_CM_INQ TCP_CONGESTION TCP_COOKIE_TRANSACTIONS TCP_CORK TCP_DEFER_ACCEPT TCP_FASTOPEN
        TCP_FASTOPEN_CONNECT TCP_FASTOPEN_KEY TCP_FASTOPEN_NO_COOKIE TCP_INFO TCP_INQ TCP_KEEPCNT TCP_KEEPIDLE
        TCP_KEEPINTVL TCP_LINGER2 TCP_MAXSEG TCP_MD5SIG TCP_MD5SIG_EXT TCP_NODELAY TCP_NOTSENT_LOWAT TCP_QUEUE_SEQ
        TCP_QUICKACK TCP_REPAIR TCP_REPAIR_OFF TCP_REPAIR_OFF_NO_WP TCP_REPAIR_ON TCP_REPAIR_OPTIONS TCP_REPAIR_QUEUE
        TCP_REPAIR_WINDOW TCP_SAVED_SYN TCP_SAVE_SYN TCP_SYNCNT TCP_THIN_DUPACK TCP_THIN_LINEAR_TIMEOUTS TCP_TIMESTAMP
        TCP_TX_DELAY TCP_ULP TCP_USER_TIMEOUT TCP_WINDOW_CLAMP TCP_ZEROCOPY_RECEIVE TIMER_ABSTIME TIME_UTC TMP_MAX
        TRAP_BRANCH TRAP_BRKPT TRAP_HWBKPT TRAP_TRACE TRAP_UNK TTY_NAME_MAX T_FMT T_FMT_AMPM UCHAR_MAX UINT16_C
        UINT16_MAX UINT32_C UINT32_MAX UINT64_C UINT64_MAX UINT8_C UINT8_MAX UINTMAX_C UINTMAX_MAX UINTPTR_MAX
        UINT_FAST16_MAX UINT_FAST32_MAX UINT_FAST64_MAX UINT_FAST8_MAX UINT_LEAST16_MAX UINT_LEAST32_MAX
        UINT_LEAST64_MAX UINT_LEAST8_MAX UINT_MAX UIO_MAXIOV ULLONG_MAX ULONG_MAX UL_GETFSIZE UL_SETFSIZE USER_PROCESS
        USHRT_MAX UTIME_NOW UTIME_OMIT WCHAR_MAX WCHAR_MIN WINT_MAX WINT_MIN WORD_BIT WRDE_APPEND WRDE_BADCHAR
        WRDE_BADVAL WRDE_CMDSUB WRDE_DOOFFS WRDE_NOCMD WRDE_NOSPACE WRDE_NOSYS WRDE_REUSE WRDE_SHOWERR WRDE_SYNTAX
        WRDE_UNDEF W_OK X_OK access_count active_reg_t ai_addr ai_addrlen ai_canonname ai_family ai_flags ai_next
        ai_protocol ai_socktype aio_buf aio_cancel aio_error aio_fildes aio_fsync aio_lio_opcode aio_nbytes aio_offset
        aio_read aio_reqprio aio_return aio_sigevent aio_suspend aio_write aligned_alloc and_eq asctime_r
        at_quick_exit backup_name blkcnt_t blksize_t block_size c_cc c_cflag c_iflag c_ispeed c_lflag c_line c_oflag
        c_ospeed cache_count cache_hits cc_t clock_getcpuclockid clock_getres clock_gettime clock_nanosleep
        clock_settime clock_t clockid_t cmsg_len cmsg_level cmsg_type cpu_set_t ctime_r currency_symbol d_fileno d_ino
        d_name d_off d_reclen d_type dbm_clearerr dbm_close dbm_delete dbm_dirfno dbm_error dbm_fetch dbm_firstkey
        dbm_nextkey dbm_open dbm_pagfno dbm_rdonly dbm_store decimal_point dev_t div_t double_t duplicate_keys
        f_bavail f_bfree f_blocks f_bsize f_favail f_ffree f_files f_flag f_frsize f_fsid f_namemax f_type
        failed_buckets failed_keys fatal_func fd_set fds_bits fenv_t fexcept_t file_name float_t fpos_t fpregset_t
        frac_digits fsblkcnt_t fsfilcnt_t gai_strerror gdbm_avail_verify gdbm_bucket_count gdbm_cache_stat
        gdbm_check_syserr gdbm_clear_error gdbm_close gdbm_convert gdbm_copy_meta gdbm_count gdbm_count_t
        gdbm_db_strerror gdbm_delete gdbm_dump gdbm_dump_to_file gdbm_errlist gdbm_errno gdbm_errno_location
        gdbm_error gdbm_exists gdbm_export gdbm_export_to_file gdbm_failure_atomic gdbm_fd_open gdbm_fdesc gdbm_fetch
        gdbm_file_info gdbm_firstkey gdbm_get_cache_stats gdbm_import gdbm_import_from_file gdbm_last_errno
        gdbm_last_syserr gdbm_latest_snapshot gdbm_latest_snapshot_status gdbm_load gdbm_load_from_file
        gdbm_needs_recovery gdbm_nextkey gdbm_open gdbm_recover gdbm_recovery gdbm_recovery_s gdbm_reorganize
        gdbm_set_errno gdbm_setopt gdbm_store gdbm_strerror gdbm_sync gdbm_syserr gdbm_version gdbm_version_cmp
        gdbm_version_number getc_unlocked getchar_unlocked getdate_err getgrgid_r getgrnam_r getlocalename_l
        getlogin_r getpwnam_r getpwuid_r gid_t gl_closedir gl_flags gl_lstat gl_offs gl_opendir gl_pathc gl_pathv
        gl_readdir gl_stat glob_t gmtime_r gr_gid gr_mem gr_name gr_passwd greg_t gregset_t h_addr_list h_addrtype
        h_aliases h_length h_name iconv_close iconv_open iconv_t id_t idtype_t if_freenameindex if_index
        if_indextoname if_name if_nameindex if_nametoindex imaxdiv_t in6_addr in6addr_any in6addr_loopback in_addr
        in_addr_t in_port_t inet_addr inet_lnaof inet_makeaddr inet_netof inet_network inet_ntoa inet_ntop inet_pton
        ino_t int16_t int32_t int64_t int8_t int_curr_symbol int_fast16_t int_fast32_t int_fast64_t int_fast8_t
        int_frac_digits int_least16_t int_least32_t int_least64_t int_least8_t int_n_cs_precedes int_n_sep_by_space
        int_n_sign_posn int_p_cs_precedes int_p_sep_by_space int_p_sign_posn intmax_t intptr_t iov_base iov_len
        ipc_perm ipv6_mreq ipv6mr_interface ipv6mr_multiaddr isalnum_l isalpha_l isblank_l iscntrl_l isdigit_l
        isgraph_l islower_l isprint_l ispunct_l isspace_l isupper_l iswalnum_l iswalpha_l iswblank_l iswcntrl_l
        iswctype_l iswdigit_l iswgraph_l iswlower_l iswprint_l iswpunct_l iswspace_l iswupper_l iswxdigit_l isxdigit_l
        it_interval it_value jmp_buf key_t l_len l_linger l_onoff l_pid l_start l_type l_whence ldiv_t lio_listio
        lldiv_t locale_t localtime_r math_errhandling max_align_t max_failed_buckets max_failed_keys max_failures
        mbstate_t mcontext_t meta_flags mode_t mon_decimal_point mon_grouping mon_thousands_sep mq_attr mq_close
        mq_curmsgs mq_flags mq_getattr mq_maxmsg mq_msgsize mq_notify mq_open mq_receive mq_send mq_setattr
        mq_timedreceive mq_timedsend mq_unlink mqd_t msg_control msg_controllen msg_ctime msg_flags msg_iov msg_iovlen
        msg_lrpid msg_lspid msg_name msg_namelen msg_perm msg_qbytes msg_qnum msg_rtime msg_stime msglen_t msgqnum_t
        msqid_ds n_addrtype n_aliases n_cs_precedes n_name n_net n_sep_by_space n_sign_posn negative_sign nfds_t
        nl_catd nl_item nl_langinfo nl_langinfo_l nlink_t not_eq off_t open_flags open_memstream open_wmemstream or_eq
        p_aliases p_cs_precedes p_name p_proto p_sep_by_space p_sign_posn pid_t positive_sign posix_close posix_devctl
        posix_fadvise posix_fallocate posix_getdents posix_madvise posix_memalign posix_openpt posix_spawn
        posix_spawn_file_actions_addchdir posix_spawn_file_actions_addclose posix_spawn_file_actions_adddup2
        posix_spawn_file_actions_addfchdir posix_spawn_file_actions_addopen posix_spawn_file_actions_destroy
        posix_spawn_file_actions_init posix_spawn_file_actions_t posix_spawnattr_destroy posix_spawnattr_getflags
        posix_spawnattr_getpgroup posix_spawnattr_getschedparam posix_spawnattr_getschedpolicy
        posix_spawnattr_getsigdefault posix_spawnattr_getsigmask posix_spawnattr_init posix_spawnattr_setflags
        posix_spawnattr_setpgroup posix_spawnattr_setschedparam posix_spawnattr_setschedpolicy
        posix_spawnattr_setsigdefault posix_spawnattr_setsigmask posix_spawnattr_t posix_spawnp pthread_atfork
        pthread_attr_destroy pthread_attr_getdetachstate pthread_attr_getguardsize pthread_attr_getinheritsched
        pthread_attr_getschedparam pthread_attr_getschedpolicy pthread_attr_getscope pthread_attr_getstack
        pthread_attr_getstackaddr pthread_attr_getstacksize pthread_attr_init pthread_attr_setdetachstate
        pthread_attr_setguardsize pthread_attr_setinheritsched pthread_attr_setschedparam pthread_attr_setschedpolicy
        pthread_attr_setscope pthread_attr_setstack pthread_attr_setstackaddr pthread_attr_setstacksize pthread_attr_t
        pthread_barrier_destroy pthread_barrier_init pthread_barrier_t pthread_barrier_wait
        pthread_barrierattr_destroy pthread_barrierattr_getpshared pthread_barrierattr_init
        pthread_barrierattr_setpshared pthread_barrierattr_t pthread_cancel pthread_cleanup_pop pthread_cleanup_push
        pthread_cond_broadcast pthread_cond_clockwait pthread_cond_destroy pthread_cond_init pthread_cond_signal
        pthread_cond_t pthread_cond_timedwait pthread_cond_wait pthread_condattr_destroy pthread_condattr_getclock
        pthread_condattr_getpshared pthread_condattr_init pthread_condattr_setclock pthread_condattr_setpshared
        pthread_condattr_t pthread_create pthread_detach pthread_equal pthread_exit pthread_getconcurrency
        pthread_getcpuclockid pthread_getschedparam pthread_getspecific pthread_join pthread_key_create
        pthread_key_delete pthread_key_t pthread_kill pthread_mutex_clocklock pthread_mutex_consistent
        pthread_mutex_destroy pthread_mutex_getprioceiling pthread_mutex_init pthread_mutex_lock
        pthread_mutex_setprioceiling pthread_mutex_t pthread_mutex_timedlock pthread_mutex_trylock
        pthread_mutex_unlock pthread_mutexattr_destroy pthread_mutexattr_getprioceiling pthread_mutexattr_getprotocol
        pthread_mutexattr_getpshared pthread_mutexattr_getrobust pthread_mutexattr_gettype pthread_mutexattr_init
        pthread_mutexattr_setprioceiling pthread_mutexattr_setprotocol pthread_mutexattr_setpshared
        pthread_mutexattr_setrobust pthread_mutexattr_settype pthread_mutexattr_t pthread_once pthread_once_t
        pthread_rwlock_clockrdlock pthread_rwlock_clockwrlock pthread_rwlock_destroy pthread_rwlock_init
        pthread_rwlock_rdlock pthread_rwlock_t pthread_rwlock_timedrdlock pthread_rwlock_timedwrlock
        pthread_rwlock_tryrdlock pthread_rwlock_trywrlock pthread_rwlock_unlock pthread_rwlock_wrlock
        pthread_rwlockattr_destroy pthread_rwlockattr_getkind_np pthread_rwlockattr_getpshared pthread_rwlockattr_init
        pthread_rwlockattr_setkind_np pthread_rwlockattr_setpshared pthread_rwlockattr_t pthread_self
        pthread_setcancelstate pthread_setcanceltype pthread_setconcurrency pthread_setschedparam pthread_setschedprio
        pthread_setspecific pthread_sigmask pthread_spin_destroy pthread_spin_init pthread_spin_lock
        pthread_spin_trylock pthread_spin_unlock pthread_spinlock_t pthread_t pthread_testcancel ptrdiff_t ptsname_r
        putc_unlocked putchar_unlocked pw_dir pw_gecos pw_gid pw_name pw_passwd pw_shell pw_uid qsort_r quick_exit
        rand_r re_dfa_t re_nsub re_pattern_buffer re_syntax_options readdir_r recovered_buckets recovered_keys
        reg_errcode_t reg_syntax_t regex_t register_t regmatch_t regoff_t rlim_cur rlim_max rlim_t rm_eo rm_so
        ru_idrss ru_inblock ru_isrss ru_ixrss ru_majflt ru_maxrss ru_minflt ru_msgrcv ru_msgsnd ru_nivcsw ru_nsignals
        ru_nswap ru_nvcsw ru_oublock ru_stime ru_utime s6_addr s_addr s_aliases s_name s_port s_proto s_reg_t sa_data
        sa_family sa_family_t sa_flags sa_handler sa_mask sa_restorer sa_sigaction sched_get_priority_max
        sched_get_priority_min sched_getparam sched_getscheduler sched_param sched_priority sched_rr_get_interval
        sched_setparam sched_setscheduler sched_yield secure_getenv sem_clockwait sem_close sem_ctime sem_destroy
        sem_flg sem_getvalue sem_init sem_nsems sem_num sem_op sem_open sem_otime sem_perm sem_post sem_t
        sem_timedwait sem_trywait sem_unlink sem_wait semid_ds shm_atime shm_cpid shm_ctime shm_dtime shm_lpid
        shm_nattch shm_open shm_perm shm_segsz shm_unlink shmatt_t shmid_ds si_addr si_addr_lsb si_arch si_band
        si_call_addr si_code si_errno si_fd si_int si_lower si_overrun si_pid si_pkey si_ptr si_signo si_sigval
        si_status si_stime si_syscall si_tid si_timerid si_uid si_upper si_utime si_value sig_atomic_t sigev_notify
        sigev_notify_attributes sigev_notify_function sigev_signo sigev_value sigevent_t siginfo_t sigjmp_buf sigset_t
        sin6_addr sin6_family sin6_flowinfo sin6_port sin6_scope_id sin_addr sin_family sin_port sin_zero sival_int
        sival_ptr size_t sockaddr_in sockaddr_in6 sockaddr_storage sockaddr_un socklen_t speed_t ss_family ss_flags
        ss_size ss_sp ssize_t st_atim st_atime st_blksize st_blocks st_ctim st_ctime st_dev st_gid st_ino st_mode
        st_mtim st_mtime st_nlink st_rdev st_size st_uid stack_t static_assert strcasecmp_l strcoll_l strerror_l
        strerror_r strfmon_l strftime_l strncasecmp_l strtok_r strxfrm_l sun_family sun_path suseconds_t tcflag_t
        thousands_sep time_t timer_create timer_delete timer_getoverrun timer_gettime timer_settime timer_t
        timespec_get tm_gmtoff tm_hour tm_isdst tm_mday tm_min tm_mon tm_sec tm_wday tm_yday tm_year tm_zone
        tms_cstime tms_cutime tms_stime tms_utime tolower_l toupper_l towctrans_l towlower_l towupper_l ttyname_r
        tv_nsec tv_sec tv_usec u_int16_t u_int32_t u_int64_t u_int8_t uc_link uc_mcontext uc_sigmask uc_stack
        ucontext_t uid_t uint16_t uint32_t uint64_t uint8_t uint_fast16_t uint_fast32_t uint_fast64_t uint_fast8_t
        uint_least16_t uint_least32_t uint_least64_t uint_least8_t uintmax_t uintptr_t useconds_t ut_addr_v6 ut_exit
        ut_host ut_id ut_line ut_pid ut_session ut_tv ut_type ut_user va_arg va_copy va_end va_list va_start wchar_t
        wcscasecmp_l wcscoll_l wcsncasecmp_l wcsxfrm_l wctrans_l wctrans_t wctype_l wctype_t we_offs we_wordc we_wordv
        wint_t wordexp_t ws_col ws_row ws_xpixel ws_ypixel xor_eq
        """
#endif
