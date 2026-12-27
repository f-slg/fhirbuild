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


## Preparación de versión: código separado de main

La rama principal conserva la base 0.1.0.9000. La versión propuesta **0.2.0**
está preparada y probada como código fuente, no publicada ni enviada a CRAN.
Consulte [fuente exacta 5daf912](https://github.com/f-slg/fhirbuild/tree/5daf912fe55df48e7f20b7c8cda103540d83495c),
[preflight de publicación](https://github.com/f-slg/fhirbuild/blob/5daf912fe55df48e7f20b7c8cda103540d83495c/CRAN-PREFLIGHT.md) y [congelación final de cinco fuentes](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/FINAL-FIVE-SOURCE-FREEZE.md).
Este último contiene pines, SHA-256 y paquete temporal de tarballs; si necesita
conservar bytes exactos, descargue el artefacto antes de que expire.

Las pruebas de fuente 0.2.0 con fhirviews publicado 0.5.1 y fhircore 0.1.0
propuesto incluyeron R release y devel sin errores, advertencias ni notas
([CI 51988157304](https://github.com/f-slg/fhirbuild/actions/runs/51988157304)).
La congelación posterior con fhirviews 0.6.0 y fhircore 0.1.0 verificó instalación
conjunta y pequeños ejemplos sintéticos sin salida de red
([CI 52006642444](https://github.com/f-slg/fhircore/actions/runs/52006642444)).
No equivale a disponibilidad CRAN, aprobación ni comprobaciones remotas incoming.
Faltan requisitos de disponibilidad de dependencias, revisión del mantenedor,
comprobaciones incoming y autorización escrita del nombre FHIR.

Instalación únicamente en biblioteca aislada tras revisar fuentes:

```r
install.packages("remotes")
remotes::install_github("f-slg/fhirviews",
    ref = "364106e780db7719f5d8e84be09b21ceddd60be9", upgrade = "never")
remotes::install_github("f-slg/fhircore",
    ref = "af19c2e66c9910ada47d05b273dc464cea5b518f", upgrade = "never")
remotes::install_github("f-slg/fhirbuild",
    ref = "5daf912fe55df48e7f20b7c8cda103540d83495c", upgrade = "never")
library(fhirbuild)
build_capabilities()
```

Ejemplo de la nueva API (requiere carpeta local de modelos oficiales R4
extraídos, obtenidos y verificados independientemente; no descarga por API):

```r
modelo <- build_core_model(
    "local/r4/package", "4.0.1", candidate_sha = NULL,
    expected_manifest =
      "sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245")
build_core_catalog(modelo)
build_core_elements(modelo, "Observation")
resultado <- build_structural(modelo, list(resourceType = "Patient",
    id = "DEMO-P", active = TRUE, birthDate = "2000-02-29"))
resultado$resource
resultado$diagnostics
parametros <- build_parameters(modelo, list(
    list(name = "demo", valueString = "Ejemplo ficticio"),
    list(name = "count", valueInteger = 2L)))
parametros$json
```

Parameters admite siete primitivas explícitas, una capa de partes anidadas
y un subconjunto de recursos embebidos, no cualquier operación FHIR. El grafo
de la versión propuesta conserva referencias históricas: solo resuelve
localmente un objetivo con meta.versionId exacto; por defecto rechaza indeterminadas.
Las capacidades dependen del motor instalado, no del número de versión solamente.

## Matriz de evidencia de desarrollo (ramas separadas)

- R4: 147 instancias construidas desde mapeos de 143 tipos ordinarios con
  candidato fhirviews PR49; 53 tipos con al menos un grafo cerrado. Bundle,
  Binary y Parameters son rutas especiales. **No disponible automáticamente
  con fhirviews estable 0.5.1/0.6.0**.
- 776/776 subconjuntos estructurales requeridos, 776 campos desconocidos
  rechazados: DSTU2 94, STU3 117, R4 146, R4B 141, R5 158, R6 snapshot 120
  (experimental). 38 verificaciones semánticas R4/R5 de alcance acotado.
  [CI integrado](https://github.com/f-slg/fhirbuild/actions/runs/51995331443).
  No equivale a constructores completos o convertidores universales, ni
  validación de perfiles, terminologías, invariantes o equivalencia clínica.
- Adaptadores de alcance sintético: inspección histórica DSTU1 Patient,
  V3 ITI-44 alta de paciente, CDA R2 archivo opaco en
  DocumentReference/Binary sin traducción clínica. ADT v2.5.1 A01/A04
  R–Rust con Windows/Linux 100 mensajes (75 aceptados, 25 rechazados)
  [CI](https://github.com/f-slg/fhirbuild/actions/runs/52002337836);
  [ORU R01 laboratorio restringido](https://github.com/f-slg/fhirbuild/blob/experiment/native-oru-r4-lab-subset/docs/ORU-R4-LAB-SUBSET-EVIDENCE.md)
  separado, no conversión general a R4/R5/R6. Runner externo de confianza
  con huella aprobada; no binarios Rust en el tarball R propuesto.
- Validación independiente: [replay oficial R4 146 casos](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/OFFICIAL-VALIDATOR-R4-ALL-146.md)
  generó 146 resultados; 59 sin errores/fatales, 87 con errores. HAPI
  aceptó 145/146 en otra ejecución y rechazó Parameters en su operación.
  Un [grafo sintético de vigilancia cerrado](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/OFFICIAL-VALIDATOR-SURVEILLANCE-GRAPH.md) resolvió ocho errores
  de referencia de los recursos sueltos, con cero errores y 12 advertencias
  conservadas; controles negativos de código y referencia confirmados.
  Las pruebas no certifican conformidad global, clínica, privacidad,
  seguridad institucional, producción ni autorización gubernamental.

[fhircore](https://github.com/f-slg/fhircore) centraliza modelos e identidad,
[fhirstack](https://github.com/f-slg/fhirstack) prueba la integración con pines
y [fhircdm](https://github.com/f-slg/fhircdm) es independiente,
orientado a CDM, con OMOP CDM 5.4 como primer adaptador sintético acotado (tres tablas en main); no forma parte de
las cinco fuentes congeladas. No incluir datos reales, identificadores clínicos
ni credenciales en pruebas públicas. Licencia MIT del código original, derechos
de estándares/terminologías independientes; no representa aval oficial de
HL7/OHDSI. Permiso del nombre FHIR pendiente para publicación formal.

Consulte los criterios y las limitaciones de la [hoja de ruta](ROADMAP.md).
No publique registros clínicos reales o credenciales en issues. Licencia MIT.
