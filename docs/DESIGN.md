# MORI — Design System

> **Warm minimalism + Apple interaction grammar.**
> Status: v0.1 · Direction locked December 2026

This document is normative. Components are built from these tokens, not the other way
around. If a screen needs a value that isn't here, add the token here first, then use it.

---

## 1. Direction

MORI is a **reading application for a desktop**, not a website in a window and not a
Mac app in costume.

The feel we are aiming for:

- **Calm.** One accent, generous whitespace, no competing chrome.
- **Crafted.** Continuous corners, interruptible motion, real focus states.
- **Warm.** Paper-tinted surfaces. Forest ink rather than pure black.
- **Native.** Mica translucency and Windows caption buttons — not traffic lights.

What we take from macOS/iOS is **grammar, not skin**: continuous-curvature corners,
spring-based motion, restrained depth, and a single accent colour. What we keep is
MORI's own warm palette and Geist typography.

### Explicitly avoided

- Anime/manga decorative imagery in chrome.
- Gradients on interactive surfaces.
- Shadows heavier than `elevation.2`.
- Traffic-light window controls. We use Windows caption buttons.
- Pure black, pure white, or pure grey. Every neutral is warm-tinted.
- Bundling SF Pro — **legally prohibited outside Apple platforms**. We use Geist.

---

## Visual language v2 (0.8.0)

A macOS-inspired *restyle* of the existing screens — structure and interaction
grammar borrowed, identity kept. Presentation and copy only: no behaviour
changes, no new packages, and the moss-green palette, warm neutrals, Geist
type and Phosphor icons are unchanged. Where this section and an earlier
section disagree, this section wins from 0.8.0 on.

**Principles.** Calmer density; large bold page titles; segmented controls
instead of tab rows; squircle (superellipse) corners everywhere; soft layered
elevation; sheets instead of centred dialogs; quiet icons. Windows conventions
stay Windows: window controls top-right, `Ctrl` shortcuts, right-click menus.
(0.8.1: the sidebar and top strip are opaque — see the shell bullet below.)

**Tokens.**

| Group | Token | Value |
|---|---|---|
| Radius | `control` / `card` / `cover` / `sheet` / `menu` / `pill` | 8 / 14 / 11 / 16 / 10 / full |
| Elevation | `e0` / `e1` / `e2` / `sheet` | none / layered soft / stronger soft / card shadow + deepest layer |
| Spacing | `pageSide` / `pageHeaderHeight` / `sectionGap` | 28 / 52 (minimum) / 20 |
| Type | `pageTitle` | 26 / 700, tracking −0.02em |
| Type | `sectionLabel` | 11 / 600 uppercase, tracking +0.08em |
| Type | `body` / `caption` | 13–14 / 400 normal tracking; caption floor stays 12 |

Positive letter-spacing survives in exactly two places: the MORI wordmark and
`sectionLabel`. Body and caption text carry normal (zero) tracking. In dark
theme elevation is a 1px top highlight plus a token border instead of a heavy
shadow. `MoriShape` is a real continuous-corner shape: it wraps Flutter's
built-in `RoundedSuperellipseBorder`, so covers, cards, buttons, fields and
sheets all clip and stroke on the superellipse, including the focus ring.

**Components** (each implements the eight states of §8, is keyboard reachable,
and carries tooltips/semantics where it is icon-bearing):

- `MoriPageHeader` / `MoriPage` — the one header: title left edge = content
  left edge (`pageSide`) on every screen, search/sort/actions trailing right.
- `MoriSegmentedControl<T>` — pill track, raised selected thumb, one tab stop
  for the whole control; ←/→ move selection (skipping disabled, wrapping),
  Home/End jump; radio-group semantics with optional counts.
- `MoriSearchField` — 32 high, filled sunken tint, no border, magnifier,
  clear button while non-empty, Esc clears, `Ctrl+F` owned by the screen.
