batch_fixture <- function(i,event=if(i%%2L) "A01" else "A04") {
  paste0(paste(c(
    paste0("MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^",event,
           "^ADT_A01|DEMO-M",i,"|T|2.5.1"),
    paste0("EVN|",event,"|20261226"),
    paste0("PID|1||DEMO-P",i,"^^^DEMO^MR||Demo\\F\\Family^DemoGiven||20000229|F"),
    paste0("PV1|",paste(c("1",if(event=="A01") "I" else "O",rep("",16),
       paste0("DEMO-V",i,"^^^DEMO^VN")),collapse="|"))
  ),collapse="\r"),"\r")
}
batch_runner <- function() {
  skip_if(!.Platform$OS.type %in% c("unix","windows"),"native batch platform not supported")
  skip_if_not_installed("digest")
  runner <- Sys.getenv("FHIRBUILD_NATIVE_RUNNER")
  skip_if(!nzchar(runner),"explicit native runner required")
  list(path=runner,sha=digest::digest(runner,file=TRUE,algo="sha256"))
}
batch_code <- function(expr)
  tryCatch(force(expr),fhirbuild_hl7v2_error=function(e)e$code)
batch_workload <- function(n) {
  lapply(seq_len(n),function(i) {
    x <- batch_fixture(i)
    if (i%%4L!=0L) return(x)
    switch(as.character((i%/%4L)%%3L),
      "0"=sub("20000229","19000229",x,fixed=TRUE),
      "1"=sub("ADT^A04","ADT^A03",x,fixed=TRUE),
      "2"=c(charToRaw(x),as.raw(0L)))
  })
}
test_that("100 and 1000 framed ADT messages retain exact one-by-one parity", {
  native <- batch_runner()
  # The dedicated full batch CI keeps 100+1000. Integration smoke explicitly
  # opts into 100 only; all hostile frame/identity tests still run.
  n_set <- if (identical(Sys.getenv("FHIRBUILD_BATCH_SMOKE"),"true")) 100L else c(100L,1000L)
  for (n in n_set) {
    messages <- batch_workload(n)
    bt <- system.time(result <- build_hl7v2_batch(messages,native$path,native$sha))
    expect_identical(result$identity_scope,"invocation_only_no_cross_call_state")
    expect_identical(nrow(result$ledger),n)
    expect_identical(length(result$records),n)
    expect_identical(result$ledger$index,seq_len(n))
    expect_equal(sum(result$ledger$status=="accepted"),3*n/4)
    expect_equal(sum(result$ledger$status=="rejected"),n/4)
    expect_identical(result,build_hl7v2_batch(messages,native$path,native$sha))
    # Same validated R entry points and same bounded synthetic inputs.
    # Compare all accepted raw JSON/parsed output and all rejected codes.
    singles <- vector("list",n)
    st <- system.time(for (i in seq_len(n)) {
      singles[[i]] <- tryCatch(build_hl7v2(messages[[i]],native$path,
        runner_sha256=native$sha),fhirbuild_hl7v2_error=identity)
    })
    for (i in seq_len(n)) {
      bytes <- if (is.raw(messages[[i]])) messages[[i]] else charToRaw(enc2utf8(messages[[i]]))
      expect_identical(result$ledger$input_sha256[[i]],digest::digest(bytes,
        algo="sha256",serialize=FALSE))
      if (inherits(singles[[i]],"fhirbuild_hl7v2_error")) {
        expect_identical(result$ledger$status[[i]],"rejected")
        expect_identical(result$ledger$error_code[[i]],singles[[i]]$code)
        expect_identical(result$ledger$field[[i]],
          if (is.null(singles[[i]]$field)) NA_integer_ else as.integer(singles[[i]]$field))
        expect_identical(result$ledger$segment[[i]],
          if (is.null(singles[[i]]$segment)) NA_character_ else singles[[i]]$segment)
        expect_null(result$records[[i]])
      } else {
        expect_identical(result$ledger$status[[i]],"accepted")
        expect_identical(result$records[[i]],singles[[i]])
        expect_identical(result$records[[i]]$bundle$entry[[1L]]$resource$name[[1L]]$family,
                         "Demo|Family")
        expect_identical(result$records[[i]]$bundle$entry[[1L]]$resource$name[[1L]]$given,
                         list("DemoGiven"))
      }
    }
    cat(sprintf("\nADT R entry points n=%d accepted=%d rejected=%d native_batch_elapsed_s=%.3f one_message_elapsed_s=%.3f exact_parity_and_replay=PASS\n",
      n,sum(result$ledger$status=="accepted"),sum(result$ledger$status=="rejected"),
      bt[["elapsed"]],st[["elapsed"]]))
  }
})

test_that("duplicate local patient/visit keys reject every conflicting candidate without merging", {
  native <- batch_runner()
  a <- batch_fixture(1L)
  b <- sub("DEMO-P2","DEMO-P1",batch_fixture(2L),fixed=TRUE)
  c <- sub("DEMO-V3","DEMO-V2",batch_fixture(3L),fixed=TRUE)
  d <- batch_fixture(4L)
  out <- build_hl7v2_batch(list(a,b,c,d),native$path,native$sha)
  expect_identical(out$ledger$status,c("rejected","rejected","rejected","accepted"))
  expect_identical(out$ledger$error_code,c(rep("duplicate_batch_identity",3),NA_character_))
  expect_true(all(vapply(out$records[1:3],is.null,logical(1))))
  expect_identical(out$records[[4L]]$bundle$entry[[1L]]$resource$id,"DEMO-P4")
  expect_identical(nrow(out$ledger),4L)
  expect_identical(out,build_hl7v2_batch(list(a,b,c,d),native$path,native$sha))
})

