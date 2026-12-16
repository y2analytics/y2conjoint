#' Willingness to pay for single-level product changes
#'
#' Estimates how much more (or less) respondents would pay for a product that
#' differs from `product` by one level. The reference [product] (A) is scored
#' against the NONE outside good to get its preference share. Each change (A')
#' is then scored the same way while its price is varied, and the price at which
#' A''s share equals A's is found. `wtp` is that price minus A's price: positive
#' when A' is worth a premium, negative when it needs a discount.
#'
#' The changes are the same as in [sensitivity_analysis()], one level at a time
#' and never in combination, except that price itself is skipped:
#'
#' * **Single-select** collections (the default) have the current level replaced
#'   by each other level in turn (`comparison = "replaced"`).
#' * **Multiple-select** collections (those named in `multiple_select`) have each
#'   not-yet-selected level added (`"added_in"`) and, when two or more levels are
#'   already selected, each selected level removed (`"taken_out"`).
#'
#' To compare two specific products instead, use [wtp_between()].
#'
#' @section Matching:
#' Price is only measured at the levels in the conjoint, so `match` controls how
#' the equal-share price is found:
#'
#' * `"extrapolate"` (the default) solves for the exact price. Each
#'   respondent's price utility is interpolated linearly between the price
#'   levels in the conjoint, which gives a share at any price, and the price
#'   where the shares are equal is found numerically. Outside the lowest and
#'   highest price levels the first or last segment is extended (never below a
#'   price of 0); such rows are flagged in `extrapolated`. If the shares are
#'   equal at more than one price, the one nearest the reference price is used.
#' * `"closest"` uses the price level whose share is nearest A's.
#' * `"closest_without_going_over"` uses the highest price level at which A'
#'   still has at least A's share. This is a conservative (lower-bound)
#'   estimate, and is `NA` when A' falls short of A even at the lowest price.
#'
#' A change that cannot be matched gets `NA` and a warning.
#'
#' @section Sample size:
#' Shares are averaged over respondents, so the match is noisy when there are
#' few of them. `x` must have at least 10 respondents (rows), and a warning is
#' given for fewer than 30. These limits count respondents, not their weights,
#' even when `wt` is supplied.
#'
#' @inheritParams sensitivity_analysis
#' @param product The reference [product] (A). It must select exactly one level
#'   of the `price` collection.
#' @param price The name of the price collection. Defaults to `"Price"`.
#' @param price_values Optional named numeric vector giving the numeric value of
#'   each price level, e.g. `c("$199" = 199, "$299" = 299)`. By default the
#'   number is read from the level name with [price_to_numeric()], which fails
#'   if a level contains no number or more than one.
#' @param match How to find the price where shares are equal: `"extrapolate"`,
#'   `"closest"`, or `"closest_without_going_over"`. See Matching.
#'
#' @return A tibble with one row per change and the columns:
#'   `feature` (collection name), `level` (the level added, removed, or
#'   substituted), `comparison` (`"added_in"`, `"taken_out"`, or `"replaced"`),
#'   `reference_price` (A's price), `matched_price` (the price at which A'
#'   matches A), `wtp` (`matched_price - reference_price`), `reference_share`
#'   (A's share), `alternative_share` (A''s share at the matched price),
#'   `extrapolated` (whether `matched_price` lies outside the price levels in
#'   the conjoint), and `product_name`. Changes that cannot be matched get `NA`
#'   in the price and share columns.
#' @examples
#' cjt <- conjoint_df(example_utilities, example_crosswalk)
#' flagship <- product(
#'   cjt,
#'   c("Northwind", "$299", "20 hours", "256 GB", "Black"),
#'   name = "Flagship"
#' )
#'
#' wtp(cjt, flagship)
#'
#' # Treat Brand as multiple-select and match to the nearest price level.
#' wtp(cjt, flagship, multiple_select = "Brand", match = "closest")
#'
#' # Match weighted preference shares.
#' cjt$weight <- dplyr::if_else(cjt$gender == "Female", 1.2, 0.8)
#' wtp(cjt, flagship, wt = weight)
#' @export
wtp <- function(
  x,
  product,
  multiple_select = character(),
  price = "Price",
  price_values = NULL,
  match = c("extrapolate", "closest", "closest_without_going_over"),
  combine_fn = pmax,
  scaling_factor = 1,
  wt = NULL
) {
  match <- rlang::arg_match(match)
  collections <- get_collections(x)
  collection_names <- purrr::map_chr(collections, \(cl) cl@name)
  check_multiple_select(multiple_select, collection_names)
  check_wtp_inputs(x, product, price, combine_fn)
  weights <- eval_wt(x, rlang::enquo(wt))

  grid <- modification_grid(
    product,
    collections,
    multiple_select,
    exclude = price
  )
  if (nrow(grid) == 0) {
    cli::cli_abort(c(
      "x" = "There is nothing to compare {.arg product} against.",
      "i" = "It has no single-level changes outside {.field {price}}."
    ))
  }
  alternatives <- purrr::map2(grid$feature, grid$new_levels, function(f, lv) {
    set_selection(product, f, lv)
  })

  prices <- resolve_prices(x, price, price_values)
  matches <- match_alternatives(
    x,
    product,
    alternatives,
    prices,
    price,
    match,
    combine_fn,
    scaling_factor,
    weights
  )
  result <- dplyr::bind_cols(
    grid[c("feature", "level", "comparison")],
    matches,
    tibble::tibble(product_name = product_display_name(product))
  )
  labels <- paste0(
    result$feature,
    ": ",
    result$level,
    " (",
    result$comparison,
    ")"
  )
  report_matches(result, labels, match, range(prices))
  result
}

