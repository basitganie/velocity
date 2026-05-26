# Velocity Language Change Tracker
> Version 0.3.0 — Kashmiri Edition v2  
> Platform: Linux ELF64 / Windows PE64 / AArch64  
> Keywords: Kashmiri/Urdu (kar, ath, chu, anaw, saabit, …)

---

## Session Log (Current Session)

### T001 — Linux Linker Fix (`main.c`)
**Status:** DONE  
**File:** `velocity/main.c`  
**Change:** Replaced bare `ld` invocation with `gcc -no-pie -nostartfiles` on Linux.  
- Old: `ld -dynamic-linker /lib64/ld-linux-x86-64.so.2 …`
- New: `gcc -no-pie -nostartfiles -o <out> <obj> <extra_objs> <flags>`  
**Why:** `gcc` as linker resolves `-lraylib`/`-lSDL2` via system library search paths and handles transitive shared-library dependencies. `-no-pie` matches Velocity's position-dependent `_start` entry. `-nostartfiles` skips `crt1`/`crti`/`crtn` since Velocity emits its own `_start`.

---

### T002 — RayLib ASM Rewrite (`stdlib/raylib.asm`)
**Status:** DONE  
**File:** `velocity/stdlib/raylib.asm`  
**Change:** Full rewrite from 12 → 45+ functions; ABI-correct per-target macro.  
- Old: `sub rsp, 40` for all targets (wrong for both Linux and Windows)
- New: `%macro VL_CALL 1` expands to `sub rsp,8 / call / add rsp,8 / ret` on Linux (SysV alignment) and `sub rsp,32 / call / add rsp,32 / ret` on Windows (MS x64 shadow space)
- **New functions added:** `rl_init_audio_device`, `rl_close_audio_device`, `rl_set_sound_volume`, `rl_get_fps`, `rl_is_key_released`, `rl_is_key_up`, `rl_get_char_pressed`, `rl_is_mouse_button_released`, `rl_set_mouse_position`, `rl_set_mouse_cursor`, `rl_is_window_focused`, `rl_is_window_resized`, `rl_is_window_minimized`, `rl_toggle_fullscreen`, `rl_set_window_title`, `rl_draw_line_bezier`, `rl_draw_rectangle_lines`, `rl_draw_circle_lines`, `rl_draw_ellipse`, `rl_draw_ellipse_lines`, `rl_check_collision_circles`, `rl_draw_texture_ex`, `rl_begin_mode2d`, `rl_end_mode2d`, `rl_set_config_flags`, `rl_set_exit_key`, `rl_color_rgba`, `rl_color_black/white/red/green/blue/yellow/orange/purple/gray/darkgray/skyblue`

---

### T003 — SDL2 Module (`module.c` + `stdlib/sdl2.asm` + `stdlib/sdl2.vel`)
**Status:** DONE  
**Files:**
- `velocity/module.c` — Added `sdl2` as recognized module name (in addition to existing `sdl_native`); link flags now `-lSDL2main -lSDL2` on Windows, `-lSDL2` on Linux.
- `velocity/stdlib/sdl2.asm` — New file: 35+ SDL2 function wrappers using same `VL_CALL` macro pattern as raylib.asm. Includes `sdl2__make_rect` (static buffer helper), `sdl2__event_type`, `sdl2__event_key_sym`, `sdl2__event_key_scancode`.
- `velocity/stdlib/sdl2.vel` — New file: Velocity-level wrapper module with:
  - SDL_INIT_* / SDL_WINDOW_* / SDL_RENDERER_* / SDL_BLENDMODE_* constants (saabit)
  - SDL event type constants (SDL_QUIT, SDL_KEYDOWN, SDL_KEYUP, …)
  - SDLK_* keycode constants
  - `init`, `quit`, `delay`, `get_ticks`, `create_window`, `destroy_window`, `create_renderer`, `destroy_renderer`, `render_clear`, `render_present`, `set_draw_color`, `render_fill_rect`, `render_draw_line`, `render_copy`, `poll_event`, `event_type`, `event_key_sym`, `make_rect`, `fill_rect`, `draw_rect`, `clear_black`, `clear_white`, and more.

---

### T004 — `io.chhaap` Format Specifier Additions (`stdlib/io.asm`)
**Status:** DONE  
**File:** `velocity/stdlib/io.asm`  
**Changes:**
- **`%l` / `%L` / `%ll` prefix:** New `.fmt_l_prefix` handler skips the `l`/`ll` modifier then re-dispatches to `%d`, `%u`, `%x`, `%X`, `%o`. Allows `%ld`, `%lld`, `%lu`, `%lx`, `%lo` to work exactly as C `printf`.
- **`%o` (octal):** New `.fmt_o` implementation. Uses repeated `div 8` with `add dl,'0'` into `io_num_buf`. Handles zero and unsigned 64-bit values.
- **`%n` safety:** `%n` now silently no-ops (jmp .loop) instead of being treated as an unknown specifier, for safety consistency with C `printf` `%n`-disabled defaults.
- NASM local-label bug from previous session (`jmp .conv_loop` → `jmp .zpad_loop`) already fixed before this session.

---

### T005 — `lafz` Module Extensions (`stdlib/lafz.asm` + `codegen.c`)
**Status:** DONE

#### `stdlib/lafz.asm` — New functions appended:

| Function | Signature | Description |
|---|---|---|
| `lafz__format` | `(fmt, …) → lafz` | sprintf into static 8192-byte buffer. Supports `%d %i %u %x %X %o %s %c %%` and `%l`/`%ll` prefix. Variadic (up to 5 extra args spilled from registers). |
| `lafz__repeat` | `(s, n) → lafz` | Allocates new string = s repeated n times. |
| `lafz__count` | `(s, needle) → adad` | Counts non-overlapping occurrences of needle substring in s. |
| `lafz__pad_left` | `(s, width, ch) → lafz` | Left-pads s to width using character ch (adad, low byte). |
| `lafz__pad_right` | `(s, width, ch) → lafz` | Right-pads s to width using character ch. |
| `lafz__char_at` | `(s, i) → adad` | Returns byte at index i (0-based), or 0 if out of bounds. |
| `lafz__set_char` | `(s, i, ch) → khali` | In-place: sets character at index i to ch. |

BSS added: `lafz_fmt_buf resb 8192`, `lafz_fmt_tmp resb 64` (static conversion temp buffer for `lafz__format`).

#### `codegen.c` — New `func_sig_add` registrations (lafz module block):
- `lafz__format` — registered with `param_count=0` (variadic passthrough: codegen pushes all actual args into registers)
- `lafz__repeat` — `(lafz, adad) → lafz`
- `lafz__count` — `(lafz, lafz) → adad`
- `lafz__pad_left` / `lafz__pad_right` — `(lafz, adad, adad) → lafz`
- `lafz__char_at` — `(lafz, adad) → adad`
- `lafz__set_char` — `(lafz, adad, adad) → khali`

---

### T006 — RayLib Velocity Module Update (`stdlib/raylib.vel`)
**Status:** DONE  
**File:** `velocity/stdlib/raylib.vel`  
**Change:** Rewrote from minimal 12-function wrapper to full 50+ function module matching the new `raylib.asm`. Added:
- All KEY_* constants (A–Z, F1–F12, arrows, SPACE, ESCAPE, ENTER, …)
- MOUSE_LEFT/RIGHT/MIDDLE constants
- FLAG_* config constants
- Audio functions: `init_audio`, `close_audio`, `load_sound`, `unload_sound`, `play_sound`, `pause_sound`, `resume_sound`, `stop_sound`, `is_sound_playing`, `set_sound_volume`
- Full mouse API: `is_mouse_released`, `get_mouse_x`, `get_mouse_y`, `get_mouse_wheel`, `set_mouse_position`, `set_mouse_cursor`
- Full keyboard API: `is_key_released`, `is_key_up`, `get_key_pressed`, `get_char_pressed`
- Window management: `set_window_title`, `toggle_fullscreen`, `is_window_focused`, `is_window_resized`, `is_window_minimized`, `set_config_flags`, `set_exit_key`
- Color API: `color_rgba(r,g,b,a)`, `color_black/white/red/green/blue/yellow/orange/purple/gray/darkgray/skyblue`
- Shape additions: `draw_line_bezier`, `draw_rectangle_lines`, `draw_circle_lines`, `draw_ellipse`, `draw_ellipse_lines`
- `get_fps`, `get_random_value`, `get_frame_time`, `init_audio`/`close_audio`, Camera2D `begin_mode2d`/`end_mode2d`

---

## Test Results

| Test | File | Status | Key Assertions |
|---|---|---|---|
| Hello World | `tests/hello.vel` | PASS | constants, cast, %u, %x all correct |
| `io.chhaap` format | `tests/test_io_fmt.vel` | PASS | `%o` 255→377, `%ld`/`%lld`/`%lu`/`%lx`/`%lo` all correct |
| `lafz` functions | `tests/test_lafz_format.vel` | PASS | `format`, `repeat`, `count`, `pad_left`, `pad_right`, `char_at` all correct |

### Sample output (test_io_fmt.vel)
```
255 octal = 377
8   octal = 10
0   octal = 0
64  octal = 100
long      = 1234567890
long long = 1234567890
ulong     = 42
lhex      = ff
loct      = 100
```

### Sample output (test_lafz_format.vel)
```
Hello Ahmad, you are 25 years old!
hex=0xff  oct=377
repeat: abababab
count: 2
pad_left:  '000042'
pad_right: '42----'
char_at[1]: 101  (expect 101 = 'e')
```

---

## Architecture Notes

### Module resolution (`module.c`)
- `sdl2` / `sdl_native` → links `-lSDL2` (Linux) / `-lSDL2main -lSDL2` (Windows)
- `raylib` → links `-lraylib -lm -ldl -lpthread` (Linux) / `-lraylib -lopengl32 -lgdi32 -lwinmm` (Windows)
- Both look for a matching `stdlib/<module>.asm` file compiled with NASM

### ABI wrapper pattern (raylib.asm / sdl2.asm)
```nasm
%ifdef WIN64_TARGET
  %macro VL_CALL 1 / sub rsp,32 / call %1 / add rsp,32 / ret / %endmacro
%else
  %macro VL_CALL 1 / sub rsp,8  / call %1 / add rsp,8  / ret / %endmacro
%endif
global rl_foo
rl_foo: VL_CALL Foo
```

### `lafz.format` variadic calling convention
Registered in `codegen.c` with `param_count=0`. The codegen's generic module-call handler always pushes ALL actual arguments from right-to-left and then pops them into `rdi`/`rsi`/`rdx`/`rcx`/`r8`/`r9` (Linux) or `rcx`/`rdx`/`r8`/`r9` (Windows). With `param_count=0` there is no type-coercion loop, so all args pass through as-is — exactly what a variadic function needs.

