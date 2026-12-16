# Bundled fonts — provenance

MORI bundles two font families under `assets/fonts/`. This file records where
each file came from so the binaries can be re-verified against upstream.

## Geist and Geist Mono (v1.10.0)

- **Upstream:** <https://github.com/vercel/geist-font>
- **Release:** `v1.10.0` ("Geist v1.10.0")
- **Archive:** <https://github.com/vercel/geist-font/releases/download/v1.10.0/geist-font-v1.10.0.zip>
- **Retrieved:** 2026-12-13
- **License:** SIL Open Font License 1.1 — see [`OFL.txt`](OFL.txt) in this
  directory. The bundled `OFL.txt` is byte-identical to upstream
  `raw.githubusercontent.com/vercel/geist-font/main/OFL.txt`; `.gitattributes`
  pins it to LF so the SHA-256 below is identical on every checkout.

SHA-256 of each bundled file (recomputed 2026-12-14):

| File | SHA-256 |
|---|---|
| `Geist-Regular.ttf` | `bcfc822b25d278866568521de92385dc99b40bd2c3e99db954683d54bf600e70` |
| `Geist-Medium.ttf` | `a611cc6c46d5d4276a0a48eaa74515770ef05370ed532110a3e555e1840fdc05` |
| `Geist-SemiBold.ttf` | `a79334bea16e53922ead1025dc56417df7a01870f07727189f85c57a7ecd8fd1` |
| `Geist-Bold.ttf` | `f911b9088a14bbc90214a8c0c69fed11320f6976fb9445a90029b2196879b2f8` |
| `GeistMono-Regular.ttf` | `73abdbd4a4ec5fbe687fe01a6dd4e6113d8586cf70fa8b1649c954241db5a880` |
| `GeistMono-Medium.ttf` | `dabddae108229b0e8e7602d27039bd86dd44ac051f920d76d71143399562e3b0` |
| `OFL.txt` | `021caa749f89fecd7c2e40a50499de29e84d2bc19251659b47d499c2fbfffc17` |

Declared in `pubspec.yaml` as the `Geist` (400/500/600/700) and `Geist Mono`
(400/500) families. Windows fallback stack: Segoe UI / Cascadia Mono.

## Phosphor (vendored icons)

Vendored because `phosphor_flutter` subclasses `IconData`, which Flutter 3.50
made a `final class`, so the package no longer compiles (see
`lib/shared/icons/mori_icons.dart`).

| File | SHA-256 |
|---|---|
| `Phosphor-Regular.ttf` | `06b91e022b7ee899a63efced879392a74f0bacbda54e4467e9f663220d173a10` |
| `Phosphor-Fill.ttf` | `a53f5d2630cab5e3b7536ecb9d69d71519a2190298c22b1f8d770dd37bc2940a` |
| `PHOSPHOR-LICENSE.txt` | `81bb1bfd8e3730c19a3895ff4a82839980933504725960c52b1c207b29398f07` |

License: MIT — see [`PHOSPHOR-LICENSE.txt`](PHOSPHOR-LICENSE.txt).
