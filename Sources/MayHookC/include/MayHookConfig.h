#ifndef MayHookConfig_h
#define MayHookConfig_h

#include <stdint.h>

#define MAY_SOCKET_PATH_PREFIX "/tmp/maylocation-"
#define MAY_MAX_HOSTNAME_LEN 256
#define MAY_MAX_SERIAL_LEN 20
#define MAY_MAX_UUID_LEN 40
#define MAY_MAX_MODEL_LEN 64
#define MAY_MAX_CPU_BRAND_LEN 128
#define MAY_MAX_MAC_LEN 18

struct MayFingerprintConfig {
    char hardware_uuid[MAY_MAX_UUID_LEN];
    char serial_number[MAY_MAX_SERIAL_LEN];
    char model[MAY_MAX_MODEL_LEN];
    char hostname[MAY_MAX_HOSTNAME_LEN];
    char mac_address[MAY_MAX_MAC_LEN];
    char cpu_brand[MAY_MAX_CPU_BRAND_LEN];
    int32_t cpu_cores;
    int64_t memory_bytes;
    uint32_t canvas_seed;
    uint32_t audio_seed;
    int enabled_layers;
};

#define MAY_LAYER_IOKIT      (1 << 0)
#define MAY_LAYER_NETWORK    (1 << 1)
#define MAY_LAYER_SYSCTL     (1 << 2)
#define MAY_LAYER_FILESYSTEM (1 << 3)
#define MAY_LAYER_RENDERER   (1 << 4)

extern struct MayFingerprintConfig g_may_config;

#endif
