# Registro de calidad — Solicitudes de demostración

**Estado:** INVENTARIADO, NO VERIFICADO, NO CERRADO.  
**Rutas propias:** `/demo_requests/new · /demo_requests · /admin/demo_requests`
**Código de entrada confirmado/por comprobar al auditar:** `app/controllers/demo_requests_controller.rb; app/controllers/admin/demo_requests_controller.rb`
**SHA de aceptación:** PENDIENTE · **Responsable/revisor:** por asignar · **Inicio de registro:** 2026-11-08

> Este documento establece el alcance y las puertas de aceptación; **no certifica que se haya realizado la auditoría**, que los archivos de pruebas existan o que CI esté verde. El registro se completa y versiona durante la auditoría del módulo.

## Alcance propio

Solicitud pública y bandeja de administración, formularios, asignación/estatus, comunicaciones, filtros, permisos, privacidad y validación/antispam.

Revisar únicamente las rutas y acciones declaradas y sus modelos, vistas, permisos, servicios, JS/CSS, locales es/en/ko y pruebas **directamente utilizados**. Inventariar métodos y rutas reales antes de probar; no presumir que cada operación CRUD existe.

## Límite de integración

Usuarios, ventas y correo: comprobar confirmaciones y eventos de envío/seguimiento; no auditar plantilla, onboarding o CRM completo.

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

No se han trasladado ni inventado hallazgos en esta apertura. **Esto no significa cero errores.** Al auditar, registrar IDs permanentes `DEMO_REQUESTS-001` en adelante, prioridad P0–P3, clase PROPIO/INTEGRACIÓN/EXTERNO, evidencia (archivo/línea o reproducción), causa raíz, corrección, spec, SHA y estado; conservar los IDs en revisiones posteriores.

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

- **Alcance:** tarjetas KPI del módulo Solicitudes de demostración en su pantalla de catálogo/resumen; los textos y métricas conservan sus contratos originales.
- **Tratamiento:** reutiliza `delta-kpi-hover`, patrón de Idiomas, con `border-color: #34d399` y `background-color: #f7fefb` al hover/focus visible; conserva sus estados seleccionados y sus permisos/navegación existentes.
- **Accesibilidad y UI:** las tarjetas que antes no eran interactivas no se convierten en enlaces; respeta `prefers-reduced-motion`. Incluido en `spec/views/shared/delta_kpi_hover_spec.rb`.
- **Estado:** IMPLEMENTADO EN CÓDIGO; validación en CI y comprobación visual responsive pendientes del SHA definitivo.

### Homologación del encabezado y botón de filtros — 2026-12-07

Base `f1142e2ec4efa0653d06a3b38f0d5a86d35dfd1f`, rama `feature/fixes`. Se reutilizan la clave `admin.catalog_directory.search_filters_title` (es/en/ko), el parcial `admin/shared/advanced_filter_trigger` y los estilos de Productos. No existía panel avanzado: se separa el filtro de seguimiento ya admitido por el servidor, manteniendo búsqueda y estado y la regla de vacío inicial. No se añaden criterios de consulta. Se añaden regresiones de petición. Inspección estática realizada; RSpec, RuboCop, CI y aceptación visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Semillas de solicitudes de demostración — 2026-12-07

Base `f2d32292b3126434a977ff26d28f0f3b96d2c002`. Se incorporan 18 solicitudes ficticias en `db/seeds/demo_request_examples.rb`, integradas con `db:seed` solo en desarrollo/pruebas. Tres por estado, cuatro giros, tres locales, asignaciones opcionales y seguimientos futuros/vencidos. Identificadores reservados por correo @example.invalid, teléfonos ficticios NANP 555-0100 a 555-0117. Se validan explícitamente los modelos antes de insertar sin callbacks de creación, evitando notificaciones, correo y recordatorios; historial sintético local creado en la misma transacción. Se conservan cambios manuales y bajas lógicas al repetir las semillas. Regresión focalizada y extensión del inventario de repetibilidad completa. RSpec, RuboCop y CI pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Estándar transversal de carga y asistencia — 2026-12-07

**IMPLEMENTADO EN CÓDIGO, NO CERRADO.** Aplicar el [estándar de calidad](../module-quality-standard.md) y la [guía de carga](../../skeleton-loading.md). El directorio utiliza una región de carga localizada para las consultas de lectura; conservar estados vacíos, historial, permisos y acciones de página completa. Cargador global para operaciones administrativas aplicables; ayuda contextual es/en/ko. Regresiones añadidas. Base de implementación y correcciones: `e88f45861d87b666262ffe988124fa423e7b3af0`. La ejecución previa de CI mostró infracciones RuboCop, advertencias Brakeman y regresiones de navegador; se publicaron correcciones, pendientes de confirmación en el nuevo SHA. No se certifica cobertura exhaustiva, ni auditoría visual móvil/escritorio, ni cierre de hallazgos.
