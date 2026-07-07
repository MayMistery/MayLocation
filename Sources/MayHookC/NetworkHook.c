#include "MayHookConfig.h"
#include <stdio.h>
#include <sys/socket.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <net/if_dl.h>
#include <string.h>
#include <stdlib.h>
#include <unistd.h>
#include <dlfcn.h>

typedef int (*orig_getifaddrs_t)(struct ifaddrs **);
typedef int (*orig_gethostname_t)(char *, size_t);
static orig_getifaddrs_t real_getifaddrs = NULL;
static orig_gethostname_t real_gethostname = NULL;

static void parse_mac(const char *str, unsigned char out[6]) {
    sscanf(str, "%hhx:%hhx:%hhx:%hhx:%hhx:%hhx",
           &out[0], &out[1], &out[2], &out[3], &out[4], &out[5]);
}

int hooked_getifaddrs(struct ifaddrs **ifap) {
    if (!real_getifaddrs) real_getifaddrs = dlsym(RTLD_NEXT, "getifaddrs");
    int ret = real_getifaddrs(ifap);
    if (ret != 0 || !(g_may_config.enabled_layers & MAY_LAYER_NETWORK)) return ret;
    if (g_may_config.mac_address[0] == '\0') return ret;

    unsigned char fake_mac[6];
    parse_mac(g_may_config.mac_address, fake_mac);

    for (struct ifaddrs *ifa = *ifap; ifa; ifa = ifa->ifa_next) {
        if (ifa->ifa_addr && ifa->ifa_addr->sa_family == AF_LINK) {
            struct sockaddr_dl *sdl = (struct sockaddr_dl *)ifa->ifa_addr;
            if (sdl->sdl_alen == 6 && strcmp(ifa->ifa_name, "en0") == 0) {
                memcpy(LLADDR(sdl), fake_mac, 6);
            }
        }
    }
    return ret;
}

int hooked_gethostname(char *name, size_t namelen) {
    if (!(g_may_config.enabled_layers & MAY_LAYER_NETWORK) || g_may_config.hostname[0] == '\0') {
        if (!real_gethostname) real_gethostname = dlsym(RTLD_NEXT, "gethostname");
        return real_gethostname(name, namelen);
    }
    strlcpy(name, g_may_config.hostname, namelen);
    return 0;
}

__attribute__((used, section("__DATA,__interpose")))
static struct { void *replacement; void *original; } interpose_net[] = {
    { (void *)hooked_getifaddrs, (void *)getifaddrs },
    { (void *)hooked_gethostname, (void *)gethostname },
};
