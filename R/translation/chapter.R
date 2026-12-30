# chapter.R
#
# Translate one page at a time into Chinese, and prove nothing was lost (#1024).
#
# prose-extract.R finds a page's passages and puts them back. This module adds
# what a whole-page translation needs around that:
#
#   write_brief()      everything a translator needs, in one file
#   translate_page()   checks a draft and builds the Chinese page from it
#   check_page()       checks a Chinese page that is already in the repo
#
# In the brief, anything that isn't text to translate becomes a marker such as
# ⟦3⟧. A link is two markers with its text between them, so the text is
# translated and the address can't be touched:
#
#   *(See [Appendix page 24](../../appendix/05-day-5.qmd#sec-page24).)*
#   *(See ⟦1⟧Appendix page 24⟦2⟧.)*
#
# .mask_inline() isn't used for prose, because it hides the text of some links
# and glossary terms, and leaves most addresses and HTML in view.
#
# The translations are kept in workflow/zh/passages/, and the page is always
# built from them and the English page. So a Chinese page is never edited by
# hand: check_page() fails if it differs from what the translations produce.
#
# scripts/zh-chapter.R is the command line for this.

.chapter_dir <- (function() {
  for (fr in rev(sys.frames())) {
    of <- tryCatch(get("ofile", envir = fr, inherits = FALSE), error = function(e) NULL)
    if (is.character(of) && length(of) == 1L && grepl("chapter[.]R$", of)) {
      return(dirname(normalizePath(of)))
    }
  }
  file.path("R", "translation")
})()
source(file.path(.chapter_dir, "prose-extract.R"))
source(file.path(.chapter_dir, "glossary-match.R"))
source(file.path(.chapter_dir, "numbers.R"), encoding = "UTF-8")

# Written as characters, not as \\x{3400}, which R rejects when the text being
# searched is plain ASCII.
.CJK <- "[\u3400-\u9FFF]"
# Chinese characters and full-width punctuation, including “ ” ‘ ’ — and ….
.CJK_OR_PUNCTUATION <- "[\u3000-\u9FFF\uFF00-\uFFEF\u2014\u2018\u2019\u201C\u201D\u2026]"
.MARKER <- "\u27E6[0-9]+\u27E7"

# Attributes whose value readers see or hear.
.TEXT_ATTRS <- c(names(.HTML_LABEL_ATTRS), "fig-alt", "fig-cap")

.has <- function(pattern, text) grepl(pattern, text, perl = TRUE)
.matches <- function(pattern, text) {
  regmatches(text, gregexpr(pattern, text, perl = TRUE))[[1]]
}

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------

#' Where a page's Chinese version, translations and working files live.
#' See "Language and addresses" in workflow/multilingual-architecture.md.
zh_paths <- function(source) {
  if (!grepl("[.]qmd$", source) || grepl("^(content-|/)|[.](zh|fr)[.]qmd$|(^|/)[.][.](/|$)", source)) {
    stop("not an English page, as a path from the repo root: ", source, call. = FALSE)
  }
  stem <- sub("[.]qmd$", "", source)
  list(
    page = if (startsWith(source, "content/")) sub("^content/", "content-zh/", source)
           else paste0(stem, ".zh.qmd"),
    record = file.path("workflow/zh/passages", paste0(stem, ".json")),
    brief = file.path("workflow/zh/work", paste0(stem, ".brief.md")),
    draft = file.path("workflow/zh/work", paste0(stem, ".draft.txt"))
  )
}

.write_text <- function(text, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeBin(charToRaw(enc2utf8(text)), path)
}

# ---------------------------------------------------------------------------
# Markers
# ---------------------------------------------------------------------------

