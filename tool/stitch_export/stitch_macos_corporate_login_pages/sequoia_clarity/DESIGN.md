---
name: Sequoia Clarity
colors:
  surface: '#faf8fe'
  surface-dim: '#dad9df'
  surface-bright: '#faf8fe'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f4f3f8'
  surface-container: '#eeedf3'
  surface-container-high: '#e9e7ed'
  surface-container-highest: '#e3e2e7'
  on-surface: '#1a1b1f'
  on-surface-variant: '#414753'
  inverse-surface: '#2f3034'
  inverse-on-surface: '#f1f0f5'
  outline: '#717785'
  outline-variant: '#c1c6d6'
  surface-tint: '#005cbb'
  primary: '#0059b5'
  on-primary: '#ffffff'
  primary-container: '#0071e3'
  on-primary-container: '#fcfbff'
  inverse-primary: '#abc7ff'
  secondary: '#4a47d2'
  on-secondary: '#ffffff'
  secondary-container: '#6462ec'
  on-secondary-container: '#fffbff'
  tertiary: '#006a26'
  on-tertiary: '#ffffff'
  tertiary-container: '#008633'
  on-tertiary-container: '#f1ffec'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#d7e2ff'
  primary-fixed-dim: '#abc7ff'
  on-primary-fixed: '#001b3f'
  on-primary-fixed-variant: '#00458f'
  secondary-fixed: '#e2dfff'
  secondary-fixed-dim: '#c2c1ff'
  on-secondary-fixed: '#0c006b'
  on-secondary-fixed-variant: '#332dbc'
  tertiary-fixed: '#72fe88'
  tertiary-fixed-dim: '#53e16f'
  on-tertiary-fixed: '#002107'
  on-tertiary-fixed-variant: '#00531c'
  background: '#faf8fe'
  on-background: '#1a1b1f'
  surface-variant: '#e3e2e7'
typography:
  display-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 40px
    fontWeight: '700'
    lineHeight: 48px
    letterSpacing: -0.03em
  display-lg-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 30px
    fontWeight: '700'
    lineHeight: 38px
    letterSpacing: -0.025em
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 28px
    fontWeight: '600'
    lineHeight: 36px
    letterSpacing: -0.02em
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 22px
    fontWeight: '600'
    lineHeight: 28px
    letterSpacing: -0.015em
  headline-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
    letterSpacing: -0.01em
  title-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 15px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: -0.005em
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 15px
    fontWeight: '400'
    lineHeight: 22px
    letterSpacing: -0.005em
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 13px
    fontWeight: '400'
    lineHeight: 18px
    letterSpacing: 0em
  body-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
    letterSpacing: 0.005em
  label-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '500'
    lineHeight: 16px
    letterSpacing: 0.01em
  label-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 11px
    fontWeight: '600'
    lineHeight: 14px
    letterSpacing: 0.02em
  code-sm:
    fontFamily: JetBrains Mono
    fontSize: 11px
    fontWeight: '400'
    lineHeight: 16px
    letterSpacing: 0em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-lg: 1.5rem
  margin: 1rem
  margin-md: 1.5rem
  margin-lg: 2rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 0.75rem
  space-lg: 1.25rem
  space-xl: 2rem
---

## Brand & Style
This design system captures the architectural poise and optical precision of modern macOS desktop environments (Sonoma and Sequoia), translated seamlessly into high-throughput enterprise web and desktop workflows. It balances rigorous organizational clarity with sensory richness—combining airy translucency, subtle multi-specular lighting, and deep functional legibility.

### Target Audience & Emotional Intent
- **Audience:** Enterprise operators, data analysts, technical leaders, and power users who require prolonged focus, dense information hierarchy, and friction-free interactions.
- **Atmosphere:** Controlled, pristine, responsive, and tactile. The interface feels weightless yet structural, inspiring a sense of calm mastery over dense enterprise datasets.

### Design Style & Movement
- **Modern Desktop Glassmorphism & Adaptive Translucency:** Frosted glass backdrops with multi-layered specular highlights, sub-pixel border framing, and variable opacity surfaces.
- **Pristine Precision:** A foundation of immaculate neutral whites and cool zinc-slate undertones punctuated by high-contrast Apple-grade system accents.
- **Optical Crispness:** Deep structural alignment, restrained elevation hierarchies, and typography balanced for high-density enterprise legibility.

## Colors
The palette is built around dynamic luminosity, crisp contrast, and functional visual hierarchy. It avoids heavy opaque fills in favor of graduated white and cool zinc glass sheets layered over ambient lighting.

