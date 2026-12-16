#' Compute the total utility of a product
#'
#' A [product] is a collection of one or more levels from
#' each collection (attribute). This function turns that description into a
#' single utility per respondent by:
#' 1. combining the selected levels *within* each collection into one value
#'    (e.g. [pmax()] takes the best available level, which is how co-branded
#'    products that list two brands are handled), and
#' 2. summing those per-collection values *across* collections.
#'
#' @param x A [conjoint_df].
#' @param product A [product].
#' @param combine_fn How to combine multiple selected levels within a collection.
#'   Either a single function applied to every collection (the default,
#'   [pmax()]), or a named list mapping collection names to functions. Any
#'   collection absent from the list falls back to [pmax()].
#'
#' @return A numeric vector, one utility per row of `x`.
#' @examples
#' cjt <- conjoint_df(example_utilities, example_crosswalk)
#' flagship <- product(
#'   cjt,
#'   c("Northwind", "$299", "20 hours", "256 GB", "Black"),
#'   name = "Flagship"
#' )
#' head(compute_product_utility(cjt, flagship))
#'
#' # Sum the brand levels of a co-branded product instead of taking the best.
#' co_brand <- product(
#'   cjt,
#'   c("Northwind", "Cascade", "$199", "20 hours", "256 GB", "Black")
#' )
#' head(compute_product_utility(cjt, co_brand, combine_fn = list(Brand = `+`)))
#' @export
compute_product_utility <- function(x, product, combine_fn = pmax) {
  # Keep only the collections this product actually selects a level from.
  selections <- purrr::keep(product@selections, \(levels) length(levels) > 0)

  # A product that selects nothing has zero utility for everyone.
  if (length(selections) == 0) {
    return(rep(0, nrow(x)))
  }

  # For each collection, combine its selected level columns into one utility
  # vector, then sum those vectors to get the product's total utility.
  per_collection <- purrr::imap(selections, function(levels, collection) {
    combine <- resolve_combine_fn(combine_fn, collection)
    level_utilities <- purrr::map(levels, \(level) x[[level]])
    rlang::inject(combine(!!!level_utilities))
  })
  purrr::reduce(per_collection, `+`)
}