#' Find what a translator mustn't change in `text`.
#'
#' Returns a data frame in reading order: start, end, value, and
#'   role   "open" or "close" for the two halves of a link, span or HTML
#'          element, "attr" for a tag that continues after a translated
#'          attribute value, otherwise "single"
#'   pair   the same number on both halves of a pair, otherwise 0
#'   block  TRUE if moving it within its line would change the page's structure
.protected <- function(text) {
  found <- list()
  taken <- logical(nchar(text))
  is_free <- function(from, to) !any(taken[from:to])
  add <- function(from, to, role = "single", pair = 0L, block = FALSE) {
    found[[length(found) + 1L]] <<- data.frame(
      start = from, end = to, value = substr(text, from, to),
      role = role, pair = pair, block = block
    )
    taken[from:to] <<- TRUE
  }
  each <- function(pattern, handle) {
    at <- gregexpr(pattern, text, perl = TRUE)[[1]]
    if (at[1] == -1L) return(invisible())
    ends <- at + attr(at, "match.length") - 1L
    for (k in seq_along(at)) if (is_free(at[k], ends[k])) handle(at[k], ends[k])
  }
  # Protect from:to, apart from the values of attributes that readers see.
  add_with_attrs <- function(from, to, role, pair, block) {
    pattern <- sprintf("(?<![A-Za-z0-9-])(?:%s)=([\"'])(.*?)\\1", paste(.TEXT_ATTRS, collapse = "|"))
    piece <- substr(text, from, to)
    at <- gregexpr(pattern, piece, perl = TRUE)[[1]]
    first <- from
    if (at[1] != -1L) {
      starts <- from - 1L + attr(at, "capture.start")[, 2]
      lengths <- attr(at, "capture.length")[, 2]
      for (k in which(lengths > 0L)) {
        add(first, starts[k] - 1L, if (first == from) role else "attr", if (first == from) pair else 0L, block)
        first <- starts[k] + lengths[k]
      }
    }
    add(first, to, if (first == from) role else "attr", if (first == from) pair else 0L, block)
  }
  pairs <- 0L

  for (kind in c("shortcode", "math_display")) each(.PROTECT_PATTERNS[[kind]], add)
  # Pandoc's own rule for $maths$, so that prices aren't taken for it.
  each("(?<![\\\\$])\\$(?=[^\\s$])[^$]*?(?<=\\S)\\$(?![0-9$])", add)
  for (kind in c("inline_code", "span_lang")) each(.PROTECT_PATTERNS[[kind]], add)
  each("<[^<>\\s]*(?:@|://)[^<>\\s]*>", add)

  # HTML. A tag whose other half is in another passage stays single.
  tags <- list()
  each("</?[A-Za-z][^<>]*>", function(from, to) {
    tags[[length(tags) + 1L]] <<- list(from = from, to = to, role = "single", pair = 0L)
  })
  open <- integer(0)
  for (k in seq_along(tags)) {
    tag <- substr(text, tags[[k]]$from, tags[[k]]$to)
    tags[[k]]$name <- tolower(sub("^</?([A-Za-z0-9]+).*$", "\\1", gsub("\n", " ", tag)))
    if (!startsWith(tag, "</")) {
      open <- c(open, k)
      next
    }
    same <- open[vapply(open, function(o) tags[[o]]$name == tags[[k]]$name, logical(1))]
    if (!length(same)) next
    partner <- max(same)
    pairs <- pairs + 1L
    tags[[partner]][c("role", "pair")] <- list("open", pairs)
    tags[[k]][c("role", "pair")] <- list("close", pairs)
    open <- open[open < partner]
  }
  inline <- c("a", "b", "br", "code", "dfn", "em", "i", "img", "kbd", "mark", "q",
              "s", "small", "span", "strong", "sub", "sup", "u")
  for (tag in tags) add_with_attrs(tag$from, tag$to, tag$role, tag$pair, !tag$name %in% inline)

  # Links, images and spans. Work back from the closing half to its bracket.
  chars <- strsplit(text, "", fixed = TRUE)[[1]]
  escaped <- c(FALSE, head(chars, -1L) == "\\")
  attrs <- "\\{(?:\"[^\"]*\"|[^{}\"])*\\}"
  address <- "\\((?:[^()\\s]|\\([^()\\s]*\\))*(?:\\s+\"[^\"]*\")?\\)"
  each(sprintf("(?<!\\\\)\\](?:%s(?:%s)?|%s)", address, attrs, attrs), function(from, to) {
    depth <- 1L
    at <- from - 1L
    while (at >= 1L) {
      if (!taken[at] && !escaped[at]) {
        if (chars[at] == "]") depth <- depth + 1L
        if (chars[at] == "[") depth <- depth - 1L
        if (depth == 0L) break
      }
      at <- at - 1L
    }
    if (at < 1L) return()
    pairs <<- pairs + 1L
    if (at > 1L && chars[at - 1L] == "!") add(at - 1L, at, "open", pairs)
    else add(at, at, "open", pairs)
    add_with_attrs(from, to, "close", pairs, FALSE)
  })
  # What's left in braces belongs to a heading or a block.
  each("(?<!\\\\)\\{(?:[#.][^{}]*|[^{}]*=[^{}]*)\\}", function(from, to) {
    add_with_attrs(from, to, "single", 0L, TRUE)
  })
  each("(?<![\\\\^])\\^[^\\s^]+\\^", add)
  each("(?:https?://|www\\.)[A-Za-z0-9/?=&_.%#~+:-]*[A-Za-z0-9/=&_%#~+-]", add)
  each("(?:&[A-Za-z]+;|&#[0-9]+;)+", add)

  if (!length(found)) {
    return(data.frame(start = integer(0), end = integer(0), value = character(0),
                      role = character(0), pair = integer(0), block = logical(0)))
  }
  found <- do.call(rbind, found)
  found <- found[order(found$start), ]
  rownames(found) <- NULL
  found
}

