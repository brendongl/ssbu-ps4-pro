<p align="center">
  <img src="docs/images/banner.png" alt="SSBU, Super Smash Bros. Ultimate recomp for PS4" width="100%">
</p>

<p align="center">
  <img alt="PS4 Pro, Boost Mode" src="https://img.shields.io/badge/PS4%20Pro-Boost%20Mode%20on-1f5fd6">
  <img alt="Switch recomp" src="https://img.shields.io/badge/Switch-static%20recomp-e4302b">
  <img alt="Goal: 60 fps" src="https://img.shields.io/badge/goal-60%20fps%202v2-2ea44f">
  <img alt="Status: early release" src="https://img.shields.io/badge/status-early%20release-f9b32f">
  <a href="LICENSE"><img alt="MIT" src="https://img.shields.io/badge/license-MIT-41b0ff"></a>
</p>

<h3 align="center">Super Smash Bros. Ultimate, running natively on a PS4 Pro. Built from your own copy of the game.</h3>

<p align="center">
  <a href="#getting-started"><b>Getting started</b></a> ·
  <a href="#performance">Performance</a> ·
  <a href="#controls">Controls</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="docs/BUILDING.md">Building</a> ·
  <a href="docs/PS4PRO.md">What changed</a> ·
  <a href="LEGAL.md">Legal</a> ·
  <a href="CREDITS.md">Credits</a>
</p>

---

> [!IMPORTANT]
> **No game is included, and none will be provided.** This repository holds source code, build scripts and patches
> only: no ROM, no game code, no assets, no shaders, no keys, no firmware and no ready-made package. You need your
> own copy of Super Smash Bros. Ultimate, dumped from your own Nintendo Switch. Read **[LEGAL.md](LEGAL.md)** first.
>
> Unofficial fan project. Not affiliated with or endorsed by Nintendo or Sony.

## What this is

