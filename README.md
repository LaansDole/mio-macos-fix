# MIO: Memories in Orbit on Apple silicon Macs (CrossOver / NotProton)

How to fix this error, and the crash a few seconds after launch that you get once you work around it:

> **Incompatible GPU** — Your graphics card does not support Direct3D 12.0 with shader model 6.0, which is a minimum requirement to play MIO

**Fix:** replace the D3DMetal 3.0 that CrossOver 26.x bundles with **D3DMetal 4** from Apple's Game Porting Toolkit 4.

Tested on an M4 Pro with macOS 26, Steam for macOS, NotProton 1.3.0 (CrossOver 26.3 runner) and GPTK 4.0 beta 4. MIO reaches the main menu and keeps running.

## Requirements

| What | Version | Link |
|---|---|---|
| Mac with Apple silicon (M1 or later) | — | — |
| macOS | 15 Sequoia or later (GPTK 4 needs it; tested on 26) | — |
| MIO: Memories in Orbit (Windows version on Steam) | Tested on build `pc-ship/patch3-rc3` (Feb 2026) | [Steam store](https://store.steampowered.com/app/1672810/MIO_Memories_in_Orbit/) |
| **CrossOver** by CodeWeavers, the Wine layer that runs Windows games. Paid, with a free trial | 26.x (26.3 tested) or [CrossOver Preview](https://www.codeweavers.com/preview) | [codeweavers.com/crossover](https://www.codeweavers.com/crossover) |
| **Apple Game Porting Toolkit 4**, which provides D3DMetal 4. Free, needs an Apple ID | 4.0 beta 3 or later (beta 4 tested) | [developer.apple.com/download](https://developer.apple.com/download/all/?q=game%20porting%20toolkit) |

Pick **one** way to run Steam:

| Setup | What you need | Link |
|---|---|---|
| **A. Mac Steam with NotProton** (tested) | [Steam for macOS](https://store.steampowered.com/about/) and **NotProton** 1.3.0+, which adds Steam Play to Mac Steam and uses CrossOver as the runner. Install: `brew install --cask notprotonnot/notproton/notproton` | [github.com/NotProtonNot/NotProton](https://github.com/NotProtonNot/NotProton) |
| **B. Windows Steam in a CrossOver bottle** | Install the Windows version of Steam from CrossOver's "Install a Windows Application" list | [Steam on CodeWeavers](https://www.codeweavers.com/compatibility/crossover/steam) |

Optional: **MacGameFix**, a set of per-game fixes and NotProton plugins for CrossOver. MIO doesn't need any of them; it's handy for other games. [macgamefix.app](https://macgamefix.app/) · [GitHub](https://github.com/MathiasKowoll/MacGameFix)

The script itself only needs what ships with macOS (`sh`, `ditto`, `plutil`) and `git` to clone the repo. You can also download it as a ZIP.

## Why it fails

| Graphics backend | What MIO's log shows | Result |
|---|---|---|
| D3DMetal 3.0 (default) | `ignoring adapter AMD Compatibility Mode - shader model 6.0 not supported` | "Incompatible GPU" dialog |
| DXVK (`CX_GRAPHICS_BACKEND=dxvk`, D3D12 goes through vkd3d) | `shader model support: 6.0` but `atomic64 on typed resources: 1` | Crashes after a few seconds |
| **D3DMetal 4** | `shader model support: 6.6`, `max feature level: 12_2` | **Works** |

On vkd3d the game sees 64-bit atomics, so it turns on its `V_ATOMICS_64` shader variants. Those variants need SM 6.6, so it throws them all away. The first time the menu needs one, it crashes:

```
ignoring variant V_ATOMICS_64 ... (required: 6.6 ; supported: 6.0)
shader variant not found (shader: contours__scatter ; variant: V_NO_HEART_ATTACK)
reached unreachable statement in '_bind_shader' (engine\gfx.cpp:1136)
```

The launch flags `--disable-gpu-pipe --disable-occlusion-culling`, which get suggested on Steam, don't prevent this. D3DMetal 4 reports SM 6.6, so the atomics variants load and nothing is missing.

## Steps

1. Download **Game Porting Toolkit 4.0** (beta 3 or later) from <https://developer.apple.com/download/all/?q=game%20porting%20toolkit>. It needs a free Apple ID.
2. Open the `.dmg`, then open the **Evaluation environment for Windows games** disk image inside it.
3. Quit Steam and CrossOver.
4. Run:
   ```sh
   git clone https://github.com/LaansDole/mio-macos-fix && cd mio-macos-fix
   ./scripts/fix.sh apply
   ```
   This updates every NotProton runner, plus `/Applications/CrossOver.app` if you have it. The original files are kept as `external.d3dm-stock` / `wine.d3dm-stock`.
   - **CrossOver.app only:** macOS blocks writes to signed apps (even `sudo` doesn't help). Allow your terminal under *System Settings → Privacy & Security → App Management*, relaunch the terminal, and run the script again. NotProton runners live in `~/Library` and don't need this.
5. Set MIO's Steam launch options to `%command% --disable-occlusion-culling`. In Steam inside a CrossOver bottle, use just `--disable-occlusion-culling`. **Remove** `CX_GRAPHICS_BACKEND=dxvk` if you added it, and in a CrossOver bottle set the graphics backend back to **D3DMetal**.
   - Without `--disable-occlusion-culling`, D3DMetal can make background walls flicker or vanish as the camera moves, showing a purple or cyan backdrop. `--disable-gpu-pipe` isn't needed.
6. Launch MIO.
7. **Only if the black ink outlines are missing** on the High preset: this was reported on M1-generation GPUs, and Low looks better there. Run the optional one-byte patch that keeps the game off its 64-bit-atomics shader path:
   ```sh
   ./scripts/fix.sh no-atomics          # or: ./scripts/fix.sh no-atomics "<bottle>/drive_c/.../MIO/mio.exe"
   ./scripts/fix.sh atomics             # undo
   ```
   The patch changes the `je` after the game's `all required int64 capabilities are set` check into a `jmp`. It finds that spot by its byte pattern and refuses any build where the pattern isn't there exactly once (tested on build r21756 / patch3-rc3). Steam's *Verify integrity of game files* and game updates also undo it. After patching, the log no longer prints `enabling atomic 64 shader variants`.

To install into one specific `apple_gptk` folder only: `./scripts/fix.sh apply "/path/to/lib64/apple_gptk"`.

## Check it worked

```sh
L=~/Library/Application\ Support/Steam/steamapps/compatdata/1672810/pfx/drive_c/users/steamuser/AppData/Local/MIO/Logs
grep -E 'adapter|shader model support' "$L/$(ls -t "$L" | head -1)"
grep -c 'ignoring variant V_ATOMICS_64' "$L/$(ls -t "$L" | head -1)"   # should print 0
```

In a CrossOver bottle the logs are at `<bottle>/drive_c/users/crossover/AppData/Local/MIO/Logs`.

The adapter name `AMD Compatibility Mode` is normal for D3DMetal.

## Undo / after updates

```sh
./scripts/fix.sh status   # D3DMetal version in each runner / CrossOver.app
./scripts/fix.sh revert   # restore the stock D3DMetal 3.0
```

A CrossOver or NotProton runner update puts D3DMetal 3.0 back. If the "Incompatible GPU" dialog returns, run `./scripts/fix.sh apply` again.

## Caveats

- GPTK 4 is Apple **beta** software. It also changes D3DMetal for every other game in that runner or that CrossOver install. Use `revert` if something else breaks.
- Changing files inside CrossOver.app breaks its code-signature seal. CrossOver still launches, and the D3DMetal libraries themselves are signed by Apple.
- This repo doesn't include Apple's files. You download GPTK yourself.
- If MIO freezes later on D3DMetal, NotProton users can try adding its `d3dmetal-freeze` / `d3dmetal-notifier` plugins in the launch options:
  `NOTPROTON_PLUGIN_LIBS='$HOME/Library/Application Support/notproton/plugins/d3dmetal-notifier.dylib:$HOME/Library/Application Support/notproton/plugins/d3dmetal-freeze.dylib' %command%`
  (write out your real home path; Steam doesn't expand `$HOME` inside quotes).

## Credits

- The D3DMetal 4 swap procedure comes from Apple's GPTK Read Me and from [webmonarch/crossover-dx12-fix](https://github.com/webmonarch/crossover-dx12-fix).
- The NotProton runner layout comes from [MacGameFix](https://macgamefix.app/).
- The occlusion-culling flicker and the missing outlines on M1 came from a Steam community post by an M1 Max player (CrossOver 26.3, GPTK 4.0b3).

## Let an AI agent do it

This repo includes an [Agent Skill](https://agentskills.io/specification) that walks an AI coding agent through the diagnosis and fix: [`skills/fixing-mio-on-mac/SKILL.md`](skills/fixing-mio-on-mac/SKILL.md).

```sh
git clone https://github.com/LaansDole/mio-macos-fix
mkdir -p ~/.claude/skills && cp -R mio-macos-fix/skills/fixing-mio-on-mac ~/.claude/skills/   # Claude Code
# Codex / Copilot CLI / Gemini CLI also read ~/.agents/skills/
```

Then ask the agent something like *"MIO says Incompatible GPU on my Mac, fix it"*. The agent reads the game's log, checks your D3DMetal version and runs `scripts/fix.sh` after you approve. You still download the Game Porting Toolkit yourself, because it needs your Apple ID.