#' Replace each protected part of a segment with a marker.
#' Returns the masked text, the placeholders .unmask_inline() puts back, and
#' the .protected() table with a `marker` column.
mask_segment <- function(seg) {
  text <- as.character(seg$text)
  kind <- as.character(seg$address$kind)
  if (!kind %in% c("prose", "yaml_value")) {
    code <- .mask_code_string(text)
    at <- vapply(names(code$placeholders), function(tok) regexpr(tok, code$masked, fixed = TRUE)[1], integer(1))
    parts <- data.frame(value = vapply(code$placeholders[order(at)], function(p) p$value, ""),
                        role = rep("single", length(at)), pair = rep(0L, length(at)),
                        block = rep(FALSE, length(at)))
    masked <- code$masked
    parts$marker <- sprintf("\u27E6%d\u27E7", seq_along(at))
    for (k in seq_along(at)) masked <- sub(names(at)[order(at)][k], parts$marker[k], masked, fixed = TRUE)
  } else {
    parts <- .protected(text)
    if (kind == "yaml_value") {
      whole <- regmatches(text, regexec("^([A-Za-z_-]+:[ \\t]+([\"']?))(.*?)(\\2[ \\t]*)$", text, perl = TRUE))[[1]]
      from <- nchar(whole[2]) + 1L
      to <- nchar(whole[2]) + nchar(whole[4])
      edge <- function(start, end) {
        data.frame(start = start, end = end, value = substr(text, start, end),
                   role = "single", pair = 0L, block = TRUE)
      }
      parts <- rbind(edge(1L, from - 1L),
                     parts[parts$start >= from & parts$end <= to, ],
                     if (nchar(whole[5])) edge(to + 1L, nchar(text)))
    }
    parts$marker <- sprintf("\u27E6%d\u27E7", seq_len(nrow(parts)))
    masked <- text
    for (k in rev(seq_len(nrow(parts)))) {
      masked <- paste0(substr(masked, 1L, parts$start[k] - 1L), parts$marker[k],
                       substr(masked, parts$end[k] + 1L, nchar(masked)))
    }
  }
  list(masked = masked, parts = parts,
       placeholders = setNames(lapply(parts$value, function(v) list(value = v)), parts$marker))
}

# ---------------------------------------------------------------------------
# Passages
# ---------------------------------------------------------------------------

#' A page's passages in order. `translate` is FALSE where there's nothing to
#' translate, such as a `---` rule.
page_passages <- function(source, root = ".") {
  extraction <- extract_qmd(file.path(root, source), rel_path = source)
  passages <- lapply(extraction$segments, function(seg) {
    mask <- mask_segment(seg)
    visible <- gsub(.MARKER, " ", mask$masked, perl = TRUE)
    c(mask, list(
      id = sub("^.*?::", "", seg$id, perl = TRUE), full_id = seg$id,
      kind = as.character(seg$address$kind), text = as.character(seg$text),
      line = as.integer(seg$address$start_line),
      column = if (is.null(seg$address$start_col)) NA_integer_ else as.integer(seg$address$start_col),
      hash = digest::digest(as.character(seg$text), algo = "xxhash64", serialize = FALSE),
      visible = visible, translate = .has("[A-Za-z0-9]", visible)
    ))
  })
  names(passages) <- vapply(passages, function(p) p$id, "")
  list(source = source, extraction = extraction, passages = passages)
}

.id_list <- function(ids) paste0("\n    ", paste(ids, collapse = "\n    "))

#' Read a draft: a header line `=== id ===` before each translated passage.
#' Returns the translations named by id. Problems that would lose text stop it.
read_draft <- function(path) {
  lines <- .split_lines(.read_raw_text(path))$lines
  header <- "^===[ \\t]*(\\S+)[ \\t]*===[ \\t]*$"
  at <- which(grepl(header, lines, perl = TRUE))
  if (!length(at)) stop(path, " has no `=== id ===` lines", call. = FALSE)
  if (any(nzchar(trimws(head(lines, at[1] - 1L))))) {
    stop(path, " has text before the first `=== id ===` line", call. = FALSE)
  }
  ids <- sub(header, "\\1", lines[at], perl = TRUE)
  if (anyDuplicated(ids)) {
    stop("passages translated more than once:", .id_list(unique(ids[duplicated(ids)])), call. = FALSE)
  }
  ends <- c(at[-1] - 1L, length(lines))
  text <- mapply(function(from, to) {
    body <- lines[seq_len(length(lines)) > from & seq_len(length(lines)) <= to]
    gsub("^\\s*\n|\\s+$", "", paste(body, collapse = "\n"), perl = TRUE)
  }, at, ends)
  setNames(as.character(text), ids)
}

