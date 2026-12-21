# Step 2 — reference map and implementation boundary

The authoritative project was checked out from `main` at exact commit `bfee91bb59091c98801538535a4859b843fe189f` before edits. The original Stitch kit is used only as visual/reference material. No application source or engine code was copied from it; `lib/engine/` and `lib/config/` are unchanged.

| Reference export | SCREW surface | Step 2 treatment |
|---|---|---|
| `splash_screw/code.html` | Splash | Native Flutter splash composition using the crest, gold-on-night palette and localized shuffle copy. |
| `home_screw_en/code.html` | Home | Native responsive home with language pill, mode actions, profile chip and sound control. |
| `game_table_screw_en/code.html` | Game Table | Native table layout: one opponent at each top/left/right seat, four card backs per seat, draw/discard center, player hand/actions at bottom. Static visual sample only; game state wiring belongs to Step 3. |
| `game_table_ar/code.html` | Arabic Game Table | Shared native table with Arabic strings and Material RTL direction. |
| `game_table_power_states/code.html` | Power state | Native selection/skip/confirm visual state; actions are not connected to the engine in this UI step. |
| `rules_card_reference_screw/code.html` | Rules and card guide | Localized rules/cards reference page. |
| `settings_screw/code.html` | Settings | Native settings presentation and EN/AR selection; language choice is saved locally. Sound/music/haptic controls are UI-only in Step 2. |
| `playing_card_system_sheet/code.html` | Cards, visual identity | Source sheet for card composition and color treatment. |
| `card_back_premium/code.html` | Premium card back | Optimized 360×504 PNG exported from original SVG and used by table card-back widgets. |
| `logo_premium_final/code.html` | Crest/logo | Guides the crest treatment; the supplied 1024×1024 app icon is resized to 512×512 JPEG for UI display. |
| `app_icon_1024_1024/screen.jpeg` | App icon / crest input | Source for optimized crest display asset. |
| `screw_design_system.md` | Shared design system | Deep emerald, navy, brushed gold, ivory and stated type families/spacing guide the native theme. |

The requested Playfair Display, Inter and Cairo variable fonts are bundled from Google Fonts; corresponding SIL Open Font License texts are under `assets/fonts/`.

## References not supplied

No Stitch screen reference exists for Login/provider selection, Mode Setup, Create Room, Join Room, Screw-called banner, Round Results, Match Results, Pause, Leave confirmation, Reconnecting, or error/empty states. Login is style-guided because it is required but has no reference. Mode Setup currently displays an explicit missing-reference notice rather than claiming a pixel-matched design. The other missing screens are not fabricated as part of this step.

## Scope / integration

Step 2 is presentation and localization only. The sign-in buttons clearly report that provider wiring is deferred to the Accounts step. Game table cards, scores, powers and controls are sample visuals, not connected to `GameEngine`; engine integration and animations are Step 3. Bots, networking, audio behavior, and account services are not included. No engine/config source files were modified.
