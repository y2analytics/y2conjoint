test_that("compute_product_utility combines within and sums across collections", {
  cjt <- sample_conjoint()
  p <- product(
    cjt,
    c("Northwind", "Cascade", "$199", "20 hours", "256 GB", "Black")
  )
  expected <- pmax(cjt$Northwind, cjt[["Cascade"]]) +
    cjt[["$199"]] +
    cjt[["20 hours"]] +
    cjt[["256 GB"]] +
    cjt[["Black"]]
  expect_equal(compute_product_utility(cjt, p), expected)
})

test_that("compute_product_utility accepts a per-collection combine_fn", {
  cjt <- sample_conjoint()
  p <- product(
    cjt,
    c("Northwind", "Cascade", "$199", "20 hours", "256 GB", "Black")
  )
  # Sum brand levels, leave the rest to the pmax fallback.
  expected <- (cjt$Northwind + cjt[["Cascade"]]) +
    cjt[["$199"]] +
    cjt[["20 hours"]] +
    cjt[["256 GB"]] +
    cjt[["Black"]]
  actual <- compute_product_utility(cjt, p, combine_fn = list(Brand = `+`))
  expect_equal(actual, expected)
})

test_that("run_scenario rejects combine_fn naming an unknown collection", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  expect_snapshot(
    error = TRUE,
    run_scenario(cjt, cs, combine_fn = list(Colour = pmax))
  )
})

test_that("run_scenario returns one named share_* column per product plus competitive_set", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    ),
    product(cjt, c("Cascade", "$299", "10 hours", "128 GB", "Blue"), name = "B")
  )
  out <- run_scenario(cjt, cs)
  expect_named(out, c("competitive_set", "share_A", "share_B", "share_NONE"))
  expect_equal(nrow(out), 1)
})

test_that("run_scenario names unnamed products sequentially", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(cjt, c("Northwind", "$199", "20 hours", "256 GB", "Black")),
    product(cjt, c("Cascade", "$299", "10 hours", "128 GB", "Blue"))
  )
  out <- run_scenario(cjt, cs)
  expect_named(
    out,
    c("competitive_set", "share_product_1", "share_product_2", "share_NONE")
  )
})

test_that("run_scenario matches a hand-computed softmax", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  util_a <- cjt$Northwind +
    cjt[["$199"]] +
    cjt[["20 hours"]] +
    cjt[["256 GB"]] +
    cjt[["Black"]]
  util_none <- cjt$NONE
  row_max <- pmax(util_a, util_none)
  exp_a <- exp(util_a - row_max)
  exp_none <- exp(util_none - row_max)
  share_a <- round(mean(exp_a / (exp_a + exp_none)), 3)
  expect_equal(run_scenario(cjt, cs)$share_A, share_a)
})

test_that("run_scenario .by adds group_var, group_level, and n columns", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  out <- run_scenario(cjt, cs, .by = region)

  expect_named(
    out,
    c(
      "competitive_set",
      "group_var",
      "group_level",
      "n",
      "share_A",
      "share_NONE"
    )
  )
  expect_true(all(out$group_var == "region"))
  expect_setequal(out$group_level, as.character(unique(cjt$region)))
  # Subgroup sizes partition the sample.
  expect_equal(sum(out$n), nrow(cjt))
})

test_that("run_scenario .by stacks several grouping variables marginally", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  out <- run_scenario(cjt, cs, .by = c(region, gender))

  expect_setequal(unique(out$group_var), c("region", "gender"))
  # Each variable's subgroups independently partition the sample.
  totals <- dplyr::summarise(out, total = sum(n), .by = group_var)
  expect_true(all(totals$total == nrow(cjt)))
})

test_that("run_scenario subgroup shares match a manual subset", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  out <- run_scenario(cjt, cs, .by = region)

  first <- sort(unique(cjt$region))[1]
  manual <- run_scenario(dplyr::filter(cjt, region == first), cs)
  expect_equal(
    out$share_A[out$group_level == first],
    manual$share_A
  )
})

test_that("run_scenario .by places missing values in their own subgroup", {
  cjt <- sample_conjoint()
  cjt <- dplyr::mutate(
    cjt,
    seg = rep(c("A", "B", NA), length.out = dplyr::n())
  )
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  out <- run_scenario(cjt, cs, .by = seg)

  expect_true(anyNA(out$group_level))
  na_row <- out[is.na(out$group_level), ]
  expect_equal(na_row$n, sum(is.na(cjt$seg)))
  # A missing value does not silently vanish: subgroup sizes still add up.
  expect_equal(sum(out$n), nrow(cjt))
})