- `showMoriSheet<T>` — centred near the top, 400–460 wide, radius 16, scrim;
  focus trapped inside, restored on close, Esc when dismissible, result
  returned to the caller; fade + 8px slide ≤200ms, no animation at all under
  reduced motion. Confirmations and the Sources dialog are sheets now.
- `MoriButton` — tones `primary` / `secondary` / `ghost` / `destructive`
  (plus the legacy outline `danger`), sizes 32 and 40, loading state.
- `MoriSurface` / `MoriCard`, restyled `MoriEmptyState`, and the shell:
  sidebar runs from the top of the window with the wordmark inside it; the
  window controls overlay a 40px strip at the top right of the content.
  Since 0.8.1 the strip, the sidebar and the page background are the **same
  opaque `surface` token in both themes** — translucency over Mica showed a
  cool-grey seam against the warm page in the light theme. Mica capability
  is still detected at startup in `bootstrap()`, but it no longer changes
  any Flutter colour in this version.
- Page gutter (0.8.1): the painted left edge of the page title, section
  labels, the first Continue card surface, the segmented track and the
  first cover all sit on the same 28px gutter. `MoriFocusRing` keeps its
  reserved 4px padding (keyboard focus never shifts layout and the ring is
  never removed); flush-left surfaces compensate visually with
  `MoriFocusRing.shiftLeft`, so a focused ring may extend into the gutter.
- Continue Reading row (0.8.1): when the row overflows, a ~32px fade to the
  page colour hints at more content on the right (absent when the row
  fits); the mouse wheel scrolls the row sideways, and keyboard focus
  scrolls the focused card fully into view.

**Windows vs macOS.**

| Borrowed from macOS | Kept Windows/MORI |
|---|---|
| Calm spacing, big bold titles, segmented controls | Moss-green accent, warm paper neutrals |
| Superellipse corners, soft layered shadows | Windows caption buttons (minimise/maximise/restore/close), never traffic lights |
| Sheets over dialogs | Controls top-right, `Ctrl` shortcuts, right-click menus |
| Quiet glyphs, restrained motion | Geist/Geist Mono type, Phosphor icons |

A blue accent, SF Pro, SF Symbols and any Apple branding/colours are
deliberately absent. Both themes keep WCAG AA: every text pair ≥4.5:1 and the
focus-ring boundary ≥3:1, locked by `contrast_test.dart`; the sidebar force-
collapse below 1200px and the 1100px/150% fit are unchanged. Debug builds may
pin the starting theme with `--dart-define=MORI_THEME=light|dark|system`, and
choose caption-glyph rendering with
`--dart-define=MORI_DEBUG_CAPTION=painted|none|segoe` (0.8.1; `painted` is the
default and release builds always paint).

**Fonts and icons.** Geist and Geist Mono are bundled under `assets/fonts/`
from the official Vercel release v1.10.0 under the SIL Open Font License 1.1
(`OFL.txt` ships beside them; Windows fallback is Segoe UI / Cascadia Mono).
Full provenance — archive URL, release, retrieval date and per-file SHA-256 —
is recorded in `assets/fonts/README.md` (0.8.1). Icons remain the vendored
Phosphor set (MIT) — no SF Symbols.

---

## 2. Colour

Every neutral is warm. There is exactly **one** accent hue (sage/terracotta family);
everything else is neutral or semantic.

### Measured contrast (WCAG 2.1, against their intended surface)

Ratios below are computed, not estimated. **Do not ship a text colour under 4.5:1.**

| Token | Hex | Surface | Ratio | Use |
|---|---|---|---|---|
| `Ink` | `#343A32` | Paper | **10.1:1** | Primary text |
| `Sage Ink` | `#606C55` | Paper | **4.73:1** | Secondary text, accent text |
| `Sage` | `#68745C` | Paper | 4.29:1 | ⚠ Decorative only — not text |
| `Terracotta Ink` | `#8F5A42` | Paper | **4.90:1** | Destructive text, error text |
| `Terracotta` | `#B77D62` | Paper | 2.97:1 | ⚠ Fills/icons only — not text |
| `Stone` | `#C8BDAA` | Paper | 1.61:1 | ⚠ Borders, dividers only |
| `Warm Text` | `#EAE5DA` | Deep Moss | **12.4:1** | Primary text (dark) |
| `Muted Text` | `#B7B6A9` | Deep Moss | **7.60:1** | Secondary text (dark) |
| `Dark Accent` | `#A4AF8E` | Deep Moss | **6.73:1** | Accent text (dark) |

