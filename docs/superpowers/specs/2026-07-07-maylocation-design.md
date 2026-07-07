# MayLocation — macOS Location Simulator Design

**Date:** 2026-07-07  
**Status:** Validated (POC verified on macOS 26.4.1, SIP enabled)

## Overview

A macOS 26 native app that intercepts CoreLocation at the consumer side — injecting a swizzle dylib into target processes so they receive fake GPS coordinates instead of real ones. No SIP disable, no root privilege, no external hardware required.

## Target Scope

| Target Type | Method | Supported |
|-------------|--------|-----------|
| Own apps (Debug builds) | DYLD_INSERT_LIBRARIES | Yes |
| Side-loaded apps (.dmg, brew, Electron) | DYLD_INSERT_LIBRARIES or task_for_pid | Yes |
| App Store apps (hardened runtime) | — | No |
| Apple system apps | — | No |

## Architecture

```
┌──────────────────────────────────────────────────────────┐
│  MayLocation.app (SwiftUI, single process)               │
│                                                          │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────┐  │
│  │  Map Panel  │  │  Control    │  │  GPS Simulator  │  │
│  │  (MapKit)   │  │  Panel      │  │  Engine         │  │
│  └──────┬──────┘  └──────┬──────┘  └────────┬────────┘  │
│         │                │                   │           │
│  ┌──────┴────────────────┴───────────────────┴────────┐  │
│  │        Coordination Layer (Unix Socket Server)      │  │
│  └─────────────────────┬──────────────────────────────┘  │
│                        │                                 │
│  ┌─────────────────────┴──────────────────────────────┐  │
│  │        Injection Engine                             │  │
│  │  • Process list enumeration (NSWorkspace)           │  │
│  │  • DYLD env launch for new processes               │  │
│  │  • task_for_pid + mach inject for running procs    │  │
│  └─────────────────────┬──────────────────────────────┘  │
│                        │                                 │
│  ┌─────────────────────┴──────────────────────────────┐  │
│  │        NMEA TCP Server (:4352)                      │  │
│  └────────────────────────────────────────────────────┘  │
└──────────────────────────────────────────────────────────┘
                         │ inject dylib
              ┌──────────┴──────────────┐
              │  Target App Process      │
              │  ┌────────────────────┐  │
              │  │  libMayHook.dylib  │  │
              │  │  - swizzle getter  │  │
              │  │  - swizzle delegate│  │
              │  │  - unix socket rx  │  │
              │  └────────────────────┘  │
              └─────────────────────────┘
```

## Modules

### 1. UI Layer (SwiftUI, Split Panel)

**Left Panel — Control:**
- Target process picker (running processes list with filter)
- Coordinate input (manual lat/lon/alt or map click)
- GPS simulation parameters:
  - Jitter radius (1-20m, default 5m)
  - Update frequency (0.5-5 Hz, default 1 Hz)
  - Accuracy range (min/max horizontal accuracy)
  - Cold start simulation toggle
- Injection status indicator per target
- NMEA server status + connected clients count

**Right Panel — Map:**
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

### 6. Verification Panel (built into UI)

A small panel showing:
- Real system location (MayLocation's own CLLocation, if authorized)
- Injected fake location (what targets are receiving)
- Delta between real and fake (distance in meters)
- Per-target injection status (connected/disconnected/error)
- NMEA client connections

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
5. Verification panel confirms injection is active and coordinates match

## Out of Scope (v1)

- Route/movement simulation (GPX playback)
- Joystick/keyboard movement control
- App Store app injection
- Favorites/bookmarks management
- Multiple simultaneous target coordinate sets (all targets get same location)
