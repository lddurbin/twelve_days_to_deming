# --- translating a page into Chinese, and proving nothing was lost (#1024) ---

source(here::here("R/translation/chapter.R"), encoding = "UTF-8")

SOURCE <- "content/days/day-05/02-test.qmd"
PAGE <- c(
  "---",
  'title: "POINTS 7–8"',
  'pagetitle: "Deming\'s Points 7 and 8"',
  "execute:",
  "  echo: false",
  "---",
  "",
  "## Point 7. Institute leadership {#sec-page2}",
  "",
  '<div class="principle_callout" role="note" aria-label="Principle">**Adopt leadership.** Look at the system.</div>',
  "",
  "In 1950 he spoke to two groups, and 2.5 million",
  "people heard of it. See [Appendix page 24](../../appendix/05-day-5.qmd#sec-page24).",
  "",
  "- A control chart",
  "- The <dfn id=\"gloss-x\">special cause</dfn>[^a^](03-x.qmd#approval-a){aria-label=\"Approvals note a\"}",
  "",
  "```{ojs}",
  'import { persist } from "../../../assets/scripts/workbook.js"',
  "viewof p7 = persist(",
  '  "content/days/day-05/02-test.qmd#p7",',
  "  Inputs.textarea({",
  '  label: "Point 7 (Institute leadership)",',
  '  placeholder: "Your notes here.",',
  "  rows: 5",
  "}))",
  "```",
  "",
  "---",
  "",
  "The end."
)
ZH <- c(
  "yaml_value#1" = "⟦1⟧要点7–8⟦2⟧",
  "yaml_value#2" = "⟦1⟧戴明的要点7和8⟦2⟧",
  "prose#1" = "## 要点7：实行领导 ⟦1⟧",
  "prose#2" = "⟦1⟧原则⟦2⟧**实行领导。**看看系统。⟦3⟧",
  "prose#3" = "1950年，他给两组人讲过话，\n有250万人听说了这件事。见⟦1⟧附录第24页⟦2⟧。",
  "prose#4" = "- 控制图\n- ⟦1⟧特殊原因⟦2⟧⟦3⟧⟦4⟧⟦5⟧批准说明a⟦6⟧",
  "ui-string#1" = "要点7（实行领导）",
  "ui-string#2" = "在此写下笔记。",
  "prose#6" = "完。"
)
TERMS <- data.frame(
  term_en = c("control chart", "special cause", "system"), aliases = c("control charts", "", ""),
  approved = c(TRUE, FALSE, TRUE), zh = c("控制图", "特殊原因", "系统"), note = ""
)
NO_EXCEPTIONS <- data.frame(english = character(0), chinese = character(0),
                            passage = character(0), reason = character(0))

# A repo holding one English page. Everything it writes stays in there.
new_root <- function(page = PAGE, env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  .write_text(paste0(paste(page, collapse = "\n"), "\n"), file.path(root, SOURCE))
  root
}

# Names in ZH leave out the hash that ends a real id.
with_ids <- function(zh, root) {
  ids <- names(page_passages(SOURCE, root)$passages)
  names(zh) <- ids[match(names(zh), sub("::.*", "", ids))]
  zh
}

translate <- function(change = list(), root = new_root(), exceptions = NO_EXCEPTIONS) {
  zh <- as.list(ZH)
  zh[names(change)] <- change
  translate_page(SOURCE, with_ids(unlist(zh), root), root, TERMS, exceptions)
}

expect_stopped <- function(change, pattern) {
  result <- translate(change)
  expect_match(paste(result$problems, collapse = "\n"), pattern)
  expect_null(result$content)
}

# The pages this repo will translate: see "What is translated" in
# workflow/multilingual-architecture.md.
course_pages <- function() {
  pages <- sub(paste0(here::here(), "/"), "", qmd_corpus(here::here()), fixed = TRUE)
  pages[grepl("^content/(days/|appendix/0|appendix/glossary)", pages)]
}
.course <- new.env()
course <- function() {
  if (is.null(.course$pages)) {
    .course$pages <- lapply(course_pages(), page_passages, root = here::here())
  }
  .course$pages
}

