cda_fixture <- function(extra = "", component = "<component><structuredBody/></component>") {
  paste0('<?xml version="1.0" encoding="UTF-8"?>\n',
    '<ClinicalDocument xmlns="urn:hl7-org:v3">',
    '<typeId root="2.16.840.1.113883.1.3" extension="POCD_HD000040"/>',
    '<id root="2.25.0" extension="DEMO-DOC1"/>',
    '<code code="DEMO"/>', '<title>DEMO synthetic archive</title>',
    '<effectiveTime value="20261226"/>', '<confidentialityCode code="N"/>',
    '<recordTarget/>', '<author/>', '<custodian/>', extra, component,
    '</ClinicalDocument>\n')
}

test_that("synthetic archive preserves bytes, identifier, hashes, and references", {
  skip_if_not_installed("xml2")
  skip_if_not_installed("digest")
  bytes <- charToRaw(cda_fixture())
  a <- build_cda_archive(bytes)
  expect_identical(a, build_cda_archive(bytes))
  expect_identical(a$target, "4.0.1")
  expect_identical(a$source_sha256, digest::digest(bytes, algo="sha256", serialize=FALSE))
  doc <- a$bundle$entry[[1L]]$resource
  binary <- a$bundle$entry[[2L]]$resource
  expect_identical(doc$resourceType, "DocumentReference")
  expect_identical(binary$resourceType, "Binary")
  expect_identical(jsonlite::base64_dec(binary$data), bytes)
  expect_identical(doc$masterIdentifier$value, "DEMO-DOC1")
  expect_identical(doc$content[[1L]]$attachment$url, paste0("Binary/", binary$id))
  expect_identical(doc$content[[1L]]$attachment$size, length(bytes))
  expect_identical(doc$content[[1L]]$attachment$hash,
    jsonlite::base64_enc(digest::digest(bytes, algo="sha1", serialize=FALSE, raw=TRUE)))
  expect_false(a$signature$verified)
  expect_false(a$signature$transferred)
  expect_false(a$signature$markup_present)
  sig <- build_cda_archive(charToRaw(cda_fixture(
    '<legalAuthenticator/><ds:Signature xmlns:ds="http://www.w3.org/2000/09/xmldsig#"/>')))
  expect_true(sig$signature$markup_present)
  expect_true(sig$signature$legal_authenticator_present)
  expect_false(sig$signature$verified)
  expect_false(sig$signature$transferred)
})

test_that("forbidden XML and unsupported model/version fail closed without data leakage", {
  skip_if_not_installed("xml2")
  skip_if_not_installed("digest")
  code <- function(text) {
    x <- tryCatch(build_cda_archive(charToRaw(text)), fhirbuild_cda_error=identity)
    expect_s3_class(x, "fhirbuild_cda_error")
    expect_false(grepl("DEMO-DOC1|SECRET|file://", conditionMessage(x)))
    x$code
  }
  f <- cda_fixture()
  leading_pi <- sub('<?xml version="1.0" encoding="UTF-8"?>',
    '<?xml-stylesheet type="text/xsl" href="https://example.invalid/stylesheet.xsl"?>',
    f, fixed=TRUE)
  expect_identical(code(leading_pi), "processing_instruction_forbidden")
  expect_identical(code(paste0("<?xml-stylesheet href='https://example.invalid/stylesheet.xsl'?>",f)),
    "processing_instruction_forbidden")
  expect_identical(code(sub("<ClinicalDocument", '<?xml-stylesheet href="https://example.invalid/x"?> <ClinicalDocument',
    f,fixed=TRUE)), "processing_instruction_forbidden")
  declared <- sub('encoding="UTF-8"','encoding="UTF-8" standalone="yes"',f,fixed=TRUE)
  expect_identical(build_cda_archive(charToRaw(declared))$target,"4.0.1")
  expect_identical(code(sub("<ClinicalDocument", '<!DOCTYPE ClinicalDocument [<!ENTITY x SYSTEM "file:///SECRET">]><ClinicalDocument', f, fixed=TRUE)),
    "markup_declaration_forbidden")
  expect_identical(code(sub("<ClinicalDocument", '<!DOCTYPE ClinicalDocument SYSTEM "https://example.invalid/SECRET"><ClinicalDocument', f, fixed=TRUE)),
    "markup_declaration_forbidden")
  expect_identical(code(sub("<ClinicalDocument", '<?evil SECRET?><ClinicalDocument', f, fixed=TRUE)),
    "processing_instruction_forbidden")
  expect_identical(code(cda_fixture('<xi:include xmlns:xi="http://www.w3.org/2001/XInclude" href="file:///SECRET"/>')),
    "xinclude_forbidden")
  expect_identical(code(sub("UTF-8","UTF-16", f, fixed=TRUE)), "encoding_not_utf8")
  expect_identical(code(sub("urn:hl7-org:v3","urn:other", f, fixed=TRUE)), "unsupported_root")
  expect_identical(code(sub("DEMO-DOC1","REAL-ID", f, fixed=TRUE)), "synthetic_scope")
  expect_identical(code(cda_fixture('<id root="2.25.0" extension="DEMO-X"/>')), "missing_or_duplicate_header")
  expect_identical(code(paste0(f,"<bad>")), "invalid_xml")
  expect_identical(code(cda_fixture(component=paste0("<component>",strrep("<node>",70),strrep("</node>",70),"</component>"))),"depth_limit")
  expect_error(build_cda_archive(raw(1048577L)), class="fhirbuild_cda_error")
  expect_error(build_cda_archive(charToRaw(f), target="6.0.0-snapshot1"), class="fhirbuild_cda_error")
})
