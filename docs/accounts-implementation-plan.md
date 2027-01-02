# Accounts and saved notes — implementation plan

_Last updated: 2027-01-02_

Implementation plan for the accounts feature, following the closed groundwork epic
([#529](https://github.com/lddurbin/twelve_days_to_deming/issues/529)). It converts three
existing design notes — [`accounts-data-model.md`](accounts-data-model.md),
[`accounts-cookie-consent.md`](accounts-cookie-consent.md),
[`paid-content-repository-split.md`](paid-content-repository-split.md) — into a buildable
shape, and records one deliberate reversal of a commitment in the first of those.

The feature is narrow on purpose: **a reader can create an account and their workbook
answers follow them across devices.** Nothing else.

## 1. What is already true

Established by #529 and verified against the working tree:

| Fact | Where |
|---|---|
| Workbook answers already persist locally, keyed by a stable identity | `assets/scripts/workbook.js`, `td:workbook` |
| Key format is repo-relative path + `viewof` name | e.g. `content/days/day-06/03-activity-6b.qmd#activity_6b_pre` |
| 412 `Inputs.*` fields across 48 `.qmd` files are already keyed | #539–#544 |
| A whole-object read hook exists for sync | `getAnswers()` in `workbook.js` |
| Vercel is the chosen edge platform, with artifact-only deploy proven | #531 |
| Two Build Output API v3 payloads already ship, one with an edge function | `deploy.yml` staging job, `accessibility.yml` preview job |
| Production does **not** run on Vercel | `deploy.yml:312` rsyncs `_book/` to a shared host |

That last row is the blocker. There is nowhere on production to run a request handler, so
**the hosting cutover is a prerequisite, not a parallel track.** #529 explicitly deferred it.

## 2. The encryption decision, reversed

[`accounts-data-model.md` §3](accounts-data-model.md) committed to client-side encryption of
workbook answers, with the key derived from something only the reader's device holds. **That
commitment is withdrawn.** Workbook answers will be stored server-side in a form the operator
can technically read.

This is taking a branch §3 itself drafted: it names the fallback ("a server-side per-user key,
which the operator *could* decrypt with database and key-store access") and attaches one
condition — that the weaker guarantee be **disclosed as the weaker guarantee it actually is**,
in the note and in `privacy.qmd`, rather than left implied as the stronger one. That condition
is binding on this plan.

Three reasons, in order of weight:

1. **It is structurally incompatible with sharing.** The second feature the site wants —
   readers sharing notes with each other — cannot be built on top of answers only the writing
   device can decrypt. Under §3 as written, sharing needs an entire second mechanism running
   alongside the first. Sharing itself stays parked behind
   [#652](https://github.com/lddurbin/twelve_days_to_deming/issues/652), but the encryption
   commitment would foreclose it before that spike reports.
2. **The cost lands on the reader, not the operator.** A client-held key means a passphrase or
   a passkey, a recovery code, an unlock step on every new device, and a failure mode where
   forgetting one thing destroys the notes irrecoverably with no reset path — because any
   email-based reset would imply the server holds something sufficient to decrypt, which is
   exactly what §3 forbade. That is a heavy price for a free educational site.
3. **The threat it defends against is not the likely one.** Client-side encryption uniquely
   defends against the operator and against legal compulsion. It adds little against the
   realistic risk, which is a database breach — addressed by platform encryption at rest,
   row-level security, and credential discipline.

### What does not change

The sensitivity §3 identified is real and is not being waved away. Days 10–11 hold 194 inputs
about the reader's actual workplace and Day 12 asks for a report to a named Chief Executive.
The harm model is employment consequence, not fraud, and it does not require regulated-category
data to be serious.

The mitigation moves from cryptography to disclosure, on the principle that a reader who knows
their notes are stored can decide for themselves what to write — a choice encryption makes on
their behalf and charges them a passphrase for:

- `privacy.qmd` states plainly that notes are stored on the site's servers, that the operator
  can technically access them, and the narrow circumstances in which that would happen.
- A short line appears near activity inputs **for logged-in readers only**, at the point of
  writing rather than only in a policy page.
- Row-level security is load-bearing, not decorative — see §4.

### What is kept from the existing notes

Unchanged and not up for renegotiation in implementation PRs:

- **§1 Email only.** No display name, no organisation. Signup collects an email address and
  nothing else.
- **§2 `ap-southeast-2` (Sydney).** Chosen at project creation and not changeable afterwards.
- **§4 Export** and **§5 Deletion** — GDPR obligations, which attach to an email address alone.
- **§7 Anonymous readers are unaffected**, and the URL freeze in `CLAUDE.md`. Every one of the
  123 current URLs serves an anonymous visitor byte-identical bytes. Account routes are new
  URLs, added alongside.
- **Cookie note §1–2** — an opaque session identifier, `HttpOnly`, `Secure`, `SameSite=Lax`,
  `__Host-` prefixed, sliding 30-day idle expiry. Nothing but authentication rides on it, so
  the strictly-necessary exemption holds and no cookie banner appears.

## 3. The reader's experience

**Signing up.** Enter an email address. Click the link in the email. That is the whole flow —
no password, no passphrase, no recovery code, nothing to remember and nothing that can be
permanently lost. On arrival, any notes already saved on the device are adopted into the
account and the reader is told so, as a confirmation rather than a question.

**Returning.** The session cookie carries them for 30 idle days. After that, or on a new
device, it is the same magic link again.

**Logged out, or never signed up.** Byte-identical to today. Notes save to `localStorage`
exactly as they do now; the account link in the footer is a static link that behaves the same
for a crawler as for a reader.

## 4. Architecture

Quarto stays. The site remains a static book; accounts are one more ES module plus a handful of
own-origin functions deployed beside the static output.

```
Browser ──same-origin──> /api/*  (Vercel Edge Function)
                            │
                            ├── Supabase Auth   (magic link issue + verify)
                            └── Supabase Postgres (RLS-enforced, ap-southeast-2)
```

Four decisions worth recording:

**The browser never talks to Supabase.** All traffic goes to `/api/*` on the site's own origin.
This is not incidental — it resolves three separate conflicts at once. The CSP at
`_quarto.yml:116` is `connect-src 'self' …`, which already permits this and would otherwise
need `supabase.co` added. Supabase's browser client stores its JWT in `localStorage`, the exact
thing cookie note §2 was written to avoid. And keeping the vendor behind an own-origin boundary
means it stays swappable rather than becoming load-bearing on the client.

**The session cookie is an opaque random identifier**, resolved server-side against a `sessions`
row. That row holds a hash of the identifier, so a leaked copy of the database can't be used to
sign in, and no Supabase tokens, because the site signs its own from the user id (#691, #695,
changed 2027-01-02). A sealed/encrypted cookie carrying the tokens directly was
considered — it avoids a lookup per request — and rejected because cookie note §1 commits to
"an opaque, random session identifier and nothing else", and a lookup per request is free at
this traffic level.

**Row-level security must actually enforce.** The edge function mints a short-lived Supabase
JWT scoped to the session's user and calls PostgREST with it, rather than using the service-role
key with a `where user_id = …` clause. Service-role bypasses RLS entirely, which would make the
policies decorative — a single missing predicate in one handler would expose every reader's
notes. Under the scoped-JWT model, the database refuses the query regardless of what the
handler forgot.

**Conflict resolution is per-key last-write-wins.** `td:workbook` is a flat `{key: value}`
object with no timestamps, and `workbook.js`'s `isValidAnswers` rejects any other shape — so
changing it in place would invalidate every existing reader's store on their next load. Instead
a **parallel** `td:workbook:meta` key holds `{key: updatedAt}`, leaving `td:workbook` untouched
and backwards compatible. A key with no recorded timestamp is treated as older than the server's
copy.

**Account pages are Quarto-rendered but outside the book's nav.** A book project renders what
its `chapters:`/`appendices:` lists name; anything else is dropped from the site. Adding account
pages as chapters would put "Sign in" in the reading sidebar between Day 6 and Day 7. The
mechanism to confirm is `project: render:`, which renders a file with the project's format and
theme without placing it in the book structure. This also has to be reflected in
`scripts/generate-pa11y-urls.R`, which derives `.pa11yci.json` from the chapter list and would
otherwise leave the new routes with no accessibility coverage.

### The production Vercel project (#679)

Created on the same team as the existing staging/preview projects, matching the naming
established there:

| Setting | Value |
|---|---|
| Project name | `twelve-days-to-deming` |
| Team | `lees-projects-5b4a1017` (`team_hSkXjMnjfuh3SG292of3TunJ`) |
| Project ID | `prj_hHI1fHKOBw4xqzETztVeeXzq5MGv` |
| Framework preset | Other (none) |
| Build / install command | None — no git repo connected, no build ever runs. Deploys are always a prebuilt Build Output API v3 payload, per #680. |
| Region | Not project-configurable pre-deploy; the existing staging/preview projects observe Vercel routing edge responses through Sydney (`syd1`), per #531. |

`VERCEL_PROJECT_ID` and `VERCEL_ORG_ID` are recorded as **variables** (not secrets) on the
`production` GitHub Environment — they identify the project but aren't credentials. The
credential is `VERCEL_TOKEN`, added separately when #680 wires up the deploy job, matching the
per-environment token isolation `staging` and `preview` already use.

No DNS change and no traffic yet: `deming.leedurbin.co.nz` still points at the shared host.

## 5. Delivery

Two epics, sequential. Epic A is a prerequisite for Epic B: without it there is no server-side
execution on production.

**Epic A — Move production to Vercel.** Replace the rsync-to-shared-host deploy with a Build
Output API v3 deployment, reusing the payload assembly that already ships twice. Rewrite the
rollback model around platform instant-rollback, since `docs/ROLLBACK.md` describes restoring a
docroot with `cp -r`, which does nothing once a database is involved.

**Epic B — Saved notes on an account.** Provisioning, schema, session layer, sync, account
surface, then policy and CI coverage.

Merge sequentially, not as a fleet: `main` has `strict: true` protection and no merge queue
(#385), so concurrent PRs cascade into `BEHIND` and each needs an explicit `update-branch` and a
full CI wait.

## 6. Deliberately out of scope

- **Sharing notes between readers** — parked behind #652, which must report on the free/paid
  boundary first. This plan removes the encryption obstacle to it but does not build it.
- **Any paid surface**, and any gating of existing content. The URL freeze in `CLAUDE.md` stands.
- **Progress and ratings sync.** `engagement.js` counters were made merge-safe in #546, so this
  is cheap to add later; it is left out to keep the first release to one feature.
- **Community, profiles, display names.**

## 7. Open questions

1. **Email deliverability.** Supabase's built-in SMTP is rate-limited and explicitly not for
   production use; magic links are the entire login flow, so a real transactional sender is on
   the critical path, not an optimisation.
2. **Whether the shared host is retired or kept warm** as a fallback docroot for some period
   after DNS cuts over.
3. **Dormancy deletion (data-model §6)** needs a scheduled execution context, which the cutover
   provides for the first time. Whether it ships in the first release or immediately after is a
   sizing call, not a policy one — the 2-year commitment stands either way.

## 8. Vendor check: Supabase (#688)

Checked 2026-12-28 against Supabase's published docs, pricing, data processing agreement (DPA)
and the open-source Auth server. No project was created, so nothing here has been observed on a
live one.

**Result: go ahead with Supabase**, in `ap-southeast-2`, on the Pro plan before any real reader
signs in. No check fails outright. Two of them pass only if later issues do specific things,
listed at the end.

| Check | Result |
|---|---|
| AU region (data model §2) | Pass for the database, Auth and backups. Logs may be processed elsewhere |
| Real deletion (§5) | Pass, if the Auth audit log is kept out of the database |
| No third-party cookies (cookie note §3) | Pass, if the sign-in email links to this site and not to Supabase |
| Free-tier pausing | Rules out the Free plan for production |

### Region

- Sydney (`ap-southeast-2`) is on the [list of specific regions][sb-regions]. Pick it by name: the
  general "APAC" option deploys to Singapore.
- The region [cannot be changed][sb-regions] once the project exists. Moving means migrating to a
  new project.
- The database and the Auth service both [run in the project's region][sb-gdpr], and the
  [DPA][sb-dpa] (§6) commits to keeping database backups there too.
- **The exception is logs.** The same DPA clause lets Supabase process system logs and telemetry in
  other locations. Auth writes the reader's email address into its log on each audited event, such
  as a sign-in ([source][sb-audit-src]). Workbook answers are not part of those events. So data
  model §2's aim of avoiding the cross-border question entirely is met for stored accounts and
  answers, but not for email addresses in logs.

### Deletion

- `auth.admin.deleteUser()` [removes the row][sb-users] from `auth.users` by default, along with
  Supabase's own session records. Soft deletion is a separate option (`shouldSoftDelete`), and it is
  irreversible, so it cannot provide §5's 14-day restore window.
- A `DELETE` on our own tables is an ordinary Postgres delete. Give each table a foreign key to
  `auth.users` with `on delete cascade`, so that deleting the user clears them too.
- An access token issued before the deletion [stays valid until it expires][sb-users], which is one
  more reason for the minutes-long expiry in #695.
- **The audit log outlives the user.** Deleting a user writes an audit entry containing their email
  address ([source][sb-delete-src]). If [database storage of audit logs][sb-audit] is on, that entry
  sits in `auth.audit_log_entries` with no expiry that we found. With it off, the entry exists only
  in the external logs, which Pro [keeps for 7 days][sb-pricing].
- **Backups.** Pro keeps [7 days of daily backups][sb-backups], and point-in-time recovery, a paid
  add-on, keeps at most 28 days on the listed tiers. Either fits §5's "within 30 days". On Pro
  without the add-on, data is out of the restorable backups about 7 days after hard deletion, or
  about 21 days after the reader's request if #703 keeps the 14-day window. Two things would break
  that: keeping our own database dumps for longer, and restoring a backup without re-running the
  deletions made since it was taken.

### Cookies

The architecture in §4 makes this moot for `/api/*` calls: they go from our function to Supabase, so
nothing Supabase sets reaches the reader's browser.

**The sign-in email is the gap.** Supabase's default template links to
[`<project-ref>.supabase.co/auth/v1/verify`][sb-templates], which would send the reader's browser to
Supabase directly. That matters because Supabase sits behind Cloudflare: `api.supabase.com` set a
`__cf_bm` cookie when requested on 2026-12-28. Project hosts were not tested, and don't need to be
if the browser never visits one. The fix is supported: build the link from `{{ .TokenHash }}` so it
points at `/api/session/callback`, and verify the token from there.

`@supabase/ssr` should also stay out of the session layer. It stores the access and refresh tokens
in [its own cookies][sb-ssr], which contradicts the opaque identifier in cookie note §1.

### Pausing and cost

- Free projects are [paused after about a week][sb-pausing] of low database activity. A warning email
  goes out first, and a paused project has to be resumed by hand from the dashboard, within a year.
- While paused, sign-in and sync would both stop working. The book itself, and notes saved on the
  device, would not be affected.
- This site's sign-in traffic could easily be low enough to trigger it. A scheduled keep-alive query
  is not a good answer, because Free also has [no automatic backups][sb-pricing].
- **Pro is needed before the first real reader, not before #689.** It costs [US$25 a month][sb-pricing]
  including one project, and paid projects are never paused. Extra projects start at US$10 a month.
- Staging can stay on Free, but [not in the same organisation][sb-billing] as a Pro project. The
  allowance is two active Free projects per person, across all their organisations.

### What later issues need to do

- **#689** — Choose Sydney by name. Turn off database storage of Auth audit logs. Use the current
  keys: Supabase is [deprecating `anon` and `service_role`][sb-keys] in early 2027 in favour of
  publishable and secret keys, so the variable names in that issue are out of date.
- **#690** — Build the sign-in link from `{{ .TokenHash }}`, never `{{ .ConfirmationURL }}`.
- **#691** — Cascade every table from `auth.users`.
- **#695** — Rework the signing plan. It assumes the `SUPABASE_JWT_SECRET` shared secret, which
  Supabase [no longer recommends][sb-signing]. The replacement keys cannot be read back out of
  Supabase, so minting our own tokens means generating a key ourselves and importing it.
- **#703** — Keep the 30-day backup promise, or tighten it to match Pro's 7 days. Write down that
  restoring a backup means re-running later deletions.
- **#705** — Say that email addresses can appear in Supabase's logs, which may be processed outside
  Australia, alongside the statement that accounts and answers are stored in Sydney.

[sb-regions]: https://supabase.com/docs/guides/platform/regions
[sb-gdpr]: https://supabase.com/docs/guides/security/gdpr
[sb-dpa]: https://supabase.com/legal/dpa
[sb-audit]: https://supabase.com/docs/guides/auth/audit-logs
[sb-audit-src]: https://github.com/supabase/auth/blob/master/internal/models/audit_log_entry.go
[sb-delete-src]: https://github.com/supabase/auth/blob/master/internal/api/admin.go
[sb-users]: https://supabase.com/docs/guides/auth/managing-user-data
[sb-backups]: https://supabase.com/docs/guides/platform/backups
[sb-pricing]: https://supabase.com/pricing
[sb-templates]: https://supabase.com/docs/guides/auth/auth-email-templates
[sb-ssr]: https://supabase.com/docs/guides/auth/server-side/advanced-guide
[sb-pausing]: https://supabase.com/docs/guides/platform/free-project-pausing
[sb-billing]: https://supabase.com/docs/guides/platform/billing-on-supabase
[sb-keys]: https://supabase.com/docs/guides/getting-started/api-keys
[sb-signing]: https://supabase.com/docs/guides/auth/signing-keys