read_page <- function(path) .read_raw_text(here::here(path))

# ---------------------------------------------------------------------------
# Nothing is lost
# ---------------------------------------------------------------------------

test_that("a page's own English comes back identical, apart from its answer keys", {
  expect_gt(length(course()), 90)
  for (page in course()) {
    own <- lapply(page$passages, function(p) p$masked)
    original <- .split_lines(read_page(page$source))
    expected <- .join_lines(.translate_keys(original$lines), original$trailing_newline)
    expect_identical(build_page(page, own, here::here()), expected, info = page$source)
  }
})

test_that("no address, HTML tag or attribute is left for the translator to change", {
  for (page in course()) for (p in page$passages) if (p$kind == "prose") {
    expect_no_match(p$visible, "\\]\\(|[.]qmd|</?[a-z]+[ >]|class=|#sec-", info = p$full_id)
  }
})

test_that("a translated page keeps the English page's code, links and anchors", {
  result <- translate()
  expect_identical(result$problems, NULL)
  expect_identical(result$warnings, NULL)
  expect_identical(strsplit(result$content, "\n")[[1]], c(
    "---",
    'title: "要点7–8"',
    'pagetitle: "戴明的要点7和8"',
    "execute:",
    "  echo: false",
    "---",
    "",
    "## 要点7：实行领导 {#sec-page2}",
    "",
    '<div class="principle_callout" role="note" aria-label="原则">**实行领导。**看看系统。</div>',
    "",
    "1950年，他给两组人讲过话，有250万人听说了这件事。见[附录第24页](../../appendix/05-day-5.qmd#sec-page24)。",
    "",
    "- 控制图",
    "- <dfn id=\"gloss-x\">特殊原因</dfn>[^a^](03-x.qmd#approval-a){aria-label=\"批准说明a\"}",
    "",
    "```{ojs}",
    'import { persist } from "../../../assets/scripts/workbook.js"',
    "viewof p7 = persist(",
    '  "content-zh/days/day-05/02-test.qmd#p7",',
    "  Inputs.textarea({",
    '  label: "要点7（实行领导）",',
    '  placeholder: "在此写下笔记。",',
    "  rows: 5",
    "}))",
    "```",
    "",
    "---",
    "",
    "完。"
  ))
})

test_that("page_problems catches a change outside the translated text", {
  english <- paste(PAGE, collapse = "\n")
  chinese <- translate()$content
  expect_null(page_problems(english, chinese))
  expect_match(page_problems(english, sub("rows: 5", "rows: 6", chinese)), "code cells")
  expect_match(page_problems(english, sub("content-zh/", "content/", chinese, fixed = TRUE)), "saved-answer keys")
  expect_match(page_problems(english, sub("要点7–8", "要点\"7", chinese)), "YAML", all = FALSE)
})

# ---------------------------------------------------------------------------
# Saved answers
# ---------------------------------------------------------------------------

test_that("no Chinese page shares a saved-answer key with an English page", {
  english <- unlist(lapply(qmd_corpus(here::here()), function(f) saved_answer_keys(.read_raw_text(f))))
  expect_gt(length(english), 400)
  # Pages as the tool would build them, for the whole course.
  built <- unlist(lapply(course(), function(page) {
    saved_answer_keys(build_page(page, lapply(page$passages, function(p) p$masked), here::here()))
  }))
  expect_gt(length(built), 400)
  expect_true(all(startsWith(built, "content-zh/")))
  expect_length(intersect(built, english), 0)
  # Pages already in the repo.
  chinese <- c(list.files(here::here("content-zh"), "[.]qmd$", recursive = TRUE, full.names = TRUE),
               list.files(here::here(), "[.]zh[.]qmd$", full.names = TRUE))
  real <- unlist(lapply(chinese, function(f) saved_answer_keys(.read_raw_text(f))))
  expect_length(intersect(real, english), 0)
})

test_that("every persist() call is seen, however it's laid out", {
  keys <- saved_answer_keys(paste(
    "persist(\"not/in/code.qmd#x\")", "```{ojs}", "a = persist(\"content/a.qmd#a\", x)",
    "b = persist(", "  'content/a.qmd#b',", "  x)", "```", sep = "\n"))
  expect_identical(keys, c("content/a.qmd#a", "content/a.qmd#b"))
})

