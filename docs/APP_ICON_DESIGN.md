# App icon design

The Neon Tower icon ("Perfect drop"): a tower of three neon blocks that
narrows as it climbs, and the next block about to land on it.

![Concepts](../assets/branding/icon/concepts/preview.png)

## Why this one

Concept A was chosen by the owner on 2026-12-25 from three:

| Concept | Idea | Result |
|---|---|---|
| **A: Perfect drop** | The tower and the falling block | **Selected**: shows the game at a glance, and stays a clear tower at 29 px and in gray |
| B: Letter N | An N made of two towers and a beam | Bold, but doesn't say what the game is |
| C: Endless climb | The tower from above, each floor turned | Unusual, but abstract, and its detail is lost at small sizes |

The blocks look like the game's own (`stack_painter.dart`): rounded, lit from
the top, with a soft glow. The falling block is off-center because the game is
about dropping it at the right moment. There is no text.

## Palette

The main block colors are those of `lib/shared/theme/neon_colors.dart`.

| Role | Hex (highlight / main / shadow) |
|---|---|
| Falling block, lime | `#E2FFA3` / `#B6FF3B` / `#6DB012` |
| Top block, cyan | `#7DF8FF` / `#00F0FF` / `#0090C8` |
| Middle block, magenta | `#FF8AE8` / `#FF2BD6` / `#A3128F` |
| Base block, violet | `#BFA4FF` / `#8A5CFF` / `#4A2BB0` |
| Background, top / bottom | `#24124F` / `#07060F` |
| Halo behind the tower | `#5B2BFF` |

## Origin

Original drawing made for this app with Claude Code, from simple geometry and
no outside material. This covers every image in `assets/branding/icon/`,
`assets/branding/icon/concepts/` and `assets/branding/icon/export/`.

Other stacking games may use a similar image. To do before release: compare the
icon with the App Store results for "stack" and "tower". ☐

## Files

`assets/branding/icon/app_icon.svg` is the only file to edit: 1024 × 1024, a
full square (iOS rounds the corners). Keep its two groups, `background` and
`symbol`.

| Generated file | Use |
|---|---|
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png` | Every size in `Contents.json`, without transparency. The 1024 px one is also the App Store icon |
| `assets/branding/icon/export/app_store_1024.png` | Copy of the App Store icon, for review |
| `assets/branding/icon/export/logo_transparent_1024.png` | The tower alone, for the website and the support page |

To regenerate them after a change, with the `mobile-dev-skills` repository
next to this one:

```bash
python3 ../mobile-dev-skills/skills/prepare-app-store/scripts/make_icon.py export
```

It needs librsvg (`brew install librsvg`) and Pillow. Commit the SVG and the
generated files together. `assets/branding/` is not listed in `pubspec.yaml`,
so it doesn't make the app bigger.

The launch screen has not been changed.
