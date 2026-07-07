#include "MayHookConfig.h"
#include <OpenGL/gl.h>
#include <dlfcn.h>
#include <string.h>

typedef const GLubyte *(*orig_glGetString_t)(GLenum);
static orig_glGetString_t real_glGetString = NULL;

const GLubyte *hooked_glGetString(GLenum name) {
    if (!real_glGetString) real_glGetString = dlsym(RTLD_NEXT, "glGetString");
    if (!(g_may_config.enabled_layers & MAY_LAYER_RENDERER)) {
        return real_glGetString(name);
    }
    switch (name) {
        case GL_RENDERER: return (const GLubyte *)"Apple M3 Pro GPU";
        case GL_VENDOR: return (const GLubyte *)"Apple";
        case GL_VERSION: return (const GLubyte *)"4.1 Metal - 89.3";
        default: return real_glGetString(name);
    }
}

__attribute__((used, section("__DATA,__interpose")))
static struct { void *replacement; void *original; } interpose_gl[] = {
    { (void *)hooked_glGetString, (void *)glGetString },
};