#' Estimate preference shares for a competitive set
#'
#' Applies a logit (softmax) choice model: each respondent's utility for every
#' product is turned into a probability of choosing it, and those probabilities
#' are averaged across respondents to give each product's mean preference share.
#' The NONE competes for share as a "choose nothing" option and is
#' returned as a `share_NONE` column, unless a competitive set's `none`
#' property is `FALSE`, in which case that set's products are forced to
#' compete only against one another and no `share_NONE` column is produced for
#' it.
#'
#' @param x A [conjoint_df] of individual-level utilities.
#' @param competitive_set A [competitive_set], or a list of them. When a list is
#'   supplied, the scenario is run on each set individually and the results are
#'   row-bound together, one row per set. A `share_*` column shared by more
#'   than one set stays a single column, holding `NA` for any set whose
#'   products do not include it. Each set's own `none` property controls
#'   whether NONE competes for share within that set.
#' @param combine_fn How to combine multiple selected levels within a collection.
#'   Either a single function applied to every collection (the default,
#'   [pmax()]), or a named list mapping collection names to functions. Any
#'   collection absent from the list falls back to [pmax()].
#' @param scaling_factor A numeric multiplier applied to all utilities before the
#'   softmax. Values above 1 sharpen the choice probabilities toward the highest
#'   utility; values below 1 flatten them. Defaults to `1`.
#' @param wt <[`data-masking`][rlang::args_data_masking]> Optional bare
#'   column name of `x` holding respondent weights. When supplied, each
#'   respondent's choice probabilities are weighted by it in the average,
#'   giving weighted preference shares. Weights must be numeric, non-missing, non-negative, and
#'   not all zero. A `.by` subgroup whose weights are all zero gets `NA`
#'   shares, with a warning. Defaults to `NULL` (every respondent counts
#'   equally).
#' @param n_method How to compute the `n` column returned with `.by`:
#'   * `"unweighted"` (the default): the number of respondents in the
#'     subgroup.
#'   * `"weighted"`: the sum of the subgroup's weights.
#'   * `"kish"`: Kish's effective sample size, `sum(w)^2 / sum(w^2)`, which
#'     shrinks as the weights become more unequal.
#'
#'   Without `wt` every respondent has a weight of 1, so all three agree. Has
#'   no effect without `.by`, since there is then no `n` column.
#' @param .by Optional <[`tidy-select`][dplyr::dplyr_tidy_select]> columns to
#'   compute shares within. Each selected column is treated *marginally*: the
#'   sample is split by that column's values and shares are computed within each
#'   value, then the results for every selected column are stacked. Defaults to
#'   `NULL` (whole sample).
#'
#' @return A tibble with one row per competitive set (named by the set's
#'   `competitive_set` column, or `set_i` when unnamed) and one `share_*`
#'   column per product, plus `share_NONE` for each set that includes the
#'   option to buy no product. A product not present in a given set's row is `NA` there.
#'   When `.by` is supplied, each set instead contributes one row per grouping
#'   variable and value, carrying `group_var` (the grouping column),
#'   `group_level` (its value, as a string), and `n` (the subgroup's size, as
#'   chosen by `n_method`) alongside `competitive_set` and the `share_*`
#'   columns.
#' @examples
#' cjt <- conjoint_df(example_utilities, example_crosswalk)
#' market <- competitive_set(
#'   product(cjt, c("Northwind", "$199", "20 hours", "256 GB", "Black"), name = "Value"),
#'   product(cjt, c("Meridian", "$399", "30 hours", "512 GB", "Black"), name = "Premium"),
#'   name = "Launch"
#' )
#' run_scenario(cjt, market)
#'
#' # Sharpen the shares toward the most attractive product.
#' run_scenario(cjt, market, scaling_factor = 2)
#'
#' # Shares within each region, then within each gender, stacked.
#' run_scenario(cjt, market, .by = c(region, gender))
#'
#' # Weighted shares, using a column of respondent weights.
#' cjt$weight <- dplyr::if_else(cjt$gender == "Female", 1.2, 0.8)
#' run_scenario(cjt, market, wt = weight)
#'
#' # Weighted subgroup shares, with n as the effective sample size.
#' run_scenario(cjt, market, wt = weight, n_method = "kish", .by = region)
#'
#' # Exclude NONE so the products are forced to compete only with each other.
#' forced_choice <- competitive_set(
#'   product(cjt, c("Northwind", "$199", "20 hours", "256 GB", "Black"), name = "Value"),
#'   product(cjt, c("Meridian", "$399", "30 hours", "512 GB", "Black"), name = "Premium"),
#'   name = "Launch",
#'   none = FALSE
#' )
#' run_scenario(cjt, forced_choice)
#'
#' # Compare two competitive sets side by side: one row per competitive set.
#' refresh <- competitive_set(
#'   product(cjt, c("Cascade", "$299", "30 hours", "512 GB", "Blue"), name = "Value"),
#'   name = "Refresh"
#' )
#' run_scenario(cjt, list(market, refresh))
#' @export
run_scenario <- function(
  x,
  competitive_set,
  combine_fn = pmax,
  scaling_factor = 1,
  wt = NULL,
  n_method = c("unweighted", "weighted", "kish"),
  .by = NULL
) {
  n_method <- rlang::arg_match(n_method)
  sets <- normalize_competitive_sets(competitive_set)
  warn_inconsistent_product_definitions(sets)
  purrr::walk(sets, function(set) {
    check_products_columns(x, set@products)
  })
  check_combine_fn(combine_fn, x)
  weights <- eval_wt(x, rlang::enquo(wt))
  # From here the inputs are validated, so the rest is pure computation.

  by_vars <- names(tidyselect::eval_select(rlang::enquo(.by), x))
  warn_zero_weight_subgroups(x, by_vars, weights)

  # Score each set on its own, then stitch the per-set results together. Each
  # set's own `none` property decides whether NONE competes in that set.
  per_set <- purrr::map(sets, function(set) {
    run_one_scenario(
      x,
      set@products,
      combine_fn,
      scaling_factor,
      by_vars,
      set@none,
      weights,
      n_method
    )
  })
  stack_scenarios(per_set, sets)
}

