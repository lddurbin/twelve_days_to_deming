#!/usr/bin/env python3
"""Check the Chinese term list, and collect the reviewer's decisions on it.

The Chinese edition needs a native reader to settle about 70 terms, a few style
questions and the tone of the translation before any chapter is translated
(issue #1023). They don't use GitHub, so `build` makes a single HTML file they
can open in a browser and fill in, and `apply` reads back the answers it exports.

    glossary/zh/terms.csv               the terms, and the decision on each
    glossary/zh/review-questions.json   the sample passages and style questions
    glossary/zh/review-answers.json     the reviewer's answers, written by apply

Usage, from the repo root:
    python3 scripts/zh-terms.py check --draft      # before the review
    python3 scripts/zh-terms.py build              # writes glossary/zh/review.html
    python3 scripts/zh-terms.py apply answers.json
    python3 scripts/zh-terms.py check              # fails if a decision is missing
"""

import argparse
import csv
import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
ZH_DIR = REPO_ROOT / "glossary" / "zh"
TERMS = ZH_DIR / "terms.csv"
QUESTIONS = ZH_DIR / "review-questions.json"
ANSWERS = ZH_DIR / "review-answers.json"
TEMPLATE = ZH_DIR / "review-template.html"
FORM = ZH_DIR / "review.html"

MAX_ROWS = 80
COLUMNS = ["group", "term_en", "aliases", "zh_suggested", "alternatives",
           "source", "source_detail", "note_zh", "note_en", "example",
           "example_file", "decision", "approved_zh", "reviewer_notes"]
REQUIRED = ["group", "term_en", "zh_suggested", "source", "source_detail",
            "example", "example_file"]
GROUPS = {"open", "knowledge", "variation", "experiments", "management", "course"}

# Where a suggested term comes from. "ours" marks our own suggestion.
SOURCES = {"published", "translator", "reference", "ours"}
DECISIONS = {"agree", "change"}

PLACEHOLDER = "/*REVIEW_DATA*/null"


class ReviewError(Exception):
    """A problem with the term list or the answers, worded for the person fixing it."""