# ---------------------------------------------------------------------------
# What stops a page being written
# ---------------------------------------------------------------------------

test_that("a missing, unknown or repeated passage stops it", {
  root <- new_root()
  zh <- with_ids(ZH, root)
  expect_match(translate_page(SOURCE, zh[-5], root, TERMS, NO_EXCEPTIONS)$problems, "no translation for:.*prose#3")
  expect_match(translate_page(SOURCE, c(zh, "prose#99::abc" = "多余"), root, TERMS, NO_EXCEPTIONS)$problems,
               "not in the English page")
  expect_error(translate_page(SOURCE, c(zh, zh[5]), root, TERMS, NO_EXCEPTIONS), "more than once")
})

test_that("an empty passage stops it", {
  expect_stopped(list("prose#6" = "  "), "prose#6.* is empty")
  expect_stopped(list("prose#1" = "⟦1⟧"), "prose#1.* is empty")
  expect_stopped(list("prose#2" = "⟦1⟧⟦2⟧**实行领导。**看看系统。⟦3⟧"), "has nothing between ⟦1⟧ and ⟦2⟧")
})

test_that("a draft with a repeated passage or stray text stops it", {
  draft <- withr::local_tempfile()
  .write_text("=== prose#1::aa ===\n## 一\n\n=== prose#2::bb ===\n\n- 二\n- 三\n\n", draft)
  expect_identical(read_draft(draft), c("prose#1::aa" = "## 一", "prose#2::bb" = "- 二\n- 三"))
  .write_text("=== prose#1::aa ===\n一\n=== prose#1::aa ===\n二\n", draft)
  expect_error(read_draft(draft), "more than once:.*prose#1::aa")
  .write_text("你好\n=== prose#1::aa ===\n一\n", draft)
  expect_error(read_draft(draft), "before the first")
})

test_that("a lost, added or changed marker stops it", {
  expect_stopped(list("prose#1" = "## 要点7：实行领导"), "lost ⟦1⟧ \\(\\{#sec-page2\\}\\)")
  expect_stopped(list("prose#1" = "## 要点7：实行领导 ⟦1⟧ ⟦1⟧"), "more than once: ⟦1⟧")
  expect_stopped(list("prose#1" = "## 要点7：实行领导 ⟦1⟧⟦9⟧"), "not in the English: ⟦9⟧")
  expect_stopped(list("prose#1" = "## 要点7：实行领导 ⟦1⟧⟦2"), "broken marker")
  expect_stopped(list("prose#1" = "## 要点7：⟦1⟧实行领导"), "must be at the end of its line")
  expect_stopped(list("prose#3" = "1950年，两组人，250万人。见⟦2⟧附录第24页⟦1⟧。"), "out of order")
  expect_stopped(list("prose#6" = "完。[见此](https://example.com)"), "changes markup")
  expect_stopped(list("prose#6" = "<b>完。</b>"), "changes markup")
})

test_that("a quote mark can't end an attribute, a string or a title early", {
  expect_stopped(list("prose#2" = "⟦1⟧\"原则\"⟦2⟧**实行领导。**看看系统。⟦3⟧"), "inside an attribute")
  expect_stopped(list("ui-string#1" = "要点7（\"实行领导\"）"), "uses \" inside a string")
  expect_stopped(list("ui-string#1" = "要点7\n（实行领导）"), "line break inside a string")
  expect_stopped(list("yaml_value#1" = "⟦1⟧要点\"7–8⟦2⟧"), "YAML")
})

test_that("a changed structure stops it", {
  expect_stopped(list("prose#1" = "### 要点7：实行领导 ⟦1⟧"), "structure: heading 3, but the English has heading 2")
  expect_stopped(list("prose#4" = "- 控制图⟦1⟧特殊原因⟦2⟧⟦3⟧⟦4⟧⟦5⟧批准说明a⟦6⟧"), "different structure")
  expect_stopped(list("prose#6" = "完。\n\n再见。"), "same passages")
  expect_stopped(list("prose#6" = "完。\n:::"), "structure differ")
})

