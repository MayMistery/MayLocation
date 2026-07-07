# MayLocation — macOS Location Simulator Design

**Date:** 2026-07-07  
**Status:** Validated (POC verified on macOS 26.4.1, SIP enabled)

## Overview

A macOS 26 native app that intercepts CoreLocation and device identification APIs at the consumer side — injecting a hook dylib into target processes so they receive fake GPS coordinates AND a fabricated device identity. Combines location simulation with full fingerprint randomization. No SIP disable, no root privilege, no external hardware required.

## Target Scope

| Target Type | Method | Supported |
|-------------|--------|-----------|
| Own apps (Debug builds) | DYLD_INSERT_LIBRARIES | Yes |
| Side-loaded apps (.dmg, brew, Electron) | DYLD_INSERT_LIBRARIES or task_for_pid | Yes |
| App Store apps (hardened runtime) | — | No |
| Apple system apps | — | No |

## Architecture

```
┌───────────────────────────────────────────────────────────────┐
│  MayLocation.app (SwiftUI, single process)                    │
│                                                               │
│  ┌──────────┐ ┌──────────┐ ┌────────────┐ ┌──────────────┐   │
│  │Map Panel │ │Control   │ │ GPS Sim    │ │ Fingerprint  │   │
│  │(MapKit)  │ │Panel     │ │ Engine     │ │ Profile Mgr  │   │
│  └────┬─────┘ └────┬─────┘ └─────┬──────┘ └──────┬───────┘   │
│       │             │             │               │           │
│  ┌────┴─────────────┴─────────────┴───────────────┴────────┐  │
│  │        Coordination Layer (Unix Socket Server)           │  │
│  │        • Location coords + GPS params                    │  │
│  │        • Fingerprint profile data                        │  │
│  └──────────────────────┬──────────────────────────────────┘  │
│                         │                                     │
│  ┌──────────────────────┴──────────────────────────────────┐  │
│  │        Injection Engine                                  │  │
│  │  • Process list enumeration (NSWorkspace)                │  │
│  │  • DYLD env launch for new processes                     │  │
│  │  • task_for_pid + mach inject for running procs          │  │
│  └──────────────────────┬──────────────────────────────────┘  │
│                         │                                     │
│  ┌──────────────────────┴──────────────────────────────────┐  │
│  │        NMEA TCP Server (:4352)                           │  │
│  └─────────────────────────────────────────────────────────┘  │
└──────────────────────────┬────────────────────────────────────┘
                           │ inject dylib
              ┌────────────┴────────────────────┐
              │  Target App Process              │
              │  ┌────────────────────────────┐  │
              │  │  libMayHook.dylib           │  │
              │  │  ├─ Location Swizzle        │  │
              │  │  ├─ IOKit Hook (UUID/SN)    │  │
              │  │  ├─ Network Hook (MAC/host) │  │
              │  │  ├─ Sysctl Hook (CPU/mem)   │  │
              │  │  ├─ FileSystem Hook (IDs)   │  │
              │  │  ├─ Renderer Hook (canvas)  │  │
              │  │  └─ Socket Client (config)  │  │
              │  └────────────────────────────┘  │
              └─────────────────────────────────┘
```

## Modules

### 1. UI Layer (SwiftUI, Split Panel)

**Left Panel — Control (tabbed):**

**Tab 1: Location**
- Target process picker (running processes list with filter)
- Coordinate input (manual lat/lon/alt or map click)
- GPS simulation parameters:
  - Jitter radius (1-20m, default 5m)
  - Update frequency (0.5-5 Hz, default 1 Hz)
  - Accuracy range (min/max horizontal accuracy)
  - Cold start simulation toggle
- Injection status indicator per target
- NMEA server status + connected clients count

**Tab 2: Fingerprint Profile**
- Active profile selector (dropdown)
- Profile editor:
  - Hardware: UUID, serial, model (auto-generate or manual)
  - Network: MAC address, hostname
  - System: CPU brand/cores, memory, OS version
  - Renderer: canvas seed, audio seed, WebGL string
- "Randomize All" button — generates a fresh coherent profile
- "Import from System" — captures current real values as a baseline
- Profile CRUD: create / duplicate / rename / delete
- Per-field toggle: enable/disable individual hooks

**Right Panel — Map + Verification:**
- MapKit view (supports standard/satellite/hybrid)
- Click-to-set-location interaction
- Current fake position marker (with jitter visualization ring)
- Search bar for address/POI lookup

**Design Language:**
- macOS 26 native: Liquid Glass toolbar, SF Symbols
- Split view with adjustable divider
- Dark/Light mode adaptive
- Compact information density suitable for a professional dev tool

### 2. Injection Engine

Two injection paths:

