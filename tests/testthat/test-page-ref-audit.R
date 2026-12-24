# --- Optional Extras qualifier in the bare-page audit (issue #945) ---

source(here::here("R/functions/page-ref-audit.R"))

test_that("a mention that names the booklet is recognised", {
  # Day 7 and Day 9, as Neave wrote them
  expect_true(names_optional_extras(
    "*[A brief extract from ", " of the Optional Extras section may be useful here."
  ))
  expect_true(names_optional_extras(
    "is included on the final page (", ") of Part D in the Optional Extras section."
  ))
  expect_true(names_optional_extras("in the middle of ", " in these Optional Extras."))
  expect_true(names_optional_extras("the trick used on Optional Extras ", ".)"))
  expect_true(names_optional_extras("see the **Optional Extras** section, ", "."))
})

test_that("the booklet's name nearby does not claim another book's page", {
  # Day 3: pages of Statistics Tables, one sentence after the booklet is named
  expect_false(names_optional_extras(
    "in Part F of the Optional Extras section. There is also some discussion on ",
    " in *ST*, the revised edition of my *Statistics Tables*."
  ))
  expect_false(names_optional_extras(
    "as we saw on ", ", and there is more in Part B of the Optional Extras."
  ))
})

test_that("a plain same-day mention is not claimed", {
  expect_false(names_optional_extras("as we saw on ", " of today's work."))
})

test_that("it is vectorised over mentions", {
  expect_identical(
    names_optional_extras(c("from ", "on "), c(" of the Optional Extras", " above")),
    c(TRUE, FALSE)
  )
})
