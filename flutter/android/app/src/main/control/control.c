#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <math.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

#ifdef _WIN32
#define API __declspec(dllexport)
#else
#define API __attribute__((visibility("default")))
#endif

// Per invocation. Lua retains no references to the host or other components.
typedef struct {
    size_t bytes;
    int instructions;
    int count;
    double *output;
    const char *source;
    const char *event;
    double x, y, state;
    char *log;
    size_t written;
} Invocation;

static void *allocate(void *user, void *ptr, size_t old, size_t size) {
    Invocation *inv = user;
    if (!ptr) old = 0;
    if (!size) {
        inv->bytes -= old;
        free(ptr);
        return NULL;
    }
    if (size > 262144 || inv->bytes - old + size > 262144) return NULL;
    void *next = realloc(ptr, size);
    if (next) inv->bytes = inv->bytes - old + size;
    return next;
}

static Invocation *invocation(lua_State *L) {
    void *user;
    lua_getallocf(L, &user);
    return user;
}

static void budget(lua_State *L, lua_Debug *debug) {
    (void)debug;
    if (--invocation(L)->instructions <= 0) luaL_error(L, "instruction limit");
}

static int emit(lua_State *L) {
    Invocation *inv = invocation(L);
    int op = lua_tointeger(L, lua_upvalueindex(1));
    const int arity[] = {1, 1, 4, 6, 4, 2};
    if (inv->count >= 64 || lua_gettop(L) != arity[op])
        return luaL_error(L, "invalid arguments or too many outputs");
    double *out = inv->output + 7 * inv->count++;
    out[0] = op;
    for (int i = 1; i <= arity[op]; i++) {
        double value = luaL_checknumber(L, i);
        if (!isfinite(value)) return luaL_error(L, "expected finite number");
        out[i] = value;
    }
    if (op == 1) {
        lua_pushnumber(L, out[1]);
        lua_setglobal(L, "state");
    }
    return 0;
}

// Only the preview entry point supplies a log buffer. Keep tables and other
// objects opaque: formatting them must not invoke user-defined callbacks.
static int print_preview(lua_State *L) {
    Invocation *inv = invocation(L);
    if (!inv->log || inv->written >= 2047) return 0;
    for (int i = 1; i <= lua_gettop(L) && inv->written < 2047; ++i) {
        if (i > 1) inv->log[inv->written++] = ' ';
        size_t length;
        const char *value = lua_tolstring(L, i, &length);
        if (!value) {
            value = lua_isboolean(L, i) ? (lua_toboolean(L, i) ? "true" : "false")
                                        : luaL_typename(L, i);
            length = strlen(value);
        }
        if (length > 2047 - inv->written) length = 2047 - inv->written;
        memcpy(inv->log + inv->written, value, length);
        inv->written += length;
    }
    if (inv->written < 2047) inv->log[inv->written++] = '\n';
    inv->log[inv->written] = 0;
    return 0;
}

static int run(lua_State *L) {
    lua_pushcfunction(L, print_preview);
    lua_setglobal(L, "print");
    Invocation *inv = invocation(L);
    luaL_requiref(L, LUA_MATHLIBNAME, luaopen_math, 1);
    lua_pop(L, 1);
    const char *names[] = {"action", "remember", "circle", "rect", "transform", "animate"};
    for (int i = 0; i < 6; i++) {
        lua_pushinteger(L, i);
        lua_pushcclosure(L, emit, 1);
        lua_setglobal(L, names[i]);
    }
    lua_pushstring(L, inv->event); lua_setglobal(L, "event");
    lua_pushnumber(L, inv->x); lua_setglobal(L, "x");
    lua_pushnumber(L, inv->y); lua_setglobal(L, "y");
    lua_pushnumber(L, inv->state); lua_setglobal(L, "state");
    lua_sethook(L, budget, LUA_MASKCOUNT, 500);
    if (luaL_loadbufferx(L, inv->source, strlen(inv->source), "=component", "t"))
        return lua_error(L);
    lua_call(L, 0, 0);
    return 0;
}

API int control_preview(const char *code, const char *event, double x, double y,
                        double state, double *output, char *error, char *log) {
    Invocation inv = {0, 100, 0, output, code, event, x, y, state, log, 0};
    if (log) log[0] = 0;
    lua_State *L = lua_newstate(allocate, &inv);
    if (!L) return -1;
    lua_pushcfunction(L, run);
    int status = lua_pcall(L, 0, 0, 0);
    if (status) {
        const char *message = lua_type(L,-1) == LUA_TSTRING ? lua_tostring(L,-1) : NULL;
        snprintf(error, 512, "%s", message ? message : "script error");
    }
    lua_close(L);
    return status ? -1 : inv.count;
}

API int control_run(const char *code, const char *event, double x, double y,
                    double state, double *output, char *error) {
    return control_preview(code, event, x, y, state, output, error, NULL);
}
