# Hand-authored synthetic payload; no production data or copied standards sample.
v3_fixture <- function() paste0(
  '<?xml version="1.0" encoding="UTF-8"?>',
  '<PRPA_IN201301UV02 xmlns="urn:hl7-org:v3" ITSVersion="XML_1.0">',
  '<id root="2.999.4" extension="DEMO-MSG-01"/>',
  '<creationTime value="20200101000000+0000"/>',
  '<interactionId root="2.16.840.1.113883.1.6" extension="PRPA_IN201301UV02"/>',
  '<processingCode code="T"/><processingModeCode code="T"/><acceptAckCode code="AL"/>',
  '<receiver typeCode="RCV"><device classCode="DEV" determinerCode="INSTANCE"><id root="2.999.2"/></device></receiver>',
  '<sender typeCode="SND"><device classCode="DEV" determinerCode="INSTANCE"><id root="2.999.3"/></device></sender>',
  '<controlActProcess classCode="CACT" moodCode="EVN">',
  '<code code="PRPA_TE201301UV02" codeSystem="2.16.840.1.113883.1.18"/>',
  '<subject typeCode="SUBJ" contextConductionInd="false">',
  '<registrationEvent classCode="REG" moodCode="EVN"><id nullFlavor="NA"/><statusCode code="active"/>',
  '<subject1 typeCode="SBJ"><patient classCode="PAT">',
  '<id root="2.999.1" extension="DEMO-PAT-01"/><statusCode code="active"/>',
  '<patientPerson classCode="PSN" determinerCode="INSTANCE">',
  '<name><family>DemoFamilyA</family><given>DemoGivenA</given></name>',
  '<administrativeGenderCode code="F" codeSystem="2.16.840.1.113883.5.1"/>',
  '<birthTime value="20000229"/></patientPerson>',
  '<providerOrganization classCode="ORG" determinerCode="INSTANCE">',
  '<id root="2.999.1"/><name>Demo Organization</name><telecom value="tel:+1-202-555-0100"/>',
  '</providerOrganization></patient></subject1>',
  '<custodian typeCode="CST"><assignedEntity classCode="ASSIGNED"><id root="2.999.1"/>',
  '<assignedOrganization classCode="ORG" determinerCode="INSTANCE"><name>Demo Organization</name></assignedOrganization>',
  '</assignedEntity></custodian></registrationEvent></subject></controlActProcess></PRPA_IN201301UV02>'
)

v3_reject <- function(text, code = NULL) {
  result <- tryCatch(build_v3_patient_add(charToRaw(text)),
                     fhirbuild_v3_error = function(e) e)
  expect_s3_class(result, "fhirbuild_v3_error")
  if (!is.null(code)) expect_identical(result$code, code)
}

test_that("exact synthetic V3 add maps explicitly to R4 without claiming identity", {
  skip_if_not_installed("xml2")
  skip_if_not_installed("digest")
  x <- charToRaw(v3_fixture())
  a <- tryCatch(build_v3_patient_add(x), fhirbuild_v3_error = function(e) {
    stop(paste("Synthetic fixture failed:", e$code, "expected attrs:", paste(e$expected, collapse = ","), "actual count:", e$count), call. = FALSE)
  })
  expect_identical(a$target, "4.0.1")
  expect_identical(a$source_interaction, "PRPA_IN201301UV02")
  expect_identical(a$resource$resourceType, "Patient")
  expect_false("id" %in% names(a$resource))
  expect_false("active" %in% names(a$resource))
  expect_identical(a$resource$identifier[[1L]], list(system = "urn:oid:2.999.1", value = "DEMO-PAT-01"))
  expect_identical(a$resource$name[[1L]], list(family = "DemoFamilyA", given = list("DemoGivenA")))
  expect_identical(a$resource$gender, "female")
  expect_identical(a$resource$birthDate, "2000-02-29")
  expect_identical(a$provenance$source_sha256, digest::digest(x, algo = "sha256", serialize = FALSE))
  expect_identical(jsonlite::base64_dec(a$provenance$source_xml_base64), x)
  expect_true(a$provenance$opaque)
  expect_true("registration state" %in% a$ledger$not_translated)
  y <- sub('code="F" codeSystem=', 'code="M" codeSystem=', v3_fixture(), fixed = TRUE)
  expect_identical(build_v3_patient_add(charToRaw(y))$resource$gender, "male")
  no_decl <- sub('<?xml version="1.0" encoding="UTF-8"?>', '', v3_fixture(), fixed = TRUE)
  expect_identical(build_v3_patient_add(charToRaw(no_decl))$resource, a$resource)
})