test_that("run_scenario .by uses value labels for haven_labelled columns", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  out <- run_scenario(cjt, cs, .by = education)

  labels <- names(attr(cjt$education, "labels"))
  # Rows are labelled in human terms, in the label (code) order, not bare codes.
  expect_equal(out$group_level, labels)
  expect_equal(sum(out$n), nrow(cjt))
})

test_that("run_scenario returns a plain tibble with a competitive_set column", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    ),
    name = "Launch"
  )
  out <- run_scenario(cjt, cs)

  expect_s3_class(out, "tbl_df")
  expect_false(inherits(out, "collected_df"))
  expect_equal(out$competitive_set, "Launch")
  expect_named(out, c("competitive_set", "share_A", "share_NONE"))
})

test_that("run_scenario accepts a list of competitive sets and stacks rows", {
  cjt <- sample_conjoint()
  launch <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    ),
    name = "Launch"
  )
  refresh <- competitive_set(
    product(
      cjt,
      c("Meridian", "$399", "30 hours", "512 GB", "Blue"),
      name = "B"
    ),
    name = "Refresh"
  )
  out <- run_scenario(cjt, list(launch, refresh))

  expect_equal(out$competitive_set, c("Launch", "Refresh"))
  expect_named(out, c("competitive_set", "share_A", "share_NONE", "share_B"))
  # Each set is scored independently, so its column matches a solo run. The
  # product from the other set is absent from this set's row (NA).
  launch_row <- out[out$competitive_set == "Launch", ]
  refresh_row <- out[out$competitive_set == "Refresh", ]
  expect_equal(launch_row$share_A, run_scenario(cjt, launch)$share_A)
  expect_equal(refresh_row$share_B, run_scenario(cjt, refresh)$share_B)
  expect_true(is.na(launch_row$share_B))
  expect_true(is.na(refresh_row$share_A))
})

test_that("run_scenario reuses a device column shared by several sets", {
  cjt <- sample_conjoint()
  first <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "Value"
    ),
    product(
      cjt,
      c("Meridian", "$399", "30 hours", "512 GB", "Black"),
      name = "Premium"
    ),
    name = "Launch"
  )
  second <- competitive_set(
    product(
      cjt,
      c("Cascade", "$299", "30 hours", "512 GB", "Blue"),
      name = "Value"
    ),
    name = "Refresh"
  )
  # "Value" is defined differently in each set, so this also triggers the
  # mismatched-definition warning tested separately below.
  expect_warning(
    out <- run_scenario(cjt, list(first, second)),
    "defined differently"
  )

  # "Value" is shared by both sets and stays a single share_Value column; each
  # set's row holds its own share for it. "Premium" only appears in Launch, so
  # it is NA for Refresh.
  expect_named(
    out,
    c("competitive_set", "share_Value", "share_Premium", "share_NONE")
  )
  expect_true(is.na(out$share_Premium[out$competitive_set == "Refresh"]))
})

test_that("run_scenario names an unnamed set set_i", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  out <- run_scenario(cjt, list(cs))
  expect_equal(out$competitive_set, "set_1")
})

test_that("run_scenario combines competitive_set with .by grouping across sets", {
  cjt <- sample_conjoint()
  launch <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    ),
    name = "Launch"
  )
  refresh <- competitive_set(
    product(
      cjt,
      c("Meridian", "$399", "30 hours", "512 GB", "Blue"),
      name = "B"
    ),
    name = "Refresh"
  )
  out <- run_scenario(cjt, list(launch, refresh), .by = region)

  expect_named(
    out,
    c(
      "competitive_set",
      "group_var",
      "group_level",
      "n",
      "share_A",
      "share_NONE",
      "share_B"
    )
  )
  expect_setequal(out$competitive_set, c("Launch", "Refresh"))
  # Each set still partitions the whole sample across its own subgroup rows.
  totals <- dplyr::summarise(out, total = sum(n), .by = competitive_set)
  expect_true(all(totals$total == nrow(cjt)))
})

test_that("run_scenario excludes NONE when the set's none property is FALSE", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    ),
    product(
      cjt,
      c("Meridian", "$399", "30 hours", "512 GB", "Black"),
      name = "B"
    ),
    none = FALSE
  )
  out <- run_scenario(cjt, cs)

  # With NONE excluded, the two products are the only options and their
  # shares must sum to 1 (up to rounding).
  expect_equal(out$share_A + out$share_B, 1)
})