**Path A: Launch with DYLD (preferred for new processes)**
- User picks app bundle → MayLocation launches it with `DYLD_INSERT_LIBRARIES` env var pointing to `libMayHook.dylib`
- Simplest and most reliable path
- Works for any app without hardened runtime

**Path B: Runtime injection via task_for_pid (for already-running processes)**
- Requires `DevToolsSecurity -enable` (one-time setup)
- Main app signed with `com.apple.security.cs.debugger` entitlement
- Steps:
  1. `task_for_pid(target_pid)` → get task port
  2. `mach_vm_allocate` → allocate memory in target
  3. Write dylib path string into target memory
  4. Create remote thread calling `dlopen(path, RTLD_NOW)`
  5. dylib constructor (`__attribute__((constructor))`) calls `hook_entry()`

### 3. libMayHook.dylib (Injected Agent)

**Swizzle targets:**
- `CLLocationManager.location` (property getter) → returns `makeFakeLocation()`
- `CLLocationManager.startUpdatingLocation` → calls original + starts fake update timer
- `CLLocationManager.requestLocation` → immediately fires delegate with fake location

**Fake CLLocation construction:**
- `coordinate`: target lat/lon + Gaussian jitter
- `altitude`: target altitude ± 2m noise
- `horizontalAccuracy`: random in configured range (default 5-15m)
- `verticalAccuracy`: random 3-10m
- `speed`: 0.0 (stationary mode; future: route mode)
- `course`: random 0-360°
- `timestamp`: current Date()
- `sourceInformation`: nil (doesn't trigger `isSimulatedBySoftware`)

**Communication:**
- Connects to MayLocation's Unix Domain Socket (`/tmp/maylocation-{pid}.sock`)
- Receives coordinate updates as CSV: `lat,lon,alt,jitter_radius,accuracy_min,accuracy_max`
- Reconnects automatically if socket drops

### 4. GPS Simulation Engine

Responsible for making fake GPS data look realistic:

**Position jitter model:**
- Gaussian random walk with configurable σ (default 3m)
- Bounded within max radius (default 8m from target)
- Temporal correlation (each position is influenced by previous, not fully random)

**Cold start simulation:**
- First 5s: large accuracy (50-100m), rapidly improving
- 5-15s: settling (15-30m)
- After 15s: steady state (5-15m)

**Satellite constellation model:**
- Simulates 6-12 visible GPS satellites
- Generates realistic PRN numbers, elevation, azimuth, SNR
- HDOP/VDOP calculated from simulated geometry
- Consistent with reported accuracy values

### 5. NMEA TCP Server

Standard NMEA-0183 sentences output at 1Hz:

| Sentence | Content |
|----------|---------|
| `$GPGGA` | Fix data: time, position, quality, satellites, HDOP, altitude |
| `$GPRMC` | Recommended minimum: time, status, position, speed, course, date |
| `$GPGSV` | Satellites in view: PRN, elevation, azimuth, SNR per satellite |
| `$GPGSA` | DOP and active satellites |

- Listens on `localhost:4352`
- Supports multiple simultaneous TCP clients
- Data synchronized with GPS Simulation Engine
- Valid checksums on all sentences

### 6. Fingerprint Randomization Engine

Extends `libMayHook.dylib` to intercept all device identification APIs, making the target process appear as a different machine entirely.

**Hook Layer 1: IOKit (Hardware Identifiers)**

| Target | Hook Method | Effect |
|--------|-------------|--------|
| `IOPlatformUUID` | Hook `IORegistryEntryCreateCFProperty` for key "IOPlatformUUID" | Return random UUID |
| `IOPlatformSerialNumber` | Same hook, key "IOPlatformSerialNumber" | Return random 10-12 char alphanumeric |
| `hw.model` via sysctl | Hook `sysctl` for `CTL_HW` + `HW_MODEL` | Return randomized model string |
| `ioreg` command | Hook `posix_spawn`/`NSTask` — if argv contains "ioreg", redirect to our fake ioreg shim | Return fully fabricated IORegistry output |

**Hook Layer 2: Network Identifiers**

| Target | Hook Method | Effect |
|--------|-------------|--------|
| MAC address | Hook `getifaddrs()` — patch `AF_LINK` entries | Return randomized MAC (preserving OUI vendor prefix for realism) |
| Hostname | Hook `gethostname()` | Return configured fake hostname |
| Network interfaces | Hook `getifaddrs()` — modify interface names/addresses | Consistent fake network topology |

**Hook Layer 3: System Metadata**

| Target | Hook Method | Effect |
|--------|-------------|--------|
| `sysctl(hw.ncpu)` | Hook `sysctl()` for hw.* keys | Return configured CPU core count |
| `sysctl(hw.memsize)` | Same | Return configured memory size |
| `sysctl(hw.cpufamily)` | Same | Return different CPU family |
| `uname()` | Hook `uname()` syscall wrapper | Modify machine/nodename fields |
| `NSProcessInfo.operatingSystemVersion` | ObjC swizzle | Return configured OS version |

**Hook Layer 4: App-Stored ID Files**

| Target | Hook Method | Effect |
|--------|-------------|--------|
| Claude `ant-did` | Hook `open()`/`read()` for paths matching `*/Claude/ant-did` | Return pre-generated random UUID (base64) |
| Claude `ant-device-registry.json` | Same pattern | Return empty/fresh registry |
| Generic `machine-id` files | Hook reads of `*/machine-id`, `*/.machine-id` | Return consistent random ID |
| Keychain entries | Hook `SecItemCopyMatching` for specific service/account patterns | Return empty results or fabricated entries |

**Hook Layer 5: Electron/Chromium Renderer Fingerprints**

| Target | Hook Method | Effect |
|--------|-------------|--------|
| Canvas 2D fingerprint | Hook `CGBitmapContextCreate` — add subtle noise to pixel output | Different hash each profile |
| WebGL renderer string | Hook `glGetString(GL_RENDERER)` | Return generic GPU string |
| AudioContext | Hook `AudioUnitRender` — add micro-noise | Different audio fingerprint |
| `navigator.hardwareConcurrency` | Via Chromium command-line flag injection | Match configured CPU count |

**Fingerprint Profile System:**

A "profile" encapsulates a complete fake device identity:
```
{
  "name": "Profile-Tokyo-1",
  "hardware_uuid": "A1B2C3D4-E5F6-...",
  "serial_number": "C02XG2JHKXF1",
  "model": "Mac15,6",
  "hostname": "MacBook-Pro-14",
  "mac_address": "a4:83:e7:xx:xx:xx",
  "cpu_brand": "Apple M3 Pro",
  "cpu_cores": 12,
  "memory_gb": 18,
  "os_version": "26.3.0",
  "disk_uuid": "...",
  "canvas_seed": 42,
  "audio_seed": 7
}
```

Profiles can be:
- Auto-generated (full random)
- Cloned from real devices (import from another Mac)
- Manually configured per-field
- Saved/loaded from disk

### 7. Verification Panel (built into UI)

A panel showing:
- Real system identity vs injected fake identity (side-by-side comparison)
- Per-field status: original value → spoofed value
- Injected fake location (what targets are receiving)
- Per-target injection status (connected/disconnected/error)
- NMEA client connections
- "Fingerprint Test" button: launches a test renderer that reads all identifiers and displays what the target would see

## Prerequisites

| Requirement | When Needed | Action |
|-------------|-------------|--------|
| DevToolsSecurity enabled | Runtime injection (Path B) | One-time: `sudo DevToolsSecurity -enable` |
| Location permission for MayLocation | Verification panel only | Optional — only for comparing real vs fake |
| Xcode Command Line Tools | Build only | `xcode-select --install` |

## Technology Stack

- **Language:** Swift 6 (strict concurrency)
- **UI:** SwiftUI (macOS 26 deployment target)
- **Map:** MapKit (SwiftUI integration)
- **Injection:** Mach APIs (task_for_pid, mach_vm_*, thread_create_running)
- **Hook:** ObjC Runtime (method_setImplementation, imp_implementationWithBlock)
- **IPC:** Unix Domain Sockets
- **Network:** NIO or raw BSD sockets for NMEA TCP server
- **Build:** Swift Package Manager

## Constraints

- Only works for non-hardened-runtime processes (Debug builds, side-loaded apps)
- App Store apps and Apple system apps cannot be targeted
- `task_for_pid` path requires DevToolsSecurity enabled
- GPS jitter model is stationary-only in v1 (route simulation is future scope)

## Success Criteria

1. Launch a target app via MayLocation → target reports fake coordinates matching map selection
2. Change coordinates in UI → target updates within 1 second
3. Coordinates show natural GPS-like jitter (not static)
4. NMEA TCP server outputs valid sentences parseable by gpsd
5. Target app reads IOPlatformUUID → gets fake UUID from active profile
6. Target app reads MAC address → gets randomized MAC
7. Target app reads hostname/sysctl → gets profile values
8. Claude Desktop launched with hook → `ant-did` file read returns random UUID
9. Fingerprint Test button shows all spoofed values matching active profile
10. Verification panel confirms injection is active for all hook layers

## Out of Scope (v1)

- Route/movement simulation (GPX playback)
- Joystick/keyboard movement control
- App Store app injection (hardened runtime)
- TLS fingerprint (JA3/JA4) spoofing (requires network-level proxy)
- Canvas/WebGL noise at GPU driver level (v1 hooks at framework level only)
- Multiple simultaneous profiles for different targets (all targets share one profile)