test_that("batch validates scope, bounds, pin and exact binary output contracts fail closed", {
  native <- batch_runner()
  a <- batch_fixture(9L)
  single <- build_hl7v2(a,native$path,runner_sha256=native$sha)
  b <- batch_fixture(10L)
  b_digest <- digest::digest(charToRaw(b),algo="sha256",serialize=FALSE)
  expect_identical(batch_code(build_hl7v2_batch(list(a),native$path)), "runner_pin_required")
  expect_identical(batch_code(build_hl7v2_batch(list(a),native$path,strrep("0",64))),"runner_hash_mismatch")
  expect_identical(batch_code(build_hl7v2_batch(list(a),native$path,native$sha,target="5.0.0")),"unsupported_target")
  expect_identical(batch_code(build_hl7v2_batch(rep(list(a),1001L),native$path,native$sha)),"batch_input_count")
  expect_identical(batch_code(build_hl7v2_batch(list(raw(0L)),native$path,native$sha)),"input_limit")
  expect_identical(batch_code(build_hl7v2_batch(list(raw(1048577L)),native$path,native$sha)),"input_limit")
  expect_identical(batch_code(build_hl7v2_batch(rep(list(raw(1048576L)),17L),native$path,native$sha)),"batch_input_limit")
  expect_identical(batch_code(build_hl7v2_batch(list(a=a),native$path,native$sha)),"batch_input_count")

  dir <- tempfile("batch-fake-")
  dir.create(dir,mode="0700")
  on.exit(unlink(dir,recursive=TRUE))
  fake <- file.path(dir,"runner")
  payload_file <- file.path(dir,"frame")
  hex <- function(s) as.raw(strtoi(substring(s,seq(1L,63L,2L),seq(2L,64L,2L)),16L))
  u32 <- function(n) writeBin(as.integer(n),raw(),size=4L,endian="big")
  frame <- function(text,hash=single$input_sha256,status=0L,len=NULL,count=1L) {
    data <- if(is.raw(text)) text else charToRaw(text)
    if(is.null(len)) len <- length(data)
    c(charToRaw("FBADT-RESULT-V1\n"),u32(count),as.raw(status),hex(hash),u32(len),data)
  }
  execute <- function(output,msg=a,extra=character()) {
    if (.Platform$OS.type=="windows") {
      mode <- if(identical(extra,"exit 124")) "exit124" else
        if(length(extra)) "stderr-nul" else ""
      return(windows_faulty_runner(output,mode,fn=function(exe,sha)
        batch_code(build_hl7v2_batch(list(msg),exe,sha))))
    }
    writeBin(output,payload_file)
    writeLines(c("#!/bin/sh",extra,paste("cat",shQuote(payload_file))),fake)
    Sys.chmod(fake,"0700")
    batch_code(build_hl7v2_batch(list(msg),fake,digest::digest(fake,file=TRUE,algo="sha256")))
  }
  canonical <- frame(single$json)
  expect_identical(execute(canonical[-length(canonical)]),"runner_batch_frame_invalid")
  expect_identical(execute(c(canonical,as.raw(1L))),"runner_batch_frame_invalid")
  expect_identical(execute(frame(single$json,count=2L)),"runner_batch_frame_invalid")
  expect_identical(execute(frame(single$json,len=4194305L)),"runner_batch_frame_invalid")
  expect_identical(execute(frame(single$json,status=2L)),"runner_batch_frame_invalid")
  expect_identical(execute(frame(single$json,hash=b_digest)),"runner_batch_input_mismatch")
  relabel <- sub(single$input_sha256,b_digest,single$json,fixed=TRUE)
  expect_identical(execute(frame(relabel,hash=b_digest),msg=b),"runner_source_contract_failure")
  expect_identical(execute(frame(sub("DemoGiven","DemoOther",single$json,fixed=TRUE))),"runner_source_contract_failure")
  expect_identical(execute(frame(sub("Demo|Family","DemoOther",single$json,fixed=TRUE))),"runner_source_contract_failure")
  expect_identical(execute(frame('{"error":"not_whitelisted","segment":"PID","field":7}\n',status=1L)),
                   "runner_batch_frame_invalid")
  expect_identical(execute(frame('{"error":"invalid_date","segmentIndex":2,"field":7}\n',status=1L)),
                   "runner_batch_frame_invalid")
  expect_identical(execute(frame(c(as.raw(0L),charToRaw(single$json)))),"runner_batch_frame_invalid")
  expect_identical(execute(frame(c(as.raw(255L),charToRaw(single$json)))),"runner_batch_frame_invalid")
  expect_identical(execute(canonical,extra="printf '\\000' >&2"),"runner_contract_failure")
  expect_identical(execute(canonical,extra="exit 124"),"runner_timeout")
})