def read_terms(path=TERMS):
    with open(path, newline="", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        rows = list(reader)
    if reader.fieldnames != COLUMNS:
        raise ReviewError(f"{path} should have these columns, in order: {', '.join(COLUMNS)}")
    return rows


def write_terms(rows, path=TERMS):
    with open(path, "w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, COLUMNS, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def split_list(value):
    return [part.strip() for part in value.split("|") if part.strip()]


def mentions(text, phrase):
    """True if text contains phrase as whole words, in any case.

    A space and a hyphen match each other, as in R/translation/glossary-match.R.
    """
    words = [re.escape(word) for word in re.split(r"[- ]+", phrase)]
    pattern = r"(?<![A-Za-z0-9_])" + "[- ]+".join(words) + r"(?![A-Za-z0-9_])"
    return re.search(pattern, text, re.IGNORECASE) is not None


def check_terms(rows, draft=False):
    """Return a list of problems. With draft, a missing decision isn't one."""
    problems = []
    if not rows:
        problems.append("the list is empty")
    if len(rows) > MAX_ROWS:
        problems.append(f"{len(rows)} rows, but the limit is {MAX_ROWS}")

    seen = set()
    for row in rows:
        term = row["term_en"] or "(no term)"
        for column in REQUIRED:
            if not row[column].strip():
                problems.append(f"{term}: {column} is empty")
        if term.lower() in seen:
            problems.append(f"{term}: listed twice")
        seen.add(term.lower())
        if row["group"] not in GROUPS:
            problems.append(f"{term}: unknown group '{row['group']}'")
        if row["source"] not in SOURCES:
            problems.append(f"{term}: source should be one of {', '.join(sorted(SOURCES))}")
        if row["zh_suggested"] in split_list(row["alternatives"]):
            problems.append(f"{term}: the suggestion is also listed as an alternative")
        phrases = [row["term_en"], *split_list(row["aliases"])]
        if not any(mentions(row["example"], phrase) for phrase in phrases):
            problems.append(f"{term}: the example doesn't contain the term")

        decision, approved = row["decision"].strip(), row["approved_zh"].strip()
        if not decision:
            if approved:
                problems.append(f"{term}: has an approved term but no decision")
            elif not draft:
                problems.append(f"{term}: no decision yet")
        elif decision not in DECISIONS:
            problems.append(f"{term}: decision should be 'agree' or 'change', not '{decision}'")
        elif not approved:
            problems.append(f"{term}: has a decision but no approved term")
        elif (decision == "agree") != (approved == row["zh_suggested"]):
            problems.append(f"{term}: the decision is '{decision}', but the approved term "
                            f"is {approved} and the suggestion was {row['zh_suggested']}")
    return problems


def build_form(rows, questions, template):
    """Fill the template. Passage styles are left out so they can't sway the choice."""
    data = {
        "version": questions["version"],
        "terms": [{"id": row["term_en"], "group": row["group"],
                   "zh": row["zh_suggested"],
                   "alternatives": split_list(row["alternatives"]),
                   "source": row["source"], "note_zh": row["note_zh"],
                   "note_en": row["note_en"], "example": row["example"]}
                  for row in rows],
        "passages": [{"id": p["id"], "title_zh": p["title_zh"],
                      "title_en": p["title_en"], "source_en": p["source_en"],
                      "options": {key: option["zh"] for key, option in p["options"].items()}}
                     for p in questions["passages"]],
        "style": questions["style"],
    }
    if template.count(PLACEHOLDER) != 1:
        raise ReviewError(f"the template should contain {PLACEHOLDER} exactly once")
    # "</script>" inside a string would end the script early.
    blob = json.dumps(data, ensure_ascii=False).replace("</", "<\\/")
    return template.replace(PLACEHOLDER, blob)


def apply_answers(rows, questions, answers, previous=None):
    """Return (updated rows, record to keep, list of things still to settle).

    Nothing is dropped silently: an unknown id is an error, and anything
    unanswered or marked unsure is listed. An item missing from these answers
    keeps its earlier decision, from the rows or from `previous` (the record
    of the last round), so a second, partial round can't wipe the first.
    """
    previous = previous or {}
    if answers.get("version") != questions["version"]:
        raise ReviewError("these answers come from a different version of the form")

    terms = answers.get("terms", {})
    unknown = set(terms) - {row["term_en"] for row in rows}
    if unknown:
        raise ReviewError(f"answers for terms not in the list: {', '.join(sorted(unknown))}")

    updated, unsettled = [], []
    for row in rows:
        row = dict(row)
        answer = terms.get(row["term_en"], {})
        chosen = (answer.get("zh") or "").strip()
        note = (answer.get("note") or "").strip()
        if note:
            row["reviewer_notes"] = note
        if answer.get("unsure"):
            row["approved_zh"] = row["decision"] = ""
        elif chosen:
            row["approved_zh"] = chosen
            row["decision"] = "agree" if chosen == row["zh_suggested"] else "change"
        if not row["decision"]:
            unsettled.append(f"{row['term_en']}: {'unsure' if answer.get('unsure') else 'no answer'}")
        updated.append(row)

    record = {"version": questions["version"], "passages": {}, "style": {},
              "comment": (answers.get("comment") or "").strip() or previous.get("comment", "")}
    for kind, items in (("passages", questions["passages"]), ("style", questions["style"])):
        given = answers.get(kind, {})
        unknown = set(given) - {item["id"] for item in items}
        if unknown:
            raise ReviewError(f"answers for unknown {kind}: {', '.join(sorted(unknown))}")
        for item in items:
            answer = given.get(item["id"], {})
            choice = answer.get("choice")
            note = (answer.get("note") or "").strip()
            if kind == "passages":
                valid = set(item["options"])
            else:
                valid = {option["id"] for option in item["options"]}
            if choice and choice not in valid:
                raise ReviewError(f"{item['id']}: '{choice}' isn't one of the options")
            earlier = previous.get(kind, {}).get(item["id"], {})
            choice = choice or earlier.get("choice")
            if not choice:
                unsettled.append(f"{item['id']}: no answer")
            entry = {"choice": choice, "note": note or earlier.get("note", "")}
            if kind == "passages" and choice:
                entry["style"] = item["options"][choice]["style"]
            record[kind][item["id"]] = entry
    return updated, record, unsettled


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    commands = parser.add_subparsers(dest="command", required=True)
    check = commands.add_parser("check", help="check the term list")
    check.add_argument("--draft", action="store_true",
                       help="allow missing decisions, for use before the review")
    build = commands.add_parser("build", help="build the reviewer's form")
    build.add_argument("-o", "--output", type=Path, default=FORM)
    apply = commands.add_parser("apply", help="read back the reviewer's answers")
    apply.add_argument("answers", type=Path)
    args = parser.parse_args(argv)

    try:
        rows = read_terms()
        problems = check_terms(rows, draft=args.command != "check" or args.draft)
        if problems:
            raise ReviewError("glossary/zh/terms.csv has problems:\n  " + "\n  ".join(problems))
        if args.command == "check":
            decided = sum(1 for row in rows if row["decision"])
            print(f"{len(rows)} terms, {decided} decided. No problems found.")
            return 0

        questions = json.loads(QUESTIONS.read_text(encoding="utf-8"))
        if args.command == "build":
            form = build_form(rows, questions, TEMPLATE.read_text(encoding="utf-8"))
            args.output.write_text(form, encoding="utf-8")
            print(f"Wrote {args.output}")
            return 0

        answers = json.loads(args.answers.read_text(encoding="utf-8"))
        previous = json.loads(ANSWERS.read_text(encoding="utf-8")) if ANSWERS.exists() else None
        updated, record, unsettled = apply_answers(rows, questions, answers, previous)
        write_terms(updated)
        ANSWERS.write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n",
                           encoding="utf-8")
        changed = sum(1 for row in updated if row["decision"] == "change")
        decided = sum(1 for row in updated if row["decision"])
        print(f"{decided} of {len(updated)} terms decided, {changed} of them changed by the reviewer.")
        if unsettled:
            print("Still to settle with the reviewer:\n  " + "\n  ".join(unsettled))
        print("Now copy the style choices into glossary/zh/style-guide.md.")
        return 0
    except (ReviewError, json.JSONDecodeError, OSError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
