test_that("sensitivity_analysis returns the documented columns", {
  cjt <- sample_conjoint()
  pr <- product(
    cjt,
    c("Northwind", "$299", "20 hours", "256 GB", "Black"),
    name = "Flagship"
  )

  res <- sensitivity_analysis(cjt, multiple_select = "Brand", product = pr)

  expect_named(
    res,
    c(
      "feature",
      "level",
      "comparison",
      "preference_share",
      "baseline",
      "delta",
      "product_name"
    )
  )
  expect_setequal(res$comparison, c("added_in", "replaced"))
  expect_true(all(res$product_name == "Flagship"))
  expect_equal(res$delta, res$preference_share - res$baseline)
  expect_length(unique(res$baseline), 1L)
})

test_that("multiple_select is optional and defaults to all single-select", {
  cjt <- sample_conjoint()
  pr <- product(cjt, c("Northwind", "$299", "20 hours", "256 GB", "Black"))

  res <- sensitivity_analysis(cjt, pr)

  expect_equal(
    res,
    sensitivity_analysis(cjt, pr, multiple_select = character())
  )
  expect_setequal(res$comparison, "replaced")
})

test_that("single-select collections replace the current level with each other level", {
  cjt <- sample_conjoint()
  pr <- product(cjt, c("Northwind", "$299", "20 hours", "256 GB", "Black"))

  res <- sensitivity_analysis(cjt, multiple_select = character(), product = pr)
  price <- dplyr::filter(res, feature == "Price")

  expect_setequal(price$comparison, "replaced")
  # Every price level except the currently selected one.
  expect_setequal(price$level, setdiff(c("$199", "$299", "$399"), "$299"))
})

test_that("multiple-select collections add and remove one level at a time", {
  cjt <- sample_conjoint()
  co <- product(
    cjt,
    c("Northwind", "Cascade", "$299", "20 hours", "256 GB", "Black")
  )

  res <- sensitivity_analysis(cjt, multiple_select = "Brand", product = co)
  brand <- dplyr::filter(res, feature == "Brand")

  # Meridian can be added; the two selected brands can each be taken out.
  expect_setequal(
    brand$comparison[brand$level == "Meridian"],
    "added_in"
  )
  expect_setequal(
    brand$level[brand$comparison == "taken_out"],
    c("Northwind", "Cascade")
  )
})

test_that("taken_out is skipped when only one level is selected", {
  cjt <- sample_conjoint()
  pr <- product(cjt, c("Northwind", "$299", "20 hours", "256 GB", "Black"))

  res <- sensitivity_analysis(cjt, multiple_select = "Brand", product = pr)

  expect_false("taken_out" %in% res$comparison)
})

test_that("unknown multiple_select names error", {
  cjt <- sample_conjoint()
  pr <- product(cjt, c("Northwind", "$299", "20 hours", "256 GB", "Black"))

  expect_snapshot(
    error = TRUE,
    sensitivity_analysis(cjt, multiple_select = "Brnd", product = pr)
  )
})

test_that("absence levels are recorded as replaced swaps, never paired", {
  cols <- list(
    collection(
      "Camera",
      c("No camera", "8 MP", "12 MP"),
      absence = "No camera"
    ),
    collection("Brand", c("A", "B"))
  )
  data <- tibble::tibble(
    `No camera` = c(0, 0),
    `8 MP` = c(1, 1),
    `12 MP` = c(2, 2),
    A = c(1, 1),
    B = c(0, 0),
    NONE = c(0, 0)
  )
  cjt <- new_conjoint_df(data, collections = cols, none = "NONE")

  # Camera currently holds a feature (8 MP); adding "No camera" would pair the
  # absence level with a feature, so it must become a replaced swap instead.
  pr <- product(cols, c("8 MP", "A"))
  res <- sensitivity_analysis(cjt, multiple_select = "Camera", product = pr)
  camera <- dplyr::filter(res, feature == "Camera")

  expect_equal(
    camera$comparison[camera$level == "No camera"],
    "replaced"
  )
  # A genuine feature addition is still an added_in.
  expect_equal(
    camera$comparison[camera$level == "12 MP"],
    "added_in"
  )
})

test_that("sensitivity_analysis weights the baseline and every modification", {
  cjt <- sample_conjoint()
  cjt$w <- rep(1:3, length.out = nrow(cjt))
  pr <- product(
    cjt,
    c("Northwind", "$299", "20 hours", "256 GB", "Black"),
    name = "Flagship"
  )

  weighted <- sensitivity_analysis(cjt, pr, wt = w)
  duplicated <- dplyr::slice(cjt, rep(seq_len(nrow(cjt)), cjt$w))
  expect_equal(weighted, sensitivity_analysis(duplicated, pr))
  expect_equal(
    unique(weighted$baseline),
    run_scenario(cjt, competitive_set(pr), wt = w)$share_Flagship
  )
  expect_false(isTRUE(all.equal(weighted, sensitivity_analysis(cjt, pr))))
})


test_that("sensitivity_analysis rejects invalid weights", {
  cjt <- sample_conjoint()
  cjt$w <- c(NA, rep(1, nrow(cjt) - 1))
  pr <- product(cjt, c("Northwind", "$299", "20 hours", "256 GB", "Black"))
  expect_snapshot(error = TRUE, sensitivity_analysis(cjt, pr, wt = w))
})