### Functional Roles
- **Primary (`#0071E3`):** Apple System Blue. Used for definitive calls-to-action, active state indicators, key selections, focus rings, and primary interactive anchors.
- **Secondary (`#5E5CE6`):** System Indigo. Applied to multi-dimensional data tags, workflow progression steps, secondary interactive highlights, and enterprise analytics metrics.
- **Tertiary (`#34C759`):** System Green. Reserved for positive deltas, operational health, connected services, and valid verification cues.
- **Neutral (`#86868B`):** System Mid-Slate. Anchors structural borders, tertiary metadata, inactive glyphs, and muted track elements.

### Surface Architecture & Translucency
- **Canvas Base:** `#F5F5F7` to `#FBFBFD` offering a pure, ambient surface backdrop.
- **Window & Panel Glass:** `rgba(255, 255, 255, 0.72)` supported by an ultra-fine backdrop blur (`blur(24px) saturate(180%)`).
- **Sidebar & Tool Panels:** `rgba(245, 245, 247, 0.65)` with backdrop blur to establish spatial hierarchy without visual density.
- **Text & Hierarchy:**
  - Primary Content: `#1D1D1F` (high contrast, ultra-crisp).
  - Secondary Content: `#515154` (subtitles, secondary metrics, field labels).
  - Tertiary/Muted: `#86868B` (captions, placeholder text, disabled states).

## Typography
Plus Jakarta Sans serves as the foundational voice across all levels, capturing the geometric balance, optical clarity, and crisp tracking characteristic of modern desktop interfaces.

### Application Directives
- **Tightened Tracking:** Use negative letter spacing on display and headline tiers to maintain structural tightness across large desktop screens.
- **Tabular & Numeric Density:** For financial sheets, performance telemetry, and tabular indices, enforce tabular numeric figures (`font-variant-numeric: tabular-nums`) to prevent optical wobble during rapid data updates.
- **Monospace Ancillary:** `JetBrains Mono` is integrated strictly for system metrics, hex codes, tokens, and technical telemetry outputs to reinforce enterprise utility.

## Layout & Spacing
The layout model employs a fluid 12-column dynamic framework designed around macOS windowing conventions: persistent left-side navigation panes, top toolbar ribbons, and structured content canvases.

### Spatial Rhythms & Breakpoints
- **Desktop (1280px and above):** 12-column layout with 24px margins (`margin-lg`) and 24px gutters (`gutter-lg`). Sidebar docks to 240px–280px fixed width, main stage dynamically flexes.
- **Tablet / Split View (768px - 1279px):** Collapsible sidebar into an overlay slide-out; gutters step down to 16px (`gutter`), margins to 24px (`margin-md`).
- **Compact View (Below 768px):** Single-column stacked presentation with 16px margins (`margin`). Multi-pane panels convert into modal stacks or tab views.

### Layout Directives
- Compact vertical density dominates interior components: tables, inspection forms, and toolbars adopt 32px to 38px row heights to maximize spatial data efficiency.
- Negative space is reserved for canvas separations and segment groupings rather than oversized component padding.

## Elevation & Depth
Depth is produced through the physical interplay of optical refraction, multi-layered ambient occlusions, and hairline specular light borders rather than opaque drop shadows.

### Atmospheric Tiers
1. **Base Layer (Canvas):** Flat neutral ground (`#F5F5F7`). Zero elevation.
2. **Layer 1 (Glass Panes & Cards):** Translucent fill `rgba(255, 255, 255, 0.75)`, backdrop blur of 20px, framed by a 1px border of `rgba(255, 255, 255, 0.8)` on top/left edges and `rgba(0, 0, 0, 0.06)` on bottom/right. Ambient shadow: `0 2px 8px -1px rgba(0, 0, 0, 0.04), 0 1px 2px 0 rgba(0, 0, 0, 0.02)`.
3. **Layer 2 (Floating Inspect Panels & Popovers):** Translucent fill `rgba(255, 255, 255, 0.88)`, backdrop blur of 30px. Shadow: `0 12px 28px -4px rgba(0, 0, 0, 0.08), 0 4px 12px -2px rgba(0, 0, 0, 0.03)`. Perimeter stroke: 1px solid `rgba(255, 255, 255, 0.9)`.
4. **Layer 3 (Modals & Command Palettes):** Translucent fill `rgba(255, 255, 255, 0.94)`, backdrop blur of 40px. Shadow: `0 24px 48px -8px rgba(0, 0, 0, 0.14), 0 8px 16px -4px rgba(0, 0, 0, 0.04)`. Sub-pixel white highlight stroke on inner edge.