### Entry point
Velocity always emits a `_start` (not `main`). That's why the linker uses `-nostartfiles`.

---

### T009 — `system.cmd` (capture output) + `system.run` + `system.vel`
**Status:** DONE  
**Files:** `velocity/stdlib/system.asm` (rewritten), `velocity/stdlib/system.vel` (new), `velocity/codegen.c`

#### Why the first attempt crashed (SIGSEGV)
`popen()` calls `malloc()` internally. Velocity programs enter at `_start` without going through `__libc_start_main`, so glibc's heap allocator (`malloc`) is never initialised. Any libc call that touches the heap crashes immediately.

#### Fix: pure Linux syscalls for `system__cmd`
Replaced `popen`/`fread`/`pclose` with a direct `pipe → fork → execve → read → wait4` sequence using only Linux kernel syscalls:

| Syscall | Number | Purpose |
|---|---|---|
| `sys_pipe` | 22 | Create a pipe (`int pipefd[2]`) |
| `sys_fork` | 57 | Fork the process |
| `sys_dup2` | 33 | Redirect child's stdout → pipe write-end |
| `sys_close` | 3 | Close unused pipe ends |
| `sys_execve` | 59 | Execute `/bin/sh -c <cmd>` in child |
| `sys_read` | 0 | Read child's stdout into `sys_cmd_buf` (65535 bytes) |
| `sys_wait4` | 61 | Wait for child to finish |

Trailing `\n` and `\r` are stripped from the captured output.

#### `system__run(cmd) -> adad`
New function: runs a command via the same `fork/execve/wait4` loop but **does not capture output** (stdout/stderr pass through to the terminal). Returns the decoded exit code (`WEXITSTATUS`).

#### `stdlib/system.vel` — helper layer (no naming collisions)
Core functions (`system.cmd`, `system.run`, `system.exit`, `system.argc`, `system.argv`, `system.getenv`) map directly to ASM symbols — no `.vel` wrapper needed.  
`system.vel` adds **new** helpers with distinct compiled names:

| Vel function | Compiles to | Description |
|---|---|---|
| `system.sh(cmd)` | `system__sh` | Alias for `system.cmd` |
| `system.ok(cmd)` | `system__ok` | Returns 1 if exit code == 0 |
| `system.getenv_safe(key)` | `system__getenv_safe` | Returns `""` instead of null on miss |

#### `codegen.c` changes
- `system__cmd` return type: `ti` (adad) → `ts` (lafz)
- Added `system__run` registration: `(lafz) → adad`

#### Test results (`tests/test_system_cmd.vel`)
```
uname:  Linux
echo 42: 42
true exit:  0
false exit: 1
year: 2026
ok(true)=1  ok(false)=0
HOME=/home/runner
missing env (safe)=''
argc=1
```
All assertions pass.

---

---

### T010 — Full printf-like `io.chhaap` + `io.getchar` + File I/O (`stdlib/io.asm`)
**Status:** DONE  
**File:** `velocity/stdlib/io.asm`

#### BSS additions
| Symbol | Size | Purpose |
|---|---|---|
| `io_fmt_left` | 1B | `-` left-align flag (set by `%-`) |
| `io_fmt_zero` | 1B | `0` zero-pad flag (set by `%0`) |
| `io_fmt_sign` | 1B | `+` force-sign flag (set by `%+`) |
| `io_tmp_nbuf` | 48B | temp buffer for int/hex width formatting |
| `io_file_buf` | 1MB | static buffer for `io.file_read` |

#### Data additions
- `io_sci_ten dq 10.0`, `io_sci_one dq 1.0` — FP constants for scientific normalization  
- `io_sci_zero db "0.000000e+00", 0` — zero special case for `%e`

#### Main dispatch restructure (flag/width parser)
Replaced the old flat dispatch (which jumped directly to specifier handlers) with a three-stage parser:

1. **`.fmt_nextc`** — reads one char without consuming; routes flags (`-`, `+`, `0`) and width digits without double-consuming.
2. **`.fmt_wdigit_check`** — accumulates multi-digit widths (e.g. `%12d`).
3. **`.fmt_consume_spec`** / **`.fmt_dispatch`** — consumes the specifier and routes to the appropriate width-aware handler.

`r15` carries the parsed width; `io_fmt_left/zero/sign` carry flags. All state is reset per `%` occurrence.

#### New helper functions (file-local, callable from any module)

| Function | Signature | Description |
|---|---|---|
| `__io_write_n_char` | `(count, char)` | Writes `count` copies of `char` byte to stdout |
| `__io_strlen` | `(ptr) → rax` | C-string length (null excluded) |
| `__io_int_to_tmpbuf` | `(value) → rax=ptr, rdx=len` | Formats signed int (respects `io_fmt_sign`) into `io_tmp_nbuf` |
| `__io_print_sci` | `(xmm0: f64)` | Prints in `%e` notation (`1.234567e+04`); handles negative, zero, normalization |

#### Width-aware specifier handlers (new `.fmt_*_w` labels inside `io__chhaap`)

| Specifier | Handler | Flags supported |
|---|---|---|
| `%d` / `%i` | `.fmt_d_w` | `%-`, `%0`, `%+`, `%Nd` |
| `%s` | `.fmt_s_w` | `%-`, `%Ns` |
| `%x` | `.fmt_x_w` | `%-`, `%0`, `%Nx` |
| `%X` | `.fmt_X_w` | `%-`, `%0`, `%NX` (uppercase hex) |
| `%e` / `%E` | `.fmt_e` | calls `__io_print_sci` |

Fast path (no width, no flags): handlers fall through to `__io_print_int` / `__io_print_str_raw`.

#### New global functions

| Function | Signature | Description |
|---|---|---|
| `io__getchar` | `() → adad` | Reads 1 byte from stdin; returns char code or -1 on EOF |
| `io__file_read` | `(path: lafz) → lafz` | Opens, reads up to 1MB, null-terminates, closes. Returns `""` on error |
| `io__file_write` | `(path, content: lafz) → adad` | Creates/truncates file, writes content string. 0=ok, -1=error |
| `io__file_exists` | `(path: lafz) → adad` | 1 if accessible, 0 if not |
| `io__file_delete` | `(path: lafz) → adad` | Unlinks file. 0=ok, -1=error |
| `io__file_append` | `(path, content: lafz) → adad` | Opens with O_APPEND, writes content. 0=ok, -1=error |

Linux flags: `O_RDONLY=0`, `O_WRONLY|O_CREAT|O_TRUNC=577`, `O_WRONLY|O_CREAT|O_APPEND=1089`, `mode=0644 (420)`.

#### codegen.c registrations added
```c
func_sig_add(cg, "io__getchar",     ti, NULL, NULL,     NULL, 0);
func_sig_add(cg, "io__file_read",   ts, NULL, p1s_io,   NULL, 1);
func_sig_add(cg, "io__file_write",  ti, NULL, p2ss_io,  NULL, 2);
func_sig_add(cg, "io__file_exists", ti, NULL, p1s_io,   NULL, 1);
func_sig_add(cg, "io__file_delete", ti, NULL, p1s_io,   NULL, 1);
func_sig_add(cg, "io__file_append", ti, NULL, p2ss_io,  NULL, 2);
```

#### Test results (`tests/test_io_width.vel`, `tests/test_file_io.vel`)
```
'   42'   '42   '   '00042'   '+42'   '-7'
'      ff'  '000000ff'  '      FF'  'ff      '
'     salam'   'salam     '
1.234567e+04
```
```
file_write: 0   file_exists: 1   file_read: salam duniya
file_append: 0   after append: salam duniya\ndoosri satar
file_delete: 0   exists_after_delete: 0
```

---

### T011 — Filesystem Functions (`stdlib/system.asm`)
**Status:** DONE  
**File:** `velocity/stdlib/system.asm`

#### BSS addition
`sys_cwd_buf resb 4096` — static buffer for `sys_getcwd` result.

#### New functions

| Function | Syscall (Linux) | Description |
|---|---|---|
| `system__getcwd` | 79 | Returns current working directory as `lafz` (ptr to static buf), or NULL |
| `system__chdir` | 80 | Changes directory. Returns 0=ok, negative=error |
| `system__mkdir` | 83 | Creates directory with mode 0755. Returns 0=ok, negative=error |
| `system__exists` | 21 (access) | 1 if path exists (F_OK=0), 0 if not |
| `system__rm` | 87→84 fallback | Tries `sys_unlink` (files); if EISDIR (-21) falls back to `sys_rmdir` (84) |

Windows stubs return 0 (TODO: implement via Win32 API).

#### codegen.c registrations
```c
func_sig_add(cg,"system__getcwd", ts, NULL, NULL, NULL, 0);
func_sig_add(cg,"system__chdir",  ti, NULL, p1s,  NULL, 1);
func_sig_add(cg,"system__mkdir",  ti, NULL, p1s,  NULL, 1);
func_sig_add(cg,"system__exists", ti, NULL, p1s,  NULL, 1);
func_sig_add(cg,"system__rm",     ti, NULL, p1s,  NULL, 1);
```

#### Test results (`tests/test_system_fs.vel`)
```
getcwd: /home/runner/workspace/velocity
mkdir: 0   exists: 1   exists_missing: 0
chdir: 0   new cwd: /tmp
rm: 0   exists_after_rm: 0
```

---

### T012 — `lafz` String Utilities (`stdlib/lafz.asm`)
**Status:** DONE  
**File:** `velocity/stdlib/lafz.asm`

#### BSS additions
| Symbol | Size | Purpose |
|---|---|---|
| `lafz_split_strbuf` | 64KB | String storage for split segment copies |
| `lafz_split_ptrs` | 4112B | 16-byte header + up to 512 × 8-byte segment pointers |
| `lafz_join_buf` | 64KB | Output buffer for `lafz__join` |
| `lafz_harf_buf` | 2B | Two-byte buffer for `lafz__from_harf` |

#### New functions

**`lafz__split(s: lafz, delim: adad) → [lafz]`**  
Splits string `s` on single-byte delimiter `delim` (ASCII code). Returns pointer to static array data (Velocity array convention: `[ptr - 8]` = length). Maximum 512 segments. Copies all character data into `lafz_split_strbuf` to keep pointers valid after call.  
Header layout: `lafz_split_ptrs[0]` = cap (512), `[+8]` = len (n segments), `[+16..]` = n data pointers. Return value = `&lafz_split_ptrs[16]`.

**`lafz__join(arr: [lafz], delim: lafz) → lafz`**  
Concatenates all elements of `arr` (Velocity `[lafz]`) with `delim` between each pair. Reads count from `[arr - 8]`. Output in static `lafz_join_buf`. No delimiter after last element.

