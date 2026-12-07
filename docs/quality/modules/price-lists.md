# Registro de calidad — Listas de precios

**Estado:** INVENTARIADO, NO VERIFICADO, NO CERRADO.  
**Rutas propias:** `/admin/price_lists · /admin/price_change_events/:id`
**Código de entrada confirmado/por comprobar al auditar:** `app/controllers/admin/price_lists_controller.rb; app/controllers/admin/price_change_events_controller.rb`
**SHA de aceptación:** PENDIENTE · **Responsable/revisor:** por asignar · **Inicio de registro:** 2026-11-08

> Este documento establece el alcance y las puertas de aceptación; **no certifica que se haya realizado la auditoría**, que los archivos de pruebas existan o que CI esté verde. El registro se completa y versiona durante la auditoría del módulo.

## Alcance propio

Listas, vigencias, asignación/precio por producto, historial y ajustes de precios, reglas, permisos y datos de pantalla.

Revisar únicamente las rutas y acciones declaradas y sus modelos, vistas, permisos, servicios, JS/CSS, locales es/en/ko y pruebas **directamente utilizados**. Inventariar métodos y rutas reales antes de probar; no presumir que cada operación CRUD existe.

## Límite de integración

Catálogo, promociones y ventas: validar el contrato de lectura/actualización de precio; los cálculos propios de ventas se auditan después.

**Regla de propiedad:** si el error está dentro de otro módulo, registrarlo como EXTERNO en su expediente. Aquí se prueba solo la entrada, salida, restricción y retroalimentación del contrato visible; no se reimplementa el módulo vecino.

## Casos obligatorios al auditar

| Dimensión | Criterio de aceptación | Evidencia |
|---|---|---|
| Funcionalidad | Recorridos principales de las rutas propias, casos negativos, acciones no disponibles y retorno tras errores | PENDIENTE |
| Formularios y servidor | Validaciones del modelo, asteriscos rojos en obligatorios, mensajes individuales debajo de cada campo, sin duplicación/HTML5 required como sustituto | PENDIENTE |
| Autorización y datos | Pundit, aislamiento de organización/rol, soft delete y estados de negocio, cuando apliquen | PENDIENTE |
| UX y UI | Delta POS, vacío/carga/error/422, responsive escritorio/móvil, teclado, foco, zoom 200 % y accesibilidad | PENDIENTE |
| Internacionalización | Textos y mensajes es/en/ko, etiquetas traducidas y persistencia de valores ante 422 | PENDIENTE |
| Calidad | Tests focalizados, regresiones, RuboCop, seguridad, I18n y CI global del SHA final | PENDIENTE |

## Registro de hallazgos

No se han trasladado ni inventado hallazgos en esta apertura. **Esto no significa cero errores.** Al auditar, registrar IDs permanentes `PRICE_LISTS-001` en adelante, prioridad P0–P3, clase PROPIO/INTEGRACIÓN/EXTERNO, evidencia (archivo/línea o reproducción), causa raíz, corrección, spec, SHA y estado; conservar los IDs en revisiones posteriores.

| ID | Prioridad | Clase | Evidencia/causa raíz | Prueba | Estado |
|---|---|---|---|---|---|
| — | — | — | Registro inicial; pendiente de auditoría | NO EJECUTADA | PENDIENTE |

## Verificaciones y dictamen

- **RSpec focalizado / completo:** NO EJECUTADO en este registro.
- **RuboCop / seguridad / I18n:** NO EJECUTADO en este registro.
- **Navegador real móvil y escritorio:** NO EJECUTADO en este registro.
- **GitHub Actions / SHA de aceptación:** NO CONFIRMADO.
- **P0/P1 conocidos y resueltos:** NO DETERMINADO.
- **Revisión independiente:** PENDIENTE.
- **Dictamen:** NO CERRADO. Al auditar, agregar comandos, fecha, resultados reales y enlaces de ejecución.

Política: [Estándar modular](../module-quality-standard.md) · [Plantilla ampliada](../module-audit-template.md).

### Desarrollo comercial — 2026-11-22