### Specular Highlighting
All elevated containers utilize an inset highlight `box-shadow: inset 0 1px 0 0 rgba(255, 255, 255, 0.65)` to simulate desktop top-down ambient bounce lighting.

## Shapes
Geometry is disciplined, balanced, and rounded. Using level `2` roundedness establishes the signature macOS continuous-corner squircle aesthetic without feeling overly toy-like.

### Token Mapping
- **Standard Controls (Inputs, Buttons, Checkboxes, Segmented Controls):** `0.5rem` (8px). Matches system interaction targets.
- **Card Containers, Dialogs, and Inspection Tiles (`rounded-lg`):** `1rem` (16px). Softens larger surface intersections while retaining structured alignment.
- **Modal Windows & Sheet Overlays (`rounded-xl`):** `1.5rem` (24px). Mirrors the desktop app window framing.
- **Chips, Pills, & Badges:** Full circular rounding (`9999px`) to immediately signal categorical, status, or tag metadata.

## Components

### Buttons
- **Primary:** Apple System Blue (`#0071E3`) background with crisp white typography. Height: 32px (compact) or 38px (standard). Inset top highlight `inset 0 1px 0 rgba(255, 255, 255, 0.25)` and a subtle bottom lip shadow `0 1px 2px rgba(0, 113, 227, 0.3)`. Hover: 8% brightness lift. Active: slight scale down (`scale(0.98)`).
- **Secondary / Glass Button:** `rgba(255, 255, 255, 0.8)` background, border: 1px solid `rgba(0, 0, 0, 0.08)`, text: `#1D1D1F`. Hover: `rgba(255, 255, 255, 0.95)` with subtle ambient shadow.
- **Ghost / Icon Button:** Transparent background, text: `#515154`. Hover: `rgba(0, 0, 0, 0.05)` fill, rounded 6px.

### Inputs & Form Fields
- **Text Inputs:** Height 34px. Background: `rgba(255, 255, 255, 0.7)`. Border: 1px solid `rgba(0, 0, 0, 0.12)`. Inner inset shadow: `inset 0 1px 1px rgba(0, 0, 0, 0.03)`. Text: 13px (`body-md`).
- **Focus State:** 0-offset focus glow via `box-shadow: 0 0 0 3.5px rgba(0, 113, 227, 0.25)`, border color: `#0071E3`.
- **Search Field:** Includes a magnifying glass icon aligned left, integrated clear button ("x") on input, and system-style shortcut badge (`⌘K`) aligned right.

### Segmented Controls (macOS Tab Switches)
- Container: Background `rgba(0, 0, 0, 0.05)`, padding 2px, radius 8px.
- Selected Segment: Solid white fill, crisp 1px shadow `0 1px 3px rgba(0,0,0,0.1)`, radius 6px, text `#1D1D1F` font-weight 600.
- Unselected Segment: Transparent background, text `#515154`, transition on hover to `rgba(255,255,255,0.4)`.

### Selection Controls (Checkboxes & Radios)
- **Checkboxes:** 16x16px, 4px corner radius. Unchecked: `rgba(255, 255, 255, 0.8)` fill with 1px solid `rgba(0, 0, 0, 0.2)`. Checked: `#0071E3` fill with white checkmark glyph and sub-pixel drop shadow.
- **Radio Buttons:** 16x16px circular. Checked: `#0071E3` fill with 6px solid white center dot.

### Cards & Data Panels
- Background: `rgba(255, 255, 255, 0.72)` with 20px backdrop blur.
- Border: 1px solid `rgba(255, 255, 255, 0.7)` top, transitioning to `rgba(0, 0, 0, 0.06)` bottom.
- Header: Separated by a hairline divider `rgba(0, 0, 0, 0.06)`, 12px vertical padding, featuring 15px semi-bold header titles and right-aligned action buttons.

### Chips & Badges
- **Status Badges:** Height 20px, radius 9999px. Padding: 0 8px. Semi-transparent tinted backgrounds (`rgba(color, 0.12)`), text matches tinted color at high contrast, accompanied by a 6px saturated indicator dot.
- **Filter Chips:** 24px height, light glass border, selectable toggle animation switching from neutral glass to `#0071E3` tint.

### Data Tables
- Row Height: 36px (compact default). Alternating row fills: none; zebra styling avoided in favor of clean whitespace and ultra-faint borders `rgba(0, 0, 0, 0.04)`.
- Row Hover: `rgba(0, 113, 227, 0.04)`.
- Selection State: `rgba(0, 113, 227, 0.08)` fill with an active 2px left border accent in `#0071E3`.