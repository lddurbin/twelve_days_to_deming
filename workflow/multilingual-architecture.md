# Multilingual architecture decision

> Status: **accepted** · Spike for issue [#320](https://github.com/lddurbin/twelve_days_to_deming/issues/320) · Scaffolding is tracked separately by [#321](https://github.com/lddurbin/twelve_days_to_deming/issues/321).
>
> Written for the French edition, which is parked. How pages are built and launched still holds for any language. The French translation method doesn't: see [Chinese edition](#chinese-edition), the current plan.

## Context

The web edition is currently English-only: `lang: en` in [_quarto.yml](../_quarto.yml#L1), one chapter list, one render, one rsync of `_book/` to `deming.leedurbin.co.nz/public_html/`. The French edition (milestone *French Edition (EN→FR)*, issues #320–#336) needs to coexist with the English source, share assets and R/JS helpers where possible, and ship from the same CI pipeline.

Quarto has no first-class "multilingual book" mode. The book project type assumes one chapter list, one language, one output directory per render. Anything multilingual is built on top of project-level **profiles** and chosen directory conventions. This spike picks the convention before #321 starts moving files.

## Constraints specific to this repo

- **Single deploy target.** [.github/workflows/deploy.yml](../.github/workflows/deploy.yml) does one `rsync -avz --delete _book/` to a single `public_html`. Any layout that produces two separate `_book/` trees has to merge them in CI before that step, or the deploy contract has to change.
- **Smoke test gates the deploy.** The same workflow asserts `_book/index.html` exists, that ≥10 HTML files were produced, and that every `content/days/day-XX/*.html` is present. The FR layout will need a parallel set of assertions or a refactored gate.
- **Frozen R outputs (two cache layers).** At the CI layer, [.github/workflows/deploy.yml](../.github/workflows/deploy.yml) caches the whole `_freeze/` directory under a key built from `renv.lock`, `R/` code and data, Lua filters and the commit SHA, falling back only to a cache with the same hash (#808). Inside `_freeze/`, Quarto stores one subdirectory per source `.qmd` (e.g. `_freeze/content/days/day-01/01-overture/`) and re-executes it only when that `.qmd`'s source changes. The two layers are independent: a CI cache miss costs a full freeze rebuild; a Quarto per-file miss costs one chunk. Whatever layout we pick has to behave well at both layers — and in particular, FR sources at distinct paths get distinct Quarto freeze entries, which is a constraint, not a feature, for cross-language reuse.
- **Cross-references.** Quarto resolves `@sec-…`, `@fig-…`, `@tbl-…` within a project. Inter-day links currently sit in [workflow/inter-day-refs.csv](inter-day-refs.csv) and are written as relative paths in `.qmd`. The FR layout must keep IDs stable so EN→FR translation doesn't break the link graph.
- **R helpers leak English strings.** `labs(y = "Loss")` at [R/functions/main-functions.R:1776](../R/functions/main-functions.R#L1776) and similar are user-facing. Issue [#324](https://github.com/lddurbin/twelve_days_to_deming/issues/324) tracks extracting these into a translatable resource; the architecture decision here just has to not preclude that.
- **Deviations log and switcher.** [docs/deviations/](../docs/deviations/) is currently per-PR-entry; the FR build needs its own surface, or the existing surface needs a `lang:` field. The switcher (#322) needs to map EN page → FR page deterministically; that's much easier when the URL paths are isomorphic.

## Options evaluated

### Option A — Quarto profiles over a mirrored `content/` tree *(chosen)*

EN sources stay where they are. FR sources live in a mirrored tree:

```
content/days/day-01/01-overture.qmd          (EN)
content-fr/days/day-01/01-overture.qmd       (FR, identical filenames)
```

…and analogously for top-level chapters (`welcome.qmd` ↔ `welcome.fr.qmd` or a top-level `fr/welcome.qmd`) and appendices.

Two profiles in the project config:

- **default profile** — current `_quarto.yml`, `lang: en`, output to `_book/`.
- **`fr` profile** (`_quarto-fr.yml`) — `lang: fr`, chapter list pointed at `content-fr/...`, `output-dir: _book/fr`.

CI runs `quarto render` then `quarto render --profile fr`, producing the merged `_book/{,fr/}` tree, and the existing single rsync ships the lot. The site lives at `/` (EN) and `/fr/` (FR).

**Pros**
- Sticks to a documented Quarto feature; no custom build orchestration beyond a second `render` line.
- Mirrored paths make the EN↔FR mapping trivial for the extract/reinject pipeline (#323), the segment-alignment tooling (#331), the switcher (#322), and pa11y parity (#334) — given any EN URL, the FR URL is `s|^/|/fr/|` *(wrong: see the address table under [Chinese edition](#language-and-addresses))*.
- Frozen R outputs naturally split because each `.qmd` is a distinct file at a distinct path; FR sources get their own `_freeze/content-fr/...` entries with no extra cache keying needed. The first FR-enabled CI run executes every FR chunk (no shared cache with EN, even for byte-identical chunks — Quarto keys per source path); subsequent runs reuse FR frozen outputs the same way EN already does.
- Cross-reference IDs (`@sec-…`, etc.) can be kept identical in EN and FR sources, so the inter-day reference graph survives translation without rewriting `inter-day-refs.csv`.
- Branch model unchanged; PRs touch EN and FR side by side, making cross-edition reviews and the deviations log straightforward.

**Cons**
- Doubles the number of `.qmd` files in the repo (~85 EN files → ~170 with FR). File-explorer overhead is real but manageable; the mirror is regular.
- Top-level English files (`index.qmd`, `welcome.qmd`, `about-this-edition.qmd`, `accessibility.qmd`, `changes-from-source.qmd`) need a parallel set under the FR profile. The cleanest expression is to move them under `content/` and `content-fr/` too, or to keep them at the root and use `.fr.qmd` siblings; either is straightforward but is a decision for #321.
- Two `quarto render` invocations roughly double the build wall time on the first FR-enabled CI run. At steady state the cost is bounded to whichever language's chunks actually changed since the previous render, because `_freeze/` persists across runs (GitHub Actions cache) and Quarto skips unchanged chunks per source path.

### Option B — Standalone `fr/` sub-project

`fr/` at the repo root is its own Quarto book project, with its own `_quarto.yml`, its own `_book/`, its own (or shared via `..`) R helpers and assets.

**Pros**
- Each project is internally simple — no profile machinery, no overrides.
- Profile-shy editors can reason about one project at a time.

**Cons**
- Two `_quarto.yml`s drift. Theme, header-includes, CSP, filters, accessibility scripts already live in [_quarto.yml](../_quarto.yml#L190-L226); keeping both copies in sync by hand is a maintenance tax we'd pay forever, and the worst failures (CSP drift, missing reading-prefs script) are silent at build time.
- Asset paths get awkward. Either FR re-references `../assets/…` (works in source but generated HTML paths and CSP `default-src 'self'` need careful sanity-checking), or assets get duplicated.
- CI has to render two projects and explicitly stitch their `_book/` outputs before the existing rsync.
- The switcher and pa11y parity work (#322, #334) gain no advantage over Option A, because URL isomorphism is just as easy to enforce.

### Option C — Long-lived `fr` branch

`main` carries EN; an `fr` branch carries the French edition.

**Pros**
- Zero changes to `main`'s layout. Editors working on EN never see FR files in their tree.

**Cons**
- The single maintainer (Lee) is doing both editions. A branch model only helps when a separate translation team owns FR — here it just creates a constant cherry-pick / rebase obligation. Every editorial improvement to EN ([docs/deviations/](../docs/deviations/) lists how often these land) would need re-application on `fr`, with diff drift each time.
- Deploys collapse: either two sites (`deming.leedurbin.co.nz` + a sibling for FR) or a manual merge dance on every deploy. Both are worse than rendering both languages from one tree.
- Pipeline work in #323–#332 (extract → translate → reinject) becomes much more painful when EN source and FR target live on different branches. Tooling has to checkout both, write to one, and the round-trip identity test (#323) crosses a branch boundary.
- Kills the switcher (#322) — there's no single deploy that can serve both editions from one origin without already-merged trees.

## Decision

**Adopt Option A: Quarto profiles over a mirrored `content-fr/` tree, with EN at `/` and FR at `/fr/` on the same deploy.**

The decisive factors are:

1. **Pipeline shape (#323–#336).** The EN↔FR pipeline issues are written assuming a deterministic per-segment mapping. Mirrored paths give that for free; the branch option destroys it; the sub-project option keeps it but adds drift surface.
2. **Single rsync stays.** The deploy contract is the one piece of infrastructure that's actively load-bearing in production — keeping it untouched means the FR rollout is reversible. (Profiles drop back to EN-only by removing the second `render` line. Branch model can't roll back without re-architecting the deploy.)
3. **Asset and theme reuse.** One `_quarto.yml` base (with profile overrides) means the CSP, the reading-prefs script, the lightbox config, and the accessibility filter are defined once and applied to both editions. Drift can't happen because there's only one source.
4. **Build cost is bounded.** Two renders, one cache, ~2x wall time worst case; near-EN-only steady state because `_freeze` saves the R-heavy chapters. Branch and sub-project options pay the same render cost and don't recoup it elsewhere.

## What this commits us to (and what it doesn't)

**This decision specifies:**

- **Where FR sources live:** in a `content-fr/` tree that mirrors `content/` symmetrically, plus `.fr.qmd` siblings for top-level chapters at the project root (e.g. `welcome.fr.qmd` next to `welcome.qmd`, `index.fr.qmd` next to `index.qmd`, and analogously for `about-this-edition`, `accessibility`, and `changes-from-source`). The mirrored `content-fr/` name gives the translation pipeline (#323, #331) a trivial `s|^content/|content-fr/|` path mapping and the switcher (#322) URL isomorphism for free (`s|^/|/fr/|`) *(wrong: see the address table under [Chinese edition](#language-and-addresses))*. The `.fr.qmd`-siblings convention for top-level chapters keeps the existing `content/` tree and every existing chapter-list reference in `_quarto.yml` untouched, avoids redirect bookkeeping for already-published EN URLs, and leaves the project root browsable as a single index of "what's at the top" for both editions.
- **How the build targets them:** two profile files, `_quarto-en.yml` and `_quarto-fr.yml`, each carrying a complete `book.chapters` list and a `lang:` value. The base `_quarto.yml` carries only the shared config (theme, CSP header-includes, format settings, filters, page-footer) and declares `profile: { default: en }`, so `quarto render` (no flag) continues to behave exactly as the EN-only build did before #401. The FR build is `quarto render --profile fr` and lands in `output-dir: _book/fr`.
- **What ships:** one `_book/` tree containing `_book/index.html` (EN root) and `_book/fr/index.html` (FR root, a Quarto-generated redirect to `_book/fr/index.fr.html`). The existing rsync ships both. The deploy smoke test grows a parallel set of assertions for `_book/fr/content-fr/...` (the FR content tree).

**This decision does not specify** — these belong to #321 and downstream tickets:

- Switcher UI (#322).
- The extract/reinject toolchain (#323).
- Glossary, MT/LLM adapters, alignment, parity (#326–#334).
- Whether `R/` helpers gain a `lang` argument or load strings from an external table (#324).

## Deployment and launch (the `DEPLOY_FR` gate)

FR content lands on `main` continuously as it's built, but **production stays EN-only until the edition is complete** — the French edition launches in one shot, not page-by-page. This is enforced by a single repository variable rather than a long-lived branch (decided on #404, implementing #396).

**How the gate works.** Because FR is physically isolated (`content-fr/`, `_quarto-fr.yml`, `index.fr.qmd`) and the EN production render never reads those paths, merging FR work to `main` cannot change the live EN site. The *only* thing that puts FR in production is the `quarto render --profile fr` step in [`deploy.yml`](../.github/workflows/deploy.yml), and that step — plus its smoke-test assertions — is gated on `if: vars.DEPLOY_FR == 'true'`. The variable defaults to absent, which evaluates falsy, so EN-only is the safe default with no variable defined.

**During development.** Every merge to `main` re-deploys EN only. FR health is verified per-PR by [`fr-build-check.yml`](../.github/workflows/fr-build-check.yml) — a path-filtered, build-only workflow (it renders `--profile fr` but never deploys), so FR breakage surfaces on the PR that causes it rather than at launch.

**To launch the FR edition** (when the content is ready):

1. Repo → **Settings → Secrets and variables → Actions → Variables → New repository variable**: name `DEPLOY_FR`, value `true`.
2. Trigger a deploy: either push/merge anything to `main`, or run the **Build and Deploy** workflow via *Actions → Build and Deploy → Run workflow* (`workflow_dispatch`).
3. The deploy renders both profiles into the merged `_book/{,fr/}` tree, the smoke test now asserts `_book/fr/index.html` and every FR content page, and the existing single rsync ships EN + FR. FR goes live at `/fr/`.

**To roll back** a launch: set `DEPLOY_FR` to `false` (or delete the variable) and trigger a deploy. Production returns to EN-only. No code change is needed to launch or roll back.

**Cost note.** The repo is public, so GitHub Actions minutes are free/unlimited on standard runners; the second build-check workflow adds no billable cost. The path filters and `concurrency: cancel-in-progress` on `fr-build-check.yml` are for latency and tidiness, not budget.

## Empirical refinements (from #401, implementation shakedown)

The initial #321 scaffold (#393's `_quarto-fr.yml` + #394's `content-fr/welcome.qmd` stub) was built against this ADR's stated assumptions about Quarto profile YAML semantics and book home-page detection. The first profile-aware build surfaced two behaviours that diverge from what the ADR implied; both are recorded here so the next person reading the ADR sees the empirical truth alongside the original reasoning.

- **Quarto profile YAML deep-merges and concatenates lists.** `QUARTO_PROFILE=fr quarto inspect` (Quarto 1.9.37) resolves `book.chapters` by concatenating the base list and the profile list, not by replacing the base list with the profile list. Putting the EN chapter list in the shared base `_quarto.yml` and an FR-specific list in `_quarto-fr.yml` therefore produces an FR build that contains *all* EN pages plus the FR pages — the FR profile additively extends rather than replaces. The fix this ADR now commits to is to move both language chapter lists out of the base entirely into `_quarto-en.yml` and `_quarto-fr.yml`, and to use Quarto's `profile.default` mechanism so unflagged `quarto render` continues to behave as the EN-only build.
- **Quarto book home pages must live at the project root.** Quarto's `isBookIndexPage` (internal in `quarto.js`) checks `target.startsWith("index.")` against the chapter's filesystem path. A file at `content-fr/index.qmd` fails the check (it starts with `content-fr/`, not `index.`); the build aborts with `Book contents must include a home page (e.g. index.md)`. A file at the project root named `index.fr.qmd` passes (it does start with `index.`). This vindicates the ADR's choice of `.fr.qmd` siblings at the project root for the home page specifically — `index.fr.qmd` is structurally load-bearing, not just convention.

These refinements do not change the four-point Decision rationale above; they tighten the "How the build targets them" and "What ships" bullets to match what Quarto actually does.

## Open questions to revisit during #321

- **R helpers with embedded labels.** Once #324 starts, the cleanest pattern is for `R/functions/*.R` to accept a language argument or read from a per-locale table. Until #324 lands, FR chapters may need to override individual `labs(...)` calls in-line. That's tolerable for the scaffold step.
- **Frozen-output reuse across languages.** Quarto keys frozen outputs by source path, so an FR `.qmd` carrying a chunk byte-identical to its EN sibling re-executes on the first FR render and is then cached separately. If build time becomes a problem, the right move is to push shared computation into `R/` helpers (preferred, and already half-done) so each `.qmd` is a thin call site; symlinking `_freeze` paths is theoretically possible but fragile and not worth attempting until measured.
- **Deviations log.** Whether `docs/deviations/` gains a `lang:` field or whether we keep a separate `docs/deviations-fr/`. Recommend the former for searchability, but it's a #321 detail.

## Chinese edition

> Decided December 2026 · Epic [#1019](https://github.com/lddurbin/twelve_days_to_deming/issues/1019), recorded under [#1020](https://github.com/lddurbin/twelve_days_to_deming/issues/1020)

The Chinese edition uses the build described above, with `zh` in place of `fr`. Where this section differs from the French sections, this one applies to Chinese.

### Language and addresses

- **Simplified Chinese**, set as `lang: zh`. Quarto turns that into `<html lang="zh-Hans">` and supplies its own Simplified Chinese interface text. Checked on 1.10.18, the version production builds with, and on every build by [`check-zh-build.sh`](../scripts/check-zh-build.sh).
- **Served under `/zh/`.** Once the edition launches, the URL policy in `AGENTS.md` applies and these addresses are permanent.
- **Traditional Chinese, if it ever comes, gets its own address.** It won't replace or share `/zh/`.

Quarto keeps the source folder in the address, so Chinese addresses aren't the English ones with `/zh` in front:

| English source | Chinese source | Chinese address |
|---|---|---|
| `content/days/day-05/01-introduction.qmd` | `content-zh/days/day-05/01-introduction.qmd` | `/zh/content-zh/days/day-05/01-introduction.html` |
| `welcome.qmd` | `welcome.zh.qmd` | `/zh/welcome.zh.html` |
| `index.qmd` | `index.zh.qmd` | `/zh/index.zh.html`, with `/zh/` redirecting to it |

The `s|^/|/fr/|` mapping given earlier in this document is therefore wrong. The language switcher, `hreflang` tags and links between editions must use the mapping in this table.

We considered removing the repeated `content-zh`. That means either renaming pages after the build, along with every link, search entry and sitemap line that points to them, or building from a rearranged copy of the repo. A shorter address isn't worth that.

### What is translated

| Translated | Stays in English for now |
|---|---|
| The 12 days | Optional Extras: `optional-extras/` and `10-optional-extras.qmd` |
| Daily appendix pages, `00-welcome.qmd` to `09-day-11.qmd` | The Balaji Reddie contributions |
| `index`, `welcome`, `about-this-edition`, `what-this-course-covers` | `11-references-and-sources.qmd` |
| `glossary.qmd` | `faq`, `concepts`, `share-your-experience` |
| `accessibility` and `privacy`, because readers should be able to read what the site stores about them | `changes-from-source`, a log of differences from Neave's English text |

A link from a Chinese page to an untranslated page goes to the English page and says it's in English ([#1028](https://github.com/lddurbin/twelve_days_to_deming/issues/1028)).

### Method

This replaces the method in #328–#336. That plan ran several translation engines on isolated passages, compared them, and translated the results back into English. Half the passages in the course are 24 words or fewer, too little context to translate well, and agreement between engines doesn't show that a translation is right.

1. **Agree the terms and tone.** A native reader approves about 70 terms and a short style guide before any chapter is translated ([#1023](https://github.com/lddurbin/twelve_days_to_deming/issues/1023)).
2. **Translate a whole chapter at a time**, using those terms. The existing extractor swaps the text and proves that no text, link or code was lost ([#1024](https://github.com/lddurbin/twelve_days_to_deming/issues/1024)).
3. **Check meaning** against the English, in a fresh session that hasn't seen the translator's reasoning.
4. **Check naturalness** from the Chinese alone, in another fresh session.
5. **Send a sample to the native reader:** for each day, at most 20 passages the checks flagged and 10 chosen at random from the rest ([#1025](https://github.com/lddurbin/twelve_days_to_deming/issues/1025)).

The random passages measure the checks. If the reader finds problems there, the checks are missing things, and the method is fixed before the next day is translated.

Day 5 goes first and is read in full. The other days are translated only if that review says to continue ([#1030](https://github.com/lddurbin/twelve_days_to_deming/issues/1030)).

**Never edit a page in `content-zh/` by hand.** [`zh-chapter.R`](../scripts/zh-chapter.R) builds it from the English page and the translations in `workflow/zh/passages/`, and the R tests fail if the two differ. To correct a page, put the corrected passages in a draft and run `write` again.

**What stops a page being written:** a missing, empty or repeated passage; a link, anchor or tag lost, added or moved out of place; a different number of headings, list items or table cells; or a number that isn't in the Chinese. If a number is right to leave out or write another way, add it to [`number-exceptions.csv`](../glossary/zh/number-exceptions.csv) with the reason. An agreed term translated another way is only a warning.

**When the English changes later,** `zh-chapter.R check` lists the passages affected. It's a warning, so it never holds up a fix to the English. `prepare` then shows which passages need translating again.

**Quotations from published books**, including Deming's, are our own translations using the agreed terms. Published Chinese translations are in copyright: use them to settle terms, not to copy from.

**The English is the source.** If translating turns up a mistake in the English, fix it there first, then translate. Translation choices go in the review records, not in `docs/deviations/`, which covers differences between the English site and Neave's PDFs.

### Saved answers

Chinese and English answers stay separate, as decided in #530. This isn't automatic: all 412 storage keys are written into the pages as their English path, such as `content/days/day-05/02-points-7-to-14.qmd#p7_owq`. Copied unchanged, both editions would read and overwrite the same answers. `zh-chapter.R` changes `content/` to `content-zh/` in each key. Nothing else in the code cells changes, apart from translated text.

### Launch

All 12 days launch together, with a `DEPLOY_ZH` variable that works as `DEPLOY_FR` does above. It's off by default, and turning it off again is the rollback. Before turning it on, move `OLDEST_TAG` in [`deploy.yml`](../.github/workflows/deploy.yml) to a tag that has `_quarto-zh.yml`, because the build can't render Chinese from an older one.

**Reading it before launch.** The staging site always has the current Chinese pages, at `https://twelve-days-to-deming-staging.vercel.app/zh/`, behind the staging username and password. `deploy.yml` renders them in a separate job, `build-zh`, and only staging downloads the result, so they never enter the files production ships. Pull-request previews don't include them, because anyone with the link can open those.

### Search

Quarto's search works in Chinese. It matches text anywhere in a page, so Chinese not having spaces between words doesn't matter, and single characters work too. Tested in Chrome on 1.10.18, with the notes from `glossary/zh/terms.csv` standing in for pages. Three things don't work:

- **Results often don't show the match.** Quarto trims the preview at a space, and Chinese has none, so a match deep in a page shows the start of that page's text, with nothing highlighted.
- **Words separated by a space** (统计 过程) only match that exact text, space included.
- **Traditional characters** don't find Simplified ones: 過程 doesn't find 过程.

### What readers are told

Every Chinese page carries a short notice, in Chinese, that covers these points:

- The translation was made with AI, and a native Mandarin speaker reviewed part of it.
- The English edition is the authority where the two differ, with a link to the same page in English.
- How to report a problem with the translation.

It must not say or suggest that Dr Neave read or approved the Chinese text. He authorised public release of the course in May 2026, having seen the English edition. The reviewer is named only if they agree to be.

### What is reused from French

| French work | Chinese edition |
|---|---|
| `prose-extract.R`, `code-string-extract.R`, `roundtrip.R` | Reused. [`chapter.R`](../R/translation/chapter.R) builds on them |
| `glossary-match.R` | Reused to find which agreed terms appear in a chapter |
| `glossary-corpus.R` | Not used. `chapter.R` searches one page at a time |
| `glossary-discover.R`, `glossary-assemble.R`, `glossary-review.R`, `glossary-lock.R`, and the scripts that run them | Not used. They build and process the 613-row French list |
| `glossary/*.csv` and `glossary/REVIEWING.md` | Not used. Chinese terms live in `glossary/zh/` |
| `_quarto-fr.yml`, `fr-build-check.yml`, `DEPLOY_FR` | Copied as a pattern |

The French files stay where they are. French could be revived with either method, but would need its own native reader.