test_that("V3 contract rejects wrong event, ambiguous or unsupported semantics", {
  skip_if_not_installed("xml2")
  skip_if_not_installed("digest")
  x <- v3_fixture()
  v3_reject(gsub("PRPA_IN201301UV02", "PRPA_IN201302UV02", x, fixed = TRUE),
            "unsupported_interaction")
  v3_reject(sub('extension="PRPA_IN201301UV02"', 'extension="PRPA_IN201302UV02"', x, fixed = TRUE))
  v3_reject(sub("PRPA_TE201301UV02", "PRPA_TE201304UV02", x, fixed = TRUE))
  v3_reject(sub("urn:hl7-org:v3", "urn:other", x, fixed = TRUE), "foreign_namespace")
  v3_reject(sub("DEMO-PAT-01", "INVALID", x, fixed = TRUE), "synthetic_scope")
  v3_reject(sub("DEMO-MSG-01", "INVALID", x, fixed = TRUE), "synthetic_scope")
  v3_reject(sub('<id root="2.999.1" extension="DEMO-PAT-01"/>', '', x, fixed = TRUE))
  v3_reject(sub('<id root="2.999.1" extension="DEMO-PAT-01"/>',
                '<id root="2.999.1" extension="DEMO-PAT-01"/><id root="2.999.1" extension="DEMO-PAT-02"/>', x, fixed = TRUE))
  v3_reject(sub('root="2.999.1" extension="DEMO-PAT-01"', 'root="2.999.2" extension="DEMO-PAT-01"', x, fixed = TRUE))
  v3_reject(sub('extension="DEMO-PAT-01"', 'extension="DEMO-PAT-01" nullFlavor="NI"', x, fixed = TRUE),
            "unsupported_attribute")
  v3_reject(sub('</patientPerson>', '<addr><city>Demo</city></addr></patientPerson>', x, fixed = TRUE),
            "unhandled_or_missing_element")
  v3_reject(sub('</name>', '<suffix>Demo</suffix></name>', x, fixed = TRUE),
            "unhandled_or_missing_element")
  v3_reject(sub('<family>', '<family qualifier="BR">', x, fixed = TRUE),
            "unsupported_attribute")
  v3_reject(sub('code="F" codeSystem=', 'code="UN" codeSystem=', x, fixed = TRUE),
            "unsupported_gender")
  v3_reject(sub("20000229", "19000229", x, fixed = TRUE), "invalid_birth_date")
  v3_reject(sub("20000229", "20000229120000", x, fixed = TRUE), "invalid_birth_date")
  v3_reject(sub('<processingCode code="T"/>', '<processingCode code="P"/>', x, fixed = TRUE))
  v3_reject(sub('</registrationEvent>', '<replacementOf/></registrationEvent>', x, fixed = TRUE))
  v3_reject(sub('</patient>', '<confidentialityCode code="R"/></patient>', x, fixed = TRUE))
  v3_reject(sub('DemoFamilyA', 'RealName', x, fixed = TRUE), "synthetic_scope")
  v3_reject(sub('</patientPerson>', 'payload</patientPerson>', x, fixed = TRUE), "unexpected_text")
  expect_error(build_v3_patient_add(charToRaw(x), target = "5.0.0"), class = "fhirbuild_v3_error")
})

test_that("V3 source is literal bounded XML with no declarations, PIs or foreign children", {
  skip_if_not_installed("xml2")
  skip_if_not_installed("digest")
  x <- v3_fixture()
  v3_reject(paste0('<?xml-stylesheet href="https://example.invalid/style.xsl"?>', x),
            "processing_instruction_forbidden")
  v3_reject(sub('</patientPerson>', '<?test demo?></patientPerson>', x, fixed = TRUE),
            "processing_instruction_forbidden")
  v3_reject(sub('<PRPA_IN201301UV02', '<!DOCTYPE test [<!ENTITY e SYSTEM "file:///example.invalid">]><PRPA_IN201301UV02',
                x, fixed = TRUE), "markup_declaration_forbidden")
  v3_reject(sub('<PRPA_IN201301UV02', '<!DOCTYPE test SYSTEM "https://example.invalid/test.dtd"><PRPA_IN201301UV02',
                x, fixed = TRUE), "markup_declaration_forbidden")
  v3_reject(sub('</patientPerson>', '<xi:include xmlns:xi="http://www.w3.org/2001/XInclude" href="file:///example.invalid"/></patientPerson>',
                x, fixed = TRUE), "foreign_namespace")
  v3_reject(sub('<name>', '<name xmlns:x="urn:other" x:flag="demo">', x, fixed = TRUE),
            "foreign_namespace")
  v3_reject(sub('UTF-8', 'UTF-16', x, fixed = TRUE))
  v3_reject(sub('</patientPerson>', '</wrong>', x, fixed = TRUE), "invalid_xml")
  v3_reject(paste0(x, '<extra/>'), "invalid_xml")
  expect_error(build_v3_patient_add(x), class = "fhirbuild_v3_error")
  expect_error(build_v3_patient_add(raw(262145L)), class = "fhirbuild_v3_error")
  expect_error(build_v3_patient_add(c(charToRaw(x), as.raw(0))), class = "fhirbuild_v3_error")
})