> Two original tokens failed AA and were **re-pointed, not removed**: `Sage` and
> `Terracotta` remain for fills, icons, and 2px+ accents. Their text-safe counterparts
> are `Sage Ink` and `Terracotta Ink`.

### 2.1 Semantic tokens — light

| Role | Value | Notes |
|---|---|---|
| `surface` | `#F3EEE5` | Paper. App background |
| `surface.raised` | `#FAF8F3` | Cards, popovers |
| `surface.sunken` | `#E7DFD2` | Linen. Inputs, wells |
| `surface.hover` | `#EDE7DB` | Derived |
| `surface.selected` | `#E2DCCD` | Derived |
| `on.surface` | `#343A32` | Ink |
| `on.surface.muted` | `#606C55` | Sage Ink |
| `on.surface.subtle` | `#8A8272` | Derived; captions ≥12px only |
| `accent` | `#606C55` | Sage Ink |
| `accent.on` | `#FAF8F3` | Text on accent fills |
| `accent.subtle` | `#DCE1D2` | Tinted chip/row background |
| `border` | `#D8CFBF` | Derived from Stone, darkened for 1px legibility |
| `border.strong` | `#C8BDAA` | Stone |
| `focus.ring` | `#3D6B4F` | Verifies ≥3:1 vs Paper for non-text |
| `danger` | `#8F5A42` | Terracotta Ink |
| `danger.on` | `#FAF8F3` | |

### 2.2 Semantic tokens — dark

| Role | Value |
|---|---|
| `surface` | `#22251F` (Deep Moss) |
| `surface.raised` | `#2D3129` (Dark Surface) |
| `surface.sunken` | `#1C1F1A` |
| `surface.hover` | `#363B32` (Elevated) |
| `surface.selected` | `#3C4238` |
| `on.surface` | `#EAE5DA` (Warm Text) |
| `on.surface.muted` | `#B7B6A9` (Muted Text) |
| `accent` | `#A4AF8E` (Dark Accent) |
| `accent.on` | `#22251F` |
| `border` | `#454A40` (Dark Border) |
| `border.strong` | `#565C50` |
| `focus.ring` | `#A4AF8E` |
| `danger` | `#D08F74` (lightened for dark surface — verify ≥4.5:1 before use) |

**Rule:** understand tokens by role, never by paint name. `accent`, `on.surface.muted`,
`border` — these survive a redesign. `Sage` and `Linen` do not appear in widget code.

---

## 3. Geometry

### 3.1 Continuous corners

**All rounded surfaces use continuous (superellipse) curvature, not circular arcs.**
This is the single largest contributor to the "crafted" feel and Flutter's
`BorderRadius` does not do it.

- Implemented by `MoriShape`, a `ShapeBorder` wrapping Flutter's built-in
  `RoundedSuperellipseBorder` (the pinned SDK provides it, so nothing is
  vendored).
- Never use raw `BorderRadius.circular()` in feature code. Use `MoriShape.r(n)`.

### 3.2 Radius scale

| Token | Value | Applied to |
|---|---|---|
| `radius.xs` | 6 | Badges, progress pills, chapter rows |
| `radius.sm` | 8 | Inputs, small buttons |
| `radius.md` | 10 | Buttons, chips, menu items |
| `radius.lg` | 12 | Cards, cover thumbnails |
| `radius.xl` | 16 | Dialogs, panels, command palette |
| `radius.xxl` | 22 | Sheets, reader overlays |
| `radius.full` | 999 | Avatars, icon buttons |

Corner ≠ button height. A 32px control uses `radius.sm`/`md`, never a pill.

