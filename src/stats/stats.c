/* ssabitov-stats — сведения для панели: cpu%|ram%|ssd%|rx KB/s|tx KB/s|батарея%|статус
 * Без аргументов: одна строка (замер 1 с). С аргументом N: постоянный поток, строка каждые N секунд.
 * Читает /proc и /sys напрямую — ни одного дочернего процесса (прежний shell-скрипт запускал ~10 за раз). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <dirent.h>
#include <sys/statvfs.h>

static void cpu(unsigned long long *busy, unsigned long long *idle) {
    unsigned long long u = 0, n = 0, s = 0, i = 0, w = 0, q = 0, sq = 0, st = 0;
    FILE *f = fopen("/proc/stat", "r"); *busy = *idle = 0; if (!f) return;
    if (fscanf(f, "cpu %llu %llu %llu %llu %llu %llu %llu %llu", &u, &n, &s, &i, &w, &q, &sq, &st) >= 4) { *busy = u + n + s + q + sq + st; *idle = i + w; }
    fclose(f);
}
static void net(unsigned long long *rx, unsigned long long *tx) {
    char line[512]; FILE *f = fopen("/proc/net/dev", "r"); *rx = *tx = 0; if (!f) return;
    for (int k = 0; fgets(line, sizeof line, f); k++) {
        if (k < 2) continue;
        char *c = strchr(line, ':'); if (!c) continue; *c = 0;
        char *name = line; while (*name == ' ') name++;
        if (!strcmp(name, "lo")) continue;
        unsigned long long r, d; unsigned long long a[7];
        if (sscanf(c + 1, "%llu %llu %llu %llu %llu %llu %llu %llu %llu", &r, &a[0], &a[1], &a[2], &a[3], &a[4], &a[5], &a[6], &d) == 9) { *rx += r; *tx += d; }
    }
    fclose(f);
}
static int mem(void) {
    char k[64]; unsigned long long v, t = 0, a = 0; FILE *f = fopen("/proc/meminfo", "r"); if (!f) return 0;
    while (fscanf(f, "%63s %llu kB\n", k, &v) == 2) { if (!strcmp(k, "MemTotal:")) t = v; else if (!strcmp(k, "MemAvailable:")) { a = v; break; } }
    fclose(f); return t ? (int)(100 * (t - a) / t) : 0;
}
static int disk(void) {
    struct statvfs s; if (statvfs("/", &s) || !s.f_blocks) return 0;
    unsigned long long used = (s.f_blocks - s.f_bfree), avail = s.f_bavail;
    return used + avail ? (int)((100 * used + used + avail - 1) / (used + avail)) : 0; /* как df: округление вверх */
}
static void battery(int *cap, char *st, size_t n) {
    *cap = -1; snprintf(st, n, "none");
    DIR *d = opendir("/sys/class/power_supply"); if (!d) return;
    struct dirent *e; char p[512];
    while ((e = readdir(d))) {
        if (strncmp(e->d_name, "BAT", 3)) continue;
        snprintf(p, sizeof p, "/sys/class/power_supply/%s/capacity", e->d_name);
        FILE *f = fopen(p, "r"); if (!f) continue;
        if (fscanf(f, "%d", cap) != 1) { *cap = -1; }
        fclose(f);
        snprintf(p, sizeof p, "/sys/class/power_supply/%s/status", e->d_name);
        f = fopen(p, "r"); if (f) { if (fscanf(f, "%31s", st) != 1) snprintf(st, n, "Unknown"); fclose(f); } else snprintf(st, n, "Unknown");
        break;
    }
    closedir(d);
}
int main(int argc, char **argv) {
    int every = argc > 1 ? atoi(argv[1]) : 0; int wait = every > 0 ? every : 1;
    unsigned long long b1, i1, r1, t1, b2, i2, r2, t2;
    cpu(&b1, &i1); net(&r1, &t1);
    for (;;) {
        sleep(wait);
        cpu(&b2, &i2); net(&r2, &t2);
        unsigned long long db = b2 - b1, di = i2 - i1; int c = db + di ? (int)(100 * db / (db + di)) : 0;
        int cap; char st[32]; battery(&cap, st, sizeof st);
        printf("%d|%d|%d|%llu|%llu|%d|%s\n", c, mem(), disk(), (r2 - r1) / 1024 / wait, (t2 - t1) / 1024 / wait, cap, st);
        fflush(stdout);
        if (every <= 0) return 0;
        b1 = b2; i1 = i2; r1 = r2; t1 = t2;
    }
}
