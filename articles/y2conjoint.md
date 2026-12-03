# Getting started with y2conjoint

`y2conjoint` provides data structures and functions for working with the
output of a choice-based [conjoint
study](https://online.hbs.edu/blog/post/what-is-conjoint-analysis). This
article walks through a full example using a simulated **cell-phone**
study: loading raw utilities, describing the attributes, defining
products, estimating preference shares (overall and by subgroup), and
tweaking a design with a sensitivity analysis and willingness to pay.

The phones in this study vary on five attributes — **Brand**, **Price**,
**Battery life**, **Storage**, and **Color** — and the goal is to
understand how those attributes drive choice.

## The raw data

A conjoint model produces one *part-worth utility* per respondent per
attribute level. These arrive in a terse “model format” where columns
are named `A[NUM-i]B[NUM-j]` — attribute *i*, level *j*. The package
includes a small simulated example:

``` r

head(example_utilities)
#> # A tibble: 6 × 22
#>   respondent_id   A1B1   A1B2   A1B3  A2B1   A2B2   A2B3   A3B1   A3B2  A3B3
#>           <int>  <dbl>  <dbl>  <dbl> <dbl>  <dbl>  <dbl>  <dbl>  <dbl> <dbl>
#> 1             1 -0.178  0.362  0.042 0.596 -0.573 -1.05  -0.387  0.135 0.406
#> 2             2  0.909  0.303 -0.792 0.409  0.369 -1.47  -0.468  0.728 0.143
#> 3             3 -0.26  -0.82   0.044 0.188  0.151 -0.311 -0.401 -0.053 0.337
#> 4             4 -0.062  0.226 -0.372 0.463  0.161 -0.248 -0.265 -0.547 0.828
#> 5             5  0.292  0.46  -0.848 0.946  0.26  -1.23  -0.419  0.046 0.559
#> 6             6  0.382  0.65  -0.15  0.353  0.399 -0.466 -0.187 -0.087 0.789
#> # ℹ 12 more variables: A4B1 <dbl>, A4B2 <dbl>, A4B3 <dbl>, A5B1 <dbl>,
#> #   A5B2 <dbl>, A5B3 <dbl>, NONE <dbl>, age <int>, gender <chr>, region <chr>,
#> #   income <dbl>, education <int+lbl>
```

Alongside the utilities we need a **crosswalk** that says what each
column means: which attribute (collection) it belongs to, its
human-readable name, and — for ordered attributes like price — its rank.
Creating the crosswalk is the thing that will take you the most time. It
must be created manually. You need to carefully check the attributes and
levels and make sure they are in the correct order.

``` r

example_crosswalk
#> # A tibble: 15 × 4
#>    old_name user_name collection_name collection_order
#>    <chr>    <chr>     <chr>                      <dbl>
#>  1 A1B1     Northwind Brand                         NA
#>  2 A1B2     Cascade   Brand                         NA
#>  3 A1B3     Meridian  Brand                         NA
#>  4 A2B1     $199      Price                          1
#>  5 A2B2     $299      Price                          2
#>  6 A2B3     $399      Price                          3
#>  7 A3B1     10 hours  Battery                        1
#>  8 A3B2     20 hours  Battery                        2
#>  9 A3B3     30 hours  Battery                        3
#> 10 A4B1     128 GB    Storage                        1
#> 11 A4B2     256 GB    Storage                        2
#> 12 A4B3     512 GB    Storage                        3
#> 13 A5B1     Black     Color                         NA
#> 14 A5B2     Silver    Color                         NA
#> 15 A5B3     Blue      Color                         NA
```

Here `Brand` and `Color` are unordered (`collection_order` is `NA`),
while `Price`, `Battery`, and `Storage` are ordered.

A crosswalk must contain the following columns: - old_name - user_name -
collection_name

It may also include these additional columns: - collection_order -
absense_levels

## Building a conjoint_df

[`conjoint_df()`](https://y2analytics.github.io/y2conjoint/reference/conjoint_df.md)
takes the utilities (model output), and the crosswalk, and returns a
conjoint dataframe - the basis for all analysis. It renames the
model-format columns to their user-facing names and records the
attribute structure as metadata. Extra columns (IDs, demographics) are
carried along untouched.

``` r

cjt <- conjoint_df(example_utilities, example_crosswalk)
cjt
#> <conjoint_df>: 5 collections
#> • Brand
#> • Price (ordered)
#> • Battery (ordered)
#> • Storage (ordered)
#> • Color
#> NONE = NONE, 6 extra columns
#> # A tibble: 200 × 22
#>    respondent_id Northwind Cascade Meridian `$199` `$299` `$399` `10 hours`
#>            <int>     <dbl>   <dbl>    <dbl>  <dbl>  <dbl>  <dbl>      <dbl>
#>  1             1    -0.178   0.362    0.042  0.596 -0.573 -1.05      -0.387
#>  2             2     0.909   0.303   -0.792  0.409  0.369 -1.47      -0.468
#>  3             3    -0.26   -0.82     0.044  0.188  0.151 -0.311     -0.401
#>  4             4    -0.062   0.226   -0.372  0.463  0.161 -0.248     -0.265
#>  5             5     0.292   0.46    -0.848  0.946  0.26  -1.23      -0.419
#>  6             6     0.382   0.65    -0.15   0.353  0.399 -0.466     -0.187
#>  7             7     0.095  -0.429    0.584  0.556  0.2    0.239     -0.74 
#>  8             8     0.803   0.588   -0.297  1.31   0.307 -0.423     -0.647
#>  9             9     0.249   1.62    -0.262  0.656 -0.136 -0.5       -0.608
#> 10            10     0.23   -0.212   -1.30   0.549 -0.666 -0.428     -0.473
#> # ℹ 190 more rows
#> # ℹ 14 more variables: `20 hours` <dbl>, `30 hours` <dbl>, `128 GB` <dbl>,
#> #   `256 GB` <dbl>, `512 GB` <dbl>, Black <dbl>, Silver <dbl>, Blue <dbl>,
#> #   NONE <dbl>, age <int>, gender <chr>, region <chr>, income <dbl>,
#> #   education <int+lbl>
```

You may print a conjoint dataframe to get useful meta-data. The print
header summarizes the collections (ordered ones are annotated
`(ordered)`), which column was modeled as the NONE column, and how many
extra (non-utility) columns are present.

### Protected columns

The level columns and `NONE` are **protected**: they hold the utilities
the whole analysis depends on, so `conjoint_df` guards them against
accidental loss.

``` r

protected_cols(cjt)
#>  [1] "Northwind" "Cascade"   "Meridian"  "$199"      "$299"      "$399"     
#>  [7] "10 hours"  "20 hours"  "30 hours"  "128 GB"    "256 GB"    "512 GB"   
#> [13] "Black"     "Silver"    "Blue"      "NONE"
```

You can wrangle demographics freely, but a protected column cannot be
dropped, renamed, or overwritten by accident.

``` r

# Filtering rows and editing demographics is fine.
cjt |>
  filter(age >= 40) |>
  mutate(age = age %/% 10 * 10)
#> <conjoint_df>: 5 collections
#> • Brand
#> • Price (ordered)
#> • Battery (ordered)
#> • Storage (ordered)
#> • Color
#> NONE = NONE, 6 extra columns
#> # A tibble: 124 × 22
#>    respondent_id Northwind Cascade Meridian `$199` `$299` `$399` `10 hours`
#>            <int>     <dbl>   <dbl>    <dbl>  <dbl>  <dbl>  <dbl>      <dbl>
#>  1             4    -0.062   0.226   -0.372  0.463  0.161 -0.248     -0.265
#>  2             5     0.292   0.46    -0.848  0.946  0.26  -1.23      -0.419
#>  3             6     0.382   0.65    -0.15   0.353  0.399 -0.466     -0.187
#>  4             8     0.803   0.588   -0.297  1.31   0.307 -0.423     -0.647
#>  5            10     0.23   -0.212   -1.30   0.549 -0.666 -0.428     -0.473
#>  6            14     0.408  -0.135    0.171  0.015 -0.015 -0.21      -0.36 
#>  7            15     0.031   0.589   -0.258  0.522  0.023 -0.279      0.099
#>  8            17     0.512  -0.258    0.434  0.808 -1.18  -0.903     -0.075
#>  9            19     0.374   0.244   -0.599  0.824 -0.094 -0.82      -0.32 
#> 10            20     0.519  -0.021   -0.912  0.18   0.588 -0.022      0.19 
#> # ℹ 114 more rows
#> # ℹ 14 more variables: `20 hours` <dbl>, `30 hours` <dbl>, `128 GB` <dbl>,
#> #   `256 GB` <dbl>, `512 GB` <dbl>, Black <dbl>, Silver <dbl>, Blue <dbl>,
#> #   NONE <dbl>, age <dbl>, gender <chr>, region <chr>, income <dbl>,
#> #   education <int+lbl>
```

``` r

# Overwriting a protected column is blocked.
cjt |>
  mutate(Northwind = 0)
#> Error in `mutate()`:
#> ✖ Can't overwrite the protected column: Northwind.
#> ! The NONE column and columns that are part of a collection in a <conjoint_df>
#>   are protected.
#> ℹ Convert to a tibble with `tibble::as_tibble()` to edit them.
```

If you genuinely need to reshape the utilities, call
[`tibble::as_tibble()`](https://tibble.tidyverse.org/reference/as_tibble.html)
to convert the conjoint dataframe into a tibble which drops the
guardrails.

## Attributes are collections

[`conjoint_df()`](https://y2analytics.github.io/y2conjoint/reference/conjoint_df.md)
builds a
[`collection()`](https://y2analytics.github.io/y2conjoint/reference/collection.md)
for each attribute from the crosswalk, but it is worth understanding
them directly, because products (below) are validated against them. A
plain
[`collection()`](https://y2analytics.github.io/y2conjoint/reference/collection.md)
describes an unordered attribute, while
[`ordered_collection()`](https://y2analytics.github.io/y2conjoint/reference/collection.md)
records a meaningful order — exactly the distinction between a phone’s
brand and its price.
[`collection()`](https://y2analytics.github.io/y2conjoint/reference/collection.md)
takes the name of the attribute/collection, and a list of levels.

``` r

brand <- collection(
  name = "Brand",
  levels = c("Northwind", "Cascade", "Meridian")
)
price <- ordered_collection(name = "Price", levels = c("$199", "$299", "$399"))

brand
#> <collection> Brand
#> • Northwind
#> • Cascade
#> • Meridian
price
#> <collection> Price (ordered)
#> • $199
#> • $299
#> • $399

is_ordered(brand)
#> [1] FALSE
is_ordered(price)
#> [1] TRUE
```

[`is_ordered()`](https://y2analytics.github.io/y2conjoint/reference/is_ordered.md)
tells the two apart — useful when deciding whether it makes sense to
talk about “moving up a level” for an attribute.

### Absence levels

Some attributes include a level that means *having none of the feature*.
If this study had also tested a camera, “No camera” would be that level.
Flag it with `absence` so the rest of the package knows it is special:

``` r

camera <- collection(
  name = "Camera",
  levels = c("No camera", "12 MP", "48 MP"),
  absence = "No camera"
)

camera
#> <collection> Camera
#> • No camera (absence)
#> • 12 MP
#> • 48 MP
```

An absence level is mutually exclusive with other levels of the same
attribute — a phone cannot simultaneously have “No camera” and a 48 MP
camera — and the package enforces that when you build a product (next
section).

## Describing products

A `product` describes one product by selecting levels across
collections. Selecting a single level per collection is the common case:

``` r

flagship <- product(
  x = cjt,
  levels = c("Meridian", "$399", "30 hours", "512 GB", "Black"),
  name = "Flagship"
)
flagship
#> <product> Flagship
#> • Brand: Meridian
#> • Price: $399
#> • Battery: 30 hours
#> • Storage: 512 GB
#> • Color: Black
```

You may select *several* levels within one collection — useful for a
co-branded phone, where the combine function (below) decides how to
merge them. You do not have to specify which collection a level is a
part of since it is required that levels are unique.

``` r

co_brand <- product(
  x = cjt,
  levels = c(
    "Northwind",
    "Cascade",
    "Meridian",
    "$199",
    "10 hours",
    "128 GB",
    "Blue"
  ),
  name = "Co_brand"
)

co_brand
#> <product> Co_brand
#> • Brand: Northwind, Cascade, and Meridian
#> • Price: $199
#> • Battery: 10 hours
#> • Storage: 128 GB
#> • Color: Blue
```

Absence levels are the exception: because they mean “none of this
feature”, they cannot be paired with another level from the same
attribute. A product that tries to is rejected:

``` r

product(
  x = list(brand, price, camera),
  levels = c("Northwind", "$199", "No camera", "48 MP")
)
#> Error in `product()`:
#> ✖ Absence level "No camera" cannot be combined with other levels within
#>   its collection.
```

Products can take a
[`conjoint_df()`](https://y2analytics.github.io/y2conjoint/reference/conjoint_df.md)
object, or a list of collections to validate against. You may want to
pass lists of collections if you do bridging work across multiple
studies.

## From product to utility

[`compute_product_utility()`](https://y2analytics.github.io/y2conjoint/reference/compute_product_utility.md)
is the building block underneath everything else: it collapses a product
into a single utility per respondent by combining the selected levels
within each attribute and summing across attributes.

``` r

compute_product_utility(x = cjt, product = flagship) |>
  head()
#> [1] -0.438 -2.033  0.438  1.123 -1.427  0.371
```

On its own this vector answers “how appealing is this phone to each
respondent?”. Preference share (next) turns those numbers into a market
forecast.

## Competitive sets and preference shares

A `competitive_set` bundles the phones that compete for choice.
[`run_scenario()`](https://y2analytics.github.io/y2conjoint/reference/run_scenario.md)
applies a logit (softmax) choice model: it turns each respondent’s
product utilities into choice probabilities, takes into account the NONE
preference, and averages the probabilities into mean preference shares.

``` r

value <- product(
  cjt,
  c("Northwind", "$199", "20 hours", "256 GB", "Black"),
  name = "Value"
)
mainstream <- product(
  cjt,
  c("Cascade", "$299", "20 hours", "256 GB", "Silver"),
  name = "Mainstream"
)
premium <- product(
  cjt,
  c("Meridian", "$399", "30 hours", "512 GB", "Black"),
  name = "Premium"
)

launch_market <- competitive_set(
  value,
  mainstream,
  premium,
  name = "Launch"
)

launch_market
#> <competitive_set> Launch: 4 products: NONE, Value, Mainstream, and Premium
#> 
#>   NONE
#> 
#>   <product> Value
#>   • Brand: Northwind
#>   • Price: $199
#>   • Battery: 20 hours
#>   • Storage: 256 GB
#>   • Color: Black
#> 
#>   <product> Mainstream
#>   • Brand: Cascade
#>   • Price: $299
#>   • Battery: 20 hours
#>   • Storage: 256 GB
#>   • Color: Silver
#> 
#>   <product> Premium
#>   • Brand: Meridian
#>   • Price: $399
#>   • Battery: 30 hours
#>   • Storage: 512 GB
#>   • Color: Black

shares <- run_scenario(cjt, launch_market)
shares
#> # A tibble: 1 × 5
#>   competitive_set share_Value share_Mainstream share_Premium share_NONE
#>   <chr>                 <dbl>            <dbl>         <dbl>      <dbl>
#> 1 Launch                0.467            0.219         0.192      0.122
```

The result is a plain tibble with one row per competitive set - here
just `Launch` - identified by its `competitive_set` column, and one
`share_*` column per phone plus `share_NONE` for respondents who would
choose none of these phones. Excluding `competitive_set`, the row sums
to 1.
[`competitive_set()`](https://y2analytics.github.io/y2conjoint/reference/competitive_set.md)’s
`none` argument (default `TRUE`) controls whether NONE competes at all;
setting `none = FALSE` forces a choice among the set’s products and
drops `share_NONE` from the result.

You can easily visualize the outputs from run_scenario and plot them:

``` r

shares |>
  tidyr::pivot_longer(
    starts_with("share_"),
    names_to = "product",
    values_to = "share"
  ) |>
  mutate(product = sub("^share_", "", product)) |>
  ggplot(aes(share, reorder(product, share))) +
  geom_col() +
  labs(x = "Preference share", y = NULL)
```

![Bar chart of preference share by
product.](y2conjoint_files/figure-html/plot-1.png)

### Combining levels within a collection

When a product selects more than one level from a collection,
`combine_fn` decides how to merge them. The default,
[`pmax()`](https://rdrr.io/r/base/Extremes.html), takes the best
available level — a reasonable rule for co-branding, where buyers
respond to the more appealing brand. To instead model the two brands
*reinforcing* one another, pass a **named list** that sums the `Brand`
utilities; any collection you omit falls back to
[`pmax()`](https://rdrr.io/r/base/Extremes.html). Combination functions
can be set per-collection, not per-product. This ensures that we are
comparing products with the same market assumptions.

``` r

co_brand <- product(
  x = cjt,
  levels = c("Northwind", "Cascade", "$199", "20 hours", "256 GB", "Black"),
  name = "Co-brand"
)

co_market <- competitive_set(
  product(
    cjt,
    c("Northwind", "Cascade", "$199", "20 hours", "256 GB", "Black"),
    name = "Co-brand"
  ),
  product(
    cjt,
    c("Meridian", "$399", "30 hours", "512 GB", "Black"),
    name = "Premium"
  ),
  name = "Co_brand launch"
)

run_scenario(
  x = cjt,
  competitive_set = co_market,
  combine_fn = `+`
) # Sets the combination function as + for all collections
#> # A tibble: 1 × 4
#>   competitive_set `share_Co-brand` share_Premium share_NONE
#>   <chr>                      <dbl>         <dbl>      <dbl>
#> 1 Co_brand launch            0.615         0.233      0.153

run_scenario(
  cjt,
  co_market,
  combine_fn = list(Brand = `+`)
) # Sets the combination function as + for just Brand
#> # A tibble: 1 × 4
#>   competitive_set `share_Co-brand` share_Premium share_NONE
#>   <chr>                      <dbl>         <dbl>      <dbl>
#> 1 Co_brand launch            0.615         0.233      0.153
```

### Scaling choice probabilities

`scaling_factor` multiplies every utility before the softmax. Values
above 1 sharpen the shares toward the most attractive phone; values
below 1 flatten them toward an even split. It is a convenient handle for
calibrating a simulator to known market conditions. If you know what
sales for a certain product are relative to another product, you can
increase or decrease the scaling factor until the simulator matches the
known market conditions.

``` r

run_scenario(cjt, launch_market, scaling_factor = 2)
#> # A tibble: 1 × 5
#>   competitive_set share_Value share_Mainstream share_Premium share_NONE
#>   <chr>                 <dbl>            <dbl>         <dbl>      <dbl>
#> 1 Launch                 0.59            0.183         0.162      0.065
```

## Preference shares by subgroup

Marketers rarely want a single number — they want to know *who* prefers
*what*. The `.by` argument computes shares within subgroups. Each column
you name is treated marginally: the sample is split by that column’s
values, scored within each, and the results are stacked, with the
subgroup size `n` reported alongside.

``` r

run_scenario(cjt, launch_market, .by = region)
#> # A tibble: 4 × 8
#>   competitive_set group_var group_level     n share_Value share_Mainstream
#>   <chr>           <chr>     <chr>       <int>       <dbl>            <dbl>
#> 1 Launch          region    Midwest        63       0.474            0.215
#> 2 Launch          region    Northeast      54       0.465            0.223
#> 3 Launch          region    South          47       0.472            0.201
#> 4 Launch          region    West           36       0.454            0.245
#> # ℹ 2 more variables: share_Premium <dbl>, share_NONE <dbl>
```

The `n` column matters: a share computed from a handful of respondents
is noisy, so always check the base before reading too much into a
subgroup.

Again, the output of run_scenario is easy to plot:

``` r

run_scenario(cjt, launch_market, .by = education) |>
  tidyr::pivot_longer(
    starts_with("share_"),
    names_to = "product",
    values_to = "share"
  ) |>
  mutate(
    product = sub("^share_", "", product),
    group_level = factor(group_level, levels = unique(group_level))
  ) |>
  ggplot(aes(share, group_level)) +
  geom_col() +
  facet_wrap(vars(product)) +
  labs(x = "Preference share", y = NULL)
```

![Preference share by product across education
groups.](y2conjoint_files/figure-html/by-education-plot-1.png)

## Comparing several competitive sets

[`run_scenario()`](https://y2analytics.github.io/y2conjoint/reference/run_scenario.md)
also accepts a **list** of competitive sets. It scores each one
independently and binds the results together — the quickest way to
compare whole lineups side by side. Here we pit the launch lineup
against a market where we discontinue the mainstream product:

``` r

deprecate_mainstream <- competitive_set(
  product(
    cjt,
    c("Cascade", "$199", "30 hours", "512 GB", "Blue"),
    name = "Value"
  ),
  product(
    cjt,
    c("Meridian", "$299", "30 hours", "512 GB", "Black"),
    name = "Premium"
  ),
  name = "deprecate_mainstream"
)

comparison <- run_scenario(cjt, list(launch_market, deprecate_mainstream))
#> Warning: ! Product "Premium" is defined differently across different competitive sets
#> ℹ In competitive set Launch Premium is defined as: Meridian, $399, 30 hours,
#>   512 GB, Black
#> ℹ In competitive set deprecate_mainstream Premium is defined as: Meridian,
#>   $299, 30 hours, 512 GB, Black
#> Warning: ! Product "Value" is defined differently across different competitive sets
#> ℹ In competitive set Launch Value is defined as: Northwind, $199, 20 hours, 256
#>   GB, Black
#> ℹ In competitive set deprecate_mainstream Value is defined as: Cascade, $199,
#>   30 hours, 512 GB, Blue
comparison
#> # A tibble: 2 × 5
#>   competitive_set      share_Value share_Mainstream share_Premium share_NONE
#>   <chr>                      <dbl>            <dbl>         <dbl>      <dbl>
#> 1 Launch                     0.467            0.219         0.192      0.122
#> 2 deprecate_mainstream       0.534           NA             0.328      0.138
```

The result now has one row per competitive set (`Launch` and
`deprecate_mainstream`). Both lineups sell a “Value” phone and a
“Premium” phone, so `share_Value` and `share_Premium` are shared by both
rows - each set’s own share appears in its own row. “Mainstream” phones
are unique to the launch_market lineup, so `share_Mainstream` are `NA`
in the deprecate_mainstream row.

``` r

comparison |>
  tidyr::pivot_longer(
    starts_with("share_"),
    names_to = "product",
    values_to = "share"
  ) |>
  mutate(product = sub("^share_", "", product)) |>
  ggplot(aes(share, reorder(product, share))) +
  geom_col() +
  facet_wrap(vars(competitive_set)) +
  labs(x = "Preference share", y = NULL)
#> Warning: Removed 1 row containing missing values or values outside the scale range
#> (`geom_col()`).
```

![Bar chart of preference share for every product across both
lineups.](y2conjoint_files/figure-html/multi-set-plot-1.png)

## Sensitivity analysis

Once you have a candidate phone, the next question is usually “which
change would move share the most?”.
[`sensitivity_analysis()`](https://y2analytics.github.io/y2conjoint/reference/sensitivity_analysis.md)
modifies a product one level at a time and reports how each change
shifts preference share against a baseline.

For a single-select attribute it swaps the chosen level for each
alternative (`replaced`); for an attribute you mark as multiple-select
it instead adds (`added_in`) or removes (`taken_out`) a level. Here we
treat `Brand` as multiple-select — modelling co-branding — and
everything else as single-select:

``` r

sens <- sensitivity_analysis(cjt, flagship, multiple_select = "Brand")
sens
#> # A tibble: 10 × 7
#>    feature level     comparison preference_share baseline   delta product_name
#>    <chr>   <chr>     <chr>                 <dbl>    <dbl>   <dbl> <chr>       
#>  1 Brand   Northwind added_in              0.701    0.582  0.119  Flagship    
#>  2 Brand   Cascade   added_in              0.675    0.582  0.0930 Flagship    
#>  3 Price   $199      replaced              0.772    0.582  0.19   Flagship    
#>  4 Price   $299      replaced              0.686    0.582  0.104  Flagship    
#>  5 Battery 10 hours  replaced              0.451    0.582 -0.131  Flagship    
#>  6 Battery 20 hours  replaced              0.526    0.582 -0.0560 Flagship    
#>  7 Storage 128 GB    replaced              0.469    0.582 -0.113  Flagship    
#>  8 Storage 256 GB    replaced              0.54     0.582 -0.0420 Flagship    
#>  9 Color   Silver    replaced              0.552    0.582 -0.0300 Flagship    
#> 10 Color   Blue      replaced              0.535    0.582 -0.0470 Flagship
```

A tornado chart makes the levers obvious: bars to the right raise share
relative to the flagship baseline, bars to the left cost share.

``` r

sens |>
  mutate(change = paste0(feature, ": ", level, " (", comparison, ")")) |>
  ggplot(aes(delta, reorder(change, delta))) +
  geom_col() +
  geom_vline(xintercept = 0, linewidth = 0.3) +
  labs(
    x = "Change in preference share vs. flagship baseline",
    y = NULL
  )
```

![Tornado chart of preference-share change for each
modification.](y2conjoint_files/figure-html/sensitivity-plot-1.png)

Read this as a to-do list for the design: the changes at the extremes
are where price, battery, or storage decisions matter most for this
phone’s share.


    ## Willingness to pay

    Share changes are hard to compare with price. `wtp()` translates them into
    dollars: it scores the flagship against NONE, scores a changed version (A')
    against NONE while varying its price, and finds the price at which A' holds the
    same share. The difference from the flagship's price is the premium respondents
    would pay for the change, or the discount it needs if the change hurts.

    `wtp()` tests the same single-level changes as `sensitivity_analysis()` (skipping
    price itself), so its output has the same `feature`, `level`, and `comparison`
    columns and accepts the same `multiple_select`. The exact price is solved by
    interpolating each respondent's price utility between the tested price levels,
    and rows outside the tested prices are marked `extrapolated`. The flagship
    already carries the best specs, so most changes here are downgrades and `wtp` is
    the discount that would keep its share unchanged.


    ::: {.cell}

    ```{.r .cell-code}
    pay <- wtp(cjt, flagship, multiple_select = "Brand")
    #> ℹ Extrapolated beyond the price range of the conjoint (199 to 399) for "Brand:
    #>   Northwind (added_in)" and "Brand: Cascade (added_in)".
    pay
    #> # A tibble: 8 × 10
    #>   feature level  comparison reference_price matched_price    wtp reference_share
    #>   <chr>   <chr>  <chr>                <dbl>         <dbl>  <dbl>           <dbl>
    #> 1 Brand   North… added_in               399          511.  112.            0.582
    #> 2 Brand   Casca… added_in               399          483.   84.1           0.582
    #> 3 Battery 10 ho… replaced               399          277. -122.            0.582
    #> 4 Battery 20 ho… replaced               399          348.  -50.6           0.582
    #> 5 Storage 128 GB replaced               399          295. -104.            0.582
    #> 6 Storage 256 GB replaced               399          360.  -38.6           0.582
    #> 7 Color   Silver replaced               399          371.  -27.8           0.582
    #> 8 Color   Blue   replaced               399          357.  -42.3           0.582
    #> # ℹ 3 more variables: alternative_share <dbl>, extrapolated <lgl>,
    #> #   product_name <chr>

:::

Use `match = "closest"` or `match = "closest_without_going_over"` to
stay on the tested price levels instead of solving for an exact price.

To price a specific change, such as one made of several levels, use
[`wtp_between()`](https://y2analytics.github.io/y2conjoint/reference/wtp_between.md)
to compare two products. Whatever price the second product carries is
ignored, since it is solved for. Here, the discount a trimmed-down phone
needs to hold the flagship’s share:

``` r

trimmed <- product(
  cjt,
  c("Meridian", "$399", "20 hours", "256 GB", "Black"),
  name = "Trimmed"
)
wtp_between(cjt, flagship, trimmed)
#> # A tibble: 1 × 8
#>   product_name alternative_name reference_price matched_price   wtp
#>   <chr>        <chr>                      <dbl>         <dbl> <dbl>
#> 1 Flagship     Trimmed                      399          309. -89.9
#> # ℹ 3 more variables: reference_share <dbl>, alternative_share <dbl>,
#> #   extrapolated <lgl>
```

Both functions read each price level’s number from its name with
[`price_to_numeric()`](https://y2analytics.github.io/y2conjoint/reference/price_to_numeric.md),
which you can also use directly on a vector of labels:

``` r

price_to_numeric(c("$199", "$1,299", "$999.50"))
#> [1]  199.0 1299.0  999.5
```

Because shares are averaged over respondents,
[`wtp()`](https://y2analytics.github.io/y2conjoint/reference/wtp.md) and
[`wtp_between()`](https://y2analytics.github.io/y2conjoint/reference/wtp_between.md)
need at least 10 respondents and warn below 30.
