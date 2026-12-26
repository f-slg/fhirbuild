# fhirbuild — resumen en español

**Candidato integrado 0.2.0.9000, sin publicar.** [Documentación detallada y ejemplos ejecutables (inglés)](README.md) · [Evidencia integrada](docs/INTEGRATED-CANDIDATE.md) · [PR #2, borrador](https://github.com/f-slg/fhirbuild/pull/2)

fhirbuild es un paquete R para construcción explícita y local de recursos FHIR, experimentos de interoperabilidad sintéticos y preparación de grafos para análisis. Usa **fhirviews** para construcción tabular R4 y **fhircore** para el catálogo central y elementos de modelos exactos. **fhiretl** consume resultados locales y **fhirstack** verifica compatibilidad del ecosistema. No es un servidor, un convertidor universal ni un validador clínico.

## Cobertura verificada por capa

- R4 tabular: siete tipos en la edición publicada de fhirviews; 143 en el candidato PR49 (19 verificados aguas arriba, 124 generales). No significa que todos los perfiles clínicos estén validados.
- Modelos: 776 pares recurso-versión introspectados entre DSTU2, STU3, R4, R4B, R5 y R6 snapshot. No son 776 constructores.
- Construcción estructural sintética: seis tipos en R4/R5 (Patient, Observation, Encounter, Immunization, Organization, DiagnosticReport); dos tipos con campos más limitados en DSTU2/STU3/R4B/R6 snapshot. R6 es experimental.
- HL7 v2.5.1: ADT A01/A04 sintético mediante ejecutable local Rust con límites y verificación de hashes.
- V3: una interacción sintética ITI-44 Add, sin fusión de identidad o registro real.
- CDA R2: archivo opaco DocumentReference/Binary, sin reconstrucción semántica ni transferencia de firma.
- DSTU1: inspector primitivo Patient con el Profile histórico original fijado por SHA, no constructor moderno.

Los ejemplos del README principal incluyen instalación exacta en biblioteca aislada, grafos R4, construcción por modelo, diferencias entre versiones, ADT nativo, V3 ITI-44, CDA y DSTU1. Las APIs no descargan modelos ni instalan dependencias automáticamente. No incorporar datos de pacientes. Los campos o tipos desconocidos se rechazan; la salida no permisiva no devuelve recursos parciales. Los registros de pérdidas, preservación y diagnósticos no prueban equivalencia clínica.

## Evidencia y limitaciones

[CI integrada](https://github.com/f-slg/fhirbuild/actions/runs/51978471315): 8.451 ejecuciones de aserciones acumuladas en dos carriles (no son 8.451 pruebas únicas); ambos R CMD check con cero errores, advertencias o notas. Rust, ADT, V3, CDA, DSTU1 y modelos reales exactos fueron ejercitados. Las pruebas de metadatos y los benchmarks sintéticos anteriores son evidencia separada. Falta validación independiente de perfiles, terminología, invariantes, resolución real de referencias, gobernanza, seguridad operativa, privacidad y aceptación institucional. No publicar ni desplegar automáticamente.

Autor: Ronald Fabricio Salas Guerrero · [ORCID](https://orcid.org/0000-0001-5077-1522) · código original MIT. FHIR y HL7 son estándares de HL7 International; no implican aval ni certificación.

## Candidato consolidado R4 para preflight (0.2.0 propuesto)

Con el motor candidato exacto de fhirviews PR49 se verificaron los **143 tipos de recursos de filas R4**, usando 147 fixtures mapeados completos; solo 53 tipos tienen al menos un grafo cerrado probado. La versión publicada fhirviews 0.5.1 mantiene su alcance real y no habilita automáticamente los 143. Las referencias históricas `Type/id/_history/version` requieren un campo Reference exacto y versión explícita; sin coincidencia histórica, `allow_external` registra `history_missing` y la política cerrada rechaza. No hay equivalencia automática con un identificador lógico.

El nuevo `build_parameters(model, parameters)` construye exclusivamente una envoltura de operación R4, separada de Bundle y Binary; exige nombre, exactamente un valor permitido/recurso/partes, un nivel de anidación y límites. Maneja 7 opciones primitivas explícitas y un subconjunto de recursos sintéticos comprobados; no ejecuta ni persiste operaciones. El proveedor local compartido usa fhircore 0.1.0 propuesto con verificación de interfaz y huella oficial del modelo; opción SHA explícita para candidato de desarrollo se conserva. Consulte el README inglés y CRAN-PREFLIGHT.md. Las pruebas son estructurales, no clínicas, y no implican publicación ni aprobación institucional.
