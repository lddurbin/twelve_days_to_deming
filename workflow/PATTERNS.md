# Patterns and Conventions

The house-style reference for *12 Days to Deming*. Lists the CSS classes,
R helpers, interactive-element templates, accessibility conventions, and
inter-day cross-reference rules used across the site, so any future edit
(or future agent) can match the existing patterns without reverse-engineering
them from sample chapters.

> The original per-day conversion workflow that produced the site is
> archived at [`archive/CONVERSION_PROCESS.md`](archive/CONVERSION_PROCESS.md).
> All 12 days are converted; that document is preserved for traceability,
> not for ongoing use.

---

## File Naming Convention

```
content/days/day-XX/NN-slug-name.qmd
```

- `XX` = zero-padded day number (01, 02, ... 12)
- `NN` = zero-padded chapter sequence (01, 02, ...)
- `slug-name` = lowercase-hyphenated descriptive name

Examples:
- `day-01/01-overture.qmd`
- `day-01/13-major-activity.qmd`
- `day-02/04-our-first-control-chart.qmd`

## Standard .qmd Front Matter

Every chapter starts with:

```yaml
---
title: "CHAPTER TITLE IN CAPS"
pagetitle: "Sentence-case, search-facing title"
description: "One to two sentences describing this chapter's actual content."
execute:
  echo: false
---
```

R setup (knitr hooks and function sourcing) is handled automatically via `.Rprofile` → `R/setup.R`. No per-chapter setup chunk is needed.

Optional editorial field `session_minutes:` (an integer) can also be set —
see [Reading-time indicator](#reading-time-indicator) below for when to
use it.

### `pagetitle` and `description`

`title:` stays Neave's verbatim transcription — often ALL-CAPS, sometimes
cryptic out of context (`"POSTSCRIPT"`, `"OPTIONAL EXTRAS"`) — because
[exact transcription is required](../CLAUDE.md) and the displayed H1 must
match the source. `pagetitle:` sets the rendered `<title>` tag
independently of that H1, so the page can carry a readable, search- and
answer-engine-facing title without touching the transcribed text.

**Writing a `pagetitle`:**

- Sentence case, not Title Case or ALL-CAPS.
- Carry the day number where relevant (e.g. `"Day 1: The Overture —
  Deming's transformation philosophy"`), or `"Appendix: ..."` /
  `"Day N appendix: ..."` for appendix content.
- Front-load the distinguishing keyword — the part that makes this page
  different from its neighbours — since search results and answer
  engines often truncate after the first several words.
- Must be unique site-wide. Two chapters can legitimately share the same
  print-era `title:` (e.g. Neave used `"OPTIONAL EXTRAS"` for both an
  appendix chapter and a whole appendix subsection) — their `pagetitle:`
  values must still disambiguate them by content.
- Never templated (e.g. never mechanically `"{title} | 12 Days to
  Deming"`) — write it from what the chapter actually says.

**Writing a `description`:**

- One to two sentences, written from the chapter's actual content, never
  templated or boilerplate — a generic description is worse for
  answer-engine extraction than no description at all, because engines
  discard and rewrite boilerplate anyway.
- ≤ 155 characters — a conservative project-wide cap, not a Quarto or
  Google-imposed limit — counted as Unicode characters (not bytes:
  em-dashes, curly quotes, and `σ` are multi-byte in UTF-8, so shell
  `${#var}` gives an inflated count). Verify with a proper Unicode-aware
  count, e.g. Python's `len()` on the string literal (code points, not
  grapheme clusters — fine for the plain accented characters this
  project actually uses, but would overcount a base+combining-diacritic
  sequence).
- Ends with a period, matching every existing description site-wide.

**What suppresses the site-name prefix:** setting `pagetitle:` at all is
what stops Quarto from prepending the book title (producing `<title>12
Days to Deming - Chapter Title</title>`). For appendix chapters
specifically, it *also* suppresses Quarto's automatic `"Appendix A — "` /
`"Appendix C — "` chapter-lettering prefix — confirmed by direct
render-and-inspect. No Lua filter is involved in either suppression; this
is native `pagetitle:` behaviour, not a workaround, so there is no
`filters/title-prefix.lua` to maintain alongside
`filters/reading-time.lua`.

