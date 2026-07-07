#include "fishhook.h"
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <mach/mach.h>
#include <string.h>

#ifdef __LP64__
typedef struct mach_header_64 mach_header_t;
typedef struct segment_command_64 segment_command_t;
typedef struct section_64 section_t;
typedef struct nlist_64 nlist_t;
#define LC_SEGMENT_ARCH LC_SEGMENT_64
#else
typedef struct mach_header mach_header_t;
typedef struct segment_command segment_command_t;
typedef struct section section_t;
typedef struct nlist nlist_t;
#define LC_SEGMENT_ARCH LC_SEGMENT
#endif

static void rebind_for_image(const struct mach_header *header, intptr_t slide,
                             struct rebinding rebindings[], int nel) {
    Dl_info info;
    if (!dladdr(header, &info)) return;

    segment_command_t *linkedit_seg = NULL;
    struct symtab_command *symtab_cmd = NULL;
    struct dysymtab_command *dysymtab_cmd = NULL;

    uintptr_t cur = (uintptr_t)header + sizeof(mach_header_t);
    for (uint32_t i = 0; i < header->ncmds; i++) {
        segment_command_t *seg = (segment_command_t *)cur;
        if (seg->cmd == LC_SEGMENT_ARCH && strcmp(seg->segname, SEG_LINKEDIT) == 0)
            linkedit_seg = seg;
        else if (seg->cmd == LC_SYMTAB)
            symtab_cmd = (struct symtab_command *)seg;
        else if (seg->cmd == LC_DYSYMTAB)
            dysymtab_cmd = (struct dysymtab_command *)seg;
        cur += seg->cmdsize;
    }
    if (!linkedit_seg || !symtab_cmd || !dysymtab_cmd) return;

    uintptr_t linkedit_base = (uintptr_t)slide + linkedit_seg->vmaddr - linkedit_seg->fileoff;
    nlist_t *symtab = (nlist_t *)(linkedit_base + symtab_cmd->symoff);
    char *strtab = (char *)(linkedit_base + symtab_cmd->stroff);
    uint32_t *indirect_symtab = (uint32_t *)(linkedit_base + dysymtab_cmd->indirectsymoff);

    cur = (uintptr_t)header + sizeof(mach_header_t);
    for (uint32_t i = 0; i < header->ncmds; i++) {
        segment_command_t *seg = (segment_command_t *)cur;
        if (seg->cmd == LC_SEGMENT_ARCH &&
            (strcmp(seg->segname, SEG_DATA) == 0 || strcmp(seg->segname, "__DATA_CONST") == 0)) {
            section_t *sections = (section_t *)(cur + sizeof(segment_command_t));
            for (uint32_t j = 0; j < seg->nsects; j++) {
                uint32_t type = sections[j].flags & SECTION_TYPE;
                if (type != S_LAZY_SYMBOL_POINTERS && type != S_NON_LAZY_SYMBOL_POINTERS) continue;

                uint32_t indirect_offset = sections[j].reserved1;
                void **bindings = (void **)((uintptr_t)slide + sections[j].addr);
                uint32_t count = (uint32_t)(sections[j].size / sizeof(void *));

                for (uint32_t k = 0; k < count; k++) {
                    uint32_t symidx = indirect_symtab[indirect_offset + k];
                    if (symidx == 0x80000000 || symidx == (0x80000000 | 0x40000000)) continue;

                    uint32_t stroff = symtab[symidx].n_un.n_strx;
                    if (stroff == 0) continue;
                    char *name = strtab + stroff;

                    for (int r = 0; r < nel; r++) {
                        if (strcmp(&name[1], rebindings[r].name) == 0) {
                            vm_protect(mach_task_self(),
                                      (uintptr_t)&bindings[k] & ~0xFFFUL, 0x1000, 0,
                                      VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
                            if (rebindings[r].replaced)
                                *(rebindings[r].replaced) = bindings[k];
                            bindings[k] = rebindings[r].replacement;
                            break;
                        }
                    }
                }
            }
        }
        cur += seg->cmdsize;
    }
}

int rebind_symbols(struct rebinding rebindings[], int rebindings_nel) {
    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; i++) {
        rebind_for_image(_dyld_get_image_header(i), _dyld_get_image_vmaddr_slide(i),
                        rebindings, rebindings_nel);
    }
    return 0;
}
