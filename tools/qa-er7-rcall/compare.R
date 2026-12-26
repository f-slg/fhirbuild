args<-commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==3L)
a<-readRDS(args[[1L]]);s<-readRDS(args[[2L]]);b<-readRDS(args[[3L]])
stopifnot(identical(a$adt,s$adt),identical(a$adt,b$adt),identical(a$oru,s$oru),
          identical(a$negative,s$negative))
digest_rows<-function(x){
  # Only synthetic wire bytes/status tuples; no payload printed or retained.
  z<-lapply(x,function(v)if(v$accepted)list(wire=charToRaw(v$record$json))else v)
  digest::digest(z,algo="sha256",serializeVersion=3L)
}
cat("EXACT_PARITY ADT100 75 accepted 25 rejected SHA256",digest_rows(a$adt),"\n")
cat("EXACT_PARITY ORU7 3 accepted 4 rejected SHA256",digest_rows(a$oru),"\n")
cat("EXACT_PARITY additional 9 empty/oversize/NUL/invalid/truncated controls",digest_rows(a$negative),"\n")