#' Join lines that were only wrapped. Quarto keeps the line break, and browsers
#' show it as a space, which is wrong between Chinese characters. Lines that
#' start or end a block are left alone.
join_wrapped <- function(text, block_markers = character(0)) {
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  if (length(lines) < 2L) return(text)
  quote <- "^[ \\t]*>[ \\t]?"
  starts_block <- "^[ \\t]*(?:>[ \\t]*)*(?:#{1,6}[ \\t]|(?:[-*+]|[0-9]+[.)])[ \\t]|\\||:|[-=*_ ]{3,}$|$)"
  ends_block <- "(?:\\\\|  )$|^[ \\t]*(?:>[ \\t]*)*(?:#{1,6}[ \\t]|\\||[-=*_ ]{3,}$|$)"
  edge <- function(line, side) {
    any(if (side == "start") startsWith(trimws(line), block_markers) else endsWith(trimws(line), block_markers))
  }
  out <- lines[1]
  for (line in lines[-1]) {
    last <- out[length(out)]
    if (.has(starts_block, line) || .has(ends_block, last) ||
        edge(line, "start") || edge(last, "end")) {
      out <- c(out, line)
      next
    }
    if (.has(quote, last)) line <- sub(quote, "", line, perl = TRUE)
    line <- sub("^[ \\t]+", "", line, perl = TRUE)
    last <- sub("[ \\t]+$", "", last, perl = TRUE)
    # Look past markers and asterisks for the characters that meet.
    skip <- sprintf("(?:%s|\\*)*", .MARKER)
    touches <- .has(paste0(.CJK_OR_PUNCTUATION, skip, "$"), last) ||
      .has(paste0("^", skip, .CJK_OR_PUNCTUATION), line)
    out[length(out)] <- paste0(last, if (touches) "" else " ", line)
  }
  paste(out, collapse = "\n")
}

# ---------------------------------------------------------------------------
# Checks on one passage
# ---------------------------------------------------------------------------

# A passage's block structure: headings by level, list items, table rows by
# number of cells, breaks between quoted paragraphs, and forced line breaks.
.shape <- function(text) {
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  shape <- vapply(lines, function(line) {
    body <- sub("^[ \\t]*(?:>[ \\t]*)*", "", line, perl = TRUE)
    quoted <- if (.has("^[ \\t]*>", line)) ">" else ""
    kind <- if (.has("^#{1,6}[ \\t]", body)) paste("heading", nchar(sub("^(#+).*", "\\1", body)))
      else if (.has("^[-*+][ \\t]", body)) "bullet"
      else if (.has("^[0-9]+[.)][ \\t]", body)) "numbered item"
      else if (startsWith(body, "|")) paste("table row", lengths(gregexpr("(?<!\\\\)\\|", body, perl = TRUE)))
      else if (quoted == ">" && !nzchar(body)) "break"
      else ""
    if (.has("(?:\\\\|  )$", line)) kind <- paste(kind, "line break")
    if (nzchar(kind)) paste0(quoted, kind) else quoted
  }, "", USE.NAMES = FALSE)
  # Wrapping can differ, so a run of plain lines counts once.
  shape <- shape[c(TRUE, !(shape[-1] == head(shape, -1L) & shape[-1] %in% c("", ">")))]
  shape[nzchar(shape)]
}

.marker_problems <- function(passage, zh) {
  parts <- passage$parts
  used <- .matches(.MARKER, zh)
  count <- table(factor(used, levels = unique(c(parts$marker, used))))
  lost <- setdiff(parts$marker, used)
  unknown <- setdiff(used, parts$marker)
  twice <- setdiff(names(count)[count > 1L], unknown)
  show <- function(markers) {
    paste(markers, vapply(markers, function(m) {
      value <- parts$value[match(m, parts$marker)]
      if (is.na(value)) "" else sprintf("(%s)", gsub("\n", " ", value))
    }, ""), collapse = ", ")
  }
  problems <- c(
    if (length(lost)) paste("lost", show(lost)),
    if (length(twice)) paste("used more than once:", show(twice)),
    if (length(unknown)) paste("not in the English:", paste(unknown, collapse = ", ")),
    if (.has("[\u27E6\u27E7]", gsub(.MARKER, "", zh, perl = TRUE))) "has a broken marker"
  )
  if (length(problems)) return(problems)

  # Both halves of a link or element must still wrap the text between them.
  open <- integer(0)
  order <- match(used, parts$marker)
  for (k in order) {
    if (parts$role[k] == "open") open <- c(open, parts$pair[k])
    if (parts$role[k] == "close") {
      if (!length(open) || open[length(open)] != parts$pair[k]) {
        return(sprintf("%s is out of order", show(parts$marker[k])))
      }
      open <- head(open, -1L)
    }
  }
  # An attribute's value sits between two halves of one tag.
  for (k in which(parts$role == "attr")) {
    value <- .matches(sprintf("(?s)%s(.*?)%s", parts$marker[k - 1L], parts$marker[k]), zh)
    quote <- sub("^.*(.)$", "\\1", gsub("\n", " ", parts$value[k - 1L]))
    value <- gsub(.MARKER, "", value, perl = TRUE)
    if (!length(value) || which(order == k) != which(order == k - 1L) + 1L) {
      return(sprintf("%s must come straight after the text that follows %s", show(parts$marker[k]), parts$marker[k - 1L]))
    }
    if (grepl(quote, value, fixed = TRUE)) return(sprintf("uses %s inside an attribute", quote))
    if (!nzchar(trimws(value))) return(sprintf("has nothing between %s and %s", parts$marker[k - 1L], parts$marker[k]))
  }
  # Block tags and heading anchors only work at the edge of their line.
  at_edge <- function(text, marker, side) {
    .has(sprintf(if (side == "start") "(?m)^[ \\t]*%s" else "(?m)%s[ \\t]*$", marker), text)
  }
  for (k in which(parts$block)) for (side in c("start", "end")) {
    if (at_edge(passage$masked, parts$marker[k], side) && !at_edge(zh, parts$marker[k], side)) {
      return(sprintf("%s must be at the %s of its line", show(parts$marker[k]), side))
    }
  }
  NULL
}

