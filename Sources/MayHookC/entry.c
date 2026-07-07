#include "MayHookConfig.h"
#include "fishhook.h"
#include <stdio.h>
#include <string.h>
#include <dlfcn.h>
#include <sys/socket.h>
#include <ifaddrs.h>
#include <net/if_dl.h>
#include <unistd.h>
#include <fcntl.h>
#include <stdarg.h>
#include <sys/sysctl.h>
#include <sys/utsname.h>
#include <IOKit/IOKitLib.h>
#include <CoreFoundation/CoreFoundation.h>
#include <OpenGL/gl.h>

struct MayFingerprintConfig g_may_config = {0};

// --- Original function pointers ---
static int (*orig_getifaddrs)(struct ifaddrs **) = NULL;
static int (*orig_gethostname)(char *, size_t) = NULL;
static int (*orig_sysctlbyname)(const char *, void *, size_t *, void *, size_t) = NULL;
static int (*orig_uname)(struct utsname *) = NULL;
static CFTypeRef (*orig_IORegistryEntryCreateCFProperty)(io_registry_entry_t, CFStringRef, CFAllocatorRef, IOOptionBits) = NULL;
static const GLubyte *(*orig_glGetString)(GLenum) = NULL;

// --- Hook implementations ---

static int hook_getifaddrs(struct ifaddrs **ifap) {
    int ret = orig_getifaddrs(ifap);
    if (ret != 0 || !(g_may_config.enabled_layers & MAY_LAYER_NETWORK)) return ret;
    if (g_may_config.mac_address[0] == '\0') return ret;
    unsigned char fake_mac[6];
    sscanf(g_may_config.mac_address, "%hhx:%hhx:%hhx:%hhx:%hhx:%hhx",
           &fake_mac[0], &fake_mac[1], &fake_mac[2], &fake_mac[3], &fake_mac[4], &fake_mac[5]);
    for (struct ifaddrs *ifa = *ifap; ifa; ifa = ifa->ifa_next) {
        if (ifa->ifa_addr && ifa->ifa_addr->sa_family == AF_LINK) {
            struct sockaddr_dl *sdl = (struct sockaddr_dl *)ifa->ifa_addr;
            if (sdl->sdl_alen == 6 && strcmp(ifa->ifa_name, "en0") == 0)
                memcpy(LLADDR(sdl), fake_mac, 6);
        }
    }
    return ret;
}

static int hook_gethostname(char *name, size_t namelen) {
    if (!(g_may_config.enabled_layers & MAY_LAYER_NETWORK) || g_may_config.hostname[0] == '\0')
        return orig_gethostname(name, namelen);
    strlcpy(name, g_may_config.hostname, namelen);
    return 0;
}

static int hook_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    int ret = orig_sysctlbyname(name, oldp, oldlenp, newp, newlen);
    if (ret != 0 || !oldp || !(g_may_config.enabled_layers & MAY_LAYER_SYSCTL)) return ret;

    if ((strcmp(name, "hw.ncpu") == 0 || strcmp(name, "hw.logicalcpu") == 0 ||
         strcmp(name, "hw.physicalcpu") == 0) && g_may_config.cpu_cores > 0 && *oldlenp >= sizeof(int32_t)) {
        *(int32_t *)oldp = g_may_config.cpu_cores;
    } else if (strcmp(name, "hw.memsize") == 0 && g_may_config.memory_bytes > 0 && *oldlenp >= sizeof(int64_t)) {
        *(int64_t *)oldp = g_may_config.memory_bytes;
    } else if (strcmp(name, "machdep.cpu.brand_string") == 0 && g_may_config.cpu_brand[0] != '\0') {
        strlcpy(oldp, g_may_config.cpu_brand, *oldlenp);
        *oldlenp = strlen(g_may_config.cpu_brand) + 1;
    } else if (strcmp(name, "hw.model") == 0 && g_may_config.model[0] != '\0') {
        strlcpy(oldp, g_may_config.model, *oldlenp);
        *oldlenp = strlen(g_may_config.model) + 1;
    }
    return ret;
}

static int hook_uname(struct utsname *buf) {
    int ret = orig_uname(buf);
    if (ret == 0 && (g_may_config.enabled_layers & MAY_LAYER_SYSCTL)) {
        if (g_may_config.hostname[0] != '\0')
            strlcpy(buf->nodename, g_may_config.hostname, sizeof(buf->nodename));
    }
    return ret;
}

static CFTypeRef hook_IORegistryEntryCreateCFProperty(io_registry_entry_t entry, CFStringRef key,
                                                      CFAllocatorRef allocator, IOOptionBits options) {
    if (g_may_config.enabled_layers & MAY_LAYER_IOKIT) {
        if (CFStringCompare(key, CFSTR("IOPlatformUUID"), 0) == kCFCompareEqualTo && g_may_config.hardware_uuid[0] != '\0')
            return CFStringCreateWithCString(allocator, g_may_config.hardware_uuid, kCFStringEncodingUTF8);
        if (CFStringCompare(key, CFSTR("IOPlatformSerialNumber"), 0) == kCFCompareEqualTo && g_may_config.serial_number[0] != '\0')
            return CFStringCreateWithCString(allocator, g_may_config.serial_number, kCFStringEncodingUTF8);
    }
    return orig_IORegistryEntryCreateCFProperty(entry, key, allocator, options);
}

static const GLubyte *hook_glGetString(GLenum name) {
    if (!(g_may_config.enabled_layers & MAY_LAYER_RENDERER))
        return orig_glGetString(name);
    switch (name) {
        case GL_RENDERER: return (const GLubyte *)"Apple M3 Pro GPU";
        case GL_VENDOR: return (const GLubyte *)"Apple";
        case GL_VERSION: return (const GLubyte *)"4.1 Metal - 89.3";
        default: return orig_glGetString(name);
    }
}

// --- Swift entry point ---
extern void hook_entry(void);

__attribute__((constructor))
static void mayHookInit(void) {
    // Rebind C-level symbols using fishhook (safe, runs after dyld init)
    struct rebinding rebindings[] = {
        {"getifaddrs", (void *)hook_getifaddrs, (void **)&orig_getifaddrs},
        {"gethostname", (void *)hook_gethostname, (void **)&orig_gethostname},
        {"sysctlbyname", (void *)hook_sysctlbyname, (void **)&orig_sysctlbyname},
        {"uname", (void *)hook_uname, (void **)&orig_uname},
        {"IORegistryEntryCreateCFProperty", (void *)hook_IORegistryEntryCreateCFProperty, (void **)&orig_IORegistryEntryCreateCFProperty},
        {"glGetString", (void *)hook_glGetString, (void **)&orig_glGetString},
    };
    rebind_symbols(rebindings, sizeof(rebindings) / sizeof(rebindings[0]));

    // Then call Swift-level hooks (CLLocationManager swizzle + socket client)
    hook_entry();
}
