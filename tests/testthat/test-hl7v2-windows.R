test_that("Windows direct pipe capture enforces byte caps and wall clock independently", {
  skip_if(.Platform$OS.type!="windows","Windows transport only")
  skip_if_not_installed("processx",minimum_version="3.8.6")
  code <- function(x) tryCatch(force(x),fhirbuild_hl7v2_error=function(e)e$code)
  for (mode in c("stdout-flood","stderr-flood","sleep")) {
    windows_faulty_runner(mode=mode,fn=function(exe,sha) {
      dir <- tempfile("bounded-pipe-")
      dir.create(dir)
      on.exit(unlink(dir,recursive=TRUE),add=TRUE)
      input <- file.path(dir,"input"); out <- file.path(dir,"out"); err <- file.path(dir,"err")
      writeBin(charToRaw("Synthetic bound test"),input)
      expected <- if(mode=="sleep") "runner_timeout" else "runner_output_limit"
      elapsed <- system.time(actual <- code(fhirbuild:::hl7v2_windows_run(
        exe,character(),input,out,err,if(mode=="sleep") 1L else 10L,
        65536L,"runner_output_limit")))[["elapsed"]]
      expect_identical(actual,expected)
      expect_true(file.info(out)$size<=65536L)
      expect_true(file.info(err)$size<=8192L)
      if(mode=="sleep") expect_lt(elapsed,3)
    })
  }
  windows_faulty_runner(mode="stdout-flood",fn=function(exe,sha) {
    expect_identical(code(build_hl7v2("Synthetic",exe,runner_sha256=sha)),"runner_output_limit")
    expect_identical(code(build_hl7v2_batch(list("Synthetic"),exe,sha)),"runner_batch_output_limit")
  })
  windows_faulty_runner(mode="stderr-flood",fn=function(exe,sha) {
    expect_identical(code(build_hl7v2("Synthetic",exe,runner_sha256=sha)),"runner_output_limit")
    expect_identical(code(build_hl7v2_batch(list("Synthetic"),exe,sha)),"runner_output_limit")
  })
  windows_faulty_runner(fn=function(exe,sha) {
    expect_identical(code(build_hl7v2("Synthetic",exe)),"runner_pin_required")
    expect_identical(code(build_hl7v2("Synthetic",exe,runner_sha256=strrep("0",64))),"runner_hash_mismatch")
    path <- tempfile(fileext=".exe")
    writeBin(charToRaw("not a PE executable"),path)
    on.exit(unlink(path))
    expect_identical(code(build_hl7v2("Synthetic",path,runner_sha256=digest::digest(path,file=TRUE,algo="sha256"))),
                     "runner_unavailable")
  })
})
