#include <dlfcn.h>
#include <stdio.h>

extern void hook_entry(void);

__attribute__((constructor))
static void mayHookInit(void) {
    hook_entry();
}