#' Willingness to pay between two products
#'
#' Estimates how much more (or less) respondents would pay for `alternative`
#' than for `product`. It works like [wtp()], but compares two specific
#' products rather than every single-level change: `product` (A) and
#' `alternative` (A') are each scored against the NONE outside good, A''s price
#' is varied until its preference share equals A's, and `wtp` is that price
#' minus A's price.
#'
#' The price of `alternative` is always solved for, so any price level it
#' selects is ignored, with a warning if it differs from the price of `product`.
#'
#' @inheritSection wtp Matching
#' @inheritSection wtp Sample size
#'
#' @inheritParams wtp
#' @param product The reference [product] (A). It must select exactly one level
#'   of the `price` collection.
#' @param alternative The [product] (A') to find a price for. It must reference
#'   the same collections as `product`.
#'
#' @return A one-row tibble with the columns `product_name` (A's name),
#'   `alternative_name` (A''s name), `reference_price`, `matched_price`, `wtp`,
#'   `reference_share`, `alternative_share`, and `extrapolated`. See [wtp()] for
#'   what they mean. `matched_price`, `wtp`, and `alternative_share` are `NA`
#'   when the products cannot be matched.
#' @examples
#' cjt <- conjoint_df(example_utilities, example_crosswalk)
#' flagship <- product(
#'   cjt,
#'   c("Northwind", "$299", "20 hours", "256 GB", "Black"),
#'   name = "Flagship"
#' )
#' upgrade <- product(
#'   cjt,
#'   c("Northwind", "$299", "30 hours", "512 GB", "Black"),
#'   name = "Upgrade"
#' )
#'
#' wtp_between(cjt, flagship, upgrade)
#' @export
wtp_between <- function(
  x,
  product,
  alternative,
  price = "Price",
  price_values = NULL,
  match = c("extrapolate", "closest", "closest_without_going_over"),
  combine_fn = pmax,
  scaling_factor = 1,
  wt = NULL
) {
  match <- rlang::arg_match(match)
  check_wtp_inputs(x, product, price, combine_fn)
  check_alternative(x, product, alternative, price)
  weights <- eval_wt(x, rlang::enquo(wt))

  prices <- resolve_prices(x, price, price_values)
  matches <- match_alternatives(
    x,
    product,
    list(alternative),
    prices,
    price,
    match,
    combine_fn,
    scaling_factor,
    weights
  )
  result <- dplyr::bind_cols(
    tibble::tibble(
      product_name = product_display_name(product),
      alternative_name = product_display_name(alternative)
    ),
    matches
  )
  report_matches(result, result$alternative_name, match, range(prices))
  result
}

