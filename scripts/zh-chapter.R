#!/usr/bin/env Rscript
# zh-chapter.R
#
# Translate one page of the course into Chinese, and prove nothing was lost
# (#1024). See R/translation/chapter.R for how it works.
#
# Usage, from the repo root:
#   Rscript scripts/zh-chapter.R prepare content/days/day-05/01-introduction.qmd
#       writes workflow/zh/work/content/days/day-05/01-introduction.brief.md:
#       the page's passages, its terms and the style guide
#   Rscript scripts/zh-chapter.R write content/days/day-05/01-introduction.qmd
#       reads the translation from the .draft.txt file beside the brief, and
#       writes the Chinese page and its record in workflow/zh/passages/. If
#       anything is wrong it says what, and writes nothing
#   Rscript scripts/zh-chapter.R check [page ...]
#       checks pages already translated, or all of them
#
# A draft can hold only some of the passages if the rest are already in the
# record. That is how to correct a page: never edit it by hand.

source(file.path("R", "translation", "chapter.R"), encoding = "UTF-8")

args <- commandArgs(trailingOnly = TRUE)
command <- if (length(args)) args[1] else ""
sources <- args[-1]

say <- function(...) cat(sprintf(...), "\n", sep = "")
list_all <- function(label, items) for (item in items) say("%s: %s", label, item)

if (command == "prepare" && length(sources) == 1L) {
  paths <- zh_paths(sources)
  count <- write_brief(sources)
  say("Wrote %s (%d passages to translate)", paths$brief, count)
  say("Write the translation to %s", paths$draft)

} else if (command == "write" && length(sources) == 1L) {
  paths <- zh_paths(sources)
  if (!file.exists(paths$draft)) stop("no draft at ", paths$draft, call. = FALSE)
  zh <- as.list(read_draft(paths$draft))
  record <- read_record(paths$record)
  if (!is.null(record)) {
    saved <- match_record(record, page_passages(sources)$passages)$zh
    zh <- c(zh, saved[setdiff(names(saved), names(zh))])
  }
  result <- translate_page(sources, zh)
  list_all("warning", result$warnings)
  if (length(result$problems)) {
    list_all("error", result$problems)
    say("\n%d problem(s). Nothing was written.", length(result$problems))
    quit(status = 1L)
  }
  .write_text(result$content, paths$page)
  write_record(result, paths$record)
  say("Wrote %s and %s", paths$page, paths$record)
  if (!any(grepl(paths$page, readLines("_quarto-zh.yml"), fixed = TRUE))) {
    say("Add %s to the chapters in _quarto-zh.yml", paths$page)
  }

} else if (command == "check") {
  if (!length(sources)) sources <- translated_sources()
  failed <- 0L
  for (source in sources) {
    result <- check_page(source)
    list_all(paste("warning:", source), result$warnings)
    list_all(paste("error:", source), result$problems)
    if (length(result$problems)) failed <- failed + 1L
  }
  say("%d page(s) checked, %d with problems.", length(sources), failed)
  if (failed) quit(status = 1L)

} else {
  say("Usage: Rscript scripts/zh-chapter.R prepare|write <page.qmd>, or check [page.qmd ...]")
  quit(status = 2L)
}
