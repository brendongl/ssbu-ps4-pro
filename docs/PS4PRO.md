# The PS4 Pro work: what changed since v00.26

[← README](../README.md)

This fork starts from [iHaiDeeZ/SSBU](https://github.com/iHaiDeeZ/SSBU) v00.26 and has one goal: **a stable
60 fps on every stage in a 2v2 match with items off, on a PS4 Pro with Boost Mode on.** It is not there yet. This
page says what was done, what it gained, what did not work and what is left.

Every number here was measured on one PS4 Pro (Boost Mode on, 1080p, Remote Play off) with game version 13.0.4, in
matches of four level-3 CPU fighters in two teams, no items. The fighters are random, so two runs of the same
build differ by a few frames per second: compare trends, not single runs.

## Where it stands (v01.08)

| Stage (2v2, items off) | Average | Notes |
|---|---|---|
| Final Destination | 59–60 fps | v01.08: 59.5 over a whole match, 60.0 in most 5-second stretches up to 3,500 draws |
| Pokémon Stadium 2 | 59–60 fps | measured at v00.98 |
| Yoshi's Story, Lylat Cruise, Big Battlefield | 59 fps | measured at v00.87 |
| Kalos Pokémon League | 59 fps | measured at v00.84 |
| Town and City | 58 fps | measured at v00.84, before the later speed-ups |
| Every other stage | not measured yet | |

For comparison: the same Final Destination test averaged 51.5 fps at v00.94 (21 of 25 seconds below 58), 58.8 at
v01.06 and 59.5 at v01.08. Before the threaded renderer (v00.70), a 2v2 on Fountain of Dreams ran at 38–52 fps.

**What is left.** A frame of a busy 2v2 match has 3,200–3,800 draw calls, and three threads are then close to
full: the game's own main thread (about 85% of a frame at 3,100 draws), the thread that turns its GPU commands
into Direct3D calls (about 3.6 µs a draw) and the one that makes those calls (about 3.2 µs a draw). What still
drops frames at v01.08:
- the first minute of a match: stalls of 40–110 ms while effects are used for the first time;
- frames above about 3,500 draws, where the renderer needs more than 16.7 ms;
- a burst of texture-pool uploads (about 400 MB in one second) once or twice a match, a 50 ms stall.

Ideas not tried yet: a fourth pipeline thread for texture and constant-buffer binding, cheaper vertex shaders on
the GPU, and finding what the game's main thread waits for under the renderer's lock (about 1 ms a frame).

**Status (December 2026): development is active.** Next: the remaining frame-rate work above, and a rebase of the
port onto OpenSmash-Ultimate v0.5.9 (game 13.0.5) so that online play in the OpenSmash lobbies works on the console.
The rebase compiles and links; it has not run on a console yet. Issues and pull requests are welcome.

## What was done

**Memory (the crashes).** v00.26 crashed at match start after a dozen different fighters had been played.
- Fighter code modules are released when the game unloads them and mapped again at the same address on reload
  (v00.47–48); they run from flexible memory with a reserve kept free (v00.85–87).
- Heap sizes rebalanced (main host heap 128 MiB, first overflow heap 256 MiB), direct memory returned to the
  system when freed.
- Every shader of the game made while the game boots, without running out of memory: DXVK keeps less per shader
  (inline lists 32 → 4 and 8), its intermediate code is released once a shader library exists, RADV keeps no CPU
  copy of shader code or debug strings, mutexes are pooled (v00.34).
- Texture memory released earlier when direct memory runs low (`SSBU_TEX_LOW_MB`).

**The renderer (the frame rate).**
- GPU commands are decoded on one thread and applied on a second (v00.60), and the Direct3D calls are made by a
  third through a queue (`ctxq`, v00.75–81), which also uploads vertex streams, cold constant buffers and per-draw
  parameters (`vdraw`, v00.83–84).
- Vertex pools copied by two worker threads (v00.49); index buffers kept on the GPU and checked once a frame
  (v00.59); a per-page "written since" table instead of a scan (v00.58).
- Draw state reused while no state register changes (v00.64–65); writes that set a register to the value it
  already has are dropped by the decoder (v00.67, about half of all writes).
- Texture look-ups remembered within a frame (v00.54); resident buffers found through a per-64 KiB index
  (v00.97); per-draw parameters cleared, compared and written only as far as the shaders read them (v00.97),
  and built in place in the queue (v01.02–03).
- Partly resident storage buffers upload only their gaps (v01.04).
- Less bookkeeping per draw (v01.07): the clock is read for one draw in several instead of twice for each, a
  constant buffer's address is translated once and remembered until the GPU's address table changes, and texture
  slots are compared only as far as they are used. About 10% off the drawing thread at 3,200 draws.

**Frame pacing (v01.08).** A frame that missed the 60 Hz tick by a millisecond was shown, and the game told to
go on, a whole tick later: with the game's own time or the renderer's just over 16.7 ms, every few frames one
took 33 ms. Now a late frame is shown when it arrives (`late_pickup`). In one match, switching it on and off
every 5 seconds at 3,000–3,600 draws: 56.5 fps and 14–24 frames of 33 ms per 5 seconds without it, 59.6 fps and
1–3 with it.
- The game's vertex-fetch code in translated shaders takes a fast path for aligned vertex streams (v00.96): the
  heaviest vertex program went from 6.5 ms to 2.1 ms of GPU time a frame.

**Picture.** A busy frame was sometimes shown half drawn (black bottom, doubled characters): the flip now waits
for the frame's last draw (`patches/mesa-ps4pro.patch`).

**Start-up.** The shader pack file is laid out in the order the game reads it (54% of the boot's compiler-thread
time was hard-disk seeks); the shaders you have used are prepared before the menus
(`SSBU_SHADER_PREWARM_MAX=12000`).

**Tools.** `/data/SSBU/knobs.txt` flips features while the game runs, for A/B tests within one match
(`pace_ab=1` tries the four `early_vsync` / `late_pickup` pairs in turn, 5 seconds each); a `frame times` line in
`[stats]` counts every frame of the last 5 seconds over 18, 25 and 40 ms; uploading
any file as `/data/SSBU/profile_now` starts a 10-second profile; `gpu_d3d11.c` is built with line tables so
profiles name source lines; `[stats]` lines in `ssbu.log` give frames per second, draws and per-thread time each
second; `[clock] cpu` reports the CPU clock (about 2,070–2,090 MHz with Boost Mode, about 1,600 without).

## What did not work

- **Lower resolution.** A 2v2 match runs no faster at 810p or 540p: the cost is per draw call, not per pixel.
- **Pinning the render thread to one core** hung the boot.
- **Asking the system for more flexible memory** (`flexibleMemorySize`): the app dies at launch.
- **A per-stage texture-binding memo** and **a cross-slot upload cache**: no gain, removed.
- **Telling the game about a refresh before its last frame has been drawn** (`early_vsync`, v01.08), so that it
  works on the next frame while the renderer finishes: no gain, measured against the other settings in one
  match (the game's own frame takes longer while the renderer is busy). Off by default, kept as a knob.
- **Clearing only part of the per-draw parameters** (v00.99): leftover bytes cost 90 MiB of heap and caused
  hitches. Reverted.
- **Compiling shaders on the console after a shader-translator change**: the heap grows until the game freezes.
  The shader pack must always be rebuilt on the PC (the builder does it).

## Good to know

- The package is a standard PS4 title, not a "Pro enhanced" one: the driver describes the base PS4's GPU. Boost
  Mode is what raises the CPU clock, and the CPU is what this game needs.
- A base or slim PS4 runs the same package, slower. It has not been measured with this fork.
- `builder/console/env.txt` and `knobs.txt` hold the settings every number above was measured with.
