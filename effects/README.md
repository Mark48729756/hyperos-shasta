# KWin effects

| Effect | What it does |
| --- | --- |
| [`glass`](glass) | Glass for the dock, menus and windows. Captures what is behind a surface, blurs it and refracts it at the edges. |
| [`genie`](genie) | Minimizes a window into its dock icon. Derived from KWin's Magic Lamp. |
| [`rounded-corners`](rounded-corners) | [KDE-Rounded-Corners](https://github.com/matinlotfali/KDE-Rounded-Corners) 0.7.2, as shipped in the image. |

## Building

Run the commands from the root of the repository.

The effects are built against KWin 6.6 and use its internal headers, so they have to be rebuilt for every KWin release.

```sh
sudo apt install build-essential cmake extra-cmake-modules kwin-dev qt6-base-dev qt6-base-private-dev \
                 libkf6config-dev libkf6coreaddons-dev libepoxy-dev

cmake -S effects/glass -B build/glass -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build/glass
sudo cmake --install build/glass
```

The same commands work for `effects/genie`. Restart the session afterwards.

## Glass

A client describes its glass surface in `$XDG_RUNTIME_DIR/hyperos-glass-<name>.json`:

```json
{ "x": 12, "y": 8, "w": 640, "h": 96, "r": 28, "o": 1.0 }
```

Position and size are logical pixels inside the window, `r` is the corner radius and `o` the opacity. The names the effect accepts are listed in `glassKey()`.

Options are read from `kwinrc`, group `Effect-hyperdockglass`:

| Key | Default | |
| --- | --- | --- |
| `Quality` | 2 | 2 refraction and blur, 1 blur only, 0 opaque |
| `Density` | 0.5 | 0 clear, 1 almost solid |
| `BlurPx` | 6 | blur radius |
| `Strength`, `Bevel` | 18, 22 | refraction depth and width of the rim, px |
| `Dispersion` | 0.05 | colour separation at the rim |

## Genie

The dock publishes its icon positions in `kwinrc`, group `Effect-hypergenie`, key `icons`, as `id|exec|x|y|w|h` records separated by `~`. Windows without an icon minimize towards the centre of the dock.

## License

`effects/glass` and `effects/genie` are licensed under GPL-2.0-or-later, `effects/rounded-corners` under GPL-3.0. The texts are in [LICENSES](../LICENSES).