test_that("run_scenario matches a hand-computed softmax without NONE", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    ),
    product(
      cjt,
      c("Meridian", "$399", "30 hours", "512 GB", "Black"),
      name = "B"
    ),
    none = FALSE
  )
  util_a <- cjt$Northwind +
    cjt[["$199"]] +
    cjt[["20 hours"]] +
    cjt[["256 GB"]] +
    cjt[["Black"]]
  util_b <- cjt$Meridian +
    cjt[["$399"]] +
    cjt[["30 hours"]] +
    cjt[["512 GB"]] +
    cjt[["Black"]]
  row_max <- pmax(util_a, util_b)
  exp_a <- exp(util_a - row_max)
  exp_b <- exp(util_b - row_max)
  share_a <- round(mean(exp_a / (exp_a + exp_b)), 3)
  expect_equal(run_scenario(cjt, cs)$share_A, share_a)
})

test_that("run_scenario applies none independently across multiple sets", {
  cjt <- sample_conjoint()
  with_none <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    ),
    name = "Launch"
  )
  without_none <- competitive_set(
    product(
      cjt,
      c("Meridian", "$399", "30 hours", "512 GB", "Black"),
      name = "B"
    ),
    name = "Refresh",
    none = FALSE
  )
  out <- run_scenario(cjt, list(with_none, without_none))
  launch_row <- out[out$competitive_set == "Launch", ]
  refresh_row <- out[out$competitive_set == "Refresh", ]

  # A lone product with NONE excluded takes 100% share.
  expect_equal(refresh_row$share_B, 1)
  # The other set is unaffected and still competes against NONE.
  expect_equal(
    launch_row$share_A,
    run_scenario(cjt, with_none)$share_A
  )
})

test_that("run_scenario rejects a list holding a non-competitive_set", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  expect_error(run_scenario(cjt, list(cs, "nope")), "competitive_set")
})

test_that("run_scenario warns when a product name is defined differently across sets", {
  cjt <- sample_conjoint()
  launch <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "Value"
    ),
    name = "Launch"
  )
  refresh <- competitive_set(
    product(
      cjt,
      c("Cascade", "$399", "30 hours", "512 GB", "Blue"),
      name = "Value"
    ),
    name = "Refresh"
  )
  expect_snapshot(
    . <- run_scenario(cjt, list(launch, refresh)),
    cnd_class = TRUE
  )
})

test_that("run_scenario stays silent when a shared product name is defined identically", {
  cjt <- sample_conjoint()
  launch <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "Value"
    ),
    name = "Launch"
  )
  same_again <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "Value"
    ),
    name = "Encore"
  )
  expect_no_warning(run_scenario(cjt, list(launch, same_again)))
})

test_that("run_scenario stays silent for a single competitive set", {
  cjt <- sample_conjoint()
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "Value"
    ),
    name = "Launch"
  )
  expect_no_warning(run_scenario(cjt, cs))
  expect_no_warning(run_scenario(cjt, list(cs)))
})

test_that("run_scenario stays silent when distinctly-named products differ across sets", {
  cjt <- sample_conjoint()
  launch <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    ),
    name = "Launch"
  )
  refresh <- competitive_set(
    product(
      cjt,
      c("Cascade", "$399", "30 hours", "512 GB", "Blue"),
      name = "B"
    ),
    name = "Refresh"
  )
  expect_no_warning(run_scenario(cjt, list(launch, refresh)))
})

# Weights -----------------------------------------------------------------

weighted_market <- function(cjt) {
  competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    ),
    product(cjt, c("Cascade", "$299", "10 hours", "128 GB", "Blue"), name = "B")
  )
}

test_that("run_scenario with wt = NULL matches the unweighted result", {
  cjt <- sample_conjoint()
  cs <- weighted_market(cjt)
  expect_identical(run_scenario(cjt, cs, wt = NULL), run_scenario(cjt, cs))
})

