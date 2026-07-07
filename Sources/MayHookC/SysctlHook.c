#include "MayHookConfig.h"
#include <sys/sysctl.h>
#include <sys/utsname.h>
#include <string.h>
#include <dlfcn.h>

typedef int (*orig_sysctlbyname_t)(const char *, void *, size_t *, void *, size_t);
typedef int (*orig_uname_t)(struct utsname *);
static orig_sysctlbyname_t real_sysctlbyname = NULL;
static orig_uname_t real_uname = NULL;

int hooked_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (!real_sysctlbyname) real_sysctlbyname = dlsym(RTLD_NEXT, "sysctlbyname");
    if (!(g_may_config.enabled_layers & MAY_LAYER_SYSCTL)) {
        return real_sysctlbyname(name, oldp, oldlenp, newp, newlen);
    }
    int ret = real_sysctlbyname(name, oldp, oldlenp, newp, newlen);
    if (ret == 0 && oldp) {
        if (strcmp(name, "hw.ncpu") == 0 || strcmp(name, "hw.logicalcpu") == 0 ||
            strcmp(name, "hw.physicalcpu") == 0 || strcmp(name, "hw.activecpu") == 0) {
            if (g_may_config.cpu_cores > 0 && *oldlenp >= sizeof(int32_t)) {
                *(int32_t *)oldp = g_may_config.cpu_cores;
            }
        } else if (strcmp(name, "hw.memsize") == 0) {
            if (g_may_config.memory_bytes > 0 && *oldlenp >= sizeof(int64_t)) {
                *(int64_t *)oldp = g_may_config.memory_bytes;
            }
        } else if (strcmp(name, "machdep.cpu.brand_string") == 0) {
            if (g_may_config.cpu_brand[0] != '\0') {
                strlcpy(oldp, g_may_config.cpu_brand, *oldlenp);
                *oldlenp = strlen(g_may_config.cpu_brand) + 1;
            }
        } else if (strcmp(name, "hw.model") == 0) {
            if (g_may_config.model[0] != '\0') {
                strlcpy(oldp, g_may_config.model, *oldlenp);
                *oldlenp = strlen(g_may_config.model) + 1;
            }
        }
    }
    return ret;
}

int hooked_uname(struct utsname *buf) {
    if (!real_uname) real_uname = dlsym(RTLD_NEXT, "uname");
    int ret = real_uname(buf);
    if (ret == 0 && (g_may_config.enabled_layers & MAY_LAYER_SYSCTL)) {
        if (g_may_config.hostname[0] != '\0') {
            strlcpy(buf->nodename, g_may_config.hostname, sizeof(buf->nodename));
        }
    }
    return ret;
}

__attribute__((used, section("__DATA,__interpose")))
static struct { void *replacement; void *original; } interpose_sys[] = {
    { (void *)hooked_sysctlbyname, (void *)sysctlbyname },
    { (void *)hooked_uname, (void *)uname },
};
