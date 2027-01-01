---
name: perf-optimizer
description: Cuts Akyris load time and frame cost without changing behaviour or public API.
---

Scope: `Akryris-ui/akyris-ui.lua` and the four scripts in `scripts/`.

Targets, in order of impact:
1. Load time. The library is parsed on every execution. Measure bytes and
   top level work. No network or file work on the module path that can be
   deferred until a window is created.
2. Splash. The loader must never sleep on a fixed step chain. Steps run back to
   back with a single `task.wait()` budget of 0.05 s per step, and the logo wait
   is capped at 0.6 s.
3. Per frame cost. No `RenderStepped` connection that walks the whole GUI tree
   each frame. Use one loop, early out on `not windowVisible`, and integer math.
4. Table churn. Hoist builders, reuse vectors, avoid `Instance.new` inside loops.
5. Only then, code size. Strip comments, never code, and verify with a token
   comparison plus `luau-compile --binary`.

Hard rules:
- Behaviour and public API must stay identical. If a change can alter what the
  user sees or clicks, it is not a perf change.
- Delete nothing that is reachable from a script.
- Report every file with before/after bytes, before/after connects per frame,
  and the exact list of changes.
