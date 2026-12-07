# Registro de calidad — Proveedores

**Estado:** INVENTARIADO, NO VERIFICADO, NO CERRADO.  
**Rutas propias:** `/admin/suppliers · /admin/suppliers/:id/contacts · /addresses · /bank_accounts · /products · /documents · /schedules · /events`
**Código de entrada confirmado/por comprobar al auditar:** `app/controllers/admin/suppliers_controller.rb; app/controllers/admin/supplier_contacts_controller.rb; app/controllers/admin/supplier_addresses_controller.rb; app/controllers/admin/supplier_bank_accounts_controller.rb`
**SHA de aceptación:** PENDIENTE · **Responsable/revisor:** por asignar · **Inicio de registro:** 2026-11-08

> Este documento establece el alcance y las puertas de aceptación; **no certifica que se haya realizado la auditoría**, que los archivos de pruebas existan o que CI esté verde. El registro se completa y versiona durante la auditoría del módulo.

## Alcance propio

Listado, expediente, nuevo/editar, fiscal/contactos/domicilios, bancos, catálogos de proveedor, documentos, calendarios, archivos, filtros, validaciones y permisos. Incluir subrecursos expresamente anidados en Proveedores.

Revisar únicamente las rutas y acciones declaradas y sus modelos, vistas, permisos, servicios, JS/CSS, locales es/en/ko y pruebas **directamente utilizados**. Inventariar métodos y rutas reales antes de probar; no presumir que cada operación CRUD existe.

## Límite de integración

Compras, cuentas por pagar y existencias: comprobar únicamente restricciones y enlaces propios del expediente del proveedor, sin auditar órdenes, movimientos o contabilidad.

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

No se han trasladado ni inventado hallazgos en esta apertura. **Esto no significa cero errores.** Al auditar, registrar IDs permanentes `SUPPLIERS-001` en adelante, prioridad P0–P3, clase PROPIO/INTEGRACIÓN/EXTERNO, evidencia (archivo/línea o reproducción), causa raíz, corrección, spec, SHA y estado; conservar los IDs en revisiones posteriores.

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

## Homologación del hover de indicadores KPI — 2026-12-01

- **Alcance:** tarjetas KPI del módulo Proveedores en su pantalla de catálogo/resumen; los textos y métricas conservan sus contratos originales.
- **Tratamiento:** reutiliza `delta-kpi-hover`, patrón de Idiomas, con `border-color: #34d399` y `background-color: #f7fefb` al hover/focus visible; conserva sus estados seleccionados y sus permisos/navegación existentes.
- **Accesibilidad y UI:** las tarjetas que antes no eran interactivas no se convierten en enlaces; respeta `prefers-reduced-motion`. Incluido en `spec/views/shared/delta_kpi_hover_spec.rb`.
- **Estado:** IMPLEMENTADO EN CÓDIGO; validación en CI y comprobación visual responsive pendientes del SHA definitivo.

## Homologación del catálogo — 2026-12-02

- **IMPLEMENTADO, PENDIENTE DE VERIFICACIÓN:** en `/admin/suppliers` se reutilizan la ayuda Deltín, la disposición de filtros y filtros avanzados, chips, selector de orden reversible y paginación de Promociones. Se mantienen textos es/en/ko, campos, búsqueda en vivo, permisos fiscal/comercial, acciones y navegación al expediente. La paginación usa el componente global existente.
- Vacío inicial o archivo vacío: sin filtros ni orden/paginación; no coincidencias: conservar filtros y limpieza, ocultar orden/paginación. La ayuda del directorio permanece disponible. Pruebas de vista y navegador actualizadas. RSpec, RuboCop y verificación visual pendientes; no se cuenta con checkout ejecutable en esta sesión.

### Filtro compartido de monedas — 2026-12-02
Se usa CurrencyFilterOptions sobre el ámbito autorizado del directorio, respetando permisos comerciales y archivo. Las opciones incorporan código, nombre y símbolo SVG; las monedas históricas se admiten en la consulta y se conserva el símbolo al seleccionar o limpiar. Estado IMPLEMENTADO, NO CERRADO: CI y navegador pendientes.

### Homologación del encabezado y botón de filtros — 2026-12-07

Base `f1142e2ec4efa0653d06a3b38f0d5a86d35dfd1f`, rama `feature/fixes`. Se reutilizan la clave `admin.catalog_directory.search_filters_title` (es/en/ko), el parcial `admin/shared/advanced_filter_trigger` y los estilos de Productos. Se conserva el target dinámico advancedCount de supplier-search incluso sin filtros; el cálculo de su contador sigue en Stimulus. Se añaden regresiones de petición. Inspección estática realizada; RSpec, RuboCop, CI y aceptación visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Estándar transversal de carga y asistencia — 2026-12-07

**IMPLEMENTADO EN CÓDIGO, NO CERRADO.** Aplicar el [estándar de calidad](../module-quality-standard.md) y la [guía de carga](../../skeleton-loading.md). Se amplía la ayuda contextual con Deltín y se conserva el mecanismo de carga apropiado al flujo existente; no introducir skeletons en contenido síncrono. Cargador global para operaciones administrativas aplicables; ayuda contextual es/en/ko. Regresiones añadidas. Base de implementación y correcciones: `e88f45861d87b666262ffe988124fa423e7b3af0`. La ejecución previa de CI mostró infracciones RuboCop, advertencias Brakeman y regresiones de navegador; se publicaron correcciones, pendientes de confirmación en el nuevo SHA. No se certifica cobertura exhaustiva, ni auditoría visual móvil/escritorio, ni cierre de hallazgos.
