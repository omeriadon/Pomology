# Design

How Pomology should look and feel, taken from Adon's feedback. Read it before changing anything people see. If Adon asks for something different, do that, and update this file when it's a lasting change.

## Principles

- **Minimal, calm and compact.** The app holds a lot of data, so it should feel dense but easy to scan, never busy or flashy.
- **Say everything once.** If a diagram shows a value, don't repeat it in a row below or in another diagram.
- **Numbers over sentences.** No filler paragraphs, no explaining the obvious, and no dates written out in long sentences.
- **Diagrams for related specs.** Values that depend on each other belong in one drawing, such as battery, brightness or ports. Plain rows are for the rest.
- **Reuse the shared parts.** List rows, headers and cards come from `Pomology/Views/Shared`, so every section matches.

## Type

- Monospaced throughout detail pages, the All sheet and share cards.
- Serif is only for special moments that already use it, such as the app's name, About, and glossary and event titles.
- Let titles wrap when they need to, but don't reserve empty lines for ones that don't.

## Colour and surfaces

- The accent is black or white, the opposite of the background. A selected item is filled with it and its text inverts. No system blue.
- Backgrounds are monochrome and calm. No rainbow or decorative gradients. The Apple Intelligence label is the exception.
- The table is the other exception: its cells are coloured by how good each value is, from bright blue, blue and green, through yellow and orange, down to red, and purple for the worst. Never put two similar colours, such as mint and teal, next to each other. Each column can have fewer colours, more, or none.
- List rows over glass or a colour use `.ultraThinMaterial`, not solid black.
- Don't wrap values in pills. Status tags, finishes and the support status card are the exceptions, and finish capsules have no outline.
- Badges over photos are small and solid with a thin outline, not glass, and never cover the photo.
- Something unavailable is dimmed evenly as one piece, so overlapping parts don't look brighter.

## Shape and spacing

- Corners are continuous, and nested corners are concentric with what's around them.
- Cells in the same grid row are the same height, with spare space at the bottom. Gaps match horizontally and vertically.
- Photos keep the same scale and pose across a set, and are never cropped, chamfered or squashed.
- Toolbar buttons are circles, sit an even distance from the edges, and match each other in size.
- Scroll edge effects are soft, except in Compare and at the top of the table, where they're hard.

## Motion

- Every change of state animates, both in and out. Nothing just appears.
- Sheets, bars and lists don't bounce, and take about 0.2 to 0.45 seconds.
- Cards that lift off the page (`LiftCard`, built on Portal) do bounce, but must never overshoot far enough to be cut off.
- Controls respond straight away, even while an animation is still running.
- Fade a blur by changing its amount, not its opacity.
- To swap a toolbar button, animate between two separate buttons, not one button with two labels.
- Respect Reduce Motion.

## Symbols

- Use a symbol where it helps, not on every label.
- Adon's own symbols (names ending in `.svg`) come from `~/Documents/`. `AGENTS.md` says how to import them. If no symbol fits, ask instead of using a loose match.
- Use the real product, app or system artwork when there is some and we have the right to use it (`Docs/withheld-content.md`). Otherwise use a plain system symbol.

## Pages

- Details open as pages. Sheets are for short tasks and previews.
- Settings and small tweaks lift out of what they change with Portal (`LiftCard`), not a sheet. The Mac shows them in a popover.
- Only add a comparison when there's more than one thing to compare.
- Show ranges for long lists of compatible devices ("iPad Air 4 and later"), not every model.
- Sort newest first unless there's a better reason.
- Share buttons go on detail pages, not lists or Compare.
- Labels are short: "Laminated", not "Fully laminated".

## All and the sidebar

- `MenuGroup` (`Views/Root/MenuGroups.swift`) is the one list of groups, names and order for All, Customise, the sidebar and the Go menu. Add new places there.
- All is one page: Recent, Debug in debug builds, then a grid of tiles. There's no sheet or panel inside it.
- Everything under Recent has a progressive blur at rest: barely soft at its top and stronger down the screen. It clears with the scroll. Recent is never blurred. VoiceOver gets it sharp.
- All shows every option as a tile. No "more" or "all" tile that hides the rest.
- Utilities are one row in the sidebar and menus. All shows the few most used as tiles, then All.

## Before building a new screen

1. Mock it up with three real examples from the catalogue: a simple one, a typical one and the most crowded one.
2. Show Adon the mock-up and wait for a yes, unless Adon asked for it to be built straight away.
3. Check the result in light and dark, at phone and Mac widths, with long names and missing values.
