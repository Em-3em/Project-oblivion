/*
 * oblivd - Project Oblivion daemon (Fase 1)
 *
 * Satu-satunya pengatur profil. Loop ringan yang mengamati:
 *   - layar hidup/mati
 *   - game di depan (cgroup top-app + /proc/<pid>/cmdline, cadangan: dumpsys)
 *   - perubahan config.prop / gamelist.txt / packages.list
 * lalu memanggil `apply.sh` (shell) saat ada perubahan. Daemon tidak menulis
 * node kernel sendiri; semua penulisan node ada di script profil.
 *
 * Catatan: logika deteksi (path cgroup, backlight) belum dites di device asli.
 */
#define _GNU_SOURCE
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <dirent.h>
#include <limits.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/file.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

typedef long long i64;

#define VERSION "0.1.0"
#define LEAVE_DEBOUNCE 2          /* tick tanpa game sebelum keluar gaming */
#define SCRIPT_TIMEOUT_MS 60000   /* batas waktu apply.sh */
#define FALLBACK_POLL_MS 6000     /* interval dumpsys cadangan */
#define SCREEN_POLL_MS 5000       /* interval dumpsys power cadangan */
#define PKGLIST_CHECK_MS 20000    /* interval cek packages.list */
#define LOG_MAX_BYTES 65536

static volatile sig_atomic_t g_stop = 0;

static const char *g_root = "";            /* prefix path sistem (untuk test) */
static const char *g_sh = "/system/bin/sh";
#define DIR_MAX 256 /* batas panjang --moddir / --conf-dir */
static char g_moddir[DIR_MAX];
static char g_confdir[DIR_MAX];
static int g_debug = 0;

/* ---------- util ---------- */

static i64 now_ms(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (i64)ts.tv_sec * 1000LL + ts.tv_nsec / 1000000LL;
}

static void sleep_ms(i64 ms)
{
    struct timespec ts = { (time_t)(ms / 1000), (long)(ms % 1000) * 1000000L };
    nanosleep(&ts, NULL); /* terputus sinyal = tidak masalah */
}

/* path sistem dengan prefix root (kosong di device) */
static void rpath(char *out, size_t n, const char *path)
{
    snprintf(out, n, "%s%s", g_root, path);
}

static void log_msg(const char *fmt, ...)
{
    char path[PATH_MAX], line[512];
    va_list ap;
    time_t t = time(NULL);
    struct tm tmv;
    struct stat st;
    FILE *f;
    size_t len;

    localtime_r(&t, &tmv);
    len = strftime(line, sizeof(line), "[%H:%M:%S] [oblivd] ", &tmv);
    va_start(ap, fmt);
    vsnprintf(line + len, sizeof(line) - len, fmt, ap);
    va_end(ap);

    if (g_debug)
        fprintf(stderr, "%s\n", line);

    snprintf(path, sizeof(path), "%s/daemon.log", g_confdir);
    if (stat(path, &st) == 0 && st.st_size > LOG_MAX_BYTES) {
        char old[PATH_MAX + 8];
        snprintf(old, sizeof(old), "%s.old", path);
        rename(path, old);
    }
    f = fopen(path, "a");
    if (f) {
        fprintf(f, "%s\n", line);
        fclose(f);
    }
}

/* mtime presisi nanodetik: perubahan beruntun dalam 1 detik tetap terdeteksi */
static i64 file_mtime(const char *path)
{
    struct stat st;
    if (stat(path, &st) != 0)
        return -1;
    return (i64)st.st_mtim.tv_sec * 1000000000LL + st.st_mtim.tv_nsec;
}

static void trim(char *s)
{
    char *p = s;
    size_t n;
    while (*p && isspace((unsigned char)*p))
        p++;
    if (p != s)
        memmove(s, p, strlen(p) + 1);
    n = strlen(s);
    while (n > 0 && isspace((unsigned char)s[n - 1]))
        s[--n] = '\0';
}

/* ---------- config.prop ---------- */