# Accept either a single competitive_set or a list of them, and validate that a
# list holds only competitive_set objects.
#' @keywords internal
normalize_competitive_sets <- function(x, call = rlang::caller_env()) {
  if (is_competitive_set(x)) {
    return(list(x))
  }
  if (
    !is.list(x) || length(x) == 0 || !all(purrr::map_lgl(x, is_competitive_set))
  ) {
    cli::cli_abort(
      c(
        "x" = "{.arg competitive_set} must be a {.cls competitive_set} or a non-empty list of them.",
        "i" = "You supplied {.obj_type_friendly {x}}."
      ),
      call = call
    )
  }
  x
}

# Score one competitive set. Without grouping this is a one-row tibble of shares;
# with grouping it carries group_var/group_level/n columns per subgroup.
# `weights` is one weight per row of `x`, or NULL when unweighted.
#' @keywords internal
run_one_scenario <- function(
  x,
  products,
  combine_fn,
  scaling_factor,
  by_vars,
  none,
  weights = NULL,
  n_method = "unweighted"
) {
  if (length(by_vars) == 0) {
    return(scenario_shares(
      x,
      products,
      combine_fn,
      scaling_factor,
      none,
      weights
    ))
  }

  # Treat each grouping column marginally: split the sample by its values,
  # score every subgroup, and stack the per-column results.
  rows <- purrr::map(by_vars, function(var) {
    values <- subgroup_values(x, var)
    purrr::map(subgroup_levels(values), function(level) {
      in_group <- in_subgroup(values, level)
      subgroup <- dplyr::filter(x, in_group)
      dplyr::bind_cols(
        tibble::tibble(
          group_var = var,
          group_level = as.character(level),
          n = subgroup_n(nrow(subgroup), weights[in_group], n_method)
        ),
        scenario_shares(
          subgroup,
          products,
          combine_fn,
          scaling_factor,
          none,
          weights[in_group]
        )
      )
    })
  })
  dplyr::bind_rows(purrr::list_flatten(rows))
}

# Stack the per-set results into one plain tibble: label each set's rows with
# a `competitive_set` column (the set's name, or `set_i` when unnamed), then
# bind all sets' rows together. Products that are not part of a given set
# become NA in that set's row(s).
#' @keywords internal
stack_scenarios <- function(per_set, sets) {
  labeled <- purrr::imap(per_set, function(tbl, i) {
    dplyr::bind_cols(
      tibble::tibble(competitive_set = get_set_name(sets[[i]], i)),
      tbl
    )
  })
  dplyr::bind_rows(labeled)
}

# The label used for a competitive set in output: its own name, or `set_i`
# (1-based) when unnamed.
#' @keywords internal
get_set_name <- function(set, i) {
  if (length(set@name) == 1 && nzchar(set@name)) set@name else paste0("set_", i)
}


#' @keywords internal
warn_inconsistent_product_definitions <- function(sets) {
  entries <- purrr::list_flatten(purrr::imap(sets, function(set, i) {
    set_name <- get_set_name(set, i)
    purrr::map2(
      set@products,
      product_output_names(set@products),
      \(product, nm) {
        list(name = nm, set_name = set_name, selections = product@selections)
      }
    )
  }))

  by_name <- split(entries, purrr::map_chr(entries, "name"))
  purrr::iwalk(by_name, function(group, product_name) {
    if (length(unique(purrr::map(group, "selections"))) < 2) {
      return(invisible())
    }

    bullets <- purrr::map_chr(group, function(entry) {
      levels <- paste(purrr::list_c(entry$selections), collapse = ", ")
      paste0(
        "In competitive set ",
        entry$set_name,
        " ",
        product_name,
        " is defined as: ",
        levels
      )
    })
    names(bullets) <- rep("i", length(bullets))

    cli::cli_warn(c(
      "!" = "Product {.val {product_name}} is defined differently across different competitive sets",
      bullets
    ))
  })
  invisible()
}

