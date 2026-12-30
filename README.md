# 12 Days to Deming

An active-learning course based on the teachings of Dr. W. Edwards Deming, developed by Henry R. Neave.

## 📚 About This Course

**12 Days to Deming** is a comprehensive, interactive learning experience designed to introduce students to the profound wisdom and practical insights of Dr. W. Edwards Deming. Unlike traditional distance learning, this course emphasizes **active learning**—where students engage with material through immediate activities and exercises rather than passive reading.

### What Makes This Course Special

- **Active Learning Approach**: Activities are integrated throughout the learning process, not just at the end
- **Progressive Structure**: 12 "days" of learning, each designed as a full working day (6-8 hours)
- **Hands-on Projects**: Two substantial projects that help students apply Deming's principles
- **Interactive Elements**: Built-in exercises, reflections, and practical applications
- **Comprehensive Coverage**: From basic concepts to advanced applications of Deming's System of Profound Knowledge

## 🎯 Who This Course Is For, and How It's Structured

See [**What This Course Covers**](https://learndeming.org/what-this-course-covers.html) on the live site for the audience breakdown, the day-by-day structure, and the key topics — kept there rather than duplicated here so the two can't drift apart.

## 🚀 Getting Started

### Prerequisites
- No prior knowledge of Deming's work required
- Basic understanding of organizational management helpful
- Commitment to active participation and reflection

### Time Commitment
- **Recommended**: 1-2 days per week over 6-12 weeks
- **Minimum**: 1 day per week (to maintain continuity)
- **Maximum**: 3 days per week (intensive study)
- **Per session**: 6-8 hours per "day"

### Study Options
1. **Self-study**: Work through the material independently
2. **Small groups**: 2-4 people working together
3. **Medium groups**: 5-12 people with self-study + discussion meetings

## 📥 Accessing the Course Material

### Interactive Online Version
- **Live Course**: [learndeming.org](https://learndeming.org) - The interactive version with embedded activities and exercises

**Current Status**: All 12 days are fully converted from the original PDF format into the interactive experience. Dr Henry Neave reviewed this edition and, in May 2026, gave his blessing for it to be made publicly available. Accessibility improvements and activity refinements are ongoing.

**Enhanced Features in the Online Version:**
- **Reading-Time Estimates**: Each chapter shows an estimated reading time and, where Dr. Neave's source provides it, the pace he set for that section
- **Embedded Activities**: Interactive exercises and reflections integrated directly into the reading flow
- **In-page Text Inputs**: Capture your reflections, answers, and notes directly in the browser — this edition's substitute for the printable Workbook from the NZOQ PDF version
- **Responsive Design**: Optimized for desktop, tablet, and mobile devices
- **Search and Navigation**: Easy content discovery and cross-referencing
- **In-page Feedback**: A thumbs up/down at the foot of every chapter — thumbs-down opens an optional text box that sends the note straight to the maintainer, with the preferences panel's "Send email" link kept as a fallback. A separate [Share Your Experience](https://learndeming.org/share-your-experience.html) page collects testimonials with explicit consent to be quoted, and the [Privacy](https://learndeming.org/privacy.html) page sets out what is and isn't collected
- **Print-Friendly**: Clean, formatted output for printing or PDF generation
- **Accessibility**: Skip-link, reading-preferences panel (dark mode + dyslexia-friendly font), ARIA-labelled interactive elements, reduced-motion and high-contrast support — see the [Accessibility](#-accessibility) section below for the full list

### Original PDF Source

The course originated as a free PDF set hosted by the **[New Zealand Organisation for Quality (NZOQ)](https://www.nzoq.org.nz/12-days-to-deming)**, which remains the upstream source of record. Several other quality organisations mirror the same material.

This site is a respectful interactive rendering of that material — Dr. Neave's text is preserved verbatim; only the presentation has changed. Notably, the original PDF set ships a printable Workbook companion (B1–B4) for hand-written activity answers; this site replaces that flow with in-page text inputs, so there is no equivalent Workbook here. Refer to the NZOQ PDFs directly if you want to cross-reference the print edition.

### Content Integrity
**Important Note**: Both the interactive online version and PDF versions preserve Dr. Neave's original content exactly as he wrote it. No changes have been made to his teachings, examples, or explanations. The enhancements focus solely on presentation and user experience—maintaining the authentic learning journey and pedagogical flow that Dr. Neave carefully crafted. The interactive elements are designed to support and amplify his original vision, not replace or modify it.

### Study Groups
- **Online Study Groups**: The Geelong Quality Council hosts regular free online study groups led by Richard Hamilton
- **Mentorship**: Dr. Jackie Graham, who worked closely with Dr. Deming, mentors study groups
- **Local Groups**: Many quality organizations facilitate local study groups

## ♿ Accessibility

Accessibility is a first-class concern in the interactive version. Current features include:

- **Skip-to-content link**: Keyboard and screen-reader users can bypass the sidebar on every page
- **Reading preferences panel**: A persistent `Aa` button (bottom-right) opens a panel with controls for dark/light theme and the OpenDyslexic font; both preferences are remembered across sessions via `localStorage`
- **Visible focus indicators**: Keyboard focus is clearly outlined on interactive controls (`:focus-visible`) without affecting mouse users
- **ARIA labelling**: Interactive SVGs (the Funnel Experiment), data tables (cooperation activities), and Observable JS input widgets expose accessible names to assistive technology
- **Live regions**: Status updates in the Funnel Experiment are announced via `aria-live="polite"`
- **Non-colour status indicators**: Funnel-experiment state is conveyed through shape and text as well as colour, meeting WCAG 1.4.1
- **Reduced-motion support**: Animated transitions respect the `prefers-reduced-motion: reduce` media query
- **High-contrast support**: Layout and colour overrides respond to `prefers-contrast: more` so the site stays usable under OS-level high-contrast settings
- **Print-safe styling**: Decorative controls and colour overrides are suppressed in print media so hard-copy notes render cleanly

If you encounter an accessibility issue, please open a GitHub issue — a11y regressions are treated as bugs.

## 🛠 Technical Requirements

This course is built using:
- **Quarto**: For creating the interactive book
- **R**: For statistical analysis and visualizations
- **HTML/CSS/JavaScript**: For interactive elements

### Local Development
If you want to run this locally:

```bash
# Install R (4.4.0+) and Quarto
# Clone the repository
git clone https://github.com/lddurbin/twelve_days_to_deming.git
cd twelve_days_to_deming

# Restore R dependencies (uses renv for reproducible package management)
Rscript -e 'renv::restore()'

# Install the test and accessibility tooling (Node 24+)
npm ci
```

## Everyday commands

Run from the repo root. `npm run help` prints this table in the terminal.

| Command | What it does |
| --- | --- |
| `quarto preview` | Previews the book locally, reloading as you edit |
| `quarto render` | Builds the full book into `_book/`. Never run two renders at once in the same checkout |
| `quarto render --profile zh` | Builds the Chinese edition into `_book/zh/`. Run it after `quarto render`, which clears `_book/` |
| `./scripts/check-zh-build.sh` | Checks that build: every page is there and in Simplified Chinese |
| `npm test` | Runs the JavaScript tests once |
| `npm run test:watch` | Runs the JavaScript tests again on every change |
| `Rscript -e 'testthat::test_dir("tests/testthat")'` | Runs the R tests |
| `python3 -m unittest discover -s tests -p 'test_*.py'` | Runs the Python tests for the transcription tooling |
| `npm run lint:scripts` | Lints the shell scripts. Needs `shellcheck` |
| `npm run a11y:serve` | Serves the built `_book/` on port 8765 for `npm run a11y`. Leave it running in a second terminal |
| `npm run a11y` | Checks the accessibility of every page, against the running `npm run a11y:serve` |
| `Rscript scripts/generate-pa11y-urls.R` | Regenerates the list of pages `npm run a11y` checks, after adding or removing a chapter |
| `./scripts/check-structure.sh 3` | Checks Day 3's chapters against its manifest: inputs, figures, headings and approvals notes |
| `./scripts/validate-transcription.sh 3` | Compares Day 3's text with the source PDF. Needs the PDFs, which aren't in git, and updates the record in `workflow/validation/results/` |
| `./scripts/check-emphasis.py 3` | Lists italics and bold in Day 3's source PDF that the site lost. Needs the PDFs too, and updates the record in `workflow/validation/emphasis/` |
| `./scripts/check-validation-staleness.sh` | Lists recorded transcription results that predate the current checking scripts |
| `Rscript scripts/build-interday-audit.R` | Regenerates the audit of page references, `workflow/inter-day-refs.csv` and `workflow/bare-page-refs.csv` |
| `python3 scripts/zh-terms.py check` | Checks the Chinese term list, and fails if the reviewer hasn't decided every term. Add `--draft` to allow that |
| `python3 scripts/zh-terms.py build` | Builds the Chinese reviewer's form, `glossary/zh/review.html`. `apply <file>` reads back their answers |
| `Rscript scripts/zh-chapter.R prepare <page.qmd>` | Writes a brief for translating that page into Chinese: its passages, terms and style guide |
| `Rscript scripts/zh-chapter.R write <page.qmd>` | Checks the translated draft and builds the Chinese page from it. Writes nothing if anything was lost |
| `Rscript scripts/zh-chapter.R check` | Checks every translated page, and lists English that changed since it was translated |
| `./scripts/cut-release.sh <version> --dry-run` | Shows the changelog section a release would get, and changes nothing |
| `./scripts/cut-release.sh <version>` | Writes that section into `CHANGELOG.md` and stages it. Committing, tagging and publishing stay manual |

For pages outside the 12 days, such as the appendices, give the structure and transcription checks `--manifest <name>` instead of a day number, and the emphasis check just the name. Each script's opening comment has its full usage.

## 📚 Course Content

Key topics are covered on the [**What This Course Covers**](https://learndeming.org/what-this-course-covers.html) page linked above.

### Learning Approach
- **Active participation** through embedded exercises
- **Real-world applications** through projects
- **Reflection and discussion** opportunities
- **Progressive complexity** building from basics to advanced concepts

## 🎓 About the Author

**Henry R. Neave** is a distinguished educator and Deming expert who:
- Attended multiple four-day seminars with Dr. Deming
- Developed and delivered hundreds of seminars on Deming's work
- Authored *The Deming Dimension*
- Spent nearly 20 years teaching Deming's principles at the University of Nottingham
- Received Dr. Deming's permission to use his material extensively
- Received the American Society for Quality's Deming Medal (2001)
- Is an Honorary Fellow of the Chartered Quality Institute

## 🤝 Contributing

This course has benefited from contributions from many experts and practitioners. If you have suggestions for improvements or find issues, please:

1. Check existing issues first
2. Create a new issue with clear description
3. For substantial changes, consider opening a discussion first

### For Developers

All 12 days have been converted from Neave's source PDFs into interactive Quarto chapters. For ongoing edits, see [`workflow/PATTERNS.md`](workflow/PATTERNS.md) — the house-style reference covering CSS classes, R functions, interactive element templates, accessibility conventions, and inter-day cross-reference rules. The original 5-phase conversion workflow is archived at [`workflow/archive/CONVERSION_PROCESS.md`](workflow/archive/CONVERSION_PROCESS.md) for traceability.

## 📄 License and Permissions

The course content is reproduced with the explicit permission of its author, Dr Henry R. Neave, who reviewed this digital edition and authorised its public release in May 2026. The original "12 Days to Deming" materials remain freely available as PDFs from the [New Zealand Organisation for Quality (NZOQ)](https://www.nzoq.org.nz/12-days-to-deming) and other quality organisations. This interactive edition is non-commercial and is offered for educational use; please credit Dr Neave when sharing or quoting the material.

## 🌐 Live Version

The course is available online at: [learndeming.org](https://learndeming.org)

## 📞 Support

For questions about the course content or technical issues:
- Check the course materials for guidance
- Review the time management section for study tips
- Consider joining a study group for additional support
- Contact quality organizations like [NZOQ](https://www.nzoq.org.nz/12-days-to-deming) for study group information

---

*"The aim of leadership should be to improve the performance of man and machine, to improve quality, to increase output, and simultaneously to bring pride of workmanship to people."* - W. Edwards Deming 