# QA-only normalized reference kernel, idiomatic vectorized matching.
args <- commandArgs(trailingOnly=TRUE)
fail <- function() quit(save="no",status=2L,runLast=FALSE)
if(length(args)!=1L)fail()
size <- file.info(args[[1L]])$size
if(is.na(size)||size<=0||size>64L*1024L*1024L)fail()
raw <- tryCatch(readBin(args[[1L]],"raw",n=as.integer(size)+1L),error=function(e)fail())
if(length(raw)!=size||tail(raw,1L)!=as.raw(10L))fail()
# Canonical ASCII TSV/LF bytes; no normalization of CR/NUL.
if(any(!raw %in% as.raw(c(9L,10L,32:126))))fail()
lines <- strsplit(rawToChar(raw),"\n",fixed=TRUE)[[1L]]
if(!length(lines)||any(nchar(lines,type="bytes")>384L))fail()
# strsplit drops trailing empty columns; append marker to preserve them.
parts <- strsplit(paste0(lines,"\t!"),"\t",fixed=TRUE)
types <- vapply(parts,function(x)x[[1L]],character(1))
if(any(!types%in%c("K","R")))fail()
n <- sum(types=="K");m <- sum(types=="R")
if(n<1L||n>200000L||m>400000L||!identical(types,c(rep("K",n),rep("R",m)))||
   any(lengths(parts)!=ifelse(types=="K",3L,4L)))fail()
keys <- vapply(parts[seq_len(n)],function(x)x[[2L]],character(1))
edges <- if(m)parts[n+seq_len(m)]else list()
s <- vapply(edges,function(x)x[[2L]],character(1))
t <- vapply(edges,function(x)x[[3L]],character(1))
key_ok <- function(x) grepl("^(Patient|Encounter|Observation|Immunization|DiagnosticReport)/[A-Za-z0-9.-]{1,64}$",x)
external_ok <- function(x) grepl("^https://example[.]invalid/external/[A-Za-z0-9.-]{1,64}$",x)
valid <- key_ok(keys); unique_keys <- keys[valid]
dup <- duplicated(unique_keys)|duplicated(unique_keys,fromLast=TRUE)
duplicates <- unique_keys[dup]
ks <- ifelse(!valid,"invalid_key",ifelse(keys%in%duplicates,"duplicate_key","unique"))
# %in% is vectorized hash matching; never an O(N*M) nested scan.
rs <- rep("resolved",m)
rs[!t%in%unique_keys] <- "missing_target"
rs[t%in%duplicates] <- "duplicate_target"
rs[!key_ok(t)] <- "invalid_target"
rs[external_ok(t)] <- "external"
rs[!s%in%unique_keys] <- "missing_source"
rs[s%in%duplicates] <- "duplicate_source"
rs[!key_ok(s)] <- "invalid_source"
out <- c(paste("K",seq_len(n),ks,sep="\t"),
         if(m)paste("R",seq_len(m),rs,sep="\t")else character())
writeLines(out,stdout(),useBytes=TRUE)