# The size of a subgroup of `n` respondents with `weights` (NULL means every
# weight is 1), by `n_method`: respondents, the sum of the weights, or Kish's
# effective sample size sum(w)^2 / sum(w^2).
#' @keywords internal
subgroup_n <- function(n, weights, n_method) {
  if (n_method == "unweighted") {
    return(n)
  }
  weights <- weights %||% rep(1, n)
  total <- sum(weights)
  if (n_method == "weighted") {
    return(total)
  }
  # A subgroup weighted to zero has no effective respondents (not 0 / 0).
  if (total == 0) 0 else total^2 / sum(weights^2)
}

# A grouping column's values, with haven_labelled columns converted to factors
# so subgroups are reported by their value labels.
#' @keywords internal
subgroup_values <- function(x, var) {
  values <- x[[var]]
  if (inherits(values, "haven_labelled")) {
    values <- haven::as_factor(values)
  }
  values
}

# Which rows belong to the subgroup `level` of `values` (NA is its own
# subgroup).
#' @keywords internal
in_subgroup <- function(values, level) {
  if (is.na(level)) {
    is.na(values)
  } else {
    !is.na(values) & values == level
  }
}

# Warn once about every `.by` subgroup whose weights are all zero: its shares
# cannot be computed and come back NA.
#' @keywords internal
warn_zero_weight_subgroups <- function(
  x,
  by_vars,
  weights,
  call = rlang::caller_env()
) {
  if (is.null(weights) || length(by_vars) == 0) {
    return(invisible())
  }
  empty <- purrr::list_c(purrr::map(by_vars, function(var) {
    values <- subgroup_values(x, var)
    levels <- subgroup_levels(values)
    is_empty <- purrr::map_lgl(levels, function(level) {
      sum(weights[in_subgroup(values, level)]) == 0
    })
    if (!any(is_empty)) {
      return(character())
    }
    paste0(var, " = ", as.character(levels[is_empty]))
  }))
  if (length(empty) > 0) {
    cli::cli_warn(
      c(
        "!" = "{.arg wt} is zero for every respondent in {length(empty)} subgroup{?s}: {.val {empty}}.",
        "i" = "{cli::qty(empty)}{?Its/Their} shares are {.code NA}."
      ),
      call = call
    )
  }
  invisible()
}

# The distinct values of a grouping column, in the order subgroups should be
# reported. Factors (including converted labelled columns) keep their level
# order and drop unused levels; other types are sorted. A missing value, when
# present, becomes its own subgroup listed last.
#' @keywords internal
subgroup_levels <- function(values) {
  if (is.factor(values)) {
    present <- intersect(levels(values), as.character(values))
    if (anyNA(values)) {
      present <- c(present, NA_character_)
    }
    return(present)
  }
  sort(unique(values), na.last = TRUE)
}

# Score one (sub)sample: one utility column per product plus, when requested,
# NONE, softmax to per-respondent choice probabilities, then average to mean
# shares. `weights` is one weight per row of `x`, or NULL for an unweighted
# mean.
#' @keywords internal
scenario_shares <- function(
  x,
  products,
  combine_fn,
  scaling_factor,
  none,
  weights = NULL
) {
  # One utility column per product (rows = respondents).
  product_utilities <- purrr::map(
    products,
    \(product) compute_product_utility(x, product, combine_fn) * scaling_factor
  )
  names(product_utilities) <- product_output_names(products)

  # Add NONE as one more column so the "choose nothing" option competes with
  # the products for share - unless the competitive set excludes it.
  if (none) {
    product_utilities[["none"]] <- x[[get_none(x)]] * scaling_factor
  }

  # Convert utilities to per-respondent choice probabilities, then average
  # across respondents (weighted, when `weights` is given) to get each option's
  # mean share.
  shares <- mean_shares(do.call(cbind, product_utilities), weights)

  format_shares(shares)
}

