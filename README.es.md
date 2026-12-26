# fhirbuild

**Construcción de recursos HL7 FHIR R4 vinculados, a partir de mapeos
tabulares explícitos; comprobación del grafo y preparación de artefactos
locales de interoperabilidad.**

[English](README.md) · [Hoja de ruta](ROADMAP.md)

> Base en desarrollo (0.1.0.9000). Todavía no publicado en CRAN ni
> certificado para uso clínico. No ejecuta ninguna transacción remota.

## Ecosistema

- **fhirviews**: cliente FHIR, extracción y análisis mediante SQL on FHIR,
  y motor de construcción publicado.
- **fhirbuild**: mapeos entre tablas, recursos vinculados, verificación de
  identidades y referencias y preparación local de Bundles.
- **fhiretl**: orquestación de flujos de datos, lotes y trazabilidad operativa.

No se duplica el motor de fhirviews. Las definiciones de vista son
proyecciones, no transformaciones invertibles: la construcción requiere un
mapeo explícito.

## Inicio rápido (datos ficticios)

```r
install.packages("fhirviews")
install.packages("remotes")
remotes::install_github("f-slg/fhirbuild")
library(fhirbuild)

pacientes <- build_source(
  data.frame(id_persona = "demo-p1"),
  build_mapping("Patient", fields = c(id = "id_persona"))
)

observaciones <- build_source(
  data.frame(id_registro = "demo-o1", id_persona = "demo-p1",
             peso = "72.00"),
  build_mapping("Observation",
    fields = c(id = "id_registro",
      "subject.reference" = "id_persona",
      "valueQuantity.value" = "peso"),
    constants = list(status = "final",
      "code.coding[0].system" = "http://loinc.org",
      "code.coding[0].code" = "29463-7",
      "valueQuantity.unit" = "kg"),
    references = c("subject.reference" = "Patient"))
)

grafo <- build_graph(list(pacientes = pacientes,
                         observaciones = observaciones))
build_manifest(grafo)
build_bundle_json(grafo, base_url = "https://example.invalid/fhir")
build_write(grafo, "demo.ndjson")
```

El conjunto admite siete tipos R4 en esta primera versión: Patient,
Observation, Encounter, Condition, Immunization, Specimen y
DiagnosticReport. Comprueba identidades repetidas entre tablas y las
referencias literales relativas. Conserva el orden y los decimales
serializados cuando se dispone de su representación original.

Se comprueba que el ejemplo maneje exclusivamente datos ficticios.
La política por defecto rechaza referencias sin resolver.
La política explícita `allow_external` deja constancia de referencias
relativas ausentes o HTTP(S) externas sin resolverlas ni acceder a ellas.

Los Bundles no vacíos requieren una raíz RESTful explícita para generar
identidades fullUrl no versionadas; el ejemplo usa un dominio reservado.
No se accede a ese dominio.

El Bundle de tipo `transaction` es una previsualización con solicitudes
PUT, que **podrían reemplazar recursos** si se enviaran a un servidor.
El paquete no los envía ni sustituye la comprobación adicional de los
perfiles clínicos, las terminologías o la autorización del servidor.

Consulte los criterios y las limitaciones de la [hoja de ruta](ROADMAP.md).
No publique registros clínicos reales o credenciales en issues. Licencia MIT.
