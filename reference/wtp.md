# Willingness to pay for single-level product changes

Estimates how much more (or less) respondents would pay for a product
that differs from `product` by one level. The reference
[product](https://y2analytics.github.io/y2conjoint/reference/product.md)
(A) is scored against the NONE outside good to get its preference share.
Each change (A') is then scored the same way while its price is varied,
and the price at which A”s share equals A's is found. `wtp` is that
price minus A's price: positive when A' is worth a premium, negative
when it needs a discount.

## Usage

``` r
wtp(
  x,
  product,
  multiple_select = character(),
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

- multiple_select:

  A character vector of collection names that may hold more than one
  level at once. Collections not listed here are treated as
  single-select. Defaults to none.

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

A tibble with one row per change and the columns: `Feature` (collection
name), `Level` (the level added, removed, or substituted), `comparison`
(`"added_in"`, `"taken_out"`, or `"replaced"`), `reference_price` (A's
price), `matched_price` (the price at which A' matches A), `wtp`
(`matched_price - reference_price`), `reference_share` (A's share),
`alternative_share` (A”s share at the matched price), `extrapolated`
(whether `matched_price` lies outside the price levels in the conjoint),
and `product_name`. Changes that cannot be matched get `NA` in the price
and share columns.

## Details

The changes are the same as in
[`sensitivity_analysis()`](https://y2analytics.github.io/y2conjoint/reference/sensitivity_analysis.md),
one level at a time and never in combination, except that price itself
is skipped:

- **Single-select** collections (the default) have the current level
  replaced by each other level in turn (`comparison = "replaced"`).

- **Multiple-select** collections (those named in `multiple_select`)
  have each not-yet-selected level added (`"added_in"`) and, when two or
  more levels are already selected, each selected level removed
  (`"taken_out"`).

To compare two specific products instead, use
[`wtp_between()`](https://y2analytics.github.io/y2conjoint/reference/wtp_between.md).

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

wtp(cjt, flagship)
#> ℹ Extrapolated beyond the price range of the conjoint (199 to 399) for "Brand:
#>   Meridian (replaced)".
#> # A tibble: 8 × 10
#>   Feature Level  comparison reference_price matched_price    wtp reference_share
#>   <chr>   <chr>  <chr>                <dbl>         <dbl>  <dbl>           <dbl>
#> 1 Brand   Casca… replaced               299          262.  -36.7           0.691
#> 2 Brand   Merid… replaced               299          198. -101.            0.691
#> 3 Battery 10 ho… replaced               299          229   -70             0.691
#> 4 Battery 30 ho… replaced               299          354.   54.9           0.691
#> 5 Storage 128 GB replaced               299          235.  -63.8           0.691
#> 6 Storage 512 GB replaced               299          342.   42.9           0.691
#> 7 Color   Silver replaced               299          271.  -28.2           0.691
#> 8 Color   Blue   replaced               299          253.  -45.7           0.691
#> # ℹ 3 more variables: alternative_share <dbl>, extrapolated <lgl>,
#> #   product_name <chr>

# Treat Brand as multiple-select and match to the nearest price level.
wtp(cjt, flagship, multiple_select = "Brand", match = "closest")
#> # A tibble: 8 × 10
#>   Feature Level   comparison reference_price matched_price   wtp reference_share
#>   <chr>   <chr>   <chr>                <dbl>         <dbl> <dbl>           <dbl>
#> 1 Brand   Cascade added_in               299           299     0           0.691
#> 2 Brand   Meridi… added_in               299           299     0           0.691
#> 3 Battery 10 hou… replaced               299           199  -100           0.691
#> 4 Battery 30 hou… replaced               299           399   100           0.691
#> 5 Storage 128 GB  replaced               299           199  -100           0.691
#> 6 Storage 512 GB  replaced               299           299     0           0.691
#> 7 Color   Silver  replaced               299           299     0           0.691
#> 8 Color   Blue    replaced               299           299     0           0.691
#> # ℹ 3 more variables: alternative_share <dbl>, extrapolated <lgl>,
#> #   product_name <chr>
```
