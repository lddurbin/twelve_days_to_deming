#!/usr/bin/env bash
#
# check-zh-build.sh — Checks the rendered Chinese edition in _book/zh (#1022)
#
# Usage: ./scripts/check-zh-build.sh
#   after `quarto render --profile zh`
#
# Every Chinese source must have a page, so a chapter missing from
# _quarto-zh.yml fails here. Each page must declare Simplified Chinese, show
# Quarto's Chinese interface text, and name its /zh/ address as canonical.
#
# zh-build-check.yml runs it on PRs. deploy.yml runs it on the pages it sends
# to staging, and on production's once DEPLOY_ZH is on.

set -euo pipefail
cd "$(dirname "$0")/.."

out=_book/zh
failed=0
fail() {
  echo "FAIL: $*"
  failed=1
}

# Lists each source path. Files starting with _ are Quarto includes, which get
# no page of their own.
sources() {
  find . -maxdepth 1 -name '*.zh.qmd'
  if [ -d content-zh ]; then
    find content-zh -name '*.qmd' ! -name '_*'
  fi
}

# Quarto makes this one: it redirects /zh/ to the first chapter.
[ -f "$out/index.html" ] || fail "$out/index.html is missing"

# Resource patterns in _quarto.yml can match the English build and copy it in.
[ ! -e "$out/_book" ] || fail "$out/_book exists: the English build was copied into the Chinese one"

count=0
while IFS= read -r src; do
  src=${src#./}
  rel=${src%.qmd}.html
  page=$out/$rel
  count=$((count + 1))
  if [ ! -f "$page" ]; then
    fail "$page is missing (is $src listed in _quarto-zh.yml?)"
    continue
  fi
  grep -q '<html [^>]*lang="zh-Hans"' "$page" || fail "$page doesn't declare lang=\"zh-Hans\""
  # Quarto's label for the search button.
  grep -q 'aria-label="搜索"' "$page" || fail "$page has no Chinese interface text from Quarto"
  grep -qF "<link rel=\"canonical\" href=\"https://learndeming.org/zh/$rel\">" "$page" \
    || fail "$page doesn't name https://learndeming.org/zh/$rel as canonical"
done < <(sources | sort)

[ "$count" -gt 0 ] || fail "found no Chinese sources"
[ "$failed" -eq 0 ] || exit 1
echo "Chinese build OK: $count page(s)"