test_that("weighted run_scenario matches a hand-computed weighted softmax", {
  cjt <- sample_conjoint()
  cjt$w <- seq(0.5, 2, length.out = nrow(cjt))
  cs <- competitive_set(
    product(
      cjt,
      c("Northwind", "$199", "20 hours", "256 GB", "Black"),
      name = "A"
    )
  )
  util_a <- cjt$Northwind +
    cjt[["$199"]] +
    cjt[["20 hours"]] +
    cjt[["256 GB"]] +
    cjt[["Black"]]
  p_a <- 1 / (1 + exp(cjt$NONE - util_a))
  expected <- round(stats::weighted.mean(p_a, cjt$w), 3)

  out <- run_scenario(cjt, cs, wt = w)
  expect_equal(out$share_A, expected)
  expect_false(isTRUE(all.equal(out$share_A, run_scenario(cjt, cs)$share_A)))
})

test_that("run_scenario weights every competitive set in a list", {
  cjt <- sample_conjoint()
  cjt$w <- rep(1:3, length.out = nrow(cjt))
  cs <- weighted_market(cjt)
  refresh <- competitive_set(
    product(
      cjt,
      c("Meridian", "$399", "30 hours", "512 GB", "Black"),
      name = "C"
    ),
    name = "Refresh"
  )
  out <- run_scenario(cjt, list(cs, refresh), wt = w)
  expect_equal(out$share_C[2], run_scenario(cjt, refresh, wt = w)$share_C)
})

test_that("run_scenario rejects invalid weights", {
  cjt <- sample_conjoint()
  cs <- weighted_market(cjt)
  cjt$w_chr <- "1"
  cjt$w_na <- c(NA, rep(1, nrow(cjt) - 1))
  cjt$w_neg <- c(-1, rep(1, nrow(cjt) - 1))
  cjt$w_zero <- 0
  expect_snapshot(error = TRUE, run_scenario(cjt, cs, wt = w_chr))
  expect_snapshot(error = TRUE, run_scenario(cjt, cs, wt = w_na))
  expect_snapshot(error = TRUE, run_scenario(cjt, cs, wt = w_neg))
  expect_snapshot(error = TRUE, run_scenario(cjt, cs, wt = w_zero))
  expect_snapshot(error = TRUE, run_scenario(cjt, cs, wt = 1))
  expect_snapshot(error = TRUE, run_scenario(cjt, cs, wt = not_a_column))
})

test_that("run_scenario warns once about subgroups weighted to zero", {
  cjt <- sample_conjoint()
  first <- sort(unique(cjt$region))[1]
  cjt$w <- dplyr::if_else(cjt$region == first, 0, 1)
  cs <- weighted_market(cjt)
  refresh <- competitive_set(
    product(
      cjt,
      c("Meridian", "$399", "30 hours", "512 GB", "Black"),
      name = "C"
    ),
    name = "Refresh"
  )

  expect_snapshot(
    out <- run_scenario(cjt, list(cs, refresh), wt = w, .by = c(region, gender))
  )
  zero <- out[out$group_level == first, ]
  expect_true(all(is.na(zero$share_A[1]), is.na(zero$share_NONE)))
  expect_false(anyNA(out$share_A[
    out$group_level != first & out$competitive_set == "set_1"
  ]))
})

# n_method ----------------------------------------------------------------

test_that("run_scenario n_method controls the n column", {
  cjt <- sample_conjoint()
  cjt$w <- seq(0.5, 2, length.out = nrow(cjt))
  cs <- weighted_market(cjt)
  regions <- sort(unique(cjt$region))
  w_by_region <- split(cjt$w, factor(cjt$region, levels = regions))

  unweighted <- run_scenario(cjt, cs, wt = w, .by = region)
  weighted <- run_scenario(cjt, cs, wt = w, n_method = "weighted", .by = region)
  kish <- run_scenario(cjt, cs, wt = w, n_method = "kish", .by = region)

  expect_equal(unweighted$n, unname(lengths(w_by_region)))
  expect_equal(weighted$n, unname(purrr::map_dbl(w_by_region, sum)))
  expect_equal(
    kish$n,
    unname(purrr::map_dbl(w_by_region, \(w) sum(w)^2 / sum(w^2)))
  )
  # Unequal weights shrink the effective sample size below the head count.
  expect_true(all(kish$n < unweighted$n))
  # n_method changes only n, never the shares.
  expect_equal(
    weighted[names(weighted) != "n"],
    unweighted[names(unweighted) != "n"]
  )
})

test_that("run_scenario rejects an unknown n_method", {
  cjt <- sample_conjoint()
  expect_snapshot(
    error = TRUE,
    run_scenario(cjt, weighted_market(cjt), n_method = "effective")
  )
})