# One row per alternative: the price at which its mean share equals A's.
# `weights` (one per respondent, or NULL) weights those mean shares.
#' @keywords internal
match_alternatives <- function(
  x,
  product,
  alternatives,
  prices,
  price,
  match,
  combine_fn,
  scaling_factor,
  weights = NULL
) {
  reference_price <- unname(prices[product@selections[[price]]])
  price_utility <- do.call(cbind, purrr::map(names(prices), \(lv) x[[lv]])) *
    scaling_factor
  none_utility <- x[[get_none(x)]] * scaling_factor

  fixed_utility <- function(prod) {
    compute_product_utility(
      x,
      set_selection(prod, price, character()),
      combine_fn
    ) *
      scaling_factor
  }
  share_curve <- function(prod) {
    fixed <- fixed_utility(prod)
    function(p) {
      u <- fixed + interpolate_utility(price_utility, prices, p)
      mean_shares(matrix(c(u, none_utility), ncol = 2), weights)[[1]]
    }
  }

  reference_share <- share_curve(product)(reference_price)
  matches <- purrr::map(alternatives, function(alt) {
    match_price(
      share_curve(alt),
      reference_share,
      prices,
      reference_price,
      match
    )
  })

  matched_price <- round(unname(purrr::map_dbl(matches, "price")), 2)
  tibble::tibble(
    reference_price = reference_price,
    matched_price = matched_price,
    wtp = matched_price - reference_price,
    reference_share = round(reference_share, 3),
    alternative_share = round(unname(purrr::map_dbl(matches, "share")), 3),
    extrapolated = unname(purrr::map_lgl(matches, "extrapolated"))
  )
}

#' @keywords internal
check_wtp_inputs <- function(
  x,
  product,
  price,
  combine_fn,
  call = rlang::caller_env()
) {
  collection_names <- purrr::map_chr(get_collections(x), \(cl) cl@name)
  check_respondents(x, call)
  check_products_columns(x, list(product), call)
  check_combine_fn(combine_fn, x, call)
  check_price_collection(price, collection_names, product, call)
}

# Error below 10 respondents, warn below 30.
#' @keywords internal
check_respondents <- function(x, call = rlang::caller_env()) {
  n <- nrow(x)
  if (n < 10) {
    cli::cli_abort(
      c(
        "x" = "{.arg x} must have at least 10 respondents.",
        "i" = "It has {n}."
      ),
      call = call
    )
  }
  if (n < 30) {
    cli::cli_warn(
      c(
        "!" = "{.arg x} has only {n} respondents.",
        "i" = "Willingness to pay is unreliable with fewer than 30."
      ),
      call = call
    )
  }
  invisible()
}

#' @keywords internal
check_price_collection <- function(
  price,
  collection_names,
  product,
  call = rlang::caller_env()
) {
  if (
    !is.character(price) || length(price) != 1 || !price %in% collection_names
  ) {
    cli::cli_abort(
      c(
        "x" = "{.arg price} must name a single collection of {.arg x}.",
        "i" = "Available collections: {.field {collection_names}}."
      ),
      call = call
    )
  }
  selected <- product@selections[[price]]
  if (length(selected) != 1) {
    cli::cli_abort(
      c(
        "x" = "{.arg product} must select exactly one level of {.field {price}}.",
        "i" = "It selects {length(selected)}."
      ),
      call = call
    )
  }
  invisible()
}

