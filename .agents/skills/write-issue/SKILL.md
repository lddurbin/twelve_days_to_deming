---
name: write-issue
description: Write or tighten a GitHub issue for this repo so its acceptance criteria can be tested before any code exists. Drafts it in the repo's format, has a fresh subagent read the draft cold to find what it leaves open, then files it and places it on the roadmap. Use whenever an issue is about to be filed or rewritten, whether Lee asks for one or another skill or a review drafts it.
---

# Write an issue

Whatever an issue leaves open, somebody guesses, and a session that guesses wrong writes the same mistake into the code and its tests. This skill finds those gaps while the issue is being written, when Lee is there to settle them.

To tighten an issue that exists, read its body **and its comments** with `gh issue view <n> --json title,body,labels,comments` and start at step 1 with its text as the draft. A comment that changed the plan gets folded into the body, so nobody has to work out which one is current.

## 1. Check the facts first

- **Look for an issue that already covers it**: `gh issue list --state all --search "<words>"`. Extending one is often better than filing another.
- **Read the code the issue describes**, so Context says what happens now, with a `file.js:line` for it. Reproduce a bug if you can, and give the input and what came out.
- **Check facts at their source**, not in an older issue:

| For | Read |
| --- | --- |
| What an account holds, and its export, deletion and retention | `docs/accounts-data-model.md` |
| The session cookie | `docs/accounts-cookie-consent.md` |
| How accounts are built, and what Supabase does and doesn't do | `docs/accounts-implementation-plan.md` |
| Published paths, what anonymous readers get, content rules, merging | `AGENTS.md` |
| What the site holds about readers today | `DATA-GOVERNANCE.md` |
| What the Vercel plan allows | `docs/firewall.md` |
| Neave's words, figures and page numbers | the source PDF |

- **Check what a vendor does in its own docs or source** when a criterion depends on it. A plan that the vendor can't do reads just as well as one it can.

## 2. Draft it

Write the draft to a file in the scratchpad, with these sections in this order:

- **`## Context`**: why it's needed, what happens now, and the evidence. Point to likely files as hints (*"Likely touches `workbook.js`"*), since code moves; the criteria are what hold.
- **`## Work`**: numbered steps.
- **`## Acceptance criteria`**: `- [ ]` lines (step 3), usually three to six. A security boundary can need more. Don't join two behaviors to keep the count down.
- **`## Notes`**: a bold lead-in, then prose. Sharp edges, what you ruled out, and what's out of scope.
- **`## Relationship`**: the epic, and what it depends on, blocks or pairs with.
- **`**Size:** S`** on the last line, matching the label.

File paths go in code spans, since relative links don't resolve in an issue. This repo is public, so no personal data: use `example.test` addresses and invented answers.

**Size it from the label's own description** (`gh label list --search size`). Split anything over `size: S` by what a person can do at the end of each part, not by layer. If it can't be split, say why in Notes.

## 3. Write criteria someone could test without asking you

Each one is a behavior, and says:

- **who**, and in what state: a reader whose session ran out yesterday, a visitor who has never signed in;
- **what they do**, or what happens;
- **what they then see, or what's saved**, exactly: the status, the row, the page they land on, the message's words when they matter;
- **its test, or why it has none**, at the end, in one of these forms:

| Form | For |
| --- | --- |
| *(Vitest: `workbook.test.js`)* | JavaScript, in `tests/` |
| *(testthat: `test-chapter.R`)* | R, in `tests/testthat/` |
| *(unittest: `test_emphasis.py`)* | Python, in `tests/` |
| *(pgTAP: `workbook_answers.test.sql`)* | database rules, in `supabase/tests/` |
| *(pa11y)* | a page's accessibility |
| *(browser)* | what only a rendered page shows |
| *(by hand: on staging)* | what needs a real inbox, device or vendor. Say where |
| *(source PDF)* | transcription |
| *(no test: a document)* | a document, or a workflow, copy or styling: name which |

The file may be one that doesn't exist yet. When every test in an issue is in one file, name it once above the list and end each line with the tool alone: *(Vitest)*.

And across the set:

- **One behavior per line.** "And" between two outcomes is usually two criteria.
- **Name real values**: the input and the exact result, worked out from the rule, never copied from what the code prints. Pick one just each side of a limit, so a fix that overshoots fails too. "A number" isn't a value; `3`, `0` and `2.5` are.
- **A permission has both sides**: who can, and who's refused, and what refusal looks like (an error, or no rows).
- **The edges that matter are named**: empty, `null`, zero, a repeat, two at once, the call that fails. Say what happens at each, or in Notes that it's out of scope.
- **What must stay true is a criterion too**, when the change sits close enough to break it. Anonymous readers getting the same bytes is the usual one.
- **"Each", "every" and "all" are spelled out**: which routes, rows, days or pages, and which are left alone.
- **An existing test that has to change is named in Notes**, with why.
- **Describe the behavior, not the code.** Name a function, table or file only when it's already there or the issue fixes its name, so that a test can call it.

| Instead of | Write |
| --- | --- |
| Round-trip a string, a number and a `null` | The answers `"3"`, `3` and `null` come back as a string, a number and `null` *(pgTAP: `workbook_answers.test.sql`)* |
| The callback handles bad tokens | Opening a used link shows "This link has expired or has already been used", with a 400 *(Vitest: `hardening.test.js`)* |
| The request endpoint is rate-limited | A second request for one address within 60 seconds gets the same 200 and sends no email *(Vitest: `limits.test.js`)* |
| Tests cover each of these | Leave it out: each criterion names its own test |

## 4. Have it read cold

Skip this when no criterion names an automated test. **Transcription issues are exempt**: their check is the source PDF.

Start a fresh `general-purpose` subagent for each draft, never a fork, which would carry this conversation. Give it the draft's text and this brief, and nothing else about what you meant:

> Below is a draft issue for this repo. Soon someone will write its tests from this text alone, before the code exists. Don't write files or change anything, on GitHub or here. You may read the repo for test conventions and what already exists, but don't fill a gap in the issue from what the code or another issue says: report the gap.
>
> For each acceptance criterion that names an automated test, give:
> 1. The test you'd write: its name, its setup with real values, and the exact result it expects.
> 2. Everything you had to guess to write it, and each other reading the words allow, with how the test would differ.
> 3. An implementation that's wrong but would still pass your test, if you can think of a likely one.
>
> Then list criteria that contradict each other, the Work or the Notes, criteria a correct implementation couldn't pass, and any behavior in Work that no criterion checks. Say "nothing" where there's nothing; don't invent gaps. End with the questions whose answers would change a test's result, the most important first, at most six.

Then go through what it reports, starting from its last list:

- **A test that isn't what you meant**, even one it was sure of, means the criterion reads differently from how you wrote it. Rewrite it.
- **A guess or a second reading that you can settle** from the code, the documents in step 1 or a recorded decision: write the answer into the criterion.
- **One that's a product decision**: ask Lee, with a suggestion.
- **A wrong implementation that would pass**: add the example or the refused case that catches it.
- **A gap that doesn't matter**, such as a test's variable names: leave it. Don't grow the issue to answer it.

If you rewrote a criterion's meaning, run it once more with a new subagent. After two rounds, take what's still unclear to Lee: the question is usually a decision nobody has made.

## 5. File it

**Show Lee the draft and ask before creating or changing anything on GitHub**, unless Lee has already said to file it. Say what the cold read changed, in a line or two, and give the size, labels and roadmap fields you propose. When the rewrite reverses something Lee decided earlier, say so by name. For several issues, draft them all and ask once.

```sh
gh issue create --title "<what will be true, in sentence case>" --body-file <draft> --label "size: XS" --label <others>
```

For an existing issue, use `gh issue edit <n> --body-file <draft>`. Read it again first, in case it changed since you started. Its comments stay as they are.

- **Labels**: one size, then what fits from `gh label list`.
- **An epic's sub-issue** is linked as one on GitHub (`--parent <epic>`), as well as in the Relationship section. Add it to the epic's own list and suggested order too, if it has them.
- **The roadmap** is project 5, "12 Days to Deming Roadmap". Add the issue, set Phase, Area and Iteration as Lee confirmed, then move it to sit right after the issue it's most related to, since a new item lands at the bottom. An epic gets Area "Epics" and no Iteration.

```sh
gh project item-add 5 --owner lddurbin --url <issue url> --format json --jq .id
gh project field-list 5 --owner lddurbin --format json   # field and option ids, for `gh project item-edit`
gh api graphql -f query='mutation($p:ID!,$i:ID!,$a:ID!){updateProjectV2ItemPosition(input:{projectId:$p,itemId:$i,afterId:$a}){clientMutationId}}' -f p=PVT_kwHOABVCA84Bjxro -f i=<item> -f a=<item to follow>
```

`field-list` leaves out the iterations' ids. Read them with GraphQL, and only set an issue's iteration: updating the Iteration field itself replaces its whole list.

Finish with the issue's link and anything still waiting on Lee.
