# unknown multiple_select names error

    Code
      sensitivity_analysis(cjt, multiple_select = "Brnd", product = pr)
    Condition
      Error in `sensitivity_analysis()`:
      x `multiple_select` names collection not found in `x`.
      ! Unknown: Brnd.
      i Available collections: Brand, Price, Battery, Storage, and Color.

# sensitivity_analysis rejects invalid weights

    Code
      sensitivity_analysis(cjt, pr, wt = w)
    Condition
      Error in `sensitivity_analysis()`:
      x `wt` must hold non-missing, non-negative weights that are not all zero.
      ! `w` has 1 missing value.

