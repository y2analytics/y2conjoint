tiny_conjoint <- function(
  f2 = 0.5,
  price_levels = c("$10", "$20"),
  price_utils = c(1, 0),
  n = 30
) {
  cols <- list(
    ordered_collection("Price", price_levels),
    collection("Feat", c("F1", "F2"))
  )
  utils <- matrix(
    price_utils,
    nrow = n,
    ncol = length(price_utils),
    byrow = TRUE
  )
  colnames(utils) <- price_levels
  data <- tibble::as_tibble(utils)
  data$F1 <- 0
  data$F2 <- f2
  data$NONE <- 0
  new_conjoint_df(data, collections = cols, none = "NONE")
}

tiny_reference <- function(cjt) {
  product(cjt, c("$10", "F1"), name = "A")
}

flagship_levels <- c("Northwind", "$299", "20 hours", "256 GB", "Black")

test_that("wtp is shaped like sensitivity_analysis, one row per change", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels, name = "Flagship")

  res <- suppressMessages(wtp(cjt, pr, multiple_select = "Brand"))
  sens <- sensitivity_analysis(cjt, pr, multiple_select = "Brand")
  sens <- sens[sens$feature != "Price", ]

  expect_named(
    res,
    c(
      "feature",
      "level",
      "comparison",
      "reference_price",
      "matched_price",
      "wtp",
      "reference_share",
      "alternative_share",
      "extrapolated",
      "product_name"
    )
  )
  expect_equal(
    res[c("feature", "level", "comparison")],
    sens[c("feature", "level", "comparison")]
  )
  expect_equal(res$wtp, res$matched_price - res$reference_price)
  expect_true(all(res$product_name == "Flagship"))
  expect_equal(res$reference_price, rep(299, nrow(res)))
  expect_equal(
    unique(res$reference_share),
    run_scenario(cjt, competitive_set(pr))$share_Flagship
  )
})

test_that("wtp marks single-select changes as replaced and multiple-select as added_in", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels)

  single <- suppressMessages(wtp(cjt, pr))
  multiple <- suppressMessages(wtp(cjt, pr, multiple_select = "Brand"))

  expect_setequal(single$comparison, "replaced")
  expect_false("Price" %in% single$feature)
  expect_true(
    all(
      multiple$comparison[multiple$feature == "Brand"] == "added_in"
    )
  )
})

test_that("extrapolate solves for the price where shares are equal", {
  cjt <- tiny_conjoint(f2 = 0.5)
  res <- wtp(cjt, tiny_reference(cjt))

  expect_equal(res$feature, "Feat")
  expect_equal(res$level, "F2")
  expect_equal(res$comparison, "replaced")
  expect_equal(res$matched_price, 15)
  expect_equal(res$wtp, 5)
  expect_equal(res$alternative_share, res$reference_share)
  expect_false(res$extrapolated)
})

test_that("a worse change needs a discount", {
  cjt <- tiny_conjoint(f2 = -0.5)
  res <- suppressMessages(wtp(cjt, tiny_reference(cjt)))

  expect_equal(res$matched_price, 5)
  expect_equal(res$wtp, -5)
  expect_true(res$extrapolated)
})

test_that("extrapolation beyond the conjoint's price range is flagged and reported", {
  cjt <- tiny_conjoint(f2 = 2)

  expect_snapshot(res <- wtp(cjt, tiny_reference(cjt)))
  expect_equal(res$matched_price, 30)
  expect_true(res$extrapolated)
})

test_that("a price that cannot be matched returns NA with a warning", {
  cjt <- tiny_conjoint(f2 = -5)

  expect_snapshot(res <- wtp(cjt, tiny_reference(cjt)))
  expect_true(is.na(res$matched_price))
  expect_true(is.na(res$wtp))
  expect_gt(res$reference_share, 0)
})