test_that("a missing number stops it, unless an exception covers it", {
  zh <- list("prose#3" = "1950年，他给大家讲过话，有250万人听说了这件事。见⟦1⟧附录第24页⟦2⟧。")
  expect_stopped(zh, "prose#3.* is missing two")
  expect_stopped(list("prose#3" = "1951年，他给两组人讲过话，有250万人听说了这件事。见⟦1⟧附录第24页⟦2⟧。"), "is missing 1950")

  exception <- function(chinese, passage) {
    data.frame(english = "2", chinese = chinese, passage = passage, reason = "test")
  }
  root <- new_root()
  id <- page_passages(SOURCE, root)$passages[[5]]$full_id
  expect_null(translate(zh, root, exception("大家", ""))$problems)
  expect_null(translate(zh, root, exception("", id))$problems)
  expect_match(translate(zh, root, exception("双", ""))$problems, "is missing two")
  expect_match(translate(zh, root, exception("", "another passage"))$problems, "is missing two")
})

test_that("a term translated another way is a warning, not a stop", {
  result <- translate(list("prose#4" = "- 管制图\n- ⟦1⟧特别原因⟦2⟧⟦3⟧⟦4⟧⟦5⟧批准说明a⟦6⟧"))
  expect_null(result$problems)
  expect_false(is.null(result$content))
  expect_match(result$warnings, "\"control chart\" but not 控制图$", all = FALSE)
  expect_match(result$warnings, "\"special cause\" but not 特殊原因 \\(not approved yet\\)", all = FALSE)
})

test_that("a passage left in English is a warning", {
  expect_match(translate(list("prose#6" = "The end."))$warnings, "no Chinese")
})

test_that("a longer term hides a shorter one inside it", {
  terms <- data.frame(term_en = c("system", "System of Profound Knowledge"), aliases = "",
                      approved = TRUE, zh = c("系统", "渊博知识体系"), note = "")
  expect_identical(terms_in("The *System* of Profound Knowledge", terms)$zh, "渊博知识体系")
  expect_identical(terms_in("a system", terms)$zh, "系统")
})

# ---------------------------------------------------------------------------
# Numbers
# ---------------------------------------------------------------------------

test_that("numbers are compared by value", {
  same <- function(english, chinese) missing_numbers(english, chinese, "", NO_EXCEPTIONS)
  matching <- list(
    c("14 Points", "十四要点"), c("fourteen", "14"), c("two", "两个"), c("twenty-one", "二十一"),
    c("the twenty-first century", "二十一世纪"), c("the 20th century", "20世纪"),
    c("the 1980s", "20世纪80年代"), c("the 1980s", "1980年代"), c("in 1989", "一九八九年"),
    c("10,000 people", "1万人"), c("2.5 million", "250万"), c("three billion", "30亿"),
    c("two hundred and five", "二百零五"), c("a hundred", "一百"), c("a third", "三分之一"),
    c("50%", "百分之五十"), c("0.27", "零点二七"), c("350 million", "三亿五千万"),
    c("two or three", "两三个，也就是2或3个"), c("Zero Defects", "零缺陷"), c("pages 68–69", "第68–69页")
  )
  for (pair in matching) expect_identical(same(pair[1], pair[2]), character(0), info = pair[1])

  expect_identical(same("pages 68–69", "第68页"), "69")
  expect_identical(same("200 people", "200万人"), "200")
  expect_identical(same("fourteen", "四"), "fourteen")
  expect_identical(same("3 kilograms", "2千克"), "3")
  # Too often not numbers to be worth checking.
  expect_identical(same("One or the first, second and once", "没有"), character(0))
})

test_that("the exceptions list in the repo is usable", {
  expect_no_error(read_exceptions(here::here()))
  root <- withr::local_tempdir()
  .write_text("english,chinese,passage,reason\n2,,,no wording and no passage\n",
              file.path(root, "glossary/zh/number-exceptions.csv"))
  expect_error(read_exceptions(root), "row 1")
})