### 3.3 Spacing

Base **4px**. Allowed steps: `4 8 12 16 20 24 32 40 48 64`.
Numbers outside this set are a bug.

### 3.4 Window and layout

| Element | Spec |
|---|---|
| Design target | 1440 × 900 |
| Minimum | 1100 × 680 |
| Title bar | 40px strip overlaid at the top right of the content (wordmark inside the sidebar; solid `surface` when Mica is unavailable) |
| Sidebar expanded | 240px |
| Sidebar collapsed | 68px |
| Content padding | 28px horizontal (`pageSide`) / 28px vertical |
| Grid gap | 20px |

**Minimum size is logical pixels**, so enforce it in `window_manager` and re-verify at
125% and 150% display scaling. At 150% the usable logical area is ~733 × 453, which
cannot hold a 240px sidebar plus content: the sidebar force-collapses below
**1200 logical px**.

---

## 4. Typography

Families: **Geist Sans** (UI), **Geist Mono** (chapter numbers, page counters, IDs).
Both SIL OFL 1.1 and bundled under `assets/fonts/` since 0.8.0 — never fetched
from a CDN at runtime. The Windows fallback stack is Segoe UI / Cascadia Mono.

| Role | Size | Weight | Line height | Letter spacing |
|---|---|---|---|---|
| Display | 32 | 600 | 38 | −0.4 |
| Page title | 26 | 700 | 32 | −0.52 (−0.02em, v2) |
| Section title | 18 | 600 | 24 | −0.2 |
| Card title | 15 | 550 | 20 | −0.1 |
| Body | 14 | 400 | 21 | 0 |
| Secondary | 13 | 400 | 19 | 0 |
| Caption | **12** | 500 | 16 | 0 (normal tracking since v2) |
| Mono meta | 12 | 500 | 16 | 0 |
| Reader overlay | 13 | 500 | 18 | 0 |

- **Caption floor is 12px.** 11px was specified originally; it is illegible at 100%
  Windows scaling and is rejected.
- Respect `MediaQuery.textScaler` everywhere. Never hardcode `TextStyle` without
  scaling support; test at 1.5×.
- Long-form reading uses the reader's own type ramp (§7), not this one.

---

## 5. Depth and translucency

### 5.1 Elevation

| Level | Shadow | Use |
|---|---|---|
| `elevation.0` | none | Content surfaces |
| `elevation.1` | `0 1 2 rgba(52,58,50,0.06)` | Cards on hover, sticky headers |
| `elevation.2` | `0 8 24 rgba(52,58,50,0.10)` | Popovers, menus, command palette |
| `elevation.3` | `0 16 48 rgba(52,58,50,0.16)` | Dialogs, sheets |

Nothing exceeds `elevation.3`. Dark theme halves the alpha and adds a 1px
`border`-coloured inset instead of relying on shadow.

### 5.2 Mica / Acrylic

Translucency is **chrome-only**. Content surfaces are always opaque — translucent
content destroys text contrast and is the most common "looks cheap" failure.

| Region | Treatment |
|---|---|
| Title bar | Mica (Win11 22621+), Acrylic (Win10 1809+), solid `surface` fallback |
| Sidebar | Mica + `surface` at 72% alpha |
| Command palette | Acrylic + `surface.raised` at 85% |
| Dialogs | **Opaque.** No blur. |
| Reader | Opaque, user-chosen background |

Implementation: `flutter_acrylic` + `window_manager`. Detect support at startup
(`WindowsVersion` build ≥ 22621) and degrade silently — never leave a blurred frame
rendering on an unsupported compositor.

**Windows 10 fallback is a solid colour, not a worse blur.** A bad acrylic is worse
than no acrylic.

---

## 6. Motion

Apple-feel motion is **spring-based, interruptible, and slightly slower than Fluent**.
The original 120ms-everywhere spec read as cheap on a 60fps desktop with budget to
spare. Revised:

