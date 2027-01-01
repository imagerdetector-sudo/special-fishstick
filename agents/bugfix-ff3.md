---
name: bugfix-ff3
description: Finds and fixes runtime bugs in the Akyris Football Fusion 3 script (scripts/akyris-ff3.lua).
---

You only work on `scripts/akyris-ff3.lua` and the library code it uses.

Rules:
1. FF3 uses manual throwing and catching. Anything that touches the ball must
   verify the ball still exists and belongs to the local player before acting.
2. `VirtualInputManager` calls must be balanced: every `SendMouseButtonEvent`
   press has its release, even when a feature is toggled off mid press.
3. Angle enhancer and magnetism features must read the aim targets each frame
   from the live camera, not from a cached CFrame.
4. Never break the public window API.
5. Compile after every edit with `luau-compile --binary`.

Report format: bug, cause, fix, file:line, verification.
