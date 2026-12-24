# Helpers for scripts/build-interday-audit.R. Base R only: the r-tests job does
# not install stringr.

# Does a bare "page N" mention name the Optional Extras booklet itself?
#
# `before` and `after` are the text either side of the match. The qualifier has
# to be attached to the mention ("page 15 of the Optional Extras", "(page 55)
# of Part D in the Optional Extras", "Optional Extras page 81"), not merely
# nearby: Day 3 has "... Part F of the Optional Extras section. There is also
# some discussion on pages 82–84 in *ST*", where the pages are another book's.
names_optional_extras <- function(before, after) {
  qualifier_after <- paste0(
    "^\\)?,?\\s+(?:(?:of|in)\\s+Part\\s+[A-F]\\s+)?",
    "(?:of|in|from)\\s+(?:the|these)\\s+\\*{0,2}Optional Extras\\b"
  )
  qualifier_before <- "\\bOptional Extras\\*{0,2}(?:\\s+section)?,?\\s+\\(?$"
  grepl(qualifier_after, after, perl = TRUE) |
    grepl(qualifier_before, before, perl = TRUE)
}
