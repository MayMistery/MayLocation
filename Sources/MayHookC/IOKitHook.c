#include "MayHookConfig.h"
#include <IOKit/IOKitLib.h>
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <string.h>

struct MayFingerprintConfig g_may_config = {0};

typedef CFTypeRef (*orig_IORegistryEntryCreateCFProperty_t)(io_registry_entry_t, CFStringRef, CFAllocatorRef, IOOptionBits);
static orig_IORegistryEntryCreateCFProperty_t orig_IORegistryEntryCreateCFProperty = NULL;

CFTypeRef hooked_IORegistryEntryCreateCFProperty(io_registry_entry_t entry, CFStringRef key,
                                                  CFAllocatorRef allocator, IOOptionBits options) {
    if (!orig_IORegistryEntryCreateCFProperty) {
        orig_IORegistryEntryCreateCFProperty = dlsym(RTLD_NEXT, "IORegistryEntryCreateCFProperty");
    }
    if (!(g_may_config.enabled_layers & MAY_LAYER_IOKIT)) {
        return orig_IORegistryEntryCreateCFProperty(entry, key, allocator, options);
    }
    if (CFStringCompare(key, CFSTR("IOPlatformUUID"), 0) == kCFCompareEqualTo) {
        if (g_may_config.hardware_uuid[0] != '\0') {
            return CFStringCreateWithCString(allocator, g_may_config.hardware_uuid, kCFStringEncodingUTF8);
        }
    }
    if (CFStringCompare(key, CFSTR("IOPlatformSerialNumber"), 0) == kCFCompareEqualTo) {
        if (g_may_config.serial_number[0] != '\0') {
            return CFStringCreateWithCString(allocator, g_may_config.serial_number, kCFStringEncodingUTF8);
        }
    }
    return orig_IORegistryEntryCreateCFProperty(entry, key, allocator, options);
}

__attribute__((used, section("__DATA,__interpose")))
static struct { void *replacement; void *original; } interpose_iokit[] = {
    { (void *)hooked_IORegistryEntryCreateCFProperty, (void *)IORegistryEntryCreateCFProperty },
};
