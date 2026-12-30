# numbers.R
#
# Which numbers in an English passage are missing from its translation (#1024).
#
# Numbers are compared by value, so "2.5 million" matches 250万 and "fourteen"
# matches 十四. These English words aren't checked, because they often aren't
# numbers and Chinese drops them freely: one, first, second, half, once, twice,
# and plurals such as "hundreds".

.EN_NUMBERS <- c(
  zero = 0, one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7,
  eight = 8, nine = 9, ten = 10, eleven = 11, twelve = 12, thirteen = 13,
  fourteen = 14, fifteen = 15, sixteen = 16, seventeen = 17, eighteen = 18,
  nineteen = 19, twenty = 20, thirty = 30, forty = 40, fifty = 50, sixty = 60,
  seventy = 70, eighty = 80, ninety = 90
)
.EN_ORDINALS <- c(
  first = 1, second = 2, third = 3, thirds = 3, fourth = 4, fifth = 5, sixth = 6, seventh = 7,
  eighth = 8, ninth = 9, tenth = 10, eleventh = 11, twelfth = 12,
  thirteenth = 13, fourteenth = 14, fifteenth = 15, twentieth = 20
)
.EN_SCALES <- c(hundred = 1e2, thousand = 1e3, million = 1e6, billion = 1e9)

.ZH_DIGITS <- c("零" = 0, "〇" = 0, "一" = 1, "二" = 2, "两" = 2, "三" = 3, "四" = 4,
                "五" = 5, "六" = 6, "七" = 7, "八" = 8, "九" = 9)
.ZH_UNITS <- c("十" = 10, "百" = 1e2, "千" = 1e3, "万" = 1e4, "亿" = 1e8)

.find_all <- function(pattern, text) regmatches(text, gregexpr(pattern, text, perl = TRUE))[[1]]

#' The numbers in English text, as a data frame of the words used and `value`.
#' A decade such as "1980s" has a second acceptable value, 80, in `or`.
english_numbers <- function(text) {
  text <- tolower(text)
  found <- list()
  add <- function(words, value, or = NA_real_) {
    found[[length(found) + 1L]] <<- data.frame(words = words, value = value, or = or)
  }
  digits <- "(?:[0-9]{1,3}(?:,[0-9]{3})+(?![0-9])|[0-9]+)(?:\\.[0-9]+)?"
  scales <- paste(names(.EN_SCALES), collapse = "|")
  for (words in .find_all(sprintf("%s(?:s\\b|[ -](?:%s)\\b)?", digits, scales), text)) {
    value <- as.numeric(gsub(",", "", sub(sprintf("^(%s).*$", digits), "\\1", words, perl = TRUE)))
    scale <- .EN_SCALES[sub("^.*[ -]", "", words)]
    if (!is.na(scale)) value <- value * scale
    decade <- endsWith(words, "s") && value >= 1000
    add(words, value, if (decade) value %% 100 else NA_real_)
  }

  word <- paste(c(names(.EN_NUMBERS), names(.EN_ORDINALS), names(.EN_SCALES)), collapse = "|")
  # The digits above already took the scale in "2.5 million".
  text <- gsub(sprintf("%s[ -](?:%s)\\b", digits, scales), " ", text, perl = TRUE)
  phrase <- sprintf("\\b(?:%s)\\b(?:[ -](?:and )?(?:%s)\\b)*", word, word)
  for (words in .find_all(phrase, text)) {
    total <- 0; group <- NA_real_; last <- NA_real_; used <- character(0); after_and <- FALSE
    flush <- function() {
      value <- total + if (is.na(group)) 0 else group
      # On their own these three are skipped, but not in "twenty-first".
      if (length(used) && !identical(used, "one") && !identical(used, "first") &&
          !identical(used, "second")) add(paste(used, collapse = " "), value)
      total <<- 0; group <<- NA_real_; last <<- NA_real_; used <<- character(0)
    }
    for (w in strsplit(words, "[ -]")[[1]]) {
      if (w == "and") { after_and <- TRUE; next }
      if (w %in% names(.EN_SCALES)) {
        scale <- .EN_SCALES[[w]]
        if (is.na(group)) group <- 1
        if (scale == 100) group <- group * 100
        else { total <- total + group * scale; group <- 0 }
        last <- scale
      } else {
        value <- if (w %in% names(.EN_NUMBERS)) .EN_NUMBERS[[w]] else .EN_ORDINALS[[w]]
        # "five hundred and two" and "twenty-one" go on; "two three" doesn't.
        goes_on <- !is.na(last) && (last >= 100 || (last >= 20 && last < 100 && value < 10 && !after_and))
        if (!goes_on) flush()
        group <- (if (is.na(group)) 0 else group) + value
        last <- value
      }
      used <- c(used, w)
      after_and <- FALSE
    }
    flush()
  }
  if (!length(found)) return(data.frame(words = character(0), value = numeric(0), or = numeric(0)))
  unique(do.call(rbind, found))
}