# A string in code must stay one string: no line break, and no quote or
# backslash that would end or change it.
.string_problems <- function(zh, quote) {
  text <- gsub(.MARKER, "", zh, perl = TRUE)
  c(if (grepl("\n", text, fixed = TRUE)) "has a line break inside a string",
    if (grepl(quote, text, fixed = TRUE)) sprintf("uses %s inside a string", quote),
    if (grepl("\\", text, fixed = TRUE)) "has a backslash inside a string",
    if (quote == "`" && grepl("${", text, fixed = TRUE)) "has ${ inside a string")
}

#' Check one translated passage. `terms` is read_terms()'s table, `exceptions`
#' read_exceptions()'s, and `quote` the quote mark around a string in code.
#' Returns list(problems, warnings).
check_passage <- function(passage, zh, terms, exceptions, quote = "\"") {
  if (!passage$translate) {
    return(list(problems = if (!identical(zh, passage$masked)) "has nothing to translate, but was changed", warnings = NULL))
  }
  if (!.has("\\S", gsub(.MARKER, "", zh, perl = TRUE))) return(list(problems = "is empty", warnings = NULL))
  problems <- .marker_problems(passage, zh)
  if (!passage$kind %in% c("prose", "yaml_value")) problems <- c(problems, .string_problems(zh, quote))
  if (passage$kind == "prose" && !identical(.shape(passage$masked), .shape(zh))) {
    describe <- function(shape) if (length(shape)) paste(shape, collapse = ", ") else "plain text"
    problems <- c(problems, sprintf("has a different structure: %s, but the English has %s",
                                    describe(.shape(zh)), describe(.shape(passage$masked))))
  }
  if (!length(problems) && passage$kind %in% c("prose", "yaml_value")) {
    # Markup typed straight into the translation is as wrong as a lost marker.
    built <- .unmask_inline(zh, passage$placeholders)
    markup <- .protected(built)$value
    expected <- .protected(passage$text)$value
    if (!identical(sort(markup), sort(expected))) {
      added <- markup[!markup %in% expected]
      problems <- paste("adds or changes markup:", paste(if (length(added)) added else markup, collapse = ", "))
    }
  }

  visible_zh <- gsub(.MARKER, " ", zh, perl = TRUE)
  missing <- missing_numbers(passage$visible, visible_zh, passage$full_id, exceptions)
  if (length(missing)) {
    problems <- c(problems, sprintf(
      "is missing %s. If that's right, add a row to glossary/zh/number-exceptions.csv for %s",
      paste(missing, collapse = ", "), passage$full_id))
  }
  absent <- terms_in(passage$visible, terms)
  absent <- absent[!vapply(absent$zh, grepl, logical(1), x = gsub("[*]", "", visible_zh), fixed = TRUE), ]
  list(problems = problems, warnings = c(
    if (nrow(absent)) sprintf("has \"%s\" but not %s%s", absent$term_en, absent$zh,
                              ifelse(absent$approved, "", " (not approved yet)")),
    if (!.has(.CJK, visible_zh) && .has("[A-Za-z]{2}", passage$visible)) "has no Chinese in it"
  ))
}

# ---------------------------------------------------------------------------
# Terms
# ---------------------------------------------------------------------------

#' The agreed terms. Until the reviewer decides one, its suggestion stands in.
read_terms <- function(root = ".") {
  terms <- read.csv(file.path(root, "glossary/zh/terms.csv"), encoding = "UTF-8",
                    colClasses = "character", na.strings = character(0))
  data.frame(term_en = terms$term_en, aliases = terms$aliases,
             approved = nzchar(terms$decision),
             zh = ifelse(nzchar(terms$approved_zh), terms$approved_zh, terms$zh_suggested),
             note = terms$reviewer_notes)
}

#' The rows of `terms` that `text` uses. Longer terms are matched first, so
#' "special cause" isn't also counted as a shorter term inside it.
terms_in <- function(text, terms) {
  text <- gsub("[*\\s]+", " ", text, perl = TRUE)
  longest <- vapply(paste(terms$term_en, terms$aliases, sep = "|"),
                    function(v) max(nchar(strsplit(v, "|", fixed = TRUE)[[1]])), integer(1))
  used <- logical(nrow(terms))
  for (k in order(-longest)) {
    pattern <- paste0("(?i)", .term_pattern(terms$term_en[k], terms$aliases[k]))
    used[k] <- .has(pattern, text)
    if (used[k]) text <- gsub(pattern, "\u27E6\u27E7", text, perl = TRUE)
  }
  terms[used, ]
}

