#' Convert price labels to numbers
#'
#' Reads the number out of each price label, e.g. `"$1,299"` becomes `1299`.
#' Currency symbols, text, and thousands separators are dropped. This is how
#' [wtp()] and [wtp_between()] read the levels of the price collection.
#'
#' @param x A character vector (or factor) of price labels.
#'
#' @return A numeric vector the same length and in the same order as `x`.
#'   Labels that are `NA` stay `NA`. Labels that do not contain exactly one
#'   number become `NA` with a warning.
#' @examples
#' price_to_numeric(c("$199", "$1,299", "$999.50"))
#' price_to_numeric("$299")
#' @export
price_to_numeric <- function(x) {
  if (!is.character(x) && !is.factor(x)) {
    cli::cli_abort(c(
      "x" = "{.arg x} must be a character vector of price labels.",
      "i" = "You supplied {.obj_type_friendly {x}}."
    ))
  }
  x <- as.character(x)

  cleaned <- gsub("(?<=[0-9]),(?=[0-9]{3})", "", x, perl = TRUE)
  numbers <- regmatches(cleaned, gregexpr("[0-9]+(\\.[0-9]+)?", cleaned))
  readable <- lengths(numbers) == 1

  unreadable <- unique(x[!readable & !is.na(x)])
  if (length(unreadable) > 0) {
    cli::cli_warn(
      c(
        "!" = "Can't read a price from {cli::qty(unreadable)}label{?s} {.val {unreadable}}.",
        "i" = "Each label must contain exactly one number."
      ),
      call = rlang::current_env()
    )
  }

  prices <- rep(NA_real_, length(x))
  prices[readable] <- as.numeric(unlist(numbers[readable]))
  prices
}