A fork of **[iHaiDeeZ/SSBU](https://github.com/iHaiDeeZ/SSBU)**, ShiroKlein's PS4 port of
**[WindowSmash](https://github.com/OpenSmash-Ultimate/WindowSmash)** (SNO2207's static recompilation of Super Smash
Bros. Ultimate). There is no emulator: the game's AArch64 code is translated to C ahead of time and compiled for
the PS4's CPU; WindowSmash's runtime gives it graphics, sound, controllers and files; Direct3D 11 goes through
DXVK onto Mesa's RADV Vulkan driver, which talks straight to the PS4's GPU.

This fork adds two things:

- **Performance and memory work for the PS4 Pro** (v00.27 to v01.08): [docs/PS4PRO.md](docs/PS4PRO.md).
- **A one-command builder**, with a double-click launcher for Windows, that needs nothing but public sources and
  your own dump.

**Target:** a **PS4 Pro (CUH-7xxx) with Boost Mode on** (Settings > System > Boost Mode). It is developed and
measured only there. Boost Mode raises the CPU clock from about 1.6 GHz to about 2.1 GHz, and the CPU is this
game's limit. A base or slim PS4 runs the same package, but slower.

**Goal:** a **stable 60 fps on every stage in a 2v2 match with items off.**

> [!WARNING]
> **Early release.** The goal is not fully reached yet: see [Performance](#performance). Expect rough edges, and
> expect the builder to need a fix or two on PCs other than ours. Development is active again (December 2026):
> frame-rate work continues, and a rebase onto OpenSmash-Ultimate v0.5.9 for online play is in progress.
> [Issues](https://github.com/brendongl/ssbu-ps4-pro/issues) and pull requests are welcome.

## Getting started

**You need:**

- a **PS4 Pro** that already runs homebrew with **GoldHEN**, its FTP server on, and about **30 GB free**;
- a PC with **Windows 10 or 11** (the builder sets up WSL 2 with Ubuntu 24.04) or Linux with Ubuntu 24.04:
  16 GB of memory (32 GB is better), **150 GB free** and a few hours;
- your own **Super Smash Bros. Ultimate** dump, from your own Switch, in one folder: the base game (`.nsp` or
  `.xci`), the update and any DLC you own; your `prod.keys` and `title.keys`; and your firmware dump (the game's
  fonts come from it). Tested with game version **13.0.4**.

**On Windows**

1. Download this repository (Code > Download ZIP) and unpack it.
2. Double-click **`Build SSBU for PS4.bat`**. The first time, it installs Ubuntu in WSL 2 and asks you to start it
   again afterwards.
3. Choose your three folders when asked (game, keys, firmware). The build then runs by itself. It can be closed
   and started again: it carries on where it stopped.
4. When it's done, a folder opens with **`SSBU-v01.08.pkg`** and **`data\SSBU`**.

**On Linux (Ubuntu 24.04)**

```bash
git clone https://github.com/brendongl/ssbu-ps4-pro.git && cd ssbu-ps4-pro
builder/build.sh --game <dump folder> --keys <keys folder> --firmware <firmware folder>
```

**On the PS4**

1. With an FTP program (FileZilla; GoldHEN's FTP server is on port 2121), copy the **contents** of `data/SSBU` to
   **`/data/SSBU`** (about 23 GB) and the package to **`/data/pkg`**. On Linux, `builder/upload.sh --host <PS4
   address>` does both.
2. Install the package with GoldHEN's **Package Installer**.
3. Turn **Boost Mode** on (Settings > System), then start **SSBU**.

The first start takes about 2.5 minutes while the shader caches are set up; later starts take about 70 seconds.

More detail, and how to rebuild after a change: **[docs/BUILDING.md](docs/BUILDING.md)**.

> [!CAUTION]
> The package and the data folder are made from your copy of the game and contain its code and data. They are for
> your own console. **Never share them.**

## Controls

The DualShock 4's buttons sit where the Switch's are, so A is on the right and B at the bottom.

| DualShock 4 | Switch |
|---|---|
| Circle | A |
| Cross | B |
| Triangle | X |
| Square | Y |
| L1 / R1 | L / R |
| L2 / R2 | ZL / ZR |
| OPTIONS | + |
| Touchpad click | − |
| Left / right stick | Left / right stick |
| L3 / R3 | Stick buttons |
| D-pad | D-pad |
| **L3 + R3** | **The SSBU menu** (or hold OPTIONS and the touchpad for a second) |

Each signed-in PS4 user is a player, in the order they signed in. A controller switched on mid-game is found within
half a second.

## The L3 + R3 menu

Press **L3 + R3** while playing. **L1 / R1** switch between its pages (Graphics, Controllers, Online, Game),
**Up / Down** choose, **Left / Right** change a value, **Circle** selects and **Cross** closes the menu. Your
choices are saved.

| Item | What it does | Applies |
|---|---|---|
| Resolution | 100% (1920 x 1080), 85%, 75%, 67% (1280 x 720) or 50% (960 x 540) | Next start |
| Upscaling | FSR 1 (edges kept clean, then sharpened) or a plain bilinear stretch | At once |
| FSR sharpness | Maximum, high (the default), medium or low | At once |
| Frame rate in the corner | The frame rate and a graph of frame times | At once |
| Save a profile (10 s) | Records where the time goes for 10 seconds, to `/data/SSBU/profiles` | At once |
| Restart the game | Starts again, at the resolution chosen. A match in progress is lost | |
| Controllers | Per controller: its player, face-button layout, stick dead zone, rumble strength, trigger press point and any Switch button on any DualShock 4 button | At once |

## Performance

Measured on a PS4 Pro with Boost Mode on, at 1080p, Remote Play off, in 2v2 matches of four level-3 CPU fighters
with items off (game version 13.0.4):

| Where | Frames per second |
|---|---|
| Menus, character select | 60 |
| Final Destination, 2v2 | 59–60 on average (59.5 over a whole match at v01.08); short dips in the first minute and above about 3,500 draw calls |
| Pokémon Stadium 2, Yoshi's Story, Lylat Cruise, Big Battlefield, Kalos, 2v2 | 59–60 on average |
| Other stages | not measured yet |

Which fighters are on screen matters more than the stage: a frame with four detailed fighters and their effects
has 3,200–3,800 draw calls, and above about 3,500 the renderer no longer fits in 16.7 ms. Lowering the resolution
doesn't help, since the cost is per draw call, not per pixel. What was done about it, and what's next, is in
**[docs/PS4PRO.md](docs/PS4PRO.md)**.

The first matches after a fresh install can stutter while shaders are loaded for the first time. They're
remembered, and prepared while the game boots from then on.

## Settings

The L3 + R3 menu covers the everyday settings. For the rest, put `NAME=value` lines in **`/data/SSBU/env.txt`**
(`#` starts a comment); they're read when the game starts:

| Setting | What it does |
|---|---|
| `SSBU_RENDER_SCALE=0.75` | The resolution, as in the menu (1, 0.85, 0.75, 0.6667, 0.5) |
| `SSBU_UPSCALER=fsr` | `fsr` or `bilinear` |
| `SSBU_FSR_SHARPNESS=0.2` | 0 (the sharpest) to 2 (hardly any) |
| `SSBU_OVERLAY=1` | The frame counter |
| `SSBU_SEVENTH_CORE=1` | Lets the game use the PS4's 7th core too (off by default: one freeze was seen with it) |
| `SSBU_SHADER_PREWARM_MAX=12000` | How many of the shaders you've used are prepared while the game boots (the builder sets 12000) |
| `SSBU_TEX_LOW_MB=300` | Textures not drawn lately are released when free memory falls below this (the builder sets 300) |
| `SSBU_AUTO_PROFILE=1` | Saves profiles by itself when the frame rate drops |

DXVK reads its own settings from `/data/SSBU/dxvk.conf`. **`/data/SSBU/knobs.txt`** holds switches read while the
game runs; the builder's `ctxq=1` and `vdraw=1` turn the threaded renderer on. Keep them.

> [!CAUTION]
> Don't lower `SSBU_RENDER_SCALE` (or the menu's Resolution) in this release: the shader pack is built for 100%, and
> the console then compiles other shaders itself, which can run it out of memory at boot.

## Your files

Everything the game creates sits in **`/data/SSBU/`**:

- `save/`: your saves
- `dump/`: the game data, when it isn't in the package (the game, its update, your DLC, the fighter modules, fonts and
  the shader pack)
- `dump/shadercache-used.txt`: the shaders you've used, in the order they appeared, prepared at boot
- `dump/shadercache-new/`: shaders the PS4 had to compile itself, for the next shader pack
- `dxvk/`, `mesa/`: DXVK's and RADV's shader caches
- `env.txt`, `dxvk.conf`: settings (see [Settings](#settings))
- `ssbu.log` (and `ssbu.old.log`, the run before), `dxvk.log`, `boot-trace.log`: logs
- `crash.log`, `hang.log`, `reports/`: crash and freeze reports
- `profiles/`: profiles saved from the L3 + R3 menu

## FAQ

**Can I download the game, a ROM or a ready-made package?**
No, and please don't ask. The package is built from your own dump and holds the game's code. Never share yours.

**Does it need a PS4 Pro?**
It's built and measured for a PS4 Pro with Boost Mode on. A base or slim PS4 runs the same package with a slower
CPU, so expect lower frame rates in busy matches.

**Is Boost Mode really needed?**
Yes. Without it the Pro's CPU runs at the base console's clock. `ssbu.log` shows the clock the game sees
(`[clock] cpu ... MHz`): about 2,070–2,090 with Boost Mode on.

**Which game version?**
13.0.4 is the one tested here; the port was first developed on 13.0.2. Other versions are untested.

**The build stopped with an error.**
Start it again: it carries on from the step that failed. If it stops at the same place, open an issue with the
last 40 lines of that step's log (`~/ssbu-ps4-work/logs` inside WSL). Never attach game files or keys.

**Why does the first match stutter?**
A fighter or stage you haven't played yet needs its shaders loaded. The second match with it is smoother.

**Online play?**
WindowSmash's Online page is there, but it hasn't been tested on the PS4.

**How do I report a bug?**
[Open an issue](https://github.com/brendongl/ssbu-ps4-pro/issues) with `ssbu.log` from `/data/SSBU`, and
`crash.log`, `hang.log` or the newest file in `reports/` if there is one. Say which PS4 model, whether Boost Mode
is on, the stage and the fighters.

## Legal

This is an unofficial fan project, not affiliated with or endorsed by Nintendo, Sony Interactive Entertainment or
any other rights holder. It contains no game code, assets, keys or firmware, and provides no ROM and no jailbreak.
You must use a copy of the game you own, dumped from your own console, and you are responsible for following the
law where you live. There is no warranty. The full notice: **[LEGAL.md](LEGAL.md)**.

Super Smash Bros. Ultimate is © Nintendo / HAL Laboratory, Inc. and the characters' respective owners.

## Thanks

- **[iHaiDeeZ/SSBU](https://github.com/iHaiDeeZ/SSBU)** by **ShiroKlein**: the PS4 port this fork is built on, and
  **[ps4-kit](https://github.com/iHaiDeeZ/ps4-kit)**, its PS4 toolchain and Mesa series
- **[WindowSmash](https://github.com/OpenSmash-Ultimate/WindowSmash)** by **SNO2207** and contributors: the
  recompiler and runtime
- **[DXVK](https://github.com/doitsujin/dxvk)**, **[Mesa](https://mesa3d.org)** (RADV),
  **[vkd3d-shader](https://gitlab.winehq.org/wine/vkd3d)**, **[FidelityFX Super Resolution 1](https://github.com/GPUOpen-Effects/FidelityFX-FSR)**
- **[OpenOrbis](https://github.com/OpenOrbis)**, **[PacBrew](https://github.com/PacBrew)**,
  **[LibOrbisPkg](https://github.com/maxton/LibOrbisPkg)** and **[GoldHEN](https://github.com/GoldHEN/GoldHEN)**

Everyone involved, with licences, is listed in **[CREDITS.md](CREDITS.md)**.