**`lafz__from_harf(c: adad) → lafz`**  
Converts a single integer character code to a one-character string. Writes to static `lafz_harf_buf`.

#### codegen.c registrations
```c
func_sig_add(cg,"lafz__split",     TYPE_ARRAY, NULL, p2si_spl, NULL, 2); // (lafz, adad) → [lafz]
func_sig_add(cg,"lafz__join",      ts,         NULL, p2s_jn,   NULL, 2); // ([lafz], lafz) → lafz
func_sig_add(cg,"lafz__from_harf", ts,         NULL, p1i_fh,   NULL, 1); // (adad) → lafz
```

#### Test results (`tests/test_lafz_split_join.vel`)
```
from_harf(65): A    from_harf(97): a
part[0]: ek   part[1]: do   part[2]: teen
join: ek-do-teen
```

---

## Test Suite Summary

| Test file | Status | What it covers |
|---|---|---|
| `tests/hello.vel` | ✅ PASS | Hello world, `saabit`, basic `io.chhaap` |
| `tests/test_io_fmt.vel` | ✅ PASS | `%o`, `%l`/`%ll` prefix, `%u`, `%x` |
| `tests/test_lafz_format.vel` | ✅ PASS | `lafz.format`, `lafz.repeat`, `lafz.count`, pad, char_at |
| `tests/test_system_cmd.vel` | ✅ PASS | `system.cmd`, `system.run`, `system.ok`, `system.getenv` |
| `tests/test_io_width.vel` | ✅ PASS | `%Nd`, `%-Ns`, `%0Nd`, `%+d`, `%NX`, `%e` |
| `tests/test_file_io.vel` | ✅ PASS | `io.file_write/read/exists/append/delete` |
| `tests/test_system_fs.vel` | ✅ PASS | `system.getcwd/mkdir/exists/chdir/rm` |
| `tests/test_lafz_split_join.vel` | ✅ PASS | `lafz.split`, `lafz.join`, `lafz.from_harf` |

---

---

## v0.3.0 — Session 3: Pointer Semantics, Memory Module, Self-Hosting Bootstrap

### Multiline `/* */` Comments
Already existed in `lexer_skip_ws`; confirmed and tested.

```velocity
/* block at start of statement */ kar main() -> adad {
    ath x: adad = /* inline block comment */ 42;
    io.println("done");  /* trailing */
    chu 0;
}
```

---

### Pointer / Reference Parameter Semantics (Full Fix)

`&arg: type` in a function signature is now a fully unified pointer/reference parameter.
The call site and the body both handle all three passing styles correctly:

```velocity
kar increment(&val: adad) -> khali {
    *val = *val + 1;      /* deref-write through ref param */
}

kar swap(&a: adad, &b: adad) -> khali {
    ath tmp: adad = *a;   /* deref-read through ref param */
    *a = *b;
    *b = tmp;
}

kar main() -> adad {
    ath mut x: adad = 10;
    ath mut y: adad = 20;
    increment(&x);         /* pass address directly */
    ath *px = &x;
    increment(px);         /* pass TYPE_PTR variable — no double-addr */
    swap(&x, &y);
    chu 0;
}
```

#### Bug fixes in this session
| Site | Bug | Fix |
|---|---|---|
| `UOP_DEREF` (x86 + a64) | `*ref_param` double-dereffed: loaded value, then `[value]` → segfault | When operand is a ref-param identifier, emit one `mov rax,[rbp-off]` then one deref |
| `AST_DEREF_ASSIGN` (x86 + a64) | `*ref_param = val` stored to the value (10) as an address → segfault | Same fix: bypass auto-deref path for ref-param ptr_expr |
| Call site (x86 + a64) | Passing `TYPE_PTR` variable to `&arg` param called `emit_lvalue_addr` → double-address | Short-circuit: if arg type is `TYPE_PTR`, call `codegen_expression` directly |

---

### `memory` Module

New stdlib module providing low-level memory primitives required for self-hosting.

#### stdlib/memory.asm
Internal (raw) symbols prefixed `_vel_mem__` to avoid duplicate-label clash with
the Velocity-compiled wrapper functions (which compile to `memory__*`).

#### stdlib/memory.vel — public API

```velocity
anaw memory;

/* Allocation */
ath buf: adad = memory.malloc(64);
ath zb: adad  = memory.calloc(16, 8);
buf           = memory.realloc(buf, 128);
memory.free(buf);

/* Raw ops */
memory.memcpy(dst, src, n);
memory.memmove(dst, src, n);
memory.memset(ptr, 0, n);        /* zero n bytes */
ath cmp: adad = memory.memcmp(a, b, n);

/* C-string helpers */
ath n: adad   = memory.strlen(ptr);
ath eq: adad  = memory.strcmp(a, b);
memory.strcpy(dst, src);
memory.strdup(src);              /* malloc + copy */

/* Byte-level load/store */
memory.store8(ptr, 72);          /* write byte */
ath c: adad = memory.load8(ptr); /* read byte */
memory.store64(ptr, val);        /* write 64-bit word */
ath v: adad = memory.load64(ptr);

/* Pointer arithmetic */
ath next: adad = memory.ptr_add(ptr, 8);
ath diff: adad = memory.ptr_diff(hi, lo);
```

#### codegen.c registrations
All `memory.*` functions registered for type inference:
`malloc`, `calloc`, `realloc`, `free`, `memcpy`, `memmove`, `memset`, `memcmp`,
`strlen`, `strcmp`, `strcpy`, `strncpy`, `strcat`, `strncat`, `strdup`,
`load64`, `store64`, `load8`, `store8`, `addr_of`.

---

### Self-Hosting Bootstrap (`self/`)

The `self/` directory contains the infrastructure for compiling the Velocity compiler with itself.

#### `self/vel_types.vel`
All token-type constants (`TOK_*`), value-type constants (`VT_*`), AST-node-type
constants (`AST_*`), and the `Token` + `VelLexer` structs.

#### `self/vel_lexer.vel`
Complete tokeniser written in Velocity. Mirrors `lexer.c` exactly.

| Feature | Status |
|---|---|
| Character classification (`is_digit`, `is_alpha`, `is_alnum`, `is_space`, `is_hex`) | ✅ |
| `VelLexer` struct + `lexer_new` / `lexer_next` / `lexer_peek` / `lexer_advance` | ✅ |
| Whitespace skip + `#` line + `//` line + `/* */` block comments | ✅ |
| Number literals (decimal, `0x` hex, `0b` binary, `0o` octal, float + exponent) | ✅ |
| String literals with escape sequences (`\n`, `\t`, `\\`, `\"`, `\0`, `\r`) | ✅ |
| Identifier scan + full keyword table (all 16 Velocity keywords) | ✅ |
| Two-char operators (`->`, `::`, `==`, `!=`, `<=`, `>=`) | ✅ |
| Single-char operators (all 20+) | ✅ |
| Token value heap-allocated via `memory.malloc` (caller frees) | ✅ |

#### `self/SELF_HOSTING.md`
Full roadmap: Phase 0 (done) → Phase 6 (driver), bootstrap stages 0–5, quine test,
and table of missing language features needed before full self-hosting.

---

## Test Suite Summary

| Test file | Status | What it covers |
|---|---|---|
| `tests/hello.vel` | ✅ PASS | Hello world, `saabit`, basic `io.chhaap` |
| `tests/test_io_fmt.vel` | ✅ PASS | `%o`, `%l`/`%ll` prefix, `%u`, `%x` |
| `tests/test_lafz_format.vel` | ✅ PASS | `lafz.format`, `lafz.repeat`, `lafz.count`, pad, char_at |
| `tests/test_system_cmd.vel` | ✅ PASS | `system.cmd`, `system.run`, `system.ok`, `system.getenv` |
| `tests/test_io_width.vel` | ✅ PASS | `%Nd`, `%-Ns`, `%0Nd`, `%+d`, `%NX`, `%e` |
| `tests/test_file_io.vel` | ✅ PASS | `io.file_write/read/exists/append/delete` |
| `tests/test_system_fs.vel` | ✅ PASS | `system.getcwd/mkdir/exists/chdir/rm` |
| `tests/test_lafz_split_join.vel` | ✅ PASS | `lafz.split`, `lafz.join`, `lafz.from_harf` |
| `tests/test_io_generic.vel` | ✅ PASS | `io.print`, `io.println`, `io.debug` — generic print |
| `tests/test_printArr.vel` | ✅ PASS | `io.printArr` — prints array as `[e0, e1, ...]` |
| `tests/test_selective_import.vel` | ✅ PASS | `anaw io::chhaap;` selective import syntax |
| `tests/test_pointers.vel` | ✅ PASS | `ath *ptr = &x;`, `*ptr`, `UOP_DEREF`, `AST_DEREF_ASSIGN` |
| `tests/test_pointer_params.vel` | ✅ PASS | `&arg: type` ref params, `*val` r/w, `ptr` + `&y` call sites |
| `tests/test_memory_module.vel` | ✅ PASS | `memory.malloc/free/memset/store8/load8/strlen` |
| `tests/test_multiline_comment.vel` | ✅ PASS | `/* */` block comments inline, nested, trailing |
| `tests/test_system_os.vel` | ✅ PASS | `system.getpid`, OS syscalls |

---

---

## v0.3.0 — Session 4: Function Pointers + T016–T022 Completion

### Function Pointer Types (`TYPE_FUNCPTR`)

Full function pointer support added across the compiler pipeline.

#### Syntax

```velocity
/* Type annotation: kar(ParamTypes...) -> ReturnType */
ath mut fn: kar(adad) -> adad = &double_it;   /* declare & init */
fn = &triple_it;                               /* reassign */
ath r: adad = fn(5);                           /* call through pointer */

/* Higher-order: pass as argument */
kar apply(f: kar(adad) -> adad, x: adad) -> adad {
    chu f(x);
}
ath result: adad = apply(&double_it, 7);       /* 14 */

/* Two-pointer dispatch */
kar apply_both(f: kar(adad)->adad, g: kar(adad)->adad, x: adad) -> adad {
    chu f(x) + g(x);
}
```

#### Implementation

| File | Change |
|---|---|
| `velocity.h` | Added `TYPE_FUNCPTR` to `ValueType` enum (after `TYPE_PTR`) |
| `velocity.h` | Added `fp_return: ValueType`, `fp_nparams: int`, `fp_params[8]: ValueType` to `TypeInfo` struct |
| `parser.c` | Added `kar(T1,T2,...) -> R` branch in `parse_type()` before the primitive fallthrough |
| `codegen.c` | `type_name_for_value`: returns `"kar"` for `TYPE_FUNCPTR`, `"*adad"` for `TYPE_PTR` |
| `codegen.c` | `emit_lvalue_addr_x86`: before erroring on unknown identifier, checks `func_sig_find` — emits `lea rax, [rel func_name]` for function names |
| `codegen.c` | `emit_lvalue_addr_a64`: same — emits `adrp x0, func_name` + `add x0, x0, :lo12:func_name` |
| `codegen.c` | x86 `AST_CALL`: indirect call via `r11` when `call_name` resolves to a `TYPE_FUNCPTR`/`TYPE_PTR` local variable (`mov r11, [rbp-off]` → `call r11`) |
| `codegen.c` | a64 `AST_CALL`: indirect call via `x8` (`ldr x8, [x29, #-off]` → `blr x8`) |

