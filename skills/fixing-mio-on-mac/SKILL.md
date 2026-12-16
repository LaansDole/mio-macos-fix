---
name: fixing-mio-on-mac
description: Use when MIO Memories in Orbit (Steam app 1672810) fails on an Apple silicon Mac under CrossOver or NotProton, with "Incompatible GPU ... Direct3D 12.0 with shader model 6.0", "no valid adapter found", or a crash seconds after launch with "reached unreachable statement in '_bind_shader'", or when asked to set MIO up on a Mac.
---

# Fixing MIO: Memories in Orbit on Mac

## Overview
MIO uses its **own engine, not Unreal**. It needs D3D12 with shader model 6.6 to use its 64-bit-atomics shaders. CrossOver 26.x bundles **D3DMetal 3.0**, which reports SM 6.0, so the game refuses to start. **D3DMetal 4** (Apple Game Porting Toolkit 4.0b3+) reports SM 6.6 and the game runs. Repo with the script: https://github.com/LaansDole/mio-macos-fix

## Read the game's log first
| Setup | Log folder (newest `*.txt`) |
|---|---|
| Mac Steam + NotProton | `~/Library/Application Support/Steam/steamapps/compatdata/1672810/pfx/drive_c/users/steamuser/AppData/Local/MIO/Logs` |
| CrossOver bottle | `<bottle>/drive_c/users/crossover/AppData/Local/MIO/Logs` |

| Log line | Meaning |
|---|---|
| `ignoring adapter AMD Compatibility Mode - shader model 6.0 not supported` | D3DMetal 3.0. Apply the fix |
| `shader model support: 6.0` + `ignoring variant V_ATOMICS_64` + `_bind_shader` crash | DXVK/vkd3d backend. Remove it and apply the fix |
| `shader model support: 6.6`, 0 `ignoring variant V_ATOMICS_64` lines | Fixed |

## Fix
1. Check what's installed: `./scripts/fix.sh status`, run from a clone of the repo. It lists every NotProton runner and CrossOver.app with its D3DMetal version.
2. GPTK needs an Apple ID, so **ask the user** to download it from https://developer.apple.com/download/all/?q=game%20porting%20toolkit and mount the inner *Evaluation environment for Windows games* disk image. Check that `/Volumes/Evaluation environment for Windows games*/redist/lib` exists.
3. Get the user's OK, then have them quit Steam and CrossOver and run `./scripts/fix.sh apply`. It backs up the originals as `*.d3dm-stock`.
   - CrossOver.app writes fail with `Operation not permitted` until the terminal has **App Management** permission (System Settings → Privacy & Security). `sudo` doesn't help. NotProton runners in `~/Library` don't need the permission.
4. Remove any backend override:
   - Steam launch options → `%command% --disable-occlusion-culling`, with no `CX_GRAPHICS_BACKEND=dxvk`. In Windows Steam inside a bottle, use only the flag. The flag stops walls flickering or vanishing under D3DMetal.
   - Bottle graphics → **D3DMetal**.
5. Launch the game and check the log table above.
6. Ink outlines missing on High (seen on M1-generation GPUs)? With the user's OK, run `./scripts/fix.sh no-atomics [path/to/mio.exe]`, a one-byte patch that skips the 64-bit-atomics path. Undo with `./scripts/fix.sh atomics` or Steam's Verify integrity. If it prints `unsupported MIO build`, don't patch by hand.

To undo: `./scripts/fix.sh revert`. A CrossOver or NotProton update puts D3DMetal 3.0 back, so run `apply` again after updates.

## Common mistakes
| Mistake | Reality |
|---|---|
| Treating it as Unreal (`-dx12`, `Saved/Logs`, `r.RayTracing`) | Wrong engine. Those flags and paths don't exist |
| "Set the bottle to D3DMetal" | It already is, and 3.0 is exactly what fails. The **version** is the fix |
| DXVK with `--disable-gpu-pipe --disable-occlusion-culling` (Steam forum advice) | Gets past the dialog, then crashes at the menu (see the table) |
| Editing `localconfig.vdf` with Steam running | Steam overwrites it on exit |
| Reading the first `LaunchOptions` after `"1672810"` | That ID also appears in other blocks. Edit the one inside MIO's app block |
| Redistributing GPTK files | Apple licence. The user downloads it |
