#include "MayHookConfig.h"
#include <fcntl.h>
#include <unistd.h>
#include <string.h>
#include <stdlib.h>
#include <dlfcn.h>
#include <stdarg.h>

typedef int (*orig_open_t)(const char *, int, ...);
typedef ssize_t (*orig_read_t)(int, void *, size_t);
static orig_open_t real_open = NULL;
static orig_read_t real_read = NULL;

#define MAX_INTERCEPTS 8
static struct {
    int fd;
    char fake_content[512];
    size_t fake_len;
    size_t read_offset;
} intercepted_fds[MAX_INTERCEPTS];
static int intercept_count = 0;

static const char *should_intercept(const char *path) {
    if (!(g_may_config.enabled_layers & MAY_LAYER_FILESYSTEM)) return NULL;
    if (g_may_config.hardware_uuid[0] == '\0') return NULL;
    if (strstr(path, "/Claude/ant-did") != NULL) return g_may_config.hardware_uuid;
    if (strstr(path, "machine-id") != NULL) return g_may_config.hardware_uuid;
    return NULL;
}

int hooked_open(const char *path, int flags, ...) {
    if (!real_open) real_open = dlsym(RTLD_NEXT, "open");
    mode_t mode = 0;
    if (flags & O_CREAT) {
        va_list ap;
        va_start(ap, flags);
        mode = va_arg(ap, int);
        va_end(ap);
    }

    const char *fake = should_intercept(path);
    if (fake && (flags & O_ACCMODE) == O_RDONLY) {
        int fd = real_open("/dev/null", O_RDONLY);
        if (fd >= 0 && intercept_count < MAX_INTERCEPTS) {
            int idx = intercept_count++;
            intercepted_fds[idx].fd = fd;
            intercepted_fds[idx].read_offset = 0;
            if (strstr(path, "ant-did")) {
                // base64 encode the UUID
                static const char b64[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
                size_t len = strlen(fake);
                char *out = intercepted_fds[idx].fake_content;
                int j = 0;
                for (size_t i = 0; i < len; i += 3) {
                    unsigned char a = fake[i], b2 = (i+1 < len) ? fake[i+1] : 0, c = (i+2 < len) ? fake[i+2] : 0;
                    out[j++] = b64[a >> 2];
                    out[j++] = b64[((a & 3) << 4) | (b2 >> 4)];
                    out[j++] = (i+1 < len) ? b64[((b2 & 0xF) << 2) | (c >> 6)] : '=';
                    out[j++] = (i+2 < len) ? b64[c & 0x3F] : '=';
                }
                out[j] = '\0';
                intercepted_fds[idx].fake_len = j;
            } else {
                strlcpy(intercepted_fds[idx].fake_content, fake, sizeof(intercepted_fds[idx].fake_content));
                intercepted_fds[idx].fake_len = strlen(fake);
            }
        }
        return fd;
    }
    if (flags & O_CREAT) return real_open(path, flags, mode);
    return real_open(path, flags);
}

ssize_t hooked_read(int fd, void *buf, size_t nbyte) {
    if (!real_read) real_read = dlsym(RTLD_NEXT, "read");
    for (int i = 0; i < intercept_count; i++) {
        if (intercepted_fds[i].fd == fd) {
            size_t remaining = intercepted_fds[i].fake_len - intercepted_fds[i].read_offset;
            if (remaining == 0) return 0;
            size_t to_copy = (nbyte < remaining) ? nbyte : remaining;
            memcpy(buf, intercepted_fds[i].fake_content + intercepted_fds[i].read_offset, to_copy);
            intercepted_fds[i].read_offset += to_copy;
            return (ssize_t)to_copy;
        }
    }
    return real_read(fd, buf, nbyte);
}

__attribute__((used, section("__DATA,__interpose")))
static struct { void *replacement; void *original; } interpose_file[] = {
    { (void *)hooked_open, (void *)open },
    { (void *)hooked_read, (void *)read },
};