/* ambil nilai key (entri terakhir menang); false kalau tidak ada */
static int cfg_get(const char *key, char *out, size_t n)
{
    char path[PATH_MAX], line[256];
    size_t klen = strlen(key);
    int found = 0;
    FILE *f;

    snprintf(path, sizeof(path), "%s/config.prop", g_confdir);
    f = fopen(path, "r");
    if (!f)
        return 0;
    while (fgets(line, sizeof(line), f)) {
        if (strncmp(line, key, klen) == 0 && line[klen] == '=') {
            size_t vl = strlen(line + klen + 1);
            if (vl >= n)
                vl = n - 1;
            memcpy(out, line + klen + 1, vl);
            out[vl] = '\0';
            trim(out);
            found = 1;
        }
    }
    fclose(f);
    return found;
}

static int valid_mode(const char *m)
{
    return !strcmp(m, "auto") || !strcmp(m, "performance") ||
           !strcmp(m, "balance") || !strcmp(m, "powersave");
}

/* ---------- gamelist.txt ---------- */

static char **g_games;
static size_t g_ngames;
static i64 g_games_mtime = -2;

static void games_free(void)
{
    size_t i;
    for (i = 0; i < g_ngames; i++)
        free(g_games[i]);
    free(g_games);
    g_games = NULL;
    g_ngames = 0;
}

static void games_reload(void)
{
    char path[PATH_MAX], line[256];
    size_t cap = 0;
    FILE *f;

    snprintf(path, sizeof(path), "%s/gamelist.txt", g_confdir);
    g_games_mtime = file_mtime(path);
    games_free();
    f = fopen(path, "r");
    if (!f)
        return;
    while (fgets(line, sizeof(line), f)) {
        trim(line);
        if (!line[0] || line[0] == '#')
            continue;
        if (g_ngames == cap) {
            char **tmp;
            cap = cap ? cap * 2 : 64;
            tmp = realloc(g_games, cap * sizeof(char *));
            if (!tmp)
                break;
            g_games = tmp;
        }
        g_games[g_ngames] = strdup(line);
        if (g_games[g_ngames])
            g_ngames++;
    }
    fclose(f);
    log_msg("gamelist dimuat: %zu game", g_ngames);
}

static int is_game(const char *pkg)
{
    size_t i;
    for (i = 0; i < g_ngames; i++)
        if (strcmp(g_games[i], pkg) == 0)
            return 1;
    return 0;
}

/* ---------- deteksi game di depan ---------- */

static const char *const k_topapp_paths[] = {
    "/dev/cpuctl/top-app/cgroup.procs",
    "/dev/cpuset/top-app/cgroup.procs",
    "/dev/stune/top-app/cgroup.procs",
    "/dev/cpuset/top-app/tasks",
    NULL
};

/* nama paket dari /proc/<pid>/cmdline ("pkg" atau "pkg:proc"). */
static int proc_pkg(long pid, char *out, size_t n)
{
    char path[PATH_MAX], rel[64];
    ssize_t r;
    int fd;
    char *colon;

    snprintf(rel, sizeof(rel), "/proc/%ld/cmdline", pid);
    rpath(path, sizeof(path), rel);
    fd = open(path, O_RDONLY | O_CLOEXEC);
    if (fd < 0)
        return 0;
    r = read(fd, out, n - 1);
    close(fd);
    if (r <= 0)
        return 0;
    out[r] = '\0'; /* cmdline dipisah NUL; strlen berhenti di argumen pertama */
    colon = strchr(out, ':');
    if (colon)
        *colon = '\0';
    return out[0] != '\0';
}

/*
 * return: 1 = game ditemukan (out terisi), 0 = tidak ada game,
 *        -1 = tidak ada satupun file cgroup top-app yang bisa dibaca
 */
static int top_game_cgroup(char *out, size_t n)
{
    size_t i;
    for (i = 0; k_topapp_paths[i]; i++) {
        char path[PATH_MAX], line[64];
        FILE *f;
        int found = 0;

        rpath(path, sizeof(path), k_topapp_paths[i]);
        f = fopen(path, "r");
        if (!f)
            continue;
        while (!found && fgets(line, sizeof(line), f)) {
            long pid = strtol(line, NULL, 10);
            char pkg[256];
            if (pid > 0 && proc_pkg(pid, pkg, sizeof(pkg)) && is_game(pkg)) {
                snprintf(out, n, "%s", pkg);
                found = 1;
            }
        }
        fclose(f);
        return found;
    }
    return -1;
}

