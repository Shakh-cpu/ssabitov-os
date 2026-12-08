// =====================================================================
//  ssabitov-sbx — помощник песочницы Ssabitov
//
//  ssabitov-sbx seccomp
//      Печатает BPF-фильтр системных вызовов для bwrap --seccomp.
//      Запрещает то, что почти никогда не нужно обычной программе, но
//      часто используется при взломе: ptrace, загрузка модулей ядра,
//      mount, bpf, io_uring, keyctl, создание новых пространств имён,
//      подделка ввода в терминал (TIOCSTI) и т.д.
//
//  ssabitov-sbx has-wayland-sec
//      Код 0, если композитор поддерживает wp-security-context-v1.
//
//  ssabitov-sbx wayland <app_id> <socket> -- <команда...>
//      Создаёт отдельный «ограниченный» Wayland-сокет: программы через
//      него не получают привилегированных протоколов (снимки экрана,
//      виртуальная клавиатура/мышь, панели, перехват ввода и т.п.).
//      Сокет живёт, пока работает команда.
// =====================================================================
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <seccomp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <wayland-client.h>
#include "security-context-v1-client-protocol.h"

static int do_seccomp(void) {
    scmp_filter_ctx ctx = seccomp_init(SCMP_ACT_ALLOW);
    if (!ctx) return 1;
    // правила действуют и для 32-битных вызовов (иначе их можно обойти через int 0x80)
    seccomp_arch_add(ctx, SCMP_ARCH_X86);
    seccomp_arch_add(ctx, SCMP_ARCH_X32);
    static const char *deny[] = {
        "ptrace", "process_vm_readv", "process_vm_writev", "kcmp",
        "kexec_load", "kexec_file_load", "init_module", "finit_module", "delete_module",
        "mount", "umount", "umount2", "pivot_root", "chroot", "move_mount", "open_tree",
        "fsopen", "fsmount", "fsconfig", "fspick", "mount_setattr",
        "swapon", "swapoff", "reboot", "bpf", "perf_event_open", "userfaultfd",
        "keyctl", "add_key", "request_key", "open_by_handle_at", "name_to_handle_at",
        "quotactl", "quotactl_fd", "acct", "settimeofday", "clock_settime", "clock_adjtime", "adjtimex",
        "iopl", "ioperm", "syslog", "vhangup", "uselib", "ustat", "sysfs", "_sysctl", "nfsservctl",
        "lookup_dcookie", "io_uring_setup", "io_uring_enter", "io_uring_register",
        "setns", "unshare", "fanotify_init", NULL };
    for (int i = 0; deny[i]; i++) {
        int nr = seccomp_syscall_resolve_name(deny[i]);
        if (nr != __NR_SCMP_ERROR) seccomp_rule_add(ctx, SCMP_ACT_ERRNO(EPERM), nr, 0);
    }
    // подстановка символов в чужой терминал
    seccomp_rule_add(ctx, SCMP_ACT_ERRNO(EPERM), SCMP_SYS(ioctl), 1, SCMP_A1(SCMP_CMP_MASKED_EQ, 0xFFFFFFFFu, (scmp_datum_t)TIOCSTI));
    seccomp_rule_add(ctx, SCMP_ACT_ERRNO(EPERM), SCMP_SYS(ioctl), 1, SCMP_A1(SCMP_CMP_MASKED_EQ, 0xFFFFFFFFu, (scmp_datum_t)TIOCLINUX));
    // новые пространства имён пользователей (частый путь к уязвимостям ядра)
    seccomp_rule_add(ctx, SCMP_ACT_ERRNO(EPERM), SCMP_SYS(clone), 1, SCMP_A0(SCMP_CMP_MASKED_EQ, CLONE_NEWUSER, CLONE_NEWUSER));
    // clone3 нельзя проверить по флагам — просим glibc перейти на clone
    seccomp_rule_add(ctx, SCMP_ACT_ERRNO(ENOSYS), SCMP_SYS(clone3), 0);
    int rc = seccomp_export_bpf(ctx, STDOUT_FILENO);
    seccomp_release(ctx);
    return rc == 0 ? 0 : 1;
}

static struct wp_security_context_manager_v1 *mgr;
static void reg_global(void *d, struct wl_registry *r, uint32_t name, const char *iface, uint32_t ver) {
    (void)d; (void)ver;
    if (strcmp(iface, wp_security_context_manager_v1_interface.name) == 0)
        mgr = wl_registry_bind(r, name, &wp_security_context_manager_v1_interface, 1);
}
static void reg_remove(void *d, struct wl_registry *r, uint32_t name) { (void)d; (void)r; (void)name; }
static const struct wl_registry_listener reg_listener = { reg_global, reg_remove };

static struct wl_display *connect_mgr(void) {
    struct wl_display *dpy = wl_display_connect(NULL);
    if (!dpy) return NULL;
    struct wl_registry *reg = wl_display_get_registry(dpy);
    wl_registry_add_listener(reg, &reg_listener, NULL);
    wl_display_roundtrip(dpy);
    return dpy;
}

static int do_wayland(const char *appid, const char *path, char **cmd) {
    struct wl_display *dpy = connect_mgr();
    if (!dpy || !mgr) { fprintf(stderr, "ssabitov-sbx: нет wp-security-context-v1\n"); return 2; }
    struct sockaddr_un a = { .sun_family = AF_UNIX };
    if (strlen(path) >= sizeof a.sun_path) return 3;
    strcpy(a.sun_path, path);
    int lfd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    unlink(path);
    if (lfd < 0 || bind(lfd, (struct sockaddr *)&a, sizeof a) < 0 || listen(lfd, 16) < 0) { perror("ssabitov-sbx: socket"); return 3; }
    int p[2];
    if (pipe2(p, O_CLOEXEC) < 0) return 3;
    struct wp_security_context_v1 *sc = wp_security_context_manager_v1_create_listener(mgr, lfd, p[0]);
    char inst[32]; snprintf(inst, sizeof inst, "%d", (int)getpid());
    wp_security_context_v1_set_sandbox_engine(sc, "org.ssabitov.sandbox");
    wp_security_context_v1_set_app_id(sc, appid);
    wp_security_context_v1_set_instance_id(sc, inst);
    wp_security_context_v1_commit(sc);
    wp_security_context_v1_destroy(sc);
    if (wl_display_roundtrip(dpy) < 0) { fprintf(stderr, "ssabitov-sbx: композитор отклонил запрос\n"); return 3; }
    close(lfd); close(p[0]);
    wl_display_disconnect(dpy);
    // пока этот конец открыт (он переходит к команде), сокет работает
    fcntl(p[1], F_SETFD, 0);
    execvp(cmd[0], cmd);
    perror("ssabitov-sbx: exec");
    return 127;
}

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "seccomp") == 0) return do_seccomp();
    if (argc >= 2 && strcmp(argv[1], "has-wayland-sec") == 0) {
        struct wl_display *d = connect_mgr();
        return d && mgr ? 0 : 1;
    }
    if (argc >= 6 && strcmp(argv[1], "wayland") == 0 && strcmp(argv[4], "--") == 0) return do_wayland(argv[2], argv[3], argv + 5);
    fprintf(stderr, "использование: ssabitov-sbx seccomp | has-wayland-sec | wayland <app_id> <socket> -- <команда...>\n");
    return 1;
}
