# fhirbuild <img src="man/figures/logo.png" align="right" height="120" alt="Logotipo hexagonal de fhirbuild" />

**Construcción de recursos HL7® FHIR® R4 vinculados, a partir de mapeos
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

Los tipos R4 admitidos dependen de la versión instalada de `fhirviews`.
Si esta no ofrece un catálogo, se admiten Patient, Observation, Encounter,
Condition, Immunization, Specimen y DiagnosticReport. Se comprueban las
identidades repetidas entre tablas y las referencias literales relativas.
Se conservan el orden y los decimales cuando se dispone de su representación
original.

Si el constructor admite recursos contenidos, `#id` se resuelve dentro del
recurso que los contiene y `#` permite que un recurso contenido apunte a su
contenedor. El manifiesto registra `contained` y `container`, respectivamente.
Según las [reglas de referencias de R4](https://hl7.org/fhir/R4/references.html),
un enlace a un recurso tiene un tratamiento distinto del de una URI.
Por ejemplo, la dirección del material educativo de una vacuna en
[`Immunization.education.reference`](https://hl7.org/fhir/R4/immunization-definitions.html#Immunization.education.reference)
se conserva en el Bundle sin crear una relación en el grafo.

Se comprueba que el ejemplo maneje exclusivamente datos ficticios.
La política por defecto rechaza referencias sin resolver.
La política explícita `allow_external` deja constancia de referencias
relativas ausentes o HTTP(S) externas sin resolverlas ni acceder a ellas.

Los Bundles no vacíos requieren una raíz RESTful explícita para generar
identidades fullUrl sin versión. La raíz HTTP(S) debe omitir credenciales,
parámetros de consulta, fragmentos y segmentos de historial. El puerto
opcional debe estar entre 1 y 65535. El ejemplo usa un dominio reservado al
que no se accede.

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

### QA reproducible reciente — actualizado 2026-12-27 (UTC)

Estas evidencias pertenecen a ramas aisladas de desarrollo/QA, **no a main ni
al tarball 0.2.0 congelado**. R sigue siendo la interfaz pública; los módulos
nativos son experimentos internos opcionales.

| Experimento | Evidencia exacta y límites |
|---|---|
| Fase 2 de desarrollo integrada | [7e722bcc](https://github.com/f-slg/fhirbuild/tree/7e722bccce608be7ac301051a728b58601576bc0), [CI 52022656023](https://github.com/f-slg/fhirbuild/actions/runs/52022656023), core 429a67d y views 8c5f480 exactos. Contrato de proveedor/modelo, identidad/grafo, adaptadores R4 e informes OperationOutcome sin red. No publicación. |
| HL7 v2.5.1 A01/I → R5 5.0.0 | [API y fixture](https://github.com/f-slg/fhirbuild/blob/bbbfefebb8524e89b0b90cfec64387d22a60fac0/tests/testthat/test-hl7v2-r5-adt.R), [CI 52024789673](https://github.com/f-slg/fhirbuild/actions/runs/52024789673), 46 aserciones R agregadas. Solo admisión hospitalaria ficticia Patient + Encounter, class como CodeableConcept repetible, identidad y huellas. El wire exacto generado (SHA256 `18b36c0307b1b23734a349b0a6d6b8620747c3da025311009e0478ef4af3ce9d`) se comprobó sin reserialización con Validator oficial 7.0.11 y seis paquetes fijados [CI independiente 52025221925](https://github.com/f-slg/fhircore/actions/runs/52025221925): cero errores/fatales, cuatro advertencias conservadas de URI ficticia/narrativa; control de referencia ausente, un error. No conversor general HL7 v2/R4→R5. |
| Rust interno desde R | [Informe de portabilidad](https://github.com/f-slg/fhirbuild/blob/qa/internal-er7-rcall-portability/docs/QA-INTERNAL-ER7-PORTABILITY.md), [CI 52022267886](https://github.com/f-slg/fhirbuild/actions/runs/52022267886), exacto `6ad78f0f4a567eb5414a3137b42e10ef03810fe2`, 3/3 rutas .Call reales: Linux R4.1.3 x86_64, Windows R4.6.2 UCRT GNU Rtools, macOS R4.6.2 ARM64. Cada una 20 ADT (15 aceptados, 5 rechazados), 3 ORU exactos, 10 entradas malformadas, 10 rechazos ABI y controles de origen/GC; mismas huellas portables. Biblioteca temporal estática sin ejecutable externo; no instalada por el paquete. [CI Linux previo 52019488424](https://github.com/f-slg/fhirbuild/actions/runs/52019488424): paridad 100 ADT y 7 ORU, ADT interno 0.312 s, individual 1.178 s, lote 0.305 s en un runner; no equivale a rendimiento global o SLA. |
| CDA R2 XSD normativo antes del archivo | [Informe QA](https://github.com/f-slg/fhirbuild/blob/qa/cda-normative-schema-gate/docs/CDA-XSD-PREARCHIVE-GATE-QA.md), [CI 52024630846](https://github.com/f-slg/fhirbuild/actions/runs/52024630846), exacto `bec604dbfe660faacd9c56b1bf76a76401e04da7`. Seis huellas XSD locales, dos XML sintéticos admitidos con bytes originales, cuatro casos inválidos y controles DTD/PI/schemaLocation rechazados antes del archivo; XSD alterado también rechazado. Wrapper opt-in de QA, no API instalada, no valida firmas, plantillas ni equivalencia clínica. |
| Perfil publicado IPA Patient STU1 1.0.0 R4 | [Perfil oficial](https://hl7.org/fhir/uv/ipa/STU1/StructureDefinition-ipa-patient.html), [informe](https://github.com/f-slg/fhirbuild/blob/qa/official-ipa-profile-outcome/docs/QA-IPA-PROFILE-OUTCOME.md), [CI 52031133781](https://github.com/f-slg/fhirbuild/actions/runs/52031133781), exacto `d858c08dd3facb08946afc0f395615a70816da0b`. Validator oficial 7.0.11, ocho paquetes con huellas, sin salida de red/servidor terminológico. Patient base sin identifier 0E/1W; IPA positivo 0E/3W; IPA sin identifier 1E/2W. La API instalada `build_outcome_report()` vinculó bytes y configuración de perfil, conservó incidencias y puso el negativo en cuarentena; evidencia obsoleta/incompatible rechazada. No ejecuta el validador ni certifica autenticidad externa. IPA aparece declarado en el ejemplo Patient del Vulcan RWD publicado, no equivale a implementación completa IPA/Vulcan. |

#### Ejemplo R5 opt-in (solo fuente experimental)

Requiere biblioteca R aislada, revisión independiente de las dependencias,
modelo oficial R5 extraído y verificado localmente, runner compilado de
confianza con SHA aprobado. No supone descarga automática de modelos ni
ejecución de programas arbitrarios.

```r
remotes::install_github("f-slg/fhirviews",
    ref = "8c5f4805699398f66080965fe4de7cf87510d8de", upgrade = "never")
remotes::install_github("f-slg/fhircore",
    ref = "429a67d2ad7d8d9bf42ba85bcd0937fdb763a607", upgrade = "never")
remotes::install_github("f-slg/fhirbuild",
    ref = "bbbfefebb8524e89b0b90cfec64387d22a60fac0", upgrade = "never")
library(fhirbuild)
modelo <- build_core_model("local/r5/package", "5.0.0",
    candidate_sha = "429a67d2ad7d8d9bf42ba85bcd0937fdb763a607",
    expected_manifest =
      "sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1")
# Solo tras preparar el runner y validar sus bytes:
# resultado <- build_hl7v2_r5_adt(mensaje, modelo, runner, sha_runner_aprobado)
# resultado$bundle_json
# resultado$ledger
```

La [documentación del adaptador R5](https://github.com/f-slg/fhirbuild/blob/experiment/native-adt-r5-admission/docs/EXPERIMENT-ADT-R5-ADMISSION.md)
contiene fixture ficticio, exclusiones y trazabilidad. Su estado
`official_validator = "not_run"` es intencional: el replay independiente del
wire exacto se informa arriba. Los pasos CI de Rust preparan dependencias
verificadas antes de compilar offline; Linux sin salida de red,
Windows/macOS sin afirmación de aislamiento a nivel SO. Antes de incorporar el
módulo se requiere revisar [requisitos CRAN de Rust](https://cran.r-project.org/web/packages/using_rust.html),
derechos, vendoring, toolchain y fuentes. El tarball estable propuesto sigue sin
laboratorio Rust. Consulte los informes y workflows de QA para CDA/IPA; los
modelos, XSD e IG externos se preparan aparte con huellas, no se redistribuyen
como contenido copiado del paquete.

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

HL7® y FHIR® son marcas registradas de Health Level Seven International. Su uso no constituye respaldo de HL7.