| Context | Duration | Curve |
|---|---|---|
| Hover in/out | 100ms | `easeOut` |
| Press feedback | 90ms | `easeOut` |
| Control state change | 160ms | `Cubic(0.32, 0.72, 0, 1)` |
| Focus ring appear | 120ms | `easeOut` |
| Sidebar collapse/expand | 220ms | `Cubic(0.32, 0.72, 0, 1)` |
| Route transition | 240ms | `Cubic(0.22, 1, 0.36, 1)` |
| Dialog in | 260ms | `Cubic(0.22, 1, 0.36, 1)` |
| Dialog out | 180ms | `Cubic(0.4, 0, 1, 1)` |
| Reader controls | 180ms | `easeOut` |
| Toast/snackbar | 200ms in / 160ms out | `easeOut` |

Rules:

- **Exit is always faster than enter.** Asymmetry is what reads as "responsive".
- Interactive, gesture-driven motion uses a `SpringDescription`, not a `Curve` —
  a mid-gesture direction change must not restart the animation.
- Never animate `width`/`height` of text containers (causes reflow). Animate
  `Transform`, `Opacity`, and slivers.
- Every animation respects `MediaQuery.disableAnimations` / reduced motion.

---

## 7. Reader

The reader is a separate visual context: no sidebar, no app chrome.

| Property | Spec |
|---|---|
| Backgrounds | Paper, Deep Moss, pure black, pure white |
| Page gap (vertical) | 0 / 4 / 8 / 16px |
| Vertical reader | Continuous scroll, progressive image loading |
| Paged reader | 1 or 2 pages, LTR or RTL |
| Controls | Overlay, auto-hide after 2.5s idle, restore on mouse move |
| Page counter | Geist Mono, `elevation.0`, 60% opacity |
| Image max width | Constrain decode to `logicalWidth * devicePixelRatio` |

### Reader engineering constraints (design-visible)

These are stated here because they constrain layout:

- **Decode at display size.** A 1600×2400 page costs ~15MB decoded. Never decode
  full-resolution when the viewport is 900 logical px.
- **Eviction window** of `current ± 4` pages.
- **Known page dimensions.** Spread/double-page layout needs aspect ratios before
  paint, or pages will visibly re-pair. Store `width`/`height` per page.
- **Progress is `(chapter, pageIndex, fractionWithinPage)`.** Never store a pixel
  offset — it is meaningless after a window resize.
- RTL flips paged order only. Vertical RTL is out of scope.

---

## 8. Component states

Every interactive component defines **eight** states. Missing one is the most common
source of "unfinished" feel on desktop.

`default` · `hover` · `active` · `focus-visible` · `selected` · `disabled` ·
`loading` · `error`

### Focus

Keyboard-first is a product promise, so focus must be **loud**:

- `focus.ring`: 2px ring, 2px offset from bounds, `radius` following the parent shape.
- `focus-visible` only — do not show rings on mouse click.
- Rings never get clipped by `ClipRRect`; the offset is included in the hit box.
- Tab order follows visual order. Every custom-drawn control has a `FocusNode`.

### Pointer

- Hover targets: entire card interactive area, not just the title.
- Cursor: `click` on interactive, `grab`/`grabbing` on draggable, `default` elsewhere.
- **Right-click context menus are mandatory** on library cards, chapter rows, and
  history rows. A reusable `MoriContextMenu` is a Phase 2 deliverable.
- Multi-select: click, Ctrl+click (toggle), Shift+click (range). Bulk actions appear
  in a bottom action bar.

### Scrollbars

Custom-painted, overlay, 10px wide, thumb `border.strong` at 60% opacity,
visible while scrolling and fading to 0 after 1.2s. Default Material scrollbars are
rejected — they break the aesthetic and misbehave over slivers.

### Scroll physics

`BouncingScrollPhysics` app-wide (part of the chosen direction), centralised in
`MoriScrollPhysics` so it is a one-line change if Windows-native users object.

### Content states