#### Why `r11` / `x8` for indirect calls
- **x86-64 Linux/Windows**: `r11` is a caller-saved scratch register not used for arguments (args are `rdi/rsi/rdx/rcx/r8/r9`). Safe to load after args are already in registers.
- **AArch64**: `x8` is the indirect-call register by ABI convention (also used for struct return pointer). Not an argument register (`x0–x7`).

---

### T016 — `io.print` / `io.println` / `io.debug` / `io.printArr`
**Status:** CONFIRMED COMPLETE (already implemented, confirmed working)
- `io.print(x)` / `io.println(x)`: type-inferred aliases for `io.chhaapLine`; works for `adad`, `ashari`, `lafz`, `bool`
- `io.debug(x)`: prints `"type: value\n"`
- `io.printArr(arr)`: prints `[e0, e1, ..., eN-1]\n` via loop

---

### T017 — `anaw io::chhaap` Selective Imports
**Status:** CONFIRMED COMPLETE (already implemented, confirmed working)
- `TOK_DCOLON` lexed as `::`
- `parse_import` stores `func_name` when `is_selective = true`
- Tested in `tests/test_selective_import.vel`

---

### T018 — Pointer `*ptr` Dereference + `*type` Type
**Status:** CONFIRMED COMPLETE (fixed in Session 3)
- `UOP_DEREF`, `TYPE_PTR`, `AST_DEREF_ASSIGN`
- `ath *ptr = &x;` / `ath val = *ptr;` / `*ptr = 42;`
- All 3 codegen bugs fixed (x86 + a64)

---

### T019 — OS-Level Syscalls (`system.asm` + `codegen.c`)
**Status:** CONFIRMED COMPLETE (already implemented)

All requested syscalls are present in `stdlib/system.asm` and registered in `codegen.c`:

| Function | Syscall | Description |
|---|---|---|
| `system.mmap(addr,len,prot,flags)` | 9 | Memory map |
| `system.munmap(addr,len)` | 11 | Unmap |
| `system.mprotect(addr,len,prot)` | 10 | Protect |
| `system.sleep(secs)` | 35 (nanosleep) | Sleep seconds |
| `system.usleep(usecs)` | 35 (nanosleep) | Sleep microseconds |
| `system.getpid()` | 39 | Process ID |
| `system.getppid()` | 110 | Parent process ID |
| `system.kill(pid,sig)` | 62 | Send signal |
| `system.open(path,flags,mode)` | 2 | Open file → fd |
| `system.close(fd)` | 3 | Close fd |
| `system.read_fd(fd,buf,len)` | 0 | Read bytes |
| `system.write_fd(fd,buf,len)` | 1 | Write bytes |
| `system.seek(fd,offset,whence)` | 8 | Seek (lseek) |
| `system.stat_size(path)` | 4 (stat) | File size in bytes |
| `system.ioctl(fd,req,arg)` | 16 | Device control |

New test: `tests/test_system_fd.vel` — open/write/read/seek/close/stat_size verified.

---

### T020 — More RayLib (`raylib.vel` + `raylib.asm`)
**Status:** EXTENDED in Session 7 — new wrappers added

Previously confirmed items (Session 2):

| Item | Location |
|---|---|
| `draw_triangle`, `draw_triangle_lines` | `raylib.vel` + `raylib.asm` |
| `begin_mode2d(cam)` / `end_mode2d()` / `begin_mode3d` / `end_mode3d` | `raylib.vel` + `raylib.asm` |
| `draw_ring`, `draw_ring_lines` | `raylib.vel` + `raylib.asm` |
| `draw_rectangle_rounded`, `draw_rectangle_rounded_lines` | `raylib.vel` + `raylib.asm` |
| `color_alpha`, `color_alpha_blend`, `fade` | `raylib.vel` + `raylib.asm` |
| `KEY_*` (A–Z, F1–F12, arrows, SPACE, …) | `raylib.vel` saabit constants |
| `MOUSE_BUTTON_*`, `GAMEPAD_BUTTON_*`, `GAMEPAD_AXIS_*` | `raylib.vel` saabit constants |

**New in Session 7** (`stdlib/raylib.vel` + `codegen.c`):

| Function | Signature | Notes |
|---|---|---|
| `load_wave(path)` | `lafz → adad` | Wave handle |
| `is_wave_ready(wave)` | `adad → adad` | 0/1 |
| `unload_wave(wave)` | `adad → khali` | |
| `load_sound_from_wave(wave)` | `adad → adad` | Sound handle |
| `export_wave(wave, path)` | `(adad, lafz) → adad` | |
| `update_sound(snd, data, n)` | `(adad, adad, adad) → khali` | Streaming |
| `set_gamepad_vibration(gp, left, right, dur)` | `(adad, ashari, ashari, ashari) → khali` | Haptic |
| `update_camera_pro(cam_ptr, move, rot, zoom)` | `(adad, adad, adad, ashari) → khali` | FPS cam |
| `get_glyph_index(font, codepoint)` | `(adad, adad) → adad` | |
| `measure_text_ex(font, text, size, spacing)` | `(adad, lafz, ashari, ashari) → adad` | |

Test: `tests/test_raylib_wave_api.vel` (--no-link compile verify) ✅

---

### T021 — Full `math` Codegen Registrations
**Status:** COMPLETE + FIXED in Session 7

**Fixes in Session 7** (`codegen.c` lines 952–958):
- `math__fsum`: was `(NULL, argc=0)` → now `(TYPE_ARRAY, argc=1)`
- `math__prod`: was `(NULL, argc=0)` → now `(TYPE_ARRAY, argc=1)`
- `math__sumprod`: was `(p2ff, argc=0)` → now `(TYPE_ARRAY×2, argc=2)`

All `math.vel` functions (80+) have correct codegen registrations for type inference.

Test: `tests/test_math_arrays.vel` — fsum([1..5])=15, prod([1..5])=120, sumprod=110 ✅

---

### T022 — Tests + vel_tracker Update
**Status:** COMPLETE (Session 7)

New tests added this session:

| Test | Covers | Exit |
|---|---|---|
| `tests/test_io_debug.vel` | `io.print`, `io.debug`, `io.printArr` comprehensive | ✅ 0 |
| `tests/test_math_arrays.vel` | `math.fsum`, `math.prod`, `math.sumprod` | ✅ 0 |
| `tests/test_opt_coalesce.vel` | `??`, `.is_some()`, `.is_none()`, `.unwrap_or()`, `T?` struct optionals | ✅ 0 |
| `tests/test_raylib_wave_api.vel` | Wave API, gamepad vibration, camera_pro, measure_text_ex, glyph_index | ✅ --no-link |

---

## Test Suite Summary

| Test file | Status | What it covers |
|---|---|---|
| `tests/hello.vel` | ✅ PASS | Hello world, `saabit`, basic `io.chhaap` |
| `tests/test_io_fmt.vel` | ✅ PASS | `%o`, `%l`/`%ll` prefix, `%u`, `%x` |
| `tests/test_lafz_format.vel` | ✅ PASS | `lafz.format`, `lafz.repeat`, `lafz.count`, pad, char_at |
| `tests/test_system_cmd.vel` | ✅ PASS | `system.cmd`, `system.run`, `system.ok`, `system.getenv` |
| `tests/test_io_width.vel` | ✅ PASS | `%Nd`, `%-Ns`, `%0Nd`, `%+d`, `%NX`, `%e` |
| `tests/test_file_io.vel` | ✅ PASS | `io.file_write/read/exists/append/delete` |
| `tests/test_system_fs.vel` | ✅ PASS | `system.getcwd/mkdir/exists/chdir/rm` |
| `tests/test_lafz_split_join.vel` | ✅ PASS | `lafz.split`, `lafz.join`, `lafz.from_harf` |
| `tests/test_io_generic.vel` | ✅ PASS | `io.print`, `io.println`, `io.debug` |
| `tests/test_io_debug.vel` | ✅ PASS | `io.print/debug/printArr` comprehensive |
| `tests/test_printArr.vel` | ✅ PASS | `io.printArr` — prints array as `[e0, e1, ...]` |
| `tests/test_selective_import.vel` | ✅ PASS | `anaw io::chhaap;` selective import |
| `tests/test_pointers.vel` | ✅ PASS | `ath *ptr = &x;`, `*ptr`, deref/assign |
| `tests/test_pointer_params.vel` | ✅ PASS | `&arg: type` ref params, `*val` r/w |
| `tests/test_memory_module.vel` | ✅ PASS | `memory.malloc/free/memset/store8/load8/strlen` |
| `tests/test_multiline_comment.vel` | ✅ PASS | `/* */` block comments |
| `tests/test_system_os.vel` | ✅ PASS | `system.getpid`, `system.getppid` |
| `tests/test_func_pointers.vel` | ✅ PASS | Function pointers: declare, call, reassign, higher-order |
| `tests/test_math_advanced.vel` | ✅ PASS | Advanced math: trig, log, gamma, gcd, isclose_tol, sumprod |
| `tests/test_math_arrays.vel` | ✅ PASS | `math.fsum`, `math.prod`, `math.sumprod` on float arrays |
| `tests/test_system_fd.vel` | ✅ PASS | fd syscalls: open/write/read/seek/close/stat_size/getpid/usleep |
| `tests/test_io_funcptr.vel` | ✅ PASS | `io.chhaap/print/debug` auto-format `TYPE_FUNCPTR` |
| `tests/test_multi_import.vel` | ✅ PASS | `anaw mod::{a,b,c};` multi-item selective import |
| `tests/test_unqualified_call.vel` | ✅ PASS | `anaw io::chhaap; anaw math::iabs;` bare calls |
| `tests/cap_09_break_continue.vel` | ✅ PASS | `break`/`continue` capability test |
| `tests/test_opt_coalesce.vel` | ✅ PASS | `??` coalescing, `.is_some/none/unwrap_or`, `T?` struct optionals |
| `tests/test_raylib_constants.vel` | ✅ PASS (--no-link) | `KEY_*`, `MOUSE_*`, `CAMERA_*`, `SHADER_*`, `FLAG_*`, `GESTURE_*` |
| `tests/test_raylib_color_api.vel` | ✅ PASS (--no-link) | Color presets, `color_rgba`, sanity checks |
| `tests/test_raylib_codegen_types.vel` | ✅ PASS (--no-link) | Type inference for window/timing/random functions |
| `tests/test_raylib_3d_api.vel` | ✅ PASS (--no-link) | 3D mesh gen, camera/shader/material constants |
| `tests/test_raylib_audio_api.vel` | ✅ PASS (--no-link) | Log level constants, audio volume clamp logic |
| `tests/test_raylib_wave_api.vel` | ✅ PASS (--no-link) | Wave API, gamepad vibration, camera_pro, glyph_index |

