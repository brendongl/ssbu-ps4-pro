# Building SSBU for the PS4 Pro

[← README](../README.md)

The package is built from your own dump: its `eboot.bin` is mostly the game's own code, recompiled. That is why
there is nothing to download, and why you must never share what you build. Your dump, keys and firmware never
leave your PC and console. Read [LEGAL.md](../LEGAL.md) first.

## What you need

- **Windows 10 (2004 or newer) or 11**, or a Linux PC with **Ubuntu 24.04**. On Windows everything runs in
  **WSL 2**; the launcher installs it.
- 16 GB of memory (32 GB is better: the builder runs one compile job per ~2.2 GB), **about 150 GB free** inside
  WSL or on the Linux disk, and a few hours: on a clean 16-core PC (10 compile jobs) the whole build took 85 minutes.
- An internet connection: the compilers and the open-source parts are downloaded (about 3 GB).
- Your **Super Smash Bros. Ultimate** dump from your own Switch, on an internal drive:
  - one folder with the base game (`.nsp` or `.xci`), the update and any DLC you own (tested with 13.0.4);
  - a folder with `prod.keys` and `title.keys`;
  - your firmware dump (the folder of `.nca` files): the six system fonts the game uses are read from it. If you
    already have the six `.bfttf` fonts, `--fonts <folder>` takes them instead.

## The builder

**Windows:** double-click **`Build SSBU for PS4.bat`** and choose the three folders. It remembers them.

**Linux:**

```bash
builder/build.sh --game <dump folder> --keys <keys folder> --firmware <firmware folder>
```

It asks for your password once (the compilers come from apt, PacBrew's PS4 toolchain goes to `/opt/pacbrew`).
Everything else stays in the work folder, `~/ssbu-ps4-work` (`--work <folder>` for another; no spaces, and not on
a Windows drive).

| Stage | What it does | Time on a 16-core PC, 10 jobs, fast internet |
|---|---|---|
| `deps` | clang 21, PacBrew's OpenOrbis toolchain, build tools | 4 min |
| `fetch` | WindowSmash, DXVK, Mesa, ps4-kit and the PS4 SDK at their pinned versions (`builder/versions.env`), with this port's patches applied | 1 min |
| `mesa` | RADV for the PS4 | 1 min |
| `seed` | the build tree | 1 min |
| `libs` | DXVK for the PS4; PC builds of RADV and DXVK for the shader pack | 1 min |
| `game` | your dump decrypted, the update applied, the game recompiled to C (6 GB) | 3 min |
| `eboot` | the game's C compiled for the PS4, linked, packaged | 30 min |
| `shaders` | every shader of the game compiled on the PC into the caches the console reads | 43 min |
| `stage` | the data folder laid out as the console reads it | 1 min |

It stops at the first error. Run the same command again and it carries on from the stage that failed; each stage's
log is in `<work>/logs`. `--from <stage>` runs a stage and everything after it again, `--only <stage>` just one,
`--jobs <n>` sets the number of compile jobs.

What comes out, in `<work>/out`:

- **`SSBU-vXX.YY.pkg`** (about 250 MB): the program.
- **`data/SSBU/`** (about 23 GB): the game data, the shader caches and the two settings files (`env.txt`,
  `knobs.txt`) this release was measured with.

## On the console

1. GoldHEN: turn the FTP server on. Copy the **contents** of `data/SSBU` to **`/data/SSBU`** and the package to
   **`/data/pkg`**. From Linux, `builder/upload.sh --host <PS4 address>` does both and skips files that are
   already there. From Windows use an FTP program such as FileZilla (uploads sent from inside WSL have been seen
   not to arrive); the launcher opens the folder to copy from.
2. Settings > GoldHEN > Debug Settings > **Package Installer**: install the package.
3. Settings > System > **Boost Mode**: on. Start **SSBU**.

**Updating:** build the newer version and install its package over the old one. Saves, settings and caches in
`/data/SSBU` stay. If the release notes say the shaders changed, copy `data/SSBU` again as well (only changed
files are worth sending: `dump/shadercache.pak`, `mesa/`, `dxvk/`).

## Rebuilding after a change

The trees are in `<work>/home`: WindowSmash in `ssbu-build/src/windowsmash` (branch `ps4`), DXVK in
`ssbu-build/src/dxvk`, Mesa in `ps4kit-build/src/mesa`.

- A change to the runtime or the port: `builder/build.sh --only eboot --version XX.YY` (a few minutes: only
  changed files compile).
- A change to DXVK: `--from libs`. To Mesa: `--from mesa`.
- **A change to how shaders are translated** (`runtime/gpu_shader.c`), to DXVK's shader code or to Mesa: run
  `--from shaders` too and copy the new caches to the console. Don't let the console rebuild them itself: with a
  cold cache it compiles thousands of shaders at boot and runs out of memory.
- `HOME=<work>/home scripts/save-patch.sh "<message>"` writes the WindowSmash and DXVK changes back to `patches/`.

The individual scripts in `scripts/` are the port's own (see their headers); `builder/build.sh` runs them in
order with `HOME` set to `<work>/home`.

## After playing

- `scripts/crashlog.sh` fetches the logs and reports; `scripts/profile.py` turns a saved profile into a readable
  one (`PS4_HOST` sets the console's address).
- `scripts/fetch-new-shaders.sh` fetches the shaders the console had to compile itself, for the next shader pack.

## How it fits together

[docs/PLAN.md](PLAN.md) explains the layers (WindowSmash's runtime on its Win32 shim, on the OpenOrbis libc;
Direct3D 11 through DXVK onto RADV) and the milestones of the port. [docs/PS4PRO.md](PS4PRO.md) covers the PS4 Pro
work.