# ---------------------------------------------------------------------------
# Building the page
# ---------------------------------------------------------------------------

# Which lines of a page are inside a code cell, fences excluded.
.in_code <- function(lines) {
  fence <- vapply(lines, .is_code_fence, logical(1), USE.NAMES = FALSE)
  cumsum(fence) %% 2L == 1L & !fence
}

# Quarto pages write each reader's saved answers under a key that starts with
# the page's path. Pointing it at content-zh/ keeps the two editions apart.
.KEY <- "([\"'`])content/([^\"'`\\s]+[.]qmd#)"
.translate_keys <- function(lines) {
  code <- .in_code(lines)
  lines[code] <- gsub(.KEY, "\\1content-zh/\\2", lines[code], perl = TRUE)
  lines
}

#' The keys a page saves answers under: the first argument of every persist().
saved_answer_keys <- function(page) {
  lines <- strsplit(page, "\n", fixed = TRUE)[[1]]
  code <- paste(lines[.in_code(lines)], collapse = "\n")
  calls <- .matches("\\bpersist\\(\\s*[^\\s,)]+", code)
  gsub("^persist\\(\\s*[\"'`]?|[\"'`]$", "", calls, perl = TRUE)
}

#' Put translations (named by passage id, with markers) into the English page.
build_page <- function(page, zh, root = ".") {
  replacements <- lapply(names(zh), function(id) {
    .unmask_inline(zh[[id]], page$passages[[id]]$placeholders)
  })
  names(replacements) <- vapply(names(zh), function(id) page$passages[[id]]$full_id, "")
  built <- reinject_qmd(file.path(root, page$source), page$extraction, replacements)
  parts <- .split_lines(built)
  .join_lines(.translate_keys(parts$lines), parts$trailing_newline)
}

# The page with the text of every passage blanked out: what's left must be the
# same in both languages.
.skeleton <- function(content) {
  path <- tempfile(fileext = ".qmd")
  on.exit(unlink(path))
  .write_text(content, path)
  extraction <- extract_qmd(path, rel_path = "page")
  ids <- vapply(extraction$segments, function(s) s$id, "")
  kinds <- vapply(extraction$segments, function(s) as.character(s$address$kind), "")
  lines <- .split_lines(reinject_qmd(path, extraction, setNames(as.list(rep("\u27E6\u27E7", length(ids))), ids)))$lines
  list(kinds = kinds, lines = .translate_keys(lines))
}

#' Compare a built page with the English page it came from.
page_problems <- function(english, chinese) {
  en <- .skeleton(english)
  zh <- .skeleton(chinese)
  problems <- NULL
  if (!identical(en$kinds, zh$kinds)) {
    problems <- "the Chinese page doesn't have the same passages as the English. Look for a blank line, code fence or ::: inside a translation"
  } else if (!identical(en$lines, zh$lines)) {
    problems <- "code cells or other structure differ from the English page"
  }
  shared <- intersect(saved_answer_keys(english), saved_answer_keys(chinese))
  if (length(shared)) {
    problems <- c(problems, paste("shares saved-answer keys with the English page:", paste(shared, collapse = ", ")))
  }
  front <- function(content) {
    lines <- strsplit(content, "\n", fixed = TRUE)[[1]]
    end <- which(grepl("^---[ \t]*$", lines))
    if (length(end) < 2L || end[1] != 1L) return(NULL)
    tryCatch(yaml::yaml.load(paste(lines[seq(2L, length.out = end[2] - 2L)], collapse = "\n")),
             error = function(e) "unreadable")
  }
  shape <- function(value) if (is.list(value)) lapply(value, function(v) if (is.character(v)) "text" else v) else value
  if (!identical(shape(front(english)), shape(front(chinese)))) {
    problems <- c(problems, "the front matter no longer reads as YAML. Look for a quote mark or a colon in a title or description")
  }
  problems
}

# English that the extractor doesn't offer for translation, such as text in an
# HTML template. Neither a stop nor an error: some of it isn't for readers.
.untranslated_strings <- function(chinese) {
  lines <- strsplit(chinese, "\n", fixed = TRUE)[[1]]
  code <- lines[.in_code(lines) & !grepl("^\\s*(//|#(?!\\|)|import\\b)", lines, perl = TRUE)]
  words <- "[A-Za-z']{2,}[,.:;!?]? +[A-Za-z']{2,}"
  strings <- unlist(lapply(code, function(line) {
    c(vapply(.tokenize_string_literals(line), function(l) l$inner, ""), .matches("(?<=>)[^<>]+(?=<)", line))
  }))
  unique(strings[.has(words, strings) & !.has(.CJK, strings)])
}

