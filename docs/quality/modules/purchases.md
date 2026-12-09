# Registro de calidad — Compras (Purchases)

**Estado:** INVENTARIADO, NO VERIFICADO, NO CERRADO.  
**Rutas propias:** `/admin/purchase_requests · /admin/purchase_quotations · /admin/purchase_orders · /admin/purchase_orders/:id/goods_receipts · /admin/goods_receipts/:id · /admin/purchase_returns`
**Código de entrada confirmado/por comprobar al auditar:** `app/controllers/admin/purchase_requests_controller.rb; app/controllers/admin/purchase_quotations_controller.rb; app/controllers/admin/purchase_orders_controller.rb; app/controllers/admin/goods_receipts_controller.rb; app/controllers/admin/purchase_returns_controller.rb`
**SHA de aceptación:** PENDIENTE · **Responsable/revisor:** por asignar · **Inicio de registro:** 2026-11-08

> Este documento establece el alcance y las puertas de aceptación; **no certifica que se haya realizado la auditoría**, que los archivos de pruebas existan o que CI esté verde. El registro se completa y versiona durante la auditoría del módulo.

## Alcance propio

Solicitudes, cotizaciones, aprobación, órdenes, envío, recepciones, devoluciones, cancelación y cierres de compra; permisos, inventario recibido y concurrencia propios de Compras.

Revisar únicamente las rutas y acciones declaradas y sus modelos, vistas, permisos, servicios, JS/CSS, locales es/en/ko y pruebas **directamente utilizados**. Inventariar métodos y rutas reales antes de probar; no presumir que cada operación CRUD existe.

## Límite de integración

Sucursales, Proveedores, Inventario y Cuentas por pagar: probar los contratos que Compras dispara, sin asumir que sus módulos completos quedan auditados.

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

No se han trasladado ni inventado hallazgos en esta apertura. **Esto no significa cero errores.** Al auditar, registrar IDs permanentes `PURCHASES-001` en adelante, prioridad P0–P3, clase PROPIO/INTEGRACIÓN/EXTERNO, evidencia (archivo/línea o reproducción), causa raíz, corrección, spec, SHA y estado; conservar los IDs en revisiones posteriores.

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

## Separación de navegación — 2026-12-02

**IMPLEMENTADO, PENDIENTE DE VERIFICACIÓN:** se retira la llamada al antiguo menú transversal de Compras de las 18 vistas de solicitudes, cotizaciones, órdenes, recepciones y devoluciones. El sidebar es el punto de navegación entre directorios. Se mantienen los breadcrumbs, enlaces a documentos concretos y acciones de continuidad del flujo, sin modificar rutas ni permisos. Regresión de navegación en los cuatro índices; RSpec, RuboCop y navegador pendientes.

## Rediseño exclusivo de órdenes de compra — 2026-12-02
Se rediseñan index/new/edit/show de órdenes, sin cambiar los módulos vecinos. Directorio con KPIs por estado, búsqueda literal y filtros de referencias autorizadas, orden seguro, controles compartidos y distinción vacío inicial/sin coincidencias. Formularios por secciones, ayuda Deltín, referencias Delta, validación de servidor y renglones dinámicos nuevos reutilizando nested-catalog; no se permite retirar líneas persistidas (contrato previo). Detalle separado en costos, flujo, referencias, recepción e historial. No se suman monedas distintas. Se ocultan decisiones propias y cancelación con recepciones de acuerdo con Workflow. No hay cambios de esquema, políticas ni transición de estados. Estado IMPLEMENTADO EN CÓDIGO, NO CERRADO: pruebas y navegador pendientes.

### Filtro de monedas — 2026-12-02
Se reemplaza la lista derivada únicamente de órdenes existentes por el catálogo activo de BD más las monedas históricas referenciadas por la relación autorizada. Se muestra código, nombre, símbolo SVG y conteo de órdenes por moneda (sin otros filtros; ámbito autorizado). Monedas activas sin órdenes muestran cero y permiten el estado sin coincidencias. No se modifica la moneda seleccionable en altas. Estado IMPLEMENTADO, NO CERRADO: CI y comprobación visual pendientes.

La consulta del listado y detalle conserva el código de una moneda con baja lógica referenciada mediante lectura explícita del catálogo histórico, sin habilitarla para altas. Se añade prueba de regresión.

## Unificación de filtros — 2026-12-07

PURCHASES-001 · P3 · PROPIO · Confirmado por código en f1142e2ec4efa0653d06a3b38f0d5a86d35dfd1f: órdenes usaba el disparador anterior; los otros tres índices no tenían filtros. Se reutiliza el título traducido y el parcial de Productos en los cuatro directorios. Se añaden búsqueda literal, estado y filtro avanzado por sucursal/proveedor/motivo en solicitudes/cotizaciones/devoluciones, sobre las relaciones autorizadas. Se mantienen paginación existente y permisos; devoluciones conserva su listado sin paginación. Estado inicial vacío sin filtros; sin coincidencias conserva recuperación. Skills UI/UX, sistema de diseño, accesibilidad y pruebas consultadas. RSpec, RuboCop, I18n, CI y navegador pendientes; no se declara cierre.

## Directorios de compras — 2026-12-07

Continuación de PURCHASES-001: encabezados, tablas adaptables, ayuda Deltín de directorio, contador mostrado/total, ordenación permitida y paginación compartida para las cuatro rutas. Se incorpora preferencia de filas para devoluciones y filtros de fecha y moneda donde corresponden. Se conservan alcance autorizado, acciones y estados vacíos (inicial sin controles; sin coincidencias con recuperación). Devoluciones mantiene el alta desde recepción, no un alta independiente. Estado implementado en código, pendiente de pruebas y navegador.