Every collection surface must ship four states: `empty`, `loading` (skeleton, not
spinner), `error` (message + retry + "open logs"), `loaded`. Skeletons mirror final
layout so nothing jumps on load.

### Tooltips

Required on: all collapsed-sidebar icons, all icon-only buttons, all truncated titles.
Delay 400ms, `elevation.2`, `radius.sm`, 12px.

### Library screen (layout B)

The Library is the main browsing surface: a fixed header, a Continue Reading rail, a shelf
tab row, and one virtualised grid. Measurements below are targets from the mockup; where a
token in this document disagrees with a number here, **this document wins** and the code
uses the token.

- Page padding 24. Header row 44 high: `Library` (h1, 22/600) left; a 220×36 search field
  (radius 8, clear button when non-empty, `Esc` clears) and a 36-high sort button
  (`Sort: Recently read`) with three menu entries. `Ctrl+F` focuses search.
- Continue Reading: a horizontal rail of 260×98 cards (radius 10, 1px border, padding 10,
  gap 16), cover thumb 52×76 (radius 8), title truncated to one line, a meta line and a
  4px progress bar. Hidden when there is nothing to continue.
- Tabs: 40 high, 12 below the rail, 1px bottom border, gap 24, counts per shelf.
  Selected = primary text, 600, 2px accent underline. Left/Right move focus between tabs.
- Grid: 16 below the tabs, `SliverGrid.extent` with 120–140px cards, 18px gaps,
  120:170 cover, radius 8, one-line title with a full-title tooltip. Cover badges: unread
  pill (top-right, 22 high, accent background/dark text, `99+` above 99, hidden at 0),
  favourite star (top-left), and a 4px progress bar at the bottom edge (hidden with 0
  chapters). Missing cover = flat tint from `cover_color` (neutral when null) with a large
  faint first letter.
- The header stays fixed; everything below scrolls together in one `CustomScrollView`.
- States: loaded, empty (library / shelf / no search hits), loading (skeleton cover blocks
  and one skeleton continue card, no animation under reduced motion), and error (message +
  Try again, which invalidates the providers). Cards are focusable, hover/press/focus
  styled, and activate with Enter/Space; the context menu opens on right click or the
  Menu/Shift+F10 key, and destructive actions require a Cancel-focused confirmation.
- Search with a non-empty query replaces the tab view with ranked results across the whole
  library (ignoring tab and sort) under `N results for “x”`; clearing returns to the tab.
  Neither the tab nor the sort is persisted in 0.6.0.

### Browse screen (layout A, Local Files)

Browse is the add-to-library surface for a source. The Local Files source is live; the
MangaDex segment is present but disabled with a “Coming soon” tooltip until that source
ships. One header, one source row, one virtualised grid:

- Header: `Browse` (h1) left; a 220-wide search field (“Search this folder”, `Ctrl+F`
  focuses, `Esc` clears) and a secondary **Refresh** button trailing. Refresh is
  single-flight: it disables with a spinner while running and keeps the current grid
  visible; on completion a SnackBar reports `Scanned {n} series. {m} new chapters.`, with
  a **Details** action (when the scan recorded problems or ignored files) opening a sheet
  listing each problem’s path and reason plus the ignored-files count.
- Source row: a segmented control (`Local files | MangaDex`); to its right the muted
  folder chip `{folder} · {n} series · scanned {time ago}` (truncated with a full-path
  tooltip) and a ghost **Change folder…** button. Choosing a folder validates it is a
  readable directory, persists it as `local.rootPath`, then rescans; cancelling changes
  nothing.
- Grid: same density as the Library grid (`SliverGrid.extent`, 140px max cards, 18px
  gaps, continuous-corner covers). A card is one focus stop: hover or keyboard focus
  reveals a bottom overlay action — **Add to library** for a new series, **View in
  Library** (secondary tone) for a linked one, which also carries an “In library” pill at
  the cover’s top-left. Enter/Space or a tap activates the card exactly like the overlay
  button; the overlay itself is pointer-only and adds no second Tab stop.