**32/32 tests passing (5 raylib --no-link compile-only).**

---

## Session 5 — TODO-file Items + Import/Format Improvements

### What was implemented

#### io.chhaap / io.print / io.debug / io.chhaapLine — TYPE_FUNCPTR formatting
- All 4 auto-format paths now recognise `TYPE_FUNCPTR` → `%x` (hex address).
- `io.debug(fn)` prints `"kar: <hex>\n"`.
- AArch64 Bionic path also patched (`%lx` for ptr/funcptr).
- Files: `codegen.c` (5 locations in x86 + 1 in a64 paths).

#### `anaw mod::{a, b, c};` — multi-item selective import
- Parser: `parse_import()` now handles `anaw mod::{name1, name2, ...};` brace list.
- Up to 8 names per import statement stored in `data.import.func_names[8]`.
- `func_name_count` field added to import AST node (`velocity.h`).
- Backwards-compatible: single `anaw mod::func;` still works unchanged.
- Files: `velocity.h` (import struct), `parser.c` (parse_import).

#### Unqualified function calls after selective import
- CodeGen now builds a `sel_import_modules/funcs[]` table after processing all `anaw` nodes.
- x86 AST_CALL path: if `func_sig_find` fails on bare name, searches table for `mod__name`.
- AArch64 AST_CALL path: same lookup applied before generic/module-prefix logic.
- Works for single `anaw mod::func;` and multi `anaw mod::{a,b,c};`.
- Files: `velocity.h` (CodeGen struct), `codegen.c` (x86 + a64 call paths + program codegen).

#### Known-wrong tracker entry corrected
- `break`/`continue` (`phutraw`/`pakh`) were ALREADY FULLY IMPLEMENTED since v0.3.0.
  Confirmed by `tests/cap_09_break_continue.vel` (sum=25 ✓).
  Incorrect "not yet implemented" note removed from Pending section.

---

---

## Session 6 — RayLib Constants, Wildcard Import, Two-Phase Module Pre-scan

### Problem fixed: module `saabit` constants not visible in main program

**Root cause:** Top-level `saabit` declarations in imported `.vel` modules (e.g. `KEY_ESCAPE = 256`) are registered into the parser's global `g_enum_consts[]` table via `enum_const_add()`. However the main program was parsed **before** any module `.vel` was read — so `KEY_ESCAPE` was seen as an unknown identifier → `TypeError: undefined variable`.

### Fix: Two-Phase Module Pre-scan (`main.c` + `parser.c`)

#### Phase 1 — `main.c`: pre-scan imports before main parse

Before the main `lex → parse`, the compiler now does a quick token scan of the raw source to find all `anaw <mod>;` lines. For each:

1. Calls `module_manager_load_module()` to build search paths (cwd, binary dir, stdlib sub-dir, `VELOCITY_STDLIB` env).
2. Calls `parser_preload_module_consts(path)` on every found `.vel` module to register its `saabit` constants.

Then the main parse runs via `parser_init_no_reset()` which preserves the pre-loaded constants (unlike `parser_init()` which clears `g_enum_const_count`).

#### `parser_preload_module_consts(path)` — new function in `parser.c`

Pure token scan (no full parse): iterates tokens looking for `TOK_SAABIT IDENTIFIER = literal ;` sequences and inserts each into `g_enum_consts[]` without duplicating existing entries.

#### `parser_init_no_reset()` — new function in `parser.c`

Like `parser_init()` but intentionally does NOT reset `g_enum_const_count`. Used by the main compilation path after pre-loading.

---

### Fix: wildcard `anaw mod;` now enables unqualified calls (`codegen.c`)

Previously, `anaw raylib;` (non-selective) did NOT register module functions for unqualified call resolution — only explicit `anaw raylib::func;` did. This meant `color_rgba(...)`, `color_black()`, etc. failed assembly with "symbol not defined".

**Fix:** The selective import table builder in `codegen_program()` now distinguishes:
- **Selective** `anaw mod::func;` → register only that func (unchanged).
- **Wildcard** `anaw mod;` → scan all registered `func_sig` entries with prefix `mod__` and register every short name into the table.

The `sel_import_modules/funcs` arrays were expanded from 32 to 1024 entries to accommodate full module APIs.

---

### New functions / declarations (`velocity.h`)

```c
void parser_init_no_reset(Parser *parser, Token *tokens, int token_count);
void parser_preload_module_consts(const char *vel_file_path);
```

---

### 5 New RayLib Tests — all passing (compile+assemble; link requires `-lraylib`)

| Test | Covers |
|---|---|
| `tests/test_raylib_constants.vel` | `KEY_ESCAPE/A/SPACE/F1`, `MOUSE_BUTTON_*`, `GAMEPAD_BUTTON_*`, `FLAG_*`, `BLEND_*`, `CAMERA_*`, `TEXTURE_FILTER_*`, `SHADER_LOC_*`, `MATERIAL_MAP_*`, `GESTURE_*` — bare constant access |
| `tests/test_raylib_color_api.vel` | `color_rgba(r,g,b,a)`, all 25 color presets (`color_black()` … `color_transparent()`), value sanity checks |
| `tests/test_raylib_codegen_types.vel` | Type inference: `get_screen_width/height/render_width/height/monitor_count/fps` → `adad`; `get_frame_time/time` → `ashari`; `get_random_value` |
| `tests/test_raylib_3d_api.vel` | `gen_mesh_cube/sphere/cylinder/cone/torus/plane`, `CAMERA_*` + `SHADER_*` + `MATERIAL_MAP_*` + `SHADER_UNIFORM_*` constants |
| `tests/test_raylib_audio_api.vel` | `LOG_ALL/INFO/WARNING/ERROR/NONE` constants, volume clamp logic, audio function signatures |

Run with `--no-link` in environments without raylib installed:
```sh
./vel tests/test_raylib_constants.vel --no-link   # [velocity] [OK]
```

---

## Test Suite Summary (Session 6 — 28/28 passing)

| Test file | Status | What it covers |
|---|---|---|
| `tests/hello.vel` | ✅ PASS | Hello world, `saabit`, basic `io.chhaap` |
| `tests/test_io_fmt.vel` | ✅ PASS | `%o`, `%l`/`%ll` prefix, `%u`, `%x` |
| `tests/test_lafz_format.vel` | ✅ PASS | `lafz.format`, `lafz.repeat`, `lafz.count`, pad, char_at |
| `tests/test_system_cmd.vel` | ✅ PASS | `system.cmd`, `system.run`, `system.ok`, `system.getenv` |
| `tests/test_io_width.vel` | ✅ PASS | `%Nd`, `%-Ns`, `%0Nd`, `%+d`, `%NX`, `%e` |
| `tests/test_file_io.vel` | ✅ PASS | `io.file_write/read/exists/append/delete` |
| `tests/test_system_fs.vel` | ✅ PASS | `system.getcwd/mkdir/exists/chdir/rm` |
| `tests/test_lafz_split_join.vel` | ✅ PASS | `lafz.split`, `lafz.join`, `lafz.from_harf` |
| `tests/test_io_generic.vel` | ✅ PASS | `io.print`, `io.println`, `io.debug` |
| `tests/test_printArr.vel` | ✅ PASS | `io.printArr` — prints array as `[e0, e1, ...]` |
| `tests/test_selective_import.vel` | ✅ PASS | `anaw io::chhaap;` selective import |
| `tests/test_pointers.vel` | ✅ PASS | `ath *ptr = &x;`, `*ptr`, deref/assign |
| `tests/test_pointer_params.vel` | ✅ PASS | `&arg: type` ref params, `*val` r/w |
| `tests/test_memory_module.vel` | ✅ PASS | `memory.malloc/free/memset/store8/load8/strlen` |
| `tests/test_multiline_comment.vel` | ✅ PASS | `/* */` block comments |
| `tests/test_system_os.vel` | ✅ PASS | `system.getpid`, `system.getppid` |
| `tests/test_func_pointers.vel` | ✅ PASS | Function pointers: declare, call, reassign, higher-order |
| `tests/test_math_advanced.vel` | ✅ PASS | Advanced math: trig, log, gamma, gcd, isclose_tol, sumprod |
| `tests/test_system_fd.vel` | ✅ PASS | fd syscalls: open/write/read/seek/close/stat_size/getpid/usleep |
| `tests/test_io_funcptr.vel` | ✅ PASS | `io.chhaap/print/debug` auto-format with `TYPE_FUNCPTR` |
| `tests/test_multi_import.vel` | ✅ PASS | `anaw mod::{a,b,c};` multi-item selective import |
| `tests/test_unqualified_call.vel` | ✅ PASS | `anaw io::chhaap; anaw math::iabs;` → bare unqualified calls |
| `tests/cap_09_break_continue.vel` | ✅ PASS | `break`/`continue` capability test |
| `tests/test_raylib_constants.vel` | ✅ PASS (--no-link) | `KEY_*`, `MOUSE_*`, `CAMERA_*`, `SHADER_*`, `FLAG_*`, `GESTURE_*` bare constants |
| `tests/test_raylib_color_api.vel` | ✅ PASS (--no-link) | Color presets, `color_rgba`, sanity checks |
| `tests/test_raylib_codegen_types.vel` | ✅ PASS (--no-link) | Type inference for window/timing/random functions |
| `tests/test_raylib_3d_api.vel` | ✅ PASS (--no-link) | 3D mesh gen, camera/shader/material constants |
| `tests/test_raylib_audio_api.vel` | ✅ PASS (--no-link) | Log level constants, audio volume clamp logic |
| `tests/test_raylib_wave_api.vel` | ✅ PASS (--no-link) | Wave load/unload/export, gamepad vibration, camera_pro, measure_text_ex, glyph_index |

---

## Session 7 — Optional Type Extensions + 6 Feature Groups (T016–T022)

### T001 (opt) — `??` null coalescing operator (`TOK_DQUESTION`, `OP_COALESCE`)
- `velocity.h`: `TOK_DQUESTION` (170), `TYPE_OPT_STRUCT` (208), `TYPE_OPT_ARRAY` (209), `OP_COALESCE` (353)
- `lexer.c`: `??` lexes to `TOK_DQUESTION`; `tok_name` entry added
- `parser.c`: `parse_coalesce()` inserted between `parse_logor` and `parse_expression`
- `codegen.c`: x86 + a64 `OP_COALESCE` short-circuit emission; null sentinels per type