### Paridad visual del estado vacío con Solicitudes de demostración — 2026-12-07

Continuación de PURCHASES-001: en las cuatro rutas de Compras se elimina la variante visual de Promociones para el estado vacío y se usa el parcial compartido con sus clases predeterminadas y la misma tarjeta de Solicitudes de demo. Se conservan el encabezado del directorio y su ayuda Deltín, el SVG propio, mensajes traducidos, altas autorizadas y recuperación por limpieza de filtros. La presentación con registros no cambia. Regresiones de estructura y clases añadidas en los specs existentes. Validación de navegador y ejecución de RSpec/RuboCop pendientes.

### Posición de Deltín en directorios — 2026-12-07

Continuación de PURCHASES-001: se traslada la ayuda contextual de los cuatro directorios desde el grupo de ordenación hasta la línea del título y contador, siguiendo Productos, Promociones y Lista de precios. Se conserva visible incluso sin registros o coincidencias. El ordenamiento sigue en su posición independiente y no se cambian los filtros, estados vacíos ni ayudas de otras secciones. Se añaden aserciones de ubicación DOM; ejecución y navegador pendientes.

### Títulos de pestañas — 2026-12-07

Se registran los cuatro controladores de Compras en CatalogDesignHelper para usar el formato compartido Delta POS | nombre del módulo, también en alta, edición, detalle y respuestas de validación. Se reutilizan las claves traducidas es/en/ko existentes. Regresión de títulos y navegación añadida; RSpec y navegador pendientes.

## Contrato de alta y continuidad documental — 2026-12-07

**ESTÁNDAR APROBADO, ADECUACIONES PENDIENTES, NO VERIFICADO, NO CERRADO.** Se establece el [contrato normativo de navegación, creación y continuidad](../../modules/purchases.md#contrato-de-navegación-creación-y-continuidad-documental-2026-12-07) como criterio obligatorio para las futuras modificaciones y auditorías de Compras. Cada directorio debe permitir iniciar altas autorizadas, respetando origen obligatorio u opcional; las acciones contextuales reutilizan el mismo formulario y servicios, con precarga y persistencia explícita. Se conserva la separación de navegación y el límite de integración con Finanzas.

La base de código inspeccionada se identifica en el contrato. Las adecuaciones de Recepciones, Devoluciones, trazabilidad y continuidad financiera quedan pendientes; no se modifican rutas, permisos, UI, modelos ni servicios en este registro documental. Los criterios de aceptación del contrato se añaden a los casos obligatorios de este expediente. Pruebas, navegador y CI funcional pendientes; no se cambia el dictamen ni se cierra PURCHASES-001. Para el crédito, revisar el contrato visible desde Compras y trasladar defectos propios de Finanzas a su expediente.

## Rediseño responsive y aplicación del contrato — 2026-12-07

**IMPLEMENTADO EN CÓDIGO; NO VERIFICADO NI CERRADO.** Se incorporan alta y detalle responsive de solicitudes, cotizaciones, órdenes, devoluciones y recepciones; directorio global de recepciones con acceso autorizado desde sidebar, indicadores, búsqueda literal, filtros de proveedor/sucursal/fecha/estado y paginación. Se reutilizan los componentes Delta Emerald, ayudas Deltín y locales es/en/ko. Solicitud aprobada → cotización u orden precargada; cotización aceptada y vigente → orden precargada. Se muestran documentos relacionados y condiciones comerciales sin mezclar monedas. Recepción exige orden elegible; devolución exige recepción contabilizada, stock disponible y cantidades por condición (aceptada/cuarentena). El borrador no reserva ni modifica inventario; el procesamiento conserva bloqueos y revalidaciones. La recepción conserva su servicio idempotente y recupera datos ante errores de negocio. No hay migraciones ni cambios de autorización financiera. Regresiones añadidas para entradas, estados vacíos, navegación, filtros y límites. La revisión real en navegador, ejecución de RSpec/RuboCop/I18n y CI siguen pendientes; la continuidad contextual a nota de crédito y la revisión específica de permisos por sucursal quedan como trabajo separado. No se altera el dictamen de auditoría.

## Turbo Frames, skeletons y Deltín — 2026-12-07

**IMPLEMENTADO EN CÓDIGO, PENDIENTE DE VERIFICACIÓN.** Los cinco directorios actualizan filtros, KPI, ordenamiento, paginación y tamaño de página en un único Turbo Frame por módulo. Se mantiene el historial, los resultados existentes durante la carga y la recuperación por error. Los selectores de origen de cotizaciones, órdenes, recepciones y devoluciones utilizan frames con skeleton de formulario solo durante solicitudes GET reales. Las altas, ediciones y transiciones mantienen navegación completa y cargador Deltín por alcance; no se añade skeleton a guardados. Los helpers contextuales siguen utilizando el SVG oficial. Regresiones de estructura, navegación, aislamiento de cargadores y browser añadidas; ejecución de CI y auditoría real móvil/escritorio pendientes. Sin cambios de esquema ni reglas transaccionales.

### Seguimiento CI — 2026-12-08

Base: `8aa837a35c69be8dcdc1d24058ed00b2f86d7798`, ejecución 48230504332. Corrección IMPLEMENTADA, pendiente de validar en el nuevo SHA. No se desactivan analizadores ni pruebas.

Se utiliza el rango de fecha exclusivo `expires_on: ...Date.current` que solicitó Rails/WhereRange en trazabilidad de lotes; conserva el criterio de caducidad y FEFO.
