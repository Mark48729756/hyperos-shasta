# HyperOS

A free desktop system for your computer, based on Ubuntu 26.04 and KDE Plasma 6.6.

**[Website](https://mark48729756.github.io/hyperos-shasta/)** · [Download](https://drive.google.com/uc?export=download&id=1tKkwha1TL2-ln19L-9P_SO3z8x9GR6v6) · [Install](#install) · [Source code](#source-code) · [Report a problem](https://github.com/Mark48729756/hyperos-shasta/issues)

![HyperOS desktop with the Notes app open](docs/images/notes.webp)

HyperOS 1.0 “Shasta” is the first open beta.

## What is inside

- **Glass.** The dock, menus and windows bend and blur what is behind them. The amount of glass can be changed in Settings.
- **Lock screen with depth.** The clock stands behind the hills of the wallpaper. Six clock faces are included.
- **Its own apps.** Files, Notes, Photos, Music, Video, Viewer, HyperWord, Store, Backups, Task Manager and Settings share one look.
- **Windows programs.** Many `.exe` files start through Proton. Games with strict anti-cheat usually do not work.
- **HyperID.** Optional sign-in with a webcam.
- **Four languages.** English, Russian, Ukrainian and Kazakh.

| | |
| --- | --- |
| ![Lock screen](docs/images/lock.webp) | ![All apps](docs/images/apps.webp) |

## Install

**[Download HyperOS-1.0-beta.iso](https://drive.google.com/uc?export=download&id=1tKkwha1TL2-ln19L-9P_SO3z8x9GR6v6)** (5.2 GB, Google Drive)

```text
SHA-256  c0c3896b1475f798ccaddd77ec19a03bbbaed1d086f083f2101aca1d94d410f5
```

1. Download the ISO. Google Drive warns that it cannot scan a file this large; choose **Download anyway**.
2. Write it to a USB stick of 8 GB or more with Rufus or balenaEtcher. Everything on the stick is erased.
3. Start the computer from the stick. You can try the system without installing it.
4. Press **Install** and choose a disk. The chosen disk is erased completely, so back up first.

| | |
| --- | --- |
| Processor | 64-bit Intel or AMD |
| Memory | 4 GB, 8 GB recommended |
| Disk | 25 GB |

This is a beta: do not install it on a computer that holds the only copy of important files.

## Source code

This repository is the home of HyperOS and holds its open source parts. It is not the full source of the system.

| Folder | Contents |
| --- | --- |
| [`effects`](effects) | The window effects: glass, genie and rounded corners |
| [`sources`](sources) | Every package in the image, with its version and where to get its source |
| [`docs`](docs) | The website |
| [`LICENSES`](LICENSES) | License texts |

[THIRD_PARTY.md](THIRD_PARTY.md) lists the open source software HyperOS is built from.

## License

`effects/glass` and `effects/genie` are licensed under GPL-2.0-or-later, `effects/rounded-corners` under GPL-3.0. Other components keep their own licenses, see [THIRD_PARTY.md](THIRD_PARTY.md).

HyperOS Shasta is an independent project by Embededly Inc. It is not affiliated with Xiaomi, Microsoft, Canonical or KDE; names belong to their owners.
