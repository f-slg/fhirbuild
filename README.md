# fhirbuild <img src="man/figures/logo.png" align="right" height="120" alt="fhirbuild hexagonal logo" />

**Turn several R tables into HL7® FHIR® R4 resources that link to each other, check that the links add up, and save the result to a local file.**

[Español](README.es.md) · [Security](SECURITY.md) · [News](NEWS.md) · [Roadmap](ROADMAP.md) · [Technical evidence](docs/EVIDENCE.md)

[![R-CMD-check](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE.md)

> **Status: 0.2.0 in preparation. Not on CRAN.** Use it only with fictitious data.
> It is not certified for clinical use, does not validate profiles and **never sends
> anything to a server**.

## Contents

- [What problem it solves](#what-problem-it-solves)
- [Minimum concepts](#minimum-concepts)
- [Installation](#installation)
- [First steps](#first-steps)
- [Full walkthrough](#full-walkthrough)
- [How to write a mapping](#how-to-write-a-mapping)
- [Function reference](#function-reference)
- [How it fits with the other packages](#how-it-fits-with-the-other-packages)
- [Input and output formats](#input-and-output-formats)
- [Common errors](#common-errors)
- [Frequently asked questions](#frequently-asked-questions)
- [Security, privacy and limits](#security-privacy-and-limits)
- [Status, versions and evidence](#status-versions-and-evidence)
- [Development and tests](#development-and-tests)
- [How to cite](#how-to-cite)
- [License and trademarks](#license-and-trademarks)

## What problem it solves

Imagine a doctor's office that keeps its data in three sheets: people, visits and
weights. Another system asks for them in FHIR. Converting each sheet on its own is
not enough, because the records point to each other:

- Does each weight point to a person who exists?
- Are there two people with the same identifier?
- Is the weight `72.00` still `72.00`, or did it become `72`?

`fhirbuild` builds all the records together and checks those links before writing
the file. If something does not add up, it stops and tells you which link fails.

**Use it when:**

- you have R tables (from a CSV, a spreadsheet or an SQL query) and you want FHIR
  R4 resources;
- the tables are related to each other by identifiers;
- you want an NDJSON file or a Bundle to review before handing it over.

**Do not use it to:**

- send data to a server;
- validate national profiles, terminologies or clinical rules;
- guess how your columns correspond to FHIR: you write the mapping;
- build R5 or R6 resources, or convert HL7 v2 messages;
- anonymize data.

If you only have one table and no links to check, you may only need
[fhirviews](https://github.com/f-slg/fhirviews), which is the engine that this
package uses.

## Minimum concepts

| Term | What it means here |
|---|---|
| **FHIR R4** | Version 4.0.1 of the HL7 standard for exchanging health data. |
| **Resource** | A FHIR record in JSON: a person (`Patient`), a visit (`Encounter`), a measurement (`Observation`). |
| **`id`** | The identifier of the record. Together with the type it forms its key: `Patient/demo-p1`. |
| **Reference** | The link from one record to another: `"subject": {"reference": "Patient/demo-p1"}`. |
| **Mapping** | Your instructions: which column goes to which FHIR field. |
| **Source** | A table joined to its mapping. |
| **Graph** | The set of all the records and their links, already checked. |
| **Manifest** | Two tables with the records and the links of the graph. |
| **NDJSON** | A text file with one JSON record per line. |
| **Bundle** | A single JSON that groups several records. |
| **LOINC** | International catalog of codes for measurements. `29463-7` is body weight. |

## Installation

### What you need

| Requirement | Detail |
|---|---|
| R | 4.1.0 or later |
| R packages | `fhirviews` (0.5.1 or later) and `jsonlite` |
| Optional packages | `fhircore`, `digest` and `xml2`, only for some [experimental functions](#functions-added-in-020) |
| Network | Only to install. The functions of `fhirbuild` do not connect to the internet. |

`fhirbuild` is written only in R and is not compiled. `fhirviews` does need
packages with compiled parts, such as `V8`, `curl` and `openssl`:

- **Windows and macOS**: CRAN usually offers them already compiled and you do not
  have to install anything else.
- **Linux**: if they are installed from source, you need a compiler and system
  libraries. On Debian and Ubuntu they are usually `r-base-dev`,
  `libcurl4-openssl-dev`, `libssl-dev` and `libnode-dev`. If one is missing, the
  installation message tells you which.

### Install

```r
install.packages(c("fhirviews", "jsonlite", "remotes"))
remotes::install_github("f-slg/fhirbuild", upgrade = "never")
```

`fhirviews` is on CRAN. `fhirbuild` is installed from GitHub. Several commits share
the number 0.2.0 until it is published: if you want to repeat your work later, add
`ref = "<sha-of-the-commit>"`.

### Check the installation

```r
library(fhirbuild)
packageVersion("fhirbuild")
packageVersion("fhirviews") >= "0.5.1"
```

```text
[1] ‘0.2.0’
[1] TRUE
```

For help, type `?build_graph`: the main functions share a single page. The
experimental ones have their own.

## First steps

One fictitious person with one weight. Copy and paste:

```r
library(fhirbuild)

people <- build_source(
  data.frame(person_id = "demo-p1"),
  build_mapping("Patient", fields = c(id = "person_id"))
)

weights <- build_source(
  data.frame(weight_id = "demo-o1", person_id = "demo-p1", kg = "72.00"),
  build_mapping(
    "Observation",
    fields = c(
      id = "weight_id",
      "subject.reference" = "person_id",
      "valueQuantity.value" = "kg"
    ),
    constants = list(
      status = "final",
      "code.coding[0].system" = "http://loinc.org",
      "code.coding[0].code" = "29463-7",
      "valueQuantity.unit" = "kg"
    ),
    references = c("subject.reference" = "Patient")
  )
)

graph <- build_graph(list(people = people, weights = weights))
graph
build_manifest(graph)
```

```text
<fhirbuild_graph> 2 resource(s); 1 literal reference(s); policy: closed
$resources
                  key  source  level
1     Patient/demo-p1  people legacy
2 Observation/demo-o1 weights legacy

$references
               source              path          target resolution
1 Observation/demo-o1 subject.reference Patient/demo-p1      local
              context    resolved_key
1 Observation/demo-o1 Patient/demo-p1
```

What you see: there are two records and one link, and that link is `local`, that
is, it points to a record in the same graph. Now look at the JSON:

```r
bundle <- build_bundle_json(graph, base_url = "https://example.invalid/fhir")
jsonlite::prettify(bundle, indent = 2)
```

```text
{
  "resourceType": "Bundle",
  "type": "collection",
  "entry": [
    {
      "fullUrl": "https://example.invalid/fhir/Patient/demo-p1",
      "resource": {
        "resourceType": "Patient",
        "id": "demo-p1"
      }
    },
    {
      "fullUrl": "https://example.invalid/fhir/Observation/demo-o1",
      "resource": {
        "resourceType": "Observation",
        "id": "demo-o1",
        "subject": {
          "reference": "Patient/demo-p1"
        },
        "valueQuantity": {
          "value": 72.00,
          "unit": "kg"
        },
        "status": "final",
        "code": {
          "coding": [
            {
              "system": "http://loinc.org",
              "code": "29463-7"
            }
          ]
        }
      }
    }
  ]
}

```

The weight is still `72.00`. `https://example.invalid/fhir` is an address that does
not exist; it only serves to name the records and nobody visits it.

## Full walkthrough

A fictitious doctor's office with three sheets. You are going to build the
records, find a data error, fix it and save the result.

### Step 1. Prepare the tables

```r
people <- data.frame(
  id = c("demo-p1", "demo-p2"),
  family = c("Paredes", "Salazar"),
  given = c("Ana", "Jorge"),
  sex = c("F", "M"),
  birth = as.Date(c("1988-04-12", "1975-11-30"))
)

visits <- data.frame(
  id = c("demo-e1", "demo-e2"),
  person_id = c("demo-p1", "demo-p2"),
  day = as.Date(c("2026-03-02", "2026-03-03"))
)

weights <- data.frame(
  id = c("demo-o1", "demo-o2", "demo-o3"),
  person_id = c("demo-p1", "demo-p2", "demo-p9"),
  visit_id = c("demo-e1", "demo-e2", NA),
  day = as.Date(c("2026-03-02", "2026-03-03", "2026-03-04")),
  kg = c("61.50", "80.00", "75.20")
)
```

Two details:

- The weights are **text**. That keeps the trailing zeros. If they were numbers,
  `80.00` would be written as `80`.
- The third weight points to `demo-p9`, which is not on the list of people. It is
  the error we are going to find.

### Step 2. Translate the codes

FHIR only accepts `male`, `female`, `other` or `unknown` in `gender`. Translate it
yourself before mapping:

```r
people$gender <- c(F = "female", M = "male")[people$sex]
people[, c("id", "sex", "gender")]
```

```text
       id sex gender
1 demo-p1   F female
2 demo-p2   M   male
```

### Step 3. Write one mapping per table

The FHIR field goes on the left and your column on the right.

```r
people_map <- build_mapping(
  "Patient",
  fields = c(
    id = "id",
    "name[0].family" = "family",
    "name[0].given[0]" = "given",
    gender = "gender",
    birthDate = "birth"
  )
)

visits_map <- build_mapping(
  "Encounter",
  fields = c(id = "id", "subject.reference" = "person_id", "period.start" = "day"),
  constants = list(
    status = "finished",
    "class.system" = "http://terminology.hl7.org/CodeSystem/v3-ActCode",
    "class.code" = "AMB"
  ),
  references = c("subject.reference" = "Patient")
)

weights_map <- build_mapping(
  "Observation",
  fields = c(
    id = "id",
    "subject.reference" = "person_id",
    "encounter.reference" = "visit_id",
    effectiveDateTime = "day",
    "valueQuantity.value" = "kg"
  ),
  constants = list(
    status = "final",
    "code.coding[0].system" = "http://loinc.org",
    "code.coding[0].code" = "29463-7",
    "code.text" = "Body weight",
    "valueQuantity.unit" = "kg",
    "valueQuantity.system" = "http://unitsofmeasure.org",
    "valueQuantity.code" = "kg"
  ),
  references = c("subject.reference" = "Patient",
                 "encounter.reference" = "Encounter")
)
```

`references` says which type each link points to. With that, `demo-p1` becomes
`Patient/demo-p1`.

### Step 4. Join each table to its mapping

```r
sources <- list(
  people  = build_source(people, people_map),
  visits  = build_source(visits, visits_map),
  weights = build_source(weights, weights_map)
)
names(sources)
```

```text
[1] "people"  "visits"  "weights"
```

### Step 5. Build the graph and find the error

```r
graph <- build_graph(sources)
```

```text
Error: Graph has 1 unresolved or unsupported literal reference(s).
```

The message does not include identifiers, so that they do not end up in a log. The
detail is inside the error:

```r
failure <- tryCatch(build_graph(sources), error = function(e) e)
failure$references
```

```text
               source              path          target resolution
7 Observation/demo-o3 subject.reference Patient/demo-p9    missing
              context resolved_key
7 Observation/demo-o3         <NA>
```

The weight `demo-o3` points to a person who is missing.

### Step 6. Fix it and repeat

The right thing is to find out why that person is missing. For this example, the
row is set aside:

```r
sources$weights <- build_source(weights[weights$person_id %in% people$id, ], weights_map)
graph <- build_graph(sources)
graph
```

```text
<fhirbuild_graph> 6 resource(s); 6 literal reference(s); policy: closed
```

### Step 7. Review the manifest

```r
manifest <- build_manifest(graph)
manifest$resources
manifest$references[, c("source", "path", "target", "resolution")]
```

```text
                  key  source  level
1     Patient/demo-p1  people legacy
2     Patient/demo-p2  people legacy
3   Encounter/demo-e1  visits legacy
4   Encounter/demo-e2  visits legacy
5 Observation/demo-o1 weights legacy
6 Observation/demo-o2 weights legacy
               source                path            target resolution
1   Encounter/demo-e1   subject.reference   Patient/demo-p1      local
2   Encounter/demo-e2   subject.reference   Patient/demo-p2      local
3 Observation/demo-o1   subject.reference   Patient/demo-p1      local
4 Observation/demo-o1 encounter.reference Encounter/demo-e1      local
5 Observation/demo-o2   subject.reference   Patient/demo-p2      local
6 Observation/demo-o2 encounter.reference Encounter/demo-e2      local
```

Compare the number of records with the number of rows in your tables. The order is
that of the sources and, within each one, that of its rows.

### Step 8. Save the file

```r
folder <- tempfile("output-")
dir.create(folder)
file <- file.path(folder, "office.ndjson")

build_write(graph, file)
lines <- readLines(file, encoding = "UTF-8")
length(lines)
cat(lines[c(1, 5)], sep = "\n")
```

```text
[1] 6
{"resourceType":"Patient","id":"demo-p1","name":[{"family":"Paredes","given":["Ana"]}],"gender":"female","birthDate":"1988-04-12"}
{"resourceType":"Observation","id":"demo-o1","subject":{"reference":"Patient/demo-p1"},"encounter":{"reference":"Encounter/demo-e1"},"effectiveDateTime":"2026-03-02","valueQuantity":{"value":61.50,"unit":"kg","system":"http://unitsofmeasure.org","code":"kg"},"status":"final","code":{"coding":[{"system":"http://loinc.org","code":"29463-7"}],"text":"Body weight"}}
```

There is one line per record. `build_write()` does not replace a file that already
exists:

```r
build_write(graph, file)
```

```text
Error: Output exists; set overwrite = TRUE only to replace it.
```

If you really want to replace it, use `overwrite = TRUE`.

### Step 9. If you are asked for a Bundle

```r
bundle_file <- file.path(folder, "office.json")
build_write(graph, bundle_file, format = "collection",
            base_url = "https://example.invalid/fhir")

parsed <- jsonlite::fromJSON(bundle_file, simplifyVector = FALSE)
parsed$type
length(parsed$entry)
parsed$entry[[5]]$fullUrl
```

```text
[1] "collection"
[1] 6
[1] "https://example.invalid/fhir/Observation/demo-o1"
```

### Step 10. Preview a transaction

A `transaction` Bundle adds to each record the instruction that a server would
receive:

```r
preview <- build_bundle_json(graph, "transaction",
                             base_url = "https://example.invalid/fhir")
str(jsonlite::fromJSON(preview, simplifyVector = FALSE)$entry[[1]]$request)
```

```text
List of 2
 $ method: chr "PUT"
 $ url   : chr "Patient/demo-p1"
```

> **Careful:** this is only a preview. `PUT` creates the record or **replaces** the
> one that already has that id. This package does not send it. Before you do so
> with another tool, check the target server, its permissions and its profiles.

## How to write a mapping

### Field paths

| You want | Write | Example |
|---|---|---|
| A simple field | its name | `birthDate` |
| A field inside another | a dot | `period.start` |
| A field that repeats | an index that starts at 0 | `name[0].family` |
| A field with several possible types (`value[x]`) | the name with the type at the end | `valueQuantity.value`, `effectiveDateTime` |
| All the values of a list column | `[]` at the end | `name[0].given[]` |
| A link | ends in `.reference` | `subject.reference` |

Repeating fields always need an index or `[]`; single fields do not accept them.
`id` is required in every mapping.

Example with a list column:

```r
several <- data.frame(id = "demo-p3")
several$names <- I(list(c("Ana", "Lucía")))
g <- build_graph(list(p = build_source(
  several,
  build_mapping("Patient", fields = c(id = "id", "name[0].given[]" = "names"))
)))
cat(build_bundle_json(g, base_url = "https://example.invalid/fhir"))
```

```text
{"resourceType":"Bundle","type":"collection","entry":[{"fullUrl":"https://example.invalid/fhir/Patient/demo-p3","resource":{"resourceType":"Patient","id":"demo-p3","name":[{"given":["Ana","Lucía"]}]}}]}
```

### Columns, constants and links

- `fields`: the value changes in each row and comes from a column.
- `constants`: the value is the same in every row.
- `references`: for a `.reference` field, it gives the target type. The column holds
  only the id (`demo-p1`). Without `references`, the column must hold the full
  reference (`Patient/demo-p1`).

### What happens with each kind of data

| In R | In FHIR |
|---|---|
| `NA` or empty text | The field is left out in that row |
| `Date` | Date `YYYY-MM-DD` |
| `POSIXct` | Date and time in UTC, ending in `Z` |
| Text `"72.00"` in a decimal field | `72.00`, as it is |
| Number `72.00` in a decimal field | `72`: R does not keep trailing zeros |
| `factor` | Its text |
| `TRUE` or `FALSE` in a boolean field | `true` or `false`. Neither `"yes"` nor `1` is valid |

> **An empty reference is not an error.** If the patient column has `NA`, the record
> is built without that link and the graph accepts it. Count the `NA` values in your
> link columns before you build.

```r
no_link <- weights[1, ]
no_link$person_id <- NA
g <- build_graph(list(people = sources$people, visits = sources$visits,
                      weights = build_source(no_link, weights_map)))
build_manifest(g)$references[, c("source", "path", "resolution")]
```

```text
               source                path resolution
1   Encounter/demo-e1   subject.reference      local
2   Encounter/demo-e2   subject.reference      local
3 Observation/demo-o1 encounter.reference      local
```

The `subject.reference` link of `demo-o1` is missing and there was no warning.

### Supported resource types

They depend on the version of `fhirviews` that you have:

| fhirviews version | Types you can build |
|---|---|
| 0.5.1 (CRAN) and 0.6.0 | `Patient`, `Observation`, `Encounter`, `Condition`, `Immunization`, `Specimen`, `DiagnosticReport` |
| 0.6.0.9000 (development) | The 143 in its catalog `fhirviews::fhir_mapping_resources()`. Only 19 have the `verified` level; the rest are `general` |

Required fields of the seven common types, besides `id`:

| Type | Required fields |
|---|---|
| `Patient` | none |
| `Specimen` | none |
| `Observation` | `status`, `code` |
| `DiagnosticReport` | `status`, `code` |
| `Encounter` | `status`, `class` |
| `Condition` | `subject` |
| `Immunization` | `status`, `vaccineCode`, `patient` and a date: `occurrenceDateTime` or `occurrenceString` |

These are the FHIR R4 minimums. A national profile usually asks for more.

## Function reference

The package exports 24 functions. The seven main ones are in this table. The other
17 are in [Functions added in 0.2.0](#functions-added-in-020).

| Function | What it is for | What it returns |
|---|---|---|
| [`build_mapping()`](#build_mapping) | Declare which column goes to which field | A mapping |
| [`build_source()`](#build_source) | Join a table to its mapping | A source |
| [`build_graph()`](#build_graph) | Build the records and check the links | A graph |
| [`build_manifest()`](#build_manifest) | See the records and the links | List with two tables |
| [`build_resources()`](#build_resources) | Take out the records to use them with `fhirviews` | `fhirviews` collection |
| [`build_bundle_json()`](#build_bundle_json) | Get a Bundle as text | JSON text |
| [`build_write()`](#build_write) | Save a file | The path, without printing it |

### `build_mapping()`

| Argument | Accepts | Default |
|---|---|---|
| `resource` | A supported resource type, such as `"Patient"` | Required |
| `fields` | Named character vector: `c(FHIR_field = "column")` | `character()` |
| `constants` | Named list: `list(FHIR_field = value)`. It must be `list()`, not `c()` | `list()` |
| `references` | Named vector: `c("subject.reference" = "Patient")` | `character()` |

It returns a `fhirbuild_mapping` object. At that moment it checks that the fields
exist in R4, that they are not repeated and that the type of the link is allowed.
It does not look at your data.

```r
map <- build_mapping("Patient", fields = c(id = "code"))
class(map)
map$resource
```

```text
[1] "fhirbuild_mapping"
[1] "Patient"
```

### `build_source()`

| Argument | Accepts | Default |
|---|---|---|
| `data` | A `data.frame` with one row per record and no repeated column names | Required |
| `mapping` | The result of `build_mapping()` | Required |

It returns a `fhirbuild_source` object. It only checks that the columns are there;
the values are checked in `build_graph()`. It keeps the whole table, including the
columns you do not use.

```r
source_one <- build_source(data.frame(code = "demo-p1", note = "not used"), map)
names(source_one$data)
```

```text
[1] "code" "note"
```

### `build_graph()`

| Argument | Accepts | Default |
|---|---|---|
| `sources` | **Named** list of results of `build_source()` | Required |
| `reference_policy` | `"closed"` or `"allow_external"` | `"closed"` |

It returns a `fhirbuild_graph` object. Treat it as read-only: if you change the
data, build it again.

What it checks:

1. each record has the basic structure that `fhirviews` reviews;
2. no `Type/id` key is repeated, not even across tables;
3. each written link leads somewhere, according to the policy;
4. if the link includes `type`, it matches the target.

| Situation of the link | `resolution` | `"closed"` | `"allow_external"` |
|---|---|---|---|
| Points to a record in the graph | `local` | passes | passes |
| `#id` of a record contained in the same one | `contained` | passes | passes |
| `#` from a contained record to the one that contains it | `container` | passes | passes |
| `Type/id` that is not in the graph | `missing` | error | passes and is noted |
| `http://` or `https://` address | `external` | error | passes and is noted |
| `Type/id/_history/2`, and the record has that `meta.versionId` | `history_local` | passes | passes |
| `Type/id/_history/2`, and that version is not in the graph | `history_missing` | error | passes and is noted |
| `urn:uuid:`, `urn:oid:` or another form | does not appear | error | error |

Links to a version need `fhirviews` 0.6.0.9000 or later. With an earlier version
they give an error.

Use `"allow_external"` only if you know that those records are already somewhere
else:

```r
open_graph <- build_graph(
  list(weights = build_source(weights[1, ], weights_map)),
  reference_policy = "allow_external"
)
open_graph
build_manifest(open_graph)$references[, c("path", "target", "resolution")]
```

```text
<fhirbuild_graph> 1 resource(s); 2 literal reference(s); policy: allow_external
                 path            target resolution
1   subject.reference   Patient/demo-p1    missing
2 encounter.reference Encounter/demo-e1    missing
```

A full address is always noted as `external`, even if it matches the `base_url` you
use later.

Some fields called `reference` are addresses and not links to records, such as
`Immunization.education.reference`. They are kept in the JSON and do not appear in
the manifest. The [R4 rules](https://hl7.org/fhir/R4/references.html) distinguish
the two cases.

Contained records need a version of `fhirviews` that builds them (0.6.0.9000 does;
0.5.1 and 0.6.0 do not).

### `build_manifest()`

| Argument | Accepts | Default |
|---|---|---|
| `graph` | The result of `build_graph()` | Required |

It returns a list with two `data.frame` objects:

- `resources`: `key` (key of the record), `source` (name of your source) and `level`
  (how much `fhirviews` has tested that type);
- `references`: `source` (record of origin), `path` (field), `target`, `resolution`,
  `context` (the record that holds the link, which may be a contained one) and
  `resolved_key` (the record it leads to, or `NA`).

```r
table(build_manifest(graph)$resources$source)
```

```text

 people  visits weights
      2       2       2
```

### `build_resources()`

| Argument | Accepts | Default |
|---|---|---|
| `graph` | The result of `build_graph()` | Required |

It returns the records as a `fhirviews` collection, to use with its functions.

```r
records <- build_resources(graph)
length(records)
records[[1]]$name[[1]]$family
```

```text
[1] 6
[1] "Paredes"
```

### `build_bundle_json()`

| Argument | Accepts | Default |
|---|---|---|
| `graph` | The result of `build_graph()` | Required |
| `type` | `"collection"` (group) or `"transaction"` (preview with `PUT`) | `"collection"` |
| `base_url` | `http(s)` address used to form each `fullUrl`. Required if there is any record | `NULL` |

It returns a single JSON text. `base_url` cannot carry a user and password, `?`,
`#`, `_history`, or `.` or `..` parts. The port, if you give one, goes from 1 to
65535. The trailing slash is not needed and is removed. For tests, use an
`.invalid` domain, which is reserved and does not exist.

An empty graph gives an empty `collection` Bundle, and an error if you ask for
`transaction`:

```r
build_bundle_json(build_graph(list()))
```

```text
[1] "{\"resourceType\":\"Bundle\",\"type\":\"collection\"}"
```

### `build_write()`

| Argument | Accepts | Default |
|---|---|---|
| `graph` | The result of `build_graph()` | Required |
| `path` | Path of a file in a folder that already exists | Required |
| `format` | `"ndjson"`, `"collection"` or `"transaction"` | `"ndjson"` |
| `overwrite` | `TRUE` to replace a file | `FALSE` |
| `base_url` | As in `build_bundle_json()`. Not needed with NDJSON | `NULL` |

It returns the path invisibly. It prepares all the content before writing. On Linux
and macOS, the file is left with permissions only for your user (`600`).

```r
other <- build_write(graph, file.path(folder, "copy.ndjson"))
basename(other)
```

```text
[1] "copy.ndjson"
```

### Functions added in 0.2.0

The 17 new functions are in three groups. The first one helps you write mappings.
The other two are **experimental and only accept fictitious data**: most require an
id that starts with `DEMO-`.

#### Help for writing mappings

| Function | What it gives you |
|---|---|
| `build_capabilities()` | The types you can build and how much they have been tested |
| `build_fields(resource, depth, required)` | The fields of a type |
| `build_codes(resource, field)` | The codes a field accepts |
| `build_check(data, mapping)` | The rows with errors, all at once |

The last three need `fhirviews` 0.6.0.9000 or later. With an earlier version they
stop with an error. `build_capabilities()` works with all of them:

```r
table(build_capabilities()$level)
```

```text

legacy
     7
```

`legacy` is what `fhirviews` 0.5.1 and 0.6.0 give. Later versions say `verified` or
`general`. It is the level of testing of the constructor, not of your data.

#### Official models (experimental)

They need an official HL7 package that you download yourself. The package never
downloads it, and stops if the files are not the exact official ones.

| Function | What it does |
|---|---|
| `build_core_model(directory, version)` | Opens an unpacked official package. Needs `fhircore` 0.1.0 |
| `build_core_observed(version)` | Lists the types of an edition. Needs `fhircore` 0.1.0 |
| `build_core_catalog(model)` | Lists the types of the open model |
| `build_core_elements(model, resource)` | Gives the fields of a type |
| `build_structural(model, resource)` | Checks the structure of a small fictitious record |
| `build_parameters(model, parameters)` | Prepares a fictitious R4 `Parameters` |
| `build_model_schema(version, model_archive)` | Reads the fields from the `.tgz` file, R4 or R5 |
| `build_schema_fields(schema, resource)` | Gives the fields of a type from that reading |
| `build_versioned(resource, fields, version, model_archive)` | Builds a small fictitious `Patient` or `Observation`, R4 or R5 |

`build_core_model()` accepts editions from DSTU2 to R6:

```r
folder <- path.expand("~/.fhir/packages/hl7.fhir.r4.core#4.0.1/package")
model <- build_core_model(folder, "4.0.1")
fields <- build_core_elements(model, "Observation")$elements
fields[fields$path %in% c("Observation.status", "Observation.value[x]"),
       c("path", "min", "max")]
```

```text
                   path min max
13   Observation.status   1   1
22 Observation.value[x]   0   1
```

```r
trial <- build_structural(model, list(
  resourceType = "Observation", id = "DEMO-1", status = "final",
  code = list(text = "Demo"), valueInteger = 61L
))
trial$accepted
trial$diagnostics[, c("path", "check", "status")]
```

```text
[1] TRUE
                path                check        status
1 Observation.status   explicit_code_gate       checked
2   Observation.code datatype_constraints not_evaluated
3        Observation  FHIRPath_invariants not_evaluated
4        Observation          terminology not_evaluated
5        Observation             profiles not_evaluated
```

The `not_evaluated` rows say what was **not** checked. `accepted` does not mean that
the record is valid FHIR.

#### Other formats (experimental)

They accept only a very small, fictitious subset of each format. They are not
general converters.

| Function | What it does |
|---|---|
| `build_hl7v2(message, runner)` | Turns a fictitious HL7 v2.5.1 admission into R4. Needs a Rust program that you compile from `rust/er7`; not on Windows |
| `build_v3_patient_add(document)` | Turns a fictitious HL7 v3 patient registration into a `Patient` |
| `build_cda_archive(document)` | Stores a fictitious CDA document whole, without interpreting it |
| `inspect_dstu1_patient(payload, profile, synthetic_id)` | Reviews a few fields of a DSTU1 patient |

The v3 and CDA functions need `xml2` and `digest`; the others, `digest`. Each one
returns what it did not translate. Their help pages, such as `?build_hl7v2`, give
the exact limits.

## How it fits with the other packages

```mermaid
flowchart LR
  A["Your tables"] --> C["build_source"]
  B["build_mapping"] --> C
  C --> D["build_graph<br/>builds with fhirviews"]
  D --> E{"Unique ids and<br/>correct links?"}
  E -->|no| F["Error with the detail"]
  E -->|yes| G["build_manifest"]
  E -->|yes| H["build_write<br/>NDJSON or Bundle"]
  H -.-> I["Validate and deliver<br/>(outside the package)"]
```

It is one of the seven independent packages of the same family:

| Package | What it is for |
|---|---|
| **fhirbuild** | Build linked R4 resources from several tables |
| [fhirviews](https://github.com/f-slg/fhirviews) | FHIR client, tables with SQL on FHIR and construction engine. It is the only one that `fhirbuild` needs |
| [fhircore](https://github.com/f-slg/fhircore) | Versions, identity, references, fingerprints and reports of changes |
| [fhiretl](https://github.com/f-slg/fhiretl) | Load NDJSON into SQLite in a repeatable way |
| [fhirsafe](https://github.com/f-slg/fhirsafe) | Pseudonymize R4 resources and measure re-identification risk |
| [fhircdm](https://github.com/f-slg/fhircdm) | Experimental previews from FHIR to common data models, such as OMOP |
| [fhirstack](https://github.com/f-slg/fhirstack) | Check which packages of the family you have and whether they are compatible |

A `fhirviews` view turns FHIR into tables and may leave data out. That is why it
cannot be "turned around" automatically: `fhirbuild` asks you for a separate
mapping for the opposite direction.

## Input and output formats

**Input.** Any `data.frame` with one row per record. If your data are in a CSV, read
every column as text so that you do not lose zeros:

```r
csv <- "id,person_id,kg\ndemo-o1,demo-p1,72.00"
read_rows <- read.csv(text = csv, colClasses = "character")
str(read_rows)
```

```text
'data.frame':	1 obs. of  3 variables:
 $ id       : chr "demo-o1"
 $ person_id: chr "demo-p1"
 $ kg       : chr "72.00"
```

**NDJSON output.** One record per line. This is the first line of the walkthrough:

```json
{"resourceType":"Patient","id":"demo-p1","name":[{"family":"Paredes","given":["Ana"]}],"gender":"female","birthDate":"1988-04-12"}
```

**Bundle output.** A single JSON. Each element of `entry` has `fullUrl` and
`resource`; in `transaction`, also `request`. There is a complete example in
[First steps](#first-steps).

## Common errors

Errors from `fhirbuild` itself:

| Message | Cause | Solution |
|---|---|---|
| `Resource type is not supported by the installed fhirviews.` | The type is misspelled or your `fhirviews` does not build it. `Bundle` is not valid either | See the [supported types](#supported-resource-types) |
| `fields must be uniquely named source-column strings.` | `fields` has no names or repeats one | Write `c(field = "column")` |
| `constants or references are not valid named mappings.` | You used `c()` in `constants` instead of `list()` | Change it to `list()` |
| `Source is missing mapped columns: id` | The table does not have that column | Compare with `names(your_table)` |
| `data must be a data.frame with unique, non-empty column names.` | It is not a `data.frame` or there are repeated columns | Convert it with `as.data.frame()` and rename |
| `mapping must be created by build_mapping().` | You passed something else as the mapping | Use `build_mapping()` |
| `sources must be a uniquely named list of build_source() objects.` | The list or its names are missing | `build_graph(list(people = source))` |
| `Duplicate resource identities: 1.` | The same `Type/id` key is in two tables | Capture the error and look at `error$keys` |
| `Graph has 1 unresolved or unsupported literal reference(s).` | A link points to a missing record or has an unsupported form | Capture the error and look at `error$references` |
| `A non-empty Bundle needs an explicit unversioned HTTP(S) base_url.` | `base_url` is missing or carries `?`, `#`, a user or an invalid port | Use something like `"https://example.invalid/fhir"` |
| `Bundle identities cannot contain dot path segments.` | An id is `.` or `..`, or the address has those parts | Change the id or the address |
| `Cannot create an empty transaction preview.` | The graph has no records | Check whether your tables are empty |
| `Output exists; set overwrite = TRUE only to replace it.` | The file already exists | Use another name or `overwrite = TRUE` |
| `Output must be a file in an existing directory.` | The folder does not exist or the path is a folder | Create it with `dir.create()` |
| `graph must be created by build_graph().` | You passed something else as the graph | Use the result of `build_graph()` |
| `Installed fhirviews lacks fhir_mapping_fields()` | Your `fhirviews` does not have that help | Use 0.6.0.9000 or later |

Others come from `fhirviews`. Many give the row and the field ("Target"). Version
0.5.1, the one on CRAN, always gives them in Spanish; later versions give them in
English unless your R is in Spanish. The table shows both:

| Message in English | Message in Spanish | Cause | Solution |
|---|---|---|---|
| `The mapping must include id and must not repeat targets.` | `El mapeo debe incluir id y no repetir destinos.` | `id` is missing, or the same field is in `fields` and in `constants` | Add `id` and leave each field only once |
| `The target does not exist in FHIR R4.` | `El destino no existe en FHIR R4.` | The field name is misspelled | Look it up in the [list of R4 resources](https://hl7.org/fhir/R4/resourcelist.html) |
| `Repeating fields require [index] or []` | `Los campos repetidos requieren [indice] o []` | You wrote `name.family` | Write `name[0].family` |
| `A required field is missing or there are incompatible choice types.` | `Falta un campo obligatorio o hay tipos de eleccion incompatibles.` | For example, `code` is missing in `Observation` | Add it to `fields` or `constants` |
| `Each row must produce a unique, non-empty id.` | `Cada fila debe producir un id no vacio y unico.` | There are empty or repeated ids in the table | `table$id[duplicated(table$id)]` |
| `Invalid FHIR identifier.` | `Identificador FHIR no valido.` | The id has spaces, `_`, accents or more than 64 characters | Use letters, digits, dots and hyphens |
| `Invalid FHIR date or time.` | `Fecha u hora FHIR no valida.` | The date is text such as `31/12/1990` | `as.Date(x, "%d/%m/%Y")` |
| `Expected a finite decimal or its JSON literal.` | `Se esperaba un decimal finito o su literal JSON.` | The number uses a comma: `72,5` | `sub(",", ".", x, fixed = TRUE)` |
| `Reference.type does not match the type of the literal reference.` | `Reference.type no coincide con el tipo de la referencia literal.` | A `.type` constant says one type and the link another | Correct or remove the `.type` constant |
| `Expected a boolean.` | `Se esperaba un booleano.` | There is text in a true or false field | Convert it to `TRUE` or `FALSE` |
| `does not belong to the required ValueSet` | `no pertenece al ValueSet requerido` | The code is not on the closed list, such as `"M"` in `gender` | Translate it first, as in step 2 |

Each error of the package also has a class, to tell them apart in a script:
`fhirbuild_mapping_error`, `fhirbuild_source_error`, `fhirbuild_identity_error`,
`fhirbuild_reference_error`, `fhirbuild_serialization_error` and
`fhirbuild_graph_error`. All of them are also `fhirbuild_error`. Those from
`fhirviews` have the class `fhirviews_error`.

```r
result <- tryCatch(
  build_graph(list(a = sources$people, b = sources$people)),
  fhirbuild_identity_error = function(e) e$keys
)
result
```

```text
[1] "Patient/demo-p1" "Patient/demo-p2"
```

## Frequently asked questions

**Does it send my data to any server?**
No. It only builds objects in memory and writes the files you ask for.

**Is the result valid FHIR?**
It has the basic structure that `fhirviews` reviews: field names, required fields,
data types and some closed lists of codes. It does not check every FHIR rule, nor
profiles or terminologies. Use a separate validator before you deliver.

**Why does it ask for `base_url` if it does not connect?**
Because each record in a Bundle needs a full address that names it. With that
address, `Patient/demo-p1` links are understood within the Bundle.

**NDJSON or Bundle?**
NDJSON for loads of many records and for `fhiretl`. Bundle when you are asked for a
single JSON document.

**Does the order of the tables matter?**
Not for the links: a weight can come before its patient. It does for the output
order.

**Can two records of different types have the same id?**
Yes. `Patient/1` and `Encounter/1` are different keys.

**Does it create the ids for me?**
No. They must come in your data. Do not use national identity or medical record
numbers as the id.

**Does it work with millions of rows?**
This README gives no figures: the package works in memory and builds the records one
by one. Try it with part of your data first.

## Security, privacy and limits

- **Fictitious data only.** This is a development version, not approved for clinical
  or production use.
- **It does not anonymize.** The graph, the manifest and the files contain the ids
  and the data you mapped. Protect them like the original.
- **A source keeps the whole table**, including the columns you do not use. Do not
  save or share it thinking that it only has what you mapped.
- **`fhirbuild` error messages avoid ids**, but the error objects do carry them
  (`error$keys`, `error$references`). Do not publish them.
- **A `transaction` preview can replace records** if someone sends it.
- **Tables are converted to R4 only.** The functions for other editions and formats
  are experimental and only accept fictitious data.
- **It does not resolve** `urn:` references or those that only have `identifier`. The
  first give an error; the second do not appear in the manifest.
- **It does not detect empty references**: the link is simply left out.
- **The check of addresses is partial.** It looks at the form of the server and the
  port, not at whether the address exists.
- **The interface may change** before the first stable version.

Do not publish real records, passwords or private addresses in issues. To report a
security problem, read [SECURITY.md](SECURITY.md).

## Status, versions and evidence

| Version | Where it is | Situation |
|---|---|---|
| **0.2.0** | The code that comes with this README | In preparation. 24 functions |
| 0.1.0.9000 | Earlier commits | Development. Seven functions |

No version has been submitted to CRAN. The 0.2.0 joins the proposal [`5daf912`](https://github.com/f-slg/fhirbuild/tree/5daf912fe55df48e7f20b7c8cda103540d83495c)
with later fixes. The figures and CI runs in [docs/EVIDENCE.md](docs/EVIDENCE.md)
belong to that proposal, without the fixes, and prove nothing about other commits.

The changes in this version are in [NEWS.md](NEWS.md) and the plans in
[ROADMAP.md](ROADMAP.md).

## Development and tests

With the repository cloned, from the folder that contains it:

```sh
R CMD build fhirbuild
R CMD check --no-manual fhirbuild_0.2.0.tar.gz
```

You need `fhirviews`, `jsonlite` and `testthat` (3.0.0 or later). The tests with
official models and with Rust are skipped if you do not supply those files. The repository's
GitHub Actions workflow is configured to run the same check on Linux (current R and
4.1), Windows and macOS.

The tests cover mappings, repeated ids across tables, missing links, empty inputs,
decimals and overwrite protection.

| Folder | Content |
|---|---|
| `R/build.R` | Mappings, sources, graph and link checks |
| `R/bundle.R` | Bundle and file writing |
| `R/capabilities.R` | Help for writing mappings |
| Other files in `R/` | Experimental functions |
| `rust/er7/` | HL7 v2 reader in Rust. Not included in the package |
| `tests/testthat/` | Tests with made-up data |
| `inst/examples/synthetic.R` | A short example that is installed with the package |
| `docs/` | Technical evidence |

To contribute, read [CONTRIBUTING.md](CONTRIBUTING.md). Open an issue with a minimal
fictitious example and what you expected. Add tests to every change.

## How to cite

Give the exact commit, because the number 0.2.0 does not yet identify a single
version:

> Salas Guerrero, R. F. *fhirbuild: Build and Verify Linked FHIR Resources from
> Tabular Data*. R package, version 0.2.0, commit "sha".
> <https://github.com/f-slg/fhirbuild>

## License and trademarks

Original code under the [MIT](LICENSE.md) license. HL7 standards and terminologies
have their own rights.

HL7® and FHIR® are registered trademarks of Health Level Seven International. Their
use does not constitute endorsement by HL7. Permission for the FHIR name is still
pending for a formal release.