#' Check translations against the English page, and build the Chinese one.
#' @param zh translations named by passage id. Passages with nothing to
#'   translate can be left out.
#' @return list(problems, warnings, zh, content). `content` is NULL if there
#'   are problems.
translate_page <- function(source, zh, root = ".", terms = read_terms(root),
                           exceptions = read_exceptions(root)) {
  page <- page_passages(source, root)
  passages <- page$passages
  needed <- names(Filter(function(p) p$translate, passages))
  missing <- setdiff(needed, names(zh))
  unknown <- setdiff(names(zh), names(passages))
  if (anyDuplicated(names(zh))) stop("passages translated more than once:", .id_list(unique(names(zh)[duplicated(names(zh))])), call. = FALSE)
  problems <- c(
    if (length(missing)) paste0("no translation for:", .id_list(missing)),
    if (length(unknown)) paste0("not in the English page, or the English has changed:", .id_list(unknown))
  )
  warnings <- NULL
  english <- .read_raw_text(file.path(root, source))
  lines <- .split_lines(english)$lines
  zh <- as.list(zh[names(zh) %in% names(passages)])
  for (id in names(zh)) {
    passage <- passages[[id]]
    if (passage$kind == "prose") {
      zh[[id]] <- join_wrapped(zh[[id]], passage$parts$marker[passage$parts$block])
    }
    quote <- if (is.na(passage$column)) "\"" else substr(lines[passage$line], passage$column - 1L, passage$column - 1L)
    result <- check_passage(passage, zh[[id]], terms, exceptions, quote)
    label <- sprintf("%s (line %d)", id, passage$line)
    if (length(result$problems)) problems <- c(problems, paste(label, result$problems))
    if (length(result$warnings)) warnings <- c(warnings, paste(label, result$warnings))
  }
  content <- NULL
  if (!length(problems)) {
    content <- build_page(page, zh, root)
    problems <- page_problems(english, content)
    left <- .untranslated_strings(content)
    if (length(left)) warnings <- c(warnings, paste0("English left in code cells, which this tool can't translate:", .id_list(left)))
  }
  if (length(problems)) content <- NULL
  # In page order, so that a record's diff shows only what changed.
  zh <- zh[intersect(names(passages), names(zh))]
  list(page = page, problems = problems, warnings = warnings, zh = zh, content = content)
}

# ---------------------------------------------------------------------------
# Records
# ---------------------------------------------------------------------------

#' Save each translation with the id and hash of the English it came from.
write_record <- function(result, path) {
  ids <- names(result$zh)
  record <- list(
    source = result$page$source,
    passages = lapply(ids, function(id) {
      list(id = id, hash = result$page$passages[[id]]$hash, zh = result$zh[[id]])
    })
  )
  .write_text(paste0(jsonlite::toJSON(record, auto_unbox = TRUE, pretty = 2), "\n"), path)
}

read_record <- function(path) {
  if (!file.exists(path)) return(NULL)
  jsonlite::fromJSON(.read_raw_text(path), simplifyVector = FALSE)
}

#' Match a record to the English page as it is now.
#'
#' Adding a passage renumbers the ids after it, so this goes by hash. The nth
#' "### All One Team" in the record belongs to the nth on the page.
#' Returns list(zh, changed, dropped): translations that still apply, ids of
#' new or changed English, and ids in the record that no longer match.
match_record <- function(record, passages) {
  passages <- Filter(function(p) p$translate, passages)
  nth <- function(hashes) paste(hashes, ave(seq_along(hashes), hashes, FUN = seq_along))
  now <- nth(vapply(passages, function(p) p$hash, ""))
  then <- nth(vapply(record$passages, function(p) p$hash, ""))
  at <- match(now, then)
  list(
    zh = setNames(lapply(at[!is.na(at)], function(k) record$passages[[k]]$zh), names(passages)[!is.na(at)]),
    changed = names(passages)[is.na(at)],
    dropped = vapply(record$passages[!then %in% now], function(p) p$id, "")
  )
}

#' Check a Chinese page that is already in the repo.
#' @return list(problems, warnings). English that changed after it was
#'   translated is a warning, so that it can't hold up a fix to the English.
check_page <- function(source, root = ".", terms = read_terms(root),
                       exceptions = read_exceptions(root)) {
  paths <- zh_paths(source)
  if (!file.exists(file.path(root, source))) return(list(problems = "the English page is gone", warnings = NULL))
  if (!file.exists(file.path(root, paths$page))) return(list(problems = paste(paths$page, "is missing"), warnings = NULL))
  matched <- match_record(read_record(file.path(root, paths$record)), page_passages(source, root)$passages)
  if (length(matched$changed) || length(matched$dropped)) {
    return(list(problems = NULL, warnings = paste0(
      "the English has changed since it was translated.",
      if (length(matched$changed)) paste0("\n  New or changed:", .id_list(matched$changed)),
      if (length(matched$dropped)) paste0("\n  Gone:", .id_list(matched$dropped)))))
  }
  result <- translate_page(source, matched$zh, root, terms, exceptions)
  problems <- result$problems
  if (!is.null(result$content) &&
      !identical(result$content, .read_raw_text(file.path(root, paths$page)))) {
    problems <- paste(paths$page, "differs from its translations. Don't edit it by hand: put the change in a draft and run write")
  }
  list(problems = problems, warnings = result$warnings)
}

