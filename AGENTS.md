# AGENTS.md

This file defines the default working protocol for coding agents in this repository.
Scope: entire repository.

## 1) Project Snapshot (Read First)

`lucky` is an **input daemon for Xorg** configured with a Lua script (LuaJIT). It lets users
bind keyboard keys and mouse buttons to actions (launching commands, switching tags,
volume control, etc.) with optional per-window filter functions.

Core goals:

- **Minimal footprint** — single statically-linked binary, no runtime beyond libc + xcb + xcb-keysyms.
- **Lua-driven config** — all bindings are expressed in `~/.config/lucky/config.lua`.
- **Context-aware bindings** — filter callbacks let a binding activate only for specific windows (by class, title, etc.).
- **X11 / XCB native** — direct XCB protocol usage via a Zig XCB wrapper (`xzb.zig`).

Dependencies:

- **Build-time**: Zig 0.15.2, `ziglua` (LuaJIT bindings, local path `../ziglua`)
- **System libraries**: `xcb`, `xcb-keysyms`

Current scale: **4 source files, ~6.3K lines of code**.

Build:

```bash
zig build                          # dev build (default: ReleaseFast)
zig build -Doptimize=ReleaseFast   # explicit release build
zig build -p ~/.local              # install for current user
sudo zig build -p /usr/local       # system-wide install
```

## 2) Architecture Overview

The codebase is compact and focused:

```
src/
  main.zig      CLI entrypoint, event loop, Lua API surface, binding logic
  xzb.zig       Zig wrapper around libxcb (XCB protocol types, connection, events)
  keysym.zig    X11 keysym constant definitions
  accord.zig    Compile-time argument/option parser (CLI flags)
build.zig       Build script — links xcb, xcb-keysyms, imports ziglua
build.zig.zon   Package metadata (v0.2.0)
```

### Key architectural facts:

1. **`main.zig` is the heart** — it contains the X11 event loop, all Lua API bindings
   (`lucky.bind`, `lucky.cmd`, `lucky.shell`, `lucky.get_class`, etc.), key/mouse
   binding registration, and the grab/ungrab lifecycle.

2. **`xzb.zig` wraps libxcb** — provides Zig-idiomatic types over raw XCB C structs.
   Imports `keysym.zig` for key symbol constants. Any changes here must stay compatible
   with the system `libxcb` and `libxcb-keysyms` libraries.

3. **`accord.zig` is a standalone CLI parser** — comptime-driven argument parsing.
   Used only for CLI flags (`-c`/`--config`). Self-contained, no external dependencies.

4. **`keysym.zig` is generated/static data** — X11 keysym constants. Rarely modified.

5. **Lua is the user-facing config language** — the entire binding surface is exposed
   through `ziglua` (LuaJIT). Users write `config.lua` files, not Zig code.

## 3) Engineering Principles (Normative)

These principles are mandatory.

### 3.1 KISS

- Prefer straightforward control flow.
- The project is intentionally small — resist unnecessary abstraction layers.
- Keep the Lua API surface simple and composable.

### 3.2 YAGNI

- Do not add features, config keys, or Lua API functions without a concrete use case.
- The README's "future plans" section is the roadmap — don't pre-implement items from it.

### 3.3 Fail Fast + Explicit Errors

- Prefer explicit errors for unsupported or unsafe states.
- XCB connection failures, Lua load errors, and invalid bindings should fail loudly.
- Never silently swallow X11 protocol errors.

### 3.4 Linux / X11 Only

- This is a Linux + Xorg tool. No Wayland, no macOS, no Windows.
- It's acceptable to assume X11 availability.
- System library calls (`fork`, `execvpe`, `setsid`, `waitpid`) use `std.posix` / `@cImport`.

### 3.5 Zig 0.15.2 API Baseline

- **Do not use APIs that don't exist in Zig 0.15.2.**
- `std.io.getStdOut()` does NOT exist — use `std.fs.File.stdout()`.
- `ArrayListUnmanaged`: init with `.empty`, pass allocator to every method.
- When unsure about an API, check existing usage in `src/` before guessing.

## 4) Risk Tiers

- **Low risk**: docs, comments, README updates, `keysym.zig` additions
- **Medium risk**: `accord.zig` changes, new Lua API functions, CLI flags
- **High risk**: `main.zig` event loop / grab logic, `xzb.zig` XCB bindings,
  security-sensitive operations (command execution via `cmd`/`shell`)

When uncertain, classify as higher risk.

## 5) Agent Workflow (Required)

1. **Read before write** — inspect the relevant source file and understand context
   before editing. The codebase is small enough to read fully.
2. **Define scope boundary** — one concern per change.
3. **Implement minimal patch** — apply KISS/YAGNI.
4. **Validate** — `zig build` must succeed cleanly.
5. **Document impact** — update README if adding/changing Lua API surface.

### 5.1 Code Naming Contract

- Functions, variables, fields, files: `snake_case`
- Types, structs, enums, unions: `PascalCase` (e.g., `Binding`, `KeyValue`, `ModMask`)
- Lua API functions: `snake_case` matching existing pattern (`get_class`, `get_title`, etc.)

### 5.2 Adding Lua API Functions

- Add the function in `main.zig` following the existing pattern (register via ziglua).
- Keep the Lua-facing name consistent with existing API (`lucky.<verb>_<noun>`).
- Update README's API section to document the new function.
- Guard any side effects (browser opens, network calls) behind `builtin.is_test` if tests exist.

### 5.3 Modifying XCB Bindings

- Changes to `xzb.zig` affect the entire event loop — test thoroughly.
- Ensure compatibility with system `libxcb` and `libxcb-keysyms`.
- `keysym.zig` changes are typically additive (new key constants).

## 6) Validation

Required before any code commit:

```bash
zig build          # must compile clean, zero errors
```

For formatting:

```bash
zig fmt src/       # auto-format all source files
```

## 7) Anti-Patterns (Do Not)

- Do not add dependencies beyond `ziglua`, `xcb`, and `xcb-keysyms` without strong justification.
- Do not use `std.io.getStdOut()` — it does not exist in Zig 0.15.2.
- Do not skip `defer allocator.free(...)` — every allocation must be freed.
- Do not modify `keysym.zig` unless adding missing X11 keysym constants.
- Do not introduce Wayland or non-Linux platform code.
- Do not expose command execution paths without proper input handling.
- Do not modify unrelated modules "while here".

## 8) Privacy and Sensitive Data

- Never commit real API keys, tokens, credentials, or personal data.
- Use neutral placeholders in any test fixtures.
- Review `git diff --cached` before push for accidental sensitive strings.

## 9) Handoff Template (Agent → Agent / Maintainer)

When handing off work, include:

1. What changed
2. What did not change
3. Validation run and results (`zig build`)
4. Remaining risks / unknowns
5. Next recommended action

