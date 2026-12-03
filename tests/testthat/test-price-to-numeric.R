test_that("price labels with currency and thousands separators are parsed", {
  expect_equal(
    price_to_numeric(c("$1,299", "$999.50", "€45", "1,234,567")),
    c(1299, 999.5, 45, 1234567)
  )
})

test_that("order and length are preserved, and a single price is fine", {
  expect_equal(price_to_numeric(c("$399", "$199", "$299")), c(399, 199, 299))
  expect_equal(price_to_numeric("$299"), 299)
  expect_equal(price_to_numeric(character()), numeric())
})

test_that("factors are read by their labels", {
  expect_equal(price_to_numeric(factor(c("$20", "$10"))), c(20, 10))
})

test_that("NA stays NA without a warning", {
  expect_no_warning(res <- price_to_numeric(c("$10", NA)))
  expect_equal(res, c(10, NA))
})

test_that("labels without exactly one number become NA with a warning", {
  expect_snapshot(res <- price_to_numeric(c("$10", "Free", "$5 - $10")))
  expect_equal(res, c(10, NA, NA))
})

test_that("non-character input errors", {
  expect_snapshot(error = TRUE, price_to_numeric(199))
})
