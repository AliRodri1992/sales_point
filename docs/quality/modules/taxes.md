# Registro de calidad — Impuestos

- Ruta: `/admin/taxes`.
- Base: `feature/fixes` / `7399a435d2f7bd8c949df12f3fadc38c940277f2`.
- Estado: IMPLEMENTADO, NO CERRADO.
- Evidencia: PENDIENTE de RSpec, RuboCop y comprobación visual.

Alcance: listado, búsqueda literal, filtros avanzados, orden, paginación, alta, detalle, edición, baja lógica, permisos y aislamiento por organización. El catálogo SAT se consulta como referencia; no se modifica. Productos conserva su relación operativa.

| ID | Prioridad | Criterio | Evidencia pendiente |
|---|---|---|---|
| TAXES-001 | P1 | CRUD autorizado y aislado por organización | RSpec request |
| TAXES-002 | P1 | No eliminar impuestos asignados a productos; validar referencias fiscales | RSpec modelo/request |
| TAXES-003 | P2 | Filtros, orden, resultados, estados vacíos y paginación coherentes | RSpec request y navegador |
| TAXES-004 | P2 | Ayuda Deltín, campos obligatorios, es/en/ko, responsive | Navegador y auditoría I18n |

Fuera de alcance: cálculo de ventas, emisión CFDI, múltiples impuestos y cambios de los catálogos oficiales. No se declara cierre hasta validar CI y navegador.

## Adecuación de formularios y controles de fecha

- TAXES-005 · P2 · Pie de Nuevo/Editar: la leyenda de obligatorios y las acciones heredaban una alineación al extremo derecho. Se separan con un pie flexible y se apilan en móvil.
- TAXES-006 · P2 · Componente transversal de fecha: identidad visual común, calendario localizado, edición directa, límites min/max y compatibilidad Turbo. No se cambian parámetros, tipos de columna ni reglas fiscales. Pendiente de ejecución de RSpec, CI y navegador en desktop/móvil.

## Rediseño de Nuevo, Editar y Ver impuesto

TAXES-004 · Base `82566a0f`. Las cuatro secciones comparten distribución adaptable, encabezados y ayuda de Deltín. Nuevo solicita una elección explícita en los siete desplegables. Editar recupera el país y los valores guardados, incluidos los booleanos falsos. El selector usa las banderas SVG locales y las indicaciones se traducen en es/en/ko.

Regresión en `spec/requests/admin/taxes_spec.rb`. Pendiente de verificación visual en móvil y escritorio.

### TAXES-004 · Segunda revisión del editor

Base `be1877b2`. El formulario separa identificación y cálculo de disponibilidad y referencia fiscal. El interruptor reemplaza el desplegable de estado. Nuevo hereda el valor activo del modelo y Editar refleja el estado persistido. Productos valida organización, estado y fechas al cambiar el impuesto asignado. Pendiente de prueba visual en navegador.

### TAXES-004 · Distribución y código automático

Base `b7ad6dad`. Identificación y Cálculo ocupan filas completas. Vigencia y Referencia fiscal comparten la última fila en escritorio y se apilan en pantallas estrechas. El icono común representa un recibo con porcentaje. El alta asigna un consecutivo IMP por organización dentro de la transacción de inserción, contando también los registros retirados. Editar mantiene el código histórico.

### Homologación del encabezado y botón de filtros — 2026-12-07

Base `1cde1cf3cfcc44b67103532d2ba144606d78f55a`, rama `feature/fixes`. Se reutilizan la clave `admin.catalog_directory.search_filters_title` (es/en/ko), el parcial compartido `admin/shared/advanced_filter_trigger` y las reglas visuales de Productos. Se mantienen condiciones de apertura, contadores, identificadores ARIA, título de Deltín, campos, consultas GET/Turbo, permisos y lógica existente. Sucursales conserva el identificador del contador incluso oculto y evita sobrescrituras CSS del botón; Impuestos admite título explícito en la ayuda sin afectar las otras secciones. Se amplían regresiones existentes del módulo. Inspección estructural realizada; RSpec, RuboCop, CI y aceptación visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Estándar transversal de carga y asistencia — 2026-12-07

**IMPLEMENTADO EN CÓDIGO, NO CERRADO.** Aplicar el [estándar de calidad](../module-quality-standard.md) y la [guía de carga](../../skeleton-loading.md). El directorio utiliza una región de carga localizada para las consultas de lectura; conservar estados vacíos, historial, permisos y acciones de página completa. Cargador global para operaciones administrativas aplicables; ayuda contextual es/en/ko. Regresiones añadidas. Base de implementación y correcciones: `e88f45861d87b666262ffe988124fa423e7b3af0`. La ejecución previa de CI mostró infracciones RuboCop, advertencias Brakeman y regresiones de navegador; se publicaron correcciones, pendientes de confirmación en el nuevo SHA. No se certifica cobertura exhaustiva, ni auditoría visual móvil/escritorio, ni cierre de hallazgos.
