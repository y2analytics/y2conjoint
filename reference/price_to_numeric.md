# Convert price labels to numbers

Reads the number out of each price label, e.g. `"$1,299"` becomes
`1299`. Currency symbols, text, and thousands separators are dropped.
This is how
[`wtp()`](https://y2analytics.github.io/y2conjoint/reference/wtp.md) and
[`wtp_between()`](https://y2analytics.github.io/y2conjoint/reference/wtp_between.md)
read the levels of the price collection.

## Usage

``` r
price_to_numeric(x)
```

## Arguments

- x:

  A character vector (or factor) of price labels.

## Value

A numeric vector the same length and in the same order as `x`. Labels
that are `NA` stay `NA`. Labels that do not contain exactly one number
become `NA` with a warning.

## Examples

``` r
price_to_numeric(c("$199", "$1,299", "$999.50"))
#> [1]  199.0 1299.0  999.5
price_to_numeric("$299")
#> [1] 299
```