- Espacio propio en el menú Comercial, permisos independientes, pantallas de búsqueda, creación, consulta y edición, filtros avanzados y selección de productos activos desde un buscador.
- Código autogenerado, estados efectivos, transiciones auditadas, duplicación como borrador, precios por cantidad, lista predeterminada y por segmento, prioridad y resolución sin conversión implícita de moneda.
- Autorización explícita para precios por debajo del costo, historial con motivo y retiro no destructivo de partidas, advertencias de coincidencias y simulador sin mutaciones.
- Evidencia de regresión prevista: `spec/models/commercial_lifecycle_spec.rb`, `spec/services/products/commercial_rules_spec.rb`, `spec/services/products/price_list_retirement_spec.rb`, `spec/services/commercial/overlaps_spec.rb`, `spec/requests/admin/commercial_workflows_spec.rb` y las pruebas de navegador del módulo y simulador. La aceptación sigue pendiente de los resultados del SHA integrado en GitHub Actions.

- Evidencia del SHA `8e87afa`: [Commercial CI](https://github.com/AliRodri1992/sales_point/actions/runs/45089004616), 168 pruebas de dominio/permisos/peticiones/transacciones y 21 de navegador, cero fallos. [Products CI](https://github.com/AliRodri1992/sales_point/actions/runs/45089004750) y migraciones frescas también aprobados. Quedó un hallazgo de complejidad de RuboCop en la autorización comercial, corregido en la revisión siguiente; CI del nuevo SHA y auditoría integral siguen como puertas de aceptación.

### Datos de demostración y paginación

- Doce listas demo de la organización Delta POS, con tres partidas por lista, escalas de cantidad, segmentos y estados efectivos. Códigos deterministas de semillas; la generación automática de las altas normales permanece intacta. Las recargas respetan ediciones y retiros manuales.
- Se conserva el paginador compartido `admin/shared/catalog_pagination` y se añade el contador de registros de la página utilizado en Productos. Las regresiones cubren navegación, filtros y orden; verificación pendiente del SHA publicado.
- [Commercial CI #45091060738](https://github.com/AliRodri1992/sales_point/actions/runs/45091060738), SHA `76f0885`: 172 pruebas funcionales (incluidas las semillas) y 22 de navegador, cero fallos. RuboCop detectó ocho observaciones de formato, corregidas en la siguiente revisión; pendiente CI del SHA de corrección.

### Rediseño integral del módulo — 2026-12-02

- **Rama:** `feature/fixes`. **Pantallas rediseñadas:** directorio de listas, crear, editar y mostrar. Referencia: sistema de diseño Delta Emerald y estándares propios de Rails 8, accesibilidad, UX y pruebas.
- **Directorio:** encabezado propio con iconografía de precios y acción de alta autorizada, tres KPI visuales, filtros comerciales de dos niveles, tabla con jerarquía de datos, estados destacados y tarjetas móviles. La paginación `admin/shared/catalog_pagination`, el ordenamiento `_directory_sort` y las ayudas con Deltín permanecen sin cambios de contrato.
- **Alta/edición:** composición balanceada de datos de la lista y vigencia, matriz de precios a ancho completo y tarjetas por producto; reutiliza `price-list-editor`, `price-list-lookup`, nombres de campos, validaciones de servidor y motivos del historial, manteniendo los permisos de margen.
- **Detalle:** resumen de indicadores, condiciones comerciales, precios por producto, operaciones de estado autorizadas, verificador de coincidencias, simulador y bitácora. Mantiene las guardas de seguridad y consulta histórica.
- **Implementación visual:** `app/assets/stylesheets/components/price_lists_workspace.css` importado de forma aislada; ERB y SVG nativos, estados responsivos, foco visible y respeto a `prefers-reduced-motion`.
- **Pruebas agregadas:** `spec/requests/admin/commercial_catalog_spec.rb` y `spec/features/price_lists_workspace_browser_spec.rb` verifican elementos conservados, render de secciones y composición a 1440/768/390/320 px.
- **Estado:** IMPLEMENTADO. Compilación de CSS, prueba focalizada, RSpec de navegador, CI global y revisión visual manual pendientes de evidencia en SHA final; no cerrar el expediente sin esos resultados.

### Compactación de la tabla de directorio — 2026-12-02

- Se redujo el directorio de ocho a seis columnas: Lista de precios (nombre, código y moneda agrupados), Segmento, Productos, Vigencia, Estado y Acciones. La información completa sigue disponible en la vista de detalle.
- La vigencia conserva año y límites precisos en un resumen de fecha `DD/MM/AAAA`; el atributo `title` y la etiqueta accesible ofrecen el periodo con horario completo mediante `price_list_period`.
- Se mantuvieron el selector de ordenamiento (incluidas sus opciones de código, moneda y fechas), paginación, estados vacíos, ayudas de Deltín, permisos y acciones existentes. La vista móvil usa la misma agrupación de datos.
- Cobertura solicitada: contrato de seis columnas, vigencia entre fechas y abierta, metadatos, paginación, ordenamiento y Deltín en `spec/requests/admin/commercial_catalog_spec.rb`. Verificación RSpec y navegador pendiente de evidencia en el SHA publicado.

### Filtro compartido de monedas — 2026-12-02
Se usa CurrencyFilterOptions en lugar del conjunto de todas las claves de precisión; incluye monedas activas e históricas de la organización, con código, nombre y símbolo SVG. No cambia la selección de moneda de formularios. Estado IMPLEMENTADO, NO CERRADO: CI y navegador pendientes.

### Paridad de filtros con Promociones — 2026-12-02

- **Hallazgo de diseño P2:** el directorio utilizaba un formulario de búsqueda de tres columnas y un acordeón inferior distintos de Promociones.
- **Implementación:** el filtro ahora comparte `promotion-directory-filters`, `promotion-filter-grid`, `promotion-directory-advanced`, `promotion-advanced-fields`, campos y chips de Promociones. Se eliminan las reglas de disposición propias que producían la divergencia.
- Se conservan la búsqueda de productos, estado, moneda, segmento, vigencia, filtros activos, ayudas con Deltín, permisos, ordenamiento y paginación. Las etiquetas y valores continúan siendo propios de Lista de precios.
- Se ajustaron los contratos de request y navegador, con revisión de la expansión y disposición a 1440, 768, 390 y 320 píxeles. **Estado: implementado; pruebas del SHA pendiente de CI y evaluación visual independiente.**

### Botón de filtros avanzados — homologación con Productos (2026-12-07)

Base `8fe15b3ba0952640d8902670a2a6b9040c9daa21`, rama `feature/fixes`. Se comparte el contenido del botón (SVG de ajustes, etiqueta traducida y contador) mediante `admin/shared/advanced_filter_trigger` y las reglas visuales del botón de Productos. Se conservan clases de integración, condiciones de apertura, identificadores ARIA, campos, lógica GET/Turbo y disposición propia del módulo; el alcance excluye otros módulos. Se añade regresión de estilos computados y apertura/cierre por teclado a 1440/390/320 px en `spec/features/catalog_presentation_browser_spec.rb`. Inspección estática realizada; RSpec, RuboCop, CI y revisión visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Encabezado de filtros de búsqueda — 2026-12-07

Base `bd43f1e2f41a084a72870934792fb5b19ddb6597`, rama `feature/fixes`. Se homologa únicamente el título de la sección de filtros y el título de su ayuda contextual mediante `admin.catalog_directory.search_filters_title`, con traducciones es/en/ko. Se conserva el nombre de los campos, las etiquetas accesibles vinculadas al encabezado, los filtros y la disposición existente. Se mantienen las claves anteriores para los demás consumidores. Regresión de navegador en `spec/features/catalog_presentation_browser_spec.rb`; inspección estática realizada, ejecución de pruebas y CI pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Estándar transversal de carga y asistencia — 2026-12-07

**IMPLEMENTADO EN CÓDIGO, NO CERRADO.** Aplicar el [estándar de calidad](../module-quality-standard.md) y la [guía de carga](../../skeleton-loading.md). El directorio utiliza una región de carga localizada para las consultas de lectura; conservar estados vacíos, historial, permisos y acciones de página completa. Cargador global para operaciones administrativas aplicables; ayuda contextual es/en/ko. Regresiones añadidas. Base de implementación y correcciones: `e88f45861d87b666262ffe988124fa423e7b3af0`. La ejecución previa de CI mostró infracciones RuboCop, advertencias Brakeman y regresiones de navegador; se publicaron correcciones, pendientes de confirmación en el nuevo SHA. No se certifica cobertura exhaustiva, ni auditoría visual móvil/escritorio, ni cierre de hallazgos.
