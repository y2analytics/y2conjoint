# y2conjoint 0.1.0
## New functions
* Added `wtp()` to estimate the price premium or discount at which each single-level change to a product matches its preference share. Its output is shaped like `sensitivity_analysis()`.
* Added `wtp_between()` to find the same price premium or discount between two specific products.

## New arguments
* `run_scenario()`, `sensitivity_analysis()`, `wtp()`, and `wtp_between()` gain a `wt` argument naming a column of respondent weights, which weights the preference shares they average. It defaults to `NULL` (unweighted).
* `run_scenario()` gains `n_method` to choose how the `n` column of `.by` output is computed: `"unweighted"` (respondents, the default), `"weighted"` (sum of the weights), or `"kish"` (Kish's effective sample size).
* Added `price_to_numeric()` to convert price labels such as `"$1,299"` to numbers.

# y2conjoint 0.0.1
## Initial Release
* Initial release of package
