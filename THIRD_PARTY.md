# Open source software in HyperOS 1.0 beta

HyperOS is assembled from packages of Ubuntu 26.04 and the components below.

## Packages from Ubuntu

[`sources/packages.tsv`](sources/packages.tsv) lists every package in the image with its version and the source package it was built from. The packages are not modified. Their license texts are installed in `/usr/share/doc/<package>/copyright`.

To get the source of a package in HyperOS or Ubuntu 26.04:

```sh
apt-get source <source>=<source_version>
```

or open `https://launchpad.net/ubuntu/+source/<source>/<source_version>`, where Launchpad keeps published versions.

## Qt

HyperOS uses Qt 6.10 under the GNU LGPL, version 3. Some modules, among them Qt Shader Tools and Qt Virtual Keyboard, are available under the GNU GPL only. The libraries come from Ubuntu, are linked dynamically and can be replaced. Qt itself is not modified; its source packages are listed under `qt6-*` in the package list.

PyQt6 by Riverbank Computing is used under the GNU GPL, version 3. The HyperOS programs written with it are published in [system/usr/share/hyperos](system/usr/share/hyperos) under the same license.

## Other components

| Component | License | Source |
| --- | --- | --- |
| HyperOS glass effect | GPL-2.0-or-later | [effects/glass](effects/glass) |
| HyperOS genie effect, based on KWin Magic Lamp | GPL-2.0-or-later | [effects/genie](effects/genie) |
| KDE-Rounded-Corners 0.7.2 | GPL-3.0 | [effects/rounded-corners](effects/rounded-corners) |
| GE-Proton 11-19 | several, see its `LICENSE` | https://github.com/GloriousEggroll/proton-ge-custom/releases/tag/GE-Proton11-19 |
| MediaPipe and its models | Apache-2.0 | https://github.com/google-ai-edge/mediapipe |
| OpenCV | Apache-2.0 | https://github.com/opencv/opencv |
| SFace model (`faceid/models/face_recognition_sface_2021dec.onnx`, too large for this repository) | Apache-2.0 | https://github.com/opencv/opencv_zoo/tree/main/models/face_recognition_sface |
| Face landmark model (`faceid/models/face_landmarker.task`, not in this repository) | Apache-2.0 | https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker |
| People segmentation model (`lockscreen/models/people.tflite`) | Apache-2.0 | https://ai.google.dev/edge/mediapipe/solutions/vision/image_segmenter |
| Framework7 Icons | MIT | https://github.com/framework7io/framework7-icons |
| Inter | OFL-1.1 | https://github.com/rsms/inter |
| Clock digits, cut from Nunito, Orbitron, Monoton and Fraunces | OFL-1.1 | https://github.com/google/fonts |

## Questions

If the source of a component is missing or hard to find, please open an issue in this repository.
