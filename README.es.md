# fhirbuild <img src="man/figures/logo.png" align="right" height="120" alt="Logotipo hexagonal de fhirbuild" />

**Convierte varias tablas de R en recursos HL7® FHIR® R4 enlazados entre sí, comprueba que los enlaces cuadran y guarda el resultado en un archivo local.**

[English](README.md) · [Seguridad](SECURITY.md) · [Novedades](NEWS.md) · [Hoja de ruta](ROADMAP.md) · [Evidencia técnica](docs/EVIDENCIA.md)

[![R-CMD-check](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml)
[![Licencia: MIT](https://img.shields.io/badge/licencia-MIT-blue.svg)](LICENSE.md)

> **Estado: 0.2.0 en preparación. No está en CRAN.** Úsala solo con datos ficticios.
> No está certificada para uso clínico, no valida perfiles y **nunca envía nada a un
> servidor**.

## Índice

- [Qué problema resuelve](#qué-problema-resuelve)
- [Conceptos mínimos](#conceptos-mínimos)
- [Instalación](#instalación)
- [Primeros pasos](#primeros-pasos)
- [Recorrido completo](#recorrido-completo)
- [Cómo se escribe un mapeo](#cómo-se-escribe-un-mapeo)
- [Referencia de funciones](#referencia-de-funciones)
- [Cómo encaja con los demás paquetes](#cómo-encaja-con-los-demás-paquetes)
- [Formatos de entrada y salida](#formatos-de-entrada-y-salida)
- [Errores frecuentes](#errores-frecuentes)
- [Preguntas frecuentes](#preguntas-frecuentes)
- [Seguridad, privacidad y límites](#seguridad-privacidad-y-límites)
- [Estado, versiones y evidencia](#estado-versiones-y-evidencia)
- [Desarrollo y pruebas](#desarrollo-y-pruebas)
- [Cómo citar](#cómo-citar)
- [Licencia y marcas](#licencia-y-marcas)

## Qué problema resuelve

Imagina un consultorio que guarda sus datos en tres hojas: personas, atenciones y
pesos. Otro sistema los pide en FHIR. No basta con convertir cada hoja por
separado, porque las fichas se apuntan unas a otras:

- ¿Cada peso apunta a una persona que existe?
- ¿Hay dos personas con el mismo identificador?
- ¿El peso `72.00` sigue siendo `72.00`, o se convirtió en `72`?

`fhirbuild` construye todas las fichas juntas y comprueba esos enlaces antes de
escribir el archivo. Si algo no cuadra, se detiene y te dice qué enlace falla.

**Úsalo cuando:**

- tienes tablas de R (de un CSV, una hoja de cálculo o una consulta SQL) y quieres
  recursos FHIR R4;
- las tablas se relacionan entre sí por identificadores;
- quieres un archivo NDJSON o un Bundle para revisarlo antes de entregarlo.

**No lo uses para:**

- enviar datos a un servidor;
- validar perfiles nacionales, terminologías o reglas clínicas;
- adivinar cómo se corresponden tus columnas con FHIR: el mapeo lo escribes tú;
- construir recursos R5 o R6, o convertir mensajes HL7 v2;
- anonimizar datos.

Si solo tienes una tabla y no hay enlaces que comprobar, quizá te baste con
[fhirviews](https://github.com/f-slg/fhirviews), que es el motor que usa este
paquete.

## Conceptos mínimos

| Término | Qué significa aquí |
|---|---|
| **FHIR R4** | La versión 4.0.1 del estándar de HL7 para intercambiar datos de salud. |
| **Recurso** | Una ficha FHIR en JSON: una persona (`Patient`), una atención (`Encounter`), una medición (`Observation`). |
| **`id`** | El identificador de la ficha. Junto con el tipo forma su clave: `Patient/demo-p1`. |
| **Referencia** | El enlace de una ficha a otra: `"subject": {"reference": "Patient/demo-p1"}`. |
| **Mapeo** | Tus instrucciones: qué columna va a qué campo FHIR. |
| **Fuente** | Una tabla unida a su mapeo. |
| **Grafo** | El conjunto de todas las fichas y sus enlaces, ya comprobado. |
| **Manifiesto** | Dos tablas con las fichas y los enlaces del grafo. |
| **NDJSON** | Un archivo de texto con una ficha JSON por línea. |
| **Bundle** | Un único JSON que agrupa varias fichas. |
| **LOINC** | Catálogo internacional de códigos para mediciones. `29463-7` es el peso corporal. |

## Instalación

### Qué necesitas

| Requisito | Detalle |
|---|---|
| R | 4.1.0 o posterior |
| Paquetes de R | `fhirviews` (0.5.1 o posterior) y `jsonlite` |
| Paquetes opcionales | `fhircore`, `digest` y `xml2`, solo para algunas [funciones experimentales](#funciones-añadidas-en-la-020) |
| Red | Solo para instalar. Las funciones de `fhirbuild` no se conectan a internet. |

`fhirbuild` está escrito solo en R y no se compila. `fhirviews` sí necesita
paquetes con partes compiladas, como `V8`, `curl` y `openssl`:

- **Windows y macOS**: CRAN suele ofrecerlos ya compilados y no tienes que
  instalar nada más.
- **Linux**: si se instalan desde el código fuente, necesitas un compilador y
  bibliotecas del sistema. En Debian y Ubuntu suelen ser `r-base-dev`,
  `libcurl4-openssl-dev`, `libssl-dev` y `libnode-dev`. Si falta alguna, el
  mensaje de instalación te dice cuál.

### Instalar

```r
install.packages(c("fhirviews", "jsonlite", "remotes"))
remotes::install_github("f-slg/fhirbuild", upgrade = "never")
```

`fhirviews` está en CRAN. `fhirbuild` se instala desde GitHub. Varios commits
comparten el número 0.2.0 hasta que se publique: si quieres repetir un trabajo más adelante, añade
`ref = "<sha-del-commit>"`.

### Comprobar la instalación

```r
library(fhirbuild)
packageVersion("fhirbuild")
packageVersion("fhirviews") >= "0.5.1"
```

```text
[1] ‘0.2.0’
[1] TRUE
```

Para la ayuda, escribe `?build_graph`: las funciones principales comparten una
sola página, en inglés. Las experimentales tienen las suyas.

## Primeros pasos

Una persona ficticia con un peso. Copia y pega:

```r
library(fhirbuild)

personas <- build_source(
  data.frame(id_persona = "demo-p1"),
  build_mapping("Patient", fields = c(id = "id_persona"))
)

pesos <- build_source(
  data.frame(id_peso = "demo-o1", id_persona = "demo-p1", kg = "72.00"),
  build_mapping(
    "Observation",
    fields = c(
      id = "id_peso",
      "subject.reference" = "id_persona",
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

grafo <- build_graph(list(personas = personas, pesos = pesos))
grafo
build_manifest(grafo)
```

```text
<fhirbuild_graph> 2 resource(s); 1 literal reference(s); policy: closed
$resources
                  key   source  level
1     Patient/demo-p1 personas legacy
2 Observation/demo-o1    pesos legacy

$references
               source              path          target resolution
1 Observation/demo-o1 subject.reference Patient/demo-p1      local
              context    resolved_key
1 Observation/demo-o1 Patient/demo-p1
```

Qué ves: hay dos fichas y un enlace, y ese enlace es `local`, es decir, apunta a
una ficha que está en el mismo grafo. Ahora mira el JSON:

```r
bundle <- build_bundle_json(grafo, base_url = "https://ejemplo.invalid/fhir")
jsonlite::prettify(bundle, indent = 2)
```

```text
{
  "resourceType": "Bundle",
  "type": "collection",
  "entry": [
    {
      "fullUrl": "https://ejemplo.invalid/fhir/Patient/demo-p1",
      "resource": {
        "resourceType": "Patient",
        "id": "demo-p1"
      }
    },
    {
      "fullUrl": "https://ejemplo.invalid/fhir/Observation/demo-o1",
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

El peso sigue siendo `72.00`. `https://ejemplo.invalid/fhir` es una dirección que
no existe; solo sirve para dar nombre a las fichas y nadie la visita.

## Recorrido completo

Un consultorio ficticio con tres hojas. Vas a construir las fichas, encontrar un
error de datos, corregirlo y guardar el resultado.

### Paso 1. Prepara las tablas

```r
personas <- data.frame(
  id = c("demo-p1", "demo-p2"),
  apellido = c("Paredes", "Salazar"),
  nombre = c("Ana", "Jorge"),
  sexo = c("F", "M"),
  nacimiento = as.Date(c("1988-04-12", "1975-11-30"))
)

atenciones <- data.frame(
  id = c("demo-e1", "demo-e2"),
  id_persona = c("demo-p1", "demo-p2"),
  dia = as.Date(c("2026-03-02", "2026-03-03"))
)

pesos <- data.frame(
  id = c("demo-o1", "demo-o2", "demo-o3"),
  id_persona = c("demo-p1", "demo-p2", "demo-p9"),
  id_atencion = c("demo-e1", "demo-e2", NA),
  dia = as.Date(c("2026-03-02", "2026-03-03", "2026-03-04")),
  kg = c("61.50", "80.00", "75.20")
)
```

Dos detalles:

- Los pesos son **texto**. Así se conservan los ceros finales. Si fueran números,
  `80.00` se escribiría `80`.
- El tercer peso apunta a `demo-p9`, que no está en la lista de personas. Es el
  error que vamos a encontrar.

### Paso 2. Traduce los códigos

FHIR solo acepta `male`, `female`, `other` o `unknown` en `gender`. Tradúcelo tú
antes de mapear:

```r
personas$genero <- c(F = "female", M = "male")[personas$sexo]
personas[, c("id", "sexo", "genero")]
```

```text
       id sexo genero
1 demo-p1    F female
2 demo-p2    M   male
```

### Paso 3. Escribe un mapeo por tabla

A la izquierda va el campo FHIR y a la derecha tu columna.

```r
mapa_personas <- build_mapping(
  "Patient",
  fields = c(
    id = "id",
    "name[0].family" = "apellido",
    "name[0].given[0]" = "nombre",
    gender = "genero",
    birthDate = "nacimiento"
  )
)

mapa_atenciones <- build_mapping(
  "Encounter",
  fields = c(id = "id", "subject.reference" = "id_persona", "period.start" = "dia"),
  constants = list(
    status = "finished",
    "class.system" = "http://terminology.hl7.org/CodeSystem/v3-ActCode",
    "class.code" = "AMB"
  ),
  references = c("subject.reference" = "Patient")
)

mapa_pesos <- build_mapping(
  "Observation",
  fields = c(
    id = "id",
    "subject.reference" = "id_persona",
    "encounter.reference" = "id_atencion",
    effectiveDateTime = "dia",
    "valueQuantity.value" = "kg"
  ),
  constants = list(
    status = "final",
    "code.coding[0].system" = "http://loinc.org",
    "code.coding[0].code" = "29463-7",
    "code.text" = "Peso corporal",
    "valueQuantity.unit" = "kg",
    "valueQuantity.system" = "http://unitsofmeasure.org",
    "valueQuantity.code" = "kg"
  ),
  references = c("subject.reference" = "Patient",
                 "encounter.reference" = "Encounter")
)
```

`references` dice a qué tipo apunta cada enlace. Con eso, `demo-p1` se convierte
en `Patient/demo-p1`.

### Paso 4. Une cada tabla con su mapeo

```r
fuentes <- list(
  personas   = build_source(personas, mapa_personas),
  atenciones = build_source(atenciones, mapa_atenciones),
  pesos      = build_source(pesos, mapa_pesos)
)
names(fuentes)
```

```text
[1] "personas"   "atenciones" "pesos"
```

### Paso 5. Construye el grafo y encuentra el error

```r
grafo <- build_graph(fuentes)
```

```text
Error: Graph has 1 unresolved or unsupported literal reference(s).
```

El mensaje no incluye identificadores, para que no acaben en un registro. El
detalle está dentro del error:

```r
fallo <- tryCatch(build_graph(fuentes), error = function(e) e)
fallo$references
```

```text
               source              path          target resolution
7 Observation/demo-o3 subject.reference Patient/demo-p9    missing
              context resolved_key
7 Observation/demo-o3         <NA>
```

El peso `demo-o3` apunta a una persona que falta.

### Paso 6. Corrige y repite

Lo correcto es averiguar por qué falta esa persona. Para este ejemplo, se aparta
la fila:

```r
fuentes$pesos <- build_source(pesos[pesos$id_persona %in% personas$id, ], mapa_pesos)
grafo <- build_graph(fuentes)
grafo
```

```text
<fhirbuild_graph> 6 resource(s); 6 literal reference(s); policy: closed
```

### Paso 7. Revisa el manifiesto

```r
manifiesto <- build_manifest(grafo)
manifiesto$resources
manifiesto$references[, c("source", "path", "target", "resolution")]
```

```text
                  key     source  level
1     Patient/demo-p1   personas legacy
2     Patient/demo-p2   personas legacy
3   Encounter/demo-e1 atenciones legacy
4   Encounter/demo-e2 atenciones legacy
5 Observation/demo-o1      pesos legacy
6 Observation/demo-o2      pesos legacy
               source                path            target resolution
1   Encounter/demo-e1   subject.reference   Patient/demo-p1      local
2   Encounter/demo-e2   subject.reference   Patient/demo-p2      local
3 Observation/demo-o1   subject.reference   Patient/demo-p1      local
4 Observation/demo-o1 encounter.reference Encounter/demo-e1      local
5 Observation/demo-o2   subject.reference   Patient/demo-p2      local
6 Observation/demo-o2 encounter.reference Encounter/demo-e2      local
```

Compara el número de fichas con el número de filas de tus tablas. El orden es el
de las fuentes y, dentro de cada una, el de sus filas.

### Paso 8. Guarda el archivo

```r
carpeta <- tempfile("salida-")
dir.create(carpeta)
archivo <- file.path(carpeta, "consultorio.ndjson")

build_write(grafo, archivo)
lineas <- readLines(archivo, encoding = "UTF-8")
length(lineas)
cat(lineas[c(1, 5)], sep = "\n")
```

```text
[1] 6
{"resourceType":"Patient","id":"demo-p1","name":[{"family":"Paredes","given":["Ana"]}],"gender":"female","birthDate":"1988-04-12"}
{"resourceType":"Observation","id":"demo-o1","subject":{"reference":"Patient/demo-p1"},"encounter":{"reference":"Encounter/demo-e1"},"effectiveDateTime":"2026-03-02","valueQuantity":{"value":61.50,"unit":"kg","system":"http://unitsofmeasure.org","code":"kg"},"status":"final","code":{"coding":[{"system":"http://loinc.org","code":"29463-7"}],"text":"Peso corporal"}}
```

Hay una línea por ficha. `build_write()` no reemplaza un archivo que ya existe:

```r
build_write(grafo, archivo)
```

```text
Error: Output exists; set overwrite = TRUE only to replace it.
```

Si de verdad quieres reemplazarlo, usa `overwrite = TRUE`.

### Paso 9. Si te piden un Bundle

```r
archivo_bundle <- file.path(carpeta, "consultorio.json")
build_write(grafo, archivo_bundle, format = "collection",
            base_url = "https://ejemplo.invalid/fhir")

leido <- jsonlite::fromJSON(archivo_bundle, simplifyVector = FALSE)
leido$type
length(leido$entry)
leido$entry[[5]]$fullUrl
```

```text
[1] "collection"
[1] 6
[1] "https://ejemplo.invalid/fhir/Observation/demo-o1"
```

### Paso 10. Vista previa de una transacción

Un Bundle `transaction` añade a cada ficha la orden que recibiría un servidor:

```r
previa <- build_bundle_json(grafo, "transaction",
                            base_url = "https://ejemplo.invalid/fhir")
str(jsonlite::fromJSON(previa, simplifyVector = FALSE)$entry[[1]]$request)
```

```text
List of 2
 $ method: chr "PUT"
 $ url   : chr "Patient/demo-p1"
```

> **Cuidado:** es solo una vista previa. `PUT` crea la ficha o **reemplaza** la que
> ya tenga ese id. Este paquete no la envía. Antes de hacerlo con otra
> herramienta, comprueba el servidor de destino, sus permisos y sus perfiles.

## Cómo se escribe un mapeo

### Rutas de los campos

| Quieres | Escribe | Ejemplo |
|---|---|---|
| Un campo simple | su nombre | `birthDate` |
| Un campo dentro de otro | un punto | `period.start` |
| Un campo que se repite | un índice que empieza en 0 | `name[0].family` |
| Un campo con varios tipos posibles (`value[x]`) | el nombre con el tipo al final | `valueQuantity.value`, `effectiveDateTime` |
| Todos los valores de una columna de tipo lista | `[]` al final | `name[0].given[]` |
| Un enlace | termina en `.reference` | `subject.reference` |

Los campos que se repiten necesitan siempre índice o `[]`; los simples no lo
admiten. `id` es obligatorio en todos los mapeos.

Ejemplo con una columna de tipo lista:

```r
varias <- data.frame(id = "demo-p3")
varias$nombres <- I(list(c("Ana", "Lucía")))
g <- build_graph(list(p = build_source(
  varias,
  build_mapping("Patient", fields = c(id = "id", "name[0].given[]" = "nombres"))
)))
cat(build_bundle_json(g, base_url = "https://ejemplo.invalid/fhir"))
```

```text
{"resourceType":"Bundle","type":"collection","entry":[{"fullUrl":"https://ejemplo.invalid/fhir/Patient/demo-p3","resource":{"resourceType":"Patient","id":"demo-p3","name":[{"given":["Ana","Lucía"]}]}}]}
```

### Columnas, constantes y enlaces

- `fields`: el valor cambia en cada fila y viene de una columna.
- `constants`: el valor es igual en todas las filas.
- `references`: para un campo `.reference`, indica el tipo de destino. La columna
  lleva solo el id (`demo-p1`). Sin `references`, la columna debe llevar la
  referencia completa (`Patient/demo-p1`).

### Qué ocurre con cada tipo de dato

| En R | En FHIR |
|---|---|
| `NA` o texto vacío | El campo se omite en esa fila |
| `Date` | Fecha `AAAA-MM-DD` |
| `POSIXct` | Fecha y hora en UTC, terminada en `Z` |
| Texto `"72.00"` en un campo decimal | `72.00`, tal cual |
| Número `72.00` en un campo decimal | `72`: R no guarda los ceros finales |
| `factor` | Su texto |
| `TRUE` o `FALSE` en un campo booleano | `true` o `false`. No valen `"sí"` ni `1` |

> **Una referencia vacía no es un error.** Si la columna del paciente tiene `NA`,
> la ficha se construye sin ese enlace y el grafo la acepta. Cuenta los `NA` de tus
> columnas de enlace antes de construir.

```r
sin_enlace <- pesos[1, ]
sin_enlace$id_persona <- NA
g <- build_graph(list(personas = fuentes$personas, atenciones = fuentes$atenciones,
                      pesos = build_source(sin_enlace, mapa_pesos)))
build_manifest(g)$references[, c("source", "path", "resolution")]
```

```text
               source                path resolution
1   Encounter/demo-e1   subject.reference      local
2   Encounter/demo-e2   subject.reference      local
3 Observation/demo-o1 encounter.reference      local
```

Falta el enlace `subject.reference` de `demo-o1` y no hubo ningún aviso.

### Tipos de recurso admitidos

Dependen de la versión de `fhirviews` que tengas:

| Versión de fhirviews | Tipos que puedes construir |
|---|---|
| 0.5.1 (CRAN) y 0.6.0 | `Patient`, `Observation`, `Encounter`, `Condition`, `Immunization`, `Specimen`, `DiagnosticReport` |
| 0.6.0.9000 (desarrollo) | Los 143 de su catálogo `fhirviews::fhir_mapping_resources()`. Solo 19 tienen el nivel `verified`; el resto, `general` |

Campos obligatorios de los siete tipos comunes, además de `id`:

| Tipo | Campos obligatorios |
|---|---|
| `Patient` | ninguno |
| `Specimen` | ninguno |
| `Observation` | `status`, `code` |
| `DiagnosticReport` | `status`, `code` |
| `Encounter` | `status`, `class` |
| `Condition` | `subject` |
| `Immunization` | `status`, `vaccineCode`, `patient` y una fecha: `occurrenceDateTime` u `occurrenceString` |

Son los mínimos de FHIR R4. Un perfil nacional suele pedir más.

## Referencia de funciones

El paquete exporta 24 funciones. Las siete principales están en esta tabla. Las otras
17 están en [Funciones añadidas en la 0.2.0](#funciones-añadidas-en-la-020).

| Función | Para qué sirve | Qué devuelve |
|---|---|---|
| [`build_mapping()`](#build_mapping) | Declarar qué columna va a qué campo | Un mapeo |
| [`build_source()`](#build_source) | Unir una tabla con su mapeo | Una fuente |
| [`build_graph()`](#build_graph) | Construir las fichas y comprobar los enlaces | Un grafo |
| [`build_manifest()`](#build_manifest) | Ver las fichas y los enlaces | Lista con dos tablas |
| [`build_resources()`](#build_resources) | Sacar las fichas para usarlas con `fhirviews` | Colección de `fhirviews` |
| [`build_bundle_json()`](#build_bundle_json) | Obtener un Bundle como texto | Texto JSON |
| [`build_write()`](#build_write) | Guardar un archivo | La ruta, sin mostrarla |

### `build_mapping()`

| Argumento | Acepta | Por defecto |
|---|---|---|
| `resource` | Un tipo de recurso admitido, como `"Patient"` | Obligatorio |
| `fields` | Vector de texto con nombres: `c(campo_FHIR = "columna")` | `character()` |
| `constants` | Lista con nombres: `list(campo_FHIR = valor)`. Debe ser `list()`, no `c()` | `list()` |
| `references` | Vector con nombres: `c("subject.reference" = "Patient")` | `character()` |

Devuelve un objeto `fhirbuild_mapping`. Comprueba en ese momento que los campos
existen en R4, que no se repiten y que el tipo del enlace está permitido. No mira
tus datos.

```r
mapa <- build_mapping("Patient", fields = c(id = "codigo"))
class(mapa)
mapa$resource
```

```text
[1] "fhirbuild_mapping"
[1] "Patient"
```

### `build_source()`

| Argumento | Acepta | Por defecto |
|---|---|---|
| `data` | Un `data.frame` con una fila por ficha y columnas sin nombres repetidos | Obligatorio |
| `mapping` | El resultado de `build_mapping()` | Obligatorio |

Devuelve un objeto `fhirbuild_source`. Solo comprueba que están las columnas; los
valores se revisan en `build_graph()`. Guarda la tabla completa, también las
columnas que no usas.

```r
fuente <- build_source(data.frame(codigo = "demo-p1", nota = "sin usar"), mapa)
names(fuente$data)
```

```text
[1] "codigo" "nota"
```

### `build_graph()`

| Argumento | Acepta | Por defecto |
|---|---|---|
| `sources` | Lista **con nombres** de resultados de `build_source()` | Obligatorio |
| `reference_policy` | `"closed"` o `"allow_external"` | `"closed"` |

Devuelve un objeto `fhirbuild_graph`. Trátalo como de solo lectura: si cambias
los datos, constrúyelo de nuevo.

Qué comprueba:

1. cada ficha cumple la estructura básica que revisa `fhirviews`;
2. ninguna clave `Tipo/id` se repite, ni siquiera entre tablas;
3. cada enlace escrito lleva a algún sitio, según la política;
4. si el enlace incluye `type`, coincide con el destino.

| Situación del enlace | `resolution` | `"closed"` | `"allow_external"` |
|---|---|---|---|
| Apunta a una ficha del grafo | `local` | pasa | pasa |
| `#id` de una ficha contenida en la misma | `contained` | pasa | pasa |
| `#` desde una ficha contenida hacia la que la contiene | `container` | pasa | pasa |
| `Tipo/id` que no está en el grafo | `missing` | error | pasa y queda anotado |
| Dirección `http://` o `https://` | `external` | error | pasa y queda anotado |
| `Tipo/id/_history/2`, y la ficha tiene ese `meta.versionId` | `history_local` | pasa | pasa |
| `Tipo/id/_history/2`, y esa versión no está en el grafo | `history_missing` | error | pasa y queda anotado |
| `urn:uuid:`, `urn:oid:` u otra forma | no aparece | error | error |

Los enlaces a una versión necesitan `fhirviews` 0.6.0.9000 o posterior. Con una
anterior dan error.

Usa `"allow_external"` solo si sabes que esas fichas ya están en otro sitio:

```r
abierto <- build_graph(
  list(pesos = build_source(pesos[1, ], mapa_pesos)),
  reference_policy = "allow_external"
)
abierto
build_manifest(abierto)$references[, c("path", "target", "resolution")]
```

```text
<fhirbuild_graph> 1 resource(s); 2 literal reference(s); policy: allow_external
                 path            target resolution
1   subject.reference   Patient/demo-p1    missing
2 encounter.reference Encounter/demo-e1    missing
```

Una dirección completa siempre se anota como `external`, aunque coincida con la
`base_url` que uses después.

Algunos campos llamados `reference` son direcciones y no enlaces a fichas, como
`Immunization.education.reference`. Se conservan en el JSON y no aparecen en el
manifiesto. Las [reglas de R4](https://hl7.org/fhir/R4/references.html) distinguen
los dos casos.

Las fichas contenidas necesitan una versión de `fhirviews` que las construya
(la 0.6.0.9000 lo hace; la 0.5.1 y la 0.6.0, no).

### `build_manifest()`

| Argumento | Acepta | Por defecto |
|---|---|---|
| `graph` | El resultado de `build_graph()` | Obligatorio |

Devuelve una lista con dos `data.frame`:

- `resources`: `key` (clave de la ficha), `source` (nombre de tu fuente) y `level`
  (cuánto ha probado `fhirviews` ese tipo);
- `references`: `source` (ficha de origen), `path` (campo), `target` (destino),
  `resolution`, `context` (la ficha que lleva el enlace, que puede ser una contenida)
  y `resolved_key` (la ficha a la que llega, o `NA`).

```r
table(build_manifest(grafo)$resources$source)
```

```text

atenciones   personas      pesos
         2          2          2
```

### `build_resources()`

| Argumento | Acepta | Por defecto |
|---|---|---|
| `graph` | El resultado de `build_graph()` | Obligatorio |

Devuelve las fichas como colección de `fhirviews`, para usarlas con sus funciones.

```r
fichas <- build_resources(grafo)
length(fichas)
fichas[[1]]$name[[1]]$family
```

```text
[1] 6
[1] "Paredes"
```

### `build_bundle_json()`

| Argumento | Acepta | Por defecto |
|---|---|---|
| `graph` | El resultado de `build_graph()` | Obligatorio |
| `type` | `"collection"` (agrupar) o `"transaction"` (vista previa con `PUT`) | `"collection"` |
| `base_url` | Dirección `http(s)` con la que se forman los `fullUrl`. Obligatoria si hay alguna ficha | `NULL` |

Devuelve un único texto JSON. `base_url` no puede llevar usuario y clave, `?`,
`#`, `_history` ni partes `.` o `..`. El puerto, si lo pones, va de 1 a 65535. La
barra final sobra y se quita. Para pruebas usa un dominio `.invalid`, que está
reservado y no existe.

Un grafo vacío da un Bundle `collection` vacío y un error si pides `transaction`:

```r
build_bundle_json(build_graph(list()))
```

```text
[1] "{\"resourceType\":\"Bundle\",\"type\":\"collection\"}"
```

### `build_write()`

| Argumento | Acepta | Por defecto |
|---|---|---|
| `graph` | El resultado de `build_graph()` | Obligatorio |
| `path` | Ruta de un archivo en una carpeta que ya existe | Obligatorio |
| `format` | `"ndjson"`, `"collection"` o `"transaction"` | `"ndjson"` |
| `overwrite` | `TRUE` para reemplazar un archivo | `FALSE` |
| `base_url` | Igual que en `build_bundle_json()`. No hace falta con NDJSON | `NULL` |

Devuelve la ruta de forma invisible. Prepara todo el contenido antes de escribir.
En Linux y macOS, el archivo queda con permisos solo para tu usuario (`600`).

```r
otra <- build_write(grafo, file.path(carpeta, "copia.ndjson"))
basename(otra)
```

```text
[1] "copia.ndjson"
```

### Funciones añadidas en la 0.2.0

Las 17 funciones nuevas forman tres grupos. El primero te ayuda a escribir mapeos.
Los otros dos son **experimentales y solo aceptan datos ficticios**: la mayoría
exige un id que empiece por `DEMO-`.

#### Ayuda para escribir mapeos

| Función | Qué te da |
|---|---|
| `build_capabilities()` | Los tipos que puedes construir y cuánto se han probado |
| `build_fields(resource, depth, required)` | Los campos de un tipo |
| `build_codes(resource, field)` | Los códigos que acepta un campo |
| `build_check(data, mapping)` | Las filas con errores, todas a la vez |

Las tres últimas necesitan `fhirviews` 0.6.0.9000 o posterior. Con una versión
anterior se detienen con un error. `build_capabilities()` funciona con todas:

```r
table(build_capabilities()$level)
```

```text

legacy
     7
```

`legacy` es lo que dan `fhirviews` 0.5.1 y 0.6.0. Las versiones posteriores dicen
`verified` o `general`. Es el nivel de prueba del constructor, no de tus datos.

#### Modelos oficiales (experimental)

Necesitan un paquete oficial de HL7 que descargas tú. El paquete nunca lo descarga,
y se detiene si los archivos no son exactamente los oficiales.

| Función | Qué hace |
|---|---|
| `build_core_model(directory, version)` | Abre un paquete oficial descomprimido. Necesita `fhircore` 0.1.0 |
| `build_core_observed(version)` | Lista los tipos de una edición. Necesita `fhircore` 0.1.0 |
| `build_core_catalog(model)` | Lista los tipos del modelo abierto |
| `build_core_elements(model, resource)` | Da los campos de un tipo |
| `build_structural(model, resource)` | Comprueba la estructura de una ficha ficticia pequeña |
| `build_parameters(model, parameters)` | Prepara un `Parameters` ficticio de R4 |
| `build_model_schema(version, model_archive)` | Lee los campos desde el archivo `.tgz`, R4 o R5 |
| `build_schema_fields(schema, resource)` | Da los campos de un tipo a partir de esa lectura |
| `build_versioned(resource, fields, version, model_archive)` | Construye un `Patient` o una `Observation` ficticios y pequeños, R4 o R5 |

`build_core_model()` acepta ediciones desde DSTU2 hasta R6:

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

Las filas `not_evaluated` dicen lo que **no** se comprobó. `accepted` no significa
que la ficha sea FHIR válido.

#### Otros formatos (experimental)

Solo aceptan una parte muy pequeña y ficticia de cada formato. No son conversores
generales.

| Función | Qué hace |
|---|---|
| `build_hl7v2(message, runner)` | Pasa un ingreso ficticio de HL7 v2.5.1 a R4. Necesita un programa en Rust que compilas desde `rust/er7`; no funciona en Windows |
| `build_v3_patient_add(document)` | Pasa un alta ficticia de paciente de HL7 v3 a un `Patient` |
| `build_cda_archive(document)` | Guarda entero un documento CDA ficticio, sin interpretarlo |
| `inspect_dstu1_patient(payload, profile, synthetic_id)` | Revisa unos pocos campos de un paciente DSTU1 |

Las de v3 y CDA necesitan `xml2` y `digest`; las demás, `digest`. Cada una devuelve
lo que no tradujo. Sus ayudas, como `?build_hl7v2`, dan los límites exactos.

## Cómo encaja con los demás paquetes

```mermaid
flowchart LR
  A["Tus tablas"] --> C["build_source"]
  B["build_mapping"] --> C
  C --> D["build_graph<br/>construye con fhirviews"]
  D --> E{"¿Ids únicos y<br/>enlaces correctos?"}
  E -->|no| F["Error con el detalle"]
  E -->|sí| G["build_manifest"]
  E -->|sí| H["build_write<br/>NDJSON o Bundle"]
  H -.-> I["Validar y entregar<br/>(fuera del paquete)"]
```

Es uno de los siete paquetes independientes de la misma familia:

| Paquete | Para qué sirve |
|---|---|
| **fhirbuild** | Construir recursos R4 enlazados a partir de varias tablas |
| [fhirviews](https://github.com/f-slg/fhirviews) | Cliente FHIR, tablas con SQL on FHIR y motor de construcción. Es el único que `fhirbuild` necesita |
| [fhircore](https://github.com/f-slg/fhircore) | Versiones, identidad, referencias, huellas e informes de cambios |
| [fhiretl](https://github.com/f-slg/fhiretl) | Cargar NDJSON en SQLite de forma repetible |
| [fhirsafe](https://github.com/f-slg/fhirsafe) | Seudonimizar recursos R4 y medir el riesgo de reidentificación |
| [fhircdm](https://github.com/f-slg/fhircdm) | Vistas previas experimentales de FHIR a modelos comunes de datos, como OMOP |
| [fhirstack](https://github.com/f-slg/fhirstack) | Comprobar qué paquetes de la familia tienes y si son compatibles |

Una vista de `fhirviews` convierte FHIR en tablas y puede dejar datos fuera. Por
eso no se puede «dar la vuelta» de forma automática: `fhirbuild` te pide un
mapeo propio para el camino contrario.

## Formatos de entrada y salida

**Entrada.** Cualquier `data.frame` con una fila por ficha. Si tus datos están en
un CSV, léelo con todas las columnas como texto para no perder ceros:

```r
csv <- "id,id_persona,kg\ndemo-o1,demo-p1,72.00"
leidos <- read.csv(text = csv, colClasses = "character")
str(leidos)
```

```text
'data.frame':	1 obs. of  3 variables:
 $ id        : chr "demo-o1"
 $ id_persona: chr "demo-p1"
 $ kg        : chr "72.00"
```

**Salida NDJSON.** Una ficha por línea. Esta es la primera línea del recorrido:

```json
{"resourceType":"Patient","id":"demo-p1","name":[{"family":"Paredes","given":["Ana"]}],"gender":"female","birthDate":"1988-04-12"}
```

**Salida Bundle.** Un único JSON. Cada elemento de `entry` tiene `fullUrl` y
`resource`; en `transaction`, también `request`. Hay un ejemplo completo en
[Primeros pasos](#primeros-pasos).

## Errores frecuentes

Los errores propios de `fhirbuild` están en inglés:

| Mensaje | Causa | Solución |
|---|---|---|
| `Resource type is not supported by the installed fhirviews.` | El tipo está mal escrito o tu `fhirviews` no lo construye. `Bundle` tampoco vale | Mira los [tipos admitidos](#tipos-de-recurso-admitidos) |
| `fields must be uniquely named source-column strings.` | `fields` no tiene nombres o se repite alguno | Escribe `c(campo = "columna")` |
| `constants or references are not valid named mappings.` | Usaste `c()` en `constants` en lugar de `list()` | Cámbialo por `list()` |
| `Source is missing mapped columns: id` | La tabla no tiene esa columna | Compara con `names(tu_tabla)` |
| `data must be a data.frame with unique, non-empty column names.` | No es un `data.frame` o hay columnas repetidas | Conviértelo con `as.data.frame()` y renombra |
| `mapping must be created by build_mapping().` | Pasaste otra cosa como mapeo | Usa `build_mapping()` |
| `sources must be a uniquely named list of build_source() objects.` | Falta la lista o sus nombres | `build_graph(list(personas = fuente))` |
| `Duplicate resource identities: 1.` | La misma clave `Tipo/id` está en dos tablas | Captura el error y mira `error$keys` |
| `Graph has 1 unresolved or unsupported literal reference(s).` | Un enlace apunta a una ficha que falta o tiene una forma no admitida | Captura el error y mira `error$references` |
| `A non-empty Bundle needs an explicit unversioned HTTP(S) base_url.` | Falta `base_url` o lleva `?`, `#`, usuario o un puerto no válido | Usa algo como `"https://ejemplo.invalid/fhir"` |
| `Bundle identities cannot contain dot path segments.` | Un id es `.` o `..`, o la dirección tiene esas partes | Cambia el id o la dirección |
| `Cannot create an empty transaction preview.` | El grafo no tiene fichas | Revisa si tus tablas están vacías |
| `Output exists; set overwrite = TRUE only to replace it.` | El archivo ya existe | Usa otro nombre o `overwrite = TRUE` |
| `Output must be a file in an existing directory.` | La carpeta no existe o la ruta es una carpeta | Créala con `dir.create()` |
| `graph must be created by build_graph().` | Pasaste otra cosa como grafo | Usa el resultado de `build_graph()` |
| `Installed fhirviews lacks fhir_mapping_fields()` | Tu `fhirviews` no tiene esa ayuda | Usa la 0.6.0.9000 o posterior |

Otros vienen de `fhirviews`. Con R en español salen en español (la versión 0.5.1
los da siempre en español; las siguientes, en inglés si tu R no está en español). Muchos dicen la fila y el campo
(«Destino»):

| Mensaje | Causa | Solución |
|---|---|---|
| `El mapeo debe incluir id y no repetir destinos.` | Falta `id`, o el mismo campo está en `fields` y en `constants` | Añade `id` y deja cada campo una sola vez |
| `El destino no existe en FHIR R4.` | El nombre del campo está mal escrito | Búscalo en la [lista de recursos de R4](https://hl7.org/fhir/R4/resourcelist.html) |
| `Los campos repetidos requieren [indice] o []` | Escribiste `name.family` | Escribe `name[0].family` |
| `Falta un campo obligatorio o hay tipos de eleccion incompatibles.` | Falta, por ejemplo, `code` en `Observation` | Añádelo a `fields` o `constants` |
| `Cada fila debe producir un id no vacio y unico.` | Hay ids vacíos o repetidos en la tabla | `tabla$id[duplicated(tabla$id)]` |
| `Identificador FHIR no valido.` | El id tiene espacios, `_`, tildes o más de 64 caracteres | Usa letras, números, punto y guion |
| `Fecha u hora FHIR no valida.` | La fecha es un texto como `31/12/1990` | `as.Date(x, "%d/%m/%Y")` |
| `Se esperaba un decimal finito o su literal JSON.` | El número usa coma: `72,5` | `sub(",", ".", x, fixed = TRUE)` |
| `Reference.type no coincide con el tipo de la referencia literal.` | Una constante `.type` dice un tipo y el enlace otro | Corrige o quita la constante `.type` |
| `Se esperaba un booleano.` | Hay texto en un campo de verdadero o falso | Conviértelo a `TRUE` o `FALSE` |
| `no pertenece al ValueSet requerido` | El código no está en la lista cerrada, como `"M"` en `gender` | Tradúcelo antes, como en el paso 2 |

Cada error propio tiene además una clase, para distinguirlo en un script:
`fhirbuild_mapping_error`, `fhirbuild_source_error`, `fhirbuild_identity_error`,
`fhirbuild_reference_error`, `fhirbuild_serialization_error` y
`fhirbuild_graph_error`. Todas son también `fhirbuild_error`. Los de `fhirviews`
tienen la clase `fhirviews_error`.

```r
resultado <- tryCatch(
  build_graph(list(a = fuentes$personas, b = fuentes$personas)),
  fhirbuild_identity_error = function(e) e$keys
)
resultado
```

```text
[1] "Patient/demo-p1" "Patient/demo-p2"
```

## Preguntas frecuentes

**¿Envía mis datos a algún servidor?**
No. Solo construye objetos en memoria y escribe los archivos que le pides.

**¿El resultado es FHIR válido?**
Cumple la estructura básica que revisa `fhirviews`: nombres de campos, campos
obligatorios, tipos de datos y algunas listas cerradas de códigos. No revisa todas
las reglas de FHIR, los perfiles ni las terminologías. Usa un validador aparte
antes de entregar.

**¿Por qué me pide `base_url` si no se conecta?**
Porque cada ficha de un Bundle necesita una dirección completa que la nombre. Con
esa dirección, los enlaces `Patient/demo-p1` se entienden dentro del Bundle.

**¿NDJSON o Bundle?**
NDJSON para cargas de muchas fichas y para `fhiretl`. Bundle cuando te piden un
solo documento JSON.

**¿Importa el orden de las tablas?**
No para los enlaces: un peso puede ir antes que su paciente. Sí para el orden de
salida.

**¿Dos fichas de distinto tipo pueden tener el mismo id?**
Sí. `Patient/1` y `Encounter/1` son claves distintas.

**¿Crea los ids por mí?**
No. Deben venir en tus datos. No uses números de documento ni de historia clínica
como id.

**¿Funciona con millones de filas?**
Este README no da cifras: el paquete trabaja en memoria y construye las fichas de
una en una. Prueba con una parte de tus datos antes.

## Seguridad, privacidad y límites

- **Solo datos ficticios.** Es una versión de desarrollo, sin aprobación para uso
  clínico ni producción.
- **No anonimiza.** El grafo, el manifiesto y los archivos contienen los ids y los
  datos que mapeaste. Protégelos como el original.
- **Una fuente guarda la tabla entera**, también las columnas que no usas. No la
  guardes ni la compartas pensando que solo lleva lo mapeado.
- **Los mensajes de error de `fhirbuild` evitan los ids**, pero los objetos de error
  sí los llevan (`error$keys`, `error$references`). No los publiques.
- **Una vista previa `transaction` puede reemplazar fichas** si alguien la envía.
- **Las tablas se convierten solo a R4.** Las funciones para otras ediciones y formatos
  son experimentales y solo aceptan datos ficticios.
- **No resuelve** referencias `urn:` ni las que solo llevan `identifier`. Las primeras
  dan error; las segundas no aparecen en el manifiesto.
- **No detecta referencias vacías**: el enlace simplemente se omite.
- **La revisión de direcciones es parcial.** Mira la forma del servidor y el puerto,
  no si la dirección existe.
- **La interfaz puede cambiar** antes de la primera versión estable.

No publiques registros reales, claves ni direcciones privadas en los issues. Para
avisar de un fallo de seguridad, lee [SECURITY.md](SECURITY.md).

## Estado, versiones y evidencia

| Versión | Dónde está | Situación |
|---|---|---|
| **0.2.0** | El código que acompaña a este README | En preparación. 24 funciones |
| 0.1.0.9000 | Commits anteriores | Desarrollo. Siete funciones |

Ninguna versión se ha enviado a CRAN. La 0.2.0 une la propuesta [`5daf912`](https://github.com/f-slg/fhirbuild/tree/5daf912fe55df48e7f20b7c8cda103540d83495c)
con arreglos posteriores. Las cifras y ejecuciones de CI de
[docs/EVIDENCIA.md](docs/EVIDENCIA.md) son de esa propuesta, sin los arreglos, y no
demuestran nada sobre otros commits.

Los cambios de esta versión están en [NEWS.md](NEWS.md) y los planes en
[ROADMAP.md](ROADMAP.md), ambos en inglés.

## Desarrollo y pruebas

Con el repositorio clonado, desde la carpeta que lo contiene:

```sh
R CMD build fhirbuild
R CMD check --no-manual fhirbuild_0.2.0.tar.gz
```

Necesitas `fhirviews`, `jsonlite` y `testthat` (3.0.0 o posterior). Las pruebas con
modelos oficiales y con Rust se saltan si no aportas esos archivos. El flujo de
GitHub Actions del repositorio está configurado para hacer la misma comprobación en
Linux (R actual y 4.1), Windows y macOS.

Las pruebas cubren mapeos, ids repetidos entre tablas, enlaces que faltan, entradas
vacías, decimales y protección contra sobrescritura.

| Carpeta | Contenido |
|---|---|
| `R/build.R` | Mapeos, fuentes, grafo y comprobación de enlaces |
| `R/bundle.R` | Bundle y escritura de archivos |
| `R/capabilities.R` | Ayuda para escribir mapeos |
| Los demás archivos de `R/` | Funciones experimentales |
| `rust/er7/` | Lector de HL7 v2 en Rust. No se incluye en el paquete |
| `tests/testthat/` | Pruebas con datos inventados |
| `inst/examples/synthetic.R` | Un ejemplo corto que se instala con el paquete |
| `docs/` | Evidencia técnica |

Para contribuir, lee [CONTRIBUTING.md](CONTRIBUTING.md). Abre un issue con un
ejemplo mínimo y ficticio, y con lo que esperabas. Añade pruebas a cada cambio.

## Cómo citar

Indica el commit exacto, porque el número 0.2.0 todavía no identifica una versión
única:

> Salas Guerrero, R. F. *fhirbuild: Build and Verify Linked FHIR Resources from
> Tabular Data*. Paquete de R, versión 0.2.0, commit «sha».
> <https://github.com/f-slg/fhirbuild>

## Licencia y marcas

Código original bajo licencia [MIT](LICENSE.md). Los estándares de HL7 y las
terminologías tienen sus propios derechos.

HL7® y FHIR® son marcas registradas de Health Level Seven International. Su uso no
constituye respaldo de HL7. El permiso del nombre FHIR sigue pendiente para una
publicación formal.