**Quarto version:** production and CI are pinned to Quarto **1.10.18**
(see #514), declared once in `.github/actions/setup-r-quarto/action.yml`
alongside the R and Pandoc versions (#861), matching current local dev environments — there is no
version skew to account for here anymore.

**`format.html.title-prefix: ""` in `_quarto.yml` is load-bearing.**
Quarto's book/website HTML template renders `<title>` as
`$pagetitle$$if(title-prefix)$ – $title-prefix$$endif$`
(`formats/html/pandoc/metadata.html`). On the old pinned version
(1.4.549), `title-prefix` was effectively empty by default for book
projects, so setting `pagetitle:` alone was sufficient to produce a bare
`<title>` with no site name attached. That default changed somewhere
between 1.4 and 1.10: without the explicit override, every page's
`<title>` gained a mechanical `" – 12 Days to Deming"` suffix — exactly
the templated, non-unique tail the pagetitle epic (#497) was written to
avoid, and a regression only caught by diffing a real render against
production output, not by reading the config. If this key is ever
removed (e.g. during a future Quarto upgrade "cleanup"), re-check
whether the site-name suffix has come back before assuming it's dead
code.

## _quarto.yml Structure

Each day is a `part:` with nested `chapters:`:

```yaml
- part: "Day X: The Title"
  chapters:
    - content/days/day-XX/01-first-chapter.qmd
    - content/days/day-XX/02-second-chapter.qmd
```

### `freeze: auto` and pages that read other files

The project sets `execute: freeze: auto`, so Quarto re-executes a page only
when **that page's own source** changes. Anything else a page reads at render
time can change without the page re-rendering. CI restores `_freeze/` from a
cache whose key hashes `renv.lock`, `R/**/*.R`, `R/data/**` and
`filters/**/*.lua`. A change to any of those starts from an empty `_freeze/`
and re-renders the whole book, so a page may depend on them. (Until #808 the
key had a hash-less restore fallback, so changes to those files didn't
re-render anything either.)

**Rule: if a page reads a file at render time that is neither the page itself
nor covered by that key, set `freeze: false` in its front matter**, with a
comment saying what it reads:

```yaml
execute:
  # Content assembled at render time from docs/deviations/*.md, which the
  # freeze cache key does not cover.
  freeze: false
```

`changes-from-source.qmd` is the example: it builds its log from
`docs/deviations/*.md` (#777). Choose between the two fixes by cost. Put the
input under `R/data/` (or add it to the key in all three workflows) when it
changes rarely and the page does heavy work. Use `freeze: false` when the page
is cheap to run but its input changes often, as `docs/deviations/` does.

---

## Subresource Integrity (SRI) for the Observable Plot import

`_quarto.yml`'s site-wide `header-includes` declares a `<script
type="importmap">` with an `integrity` entry pinning
`@observablehq/plot@0.6.16`, the dynamic `await import(...)` used in
`content/days/day-03/{11,12,13}*.qmd` (see #581, #597). Whenever that
pinned version bumps, the hash must be re-derived and the fix re-verified
in a real browser — a stale hash fails closed (the histogram silently
stops rendering) rather than failing loudly, so this is easy to miss:

1. Re-derive the hash:
   ```sh
   curl -s "https://cdn.jsdelivr.net/npm/@observablehq/plot@<new-version>/+esm" \
     | openssl dgst -sha384 -binary | openssl base64 -A
   ```
   Prefix the output with `sha384-` to form the full integrity value (the
   command above only prints the raw digest) — a hash missing this prefix
   fails SRI validation silently, exactly the "fails closed" failure mode
   above.
   Confirm the response still carries `Cache-Control: immutable` — if it
   doesn't, the resource no longer passes SRI's own eligibility bar and
   pinning should be reconsidered.
2. Update the version in the 5 call sites (`content/days/day-03/{11,12}
   *.qmd` have 2 each, `13-summary.qmd` has 1) and in the `integrity` map
   in `_quarto.yml`.
3. Render the 3 affected pages and verify in a real browser (not just
   markup inspection) that the import still resolves — e.g. drive the
   funnel-experiment UI to completion (click `.fe-stage-complete`) and
   confirm both histograms render. A puppeteer script is the fastest way;
   see PR for #597 for a worked example.
4. Re-run pa11y against the 3 pages — a broken import doesn't itself fail
   accessibility checks, but confirms nothing else regressed.

---

## CSS Classes

**Naming convention:** Use kebab-case for all new CSS classes (e.g. `.float-box`, `.fe-button`). Legacy snake_case classes (e.g. `.return_callout`) are retained as-is to avoid churn.

| Class | Purpose | Visual |
|-------|---------|--------|
| `.thought` | Pause for Thought or Activity that Neave prints in **green** (no commentary follows) | Green border |
| `.thought_commentary` | Pause for Thought or Activity that Neave prints in **red** (his commentary follows) | Red border |
| `.thought_commentary .collapse` | Hidden commentary revealed by button | Red background |
| `.technical_aid` | Technical Aid box | Purple background, black border, ⚙ icon |
| `.neave_note` | Author's explanatory aside | Serif font, left-aligned |
| `.deming_quote` | Inline Deming quotation highlight | Blue, bold |
| `.foreman-remark` | Red Beads foreman's dialogue | Navy italic, centered |
| `.return_callout` | Study resource (read DemDim, watch video) | Blue background, ▶ icon |
| `.principle_callout` | Quoted Deming principle (14 Points, Deadly Diseases) | Green background, ◆ icon |
| `.aside_callout` | Author's instructional aside (drawing activities, NB notes) | Green background, ✎ icon |
| `.callout-emphasis` | Key insight pull-out | Pink background, ★ icon |
| `.activity_afterthought` | Post-activity italic note | Right-aligned italic |
| `.separator` | Red/black section divider | Red bar with black border |
| `.separator_white` | Inner white space in divider | White bar |
| `.separator_blue` | Inner blue line in divider | Blue line |
| `.major_activity_title` | Major Activity heading pill | Blue rounded pill |
| `.project-plate` | First/Second Project title plate | Orange–yellow gradient in a layered frame |
| `.project-plate-sub` | Smaller "CONTINUED" line inside a plate | Block, 0.6em |
| `.float-box` | Left-floating content box | 300px, left float |
| `.float-box-right` | Right-floating content box | 300px, right float |
| `.float-box-content` | Inner styling for float boxes | Border, background, rounded |
| `.analysis_box_title` | Analysis section title | Bold, centered, 1.3em |

---

## R Functions (from `R/functions/main-functions.R`)

| Function | Purpose | Example |
|----------|---------|---------|
| `run_chart_plot(values, ...)` | Parameterised run chart (line_width, y_limits, y_breaks, y_minor_breaks, hlines, hline_labels) | `run_chart_plot(c(13, 19, 18, ...))` |
| `red_beads_control_chart(vec, LCL, UCL)` | Control chart with limits (wraps run_chart_plot) | `red_beads_control_chart(vec, 1.4, 18.2)` |
| `make_redbeads_df(day1, day2, ...)` | Build Red Beads data table | See Day 2 `06-your-turn.qmd` |
| `render_redbeads_table(df)` | Render gt table for Red Beads | `render_redbeads_table(df1)` |

---

## Interactive Element Templates

### Choosing green (`.thought`) or red (`.thought_commentary`)

The box colour follows Neave's own convention, set out on Day 1 page 15
(`content/days/day-01/05-activities.qmd`) and again on pages 20–21: **red** means
his discussion of the request follows immediately, so the reader should not
look ahead; **green** means no such discussion follows in the text. The colour
says nothing about whether the box is a Pause for Thought or an Activity —
both kinds come in both colours. Major Activities are not colour-coded in the
source; on the site they use `.thought`.

Take the colour from the source page image, not from the box kind and not
from whether the site happens to wrap the discussion in a `.collapse`. A red
box usually has its commentary behind a reveal button, but some (Activities
2–f and 7–e) print their discussion as ordinary prose after the box, and stay
red. See [#819](https://github.com/lddurbin/twelve_days_to_deming/issues/819).

### Pause for Thought or Activity (no commentary — green box)

Set `aria-label="Thought"` for a Pause for Thought and `aria-label="Activity"`
for an Activity. Red boxes use `aria-label="Commentary"` whatever their kind.

```markdown
<div class="thought" role="note" aria-label="Thought">

## PAUSE FOR THOUGHT X–y

Question text here.

```{ojs}
viewof thought_Xy = Inputs.textarea({placeholder: "Type your comments here.", rows: 10})
```

<div class="activity_afterthought">(For brief discussion see Appendix page N.)</div>
</div>
```

### Pause for Thought or Activity (with commentary — red box)

```markdown
<div class="thought_commentary" role="note" aria-label="Commentary">

## PAUSE FOR THOUGHT X–y

Question text here.

```{ojs}
viewof thought_Xy = Inputs.textarea({placeholder: "Type your comments here.", rows: 10})
```

<button class="btn btn-primary" type="button" data-bs-toggle="collapse" data-bs-target="#collapse_Xy" aria-expanded="false" aria-controls="collapse_Xy">
Click this after writing your comments
</button>

<div class="collapse" id="collapse_Xy">
Commentary text here.
</div>
</div>
```

### Activity with Text Input

Shown here as a green Activity, the common case. Use the red wrapper above
instead when the source prints the Activity in red.

```markdown
<div class="thought" role="note" aria-label="Activity">

## ACTIVITY X–y

Instructions here.

```{ojs}
viewof activity_Xy_1 = Inputs.textarea({placeholder: "Type your answer here.", rows: 5})
```
</div>
```

For single-line inputs (e.g. Red Beads foreman remarks):

```markdown
```{ojs}
viewof activity_Xy_i = Inputs.text({placeholder: "Type your comment here."})
```
```

### Download Button (end of chapter)

```markdown
```{ojs download_Xy}
import { createDownloadButton } from "../../../assets/scripts/functions.js"

createDownloadButton([
  viewof thought_Xy,
  viewof thought_Xz
], "thoughts_Xy_Xz.txt")
```
```

`createDownloadButton` renders the button and wires the click handler in one
call, so the older two-block `download_all` + `download_trigger` form (with
`downloadNotes`) is obsolete. The label `download_Xy` is the OJS chunk name —
make it unique per chapter.

### Clock (timing indicator)

There is no clock element. Neave's clock icons are not reproduced on the
page: `create_clock()` and its per-paragraph columns layout were removed in
#286 (PR #288), and calling it now fails the build. The time budget his
clocks carry is encoded instead as the `session_minutes` (and, rarely,
`session_minutes_stats0`) front-matter field, which `filters/reading-time.lua`
renders under the chapter's H1. See
[`session_minutes` — author's recommended time](#session_minutes--authors-recommended-time)
below for when and how to set it, and `assets/templates/chapter-template.qmd`
for the front-matter form.

### Technical Aid

```markdown
<div class="technical_aid" role="note" aria-label="Technical aid">
## Technical Aid N

Content with LaTeX math:

$$
\text{formula here}
$$
</div>
```

### Section Separator (end of major section)

```markdown
<div class="separator">
  <div class="separator_white">
  <div class="separator_blue"></div>
  </div>
</div>
```

### Major Activity Title

```markdown
<div class="major_activity_title">
<h1>Major Activity X–y</h1>
</div>
```

### Project Plate

Neave's FIRST PROJECT / SECOND PROJECT title plates are text, never a
cropped image (#773). Where the plate opens a section, put the class on the
heading:

```markdown
### SECOND PROJECT [CONTINUED]{.project-plate-sub} {.project-plate}
```

Where the page's h1 already carries the same words (Day 4's "THE FIRST
PROJECT", the appendix discussion pages), use a block so the plate does not
add a duplicate heading:

```markdown
::: {.project-plate}
FIRST PROJECT
:::
```

Pandoc also copies a heading's class onto the `<section>` that wraps it, so
the CSS selects `.project-plate:not(section)`; any new rule for the
component needs the same exclusion.

### Neave Note (author aside)

```markdown
<div class="neave_note">
Explanatory text in serif font.
</div>
```

Or inline: `<span class="neave_note">...</span>`

### Deming Quote (inline highlight)

```markdown
<span class="deming_quote">"Quoted text from Deming."</span>
```

### Float Box (sidebar content)

```markdown
<div class="float-box">
<div class="float-box-content">
Content in a floating sidebar box.
</div>
</div>
```

Or for right-aligned: use `class="float-box-right"`.

### Image with Lightbox

```markdown
![Description](/assets/images/day-XX/filename.png){.lightbox}
```

With alignment options:

```markdown
![Description](/assets/images/day-XX/filename.png){fig-align="center" width="80%" .lightbox}
```

### Long-Descriptions for Charts and Diagrams

Many control charts, run charts, histograms, and process diagrams in the
course carry pedagogy — the learner is supposed to *see* a pattern, a
special-cause point, a rule violation.

Two layers of text support each such image:

1. **Alt text** — always-present, the primary accessibility surface for
   screen-reader users. Says *what the image is* in ≤ 120 characters.
2. **A collapsed `<details>` block** — opt-in supplementary layer that
   says *what to see*. It is hidden behind a disclosure widget that
   readers (sighted, screen-reader, or otherwise) must actively expand,
   so it complements rather than replaces alt text. Useful for
   chart-novices, cognitively-fatigued readers, and screen-reader users
   who want the pedagogical interpretation alongside the literal alt
   text.

Pair every chart or diagram with a `<details>` block that explains what
the visual is showing, placed directly after the image:

```markdown
![Run chart of monthly sales declining from ~1000 to ~400](/assets/images/day-02/Picture%201.jpg){.lightbox}

<details>
<summary>Describe this chart</summary>

A run chart with months along the x-axis (August through December) and
sales on the y-axis. The line starts near 1000 in August, dips slightly
through September, then drops sharply in October and again in November,
ending near 400 in December.

</details>
```

**Conventions:**

- Use one of three predictable summary labels, matched to the visual
  type: **"Describe this chart"** for charts (run charts, control
  charts, histograms), **"Describe this diagram"** for non-chart
  visuals like apparatus or process flows, and **"Describe this
  table"** for pedagogically-loaded image-tables (e.g. the Red Beads
  results transparency). The fixed wording keeps the disclosure
  predictable across the site.
- Keep alt text concise (≤ 120 chars) — what the image *is*. Put the
  pedagogical *what to see* in the `<details>` body.
- Two to four sentences in the body, focused on the lesson the learner
  should take away — patterns, outliers, rule violations, trends.
- A blank line between `<summary>` and the body is required for Quarto to
  parse the markdown inside.
- For R-rendered charts (`run_chart_plot()`,
  `red_beads_control_chart()`), place the `<details>` block in raw
  markdown immediately after the closing ```` ``` ```` of the R chunk.
- **When to skip:** decorative images (portraits, icons, apparatus
  illustrations whose alt text already does the job), and pure data
  tables presented as images (the data is the data — a description
  repeating "this is a table of weekly results" adds nothing).
- **Repetitive series:** if a chapter shows the same chart with one new
  data point per step (e.g. progressive run charts), describe the first
  and note that subsequent charts add one point each. Don't restate.

### Columns Layout

```markdown
:::: {.columns}

::: {.column width="55%"}
Left column content.
:::

::: {.column width="45%"}
Right column content.
:::

::::
```

### Approvals, Acknowledgments and Information

Neave's superscript letters point to the rights record at the end of a file:
the permissions and acknowledgments for third-party photographs, diagrams and
quotations. Every source that has one (Days 1, 3, 5, 6, 7, 9 and 11, the
Appendix, and Balaji Reddie's Contributions) uses the same shape on the site
([#796](https://github.com/lddurbin/twelve_days_to_deming/issues/796)):

- **One section per Day**, at the end of the Day's last chapter file, as in
  the source. Its heading is always `##`. It is a section of the page in its
  own right, not part of the "Out-of-hours" note that often comes just before
  it. Give it `{#sec-pageN}` when the approvals page is a printed page of its
  own.
- **Neave's letters, never renumbered.** Day 1 runs a–f across six chapters.
- **The in-text marker** is the letter as a superscript link to its note,
  placed exactly where the source prints it:

  ```markdown
  ...reprint number[^a^](13-summary.qmd#approval-a){aria-label="Approvals note a"}).
  ```

- **The note** opens with the same letter carrying the target id. Then comes
  an enriched back-link to the cited page in place of Neave's bare
  "(page N)", and then his text:

  ```markdown
  ## Approvals, Acknowledgments and Information {#sec-page62}

  [^a^]{#approval-a} ([page 5, the Ford Motor Company example](02-at-the-ford-motor-company.qmd#sec-page5)) The Ford Motor Company example and diagrams are included with the approval of Bill Scherkenbach.
  ```

Don't use Quarto footnotes (`[^a]` / `[^a]:`) for these. They renumber as
1, 2, 3, and they render per chapter, not at the end of the Day.
`scripts/check-structure.sh` counts notes only in this form, against each
manifest's `approvals:` declaration. It also requires a marker linking to
every note.

A page-foot aside that is *not* lettered in the source, such as the "Epilogue"
note in Contributions, is a `{.neave_note}` div after the paragraph it
annotates, not a footnote.

---

## Accessibility Conventions

### Language attributes for non-English terms

Screen readers mispronounce foreign-language terms unless they're wrapped in a
`<span>` with a `lang` attribute telling the engine which language to use.

**When to wrap:** Any non-English word or phrase that a reader would recognise
as foreign — Japanese management terms (*kaizen*, *gemba*, *muda*), German
philosophy terms, French or Latin phrases like *raison d'être* or *sine qua
non*, etc.

**When NOT to wrap** (WCAG 3.1.2 exceptions):

- Proper names (people, places, companies — *Toyota*, *Taiichi Ohno*)
- Words fully naturalised in English — `i.e.`, `e.g.`, `etc.`, `vice versa`,
  `status quo`, `ad hoc`. These are in the vernacular; marking them as Latin
  can actually *regress* pronunciation on modern screen readers.
- Single technical terms that have become English (*café*, *résumé*)

**Syntax:**

```markdown
Deming often emphasised <span lang="ja">kaizen</span> (continuous improvement).

The French phrase <span lang="fr">raison d'être</span> captures this well.
```

Use ISO 639-1 codes: `ja` Japanese, `de` German, `fr` French, `la` Latin,
`es` Spanish.

### Glossary terms

Deming's vocabulary is heavy with terms readers may need to look up — *common
cause*, *special cause*, *PDSA cycle*, *operational definition*,
*transformation*, etc. The course resolves this in two layers:

1. An **appendix glossary** at `content/appendix/glossary.qmd` — the
   canonical, predictable lookup destination for non-linear and returning
   readers.
2. A `<dfn id="anchor-slug">term</dfn>` marker at the **first defining
   instance** in the prose. The `<dfn>` element is HTML's "this is the
   defining instance" semantic; the `id` makes the appendix page able to
   deep-link back to where the term is first taught in context.

There is no inline tooltip layer (it was removed in [#265](https://github.com/lddurbin/twelve_days_to_deming/issues/265) — the appendix
does that job better, without dotted-underline visual noise or duplication
with surrounding prose).

**Cap and audit log.** The full set of marked terms is governed by an
audit at `docs/glossary-audit.md` — capped at **~10 course-defining
terms** to prevent anchor-namespace pollution and pedagogical
short-circuiting. Don't add a new dfn (and a new glossary entry) without
first updating that document with the rationale, source location, anchor
slug, and chosen wording. The cap is the discipline; if a new candidate
is genuinely stronger than one already in the list, displace rather than
expand.

**Syntax:**

```markdown
Deming called them <dfn id="special-cause">"special" causes</dfn>.
```

Then add a matching entry to `content/appendix/glossary.qmd`, in
alphabetical order, with the same anchor slug:

```markdown
## special cause / special-cause variation {#special-cause}

Additional causes of variation that are not there all the time — one-off
happenings or temporary changes that noticeably affect how the process
behaves. Shewhart called them "assignable" causes.

[First defined in context: Day 1, "The Deming story"](../days/day-01/11-deming-story.qmd#special-cause).
```

**When to mark up:**

- The **first defining instance** of a specialised term within the course
  — that is, the chapter where Neave's prose does the defining work.
  Subsequent uses stay plain.
- Pure-prose chapters preferred — avoid wrapping terms inside Deming's own
  block quotes (`<span class="deming_quote">`), where Deming's voice
  shouldn't be tagged with editorial markup.

**When NOT to mark up:**

- Subsequent uses of an already-defined term, anywhere in the course. One
  `<dfn>` per term, course-wide; the anchor is a single canonical target.
- Inside R-emitted figures, control-chart legends, or Mermaid/DiagrammeR
  diagrams.
- Inside `<span class="deming_quote">…</span>` — leave Deming's own words
  untouched; readers expect quotations to be diplomatic transcriptions.

**Anchor-slug style:**

- Lowercase, hyphenated, no quotes or punctuation: `common-cause`, not
  `"common"-cause`.
- Stable forever once shipped — external pages and the appendix page both
  link to it.

**Definition style (in the appendix entry):**

- Two-to-three sentences. Plain language. Don't define a term using two
  more undefined terms.
- Sourced verbatim from Neave or from a Deming quote Neave reproduces. No
  paraphrase from general knowledge.

### Reading-time indicator

Every chapter is automatically annotated with an estimated reading time
injected under the H1 by `filters/reading-time.lua`. The filter counts
prose in paragraphs, list items, blockquotes, tables, and H2+ headings;
it skips `CodeBlock`, `RawBlock`, image captions, and Quarto's injected
hidden navigation/meta divs. Minutes are computed at 200 wpm and
rounded up.

The filter also detects activity content (`viewof`, `Inputs.textarea`,
`createDownloadButton`, or a `.thought` div) and appends
"+ activities" to the label so readers know that prompts, reflections,
and downloads add to the prose estimate. Output looks like:

- `~ 6 min reading` — prose-only chapter
- `~ 6 min reading + activities` — chapter with embedded widgets

Chapters with fewer than 50 prose words omit the indicator rather than
misrepresent engagement.

No per-chapter action is required — the filter is registered in
`_quarto.yml` and runs for every rendered page.

#### `session_minutes` — author's recommended time

The chapter-top reading metric is a literal text-throughput floor at
200 wpm. Neave's source PDFs also carry a clock-anchor budget per
section that records *the author's recommended time* for that section
— including reflection on the prose, time spent on figures, and any
embedded activity. The two numbers measure different things and bear
no consistent relationship; surfacing both lets a learner see both
"how long will this take me to read" and "how long did the author
intend me to spend here."

When Neave's source provides a trustworthy clock budget, set
`session_minutes` in the chapter front-matter:

```yaml
---
title: "..."
session_minutes: 35
---
```

**Rendering rules:**

- If `session_minutes` differs from the reading estimate by more than
  1 min, render both side-by-side:
  `~ 7 min reading · ~ 35 min at Neave's pace`. The aria-label (and the
  matching `title` tooltip) becomes *"About 7 minutes to read the text.
  Dr Neave's course allows about 35 minutes for this section, including
  reflection and activities."* The visible text says "Neave" for
  compactness; the tooltip says "Dr Neave", matching prose style.
- If the difference is within ±1 min, the values are within the
  combined rounding noise (our `ceil` on one side, Neave's 5-min
  clock granularity on the other) — collapse to the single-number
  reading form so the indicator doesn't imply minute-precision that
  neither number has.
- If `session_minutes` is unset, fall back to today's behaviour
  (`~ N min reading [+ activities]`).

Don't reword the indicator to "recommended" or any other unattributed
term. A live cohort participant asked what the second number meant, and
naming Neave is what fixed it — the previous wording left both the
source of the figure and the reason for the gap unstated.

#### `session_minutes_stats0` — the second clock column

Day 2 prints **two** columns of clocks per page: the left column paces
readers who self-classified as Stats-level 0 in `welcome.qmd`, the
right paces Stats-levels 1–3. The right-hand ("read everything") track
is the one that becomes `session_minutes`, because the site renders
Neave's full text for every reader — Stats-level 0 is only invited *in
the prose* to skip ahead, there's no site-side branching.

Day 3 is the other day carrying Stats-level forks in its prose, so it
may well have two columns too — but that is **unverified**. The only
Day 3 observation actually on record is a clock-and-arrow *wayfinding*
icon, explicitly noted as not a pacing clock. Confirm against the
source when Day 3's clocks are dictated rather than assuming.

Set `session_minutes_stats0:` only where the two tracks yield a
**different** session length:

```yaml
---
title: "..."
session_minutes: 45
session_minutes_stats0: 30
---
```

Renders as
`~ 12 min reading · ~ 45 min at Neave's pace (~ 30 min on Stats-level 0)`.

Expect this to be rare. A constant wall-clock offset between the two
columns cancels out of a *gap* between consecutive clocks, so the two
tracks agree wherever Stats-level 0 doesn't actually diverge from the
main path. On Day 2 they agree on 6 of the 8 settable chapters; only
`05-the-truth-the-whole-truth-and-nothing-but` (45 vs 30 — Stats-level
0 skips the three Technical Aids) and `07-some-recollections` (105 vs
90 — Stats-level 0 looks control limits up in the Appendix rather than
computing them) carry the field. Compute both tracks before assuming a
chapter needs it.

Two guards, both in `filters/reading-time.lua`:

- The value is ignored unless it differs from `session_minutes` by more
  than 1 min — same rounding-noise threshold as the primary collapse.
- The parenthetical only renders when the two-number form itself
  renders. If `session_minutes` collapsed into the single-number form,
  the Stats-level 0 figure is suppressed too rather than appearing
  beside a number that isn't shown.

Use the fixed "Stats-level 0" label rather than a per-chapter free-text
note. The two Day 2 chapters diverge for genuinely different reasons
(one skips content, one doesn't), so any specific phrasing would be
wrong on one of them — and Neave's own term is accurate for both. It
also keeps the string in the filter beside the other UI copy instead of
putting untranslated English prose into front-matter.

The two numbers are framed as **independent measures**, not as a
bracket or an additive pair. `session_minutes` may be lower than the
reading metric for chapters where the author intended a brisker pace
(e.g. `09-different`, a brief transition where Neave's gap is shorter
than 200 wpm reading would take) — that's an editorial signal, not a
display bug. Expect a wide spread: the implied wpm rate across Day 1
ranges from ~35 wpm to ~240 wpm depending on the chapter's pedagogical
weight.

**When to set it:**

- The chapter has a clock anchor *and* the next anchor (or the next
  chapter's first anchor) is in the same continuous sitting — then
  `session_minutes` = next anchor − this anchor, in minutes.
- The chapter is the day's *last* chapter and a reliable day-end clock
  exists (the day's own printed closing time, or a clock reading
  explicitly marking the end of the day) — then `session_minutes` =
  day-end time − this chapter's opening clock, using the day-end time
  in place of a next chapter's opening clock. (Precedent: Day 2's
  `postscript`, opens 4:30pm, day ends 5:00pm → `session_minutes: 30`
  — see `workflow/briefs/day-02-brief.yml`.)
- The clock data is editorially trustworthy (not a transcription artefact;
  not spanning a meal break).

**When to leave it unset:**

- No clock anchors transcribed yet for that chapter. (Neave's source PDFs carry clock
  anchors throughout Days 2-12 too — see the per-day "Outline of Today's Work" page and
  in-body corner clocks in `12-Days-to-Deming/PNGs/` — they just haven't all been read into
  the qmd files yet. "Unset" means "not yet transcribed," not "doesn't exist in the source.")
- The clock data is broken (e.g. all `12:00` placeholders).
- The gap spans a lunch or end-of-day break — the gap-time wouldn't
  reflect time-on-task.
- The chapter has the last clock of the day *and* no reliable day-end
  anchor exists to substitute for a next chapter's opening clock (see
  the day-end exception above).
- Two chapters' opening content sits under the same outline-page clock
  line (the outline's granularity is coarser than the qmd chapter
  split in places) — the earlier chapter has no measurable gap to set.
- The clock icon itself can't be read with confidence — hands sitting
  close together on some pages resist both careful zoomed visual
  reading and pixel-angle analysis (the latter is also undermined by
  contamination from adjacent icons in a tightly-packed column; see
  `workflow/briefs/day-09-brief.yml`'s clock-extraction pilot notes).
  Don't guess a value just because a line item exists on the outline —
  but don't give up on it either: crop the specific icon (same
  `magick -crop` workflow used for the confident reads), name the
  source PNG and which outline/chapter line it belongs to, and ask
  Lee to read it and report back. A human read is just as trustworthy
  as a confident automated one; only leave the anchor unset if that
  check is declined or still comes back ambiguous.

`session_minutes` is editorial, not estimated — only encode it when
Neave's source supports it. Day 1 is fully clocked from data already in
qmd history; other days are being clocked incrementally by reading
Neave's clock icons directly from the source PNGs, day by day — each
day's own brief (`workflow/briefs/day-XX-brief.yml`) is the source of
truth for which of its chapters have a trustworthy value and why, so
that record isn't duplicated here. Most days still leave the field
unset and render with the existing one-number indicator.

---

## Inter-Day Cross-References

The course text contains over 200 concrete "Day N page M" references plus a
tail of fuzzy mentions ("as we saw on Day 5", "on Day 9"). Print page numbers
no longer map cleanly onto the digitised chapter structure, so every reference
needs a judgement call on what to link to. The conventions below exist so that
work is mechanical, not per-reference reinvention.

### Anchor convention

Page anchors follow the existing pattern used throughout `content/appendix/`
and `content/days/day-01/`: **`{#sec-pageN}`**, where `N` is the print page
number of *that day*. Two placement forms are permitted:

- **Preferred — attached to a heading** that opens the print page:

  ```markdown
  ## The Deming Prize and the Nashua Corporation {#sec-page2}
  ```

- **Bare marker** on its own line, when the page starts mid-paragraph with no
  natural heading:

  ```markdown
  []{#sec-page7}
  ```

Anchors are file-scoped — `#sec-page7` in one day and `#sec-page7` in another
do **not** collide because links reference them through the file path, not
Quarto's global `@sec-` cross-reference system.

### Optional Extras anchor namespace

`content/appendix/optional-extras/` uses a second, separate anchor
convention: **`{#sec-optional-extras-page-N}`**, where `N` is the print page
number from the *Optional Extras* booklet, not from any Day. That booklet has
its own continuous page numbering (1–91) running across its six Parts (A–F),
independent of the Day page numbers used everywhere else, so it needs its own
namespace rather than reusing `{#sec-pageN}`.

Unlike `{#sec-pageN}`, each `sec-optional-extras-page-N` id is unique across
the *entire* booklet — pages are never reused between Parts. The existing
content still follows the same shape as the Day convention below: a bare
fragment only for a link within the same file, an explicit relative path for
a link to another Part:

```markdown
<!-- Same-file link within one Part -->
See [Section 3 (page 20)](#sec-optional-extras-page-20).

<!-- Cross-file link to another Part -->
See [page 84 in the Technical Section](06-part-f-technical.qmd#sec-optional-extras-page-84).
```

Link text names the destination Part (e.g. "in the Technical Section", "in
Part B of these Optional Extras") rather than giving a bare page number,
since the Part name doesn't otherwise appear anywhere in the link.

Enrichment only ever **adds** words after Neave's own; it never changes them.
Keep his numerals, dashes and phrasing exactly as printed and wrap the link
around them. If his sentence already names the destination, add nothing:

```markdown
<!-- Wrong: "20–21" → "20 to 21", "in" → ", starting in", "below" added -->
on [pages 20 to 21, starting in the discussion on Activity 3–j below](03-day-3.qmd#sec-page20).

<!-- Right: source words untouched -->
on [pages 20–21](03-day-3.qmd#sec-page20) in the discussion on Activity 3–j.
```

A link to a page range targets the **first** page of the range, never a later
one. If that page has no anchor, add it (see the decision rules below) rather
than linking mid-range. See #840.

### Link syntax

Use plain Markdown links with a `.qmd` path — Quarto rewrites the extension to
`.html` at render time, and the path resolves correctly during `quarto preview`.

Always include the explicit file path, **even for a link to another chapter
in the same day** — never link with a bare `#sec-pageN` fragment. Quarto
resolves `#sec-` ids against a book-wide index, not the current file, and
`{#sec-pageN}` is deliberately duplicated across all 12 days, so a bare
fragment can silently resolve to the wrong day's page instead of erroring.
This has already happened in production (fixed under #610).

```markdown
<!-- Same-day link, to another chapter file in the same day-NN directory -->
See [page 27](03-the-importance-of-time.qmd#sec-page27).

<!-- Cross-day link from a content/days/day-NN/ chapter -->
See [Day 4 page 20](../day-04/04-points-1-to-6.qmd#sec-page20).

<!-- Cross-day link from a content/appendix/ file -->
See [Day 2 page 16](../days/day-02/04-our-first-control-chart.qmd#sec-page16).
```

The relative path differs by source location — a bare filename when linking
to another chapter within the same day directory, `../day-NN/` when the
linking file lives in another day directory, `../days/day-NN/` when it lives
in `content/appendix/`. The audit table's `source_file` column tells you
which form to use for each row.

Do **not** use Quarto's `@sec-pageN` cross-reference syntax for inter-day links
— it is ambiguous across days because `#sec-page7` exists in multiple files.

### Decision rules for concrete refs ("Day N page M")

1. **If the target anchor already exists** → link.
2. **If the target anchor is missing but the print page maps cleanly to a
   heading** → add `{#sec-pageM}` to that heading in the target file, then link.
3. **If the print page falls mid-paragraph with no clean anchor point** → link
   to the nearest preceding anchor and note the approximation in the audit
   table (column `decision = link-approx`).
4. **If the target chapter does not yet exist in the digitised edition** (e.g.
   parts of Days 8–12 that may be restructured) → mark `decision = defer` and
   revisit once the target is in place.

### Decision rules for fuzzy mentions

- **Whole-day phrases** ("on Day 5", "we will see on Day 9") → link to the
  day's first chapter file (`../day-NN/01-*.qmd`), no anchor.
- **Temporal pointers** ("as we saw earlier", "previously", "above") → leave
  as plain text. There is no target to disambiguate.
- **Named section references** ("the Red Beads Experiment", "Point 10") →
  link if the named target has a heading; otherwise leave plain.

### Appendix combo references

Appendix prose contains combined print-era pointers like:

```markdown
*(Return to Workbook page 70 / Day 5 page 2.)*
```

Per the #195 decision (Workbook removal, Option A), strip the Workbook half
and keep the Day-page half, then apply the link rules above:

```markdown
*(Return to [Day 5 page 2](../days/day-05/02-points-7-to-14.qmd#sec-page2).)*
```

The audit table flags each occurrence so the rewrite pattern is applied
uniformly in #200/#201.

### Audit table

The authoritative list of every concrete reference lives at
`workflow/inter-day-refs.csv`. It is regenerated by
`scripts/build-interday-audit.R`, which extracts every `[Dd]ay N page M` match
from `content/` — plural ranges too (`Day 9 pages 7–8`, `Day 4 pages 18--19`),
with the range end in `target_page_end` — and auto-populates the target
columns when the target day already has `#sec-pageM` present. A range resolves
against its first page's anchor, so `anchor_present` describes page `M`. Re-run
the script after adding anchors to refresh the "anchor-needed" flags.

```bash
Rscript scripts/build-interday-audit.R
```

A 30-item fuzzy-mention spot check is appended at the bottom of the CSV
(rows with `kind = fuzzy`) to sanity-check the policy before execution.

### Bare page-mention audit (`kind = bare-page`)

Most "page N" prose in the course has no "Day N" or "Appendix" prefix at
all — Neave's own convention (spelled out in `index.qmd`'s "Page references
and call-outs" section) is that an unqualified "page N" means page N of
*whatever you're currently reading*. These bare mentions are structurally
invisible to the concrete/appendix-page passes above, which both require an
explicit prefix immediately before "page". `build-interday-audit.R`
extracts them separately into **`workflow/bare-page-refs.csv`** (a sibling
file, not merged into `inter-day-refs.csv` — same script, same
`Rscript scripts/build-interday-audit.R` command, different output shape)
with a `decision` classification per row:

- **`link`** — an anchor already exists at that page in the source day; add
  the link.
- **`anchor-needed`** — no `{#sec-pageN}` anchor exists at that page in the
  source day; one needs authoring before the link can be added.
- **`range`** — the mention spans multiple pages (`pages 19–34`); which
  page(s) to link to is an editorial call, not a mechanical one.
- **`optional-extras-page`** — the page is one of the *Optional Extras*
  booklet's, because the mention names the booklet ("page 15 of the Optional
  Extras section") or sits in one of the booklet's own chapters. It resolves
  against `{#sec-optional-extras-page-N}`, never the source day's or the
  Appendix's `{#sec-pageN}`; `anchor_present` says whether that anchor exists.
- **`external-work-candidate`** — the mention likely refers to a page in a
  *different* book (Neave's own *Out of the Crisis*-style citations,
  Wheeler, Shewhart, Walton, *DemDim*, BDA Booklets, *Statistics Tables*),
  triggered by a bracketed alternate-edition page (`page 57*[66]*`) or a
  book-title/author mention near the page number.

The `external-work-candidate` signature is a triage aid, not a final
classification — it is deliberately never auto-linked. Two real sites with
identical surface form and opposite targets:

- `content/days/day-09/02-a-system.qmd` — "Shewhart (1939, page 45)" → external.
- `content/days/day-01/03-statistics.qmd` — "Wheeler's book mentioned on
  page 5" → internal (page 5 *of this course*, where the book gets
  mentioned).

Both get flagged for human confirmation; disambiguating them is a semantic
judgement call the audit intentionally leaves to a person.

### Page-number units in `workflow/briefs/day-XX-brief.yml`

A chapter-level fallback resolver (link a bare mention to the chapter file
covering that printed page, per the brief, when no clean anchor point
exists) needs the 12 briefs' `pages:` fields to mean the same thing. They
don't, by convention family:

| Family | Days | `pages:` field is... |
|---|---|---|
| Printed-page-direct | 1, 2, **7**, 10, 11, 12 | the printed page number itself (Days 10–12 say so explicitly in a header comment; Days 1–2 say "ESTIMATED printed page numbers"; Day 7 does neither — see below) |
| File/PDF-page | 3, 4, 5, 6, 8, 9 | the source file/PDF page number — subtract 4 (front matter) to get the printed page |

Day 3's header comment documents its own family explicitly
(`printed_page = pdf_page - 4`). Days 4–6, 8–9 don't have a header comment
for it, but every chapter's per-chapter notes give both numbers ("File
pages 8–17 (doc pages 4–13)"), and the `pages:` field matches the *File*
number in each — confirmed by diffing the YAML value against the notes
across all chapters in all five files, not just the first.

**Day 7 is the outlier.** Its per-chapter notes use the same "File pages X
(doc pages Y)" phrasing as Days 4–6/8–9, which reads as the same family —
but its `pages:` field actually matches the *doc/printed* number, not the
File number (chapter 1: `pages: "1-2"` against "File pages 5-6 (doc pages
1-2)" — the YAML value is the doc pair, offset by −4 from File, confirmed
consistently across every chapter in the file). Day 7 has no header comment
warning about this, so it silently reads like its File/PDF-page neighbours
while actually belonging to the printed-page-direct family. Anyone building
or using a brief-derived resolver must special-case Day 7 (or fix its
`pages:` fields to match its neighbours) rather than trusting the
surrounding per-chapter note phrasing.

---

## Image Cropping Workflow

When a figure needs to be extracted (or re-extracted) from a source PNG:

1. **Identify** the source PNG file (e.g. `F.Day.3.13Jan20_page_019.png`)
2. **Check dimensions**: `magick identify filename.png` (typically ~2550x3300)
3. **Crop iteratively**:
   ```bash
   magick "source.png" -crop WIDTHxHEIGHT+X+Y "assets/images/day-XX/descriptive-name.png"
   ```
4. **Review** the cropped image, adjust coordinates, repeat until precise
5. **Reference** in `.qmd`:
   ```markdown
   ![Description](/assets/images/day-XX/descriptive-name.png){.lightbox}
   ```

Source PNGs at full resolution live in `12-Days-to-Deming/PNGs/` (kept around
specifically so figures can be re-cropped without re-running the PDF→PNG
conversion).