# `alternative` must be a product over the same collections as `product`. Its
# price is ignored since it is solved for.
#' @keywords internal
check_alternative <- function(
  x,
  product,
  alternative,
  price,
  call = rlang::caller_env()
) {
  if (!is_product(alternative)) {
    cli::cli_abort(
      c(
        "x" = "{.arg alternative} must be a {.cls product}.",
        "i" = "You supplied {.obj_type_friendly {alternative}}."
      ),
      call = call
    )
  }
  check_products_columns(x, list(alternative), call)
  if (!setequal(names(alternative@selections), names(product@selections))) {
    cli::cli_abort(
      c(
        "x" = "{.arg alternative} must reference the same collections as {.arg product}."
      ),
      call = call
    )
  }
  alt_price <- alternative@selections[[price]]
  if (
    length(alt_price) > 0 && !setequal(alt_price, product@selections[[price]])
  ) {
    cli::cli_warn(
      c(
        "!" = "Ignoring the {.field {price}} of {.arg alternative}.",
        "i" = "Price is solved for, so it is not taken from the alternative."
      ),
      call = call
    )
  }
  invisible()
}

# Numeric price for each level of the price collection, sorted ascending.
#' @keywords internal
resolve_prices <- function(
  x,
  price,
  price_values,
  call = rlang::caller_env()
) {
  levels <- collection_levels(
    purrr::detect(get_collections(x), \(cl) cl@name == price)
  )

  if (is.null(price_values)) {
    prices <- suppressWarnings(price_to_numeric(levels))
    unreadable <- levels[is.na(prices)]
    if (length(unreadable) > 0) {
      cli::cli_abort(
        c(
          "x" = "Can't read a price from {cli::qty(unreadable)}level{?s} {.val {unreadable}}.",
          "i" = "Each price level must contain exactly one number, or supply {.arg price_values}."
        ),
        call = call
      )
    }
    names(prices) <- levels
  } else {
    check_price_values(price_values, levels, call)
    prices <- price_values[levels]
  }

  if (length(prices) < 2 || anyDuplicated(prices) > 0) {
    cli::cli_abort(
      c(
        "x" = "The price collection needs at least two distinct numeric prices.",
        "i" = "Prices found: {.val {unname(prices)}}."
      ),
      call = call
    )
  }
  sort(prices)
}

#' @keywords internal
check_price_values <- function(values, levels, call) {
  if (
    !is.numeric(values) || !is_fully_named(values) || !all(is.finite(values))
  ) {
    cli::cli_abort(
      c(
        "x" = "{.arg price_values} must be a named vector of finite numbers.",
        "i" = "You supplied {.obj_type_friendly {values}}."
      ),
      call = call
    )
  }
  missing <- setdiff(levels, names(values))
  unknown <- setdiff(names(values), levels)
  if (length(missing) > 0 || length(unknown) > 0) {
    cli::cli_abort(
      c(
        "x" = "{.arg price_values} must have exactly one value per price level.",
        "!" = if (length(missing) > 0) "Missing: {.val {missing}}.",
        "!" = if (length(unknown) > 0) "Not price levels: {.val {unknown}}.",
        "i" = "Price levels: {.val {levels}}."
      ),
      call = call
    )
  }
  invisible()
}

# Each respondent's price utility at price `p`, interpolated linearly between
# the prices in the conjoint (columns of `utilities`, ordered like `prices`) and extended
# along the first or last segment outside them.
#' @keywords internal
interpolate_utility <- function(utilities, prices, p) {
  i <- min(max(findInterval(p, prices), 1L), length(prices) - 1L)
  weight <- (p - prices[[i]]) / (prices[[i + 1]] - prices[[i]])
  utilities[, i] + weight * (utilities[, i + 1] - utilities[, i])
}

