# Bounded R4 operation Parameters construction

**Evidence:** [CI run 51986798215](https://github.com/f-slg/fhirbuild/actions/runs/51986798215), exact test commit `6b2dce20d2407b52e0b32d5d3b3956bd818eeb99`. 23 assertions passed with no failures, warnings or skips. The test verified the official R4 package archive and model manifest through exact shared fhircore `05c2a73b8d82678a2fbaabf9ca66baee63d4e351`, then parsed the actual Parameters base snapshot. Engine candidate `672ada20e29a878cd34ea05a5efcc4d6674c1f09`.

## API and scope

`build_parameters(model, parameters, max_parameters = 1000L, max_bytes = 1048576L)` emits a standalone R4 operation payload and literal JSON; this is not a resource row builder and cannot be used to persist Parameters through a graph transaction. Parameters is a special non-persisted operation envelope. Root id and meta are not accepted by this deliberately narrower API, although R4 inherits these optional fields from Resource.

The actual base model verifies parameter multiplicities, required name, declared value choices, resource and part. Each supplied parameter has exactly one nonempty payload: one supported primitive value, a separately checked synthetic embedded resource, or a nonempty array of parts. Only one level of nested parts is accepted, as stated in the R4 detailed descriptions.

Supported primitive choices: valueString, valueBoolean, valueInteger, valueCode, valueId, valueUri and valueDate; lexical subset intentionally narrower than full FHIR. Dates require full Gregorian dates, URI requires HTTP(S) or URN, strings are bounded. Other primitive/complex choices (including valueDecimal to avoid silently losing lexical precision), extensions and unsupported embedded resources reject. Embedded resources must pass the existing limited model-driven synthetic construction API; its limitations remain. No operation-specific cardinality/terminology, clinical profile or reference validation; no execution, network, persistence, or automatic resource retrieval.

```r
# 'model' must be an authorized local exact R4 model from build_core_model().
result <- fhirbuild::build_parameters(model, list(
  list(name = "demo", valueString = "Synthetic example"),
  list(name = "count", valueInteger = 2L),
  list(name = "parts", part = list(list(name = "active", valueBoolean = TRUE)))
))
result$json
result$diagnostics
```

Primary official sources: [R4 Parameters](https://hl7.org/fhir/R4/parameters.html), [R4 detailed descriptions and inv-1](https://hl7.org/fhir/R4/parameters-definitions.html). Exact model metadata is a test dependency, not copied to this repository or downloaded by the API. No production data or clinical claims.
