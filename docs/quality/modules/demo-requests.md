# Registro de calidad — Solicitudes de demostración

**Estado:** ADECUACIONES IMPLEMENTADAS, NO VERIFICADO, NO CERRADO.  
**Rutas propias:** `GET /demo_requests/new · POST /demo_requests · GET /admin/demo_requests · GET/PATCH /admin/demo_requests/:id`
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
| DEMO_REQUESTS-001 | P1 | PROPIO | Bandeja global sin frontera de organización. Política y Access: organización de plataforma y roles administrativos; responsables internos. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-002 | P1 | PROPIO | Reagenda perdía el cambio de fecha. Servicio conserva cambio y reinicia avisos; job bloquea la fila. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-003 | P1 | PROPIO | Detalle buscado dentro de frame de catálogo. Enlaces _top en escritorio y móvil. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-004 | P1 | PROPIO | Cambios y comunicaciones inconsistentes. Transacción para cambio, historial e intenciones; jobs idempotentes por intención y recuperación periódica. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-005 | P2 | PROPIO | Scheduled At / Conversion Rate en español. Claves y traducciones es/en/ko. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-006 | P2 | PROPIO | Estados sin jerarquía visual. Insignias semánticas. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-007 | P2 | PROPIO | Seguimiento no visible por registro. Fecha y próxima acción en tabla y tarjeta. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-008 | P2 | PROPIO | Prioridad incluía terminales. Excluir convertidas/canceladas. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-009 | P2 | PROPIO | Alerta global arrastraba filtros. Abrir vencidos sin filtros incompatibles. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-010 | P2 | PROPIO | Ayudas con identificadores duplicados. Ayuda independiente de directorio. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-011 | P3 | PROPIO | Sin KPI de pendientes. KPI de solicitudes nuevas. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-012 | P2 | PROPIO | Detalle con distribución desequilibrada. Resumen, datos y edición por bloques responsive. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-013 | P2 | PROPIO | Selectores sin homologar. delta-select. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-014 | P2 | PROPIO | Errores sin asociación a campos. Mensajes inline, estado ARIA. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-015 | P2 | PROPIO | Obligatoriedad condicional invisible. Asteriscos dinámicos y leyenda. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-016 | P2 | PROPIO | Historial omitía cambios y actor. Eventos independientes, actor y paginación. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-017 | P3 | PROPIO | Volver perdía filtros. Parámetros permitidos en navegación y edición. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |
| DEMO_REQUESTS-018 | P2 | PROPIO | Envíos públicos repetidos. Límite de solicitudes, bloqueo de identidad y ventana de duplicados. | Regresión focalizada/inspección; CI pendiente | IMPLEMENTADO |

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

## Adecuaciones de auditoría — 2026-12-08

- Base de trabajo: `214b0113334bec3a48e3847410468489fd72f202`; se conserva el trabajo concurrente.
- Decisión de seguridad: bandeja global de prospectos exclusiva de administradores/superadministradores de la organización de plataforma. Configurar `DELTA_POS_DEMO_ORGANIZATION_ID` con su ID real en producción; sin configuración se deniega el acceso. En desarrollo se permite el fallback exclusivo al RFC de la semilla Delta POS. No se infiere una organización por orden de creación. No se modifican permisos de otros módulos.
- Solicitud pública: máximo cinco POST por minuto/IP; reenvíos idénticos normalizados dentro de diez minutos reutilizan el resultado sin generar otra solicitud ni otra confirmación. No constituye protección absoluta contra abuso distribuido.
- Fases 1–7 implementadas en código; fase 8 pendiente de ejecución. No hay validación visual real ni resultados de RSpec/RuboCop/Brakeman/SimpleCov de este SHA todavía. Revisión independiente y despliegue pendientes.

- Comunicaciones administrativas: intenciones persistidas junto con la actualización; se ocultan de la bitácora comercial, se procesan bajo bloqueo y se recuperan cada cinco minutos en producción (Solid Queue). En desarrollo puede ejecutarse `bin/rails runner 'DemoRequestCommunicationRecoveryJob.perform_now'`. La entrega SMTP externa es al menos una vez: un fallo entre la aceptación del correo y la confirmación en BD puede causar reenvío. No se promete exactamente una vez. No se envían avisos de agendas vencidas o reemplazadas ni a responsables fuera de la organización autorizada.

- Verificación focalizada: `.github/workflows/demo-requests-ci.yml` ejecuta RuboCop y RSpec con PostgreSQL, Redis y Chrome; se incorporan escenarios de navegación administrativa a 1400 y 390 px. La ejecución, capturas manuales y aceptación responsive continúan pendientes.