# The price at which `curve` (price -> share) reaches `target`, with the share
# there. `price` is NA when no price can be found.
#' @keywords internal
match_price <- function(curve, target, prices, reference_price, match) {
  gap <- unname(purrr::map_dbl(prices, curve)) - target
  price <- switch(
    match,
    extrapolate = solve_price(curve, target, prices, gap, reference_price),
    closest = prices[[which.min(abs(gap))]],
    closest_without_going_over = {
      under <- which(gap >= -1e-9)
      if (length(under) == 0) NA_real_ else max(prices[under])
    }
  )
  if (is.na(price)) {
    return(list(price = NA_real_, share = NA_real_, extrapolated = NA))
  }
  list(
    price = price,
    share = curve(price),
    extrapolated = price < min(prices) || price > max(prices)
  )
}

# Solve curve(p) == target. Inside the conjoint's price range the crossing
# nearest the reference price wins (a flat stretch at the target counts as the
# reference price itself); otherwise the search continues beyond the nearer end.
#' @keywords internal
solve_price <- function(curve, target, prices, gap, reference_price) {
  f <- \(p) curve(p) - target
  root <- \(lower, upper) {
    stats::uniroot(f, c(lower, upper), tol = 1e-8)$root
  }
  k <- length(prices)

  crossing <- which(gap[-k] * gap[-1] <= 0)
  if (length(crossing) > 0) {
    roots <- purrr::map_dbl(crossing, function(i) {
      if (gap[[i]] == 0 && gap[[i + 1]] == 0) {
        return(min(max(reference_price, prices[[i]]), prices[[i + 1]]))
      }
      root(prices[[i]], prices[[i + 1]])
    })
    return(roots[[which.min(abs(roots - reference_price))]])
  }

  if (all(gap > 0)) {
    span <- prices[[k]] - prices[[1]]
    lower <- prices[[k]]
    for (step in span * 2^(0:20)) {
      upper <- prices[[k]] + step
      if (f(upper) <= 0) {
        return(root(lower, upper))
      }
      lower <- upper
    }
    return(NA_real_)
  }

  if (f(0) < 0) NA_real_ else root(0, prices[[1]])
}

#' @keywords internal
unmatched_hint <- function(match) {
  if (match == "extrapolate") {
    "The shares never meet at a price of 0 or more."
  } else {
    "The alternative trails the reference even at the lowest price level."
  }
}

# Warn about rows with no match and message about extrapolated or edge matches.
# `labels` names each row of `result` in the messages.
#' @keywords internal
report_matches <- function(result, labels, match, price_range) {
  unmatched <- labels[is.na(result$matched_price)]
  if (length(unmatched) > 0) {
    cli::cli_warn(
      c(
        "!" = "No matching price for {cli::qty(unmatched)}alternative{?s} {.val {unmatched}}.",
        "i" = unmatched_hint(match)
      ),
      call = rlang::caller_env()
    )
  }

  extrapolated <- labels[result$extrapolated %in% TRUE]
  if (length(extrapolated) > 0) {
    cli::cli_inform(c(
      "i" = "Extrapolated beyond the price range of the conjoint ({.val {price_range[[1]]}} to {.val {price_range[[2]]}}) for {.val {extrapolated}}."
    ))
  }

  if (match != "extrapolate") {
    at_edge <- labels[
      (result$matched_price == price_range[[2]] &
        result$alternative_share > result$reference_share) |
        (result$matched_price == price_range[[1]] &
          result$alternative_share < result$reference_share)
    ]
    at_edge <- at_edge[!is.na(at_edge)]
    if (length(at_edge) > 0) {
      cli::cli_inform(c(
        "i" = "{.val {at_edge}} still differ{?s/} from the reference at the edge of the conjoint's price range, so the true match lies beyond it.",
        "i" = "Use {.code match = \"extrapolate\"} to estimate it."
      ))
    }
  }
  invisible(result)
}