test_that("closest picks the nearest tested price level", {
  cjt <- tiny_conjoint(f2 = 0.8)
  res <- wtp(cjt, tiny_reference(cjt), match = "closest")

  expect_equal(res$matched_price, 20)
  expect_equal(res$wtp, 10)
  expect_false(res$extrapolated)
})

test_that("closest_without_going_over keeps the change at or above the reference share", {
  cjt <- tiny_conjoint(f2 = 0.8)
  res <- wtp(cjt, tiny_reference(cjt), match = "closest_without_going_over")

  expect_equal(res$matched_price, 10)
  expect_gte(res$alternative_share, res$reference_share)
})

test_that("discrete matches at the edge of the price range point to extrapolate", {
  cjt <- tiny_conjoint(f2 = 2)

  expect_snapshot(res <- wtp(cjt, tiny_reference(cjt), match = "closest"))
  expect_equal(res$matched_price, 20)
})

test_that("the match nearest the reference price wins when the price curve reverses", {
  cjt <- tiny_conjoint(
    f2 = 0.75,
    price_levels = c("$10", "$20", "$30"),
    price_utils = c(1, 0, 0.5)
  )
  res <- wtp(cjt, product(cjt, c("$10", "F1")))

  expect_equal(res$matched_price, 17.5)
})

test_that("price_values supplies numbers for levels that do not contain any", {
  cjt <- tiny_conjoint(f2 = 0.5, price_levels = c("Low", "High"))
  pr <- product(cjt, c("Low", "F1"))

  expect_snapshot(error = TRUE, wtp(cjt, pr))
  res <- wtp(cjt, pr, price_values = c(Low = 10, High = 20))
  expect_equal(res$matched_price, 15)
})

test_that("price levels do not need to be in order", {
  cjt <- tiny_conjoint(
    f2 = 0.5,
    price_levels = c("$20", "$10"),
    price_utils = c(0, 1)
  )

  res <- wtp(cjt, product(cjt, c("$10", "F1")))

  expect_equal(res$matched_price, 15)
})

test_that("scaling_factor is applied to the reference and the alternatives", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels, name = "Flagship")

  res <- suppressMessages(wtp(cjt, pr, scaling_factor = 2))

  expect_equal(
    unique(res$reference_share),
    run_scenario(cjt, competitive_set(pr), scaling_factor = 2)$share_Flagship
  )
})

test_that("fewer than 10 respondents is an error", {
  cjt <- tiny_conjoint(n = 9)

  expect_snapshot(error = TRUE, wtp(cjt, tiny_reference(cjt)))
  expect_error(
    wtp_between(cjt, tiny_reference(cjt), tiny_reference(cjt)),
    "at least 10 respondents"
  )
})

test_that("fewer than 30 respondents is a warning", {
  cjt <- tiny_conjoint(n = 29)

  expect_snapshot(res <- wtp(cjt, tiny_reference(cjt)))
  expect_equal(res$matched_price, 15)
  expect_warning(
    wtp_between(cjt, tiny_reference(cjt), tiny_reference(cjt)),
    "only 29 respondents"
  )
})

test_that("10 and 30 respondents are the boundaries", {
  expect_warning(
    wtp(tiny_conjoint(n = 10), tiny_reference(tiny_conjoint())),
    "only 10"
  )
  expect_no_warning(wtp(tiny_conjoint(n = 30), tiny_reference(tiny_conjoint())))
})

test_that("invalid inputs error clearly", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels)
  no_price <- suppressWarnings(product(cjt, c("Northwind", "20 hours")))

  expect_snapshot(error = TRUE, {
    wtp(cjt, pr, price = "Cost")
    wtp(cjt, no_price)
    wtp(cjt, pr, match = "nearest")
    wtp(cjt, pr, price_values = c("$199" = 199))
    wtp(cjt, pr, multiple_select = "Nope")
  })
})

