args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==4L)
r <- lapply(args,jsonlite::fromJSON,simplifyVector=FALSE)
stopifnot(all(vapply(r,function(x)identical(x$controls,r[[1]]$controls),logical(1))))
for(i in 1:2) {
  b <- lapply(r,function(x)x$benchmarks[[i]])
  fields <- c("N","resources","references","ndjson_bytes","ndjson_digest","manifest_digest")
  stopifnot(all(vapply(b,function(x)identical(x[fields],b[[1]][fields]),logical(1))))
  old <- b[c(1,4)]; new <- b[c(2,3)]
  median_value <- function(l,k) median(vapply(l,function(x)x[[k]],numeric(1)))
  a <- list(resources=b[[1]]$N,ndjson_digest=b[[1]]$ndjson_digest,
    manifest_digest=b[[1]]$manifest_digest,ndjson_bytes=b[[1]]$ndjson_bytes,
    baseline_build=median_value(old,"build_seconds"),optimized_build=median_value(new,"build_seconds"),
    baseline_write=median_value(old,"write_seconds"),optimized_write=median_value(new,"write_seconds"),
    baseline_peak_rss_kib=median_value(old,"peak_rss_kib"),optimized_peak_rss_kib=median_value(new,"peak_rss_kib"))
  cat("PARITY_AND_MEDIANS",jsonlite::toJSON(a,auto_unbox=TRUE,digits=NA),"\n")
}
cat("Exact mixed NDJSON and graph/manifest digests, decimal and contained/reference negative controls match across four fresh processes\n")
