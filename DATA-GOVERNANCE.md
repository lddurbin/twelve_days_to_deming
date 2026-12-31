# Data governance

What this site holds about its readers, who receives it, who can read it and how long it's kept. It describes **what is true today**, not what's planned. [`privacy.qmd`](privacy.qmd) tells readers the same things and has to agree with it. `AGENTS.md` says when a PR must update this file.

Last checked on 2026-12-31 against the code, the vendors' own documents, and what the pages of the built site request in a browser. Anything not confirmed is marked **unverified**.

There are no accounts, no database and no server code behind `learndeming.org`, and the site sets no cookies. The reasoning for what accounts will hold is in [`docs/accounts-data-model.md`](docs/accounts-data-model.md) and [`docs/accounts-cookie-consent.md`](docs/accounts-cookie-consent.md).

## What's held, and where

### In the reader's browser

All of it is in `localStorage`, and no code on the site sends it to a server.

| Key | What it holds | Written by |
|---|---|---|
| `td:workbook` | Everything typed into the course's activities. It can be sensitive: readers write about their own workplaces. | `workbook.js` |
| `td:engagement` | Time spent reading, the dates visited, the chapters opened, the furthest day reached, and a count of activities used. Decides whether to ask for a testimonial. | `engagement.js` |
| `td:deviceId` | A random ID that labels this browser's counts in `td:engagement`. Never sent anywhere, including to analytics. | `engagement.js` |
| `td:ratings` | The thumbs up or down given to each chapter | `engagement.js` |
| `td:feedback` | Whether the testimonial request was dismissed, opened or completed, how often it was dismissed, and when last | `engagement.js` |
| `td:dyslexic-font` | The font preference | `reading-prefs.js` |
| `funnel_dice_sequence` | The dice rolls in Day 3's Funnel Experiment | `funnel-experiment.js` |
| `quarto-*` | Theme, reader mode and tab choices | Quarto |

Browsers keep this separately for each address, so some readers also have a copy at the old one, `deming.leedurbin.co.nz`. The bridge page there carries it to `learndeming.org` in the part of the link after the `#`, which browsers don't send to servers (`origin-handoff.js`).

### Outside the browser

Only what reaches the services below, and whatever readers send the maintainer by email.

## Who receives it

Each web service below receives the reader's IP address and browser user agent, because every web request carries them. The last column is what else it gets.

### Contacted by opening a page

| Service | When | What it receives |
|---|---|---|
| **Vercel** (hosting) | Every page and file on `learndeming.org` | The address requested and the referring page |
| **Simple Analytics** (`scripts.` and `queue.simpleanalyticscdn.com`) | Every page on `learndeming.org`. If the browser sends Do Not Track, the script still loads but reports nothing. | The page, referring page, campaign tags in the link, browser and operating system, screen and window size, language, time zone, time on the page, how far it was scrolled, and random IDs that aren't kept after the page closes. Also the events below. It says it [drops the IP address](https://docs.simpleanalytics.com/what-we-collect) from every request. |
| **jsDelivr** (`cdn.jsdelivr.net`), served by [Cloudflare, Fastly and Gcore](https://github.com/jsdelivr/jsdelivr/blob/master/Sub-Processors.md) | Pages with an interactive activity or a formula, which load Observable's libraries or MathJax from it | The file requested, and the site's address but not the page's |
| **SiteGround** (old host) | Every page on `deming.leedurbin.co.nz` | The address requested and the referring page. The bridge page then loads one script from `learndeming.org`, so Vercel is contacted too. |

**Analytics events** carry the day and chapter, plus the detail in brackets, and never anything the reader wrote: commentary revealed (which activity), notes downloaded, chapter rated (up or down), written feedback sent or failed, testimonial prompt shown, clicked or dismissed, testimonial link clicked, testimonial submitted, error report opened (GitHub or email), feedback email opened, dyslexia font toggled (on or off), funnel run (which rule), and cooperation table used. They all go through `track()` in `telemetry.js`.

Formula pages also ask for a script from `cdnjs.cloudflare.com`, which Quarto adds. The content security policy blocks it before any request leaves the browser.

### Contacted only when the reader chooses to

| Service | When | What it receives |
|---|---|---|
| **Web3Forms** (`api.web3forms.com`) | Sending the text box that follows a thumbs-down | The text (up to 5,000 characters), the day, the chapter and the rating, which it forwards to the maintainer's inbox. It says it [may also store](https://docs.web3forms.com/getting-started/faq.md) the IP address, user agent, time and referring address. |
| **Tally** (`tally.so`) | Following the link to the testimonial form | The answers: how the course is going, whether they may be quoted and, if given, a name, role and email address |
| **GitHub** | Following "Report it on GitHub" in the footer | The page's address and title, already filled in. A submitted report is public, under the reader's GitHub username. |
| **The maintainer's email** | "Send email" in the preferences panel, "by email" in the footer, or the link offered when Web3Forms fails | The reader's email address, what they write, and the page they were on |

Ordinary links to other sites, such as YouTube, aren't listed. Nothing is embedded from them, so they receive nothing until a reader follows one.

## Who can read it

- **Answers and reading history: only someone using that browser.** The maintainer can't read them. Scripts running on the page could, though, and Simple Analytics and jsDelivr both supply scripts. The content security policy limits which hosts scripts load from and can send to. Of the scripts from outside, only the Observable Plot import is checked against a fixed hash (see `_quarto.yml`).
- **Visitors' IP addresses: the maintainer**, in the Vercel project's Firewall tab ([`docs/firewall.md`](docs/firewall.md)) and SiteGround's access logs. They're used for traffic problems, not to follow readers.
- **Analytics: the maintainer**, in the Simple Analytics dashboard. It holds nothing that names a reader.
- **Feedback, testimonials and emails: the maintainer**, and the service that carried them.
- **GitHub reports: everyone.**

## How long it's kept

| Where | How long |
|---|---|
| The reader's browser | Until they clear the site's data. Some browsers also clear it themselves after a period without visits. |
| Vercel | The Firewall tab goes back about 24 hours, and runtime logs [one hour](https://vercel.com/docs/logs/runtime) on this plan. Vercel's [privacy notice](https://vercel.com/legal/privacy-notice) gives no period for its own copies. |
| Simple Analytics | No period stated. Held [in the Netherlands](https://www.simpleanalytics.com/privacy-policy). |
| jsDelivr | [No fixed period](https://github.com/jsdelivr/jsdelivr/blob/master/Privacy%20Policy.md): deleted once analyzed, unless needed for security, improvements or a legal duty |
| SiteGround | Access logs go back [up to 30 days](https://www.siteground.com/kb/find-website-raw-access-logs) |
| Web3Forms | [Three years](https://docs.web3forms.com/getting-started/faq.md), unless the form's settings change it. This form's setting is **unverified**. Its infrastructure is in the United States, with providers in other regions. |
| Tally | Until the maintainer deletes it, then [up to 90 days](https://tally.so/help/gdpr) in backups. Held in the EU. Whether this form deletes responses automatically is **unverified**. |
| Email | Until the maintainer deletes it. No period is set. |
| GitHub reports | Indefinitely, as public issues |

Also **unverified**: that the Vercel project exports its logs nowhere (a "drain"). Nothing in this repo sets one up.