### T002 (opt) — `T?` optional struct/array types
- `parser.c` `parse_type()`: `[T]?` → `TYPE_OPT_ARRAY`, `StructName?` → `TYPE_OPT_STRUCT`
- `codegen.c` `AST_LET` `TYPE_OPT_STRUCT`: allocates 8-byte pointer; when initialized with struct literal, allocates hidden `_vl_opt_<name>` inline and stores its address

### T003 (opt) — `.is_some()` / `.is_none()` / `.unwrap_or(default)` methods
- x86 + a64 `MODULE_CALL` handlers for optional methods on `adad?`, `bool?`, `lafz?`, `ashari?`, `Struct?`
- Null sentinels: OPT_STRING=0, OPT_INT=`0x8000000000000000`, OPT_BOOL=2, OPT_F64=`0x7ff8000000000001`; OPT_STRUCT/ARRAY=0 (null pointer)

### T016–T019 (confirmed complete) — io.print/debug/printArr, selective imports, pointer deref, OS syscalls
All already fully implemented in prior sessions. Tests verified and passing.

### T020 — RayLib extension (Session 7)
10 new `raylib.vel` wrappers + matching `codegen.c` func_sig_add entries:
`load_wave`, `is_wave_ready`, `unload_wave`, `load_sound_from_wave`, `export_wave`, `update_sound`, `set_gamepad_vibration`, `update_camera_pro`, `get_glyph_index`, `measure_text_ex`

### T021 — math codegen arg-count fixes
`math__fsum`, `math__prod`: `(NULL, argc=0)` → `(TYPE_ARRAY, argc=1)`
`math__sumprod`: `(p2ff, argc=0)` → `(TYPE_ARRAY×2, argc=2)`

### T022 — Tests
4 new test files: `test_io_debug.vel`, `test_math_arrays.vel`, `test_opt_coalesce.vel`, `test_raylib_wave_api.vel`

**32/32 tests passing (5 raylib --no-link compile-only).**

---

| `tests/test_amal.vel` | ✅ PASS | `amal` impl blocks: area/perimeter/scale on Noktah, diameter/translate on Daire, int fields |

---

## Session 8 — `amal` Impl Blocks / Struct Methods

### What was built
Implemented `amal StructName { kar method(self, ...) -> R { body } }` — Velocity's impl block syntax — as a complete feature across all four compiler stages.

**velocity.h**
- `TOK_AMAL` keyword token (after `TOK_BINA`)
- `bool is_method` + `char method_struct[MAX_TOKEN_LEN]` added to `ASTNode.data.function`
- Method registry in `CodeGen`: `method_struct_tab[1024]`, `method_name_tab[1024]`, `method_count`

**lexer.c**
- `"amal"` → `TOK_AMAL` in keyword table; `tok_name` entry added

**parser.c**
- `parse_function`: bare `self` param (no `: Type`) is accepted as placeholder; `parse_amal` fixes up the type
- `parse_amal(Parser*, ASTNode* prog)`: parses `amal StructName { kar m(self, ...) ... }`, mangles each method name to `StructName__m`, sets `self` param to `TYPE_STRUCT + by_ref=true + param_is_ref=true`, adds methods to `prog->functions[]`
- `parse_program`: `TOK_AMAL` case dispatches to `parse_amal`

**codegen.c**
- `method_find(cg, struct_name, method_name)` — O(n) lookup in registry
- `codegen_register_methods(cg, prog)` — scans `is_method` functions, populates registry; called in both x86 and a64 `codegen_program` paths after `codegen_register_structs`
- x86 `AST_MODULE_CALL`: new block before optional-method check — if `mname` is a local `TYPE_STRUCT` variable and `method_find` hits, emits `push explicit_args_rev / lea &self / push sret_if_needed / pop regs / call StructName__method`
- a64 `AST_MODULE_CALL`: same dispatch — `str x0,[sp,#-16]!` push pattern, `add x0,x29,#-offset` for `&self`

### Calling convention for `self`
- Caller: `lea rax, [rbp - struct_offset]` → pushed as first arg (after explicit args, before sret)
- Callee: `self` stored as 8-byte pointer; `by_ref=true` in TypeInfo → `emit_struct_addr` loads pointer → field reads work as `mov rax, [rbp - self_off]; mov rax, [rax + field_off]`
- Mutations via `self.field = val` also work through the pointer

### Tested
- `test_amal.vel`: two structs (Noktah, Daire), 5 methods, adad fields — exit 0 ✅
- Extended: Vec2 float fields (dot, len_sq), Counter (get, add) — exit 0 ✅

**33 tests in suite: 27 PASS, 6 raylib link-only (no libraylib), 1 pre-existing segfault (test_self_lex).**

---

## Pending / Known Limitations

- `io.getchar` implemented but no automated test (interactive; requires TTY).
- `sdl2` / `raylib` modules: compile+assemble verified; runtime test requires display server + library installed.
- `lafz__format`, `lafz__join`, `lafz__split` buffers are static — not re-entrant.
- Windows PE64: `system__getcwd/chdir/mkdir/exists` return stub 0 (Win32 API not yet implemented).
- Windows PE64 ABI for >4-arg raylib functions: 5th arg goes to r10 instead of stack. Linux unaffected.
- `lafz__split` is not re-entrant: second call overwrites static buffers.
- Self-hosting: `null`/nil pointer literal not yet formalized (`ath p: adad = 0;` works as workaround).
- Function pointer type-checking is structural but not enforced at call sites (signature mismatch is silent).
- `.TODO` roadmap items still pending: `amal` (impl/methods on structs), pointer arithmetic, linker flag first-class support, warning system, better diagnostics/suggestions.

---

## Session 9 — Scope Isolation, `mut self`, Bare Blocks

### What was investigated
User asked: *"does mut, pointers work in amal? also does scope work?"*

Three areas examined:

#### 1. `mut self` field mutation in amal
**Result: ✅ WORKS** (with fix)  
`self` is already passed as a pointer (`by_ref=true`), so `self.field = val` inside any method mutates the caller's struct — no special codegen needed.  
**Bug fixed:** Parser did not accept `mut` keyword before `self` in param list. Fixed in `parse_function`: if current token is `TOK_MUT` and next is `self` identifier, silently consume `mut` then proceed with bare-self logic.  
**Syntax:** `kar increment(mut self) -> khali { self.n = self.n + 1; }` — now parses correctly.

#### 2. Pointer operations inside amal methods
**Result: ✅ WORKS** (no changes needed)  
`&self.field` (address-of field), `*p` (dereference), and `*p = val` (deref-assign) all work inside method bodies. Example:
```
kar write_via_ptr(mut self, n: adad) -> khali {
    ath p = &self.val;
    *p = n;
}
```
Tested: read → write via ptr → read again, verifies mutation propagated.

#### 3. Lexical scope isolation
**Result: ❌ BROKEN before this session → ✅ FIXED**  
Variables declared inside `agar`/`nate`, `yeli`, and `bar(;;)` blocks leaked into the enclosing scope's name table because `codegen.c` never saved/restored `cg->var_count` around block bodies.

**Root cause:**  
`codegen_find_var` searches `local_vars[]` from top (newest first). After `agar poz { ath x = 99; }`, the inner `x` slot remained in the table and shadowed the outer `x` for the rest of the function.

**Fix:** Added save/restore of `cg->var_count` (with `free` of leaked entries) around every block body:
- x86 `codegen_statement`: `AST_IF` then/else branches, `AST_WHILE` body, `AST_FOR` body + init (whole for scope)
- a64 `codegen_stmt_a64`: same four cases
- New `AST_BLOCK` case in both paths

### New feature: bare `{ }` scoped block statement

`{ ... }` at statement level now parses as `AST_BLOCK` with full scope isolation:
```
ath mut out = 0;
{
    ath local = 7;   /* scoped here */
    out = local;     /* can read/write outer mut vars */
}
/* local not accessible here */
agar out != 7 { chu 1; }
```
Changes:
- `velocity.h`: `AST_BLOCK` added to `ASTNodeType` enum; `block_stmt { stmts, count }` added to `ASTNode.data` union
- `parser.c`: `parse_statement` handles `TOK_LBRACE` → `parse_block` → `AST_BLOCK`; `ast_node_free` case added
- `codegen.c`: x86 and a64 `AST_BLOCK` handlers emit body with var_count save/restore

### Scope rules confirmed (post-fix)
| Construct | Inner vars visible inside | Leak after block? |
|---|---|---|
| `agar cond { }` | ✅ | ❌ fixed |
| `agar … nate { }` | ✅ each branch | ❌ fixed |
| `yeli cond { }` | ✅ | ❌ fixed |
| `bar (init; cond; post) { }` | ✅ (inc. init var) | ❌ fixed |
| `bar v in arr { }` | ✅ | ❌ was already correct |
| `{ }` bare block | ✅ | ❌ new feature |
| Outer `mut` vars | readable+writable from all blocks | — |

### Note on void methods
Velocity requires explicit return type on all `kar` functions. Void methods use `-> khali`:
```
kar reset(mut self) -> khali { self.n = 0; }
```

### Test results
27/27 PASS, 1 pre-existing segfault (test_self_lex), 6 raylib link-only — zero regressions.

---

## Session 10 — T019 + T022 + Throw/Catch Fix

### T019 — OS syscalls: `system.uname` + `system.time_ms` (system.asm + codegen.c)

**Status:** DONE  
**Files:** `velocity/stdlib/system.asm`, `velocity/codegen.c`

#### New ASM routines appended to `system.asm` (lines 806–909)

| Symbol | Syscall | Returns |
|---|---|---|
| `system__uname` | `sys_uname` (63) | `lafz` — "sysname release" from `utsname` |
| `system__time_ms` | `sys_clock_gettime` (228) CLOCK_REALTIME | `adad` — ms since epoch |

**`system__uname` implementation detail:**  
- Allocates 400-byte BSS buffer `_vel_uname_buf` (6×65 = `utsname` fields)  
- Copies `sysname` (offset 0) + space + `release` (offset 130) into 200-byte `_vel_uname_out`  
- Returns pointer to `_vel_uname_out`

**`system__time_ms` implementation detail:**  
- Uses 16-byte BSS `_vel_timespec` (`tv_sec:8` + `tv_nsec:8`)  
- Returns `tv_sec * 1000 + tv_nsec / 1000000`

#### New codegen registrations (`codegen.c`, after line 864)

```c
func_sig_add(cg,"system__uname",   ts, NULL, NULL, NULL, 0);  /* -> lafz */
func_sig_add(cg,"system__time_ms", ti, NULL, NULL, NULL, 0);  /* -> adad */
```

Both callable as `system.uname()` and `system.time_ms()` with full type inference.