# Mean choice probability of each column (option) of a respondents-by-options
# utility matrix. With `weights` (one per respondent) it is a weighted mean.
#' @keywords internal
mean_shares <- function(utilities, weights = NULL) {
  probs <- softmax_rows(utilities)
  if (is.null(weights)) {
    return(colMeans(probs))
  }
  total <- sum(weights)
  if (total == 0) {
    # No weight to average over (e.g. a `.by` subgroup weighted to zero).
    return(stats::setNames(rep(NA_real_, ncol(probs)), colnames(probs)))
  }
  # `probs * weights` scales row i by weights[i].
  colSums(probs * weights) / total
}

# Evaluate the `wt` argument (a quosure) with data masking against `x`,
# returning one validated weight per row, or NULL when no weights are requested.
#' @keywords internal
eval_wt <- function(x, wt, call = rlang::caller_env()) {
  if (rlang::quo_is_null(wt)) {
    return(NULL)
  }
  label <- rlang::as_label(wt)
  values <- rlang::try_fetch(
    rlang::eval_tidy(wt, data = x),
    error = function(cnd) {
      cli::cli_abort(
        "{.arg wt} column {.val {label}} not found in conjoint_df",
        parent = cnd,
        call = call
      )
    }
  )
  if (is.null(values)) {
    return(NULL)
  }
  check_weights(values, label, nrow(x), call)
  as.numeric(values)
}

# Weights must be numeric, one per respondent, finite, non-missing,
# non-negative, and not all zero.
#' @keywords internal
check_weights <- function(values, label, n, call = rlang::caller_env()) {
  if (!is.numeric(values)) {
    cli::cli_abort(
      c(
        "x" = "{.arg wt} must be numeric.",
        "i" = "{.code {label}} is {.obj_type_friendly {values}}."
      ),
      call = call
    )
  }
  if (length(values) != n) {
    cli::cli_abort(
      c(
        "x" = "{.arg wt} must have one value per respondent ({n}).",
        "i" = "{.code {label}} has length {length(values)}."
      ),
      call = call
    )
  }
  values <- as.numeric(values)
  problem <- if (anyNA(values)) {
    "has {sum(is.na(values))} missing value{?s}"
  } else if (!all(is.finite(values))) {
    "has non-finite values"
  } else if (any(values < 0)) {
    "has negative values"
  } else if (sum(values) == 0) {
    "is zero for every respondent"
  }
  if (!is.null(problem)) {
    cli::cli_abort(
      c(
        "x" = "{.arg wt} must hold non-missing, non-negative weights that are not all zero.",
        "!" = paste0("{.code {label}} ", problem, ".")
      ),
      call = call
    )
  }
  invisible()
}

# Softmax: convert a matrix of utilities into row-wise choice probabilities via
# the logit rule P(i) = exp(u_i) / sum_j exp(u_j).
#' @keywords internal
softmax_rows <- function(m) {
  # Subtract each row's largest utility before exponentiating. Large utilities
  # would overflow exp() to Inf; subtracting a per-row constant prevents that
  # and cancels in the ratio, so the probabilities are unchanged.
  row_max <- as.numeric(purrr::reduce(asplit(m, 2), pmax))
  weights <- exp(m - row_max)
  weights / rowSums(weights)
}

# Return a one-row tibble of rounded shares, one `share_*` column per product
# in the competitive set plus `share_NONE` when the set includes the outside
# good.
#' @keywords internal
format_shares <- function(shares) {
  shares <- round(shares, 3)
  names(shares)[names(shares) == "none"] <- "NONE"
  names(shares) <- paste0("share_", names(shares))
  tibble::as_tibble(as.list(shares))
}

