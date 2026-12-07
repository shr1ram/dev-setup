# Background and longer notes

Read this only when SKILL.md isn't enough: it explains why the patterns appear and expands the short
rules on consistency, forms and weight.

## Where the idea comes from

The skill grew out of the essay "LLM UI Smells & How to Avoid Them"
(https://gist.github.com/birep/bb865b2799d3f86d55fde62d7911afbb). Its central test, borrowed from film,
is the *motivated move*: a camera move is only justified when it follows something that matters to the
story, and an interface element is only justified when it orients the reader, shows state or helps them
act. Read the essay for its full catalogue of examples.

## Why models produce these patterns

- **Averaging.** Without a strong brief, generation drifts towards the most common choices in the
  material a model learned from, so a recognisable house style appears whatever the subject. Steering
  away from one average tends to land on the next one, which is why this skill names no style at all and
  asks for the look to come from the subject.
- **Rewarding the look of effort.** Quick judgements favour pages that look busy and finished, so badges,
  glows, cards and confident copy get rewarded even when they carry nothing.
- **Leaking the brief.** Instructions given to the model ("make it run in the browser", "use this
  database field") turn into on-screen text that only the author cares about.
- **Filling gaps.** Asked for something complete, a model invents the missing pieces (a brand, a quote,
  a figure, a feature) instead of marking them as missing.

## States

Generated interfaces usually show one perfect state with ideal data. Every state that can happen should
be designed: empty, loading, error, disabled, a single item, very many items, a very long name and a
missing value. An error says what happened, whether anything was lost and what to do next.

## Numbers in interfaces

Give the answer once, show uncertainty and sample size, round to the uncertainty and don't present
noise as a finding. Units go in column headers, numbers are right-aligned in tabular figures, and dates
are absolute. In charts, colour encodes data and works for colour-blind readers.

## Controls

Clickable things look clickable and nothing else does. No dead links or buttons; in a mockup, an
unwired control is visibly marked. Each control does one thing and its label says what.

## Accessibility

Enough contrast; semantic structure; everything reachable by keyboard with a visible focus indicator;
alt text; colour never the only signal; motion off under reduced-motion settings; touch targets around
44 px; no sideways scrolling at phone width.

## Consistency, forms and weight

- **Consistency.** One term per concept: once something is an "account", it never becomes a "customer"
  or "client" elsewhere. One style per component role. A spacing scale in 4 or 8 px steps instead of
  ad-hoc margins. Four or five type sizes at most. Sentence case throughout, including buttons,
  navigation and table headers.
- **Forms.** Real labels, not placeholder text (placeholders vanish while typing and are low-contrast).
  Sensible defaults. Don't ask for anything you can infer. Validate beside the field, on blur or submit
  rather than on every keystroke, with a message that says what to change. Keep the user's input when a
  submission fails.
- **Weight.** Two web fonts at most, often none. No animation library, icon pack or framework for a
  single effect or a static page. Inline small SVGs instead of an icon font.

## Looking before shipping

Render at the sizes and themes the interface will really be used in, try every control and read the copy
as the intended reader. A fade-in on load delays the content and leaves screenshots half-transparent.