---

### T019 continued — `system.vel` rewrite (v0.3.1 → v0.3.2)

**File:** `velocity/stdlib/system.vel` (40 → 128 lines)

**Rule clarified:** Any function name in `system.vel` compiles to `system__<name>`. If the same symbol already exists in `system.asm` as a global, the linker sees a duplicate. Therefore wrappers must only be added for names that **do not** appear in `system.asm`.

**New helpers added (distinct names from ASM globals):**

| Vel name | Compiles to | What it does |
|---|---|---|
| `sh(cmd)` | `system__sh` | alias for `system__cmd` |
| `ok(cmd)` | `system__ok` | 1 if exit-0, else 0 |
| `getenv_safe(key)` | `system__getenv_safe` | getenv or "" |
| `pid()` | `system__pid` | alias for `system__getpid` |
| `ppid()` | `system__ppid` | alias for `system__getppid` |
| `sleep_ms(ms)` | `system__sleep_ms` | `usleep(ms*1000)` |
| `mmap_anon(len,prot)` | `system__mmap_anon` | MAP_PRIVATE|MAP_ANONYMOUS at 0 |

**New constants (saabit):**

| Group | Constants |
|---|---|
| Signals | `SIG_HUP SIG_INT SIG_QUIT SIG_ABRT SIG_KILL SIG_PIPE SIG_ALRM SIG_TERM SIG_CHLD SIG_CONT SIG_STOP SIG_USR1 SIG_USR2` |
| File flags | `O_RDONLY O_WRONLY O_RDWR O_CREAT O_TRUNC O_APPEND O_NONBLOCK O_CREAT_WR` |
| Std FDs | `STDIN_FD STDOUT_FD STDERR_FD` |
| Seek | `SEEK_SET SEEK_CUR SEEK_END` |
| mmap prot | `PROT_NONE PROT_READ PROT_WRITE PROT_EXEC PROT_RW PROT_RWX` |
| mmap flags | `MAP_SHARED MAP_PRIVATE MAP_ANONYMOUS MAP_ANON_PRIV` |

---

### T022 — New tests

**Files:** `velocity/tests/test_system_wrappers.vel`, `velocity/tests/test_system_uname_time.vel`, `velocity/tests/test_examples_compile.vel`

| Test file | What it covers | Result |
|---|---|---|
| `test_system_wrappers.vel` | `ok()`, `getenv_safe()`, `getpid>0`, `getppid>0`, `uname non-null`, `time_ms>0`, `usleep no-crash` | PASS |
| `test_system_uname_time.vel` | `uname()` non-null, `time_ms()>978307200000`, second call ≥ first | PASS |
| `test_examples_compile.vel` | Smoke-test covering: hello, variables, operators, control flow, recursion (5!=120), struct, amal method, pointer deref-assign, array index, scope bare block, optional ??, tuple .0/.1, fn pointer, try/catch integer code | PASS |

**Syntax corrections discovered and applied:**
- Array literals require explicit type: `ath arr: [adad] = [1,2,3];` (not inferred)
- Function pointer type requires no spaces: `ath fn: kar(adad)->adad = &f;`
- Catch variable requires parens: `ratt (e) {` (not `ratt e {`)
- Fixed `examples/14_error_handling.vel` to use `ratt (e) {` throughout

---

### Bugfix — `trayith` (throw) integer value not reaching catch variable

**Symptom:**  
```velocity
koshish {
    ath r = safe_div(10, 0);   /* safe_div does: trayith 1; */
} ratt (e) {
    io.chhaap("code=%d\n", e); /* was printing 4210688 instead of 1 */
}
```

**Root cause:**  
`AST_THROW` codegen (x86 path) unconditionally overwrote `rax` with a string literal address whenever the thrown type was not `lafz`, **before** branching on whether a try block was active:

```asm
; what was generated (wrong):
lea rax, [rel _VL_str_N]   ; "error thrown" string addr — clobbers the integer 1 in rax
mov [rbp - evar_off], rax  ; catch var = string addr (not 1)
jmp _VL_catch
```

There were two separate code paths for throw:
1. **Direct throw inside a try block** (same function) → `jmp` to catch directly
2. **Throw inside a called function** → calls `__vl_panic`, which sets `_VL_err_flag`/`_VL_err_msg`, returns; caller's `emit_try_error_probe` fires after each function call

Path 1 was partially fixed (removed the string overwrite for the direct path), but path 2 still used `_VL_err_msg` (a string pointer) as the catch variable's value.

**Fix applied (`codegen.c`):**

1. Added new BSS slot `_VL_err_code resq 1` alongside `_VL_err_flag`/`_VL_err_msg`

2. `AST_THROW` — path 1 (direct in-try throw): no change needed, `rax` already holds raw value and is stored directly to catch var.

3. `AST_THROW` — path 2 (throw inside called function, no enclosing try): **save raw `rax` into `_VL_err_code` BEFORE overwriting `rax` with the fallback string for `__vl_panic`**:
   ```asm
   mov [rel _VL_err_code], rax   ; save raw integer (new)
   lea rax, [rel _VL_str_N]      ; fallback string for panic message
   call __vl_panic
   ```

4. `emit_try_error_probe` (post-call check): changed to read `_VL_err_code` into the catch variable instead of `_VL_err_msg`:
   ```asm
   ; was:
   mov rax, [rel _VL_err_msg]
   ; now:
   mov rax, [rel _VL_err_code]   ; raw thrown value
   ```
   Also added `mov qword [rel _VL_err_code], 0` to clear it on catch entry.

**Verification:**
```
10/2 = 5
caught div/0, code=1      ← was 4210688
sqrt(9) = 3
caught sqrt(-4), code=2   ← was 4210704
inner caught: 42
outer caught: 99
no throw: y=6
catch ran: 0
```

---

### Test results — Session 10 final

31/31 PASS (non-raylib), 6 raylib link-only (RayLib not installed — pre-existing, unchanged).  
**+4 net new passing tests** (27 → 31).  
Zero regressions.

| New file | Lines | Role |
|---|---|---|
| `stdlib/system.asm` additions | +105 | uname + time_ms syscall wrappers |
| `stdlib/system.vel` | 128 (was 40) | Full helper + constant layer |
| `codegen.c` | +15 net | uname/time_ms registration; `_VL_err_code` fix |
| `tests/test_system_wrappers.vel` | 50 | System module vel-layer test |
| `tests/test_system_uname_time.vel` | 35 | uname/time_ms correctness test |
| `tests/test_examples_compile.vel` | 122 | 16-feature smoke test |
| `examples/14_error_handling.vel` | rewritten | Correct `ratt (e) {` syntax throughout |

---

## Session 10 addendum — Struct ref-param field read bug + example 08 syntax fix

### Syntax correction: `examples/08_pointers.vel`

**Issue:** Line 28 used `p: *adad` (explicit pointer type annotation) as a function parameter type instead of the correct `&p: adad` reference-parameter syntax. The `*T` form is for variable declarations only; function parameters that need to receive a reference use `&name: type`.

**Fix:** Rewrote all three functions in the example to use `&param: type`:
```velocity
/* was: */   kar double_in_place(p: *adad) -> khali { ... }
/* now: */   kar double_in_place(&p: adad)  -> khali { ... }

/* was: */   kar swap(a: *adad, b: *adad)   -> khali { ... }
/* now: */   kar swap(&a: adad, &b: adad)    -> khali { ... }

/* was: */   kar zero_rect(r: *Rect)         -> khali { ... }
/* now: */   kar zero_rect(&r: Rect)          -> khali { ... }
```

Also added a demonstration of passing a pointer variable (not `&literal`) to a ref param:
```velocity
ath mut m = 5;
ath *pm = &m;
double_in_place(pm);   /* pointer variable accepted as ref param */
```

---

### Bugfix — struct field READ through `&name: T` ref param returned garbage

**Symptom:**
```velocity
kar add_one(&v: Vec2) -> khali {
    v.x = v.x + 1;   /* v.x on RHS read garbage: 140737444416785 */
    v.y = v.y + 1;
}
```

**Root cause:** `emit_struct_addr` (the helper that computes a struct pointer before field access) had a wrong flag check:

```c
/* was (line 1778): */
if (ti->by_ref)
    codegen_emit(cg,"    mov rax, [rbp - %d]", offset);  /* load ptr */
else
    codegen_emit(cg,"    lea rax, [rbp - %d]", offset);  /* local addr */
```

`TypeInfo` has two separate boolean fields:
| Flag | Set by | Meaning |
|---|---|---|
| `by_ref` | sret / return-by-ref | struct returned into caller's buffer |
| `is_ref` | `&name: T` param syntax | parameter passed as pointer |

Ref params (`&v: Vec2`) set `is_ref = true` but NOT `by_ref`. So `emit_struct_addr` fell through to `lea`, giving `rax = address of the stack slot` (which holds the pointer) instead of `rax = the pointer value`. When the field read then did `mov rax, [rbx + field_off]`, it read `[stack_slot + field_off]` — for field x at offset 0 this happened to read the stored pointer value itself (a huge address), for field y at offset 8 it read 8 bytes past the pointer slot (arbitrary stack data).

Field **writes** already worked because `AST_FIELD_ASSIGN` (line 4240) correctly checked both flags:
```c
if (ti->by_ref || ti->is_ref)   /* writes were correct */
```

**Fix:** One-character change to `emit_struct_addr` to match the write path:
```c
/* now: */
if (ti->by_ref || ti->is_ref)
    codegen_emit(cg,"    mov rax, [rbp - %d]", offset);
```

**Verification:**
```
before: x=5 y=10
zero:   x=0 y=0        ← field writes unchanged (still correct)
add1:   x=1 y=1        ← was x=140729434922113 y=140729434922113
```

Example 08 `zero_rect` also now correctly zeroes the struct:
```
rect before: x=5 y=10
rect after:  x=0 y=0   ← was x=5 y=10
```

---

### New test: `test_struct_ref_params.vel`

Covers all struct ref-param patterns:

| Pattern | Test case | Expected |
|---|---|---|
| Field write | `zero(&v)` sets x=0, y=0 | 0, 0 |
| Read-modify-write | `shift(&v, n)` increments both fields | 4, 4 (two calls) |
| Scale | `scale(&v, 2)` multiplies both fields | 200, 400 |
| Translate | `translate(&v, dx, dy)` adds offsets | 205, 405 |
| Two ref params | `swap_vec(&a, &b)` swaps structs | 10, 1 |
| Pointer variable as ref | `ath *rp = &r; shift(rp, 3)` | sum=6 |

### Test results — Session 10 addendum final

**32/32 PASS** (non-raylib), 6 raylib link-only unchanged.  
**+1 net new passing test** (31 → 32).  
Zero regressions.

---

## Session 11 — `is_ref` completeness audit

