# CI-only controlled executable fixture, compiled from repository source.
# Environment variables apply only to the explicitly pinned synthetic faulty
# runner. No production implementation interprets these test variables.
windows_faulty_runner <- function(payload=raw(),mode="",fn) {
  skip_if(.Platform$OS.type!="windows","Windows faulty CLI fixture only")
  exe <- Sys.getenv("FHIRBUILD_WINDOWS_FAULTY_RUNNER")
  skip_if(!nzchar(exe),"Explicit compiled Windows faulty test fixture required")
  path <- tempfile("native-test-payload-")
  writeBin(if(is.raw(payload)) payload else charToRaw(payload),path)
  on.exit(unlink(path),add=TRUE)
  vars <- c("FHIRBUILD_QA_FAKE_MODE","FHIRBUILD_QA_FAKE_PAYLOAD")
  old <- Sys.getenv(vars,unset=NA_character_)
  on.exit({
    Sys.unsetenv(vars)
    if(any(!is.na(old))) do.call(Sys.setenv,as.list(old[!is.na(old)]))
  },add=TRUE)
  Sys.setenv(FHIRBUILD_QA_FAKE_MODE=mode,FHIRBUILD_QA_FAKE_PAYLOAD=normalizePath(path,mustWork=TRUE))
  fn(exe,digest::digest(exe,file=TRUE,algo="sha256"))
}