# ---------------------------------------------------------------------------
# Rendered output
# ---------------------------------------------------------------------------

render <- function(markdown) {
  pandoc <- if (nzchar(Sys.which("pandoc"))) "pandoc" else if (nzchar(Sys.which("quarto"))) c("quarto", "pandoc")
  if (is.null(pandoc)) {
    if (nzchar(Sys.getenv("CI"))) stop("Pandoc is missing, so this can't be tested")
    skip("needs Pandoc or Quarto")
  }
  input <- withr::local_tempfile()
  .write_text(markdown, input)
  html <- system2(pandoc[1], c(pandoc[-1], "-f", "markdown", "-t", "html", "--wrap=preserve", input), stdout = TRUE)
  Encoding(html) <- "UTF-8"
  paste(html, collapse = "\n")
}

test_that("bold beside Chinese punctuation renders as bold", {
  html <- render("他说“**重要**”，**“质量”**是关键。**注意：**看，**质量，**还有**系统。**结束。中文**加粗**中文。")
  expect_no_match(html, "*", fixed = TRUE)
  expect_identical(.matches("(?<=<strong>)[^<]*", html),
                   c("重要", "“质量”", "注意：", "质量，", "系统。", "加粗"))
})

test_that("a wrapped Chinese paragraph gains no spaces", {
  wrapped <- "第一行中文，\n**第二行**中文\n⟦1⟧第三行⟦2⟧"
  expect_match(render("第一行\n第二行"), "第一行\\s第二行")
  expect_identical(render(join_wrapped("第一行，\n**第二行**\n第三行")), "<p>第一行，<strong>第二行</strong>第三行</p>")
  expect_identical(join_wrapped(wrapped), "第一行中文，**第二行**中文⟦1⟧第三行⟦2⟧")
  expect_identical(join_wrapped("Brian Joiner\nand friends"), "Brian Joiner and friends")
  expect_identical(join_wrapped("> 第一行\n> 第二行\n>\n> 新段落"), "> 第一行第二行\n>\n> 新段落")
  expect_identical(join_wrapped("- 第一项\n  接着写\n- 第二项"), "- 第一项接着写\n- 第二项")
})

test_that("lines that aren't wrapped text are left alone", {
  for (text in c("## 标题\n正文", "- 一\n- 二", "1. 一\n2. 二", "| 甲 | 乙 |\n|---|---|\n| 丙 | 丁 |",
                 "第一行\\\n第二行", "第一行  \n第二行")) {
    expect_identical(join_wrapped(text), text)
  }
  expect_identical(join_wrapped("⟦1⟧\n正文\n⟦2⟧", c("⟦1⟧", "⟦2⟧")), "⟦1⟧\n正文\n⟦2⟧")
})

# ---------------------------------------------------------------------------
# Records, and English that changes later
# ---------------------------------------------------------------------------

# Translate and save the fixture page, as `zh-chapter.R write` does.
save_page <- function(root) {
  result <- translate(root = root)
  .write_text(result$content, file.path(root, zh_paths(SOURCE)$page))
  write_record(result, file.path(root, zh_paths(SOURCE)$record))
}
check <- function(root) check_page(SOURCE, root, TERMS, NO_EXCEPTIONS)

test_that("a saved page passes, and an edit by hand fails", {
  root <- new_root()
  save_page(root)
  expect_identical(translated_sources(root), SOURCE)
  expect_identical(check(root), list(problems = NULL, warnings = NULL))

  page <- file.path(root, zh_paths(SOURCE)$page)
  .write_text(sub("完。", "完了。", .read_raw_text(page)), page)
  expect_match(check(root)$problems, "differs from its translations")
})