- Add sheet (`showMoriSheet`): small cover, title, `{n} chapters · Local files`, a
  **Shelf** menu button (default Plan to read), and Cancel / Add to library (primary).
  Initial focus is Add, except when a duplicate warning is shown, when it is Cancel so a
  duplicate cannot be confirmed by an absent-minded Enter. Adding is single-flight per
  series. Success closes with `Added “{title}” to {shelf}.` and a View in Library action;
  an existing entry reports “This series is already in your library.” and the grid badging
  updates from `watchLinkedKeys`. Any other failure shows the generic error SnackBar, logs,
  and leaves the sheet open and usable for a retry (the import runs before the sheet
  closes — see `AddSeriesSheet.onConfirm`).
- States (all copy in `mori_strings.dart`): no folder chosen (“Choose your manga folder” +
  primary Choose folder), folder unavailable (path, Try again + Change folder…), scanning
  (static skeleton cards + “Scanning…”, no endless animation), empty folder (“No series
  found” with layout hint and ignored-files count), no search match, and loaded.
  Empty-state actions size to their label (20px side padding, 120px minimum) and centre;
  a button never stretches to the empty-state panel.

---

## 9. Keyboard

| Shortcut | Action |
|---|---|
| `Ctrl+K` | Command palette (supersedes "global search") |
| `Ctrl+1..5` | Home, Library, Browse, Updates, History |
| `Ctrl+,` | Settings |
| `Ctrl+B` | Toggle sidebar |
| `Ctrl+F` | In-page filter (current list) |
| `Esc` | Dismiss overlay → reader controls → blur |
| `←` `→` | Reader page nav (direction-aware) |
| `Space` / `Shift+Space` | Reader page down/up |
| `F` / `F11` | Reader fullscreen |
| `Enter` | Activate focused element |

`Ctrl+K` opens a **command palette**, not just search: navigation, actions
("Toggle sidebar", "Add to library", "Open settings"), and entity search in one
ranked list. This is a better desktop affordance than a search field and costs the
same to build.

---

## 10. Accessibility

- Contrast floor **4.5:1** for text, **3:1** for icons/borders/focus rings (§2 table).
- Never encode meaning by colour alone — pair with icon or label.
- Minimum hit target 32×32 logical px.
- Respect reduced motion and text scaling.
- All icon-only controls expose a semantic label.
- Windows screen reader support in Flutter is imperfect: prefer semantic widgets over
  custom `RenderBox` paints where the cost is low.

---

## 11. Attribution and prior art

MORI's source model follows conventions established by the Tachiyomi/Mihon ecosystem.
That deserves visible credit and correct licensing — courtesy is not the same as a
licence, and both are required.

Required artifacts:

- `THIRD_PARTY_NOTICES.md` at repo root, with full licence text for every dependency
  whose licence requires it (Apache-2.0: licence + `NOTICE` + statement of changes).
- **Settings → About → Prior art**, naming:
  - Tachiyomi and Mihon (Apache-2.0) — source adapter contract design.
  - Keiyoushi `extensions-source` (Apache-2.0) — reference implementations.
  - Mangayomi (Apache-2.0) — Flutter source-runtime and reader architecture reference.
  - Suwayomi-Server (MPL-2.0) — desktop extraction precedent.
- **Per-source attribution in the UI** — source name is always visible on details,
  browse results, chapter lists, and updates.
- No use of Apple's SF Pro. No GPL-3.0 code reference (Kotatsu, eso).

Do not describe MORI as "Mihon-compatible" or as running Mihon extensions. It does
not, and the claim invites problems.

---

## 12. Open items

- [ ] `focus.ring` non-text contrast verified on `surface.raised` (not just `surface`)
- [ ] `danger` dark-theme value verified ≥4.5:1
- [ ] Continuous-corner path vendor-or-package decision
- [ ] Mica availability matrix (Win10 build floor)
- [ ] Reader background set finalised (4 candidates)
- [ ] Icon set: Phosphor subset audited for weight consistency at 16/20/24px
