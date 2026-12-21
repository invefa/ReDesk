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
    double *inputs;
    char *slots;
    const char **actions;
    char *labels;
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
    const int arity[] = {1, 1, 4, 6, 4, 2, 6, 6, 1, 5};
    if (inv->count >= 64 || lua_gettop(L) != arity[op])
        return luaL_error(L, "invalid arguments or too many outputs");
    double *out = inv->output + 7 * inv->count++;
    out[0] = op;
    for (int i = 1; i <= arity[op]; i++) {
        if (op == 9 && i == 5) {
            size_t size;
            const char *text = luaL_checklstring(L, i, &size);
            if (!inv->labels || size > 96 || memchr(text, 0, size))
                return luaL_error(L, "invalid text label");
            memcpy(inv->labels + (inv->count - 1) * 97, text, size);
            break;
        }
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

// Cache only locally compiled code. Each invocation still has fresh globals,
// a separate allocator budget and a separate instruction limit.
typedef struct {
    char source[8193];
    unsigned char bytes[32768];
    size_t length;
    int ready;
} CompiledChunk;
static _Thread_local CompiledChunk cached;

static int append_chunk(lua_State *L, const void *part, size_t n, void *data) {
    (void)L;
    CompiledChunk *chunk = data;
    if (n > sizeof(chunk->bytes) - chunk->length) return 1;
    memcpy(chunk->bytes + chunk->length, part, n);
    chunk->length += n;
    return 0;
}

static int load_script(lua_State *L, const char *source) {
    if (cached.ready && !strcmp(source, cached.source))
        return luaL_loadbufferx(L, (const char *)cached.bytes, cached.length, "=component", "b");
    size_t n = strlen(source);
    int status = luaL_loadbufferx(L, source, n, "=component", "t");
    if (!status && n < sizeof(cached.source)) {
        cached.ready = 0;
        cached.length = 0;
        if (!lua_dump(L, append_chunk, &cached, 0)) {
            memcpy(cached.source, source, n + 1);
            cached.ready = 1;
        }
    }
    return status;
}

static int parameter(lua_State *L) {
    luaL_checktype(L, 1, LUA_TSTRING);
    luaL_checkany(L, 2);
    lua_pushvalue(L, 2);
    return 1;
}

static int memory(lua_State *L) {
    Invocation *inv = invocation(L);
    size_t len;
    const char *key = luaL_checklstring(L, 1, &len);
    if (!inv->slots || !len || len > 48 || memchr(key, 0, len))
        return luaL_error(L, "invalid memory key");
    for (int i = 0; i < 16; i++) {
        char *name = inv->slots + 49 * i;
        if (*name && strcmp(key, name)) continue;
        if (lua_gettop(L) > 1) {
            double value = luaL_checknumber(L, 2);
            if (!isfinite(value)) return luaL_error(L, "expected finite number");
            memcpy(name, key, len + 1);
            inv->inputs[5 + i] = value;
        }
        lua_pushnumber(L, inv->inputs[5 + i]);
        return 1;
    }
    return luaL_error(L, "memory limit");
}

static int readonly(lua_State *L) {
    return luaL_error(L, "read-only constant");
}

static void constants(lua_State *L, const char *name) {
    // The data table is only reachable through __index.
    lua_newtable(L);
    lua_newtable(L);
    lua_pushvalue(L, -3);
    lua_setfield(L, -2, "__index");
    lua_pushcfunction(L, readonly);
    lua_setfield(L, -2, "__newindex");
    lua_setmetatable(L, -2);
    lua_setglobal(L, name);
    lua_pop(L, 1);
}

static void context(lua_State *L, Invocation *inv) {
    const char *events[] = {"tap","double","hold","move","secondDrag","release","down","cancel","timer"};
    const char *members[] = {"Tap","Double","Hold","Move","SecondDrag","Release","Down","Cancel","Timer"};
    lua_newtable(L);
    for (int i = 0; i < 9; ++i) {
        lua_pushstring(L, events[i]);
        lua_setfield(L, -2, members[i]);
    }
    constants(L, "Event");
    const char *curves[] = {"Linear","EaseOut","EaseInOut"};
    lua_newtable(L);
    for (int i = 0; i < 3; ++i) {
        lua_pushinteger(L, i);
        lua_setfield(L, -2, curves[i]);
    }
    constants(L, "Curve");
    const char *names[] = {"dx","dy","elapsed","width","height"};
    for (int i = 0; i < 5; ++i) {
        lua_pushnumber(L, inv->inputs ? inv->inputs[i] : 0);
        lua_setglobal(L, names[i]);
    }
    lua_pushcfunction(L, memory);
    lua_setglobal(L, "memory");
    lua_newtable(L);
    const char *params[] = {"number","boolean","color"};
    for (int i = 0; i < 3; i++) {
        lua_pushcfunction(L, parameter);
        lua_setfield(L, -2, params[i]);
    }
    constants(L, "param");
    lua_newtable(L);
    for (int i = 0; inv->actions && i < 16 && inv->actions[i]; i++) {
        lua_pushinteger(L, i + 1);
        lua_setfield(L, -2, inv->actions[i]);
    }
    constants(L, "Action");
}

static int run(lua_State *L) {
    lua_pushcfunction(L, print_preview);
    lua_setglobal(L, "print");
    Invocation *inv = invocation(L);
    luaL_requiref(L, LUA_MATHLIBNAME, luaopen_math, 1);
    lua_pop(L, 1);
    const char *names[] = {"action", "remember", "circle", "rect", "transform", "animate", "line", "arc", "after", "label"};
    for (int i = 0; i < 10; i++) {
        lua_pushinteger(L, i);
        lua_pushcclosure(L, emit, 1);
        lua_setglobal(L, names[i]);
    }
    context(L, inv);
    lua_pushstring(L, inv->event); lua_setglobal(L, "event");
    lua_pushnumber(L, inv->x); lua_setglobal(L, "x");
    lua_pushnumber(L, inv->y); lua_setglobal(L, "y");
    lua_pushnumber(L, inv->state); lua_setglobal(L, "state");
    lua_sethook(L, budget, LUA_MASKCOUNT, 500);
    if (load_script(L, inv->source))
        return lua_error(L);
    lua_call(L, 0, 0);
    return 0;
}

API int control_evaluate(const char *code, const char *event, double x, double y,
                        double state, double *output, char *error, char *log,
                        double *inputs, char *slots, const char **actions, char *labels) {
    Invocation inv = {0, 100, 0, output, code, event, x, y, state, log, 0, inputs, slots, actions, labels};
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

API int control_preview(const char *code, const char *event, double x, double y,
                        double state, double *output, char *error, char *log) {
    return control_evaluate(code, event, x, y, state, output, error, log, NULL, NULL, NULL, NULL);
}

API int control_run(const char *code, const char *event, double x, double y,
                    double state, double *output, char *error) {
    return control_preview(code, event, x, y, state, output, error, NULL);
}
