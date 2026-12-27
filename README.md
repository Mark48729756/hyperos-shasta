<a href="https://mark48729756.github.io/hyperos-shasta/"><img src=".github/images/hero.webp" width="100%" alt="HyperOS. A free desktop system for your computer. Beautiful and calm."></a>

<p align="center">
  <a href="https://drive.google.com/uc?export=download&id=1tKkwha1TL2-ln19L-9P_SO3z8x9GR6v6"><img src=".github/images/download.webp" height="44" alt="Download 1.0 beta"></a>&nbsp;
  <a href="https://mark48729756.github.io/hyperos-shasta/"><img src=".github/images/website.webp" height="44" alt="Website"></a>
</p>

<p align="center">
  Based on Ubuntu 26.04 and KDE Plasma 6.6. Speaks English, Russian, Ukrainian and Kazakh.<br>
  <a href="#install">Install</a> · <a href="#source-code">Source code</a> · <a href="https://github.com/Mark48729756/hyperos-shasta/issues">Report a problem</a>
</p>

<img src=".github/images/apps.webp" width="100%" alt="The apps are already here: photos, music, notes, documents and a store with over two thousand more">

<p align="center">
  <img src=".github/images/lock.webp" width="49%" alt="Lock screen with a clock behind the hills">
  <img src=".github/images/dock.webp" width="49%" alt="A Dock made of glass">
</p>

<p align="center">
  <img src=".github/images/icons.webp" width="49%" alt="Icons in your color: original, dark, tinted or clear">
  <img src=".github/images/walls.webp" width="49%" alt="Five wallpapers">
</p>

<p align="center">
  <img src=".github/images/notes.webp" width="32%" alt="Notes in plain text">
  <img src=".github/images/archives.webp" width="32%" alt="Archives open like folders">
  <img src=".github/images/exe.webp" width="32%" alt="Many Windows programs start through Proton">
</p>

HyperOS 1.0 “Shasta” is the first open beta. Many `.exe` files start through Proton, but games with strict anti-cheat usually do not work. Sign-in with a webcam, HyperID, is optional.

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
