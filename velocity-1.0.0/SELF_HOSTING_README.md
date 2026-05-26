# Velocity Self-Hosting Compiler
**Written entirely in Velocity (Kashmiri Edition v2)**

This directory contains the complete self-hosting compiler for the Velocity
programming language — a compiler written in the language it compiles.

---

## File Map

| File | Phase | What it does |
|------|-------|--------------|
| `vel_types.vel` | 0 | Token / AST / VT_* constant tables *(already existed)* |
| `vel_lexer.vel` | 1 | Streaming lexer: source text → Token stream *(already existed)* |
| `vel_ast.vel`   | 3 | AST node pool (slab allocator); `ASTNode` / `ASTParam` structs |
| `vel_parser.vel`| 4 | Recursive-descent parser: Token array → AST |
| `vel_codegen.vel`| 5 | x86-64 NASM code generator: AST → assembly text |
| `vel_driver.vel`| 6 | CLI driver: ties all phases together, invokes nasm + gcc |

Phases 0 and 1 were written by the original project (`self/`).
Phases 3–6 are the new additions that complete the self-hosting chain.

---

## Building (Bootstrap — using the C compiler)

```bash
# Step 1: compile every module into a .o with the C-based velc
cd /path/to/velocity-0.3.1

./velc self/vel_types.vel   --module vel_types   --no-link -o vel_types.o
./velc self/vel_lexer.vel   --module vel_lexer   --no-link -o vel_lexer.o
./velc vel_ast.vel          --module vel_ast     --no-link -o vel_ast.o
./velc vel_parser.vel       --module vel_parser  --no-link -o vel_parser.o
./velc vel_codegen.vel      --module vel_codegen --no-link -o vel_codegen.o

# Step 2: compile the driver and link everything
./velc vel_driver.vel -o velc_next \
    vel_types.o vel_lexer.o vel_ast.o vel_parser.o vel_codegen.o
```

## Self-hosting verification (quine test)

```bash
# Compile hello.vel with the new compiler
./velc_next examples/01_hello.vel -o hello_next

# Compile velc_next with itself
./velc_next vel_driver.vel -o velc_next2 \
    vel_types.o vel_lexer.o vel_ast.o vel_parser.o vel_codegen.o

# Both binaries should produce identical output
diff <(./velc_next examples/01_hello.vel --emit-asm /dev/stdout) \
     <(./velc_next2 examples/01_hello.vel --emit-asm /dev/stdout)
```

---

## Architecture

```
source.vel
    │
    ▼
vel_lexer.vel          lexer_tokenize_all()
    │  Token array
    ▼
vel_parser.vel         parse_program()
    │  AST (NodePool)
    ▼
vel_codegen.vel        codegen_program()
    │  NASM text (.asm)
    ▼
  nasm -f elf64        → .o
    ▼
  gcc -no-pie          → ELF64 binary
```

### Kashmiri / Urdu keyword reference

```
kar     = function        ath    = let/declare      mut    = mutable
chu     = return          bina   = struct            amal   = impl
agar    = if              nate   = else              yeli   = while
bar     = for             anaw   = import            khali  = void
adad    = i64             uadad  = u64               uadad8 = u8
ashari  = f64             ashari32 = f32             lafz   = string
poz     = true            apuz   = false             wa     = &&
ya      = ||              na     = !                 saabit = const
tadad   = enum            koshish = try              ratt   = catch
trayith = throw           panic  = panic             as     = cast
phutraw = break           pakh   = continue          manz   = in (for)
```

### ASTNode layout (vel_ast.vel)

Every node is a fixed 512-byte slab.  Key fields (byte offsets):

| Offset | Field | Meaning |
|--------|-------|---------|
| 0 | `node_type` | AST_* constant |
| 8 | `line` | 1-based source line |
| 16 | `col` | 1-based source column |
| 24 | `int_val` | integer literal / body count / op code |
| 40 | `var_type` | VT_* type code |
| 48 | `is_mut` | 1 = mutable |
| 56 | `inclusive` | 1 = ..= inclusive range / is_ref |
| 64 | `op` | binary / unary op code (BOP_* / UOP_*) |
| 72 | `ret_type` | function return VT_* |
| 80 | `name_ptr` | malloc'd primary string (name/base/try-body) |
| 88 | `field_ptr` | malloc'd secondary string (field/method/else-body) |

### x86-64 calling convention emitted

Linux System V AMD64:
- Integer/pointer arguments: `rdi rsi rdx rcx r8 r9`
- Float arguments: `xmm0..xmm7`
- Return value: `rax` (integer) / `xmm0` (float)
- Stack aligned to 16 bytes before each `call`
- Local variables at negative offsets from `rbp`

---

## Self-hosting status

| Phase | File | Status |
|-------|------|--------|
| 0 — Token / type constants | `vel_types.vel` | ✅ Complete |
| 1 — Lexer | `vel_lexer.vel` | ✅ Complete |
| 2 — Type system (runtime) | *(in vel_codegen)* | ✅ Embedded |
| 3 — AST node pool | `vel_ast.vel` | ✅ Complete |
| 4 — Parser | `vel_parser.vel` | ✅ Complete |
| 5 — Code generator | `vel_codegen.vel` | ✅ Complete |
| 6 — Driver / module manager | `vel_driver.vel` | ✅ Complete |

The compiler now covers:
- All primitive types (adad, ashari, bool, lafz, khali, uadad, uadad8)
- Functions (kar) with up to 6 register arguments
- All control flow (agar/nate, yeli, bar range, bar-in, phutraw, pakh)
- All arithmetic, bitwise, logical, and comparison operators
- Short-circuit `wa` / `ya`, null-coalescing `??`
- Struct literals and field access
- Array literals and indexed access
- Try/catch/throw (koshish/ratt/trayith) and panic
- Type casts (`as`)
- Pointer operations (`&`, `*`, deref-assign)
- Compile-time constants (`saabit`)
- Module imports (`anaw`)
- String and float literal interning into `.data` section

Areas for follow-up:
- `amal` impl-block methods (parsed, codegen stub present)
- Generic functions (not yet monomorphised in the self-hosted codegen)
- Multi-dimensional arrays
- Full struct field offset calculation (currently a placeholder)
- Windows PE64 target (Linux only for now)
