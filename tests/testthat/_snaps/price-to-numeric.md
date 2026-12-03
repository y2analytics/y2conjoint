# labels without exactly one number become NA with a warning

    Code
      res <- price_to_numeric(c("$10", "Free", "$5 - $10"))
    Condition
      Warning in `price_to_numeric()`:
      ! Can't read a price from labels "Free" and "$5 - $10".
      i Each label must contain exactly one number.

# non-character input errors

    Code
      price_to_numeric(199)
    Condition
      Error in `price_to_numeric()`:
      x `x` must be a character vector of price labels.
      i You supplied a number.

