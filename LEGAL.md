# Legal notice and disclaimer

[← README](README.md)

Read this before you use the project. It is a plain statement of what the project is and is not, not legal advice.

## No affiliation

This is an unofficial, non-commercial, fan-made project. It is **not affiliated with, endorsed by, sponsored by or
approved by** Nintendo, Sony Interactive Entertainment, HAL Laboratory, Sora Ltd., BANDAI NAMCO Studios or any
other rights holder. *Super Smash Bros.*, *Nintendo Switch*, *PlayStation*, *PS4*, *DualShock* and every other name
and mark used here belong to their owners and are used only to say what the software works with.

## Nothing copyrighted is included

This repository contains **only** original source code, build scripts and patches against open-source projects.
It contains, and will never contain:

- no game: no ROM, `.nsp`, `.xci`, game code, recompiled game code, assets, music, movies, fonts or shaders;
- no encryption keys (`prod.keys`, `title.keys`) and no console firmware;
- no pre-built package (`.pkg`), no save data;
- no jailbreak, exploit or other means of running unsigned code on a console.

**No ROM, key, firmware or built package is provided, and none will be.** Do not ask for them, link to them or
attach them in issues, pull requests or discussions: such posts are removed.

## You must use your own copy

To use this project you need a copy of *Super Smash Bros. Ultimate* that you bought, dumped **by you, from your
own Nintendo Switch**, together with that console's keys and firmware. Downloading a game you do not own, or keys
and firmware from the internet, is piracy. This project does not support it and its authors do not condone it.

## What you build is yours alone

The builder turns your dump into a PS4 package, a data folder and shader caches. All of them contain code and
data from Nintendo's game. They are for **personal use on your own console only**. Do not upload, share, sell or
otherwise distribute them, in whole or in part.

## Your console, your responsibility

The software runs only on a PlayStation 4 that can already run homebrew. Modifying a console can void its warranty,
break the terms of service of its platform and get an account or console banned from online services. Whether you
may copy a game you own to another device, or work around technical protection measures to do so, **depends on the
law where you live**. You alone are responsible for making sure your use of this project is lawful there.

## No warranty

The software is provided "as is", without warranty of any kind, express or implied, including but not limited to
merchantability, fitness for a particular purpose and non-infringement. The authors and contributors are not
liable for any claim, damage or loss: to your console, your data, your accounts or anything else. You use it
entirely at your own risk. This is an early, experimental release.

## Licences

- This project's own code (`port/`, `ps4/`, `scripts/`, `toolchain/`, `tools/`, `builder/`): MIT, see
  [LICENSE](LICENSE).
- `patches/windowsmash-ps4.patch` changes [WindowSmash](https://github.com/OpenSmash-Ultimate/WindowSmash), which
  its authors license under the GNU GPL 3.0; as a work based on it, the patch is offered under the same licence.
- `patches/dxvk-ps4.patch` changes DXVK (zlib licence); `patches/mesa-*.patch` change Mesa (MIT).
- Every other component keeps its own licence: [CREDITS.md](CREDITS.md).

None of these licences grants any right to Nintendo's game.

## Rights holders

If you hold rights in something you believe this repository uses improperly, open an issue or contact the
repository owner through GitHub. It will be looked at promptly.
