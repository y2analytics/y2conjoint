# extrapolation beyond the conjoint's price range is flagged and reported

    Code
      res <- wtp(cjt, tiny_reference(cjt))
    Message
      i Extrapolated beyond the price range of the conjoint (10 to 20) for "Feat: F2 (replaced)".

# a price that cannot be matched returns NA with a warning

    Code
      res <- wtp(cjt, tiny_reference(cjt))
    Condition
      Warning in `wtp()`:
      ! No matching price for alternative "Feat: F2 (replaced)".
      i The shares never meet at a price of 0 or more.

# discrete matches at the edge of the price range point to extrapolate

    Code
      res <- wtp(cjt, tiny_reference(cjt), match = "closest")
    Message
      i "Feat: F2 (replaced)" still differs from the reference at the edge of the conjoint's price range, so the true match lies beyond it.
      i Use `match = "extrapolate"` to estimate it.

# price_values supplies numbers for levels that do not contain any

    Code
      wtp(cjt, pr)
    Condition
      Error in `wtp()`:
      x Can't read a price from levels "Low" and "High".
      i Each price level must contain exactly one number, or supply `price_values`.

# fewer than 10 respondents is an error

    Code
      wtp(cjt, tiny_reference(cjt))
    Condition
      Error in `wtp()`:
      x `x` must have at least 10 respondents.
      i It has 9.

# fewer than 30 respondents is a warning

    Code
      res <- wtp(cjt, tiny_reference(cjt))
    Condition
      Warning in `wtp()`:
      ! `x` has only 29 respondents.
      i Willingness to pay is unreliable with fewer than 30.

# invalid inputs error clearly

    Code
      wtp(cjt, pr, price = "Cost")
    Condition
      Error in `wtp()`:
      x `price` must name a single collection of `x`.
      i Available collections: Brand, Price, Battery, Storage, and Color.
    Code
      wtp(cjt, no_price)
    Condition
      Error in `wtp()`:
      x `product` must select exactly one level of Price.
      i It selects 0.
    Code
      wtp(cjt, pr, match = "nearest")
    Condition
      Error in `wtp()`:
      ! `match` must be one of "extrapolate", "closest", or "closest_without_going_over", not "nearest".
    Code
      wtp(cjt, pr, price_values = c(`$199` = 199))
    Condition
      Error in `wtp()`:
      x `price_values` must have exactly one value per price level.
      ! Missing: "$299" and "$399".
      i Price levels: "$199", "$299", and "$399".
    Code
      wtp(cjt, pr, multiple_select = "Nope")
    Condition
      Error in `wtp()`:
      x `multiple_select` names collection not found in `x`.
      ! Unknown: Nope.
      i Available collections: Brand, Price, Battery, Storage, and Color.

# a different price on the alternative is ignored with a warning

    Code
      res <- wtp_between(cjt, pr, pricey)
    Condition
      Warning in `wtp_between()`:
      ! Ignoring the Price of `alternative`.
      i Price is solved for, so it is not taken from the alternative.

# wtp_between rejects an alternative that is not a product

    Code
      wtp_between(cjt, pr, "30 hours")
    Condition
      Error in `wtp_between()`:
      x `alternative` must be a <product>.
      i You supplied a string.

# wtp rejects invalid weights

    Code
      wtp(cjt, pr, wt = w)
    Condition
      Error in `wtp()`:
      x `wt` must hold non-missing, non-negative weights that are not all zero.
      ! `w` has negative values.

