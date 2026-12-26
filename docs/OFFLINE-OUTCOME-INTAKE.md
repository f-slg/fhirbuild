# Offline R4 OperationOutcome evidence intake (experimental)

This is a separate developer branch based on the verified native ORU/Windows bridge, not the proposed source freeze. The exported API never invokes a validator, reads paths, downloads model files, executes arbitrary commands, contacts a server or changes a resource. It accepts synthetic collection Bundle and OperationOutcome **raw bytes**, with an externally reviewed evidence manifest pin. The caller must independently verify evidence origin, workflow configuration, execution status, model cache, terminology context and authorization. Hashes only establish byte identity. A caller-created manifest cannot attest that a validator ran. Keep diagnostics private; they may contain sensitive strings. No clinical use, release, or CRAN submission.

## Evidence contract

Exact lowercase 64-digit SHA-256 without prefix, over the supplied raw bytes. Manifest is raw literal JSON, bounded and pinned separately. Fields: contract = offline-r4-outcome-v1; fixture_kind = synthetic-toy or official-offline-artifact; fhir_version = 4.0.1; model_manifest_sha256 = 610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245; input_sha256; outcome_sha256; validator object with engine, version, artifact_sha256, configuration_sha256. The official branch admits only exact HL7 Validator 7.0.11 JAR pin db028266d7aab261abd72b586aa24e9846600e67f5337439d04a1e2d312ba4ec, consistent with earlier [independent offline replay](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/OFFICIAL-VALIDATOR-R4-ALL-146.md). It does not verify the executable or the model cache; that responsibility remains with the evidence producer. Configuration hash is caller-attested. The independent 146-case replay is not rerun by this API; the new tests are original synthetic toy outcomes and bounded manifest/graph controls.

```r
library(fhirbuild)
# Original toy example, NOT a real validator result.
bytes <- function(x) charToRaw(as.character(jsonlite::toJSON(x, auto_unbox=TRUE)))
sha <- function(x) digest::digest(x, algo="sha256", serialize=FALSE)
b <- bytes(list(resourceType="Bundle", type="collection", entry=list(list(
  fullUrl="https://example.invalid/fhir/Patient/DEMO-P",
  resource=list(resourceType="Patient",id="DEMO-P")))))
o <- bytes(list(resourceType="OperationOutcome",issue=list(list(
  severity="warning",code="informational",diagnostics="Synthetic toy report"))))
m <- bytes(list(contract="offline-r4-outcome-v1",fixture_kind="synthetic-toy",
  fhir_version="4.0.1",model_manifest_sha256=
  "610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245",
  input_sha256=sha(b),outcome_sha256=sha(o),validator=list(engine="synthetic-toy",
  version="1",artifact_sha256=strrep("a",64),configuration_sha256=strrep("b",64))))
report <- build_outcome_report(b,o,m,sha(m))
report$state  # review_warnings
report$counts
report$issues
report$references
```

A real evidence workflow must supply a pre-approved manifest hash obtained from a trusted channel, **not** compute approval from untrusted current files. Outcome and input hashes bind both byte streams to that manifest. A stale or modified input/outcome refuses. Raw literal JSON is parsed, duplicate or empty member keys, invalid UTF-8, excessive depth/size/nodes, modifierExtension and malformed issue fields refuse. The R4 required [IssueSeverity and IssueType bindings](https://hl7.org/fhir/R4/operationoutcome.html) are restricted to the known R4 codes ([IssueType](https://hl7.org/fhir/R4/valueset-issue-type.html)). Known optional metadata/details/extensions are preserved, not fully schema/terminology evaluated. The literal graph is restricted to collection entries with unique supported resource identities and exact synthetic base fullUrl; relative/contained/history gates use the installed engine. Missing/external targets or invalid graph result in quarantine with available graph ledger. None of the outcomes are downgraded, and every diagnostic remains intact. Errors/fatals quarantine, warnings require review, information-only closed graph reports no reported errors. No state means clinical validity or deployment authorization.
