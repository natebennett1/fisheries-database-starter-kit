# Run from the extracted directory with base R.
load_csv <- function(name) read.csv(paste0(name, ".csv"), stringsAsFactors=FALSE)
reads <- load_csv("reads")
tags <- load_csv("tags")
stopifnot(!anyDuplicated(tags$tag_id), !anyDuplicated(reads$read_id))
x <- merge(reads, tags, by="tag_id", all.x=TRUE)
print(subset(x, is.na(fish_id)))
x$day_utc <- substr(x$observed_utc, 1, 10) # source timestamps are UTC
days <- load_csv("coverage")
days$fish_count <- vapply(seq_len(nrow(days)), function(i) {
  if (!as.logical(days$available[i])) return(NA_integer_)
  keep <- x$site == days$site[i] & x$day_utc == days$day_utc[i]
  length(unique(na.omit(x$fish_id[keep])))
}, integer(1))
actual <- days[c("site", "day_utc", "fish_count")]
ordered <- function(d) d[order(d$site,d$day_utc),]
stopifnot(isTRUE(all.equal(ordered(actual), ordered(load_csv("expected")), check.attributes=FALSE)))
print(actual)
write.csv(actual, "reconciled.csv", row.names=FALSE, na="")
