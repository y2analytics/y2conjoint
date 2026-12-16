# run_scenario rejects combine_fn naming an unknown collection

    Code
      run_scenario(cjt, cs, combine_fn = list(Colour = pmax))
    Condition
      Error in `run_scenario()`:
      x `combine_fn` names collection not found in `x`.
      ! Unknown: Colour.

# run_scenario warns when a product name is defined differently across sets

    Code
      . <- run_scenario(cjt, list(launch, refresh))
    Condition <rlang_warning>
      Warning:
      ! Product "Value" is defined differently across different competitive sets
      i In competitive set Launch Value is defined as: Northwind, $199, 20 hours, 256 GB, Black
      i In competitive set Refresh Value is defined as: Cascade, $399, 30 hours, 512 GB, Blue

# run_scenario rejects invalid weights

    Code
      run_scenario(cjt, cs, wt = w_chr)
    Condition
      Error in `run_scenario()`:
      x `wt` must be numeric.
      i `w_chr` is a character vector.

---

    Code
      run_scenario(cjt, cs, wt = w_na)
    Condition
      Error in `run_scenario()`:
      x `wt` must hold non-missing, non-negative weights that are not all zero.
      ! `w_na` has 1 missing value.

---

    Code
      run_scenario(cjt, cs, wt = w_neg)
    Condition
      Error in `run_scenario()`:
      x `wt` must hold non-missing, non-negative weights that are not all zero.
      ! `w_neg` has negative values.

---

    Code
      run_scenario(cjt, cs, wt = w_zero)
    Condition
      Error in `run_scenario()`:
      x `wt` must hold non-missing, non-negative weights that are not all zero.
      ! `w_zero` is zero for every respondent.

---

    Code
      run_scenario(cjt, cs, wt = 1)
    Condition
      Error in `run_scenario()`:
      x `wt` must have one value per respondent (200).
      i `1` has length 1.

---

    Code
      run_scenario(cjt, cs, wt = not_a_column)
    Condition
      Error in `run_scenario()`:
      ! `wt` column "not_a_column" not found in conjoint_df
      Caused by error:
      ! object 'not_a_column' not found

# run_scenario warns once about subgroups weighted to zero

    Code
      out <- run_scenario(cjt, list(cs, refresh), wt = w, .by = c(region, gender))
    Condition
      Warning in `run_scenario()`:
      ! `wt` is zero for every respondent in 1 subgroup: "region = Midwest".
      i Its shares are `NA`.

# run_scenario rejects an unknown n_method

    Code
      run_scenario(cjt, weighted_market(cjt), n_method = "effective")
    Condition
      Error in `run_scenario()`:
      ! `n_method` must be one of "unweighted", "weighted", or "kish", not "effective".

