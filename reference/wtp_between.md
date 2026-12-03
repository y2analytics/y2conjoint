# Willingness to pay between two products

Estimates how much more (or less) respondents would pay for
`alternative` than for `product`. It works like
[`wtp()`](https://y2analytics.github.io/y2conjoint/reference/wtp.md),
but compares two specific products rather than every single-level
change: `product` (A) and `alternative` (A') are each scored against the
NONE outside good, A”s price is varied until its preference share equals
A's, and `wtp` is that price minus A's price.

## Usage

``` r
wtp_between(
  x,
  product,
  alternative,
  price = "Price",
  price_values = NULL,
  match = c("extrapolate", "closest", "closest_without_going_over"),
  combine_fn = pmax,
  scaling_factor = 1
)
```

## Arguments

- x:

  A
  [conjoint_df](https://y2analytics.github.io/y2conjoint/reference/conjoint_df.md)
  of individual-level utilities.

- product:

  The reference
  [product](https://y2analytics.github.io/y2conjoint/reference/product.md)
  (A). It must select exactly one level of the `price` collection.

- alternative:

  The
  [product](https://y2analytics.github.io/y2conjoint/reference/product.md)
  (A') to find a price for. It must reference the same collections as
  `product`.

- price:

  The name of the price collection. Defaults to `"Price"`.

- price_values:

  Optional named numeric vector giving the numeric value of each price
  level, e.g. `c("$199" = 199, "$299" = 299)`. By default the number is
  read from the level name with
  [`price_to_numeric()`](https://y2analytics.github.io/y2conjoint/reference/price_to_numeric.md),
  which fails if a level contains no number or more than one.

- match:

  How to find the price where shares are equal: `"extrapolate"`,
  `"closest"`, or `"closest_without_going_over"`. See Matching.

- combine_fn:

  How to combine multiple selected levels within a collection. Passed
  through to
  [`run_scenario()`](https://y2analytics.github.io/y2conjoint/reference/run_scenario.md).
  Either a single function applied to every collection (the default,
  [`pmax()`](https://rdrr.io/r/base/Extremes.html)), or a named list
  mapping collection names to functions.

- scaling_factor:

  A numeric multiplier applied to all utilities before the softmax.
  Passed through to
  [`run_scenario()`](https://y2analytics.github.io/y2conjoint/reference/run_scenario.md).
  Defaults to `1`.

## Value

A one-row tibble with the columns `product_name` (A's name),
`alternative_name` (A”s name), `reference_price`, `matched_price`,
`wtp`, `reference_share`, `alternative_share`, and `extrapolated`. See
[`wtp()`](https://y2analytics.github.io/y2conjoint/reference/wtp.md) for
what they mean. `matched_price`, `wtp`, and `alternative_share` are `NA`
when the products cannot be matched.

## Details

The price of `alternative` is always solved for, so any price level it
selects is ignored, with a warning if it differs from the price of
`product`.

## Matching

Price is only measured at the levels in the conjoint, so `match`
controls how the equal-share price is found:

- `"extrapolate"` (the default) solves for the exact price. Each
  respondent's price utility is interpolated linearly between the price
  levels in the conjoint, which gives a share at any price, and the
  price where the shares are equal is found numerically. Outside the
  lowest and highest price levels the first or last segment is extended
  (never below a price of 0); such rows are flagged in `extrapolated`.
  If the shares are equal at more than one price, the one nearest the
  reference price is used.

- `"closest"` uses the price level whose share is nearest A's.

- `"closest_without_going_over"` uses the highest price level at which
  A' still has at least A's share. This is a conservative (lower-bound)
  estimate, and is `NA` when A' falls short of A even at the lowest
  price.

A change that cannot be matched gets `NA` and a warning.

## Sample size

Shares are averaged over respondents, so the match is noisy when there
are few of them. `x` must have at least 10 respondents (rows), and a
warning is given for fewer than 30.

## Examples

``` r
cjt <- conjoint_df(example_utilities, example_crosswalk)
flagship <- product(
  cjt,
  c("Northwind", "$299", "20 hours", "256 GB", "Black"),
  name = "Flagship"
)
upgrade <- product(
  cjt,
  c("Northwind", "$299", "30 hours", "512 GB", "Black"),
  name = "Upgrade"
)

wtp_between(cjt, flagship, upgrade)
#> # A tibble: 1 × 8
#>   product_name alternative_name reference_price matched_price   wtp
#>   <chr>        <chr>                      <dbl>         <dbl> <dbl>
#> 1 Flagship     Upgrade                      299          393.  94.3
#> # ℹ 3 more variables: reference_share <dbl>, alternative_share <dbl>,
#> #   extrapolated <lgl>
```