/* cadangan: dumpsys window, dibatasi interval supaya tidak berat */
static int top_game_dumpsys(char *out, size_t n)
{
    static i64 last_ms = -1000000;
    static char cache[256];
    static int cache_ok;
    char buf[2048];
    size_t len, i;
    FILE *p;
    i64 t = now_ms();

    if (t - last_ms < FALLBACK_POLL_MS) {
        if (cache_ok)
            snprintf(out, n, "%s", cache);
        return cache_ok;
    }
    last_ms = t;
    cache_ok = 0;
    p = popen("dumpsys window 2>/dev/null | grep -E "
              "'mCurrentFocus|mFocusedApp|topResumedActivity' | head -n 2",
              "r");
    if (!p)
        return 0;
    len = fread(buf, 1, sizeof(buf) - 1, p);
    pclose(p);
    buf[len] = '\0';
    for (i = 0; i < g_ngames && !cache_ok; i++) {
        if (strstr(buf, g_games[i])) {
            snprintf(cache, sizeof(cache), "%s", g_games[i]);
            cache_ok = 1;
        }
    }
    if (cache_ok)
        snprintf(out, n, "%s", cache);
    return cache_ok;
}

static int find_top_game(char *out, size_t n)
{
    int r = top_game_cgroup(out, n);
    if (r >= 0)
        return r;
    return top_game_dumpsys(out, n);
}

/* ---------- status layar ---------- */

static int read_brightness(const char *path, int *on)
{
    FILE *f = fopen(path, "r");
    long v;
    if (!f)
        return 0;
    if (fscanf(f, "%ld", &v) == 1) {
        fclose(f);
        *on = v > 0;
        return 1;
    }
    fclose(f);
    return 0;
}

/* glob() baru ada di bionic API 28, jadi scan direktori manual */
static int screen_from_backlight(int *on)
{
    char path[1024], dir[512];
    struct dirent *e;
    DIR *d;

    rpath(path, sizeof(path), "/sys/class/leds/lcd-backlight/brightness");
    if (read_brightness(path, on))
        return 1;

    rpath(dir, sizeof(dir), "/sys/class/backlight");
    d = opendir(dir);
    if (!d)
        return 0;
    while ((e = readdir(d)) != NULL) {
        if (e->d_name[0] == '.')
            continue;
        snprintf(path, sizeof(path), "%s/%.100s/brightness", dir, e->d_name);
        if (read_brightness(path, on)) {
            closedir(d);
            return 1;
        }
    }
    closedir(d);
    return 0;
}

static int screen_on(void)
{
    static i64 last_ms = -1000000;
    static int cache = 1;
    char buf[4096];
    size_t len;
    FILE *p;
    i64 t;
    int on;

    if (screen_from_backlight(&on))
        return on;

    t = now_ms();
    if (t - last_ms < SCREEN_POLL_MS)
        return cache;
    last_ms = t;
    p = popen("dumpsys power 2>/dev/null | grep -E "
              "'mWakefulness=|Display Power: state='", "r");
    if (!p)
        return cache;
    len = fread(buf, 1, sizeof(buf) - 1, p);
    pclose(p);
    buf[len] = '\0';
    if (len == 0)
        return cache; /* tidak tahu: pertahankan nilai terakhir (awal: hidup) */
    cache = strstr(buf, "mWakefulness=Awake") || strstr(buf, "state=ON");
    return cache;
}

/* ---------- panggil script ---------- */

static int run_apply(const char *a1, const char *a2, const char *a3)
{
    char script[PATH_MAX];
    pid_t pid;
    i64 start;
    int status;

    snprintf(script, sizeof(script), "%s/apply.sh", g_moddir);
    pid = fork();
    if (pid < 0) {
        log_msg("fork gagal: %s", strerror(errno));
        return -1;
    }
    if (pid == 0) {
        setenv("OBLIVION_CONF_DIR", g_confdir, 1);
        execl(g_sh, "sh", script, a1, a2 ? a2 : "", a3 ? a3 : "", (char *)NULL);
        _exit(127);
    }
    start = now_ms();
    for (;;) {
        pid_t w = waitpid(pid, &status, WNOHANG);
        if (w == pid)
            break;
        if (w < 0 && errno != EINTR)
            return -1;
        if (now_ms() - start > SCRIPT_TIMEOUT_MS) {
            log_msg("apply.sh %s timeout, dihentikan", a1);
            kill(pid, SIGKILL);
            waitpid(pid, &status, 0);
            return -1;
        }
        sleep_ms(20);
    }
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
}

