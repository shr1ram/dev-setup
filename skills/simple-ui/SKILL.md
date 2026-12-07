---
name: simple-ui
description: Principles and checks for interfaces that put the right thing first, work in every state, and take their look from their subject rather than a template. Use before designing, building or reviewing anything people look at and interact with (web pages, apps, dashboards, forms, landing pages, components, prototypes, game or product screens, slides-as-HTML), or when asked to make something "look nice/modern/professional". Simple means nothing without a job, not minimal; bold, dense or playful designs are fine. Includes a screenshot script for HTML.
---
# Simple UI

> *"The worst thing you can have in cinema is an unmotivated camera move."*

Left to defaults, models produce the statistical average of the interfaces they were trained on: decoration that means nothing, the same template look whatever the subject, the happy path only, and screens nobody looked at before shipping.

**Also apply `antislop-prose`** to all content and copy in the interface. In short: nothing invented or overclaimed; labelled samples rather than empty boxes; drawn art needs no label. If that skill isn't available, follow those three rules.

## Precedence

The principles are not negotiable; style is not prescribed. Explicit user instructions, a brand system and the conventions of the medium decide how it looks. "Simple" means every element has a job, not that the result is plain: plain is not the goal, and neither is ornate. The subject decides.

## Principles

**Know the reader and what they need next.** Who is looking, what they came for, and what they should see, decide or do next. That one thing goes first and is easiest to find. Everything else supports it.

**Every element earns its place.** Each colour, border, badge, animation, icon, container, heading and sentence must orient the reader, show state, make the task easier, or set the tone the subject calls for. If it does none of these, remove it. This applies to structure too: tabs, panels and modals only when there is too much to show at once.

**Look at it before it ships.** Render it at the sizes and themes it will be used in, try every control, and read every string as the intended reader.

## Before making it

Answer briefly, to yourself:

1. Who is the reader, and what do they need to see, decide or do next?
2. What are the medium and subject, and what do they call for? A working tool needs clarity and density; a reading page needs calm and a readable line length (60–75 characters); a game, children's product or brand needs a personality of its own.
3. What states exist? Empty, loading, error, disabled, one item, very many, a missing value, a very long name.

**Take the look from the subject.** Use the brand's colours and type if given. Otherwise note a few specific things the subject suggests (its materials, places, era, audience, tone) and build the palette, type and imagery from those. A good test: if a different subject could be swapped in without changing the design, the design isn't yet about this subject.

## Patterns to recognise

These are what to avoid, not templates.

| Pattern | Instead |
|---|---|
| **Eyebrows**: tiny tracked uppercase or monospace labels stamped above headings | Delete. Monospace for code, IDs and terminal text. |
| **Fake telemetry**: badges and pulsing dots on things that are always true (`LIVE`, `ACTIVE`, `VERIFIED`) | Show state only when it is non-default or changing; animate only work in progress. |
| **Containers everywhere**: every block in a bordered card, cards in cards, grids of identical icon + title + sentence tiles | Whitespace, type size and the occasional rule. Cards for interchangeable items; never nested. |
| **Emoji as icons** in headings, navigation, bullets and buttons | Icons only where they add meaning, from one consistent set, with labels. |
| **Over-structuring**: tabs, accordions, modals and sticky navigation for content that fits on one screen or scroll | Show it in order; hide only what genuinely doesn't fit. |
| **Stock look**: a recognisable template style applied regardless of subject | Take the look from the subject (above). |
| **Leaky labels**: database field names, internal IDs or system states used as interface text | Name things in the reader's words. |

Interface headings name things ("Notifications", "Open tasks"); page and report headings state the finding.

## Parts of an interface

**States.** Every state that exists is designed: empty says what is missing and offers the next action; loading holds the layout steady; an error says what happened, whether anything was lost, and what to do; disabled controls look disabled and say why; long names and missing values don't break the layout, and missing shows as "—" or "not recorded", never `undefined` or `NaN`.

**Controls.** Clickable things look clickable and nothing else does: no hover effects on static content. Every control works or is visibly marked as a mockup; no `href="#"` or buttons that do nothing. Labels name the action ("Save draft", not "Submit").

**Accessibility.** Text contrast at least 4.5:1 (3:1 for large text and control edges); semantic structure (headings in order, real buttons, links, tables, labels); full keyboard use with a visible focus indicator; alt text for meaningful images; colour never the only signal; motion off under reduced-motion settings; touch targets around 44 px; works at phone width without sideways scrolling.

**Motion.** To show a change of state, give continuity, or set the tone the subject calls for. Not as a default flourish on every element, and not a fade-in on load, which delays the content and leaves screenshots washed out.

**Consistency, forms, weight** (details in `references/ui-smells.md`, "Consistency, forms and weight"). One term per concept and one style per component role; real labels, sensible defaults and validation beside the field; no extra fonts, libraries or frameworks for a single effect.

## Check

**a. Render and look** (HTML):

```bash
python3 <skill-dir>/scripts/render_check.py page.html [--dark] [--size WxH]
```

Desktop and phone screenshots (Playwright if installed, else headless Chrome). View them: nothing clipped or overflowing, nothing washed out, the primary thing obviously primary. For other media, preview it however that medium allows, at the sizes it will really be seen.

**b. Audit**, element by element:

| Check | Pass condition |
|---|---|
| Reader and next step | The thing the reader needs is first and easiest to find; the next action is obvious |
| States | Every state that exists is designed |
| Earns its place | Every decoration, container, badge, animation and structural element has a job |
| Fit | Someone shown only a thumbnail could tell what kind of subject this is; it doesn't look like your other recent outputs |
| Looked at | Rendered at real sizes and themes; every control tried; copy read as the reader |
| Content | The `antislop-prose` check passed |

Mark anything that doesn't apply as n/a. Don't invent states or controls in order to have something to check.

## Review mode

When reviewing an existing interface: run the render and audit (and the `antislop-prose` check on its content). Report each finding with the element, why it fails and the replacement. Lead with the change that would help most; usually that is something untrue or overclaimed, a missing state, or the wrong thing first, rather than colour.

## What this is not

Not minimalism, and not a style. Dense, colourful, playful, dramatic or quiet interfaces all pass when every element works and every claim is true.

## Files

- `references/ui-smells.md`: where the idea comes from, why models produce these patterns, and longer notes on states, numbers, controls, accessibility, consistency, forms and weight.
- `scripts/render_check.py`: desktop and phone screenshots.