test_that("a later change to the English is found, and the rest still applies", {
  root <- new_root()
  save_page(root)
  record <- read_record(file.path(root, zh_paths(SOURCE)$record))
  passage <- record$passages[[5]]
  expect_identical(passage$hash, page_passages(SOURCE, root)$passages[[passage$id]]$hash)

  # A new paragraph renumbers the ones after it; the last paragraph changes.
  page <- append(sub("The end.", "The very end.", PAGE), c("A new paragraph.", ""), after = 7)
  .write_text(paste0(paste(page, collapse = "\n"), "\n"), file.path(root, SOURCE))
  result <- check(root)
  expect_null(result$problems)
  expect_match(result$warnings, "has changed since it was translated")
  matched <- match_record(record, page_passages(SOURCE, root)$passages)
  expect_identical(sub("::.*", "", matched$changed), c("prose#1", "prose#7"))
  expect_length(matched$dropped, 1)
  expect_identical(sort(unlist(matched$zh, use.names = FALSE)), sort(vapply(record$passages[-9], function(p) p$zh, "")))
})

test_that("repeated headings keep their own translations", {
  passages <- list(a = list(translate = TRUE, hash = "h"), b = list(translate = TRUE, hash = "h"))
  record <- list(passages = list(list(id = "a", hash = "h", zh = "甲"), list(id = "b", hash = "h", zh = "乙")))
  expect_identical(match_record(record, passages)$zh, list(a = "甲", b = "乙"))
})

test_that("every translated page in the repo passes its checks", {
  problems <- lapply(translated_sources(here::here()), function(s) check_page(s, here::here())$problems)
  expect_identical(unlist(problems), NULL)
})

# ---------------------------------------------------------------------------
# The brief, paths, and the extractor changes this needed
# ---------------------------------------------------------------------------

test_that("the brief holds the passages, terms, style guide and neighbouring headings", {
  source <- "content/days/day-05/02-points-7-to-14.qmd"
  root <- withr::local_tempdir()
  for (f in c(source, "content/days/day-05/01-introduction.qmd", "content/days/day-05/03-the-deadly-diseases.qmd",
              "glossary/zh/style-guide.md", "_quarto-en.yml")) {
    .write_text(read_page(f), file.path(root, f))
  }
  count <- write_brief(source, root, read_terms(here::here()))
  brief <- .read_raw_text(file.path(root, zh_paths(source)$brief))
  ids <- names(Filter(function(p) p$translate, page_passages(source, root)$passages))
  expect_length(ids, count)
  at <- vapply(ids, function(id) regexpr(sprintf("=== %s ===", id), brief, fixed = TRUE)[1], integer(1))
  expect_true(all(at > 0) && !is.unsorted(at))
  for (text in c("| Joiner Triangle | 乔伊纳三角 |", "Never use italics", "DAY 5: THE JOINER TRIANGLE", "Disease 1. Lack of constancy")) {
    expect_match(brief, text, fixed = TRUE)
  }
  # A term this page doesn't use.
  expect_no_match(brief, "| Funnel Experiment |", fixed = TRUE)
})

test_that("paths follow the address table", {
  expect_identical(zh_paths("content/days/day-05/01-introduction.qmd")$page, "content-zh/days/day-05/01-introduction.qmd")
  expect_identical(zh_paths("welcome.qmd")$page, "welcome.zh.qmd")
  for (bad in c("content-zh/a.qmd", "welcome.zh.qmd", "../a.qmd", "/a.qmd", "a.md")) {
    expect_error(zh_paths(bad), "not an English page")
  }
})

test_that("labels are extracted when the Inputs call opened on an earlier line", {
  expect_length(.scan_ojs_js_line_literals('label: "A (b", placeholder: "C"', calls = c("persist", "Inputs.text")), 2)
  expect_length(.scan_ojs_js_line_literals('}), label: "A"', calls = c("persist", "Inputs.text")), 0)
  expect_length(.scan_ojs_js_line_literals('label: "A"', calls = "Plot.plot"), 0)
  expect_identical(.open_calls('a(b("(", c('), c("a", "b", "c"))
  expect_identical(.open_calls("))", c("a", "b", "c")), "a")
})

test_that("English the extractor can't offer is reported", {
  code <- c("```{ojs}", 'html`<em>No reactions yet</em>`', 'import { a } from "some file.js"',
            "// a comment here", 'label: "中文 and some words"', "```")
  expect_identical(.untranslated_strings(paste(code, collapse = "\n")), c("<em>No reactions yet</em>", "No reactions yet"))
})