/* ---------- pidfile ---------- */

static char g_pidfile[PATH_MAX];
static int g_lockfd = -1;

static int pidfile_acquire(void)
{
    char lockfile[PATH_MAX];
    int n;

    n = snprintf(g_pidfile, sizeof(g_pidfile), "%s/oblivd.pid", g_confdir);
    if (n < 0 || (size_t)n >= sizeof(g_pidfile))
        return 0;
    n = snprintf(lockfile, sizeof(lockfile), "%s/oblivd.lock", g_confdir);
    if (n < 0 || (size_t)n >= sizeof(lockfile))
        return 0;

    /* Lock inode harus persisten; jangan unlink file .lock setelah unlock. */
    g_lockfd = open(lockfile, O_CREAT | O_RDWR | O_CLOEXEC, 0600);
    if (g_lockfd < 0)
        return 0;
    if (flock(g_lockfd, LOCK_EX | LOCK_NB) != 0) {
        close(g_lockfd);
        g_lockfd = -1;
        return 0;
    }

    int fd = open(g_pidfile, O_CREAT | O_TRUNC | O_WRONLY | O_CLOEXEC, 0600);
    if (fd < 0) {
        (void)flock(g_lockfd, LOCK_UN);
        close(g_lockfd);
        g_lockfd = -1;
        return 0;
    }
    char pidbuf[32];
    n = snprintf(pidbuf, sizeof(pidbuf), "%ld\\n", (long)getpid());
    if (n <= 0 || write(fd, pidbuf, (size_t)n) != n) {
        close(fd);
        unlink(g_pidfile);
        (void)flock(g_lockfd, LOCK_UN);
        close(g_lockfd);
        g_lockfd = -1;
        return 0;
    }
    close(fd);
    return 1;
}

static void pidfile_release(void)
{
    if (g_pidfile[0]) {
        FILE *f = fopen(g_pidfile, "r");
        long pid = 0;
        if (f) {
            (void)fscanf(f, "%ld", &pid);
            fclose(f);
        }
        if (pid == (long)getpid())
            unlink(g_pidfile);
    }
    if (g_lockfd >= 0) {
        (void)flock(g_lockfd, LOCK_UN);
        close(g_lockfd);
        g_lockfd = -1;
    }
}

/* ---------- loop utama ---------- */

static void on_signal(int sig)
{
    (void)sig;
    g_stop = 1;
}

static void usage(const char *argv0)
{
    fprintf(stderr,
            "oblivd %s\n"
            "pemakaian: %s --moddir DIR --conf-dir DIR [opsi]\n"
            "  --interval-ms N      jeda tiap tick (default 2000)\n"
            "  --pin-interval-ms N  jeda re-pin thread saat gaming (default 8000)\n"
            "  --ticks N            berhenti setelah N tick (default: tak terbatas)\n"
            "  --root DIR           prefix path sistem (untuk test)\n"
            "  --sh PATH            shell untuk apply.sh (default /system/bin/sh)\n"
            "  --debug              log juga ke stderr\n",
            VERSION, argv0);
}

