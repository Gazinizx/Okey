---
name: premium-mobile-game-designer
description: Design and implement premium, production-quality Flutter mobile game interfaces, especially landscape Okey tables, tactile tile racks, tile interactions, and polished game motion. Use when changing Okey screens, visual systems, game boards, racks, tile widgets, responsive layouts, or animations.
---

# Premium Mobile Game Designer

## Mission

Deliver a cohesive, premium-feeling mobile game experience through real Flutter UI code. A screen is not complete merely because it compiles or uses gradients. It must have a clear visual identity, readable hierarchy, convincing game-board composition, tactile interactions, and polished behavior on real device sizes.

Use this skill together with the repository's coding and verification guidance. The repository's product requirements and actual game rules remain authoritative.

## Required workflow

1. Inspect the existing screen, widgets, theme, assets, navigation, game state and repository instructions before editing.
2. Identify the actual player journey and the primary action on each screen. Remove redundant controls instead of decorating them.
3. Establish or reuse shared design tokens and reusable widgets. Do not create a different visual language on every page.
4. Implement the full visual behavior, not a static mock: loading, empty, active, selected, dragging, invalid, disabled, win/round-end and reconnect states where applicable.
5. Verify layout at compact and large phone sizes, landscape orientation, safe areas and system overlays. Use screenshots or golden tests where available.
6. Run focused tests, Flutter analyze and the repository's CI checks. Report anything not verified on a physical device.

Do not claim a visual redesign is complete based only on code compilation.

## Okey table composition

- The live Okey table is landscape-first. Do not force the actual game table into a portrait layout.
- Compose the board around the center of the screen: visible draw pile / center stack, discard area, indicator and joker information, and four player positions.
- Keep opponents' information compact and legible; show avatar, display name, turn/connection state and only useful score/status details.
- The player's rack is the dominant interaction surface at the bottom edge, visually anchored to the table.
- A standard 14-tile hand must fit in one horizontal row at supported game-table sizes. Never silently wrap a normal Okey hand into two rows.
- Tiles must be large enough to identify and manipulate. If the viewport is too narrow, adapt spacing and scale deliberately; do not clip tile faces or hide essential controls.
- Use a coherent table surface, edge/frame, subtle depth, lighting and shadows. Materials should feel intentional rather than like generic flat cards.
- Keep the visual hierarchy focused on tiles and the table. Avoid oversized headers, excess labels, decorative panels and redundant action buttons.

## Rack and tile quality

- Build a recognizable physical Okey rack: continuous rail, individual recessed tile slots, consistent spacing, subtle bevel/depth, and clear selected-tile elevation.
- Tile faces need crisp numerals, consistent color semantics, balanced padding, legible contrast and believable depth. Do not distort proportions to squeeze tiles.
- Distinguish normal joker, indicator and false-joker states clearly without confusing their rules.
- Preserve stable tile identity across reorder, selection, drag and drop. Never use a tile's current list index as its game identity.
- Selected, hovered/pressed, dragging, drop-target and invalid states must be visually distinct and consistent.
- Keep the rack visually premium but restrained; avoid thick outlines, excessive glow, random gradients or mismatched corner radii.

## Interaction rules

- Prefer direct manipulation for core gameplay. Players draw by tapping/dragging the central draw pile as specified by the game flow, reorder tiles by dragging, and discard by dragging a tile to the discard target.
- Do not add redundant "Draw", "Discard", "Throw tile" or "Confirm discard" buttons when the same action is already available through the intended gesture. Keep only essential controls such as settings, leave/confirm dialogs, or accessibility alternatives.
- Provide a clear drop target and immediate feedback during drag. Handle cancellation, invalid drops, pointer exit, rapid gestures and reduced-motion preferences safely.
- Make taps and drag targets forgiving enough for touch use. Do not depend on tiny hit regions.
- Gesture handling must not bypass domain validation or mutate authoritative match state directly. UI dispatches an intent; the game/domain layer validates it.
- Keep keyboard/mouse behavior useful for desktop testing without compromising touch-first mobile behavior.

## Motion and feedback

- Motion should explain game state and spatial movement, not merely decorate it.
- A draw animation should visibly travel from the center pile to the player's rack, then settle into the correct slot. It must not only flash a message or change a counter.
- A discard animation should travel from the rack to the discard area. Reordering should feel immediate and stable.
- Use consistent motion curves and restrained durations: micro-feedback around 100–180 ms, tile movement around 220–420 ms, and screen transitions around 220–350 ms. Adjust to actual distance and avoid arbitrary delays that block input.
- Animate from actual source and destination positions when practical; avoid fake animations that move an unrelated duplicate tile.
- Prevent overlapping animations, duplicate draw/discard requests, stale callbacks and state changes after widget disposal.
- Respect reduced-motion settings and maintain a usable non-animated state.

## Visual system

- Define reusable color, spacing, radius, typography, elevation and motion tokens.
- Use a limited palette with clear semantic roles: table/background, elevated surfaces, primary accent, text, muted text, success, warning and error.
- Typography must establish hierarchy through weight and size, not excessive labels or all-caps text.
- Use consistent icon style and meaningful icon labels. Never use an icon as the only indication for a critical state when a text cue is needed.
- Use gradients, blur, glow, texture and shadows sparingly and consistently. Avoid the generic "black background + gold gradient everywhere" shortcut.
- Use real project assets where available. Do not invent asset paths or leave broken image placeholders.
- Maintain contrast and readable text at typical phone viewing distance.

## Responsive and accessible behavior

- Support the app's intended Android and iOS device sizes, landscape safe areas, cutouts and system UI.
- Use constraints and layout breakpoints rather than fixed absolute positioning for the entire screen.
- Test narrow landscape phones and larger screens. Prevent overflow, overlap, clipped tiles and hidden controls.
- Provide semantic labels for important controls, sufficient contrast, and alternatives for gesture-only actions where practical.
- Ensure touch targets are comfortable and the game remains understandable without relying on color alone.

## Quality gates

A visual/gameplay screen is ready for review only when all applicable checks pass:

- The screen has a clear, consistent visual identity and hierarchy.
- The table composition is balanced and the primary play area is immediately obvious.
- A standard 14-tile rack is a single row and tiles remain readable and usable.
- The central draw pile and discard area are visible and interactable when the game phase allows.
- Draw, reorder and discard interactions provide visible, truthful feedback and preserve game-state invariants.
- Redundant action buttons are removed; essential actions remain discoverable.
- No overflow, clipped content, accidental portrait layout or obstructed controls at tested sizes.
- Loading, selected, dragging, invalid, disabled and end-of-round states are designed, not left as defaults.
- Animations are smooth, cancellable and do not permit duplicate game actions.
- Focused tests, analysis and build checks are green; device-only checks are explicitly marked unverified if not run.

## Review checklist before reporting

- What changed visually, screen by screen?
- Which reusable components and design tokens were introduced or reused?
- What gestures and animation states were implemented?
- Which viewport sizes and orientations were checked?
- Which automated checks passed?
- What still needs physical-device verification?

Never report "premium", "finished" or "tested" as a conclusion without evidence mapped to these checks.