#' The values of the numbers in Chinese text, in Arabic or Chinese numerals.
chinese_numbers <- function(text) {
  text <- gsub("百分之", " ", text, fixed = TRUE)
  # 千克, 千米 and 千瓦 are units, not thousands.
  text <- gsub("千(?=[克米瓦])", " ", text, perl = TRUE)
  numerals <- paste(names(.ZH_DIGITS), collapse = "")
  units <- paste(names(.ZH_UNITS), collapse = "")
  part <- sprintf("(?:[0-9]{1,3}(?:,[0-9]{3})+(?![0-9])|[0-9]+)(?:\\.[0-9]+)?|[%s]+(?:点[%s]+)?|[%s]", numerals, numerals, units)
  read_part <- function(p) {
    if (grepl("^[0-9]", p)) return(as.numeric(gsub(",", "", p)))
    sides <- lapply(strsplit(p, "点", fixed = TRUE)[[1]], function(side) {
      paste(.ZH_DIGITS[strsplit(side, "")[[1]]], collapse = "")
    })
    as.numeric(paste(sides, collapse = "."))
  }
  vapply(.find_all(sprintf("(?:%s)(?:(?:%s))*", part, part), text), function(run) {
    total <- 0; section <- 0; pending <- NA_real_
    for (p in .find_all(part, run)) {
      unit <- .ZH_UNITS[p]
      if (is.na(unit)) {
        pending <- read_part(p)
      } else if (unit < 1e4) {
        section <- section + (if (is.na(pending)) 1 else pending) * unit
        pending <- NA_real_
      } else {
        section <- section + if (is.na(pending)) 0 else pending
        # 亿 multiplies everything before it (两万亿), 万 only its own section
        # (三亿五千万).
        if (unit == 1e8) {
          section <- total + section
          total <- 0
        }
        total <- total + max(section, 1) * unit
        section <- 0
        pending <- NA_real_
      }
    }
    total + section + if (is.na(pending)) 0 else pending
  }, numeric(1), USE.NAMES = FALSE)
}

#' Numbers that a reviewer has agreed can be written another way or left out.
#' `english` is the value in digits. With no `passage`, a row applies everywhere
#' the Chinese contains `chinese`. With no `chinese`, that passage may simply
#' leave the number out.
read_exceptions <- function(root = ".") {
  path <- file.path(root, "glossary/zh/number-exceptions.csv")
  rows <- read.csv(path, encoding = "UTF-8", colClasses = "character", na.strings = character(0))
  bad <- is.na(suppressWarnings(as.numeric(rows$english))) | !nzchar(rows$reason) |
    (!nzchar(rows$chinese) & !nzchar(rows$passage))
  if (any(bad)) {
    stop(path, " row ", paste(which(bad), collapse = ", "),
         ": each row needs a number, a reason, and a Chinese wording or a passage", call. = FALSE)
  }
  rows
}

#' The numbers in `english` that `chinese` doesn't contain, as worded in the
#' English. `id` is the passage's full id.
missing_numbers <- function(english, chinese, id, exceptions) {
  wanted <- english_numbers(english)
  have <- chinese_numbers(chinese)
  is_missing <- vapply(seq_len(nrow(wanted)), function(k) {
    if (any(c(wanted$value[k], wanted$or[k]) %in% have)) return(FALSE)
    rows <- exceptions[as.numeric(exceptions$english) == wanted$value[k] &
                         exceptions$passage %in% c("", id), ]
    !any(vapply(rows$chinese, grepl, logical(1), x = chinese, fixed = TRUE))
  }, logical(1))
  wanted$words[is_missing]
}