# Resolve the combine function for a single collection. `combine_fn` is either
# one function for every collection, or a named list keyed by collection name.
#' @keywords internal
resolve_combine_fn <- function(combine_fn, collection) {
  if (is.function(combine_fn)) {
    return(combine_fn)
  }
  fn <- combine_fn[[collection]]
  if (is.null(fn)) pmax else fn
}

#' Product names
#'
#' Names each product after its own name, falling back to a positional name
#' (`product_1`, `product_2`, ...) for unnamed products. These match the
#' `share_*` columns returned by [run_scenario()].
#'
#' @param products A [competitive_set], a single [product], or a list of
#'   [product]s.
#'
#' @return A character vector with one name per product, in order. `NONE` is
#'   not included.
#' @examples
#' cjt <- conjoint_df(example_utilities, example_crosswalk)
#' flagship <- product(
#'   cjt,
#'   c("Northwind", "$299", "20 hours", "256 GB", "Black"),
#'   name = "Flagship"
#' )
#' budget <- product(cjt, c("Cascade", "$199", "10 hours", "128 GB", "Blue"))
#'
#' product_output_names(flagship)
#' product_output_names(list(flagship, budget))
#' product_output_names(competitive_set(flagship, budget))
#' @export
product_output_names <- function(products) {
  if (is_competitive_set(products)) {
    products <- products@products
  } else if (S7::S7_inherits(products, product)) {
    products <- list(products)
  } else if (
    !is.list(products) ||
      !all(purrr::map_lgl(products, \(p) S7::S7_inherits(p, product)))
  ) {
    cli::cli_abort(
      "`products` must be a competitive_set, a product, or a list of products."
    )
  }
  purrr::imap_chr(products, function(product, i) {
    nm <- product@name
    if (length(nm) == 1 && nzchar(nm)) nm else paste0("product_", i)
  })
}

# Fail early if any product references a level that is not a column of `x`.
#' @keywords internal
check_products_columns <- function(x, products, call = rlang::caller_env()) {
  used <- unique(purrr::list_c(purrr::map(products, \(product) {
    purrr::list_c(product@selections)
  })))
  missing <- setdiff(used, names(x))
  if (length(missing) > 0) {
    cli::cli_abort(
      c(
        "x" = "The competitive set references {cli::qty(missing)}level{?s} that {?is/are} not in {.arg x}.",
        "!" = "Missing from {.arg x}: {.field {missing}}."
      ),
      call = call
    )
  }
}

# Validate the combine_fn argument: either a function, or a named list of
# functions whose names are all real collections of `x` (catches typos).
#' @keywords internal
check_combine_fn <- function(combine_fn, x, call = rlang::caller_env()) {
  if (is.function(combine_fn)) {
    return(invisible())
  }
  if (!is.list(combine_fn) || !is_fully_named(combine_fn)) {
    cli::cli_abort(
      c(
        "x" = "{.arg combine_fn} must be a function or a named list of functions.",
        "i" = "Name each element after the collection it combines."
      ),
      call = call
    )
  }
  not_function <- names(combine_fn)[!purrr::map_lgl(combine_fn, is.function)]
  if (length(not_function) > 0) {
    cli::cli_abort(
      c(
        "x" = "Every element of {.arg combine_fn} must be a function.",
        "!" = "Not {cli::qty(not_function)}{?a function/functions}: {.field {not_function}}."
      ),
      call = call
    )
  }
  known <- purrr::map_chr(get_collections(x), \(collection) {
    collection@name
  })
  unknown <- setdiff(names(combine_fn), known)
  if (length(unknown) > 0) {
    cli::cli_abort(
      c(
        "x" = "{.arg combine_fn} names {cli::qty(unknown)}collection{?s} not found in {.arg x}.",
        "!" = "Unknown: {.field {unknown}}."
      ),
      call = call
    )
  }
  invisible()
}

#' @keywords internal
is_fully_named <- function(x) {
  !is.null(names(x)) && all(nzchar(names(x)))
}
