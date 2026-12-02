# Registro de calidad — Navegación y preferencias de tablas

**Estado:** INVENTARIADO, NO VERIFICADO, NO CERRADO.  
**Rutas propias:** `PATCH /admin/sidebar · PATCH /admin/table_page_preferences/:table_key`
**Código de entrada confirmado/por comprobar al auditar:** `app/controllers/admin/sidebar_controller.rb; app/controllers/admin/table_page_preferences_controller.rb`
**SHA de aceptación:** PENDIENTE · **Responsable/revisor:** por asignar · **Inicio de registro:** 2026-11-08

> Este documento establece el alcance y las puertas de aceptación; **no certifica que se haya realizado la auditoría**, que los archivos de pruebas existan o que CI esté verde. El registro se completa y versiona durante la auditoría del módulo.

## Alcance propio

Sidebar, expansión/colapso, navegación móvil, preferencia de filas por tabla, persistencia, tooltips, foco, permisos y retroalimentación.

Revisar únicamente las rutas y acciones declaradas y sus modelos, vistas, permisos, servicios, JS/CSS, locales es/en/ko y pruebas **directamente utilizados**. Inventariar métodos y rutas reales antes de probar; no presumir que cada operación CRUD existe.

## Límite de integración

Las tablas que consumen las preferencias: comprobar el contrato global desde navegación/configuración; el diseño y datos particulares de cada tabla se auditan con su módulo.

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

No se han trasladado ni inventado hallazgos en esta apertura. **Esto no significa cero errores.** Al auditar, registrar IDs permanentes `NAVIGATION_PREFERENCES-001` en adelante, prioridad P0–P3, clase PROPIO/INTEGRACIÓN/EXTERNO, evidencia (archivo/línea o reproducción), causa raíz, corrección, spec, SHA y estado; conservar los IDs en revisiones posteriores.

| ID | Prioridad | Clase | Evidencia/causa raíz | Prueba | Estado |
|---|---|---|---|---|---|
| — | — | — | Registro inicial; pendiente de auditoría | NO EJECUTADA | PENDIENTE |
| **NAVIGATION_PREFERENCES-001** | P2 | PROPIO | `ApplicationHelper::SIDEBAR_CONTROLLER_GROUPS` conservaba `price_lists` y `promotions` como hijos de Productos después de separar Comercial. Dos enlaces tenían `aria-current="page"` y se abrían ambas secciones. | `spec/requests/admin/sidebar_spec.rb` y navegación Turbo en `spec/features/admin_sidebar_navigation_spec.rb` | IMPLEMENTADO · pendiente CI |
| **NAVIGATION_PREFERENCES-002** | P1 | PROPIO | [Commercial CI #45091397702](https://github.com/AliRodri1992/sales_point/actions/runs/45091397702): dos intentos perdieron el foco al cerrar el cajón móvil. `dashboard.js` ocultaba o volvía inerte la región con el elemento enfocado antes de transferir el foco; además había restauraciones temporizadas y dos manejadores de resize. | Cierre por botón, Escape y overlay, transferencia de foco entre regiones y restauración de interacción; specs de navegación y de interacciones del sidebar. | IMPLEMENTADO · pendiente CI |
| **NAVIGATION_PREFERENCES-003** | P1 | PROPIO | Al reducir el ancho con el menú contraído, el clic cancelaba la apertura nativa en móvil. El manejador ahora comprueba el ancho y el modo. | Interacciones del sidebar y comprobación JS a 390, 768, 1023, 1024 y 1440 px. | IMPLEMENTADO |
| **NAVIGATION_PREFERENCES-004** | P2 | PROPIO | Impuestos activaba Catálogos. Configuración calcula el grupo activo a partir de sus destinos visibles. | Request del sidebar para Impuestos. | IMPLEMENTADO |
| **NAVIGATION_PREFERENCES-005** | P1 | PROPIO | La condición del grupo omitía el permiso de Impuestos. El grupo y sus enlaces comparten el cálculo de visibilidad. | Request con acceso exclusivo a Impuestos. | IMPLEMENTADO |
| **NAVIGATION_PREFERENCES-006** | P2 | PROPIO | Plantillas de correo carecía de página actual accesible y su grupo aparecía cerrado. | Request de plantillas de correo. | IMPLEMENTADO |
| **NAVIGATION_PREFERENCES-007** | P3 | PROPIO | El aviso de error al guardar la preferencia tenía texto fijo en español. Se obtiene del idioma de la vista. | Carga de los tres archivos de idioma. | IMPLEMENTADO |

## Verificaciones y dictamen

- **RSpec focalizado / completo:** NO EJECUTADO en este registro.
- **RuboCop / seguridad / I18n:** NO EJECUTADO en este registro.
- **Navegador real móvil y escritorio:** NO EJECUTADO en este registro.
- **GitHub Actions / SHA de aceptación:** NO CONFIRMADO.
- **P0/P1 conocidos y resueltos:** NO DETERMINADO.
- **Revisión independiente:** PENDIENTE.
- **Dictamen:** NO CERRADO. Al auditar, agregar comandos, fecha, resultados reales y enlaces de ejecución.

Política: [Estándar modular](../module-quality-standard.md) · [Plantilla ampliada](../module-audit-template.md).

## Agrupación de Compras — 2026-12-02

**IMPLEMENTADO, PENDIENTE DE VERIFICACIÓN:** grupo desplegable Compras en Operación, con Solicitudes de compra → Cotizaciones → Órdenes de compra → Devoluciones al proveedor. Cada destino usa su política de índice sobre la organización actual, ruta, icono y estado activo independientes. Recepciones permanece como contexto de la orden porque solo existe un índice anidado. No se crea un resumen ni se amplían permisos. Se conservan los grupos restantes del sidebar y la infraestructura responsive. Regresiones de orden, estado activo y visibilidad añadidas; CI y navegador pendientes.