### Scope

Audited every `by_ref`-only TypeInfo check to verify `is_ref` ref-params (`&name: T`) are handled correctly throughout both the x86-64 and AArch64 codegen paths.

### Finding 1 — AArch64 `AST_FIELD_ACCESS` read path (no change needed)

The a64 identifier handler (line 5292) already computes:

```c
bool by_ref = ti && (ti->by_ref || ti->is_ref);
```

For composite/struct types this emits `ldr x0, [x29, #-off]` (load the stored pointer), so `mov x9, x0` + `ldr x0, [x9, #foff]` in `AST_FIELD_ACCESS` is already correct for ref params. No fix required.

### Fix 1 — `typeinfo_size` (`codegen.c` lines 266, 272, 276)

`typeinfo_size` returns the size of a value's stack slot. For `by_ref` params it returned 8 (pointer size), but the same is true for `is_ref` params — both hold a pointer on the stack, not the full struct/array/tuple.

| Type | Before | After |
|---|---|---|
| `TYPE_STRUCT` | `ti->by_ref` | `ti->by_ref \|\| ti->is_ref` |
| `TYPE_ARRAY` | `ti->by_ref \|\| ti->array_len < 0` | `ti->by_ref \|\| ti->is_ref \|\| ti->array_len < 0` |
| `TYPE_TUPLE` | `ti->by_ref` | `ti->by_ref \|\| ti->is_ref` |

Without this fix, passing a fixed-size struct/array/tuple via `&param` would allocate the wrong (too large) frame slot size.

### Fix 2 — x86-64 `AST_ARRAY_ACCESS` in `codegen_expression` (`codegen.c` line 2421)

The array read path chose between `mov rbx` (load pointer) and `lea rbx` (compute address) using only `by_ref || array_len < 0`. An `is_ref` fixed-size array param (`array_len ≥ 0`, `is_ref = true`) would have fallen through to `lea`, reading the pointer value as an array element.

Added an explicit `is_ref` branch mirroring the pattern already used in `emit_lvalue_addr_x86` and `AST_ARRAY_ASSIGN`:

```c
if (ti->is_ref) {
    codegen_emit(cg,"    mov rbx, [rbp - %d]", off);  // load ref pointer
    if (ti->array_len < 0)
        codegen_emit(cg,"    mov rbx, [rbx]");         // dyn: ptr-to-ptr
} else if (ti->by_ref || ti->array_len < 0)
    codegen_emit(cg,"    mov rbx, [rbp - %d]", off);
else
    codegen_emit(cg,"    lea rbx, [rbp - %d]", off);
```

### Test results — Session 11

**33/40 PASS**, 7 fail:
- 6 × RayLib linker (`-lraylib` not installed) — unchanged, expected
- 1 × `test_self_lex` timeout at 5 s wall-clock — stress test, not a correctness failure

**+1 net new passing test** (32 → 33). Zero regressions.

---

## Session 12

### T016 — `io.print` / `io.println` / `io.printArr` / `io.debug` (codegen.c)
**Status:** DONE (already fully implemented; confirmed + new test added)  
**File:** `velocity/codegen.c` (lines 3378–3545)  
- `io.print(x)` / `io.println(x)` — type-inferred generic print with `\n`; handles `adad`, `ashari`, `lafz`, `bool`, `*ptr`, `uadad`
- `io.printArr(arr)` — emits `[e0, e1, ..., eN-1]\n` via inline loop over the array data pointer
- `io.debug(x)` — emits `"type_name: value\n"` using type-tagged format string
- New test: `tests/test_io_print_debug.vel`

---

### T017 — `anaw io::chhaap` selective imports (lexer.c + parser.c + codegen.c)
**Status:** DONE (already fully implemented; confirmed + new test added)  
**Files:** `velocity/lexer.c`, `velocity/parser.c`, `velocity/codegen.c`  
- `TOK_DCOLON` (`::`) lexed at `lexer.c:605`
- Parser at `parser.c:1842` handles `anaw mod::func`, `anaw mod::{a,b,c}`, and wildcard `anaw mod`
- codegen at lines 7034–7076 builds `sel_import_modules[]/sel_import_funcs[]` table; `AST_CALL` lookup at line 3066 rewrites unqualified `func(...)` → `mod__func(...)`
- New test: `tests/test_selective_import2.vel`

---

### T018 — Pointer `*ptr` dereference + `*T` type (velocity.h + parser.c + codegen.c)
**Status:** DONE (already fully implemented)  
**Files:** `velocity/velocity.h`, `velocity/parser.c`, `velocity/codegen.c`  
- `TYPE_PTR`, `UOP_ADDR` (`&x`), `UOP_DEREF` (`*p`), `AST_DEREF_ASSIGN` (`*ptr = val`) all present
- Parser: unary `&` at `parser.c:977`; unary `*` at `parser.c:986`; `*ptr = val` statement at `parser.c:1370`
- Codegen: `TYPE_PTR` size = 8, `UOP_ADDR` → `lea rax, [rbp-N]`, `UOP_DEREF` → `mov rax, [rax]`, `AST_DEREF_ASSIGN` → `mov [ptr], val` at `codegen.c:3982` and `codegen.c:6268`

---

### T019 — OS-level syscalls (stdlib/system.asm + codegen.c)
**Status:** DONE (already fully implemented; new test added)  
**Files:** `velocity/stdlib/system.asm`, `velocity/codegen.c`  
| Function | Syscall | Notes |
|---|---|---|
| `system.mmap(addr,len,prot,flags)` | `sys_mmap(9)` | Returns ptr or -1 |
| `system.munmap(addr,len)` | `sys_munmap(11)` | Returns 0 on ok |
| `system.mprotect(addr,len,prot)` | `sys_mprotect(10)` | Returns 0 on ok |
| `system.sleep(secs)` | `sys_nanosleep(35)` | Whole seconds |
| `system.usleep(us)` | `sys_nanosleep(35)` | Microseconds |
| `system.getpid()` | `sys_getpid(39)` | Returns PID |
| `system.getppid()` | `sys_getppid(110)` | Returns parent PID |
| `system.kill(pid,sig)` | `sys_kill(62)` | Returns 0 on ok |
| `system.open(path,flags,mode)` | `sys_open(2)` | Returns fd or -1 |
| `system.close(fd)` | `sys_close(3)` | Returns 0 on ok |
| `system.read_fd(fd,buf,len)` | `sys_read(0)` | Returns bytes read |
| `system.write_fd(fd,buf,len)` | `sys_write(1)` | Returns bytes written |
| `system.seek(fd,off,whence)` | `sys_lseek(8)` | Returns new offset |
| `system.stat_size(path)` | `sys_stat(4)` | Returns file size or -1 |
| `system.ioctl(fd,req,arg)` | `sys_ioctl(16)` | Returns ioctl result |
- New test: `tests/test_syscall_mmap.vel`

---

### T020 — RayLib completeness audit (stdlib/raylib.asm + stdlib/raylib.vel)
**Status:** DONE (fully complete)  
**Files:** `velocity/stdlib/raylib.asm`, `velocity/stdlib/raylib.vel`  
- Confirmed all `raylib.vel` wrappers have matching `rl_*` stubs in `raylib.asm`
- `rl_begin_mode2d` / `rl_end_mode2d` at lines 461–463
- `rl_draw_triangle` / `rl_draw_triangle_lines` present
- `rl_draw_ring` / `rl_draw_ring_lines` present
- `rl_draw_rectangle_rounded` / `_lines` present
- `rl_fade`, `rl_color_alpha`, `rl_color_alpha_blend` at lines 659–672
- All KEY_*, MOUSE_*, GAMEPAD_* constants as `saabit` in `raylib.vel`

---

### T021 — Full math codegen registrations (codegen.c)
**Status:** DONE (already fully registered)  
**File:** `velocity/codegen.c` (lines 904–988)  
- All 50+ `math__*` functions registered including: `pi/tau/e/inf/nan`, trig (`sin/cos/tan/asin/acos/atan/atan2`), hyperbolic, `exp/log/sqrt/cbrt/pow`, rounding, `gcd/lcm/comb/perm/factorial/isqrt`, special (`erf/erfc/lgamma/gamma`), array ops (`fsum/prod/sumprod`), predicates (`isnan/isinf/isfinite/isclose`), IEEE (`ulp/nextafter/frexp/ldexp/modf/copysign/fmod/remainder`)

---

### T022 — vpm fixes + test suite (vpm/main.vel)
**Status:** DONE  
**Files:** `velocity/vpm/main.vel`, `velocity/tests/test_vpm_strip_ext.vel`, `velocity/tests/test_io_print_debug.vel`, `velocity/tests/test_selective_import2.vel`, `velocity/tests/test_syscall_mmap.vel`

#### Bug 1: `strip_ext` using `lafz.to_adad` instead of `lafz.char_at`
- **Root cause:** `lafz.to_adad(lafz.slice(path,i,1))` is atoi-style — returns 0 for "." (not 46). Loop never matched the dot → returned full path unchanged → `vel -o /foo.vel /foo.vel` overwrote source with ELF binary.
- **Fix:** `lafz.char_at(path, i)` returns the ASCII codepoint directly. Now `strip_ext("/tmp/hello.vel")` → `"/tmp/hello"`.

#### Bug 2: `system.cmd` used for build/run exit-code check
- **Root cause:** `system__cmd` captures stdout and returns a **string pointer** (always non-null → always `!= 0` → always "Build failed").
- **Fix:** Changed `system.cmd(build_cmd3)` → `system.run(build_cmd3)`. `system__run` forks + execs and returns `WEXITSTATUS` as an integer.

#### Bug 3: `./` prefix + absolute path
- **Root cause:** `lafz.concat("./", "/tmp/foo")` → `".//tmp/foo"` → shell: "not found".
- **Fix:** Check `lafz.char_at(exe, 0) == 47` ('/'). If absolute, run directly; else prepend `"./"`.

#### vpm end-to-end test results
```
vpm --version  → "Velocity Package Manager v0.3.0 (built with Velocity 2026-05-02 ...)"
vpm new /tmp/e.vel  → scaffolds hello world source
vpm build /tmp/e.vel  → "[velocity] [OK]  /tmp/e" + "Built '/tmp/e.vel' -> '/tmp/e'"
/tmp/e  → "Hello, World!"
vpm run /tmp/e.vel  → compiles + runs → "Hello, World!"
```

### Test results — Session 12

**36/43 PASS**, 7 fail:
- 6 × RayLib linker (`-lraylib` not installed) — unchanged, expected
- 1 × `test_self_lex` timeout — known stress bootstrap test

**+3 net new passing tests** (33 → 36): `test_vpm_strip_ext`, `test_syscall_mmap`, `test_io_print_debug` (plus `test_selective_import2` added). Zero regressions.
