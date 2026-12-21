---
name: "SCREW — Quiet Luxury Casino Table"
description: "Tactile, high-end Monte Carlo card table design system for SCREW (سكرو) on iOS (390×844), pairing deep emerald felt, midnight navy, brushed gold foil, and warm ivory cards."
---

## Overview

**SCREW (سكرو)** is a luxury mobile card game designed to feel like an authentic, private high-stakes table rather than a casual mobile game. The visual language is rooted in **quiet luxury** and **tactile realism**: deep emerald baize felt with a dark vignette, midnight navy velvet surfaces, brushed gold foil borders, and warm ivory playing cards with crisp 14px corners and subtle thickness highlights.

Every screen is built for iPhone 15 portrait (`390×844`) with iOS safe-area awareness (`44px` top status clearance, `34px` bottom home indicator clearance) and full bilingual support for **English (LTR)** and **Arabic (RTL)**.

## Colors

The palette anchors on deep emerald table felt and midnight navy night surfaces, accented by brushed metallic gold foil and warm ivory card stock. Semantic hues (`amber-glow`, `success`, `danger`) are reserved strictly for game powers, turn states, and destructive actions.

- **Table & Night Surfaces:** Deep emerald felt (`#0B3D2E`), darker felt vignette (`#062218`), and midnight navy (`#0A1128`) create layered depth without pure black halation.
- **Gold Foil:** Primary gold (`#D4AF37`), light gold highlight (`#F4E3A1`), and dark gold (`#8A6D1F`) form metallic borders, active turn glows, and primary CTAs.
- **Card Stock & Values:** Warm ivory (`#FAF6EC`) card faces paired with emerald low (`#1E7A56`), deep navy mid (`#1B2A5A`), and crimson high (`#B3202A`).
- **Text:** Warm ivory text (`#F5EFE0`) and muted sage-gray (`#A8B0A5`) on dark surfaces; deep charcoal (`#14161C`) on ivory cards and midnight navy (`#0A1128`) on gold buttons.

```yaml
colors:
  primary: "#D4AF37"
  on-primary: "#0A1128"
  gold-light: "#F4E3A1"
  gold-dark: "#8A6D1F"
  felt: "#0B3D2E"
  felt-vignette: "#062218"
  navy: "#0A1128"
  surface: "#0B3D2E"
  on-surface: "#F5EFE0"
  surface-container: "#0A1128"
  on-surface-container: "#F5EFE0"
  surface-container-low: "#062218"
  on-surface-variant: "#A8B0A5"
  card-face: "#FAF6EC"
  on-card-face: "#14161C"
  card-low: "#1E7A56"
  card-mid: "#1B2A5A"
  card-high: "#B3202A"
  suit-red: "#B3202A"
  suit-black: "#14161C"
  amber-glow: "#FFB547"
  success: "#2ECC71"
  danger: "#C0392B"
  on-danger: "#FAF6EC"
  outline: "#8A6D1F"
  outline-variant: "#1C5945"
```

## Typography

A dual-script, three-family system balances editorial card-room elegance with crisp mobile legibility:

- **Playfair Display** (`display`, `headline`) — High-contrast serif for card numerals, game title, and ceremonial moments (Screw called, Winner).
- **Inter** (`body`, `label`) — Clean geometric sans-serif for English UI controls, player names, scores, and rules.
- **Cairo** (`arabic-headline`, `arabic-body`) — Modern geometric Arabic typeface for RTL screens (`dir="rtl"`), matching Inter's clarity and Playfair's poise.

```yaml
typography:
  display-lg:
    fontFamily: "Playfair Display"
    fontSize: 40px
    fontWeight: 700
    lineHeight: 44px
    letterSpacing: 1.5px
  display-lg-mobile:
    fontFamily: "Playfair Display"
    fontSize: 32px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: 1px
  headline-lg:
    fontFamily: "Playfair Display"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: 0.25px
  headline-md:
    fontFamily: "Playfair Display"
    fontSize: 22px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: 0px
  title-md:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  body-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0.5px
  label-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.5px
  arabic-lg:
    fontFamily: "Cairo"
    fontSize: 24px
    fontWeight: 700
    lineHeight: 32px
    letterSpacing: 0px
  arabic-md:
    fontFamily: "Cairo"
    fontSize: 14px
    fontWeight: 500
    lineHeight: 22px
    letterSpacing: 0px
```

## Layout & Spacing

Screens target **390×844** (iPhone 15 portrait) using a 4px/8px grid. Top safe area is `48px` (`safe-top`) and bottom home-indicator clearance is `28px` (`safe-bottom`). Interactive controls maintain a minimum `44px` touch target.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 20px
```

## Elevation & Depth

Depth is achieved through **tactile material layering** and **soft long table shadows**, never neon blobs or generic glassmorphism:

- **Felt Vignette:** Radial darkness from `#0B3D2E` at the table center to `#062218` at the edges grounds all seats and cards.
- **Card Thickness:** Playing cards use a crisp `1px` top-edge highlight (`rgba(255,255,255,0.65)`) paired with a deep, soft drop shadow (`0 10px 24px -4px rgba(2,12,8,0.65)`).
- **Gold Foil Framing:** Primary actions, active player seats, and room codes use linear gold gradients (`#F4E3A1` → `#D4AF37` → `#8A6D1F`) with subtle outer glow (`0 0 18px rgba(212,175,55,0.35)`).

## Shapes

Cards strictly use `14px` (`rounded-card`) corners to match physical luxury poker stock. Buttons and containers step cleanly between `10px`, `12px`, and `16px`, with pills at `9999px`.

```yaml
rounded:
  sm: 6px
  DEFAULT: 10px
  md: 12px
  card: 14px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Motion mimics physical card handling—snappy flicks, weighted card flips, and subtle metallic shimmer.

```yaml
motion:
  card-flip:
    duration: 240ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0.8, 0.2, 1)
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 260ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
```

## Voice & Content Strategy

- **Tone:** Confident, composed, and ceremonial—like a private Monte Carlo dealer. Avoid arcade slang or exclamation-heavy mobile-game hype.
- **Bilingual Parity:** English uses Title Case for buttons and headings (`Play vs Bots`, `Call Screw`); Arabic uses natural, crisp Egyptian/MSA card-table phrasing (`العب ضد البوت`, `أعلن سكرو`) with `dir="rtl"` on `<html>`.
- **Action Labels:** Direct verb-object or game-call labels (`Draw Card`, `Swap`, `Discard`, `Call Screw`).
- **Custom Vector Assets:** Use inline SVGs for the custom Art-Deco emblems, the SCREW/سكرو gold-foil wordmark, and the luxury burgundy-and-gold guilloché card back (`#card-back-master`).

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Modal** → `@components/modal.html` — `modal-standard`, `modal-alert`, `modal-drawer`