test_that("wtp_between returns one row describing the two products", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels, name = "Flagship")
  better <- product(
    cjt,
    c("Northwind", "$299", "30 hours", "512 GB", "Black"),
    name = "Better"
  )

  res <- suppressMessages(wtp_between(cjt, pr, better))

  expect_named(
    res,
    c(
      "product_name",
      "alternative_name",
      "reference_price",
      "matched_price",
      "wtp",
      "reference_share",
      "alternative_share",
      "extrapolated"
    )
  )
  expect_equal(nrow(res), 1L)
  expect_equal(res$product_name, "Flagship")
  expect_equal(res$alternative_name, "Better")
  expect_equal(res$wtp, res$matched_price - res$reference_price)
  expect_gt(res$wtp, 0)
})

test_that("wtp_between agrees with wtp for a single-level change", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels)
  silver <- product(cjt, c("Northwind", "$299", "20 hours", "256 GB", "Silver"))

  between <- suppressMessages(wtp_between(cjt, pr, silver))
  single <- suppressMessages(wtp(cjt, pr))
  single <- single[single$level == "Silver", ]

  expect_equal(between$wtp, single$wtp)
  expect_equal(between$alternative_name, "(unnamed)")
})

test_that("a product has zero willingness to pay against itself", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels)

  res <- wtp_between(cjt, pr, pr)

  expect_equal(res$wtp, 0)
})

test_that("wtp_between solves for the price of the alternative", {
  cjt <- tiny_conjoint(f2 = 0.5)
  f2 <- product(cjt, c("$10", "F2"), name = "B")

  res <- wtp_between(cjt, tiny_reference(cjt), f2)

  expect_equal(res$matched_price, 15)
  expect_equal(res$wtp, 5)
})

test_that("a different price on the alternative is ignored with a warning", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels)
  pricey <- product(cjt, c("Northwind", "$399", "30 hours", "256 GB", "Black"))
  at_reference <- product(
    cjt,
    c("Northwind", "$299", "30 hours", "256 GB", "Black")
  )

  expect_snapshot(res <- wtp_between(cjt, pr, pricey))
  expect_equal(
    res,
    suppressMessages(wtp_between(cjt, pr, at_reference))
  )
})

test_that("wtp_between rejects an alternative that is not a product", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels)

  expect_snapshot(error = TRUE, wtp_between(cjt, pr, "30 hours"))
})

test_that("wtp weights the shares it matches", {
  cjt <- sample_conjoint()
  cjt$w <- rep(1:3, length.out = nrow(cjt))
  pr <- product(cjt, flagship_levels, name = "Flagship")

  weighted <- suppressMessages(wtp(cjt, pr, wt = w))
  duplicated <- dplyr::slice(cjt, rep(seq_len(nrow(cjt)), cjt$w))
  expect_equal(weighted, suppressMessages(wtp(duplicated, pr)))
  expect_equal(
    unique(weighted$reference_share),
    run_scenario(cjt, competitive_set(pr), wt = w)$share_Flagship
  )
})

test_that("wtp with wt = NULL matches the unweighted result", {
  cjt <- sample_conjoint()
  pr <- product(cjt, flagship_levels, name = "Flagship")
  expect_identical(
    suppressMessages(wtp(cjt, pr, wt = NULL)),
    suppressMessages(wtp(cjt, pr))
  )
})

test_that("wtp_between weights the shares it matches", {
  cjt <- sample_conjoint()
  cjt$w <- rep(1:3, length.out = nrow(cjt))
  pr <- product(cjt, flagship_levels)
  silver <- product(cjt, c("Northwind", "$299", "20 hours", "256 GB", "Silver"))

  between <- suppressMessages(wtp_between(cjt, pr, silver, wt = w))
  single <- suppressMessages(wtp(cjt, pr, wt = w))
  expect_equal(between$wtp, single$wtp[single$level == "Silver"])
})

test_that("wtp rejects invalid weights", {
  cjt <- sample_conjoint()
  cjt$w <- c(-1, rep(1, nrow(cjt) - 1))
  pr <- product(cjt, flagship_levels)
  expect_snapshot(error = TRUE, wtp(cjt, pr, wt = w))
})