int main(int argc, char **argv)
{
    long interval_ms = 2000, pin_interval_ms = 8000, ticks = -1, tick = 0;
    char cur_profile[32] = "", cur_pkg[256] = "";
    i64 cfg_mtime = -2, pkg_mtime = -2, last_pin = 0, last_pkgcheck = 0;
    int miss = 0, i;
    char packages_list[PATH_MAX];

    for (i = 1; i < argc; i++) {
        const char *a = argv[i];
        int has_val = i + 1 < argc;
        if (!strcmp(a, "--moddir") && has_val) {
            if (strlen(argv[++i]) >= DIR_MAX)
                return 2;
            strcpy(g_moddir, argv[i]);
        } else if (!strcmp(a, "--conf-dir") && has_val) {
            if (strlen(argv[++i]) >= DIR_MAX)
                return 2;
            strcpy(g_confdir, argv[i]);
        }
        else if (!strcmp(a, "--interval-ms") && has_val)
            interval_ms = atol(argv[++i]);
        else if (!strcmp(a, "--pin-interval-ms") && has_val)
            pin_interval_ms = atol(argv[++i]);
        else if (!strcmp(a, "--ticks") && has_val)
            ticks = atol(argv[++i]);
        else if (!strcmp(a, "--root") && has_val)
            g_root = argv[++i];
        else if (!strcmp(a, "--sh") && has_val)
            g_sh = argv[++i];
        else if (!strcmp(a, "--debug"))
            g_debug = 1;
        else {
            usage(argv[0]);
            return 2;
        }
    }
    if (!g_moddir[0] || !g_confdir[0] || interval_ms < 10) {
        usage(argv[0]);
        return 2;
    }

    mkdir(g_confdir, 0755);
    if (!pidfile_acquire()) {
        fprintf(stderr, "oblivd sudah berjalan\n");
        return 1;
    }

    signal(SIGTERM, on_signal);
    signal(SIGINT, on_signal);
    signal(SIGPIPE, SIG_IGN);

    rpath(packages_list, sizeof(packages_list), "/data/system/packages.list");
    log_msg("oblivd %s mulai (moddir=%s)", VERSION, g_moddir);
    run_apply("init", "", "");

    while (!g_stop && (ticks < 0 || tick < ticks)) {
        char gamelist_path[PATH_MAX], mode[32] = "auto", found[256] = "";
        const char *target, *want_pkg = "";
        i64 t = now_ms(), m;
        int cfg_changed = 0, on;

        tick++;

        snprintf(gamelist_path, sizeof(gamelist_path), "%s/gamelist.txt", g_confdir);
        m = file_mtime(gamelist_path);
        if (m != g_games_mtime)
            games_reload();

        {
            char cfg_path[PATH_MAX];
            snprintf(cfg_path, sizeof(cfg_path), "%s/config.prop", g_confdir);
            m = file_mtime(cfg_path);
            if (m != cfg_mtime) {
                cfg_changed = cfg_mtime != -2; /* load awal bukan "perubahan" */
                cfg_mtime = m;
            }
        }
        if (cfg_get("mode", mode, sizeof(mode)) && !valid_mode(mode)) {
            log_msg("mode tidak dikenal '%s', pakai auto", mode);
            snprintf(mode, sizeof(mode), "auto");
        }

        if (cfg_changed)
            run_apply("config", "", "");

        on = screen_on();
        if (!on) {
            target = !strcmp(mode, "auto") ? "powersave" : mode;
            miss = 0;
        } else if (strcmp(mode, "auto") != 0) {
            target = mode;
            miss = 0;
        } else {
            int r = find_top_game(found, sizeof(found));
            if (r > 0) {
                miss = 0;
                target = "gaming";
                want_pkg = found;
            } else if (!strcmp(cur_profile, "gaming") && ++miss < LEAVE_DEBOUNCE) {
                target = "gaming"; /* tahan: mungkin sekadar tarik notifikasi */
                want_pkg = cur_pkg;
            } else {
                target = "balance";
            }
        }

        if (strcmp(target, cur_profile) != 0 || strcmp(want_pkg, cur_pkg) != 0 ||
            cfg_changed) {
            log_msg("profil: %s -> %s %s", cur_profile[0] ? cur_profile : "-",
                    target, want_pkg);
            run_apply("profile", target, want_pkg);
            snprintf(cur_profile, sizeof(cur_profile), "%s", target);
            snprintf(cur_pkg, sizeof(cur_pkg), "%s", want_pkg);
            last_pin = t;
        } else if (!strcmp(cur_profile, "gaming") && t - last_pin >= pin_interval_ms) {
            run_apply("pin", cur_pkg, "");
            last_pin = t;
        }

        if (t - last_pkgcheck >= PKGLIST_CHECK_MS) {
            last_pkgcheck = t;
            m = file_mtime(packages_list);
            if (m != pkg_mtime) {
                if (pkg_mtime != -2)
                    run_apply("scan", "", "");
                pkg_mtime = m;
            }
        }

        if (!g_stop && (ticks < 0 || tick < ticks))
            sleep_ms(interval_ms);
    }

    log_msg("oblivd berhenti");
    pidfile_release();
    games_free();
    return 0;
}
