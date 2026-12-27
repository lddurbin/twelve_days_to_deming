library(testthat)
library(ggplot2)
library(dplyr)
library(gt)

source(here::here("R/functions/main-functions.R"))

# Parsing the whole book takes seconds, and mining it for glossary candidates
# takes longer, so the real-corpus glossary tests share one run of each
# (issue #970). Both are computed on first use, so a file that needs neither
# doesn't pay for them. Callers source the R/translation/ module they test.
.shared_corpus <- new.env()

shared_segments <- function() {
  if (is.null(.shared_corpus$segments)) {
    .shared_corpus$segments <- glossary_segments(here::here())
  }
  .shared_corpus$segments
}

shared_seed <- function() {
  read.csv(here::here("glossary", "seed-terms.csv"), stringsAsFactors = FALSE)
}

# Candidates at min_freq = 5. A test that wants a higher threshold can filter on
# `frequency`: that gives the same rows as passing the higher min_freq.
shared_candidates <- function() {
  if (is.null(.shared_corpus$candidates)) {
    .shared_corpus$candidates <-
      discover_candidates(shared_segments(), shared_seed(), min_freq = 5)
  }
  .shared_corpus$candidates
}
