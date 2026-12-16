# y2conjoint 0.0.1
## Initial Release
* Initial release of package
* Added `wtp()` to estimate the price premium or discount at which each single-level change to a product matches its preference share. Its output is shaped like `sensitivity_analysis()`.
* Added `wtp_between()` to find the same price premium or discount between two specific products.
* `run_scenario()`, `sensitivity_analysis()`, `wtp()`, and `wtp_between()` gain a `wt` argument naming a column of respondent weights, which weights the preference shares they average. It defaults to `NULL` (unweighted).
* Added `price_to_numeric()` to convert price labels such as `"$1,299"` to numbers.