#' The English pages that have a translation record.
translated_sources <- function(root = ".") {
  dir <- file.path(root, "workflow/zh/passages")
  sub("[.]json$", ".qmd", list.files(dir, pattern = "[.]json$", recursive = TRUE))
}

# ---------------------------------------------------------------------------
# The brief
# ---------------------------------------------------------------------------

#' The chapters either side of `source`, in the order readers meet them.
.neighbours <- function(source, root = ".") {
  book <- yaml::read_yaml(file.path(root, "_quarto-en.yml"))$book
  pages <- unlist(c(book$chapters, book$appendices), use.names = FALSE)
  pages <- pages[grepl("[.]qmd$", pages)]
  at <- match(source, pages)
  if (is.na(at)) return(list(before = NULL, after = NULL))
  list(before = if (at > 1L) pages[at - 1L], after = if (at < length(pages)) pages[at + 1L])
}

.headings <- function(source, root = ".") {
  text <- vapply(page_passages(source, root)$passages, function(p) {
    if (p$kind == "yaml_value" && !startsWith(p$text, "title:")) return("")
    if (p$kind == "prose" && !.has("^#{1,2} ", p$visible)) return("")
    if (!p$kind %in% c("prose", "yaml_value")) return("")
    trimws(gsub("[#*\\s]+", " ", strsplit(p$visible, "\n", fixed = TRUE)[[1]][1], perl = TRUE))
  }, "")
  unname(text[nzchar(text)])
}

#' Write everything needed to translate a page. Returns the number of passages
#' to translate. Those that already have a translation of the same English
#' show it, and can be left out of the draft.
write_brief <- function(source, root = ".", terms = read_terms(root)) {
  paths <- zh_paths(source)
  passages <- Filter(function(p) p$translate, page_passages(source, root)$passages)
  record <- read_record(file.path(root, paths$record))
  done <- if (is.null(record)) list() else match_record(record, passages)$zh
  used <- terms_in(paste(vapply(passages, function(p) p$visible, ""), collapse = " \n "), terms)
  near <- .neighbours(source, root)
  neighbour <- function(label, page) {
    if (!is.null(page)) sprintf("- %s: `%s`: %s", label, page, paste(.headings(page, root), collapse = " / "))
  }
  body <- unlist(lapply(passages, function(p) {
    c(sprintf("=== %s ===", p$id), p$masked,
      if (nrow(p$parts)) paste0("    markers: ", paste(p$parts$marker, gsub("\n", " ", p$parts$value), collapse = "   ")),
      if (!is.null(done[[p$id]])) paste0("    already translated: ", gsub("\n", "\n    ", done[[p$id]])),
      "")
  }), use.names = FALSE)
  undecided <- sum(!terms$approved)
  .write_text(paste0(paste(c(
    sprintf("# Translate `%s` into Simplified Chinese", source), "",
    "Read the whole page before you start, and translate it as one piece of writing.", "",
    sprintf("Write the translation to `%s`. For each passage, copy its `=== id ===` line and put the Chinese under it. Leave out the indented `markers:` and `already translated:` lines.", paths$draft), "",
    "- Keep every marker such as \u27E61\u27E7 exactly once. Markers can move with the text, but the two halves of a link or tag stay around the words they belong to.",
    "- Text between two markers is still text: translate link text, labels and descriptions.",
    "- Keep headings, list items, table rows and `>` quotes as they are. No blank lines inside a passage.",
    "- In a `ui-string` or `aria-label`, use \u201C \u201D, never a straight quote mark.",
    if (length(done)) "- Passages marked `already translated` can be left out. Include one only to change it.",
    "", "## Terms on this page", "",
    if (undecided) sprintf("**%d of the %d terms aren't approved yet.** They're marked \"suggested\".\n", undecided, nrow(terms)),
    "| English | Chinese | |", "|---|---|---|",
    sprintf("| %s | %s | %s |", used$term_en, used$zh,
            trimws(paste(ifelse(used$approved, "approved", "suggested"), gsub("[|\n]", " ", used$note)))),
    "", "## Either side of this page", "",
    neighbour("Before", near$before), neighbour("After", near$after), "",
    "## Style guide", "",
    gsub("(?m)^(#+)", "##\\1", sub("^# [^\n]*\n+", "", .read_raw_text(file.path(root, "glossary/zh/style-guide.md"))), perl = TRUE),
    "## Passages", "", body
  ), collapse = "\n"), "\n"), file.path(root, paths$brief))
  length(passages)
}
