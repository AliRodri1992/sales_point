# Estándar de calidad — Idiomas (Delta POS)

Rama: `feature/fixes` · Alcance: `/admin/languages`, selector y traducciones I18n.

- **Estado:** CAMBIOS PUBLICADOS; VERIFICACIÓN FOCALIZADA **PASÓ**; CI GLOBAL / ACEPTACIÓN VISUAL **PENDIENTES**; **NO CERRADO**.
- **SHA de implementación inicial:** `cca3b028359320682585e6d1712be2d06d295a60`.
- **SHA focalizado verificado:** `b9a6d576920bab9d2cfb4d8955205a792f7fafbe`.
- **SHA de aceptación global:** **PENDIENTE**.
- **Evidencia RSpec focalizado:** **PASÓ**, 82 ejemplos y 0 fallos (modelos, peticiones y navegador en Chrome).
- **Evidencia RuboCop focalizado e I18n/YAML:** **PASÓ**.
- **Evidencia de ejecución:** [Languages CI #42623183766](https://github.com/AliRodri1992/sales_point/actions/runs/42623183766).
- **Migraciones en CI focalizado:** **PASÓ** para el SHA verificado.
- **Auditoría visual manual WCAG / responsive 320, 390, 768, 1440 / lector de pantalla:** **PENDIENTE**; hubo dos escenarios automatizados de navegador, no una revisión visual exhaustiva.
- **CI global e inspección independiente:** **PENDIENTE**; los jobs globales de `feature/fixes` se cancelaron repetidamente por commits de otros módulos.

## Registro de hallazgos

| ID | Severidad | Causa / impacto | Adecuación | Verificación |
|---|---|---|---|---|
| IDI-001 | Alta | Catálogo activo no equivale a locale configurado. | Solo se activan códigos de `I18n.available_locales`; los no configurados pueden conservarse inactivos. | `language_spec`, `languages_spec` |
| IDI-002 | Alta | YAML precedía a las traducciones de BD; un override no tenía efecto. | BD primero con YAML de respaldo. | `translate_spec` |
| IDI-003 | Alta | El backend memorizaba indefinidamente las traducciones. | Revisiones de caché por proceso y almacén compartido; recarga atómica. | `translate_spec` |
| IDI-004 | Media | La clave editable podía desvincular preferencias e historial. | Identificador inmutable al actualizar y de solo lectura en el formulario. | `language_spec`, `languages_spec` |
| IDI-005 | Alta | El idioma predeterminado podía retirarse y quedar sin fallback activo. | Bloqueo en modelo, controlador y acción destructiva de la lista. | `language_spec`, `languages_spec` |
| IDI-006 | Media | Formulario dependía de `required` de HTML5 y select nativo. | Validación de modelo, ARIA asociado al error y dropdown Delta. | Revisión de vista y requests |
| IDI-007 | Media | Selector administrativo no marcaba `aria-pressed` ni mensajes localizados de error. | Estado accesible y manejo de error localizado. | Revisión de componentes y requests |
| IDI-008 | Media | Importadores de traducciones solo reconocían pocos nombres; setup buscaba dependencia ausente. | Se importan archivos `es/en/ko` con prefijo o sufijo, se corrige ruta y dependencia. | Tareas y setup |
| IDI-009 | Media | Se verificaba unicidad de traducciones únicamente en alta. | Verificación también al actualizar. | `translate_spec` |

## Contratos de integración

- `Language.selectable`: activo, no eliminado y permitido por Rails.
- `PATCH /language`: conserva preferencia de sesión, cookie y usuario solo para idiomas seleccionables.
- `Translate`: valores almacenados que pueden sobrescribir el YAML; invalidación compartida por revisión Redis con recarga local después del commit.
- `I18n.backend`: cadena PostgreSQL → backend YAML de Rails. No consulta PostgreSQL en cada lookup; reintenta si aún faltan tablas. (Contrato restaurado por solicitud posterior del usuario.)
- Los códigos de idioma no pueden modificarse después del alta; `es` continúa siendo obligatorio mientras sea el idioma predeterminado.
- Cambios circunscritos a Idiomas y sus dependencias directas.

## Validación y límites

Los hallazgos solo se consideran cerrados después de ejecutar RSpec, RuboCop,
verificar CI y reauditar las pantallas. La revisión estática no sustituye
pruebas visuales, accesibilidad con teclado ni pruebas en un navegador real.

Los archivos `config/locales` son una fuente de traducciones separada de los
registros del catálogo. La carga admite todos los módulos identificables,
pero **no garantiza que cada cadena esté traducida correctamente**. La
paridad semántica de contenido es una auditoría de traducción independiente.

## Evidencia de reauditoría — 2026-11-09

En el SHA `b9a6d576920bab9d2cfb4d8955205a792f7fafbe`:
- **PASÓ:** `Languages module RuboCop`.
- **PASÓ:** `Languages locale integrity` (paridad YAML y registro modular).
- **PASÓ:** `Languages requests, models and browser` (82 ejemplos, 0 fallos, con Chrome).
- Los casos de inserción de idioma no admitido, código inmutable, protección del idioma predeterminado, preferencia de usuario/sesión, overrides de traducción y regresión de interfaz **PASARON** en esa batería.
- IDI-001 a IDI-009: **IMPLEMENTADOS**; sus comportamientos cubiertos por RSpec y los dos escenarios de navegador **PASARON**. La ejecución independiente de scripts de carga (IDI-008), el comportamiento del selector con lector de pantalla/teclado (IDI-007) y la evaluación visual/manual completa (IDI-006/007) permanecen **PENDIENTES**. No atribuir a esas áreas una prueba que no se ejecutó.
- Los fallos de los flujos anteriores provinieron de un `db/schema.rb` temporalmente corrupto durante trabajos paralelos y de la preparación del usuario/membresía en `languages_diagnostic_spec.rb`. Se corrigió la preparación y las 82 pruebas del flujo final pasaron.
- El resultado de la batería focalizada **no prueba** la ausencia de problemas en el CI global ni certifica WCAG/UX manual. **NO CERRADO**.

## Auditoría visual y rediseño — 2026-11-09 (segunda revisión)

- **Alcance:** `GET /admin/languages`, listado y filtros, `new/edit/show`, mensajes de validación, acciones y sus contratos con el selector. No es una auditoría global del sistema de traducciones.
- **Método:** procedimientos AI Dev Suite `impeccable-audit`, `ui-ux-pro-max` y `ponytail-engineering`, por inspección de Rails/ERB/Stimulus/CSS y preparación de pruebas. **No se ejecutaron** las CLIs externas de Impeccable, UI UX Pro Max ni Ponytail.
- **Base de inspección:** rama `feature/fixes`, SHA `8d0a2b65b6a19e8cec68948adcbb0ebd014921fd`.
- **Evidencia visual:** el navegador conectado solo ofrecía una pestaña de Productos; no hubo navegación autenticada a Idiomas ni capturas previas. Los hallazgos son **confirmados en código**, no reproducidos visualmente.
- **Estado:** REDISEÑO IMPLEMENTADO y pruebas focalizadas **PASARON**; inspección visual completa y aceptación global **PENDIENTES**. **NO CERRADO**.
- **SHA del rediseño:** `653c67beb39a454fc470cc49b994cecdadcf3f42`.
- **Evidencia focalizada:** [Languages CI #42756958104](https://github.com/AliRodri1992/sales_point/actions/runs/42756958104), **PASÓ** (87 RSpec, 0 fallos, Chrome, RuboCop e I18n).
- **Evidencia global:** [CI #42756958439](https://github.com/AliRodri1992/sales_point/actions/runs/42756958439): **FALLÓ** solo RSpec (prueba N+1 de Clientes `spec/performance/n_plus_one_scaling_spec.rb:51`); RuboCop, seguridad, I18n y migraciones limpias con semillas **PASARON**. Fallo **EXTERNO** a Idiomas, no cerrado.

| ID | Prioridad | Evidencia / causa raíz | Adecuación prevista | Validación |
|---|---|---|---|---|
| IDI-010 | P2 | `index.html.erb` usa `submit_tag` (input submit); `catalog_workspace.css` aplica `width:100%` a `.catalog-filter input`, agrandando el CTA de filtros | Eliminar submit visible con JS; autoaplicar búsqueda y estatus; conservar botón compacto sin JS | RSpec requests + navegador |
| IDI-011 | P2 | `languages_search_controller.js` existe pero el formulario no lo conecta; interacción requiere pulsar botón | Conectar Stimulus con debounce, cambio inmediato de estado y soporte de composición de texto | RSpec navegador y teclado |
| IDI-012 | P2 | Filtros sin etiquetas activas; el cero filtrado anuncia “No languages yet”, aunque el catálogo tenga datos | Chips removibles, limpiar filtros, estado sin coincidencias separado del catálogo vacío | Requests y navegador |
| IDI-013 | P2 | Tabla de cinco columnas y acciones puede provocar scroll horizontal y pérdida de contexto móvil | Cuatro columnas en escritorio, fila de identidad con bandera; tarjetas móviles y acciones accesibles | Browser 390px, 320px pendiente |
| IDI-014 | P3 | Formulario de cuatro campos ocupa `catalog-layout` con sidebar fijo de 280px y ayuda redundante | Formulario centralizado y compacto con texto contextual; detalle con jerarquía y etiquetas | Inspección y navegador |
| IDI-015 | P2 | Estado del idioma predeterminado parece editable en formulario aunque el modelo rechaza desactivación | Deshabilitar selector de estado predeterminado y explicar la razón | Requests/modelo y navegador |
| IDI-016 | P3 | Búsqueda no limita longitud del query y el filtro de estatus no valida contra la enumeración | Limitar término de búsqueda y usar lista blanca de estados | Requests |
| IDI-017 | P2 | Cobertura focal no verifica el nuevo flujo de filtros ni la presentación móvil | Agregar pruebas de request y escenarios reales de Chrome | Languages CI |

**Criterio de cierre:** ejecutar los nuevos escenarios con Chrome y RSpec, RuboCop, I18n/YAML y CI global sobre el SHA publicado; recorrer manualmente 320/390/768/1440 px, foco, teclado, contraste y zoom 200%; revisión independiente. Mantener el estándar de formularios (errores individuales por modelo, sin duplicados ni `required` HTML5).

**Frontera:** las tareas de normalización global de YAML, permisos, onboarding y otros catálogos pertenecen a sus propios expedientes. No se modifican en este rediseño.

### Reauditoría de los hallazgos nuevos

- **IDI-010:** eliminado el `submit_tag` ancho. La búsqueda/estatus se aplican automáticamente; el fallback `<noscript>` usa un botón compacto. Request spec **PASÓ**.
- **IDI-011:** Stimulus con debounce de 350 ms, cambio de estado inmediato y soporte de composición de texto. Browser spec **PASÓ**.
- **IDI-012:** etiquetas activas eliminables, limpiar filtros y distinción entre catálogo vacío/sin coincidencias. Requests y browser specs **PASARON**.
- **IDI-013:** tabla de cuatro columnas y tarjetas móviles. Browser spec a 390px **PASÓ**; 320/768/1440 y zoom 200% requieren recorrido visual manual.
- **IDI-014:** formulario compacto y detalle más legible. Render y comportamiento cubiertos indirectamente por specs; **aceptación visual manual pendiente**.
- **IDI-015:** control de estatus bloqueado visualmente para el idioma predeterminado (el modelo ya lo protege). Verificar con teclado en aceptación visual.
- **IDI-016:** estado validado contra enum; búsqueda limitada a 100 caracteres. Revisado en código.
- **IDI-017:** 3 request specs y 2 escenarios de navegador nuevos; **87 ejemplos, 0 fallos**.

**Resumen:** no hay regresiones conocidas dentro de la batería focalizada de Idiomas. El hallazgo de rendimiento N+1 de Clientes sigue en su propio módulo; no modificar Clientes en esta auditoría. Sin revisión manual del renderizado/lector de pantalla, no se certifica WCAG ni se declara cerrado el módulo.


## Auditoría de interacción — Crear y editar en modal (2026-11-09)

- **Alcance:** `/admin/languages/new`, `/admin/languages/:id/edit`, guardar con validaciones, accesibilidad del diálogo, preservación de filtros del listado y actualización visual después de editar.
- **Contexto:** formulario reducido a nombre, código ISO de idioma, bandera y estado. El sistema ya incorpora `language_modal` en el layout, pero sus enlaces conducían a páginas completas; se mantienen las rutas independientes como respaldo sin JavaScript.
- **Método AI Dev Suite:** `impeccable-audit`, `ui-ux-pro-max` y `ponytail-engineering` aplicados como metodología de inspección de código y pruebas. No se ejecutaron las CLIs externas.
- **SHA de revisión:** `986e951f79679f9799792690d8d528ec54f019e8`.
- **Estado:** IMPLEMENTADO y VERIFICADO EN PRUEBAS FOCALIZADAS; **NO CERRADO** por verificación visual manual y puerta de CI global.
- **Commit de implementación:** `4de529d5f1a93522f2a5bba83830b27eeca7b52a`.
- **Languages CI:** [ejecución #42758496663](https://github.com/AliRodri1992/sales_point/actions/runs/42758496663) **PASÓ**; 94 ejemplos RSpec (Chrome, requests, modelos), 0 fallos, RuboCop e integridad de traducciones aprobados.
- **CI global:** [ejecución #42758496722](https://github.com/AliRodri1992/sales_point/actions/runs/42758496722) con escaneo de seguridad e I18n aprobados a la fecha de registro; comprobación global restante en proceso.
- **Puerta visual:** **PENDIENTE** de revisión manual 320/390/768/1440, teclado, zoom 200 % y lector de pantalla.

| ID | Prioridad | Evidencia por código | Adecuación | Verificación |
|---|---|---|---|---|
| IDI-018 | P2 | Los enlaces de Crear/Editar tienen `data-turbo-frame="_top"` y no usan el diálogo disponible | Dirigir las acciones al frame `language_modal` | Nuevos specs de request y Chrome |
| IDI-019 | P1 | `_form.html.erb` fija `turbo:false` mientras las respuestas exitosas incluyen `turbo_stream.update "language_modal"` | Enviar formularios de modal mediante Turbo; conservar modo HTML independiente | Crear/editar vía Turbo y fallback sin JS |
| IDI-020 | P2 | Cancelar navega al listado desde el modal, con riesgo de perder los filtros y contexto | Cancelar cierra el diálogo sin navegación | Browser Escape/cancelar |
| IDI-021 | P2 | `language_modal` no incluye la acción `modal#trap` que sí existe en otras modales | Trampa de foco, Escape, cierre por fondo y retorno de foco | Chrome + auditoría manual |
| IDI-022 | P2 | Errores 422 al editar no tienen prueba del flujo dentro del frame | Renderizar 422 HTML con errores individuales dentro del mismo modal | Request y Chrome |
| IDI-023 | P3 | El formulario pequeño se muestra en un panel más amplio de lo necesario | Diálogo centrado y compacto, adaptable y con título/botón Cerrar | Chrome y revisión manual |

**Contratos protegidos:** Pundit, validaciones del modelo, idioma predeterminado, notificaciones, SweetAlert2, traducciones es/en/ko y rutas HTML normales. En un error 422 no se deben perder los datos introducidos ni cerrar el diálogo. Los cambios realizados con filtros activos deben conservar su contexto. Editar desde detalle debe actualizar la información visible.

**Aceptación:** comprobar el SHA publicado con Languages CI (RSpec, Chrome, RuboCop, I18n/YAML); comprobar el CI global y registrar errores externos sin modificar módulos vecinos. Inspección visual manual, 320/390/768/1440, zoom 200 %, teclado y lector de pantalla pendientes hasta contar con un navegador accesible.

### Reauditoría de modal — Evidencia y límites

- **IDI-018**: links Crear/Editar usan el frame `language_modal` desde listado y detalle; requests y navegador **PASARON**.
- **IDI-019**: el formulario dentro del modal usa Turbo; el formulario de página independiente conserva envío HTML. Creación y actualización dentro del diálogo **PASARON**.
- **IDI-020**: Cancelar es botón de cierre del modal, no enlace de navegación; Chrome verificó cierre mediante Escape sin abandonar el listado. Clic específico en Cancelar pendiente de inspección manual.
- **IDI-021**: se habilitó trampa de foco `keydown.tab->modal#trap` como en otras pantallas del sistema. Chrome probó Escape; comprobación con lector de pantalla y recorrido completo de Tab **PENDIENTE**.
- **IDI-022**: errores HTTP 422 se devuelven en HTML dentro del mismo frame; solicitudes y Chrome **PASARON** sin descartar datos.
- **IDI-023**: ancho máximo 36rem con botón Cerrar, título, ayuda contextual y scroll del overlay. Validación funcional en Chrome **PASÓ**; inspección estética visual manual **PENDIENTE**.
- **Integridad adicional:** el detalle puede actualizar su información visible tras editar gracias al Turbo Stream `language_detail_panel`, sin afectar el listado cuando el destino no existe.
- **Frontera:** auditoría exclusivamente de Idiomas y su integración modal. Hallazgos externos del CI global se registrarán con sus propietarios, no se corregirán en este expediente.

**No se declara el módulo cerrado** hasta contar con la puerta global, accesibilidad verificable y revisión visual manual. Las pruebas focalizadas sí acreditan el flujo funcional de los nuevos modales en el SHA de implementación.

## Auditoría de densidad y proximidad de acciones — 2026-11-09

**Alcance estricto:** tamaño y distribución del modal de `new/edit` y ubicación de «Nuevo idioma» respecto de los filtros en `/admin/languages`. No se revisaron permisos, impuestos, Clientes u otros módulos.

**Procedimiento:** inspección estática de ERB/CSS con criterios AI Dev Suite (`impeccable-audit`, `ui-ux-pro-max` y `ponytail-engineering`). Los ejecutables externos no se usaron.

| ID | Prioridad | Evidencia | Adecuación | Regresión |
|---|---|---|---|---|
| IDI-024 | P3 | El panel tiene `max-w-xl` y `width: min(100%, 36rem)`; en escritorio limita el espacio disponible | Ampliar a `max-w-2xl` y `42rem`, manteniendo ancho adaptable a móvil | Chrome mide el ancho real a 1280 px |
| IDI-025 | P3 | `.languages-editor__fields > :first-child` ocupa toda la fila, generando tres filas de cuatro campos dentro del modal | Usar cuadrícula de dos columnas y dos filas para formulario modal en escritorio; una columna debajo de 640 px | Chrome comprueba columnas a 1280 y 390 px |
| IDI-026 | P3 | «Nuevo idioma» está alineado con el encabezado principal, visualmente separado de la búsqueda | Colocar la acción dentro del panel de filtros, junto a su encabezado; conservar autorización y `language_modal` | Requests verifican ubicación y Turbo Frame; Chrome verifica botón visible |
| IDI-027 | P3 | CSS usaba `.language-modal-panel` pero el panel real es `.languages-modal-panel`; la regla de ancho podía quedar inactiva | Unificar el selector CSS con la clase real del modal | Chrome mide ancho y columnas reales |

**Criterios de aceptación:** sin doble botón, sin desbordamiento horizontal del modal a 390 px, controles accesibles y espaciado consistente con Delta POS. La altura se reduce por distribución de filas; no se garantiza un número de píxeles de alto sin medición. Las rutas, la validación y las traducciones del modal permanecen intactas.

**Estado:** adecuaciones implementadas y CI focalizado **APROBADO** sobre `04e0c07bb69bb6cf28d700b4e9169ad907c5408b`; **96 ejemplos RSpec, 0 fallos**, incluidas pruebas con Chrome a 1280/390 px. RuboCop e integridad I18n también **APROBARON**. [Languages CI #42759737811](https://github.com/AliRodri1992/sales_point/actions/runs/42759737811). CI global del commit **CANCELADO** por commits concurrentes en la misma rama; inspección visual manual de accesibilidad/zoom todavía **PENDIENTE**. **NO CERRADO FORMALMENTE**.


## Auditoría correctiva de proximidad — IDI-028 (2026-11-09)

**Alcance:** exclusivamente la posición del botón «Nuevo idioma» respecto al panel de filtros en `/admin/languages`.

| ID | Prioridad | Hallazgo confirmado | Corrección | Aceptación |
|---|---|---|---|---|
| IDI-028 | P3 (UX) | La adecuación anterior IDI-026 colocó por error «Nuevo idioma» **dentro** del panel `.languages-filters`, aunque se había pedido ubicarlo **un poco arriba** del panel. | Acción en `.languages-actions-bar` como hermana anterior inmediata de `section.languages-filters`, alineada a la derecha con margen inferior de `0.625rem` (10 px). El encabezado del panel conserva solamente «Filtros de idiomas». | Request spec verifica DOM exterior, botón único y destino Turbo; Chrome verifica que el botón quede 0–16 px encima del panel y alineado con su borde derecho. |

**Invariantes:** el botón sigue protegido por `policy(Language).create?`; el destino continúa siendo el Turbo Frame `language_modal`; no se alteran rutas, controladores, modelo, textos ni las modales de creación/edición. El formulario de filtros mantiene su comportamiento automático y accesible.

**Método:** auditoría del código con criterios de AI Dev Suite (`impeccable-audit`, `ui-ux-pro-max`); no se ejecutaron sus CLIs externas. **Estado:** corrección **IMPLEMENTADA Y VERIFICADA** en `62f14bbbd4f17ebb0128a9df43b2e32ea5179480`. [Languages CI #42760889246](https://github.com/AliRodri1992/sales_point/actions/runs/42760889246) **APROBÓ**: 96 ejemplos RSpec, 0 fallos (incluido Chrome con verificación de posición); RuboCop y la integridad de traducciones también aprobaron. CI global del mismo commit aún pendiente en el momento de registrar la evidencia. La revisión visual manual, zoom 200 % y lector de pantalla continúan **PENDIENTES**, por lo que la auditoría **NO ESTÁ CERRADA FORMALMENTE**.

## Corrección de alineación de descripción y acción — IDI-029 (2026-11-09)

**Hallazgo IDI-029 (P3, UI):** ubicar «Nuevo idioma» en una barra independiente justo encima del panel de filtros dejó el subtítulo «Administra los idiomas disponibles en Delta POS.» aislado arriba del botón, alterando la jerarquía vertical. La necesidad expresada es mantener el subtítulo **en su ubicación habitual inmediatamente bajo el título** y presentar el botón a la **derecha, en esa misma fila**. Ambos deben permanecer **fuera del panel de filtros**.

**Corrección:** `languages-description-row` agrupa subtítulo y enlace; se eliminó la barra separada `languages-actions-bar`. La fila está alineada verticalmente, conserva el enlace con permisos Pundit y destino `language_modal`, y permite ajuste flexible en pantallas pequeñas. El encabezado sigue inmediatamente antes del panel de filtros.

**Verificación añadida:** un request spec comprueba estructura, traducción del subtítulo, botón único y separación del panel; un escenario Chrome comprueba centros verticales coincidentes, proximidad al panel, alineación a la derecha y apertura del modal. No se alteraron formularios, modelos, controladores ni traducciones.

**Estado:** cambio preparado; CI focalizado y revisión visual manual pendientes. Se mantiene **NO CERRADO** hasta verificar los resultados.


## Auditoría integral de revalidación — 2026-11-10

**Alcance:** `/admin/languages` listado, filtros, orden/paginación, show, modales new/edit, eliminación, selector de idioma, reglas de modelo, Pundit, persistencia de traducciones y CI. **Método:** lectura cruzada de ERB/CSS/Stimulus/Rails, modelos, políticas, tareas, specs, expediente y logs GitHub Actions; consulta de texto de la pestaña autenticada abierta `http://localhost:3000/admin/languages` (3 idiomas). Procedimientos metodológicos AI Dev Suite `impeccable-audit`, `ui-ux-pro-max` y `ponytail-engineering`. **No se han ejecutado sus CLIs externas**, ni se controló el navegador con clicks o captura de pantalla.

**SHA base de la inspección del código:** `b09ea4c4152fed58a0dee313603d4c154149cf75`; el HEAD de `feature/fixes` recibe commits paralelos de otros módulos. El hallazgo IDI-029 no se reabre: la estructura en `index.html.erb` coloca el subtítulo y el botón «Nuevo idioma» en la misma fila mediante `.languages-description-row`, **fuera** de filtros. El código del modal es compacto (42rem, 2 columnas >=640px, 1 columna móvil).

### Hallazgos de esta auditoría

| ID | Prioridad | Tipo / evidencia | Impacto y adecuación propuesta | Estado |
|---|---|---|---|---|
| **IDI-030** | **P2** | **Defecto confirmado en código:** `app/views/admin/languages/_row_actions.html.erb` envía DELETE a `admin_language_path(language)` **sin** `request.query_parameters`, mientras `Admin::LanguagesController#destroy` invoca `load_languages` y el Turbo Stream reemplaza `languages_list`. En contraste, new/edit sí pasan parámetros de consulta. | Si se elimina desde una lista filtrada/paginada, se recompone una lista no filtrada y el panel de búsqueda/estado queda desincronizado. Conservar y validar filtros/orden/página en DELETE, reajustar página si desaparece la última fila y añadir request+Chrome regression. | **ABIERTO** |
| **IDI-031** | **P2** | **Defecto de navegación fundamentado en código:** `ApplicationHelper#sort_link` y `PaginationHelper#pagination_link` enlazan a `languages_list` sin `data-turbo-action=\"advance\"` ni un `turbo-action` del frame. La búsqueda está en un formulario fuera del frame y sus campos `sort/direction` se generan solo con el GET de la página completa. | Orden y página cambian dentro del frame pero el historial/URL y los campos de filtro pueden no reflejarlo; recarga y atrás/adelante pueden perder estado. Mantener un origen de verdad para parámetros y verificar historial y búsqueda tras ordenar/paginar con Chrome. | **ABIERTO** |
| **IDI-032** | **P2** | **Defecto de guardas en controlador compartido:** `app/javascript/controllers/modal_controller.js#close` ejecuta `hide()` para Escape sin verificar `this.isOpen`. El layout conecta `keydown.esc@window` en `language_modal`, `category_modal` y `unit_of_measure_modal` simultáneamente. | Un Escape puede ejecutar `hide()` en instancias cerradas, cambiar `overflow-hidden` y mover el foco al primer enlace; el efecto final depende del orden de callbacks. Introducir guarda `isOpen`, evitar cierres duplicados y probar restauración de foco del modal Idiomas sin regresiones en modales vecinos. **No se ha reproducido manualmente.** | **ABIERTO, impacto inferido del código** |
| **IDI-033** | **P2** | **Riesgo de coherencia en desarrollo:** `config/environments/development.rb` usa `:memory_store`; `Translate.cache_revision` usa `Rails.cache` y estado local para invalidación entre procesos. Producción usa `:solid_cache_store`. | Si web y Sidekiq/u otros procesos comparten traducciones en desarrollo, una modificación en uno no se propaga mediante el cache local del otro. Establecer cache compartido en entornos multi-proceso o invalidación independiente y prueba entre procesos. **No se observó fallo real.** | **ABIERTO, riesgo condicionado al despliegue** |
| **IDI-034** | **P2** | **Riesgo de pérdida de personalizaciones:** `translations:load` llama a `Translate.load_from_file`, que ejecuta `update!(value: value.to_s)` incondicionalmente para cada clave hallada. | Reimportar archivos YAML reemplaza overrides actuales en PostgreSQL. Definir política explícita (no sobrescribir por defecto, modo forzado/dry run) y pruebas para conservar overrides. La importación independiente de extremo a extremo sigue sin verificarse. | **ABIERTO** |
| **IDI-035** | **P3** | **Pulido UX, no defecto funcional:** con 3 idiomas renderizados el listado todavía ofrece selector de 5/10/15/25/50 registros. | Se puede ocultar control de tamaño/paginación cuando no aporta valor, manteniendo soporte al crecer el catálogo y la preferencia por usuario. | **RECOMENDACIÓN** |
| **IDI-036** | **P2** | **Brecha de pruebas:** las specs actuales cubren éxito de create/edit, error 422, Escape, filtrado y modal a 390px, pero no DELETE bajo filtros, recarga/atrás tras ordenar, permisos denegados, foco restaurado tras Esc/cancelar, 320/768/1440, zoom 200% ni lectores de pantalla. | Añadir regresiones por riesgo antes de declarar el módulo cerrado. No atribuir una verificación manual o WCAG AA que no se ejecutó. | **ABIERTO** |

### Controles que sí constan implementados

- Autorización Pundit por acción (catalog policy), autenticación y control de estatus de cuenta.
- Locale activo restringido a `I18n.available_locales`; `Language.selectable` excluye idiomas inactivos/retirados; código inmutable; idioma predeterminado no se puede desactivar ni retirar mediante validaciones.
- Modal Turbo de create/edit con errores debajo de campos, cierre por Escape y botones Cancelar; opción HTML independiente; selector Delta sin buscador para estado; i18n es/en/ko.
- Filtros automáticos con debounce, chips de filtros activos, listado responsive y mensajes diferentes para catálogo vacío/sin coincidencias.
- Esquema PostgreSQL con índice único activo en `languages.code` e índice único activo para `translates(language_id,key)`.

### Verificaciones independientes y puerta de cierre

- **Último Languages CI focalizado consultado:** [#42764652306](https://github.com/AliRodri1992/sales_point/actions/runs/42764652306) en SHA `bf38d06877...`: **3 jobs verdes**, incluidos **96 ejemplos, 0 fallos**, RuboCop e I18n. Es evidencia de ese SHA, no prueba todos los commits posteriores de otros módulos.
- **CI global del HEAD inspeccionado:** [#42765356138](https://github.com/AliRodri1992/sales_point/actions/runs/42765356138) SHA `b09ea4c415...`: **no aprobado** por una prueba de rendimiento N+1 de **Clientes** (`spec/performance/n_plus_one_scaling_spec.rb:51`, `expected >=1, got 0`); seguridad, RuboCop, auditoría I18n/YAML y migraciones+semillas **aprobaron**. No atribuir el fallo de Clientes a Idiomas.
- **Comprobación visual disponible:** lectura del contenido HTML/textual del navegador conectado en localhost, sin captura de pantalla ni inspección de tamaños/contraste renderizados y sin interacción de teclado. Las pruebas de Chrome de CI sí son ejecuciones reales automatizadas pero no acreditan lector de pantalla o toda la accesibilidad.
- **Criterios faltantes:** corregir o justificar IDI-030/031 y la guarda de modal, blindar importaciones/invalidación multi-proceso, añadir pruebas y pasar CI global más revisión visual/teclado/zoom/lector de pantalla. No reconstruir base de datos ni tocar Clientes dentro de Idiomas.

**Estado formal de la auditoría: HALLAZGOS ABIERTOS — NO CERRADO.** Esta reauditoría es diagnóstica: **no se han modificado archivos funcionales ni se ha fusionado ninguna rama**.

## Implementación de los hallazgos IDI-030 a IDI-036 — 2026-11-10

**Rama:** `feature/fixes`. **Alcance:** Idiomas y dependencias directas (controlador compartido de modales y configuración de caché de desarrollo). Se preserva el encabezado: subtítulo y botón «Nuevo idioma» en la misma fila, fuera de filtros.

| ID | Adecuación incorporada | Prueba / condición de aceptación |
|---|---|---|
| IDI-030 | La acción DELETE transmite `request.query_parameters`; la respuesta Turbo Stream recupera la lista con filtros/orden/página y `paginate` limita la página efectiva si se elimina su última fila; la redirección en fallos conserva también los filtros. | Request: eliminación con búsqueda/estado/orden y recálculo de página. Browser: desaparición del registro sin perder controles. |
| IDI-031 | Los enlaces de orden/paginación **solo en Idiomas** usan `data-turbo-frame="_top"`, promoviendo navegación normal Turbo Drive y sincronizando URL, búsqueda y filtros (sin modificar helpers compartidos). | Request: verificar enlaces, Browser: ordenar y volver atrás. |
| IDI-032 | `modal_controller.js` ignora Escape y clic exterior cuando el modal está cerrado; no vacía marcos ni roba foco de otros componentes. | Browser: Escape en búsqueda cerrada, Cancelar en modal abierto y devolución de foco. |
| IDI-033 | `config/environments/development.rb` usa `:redis_cache_store` con `REDIS_URL` y namespace exclusivo, aprovechando Redis disponible en `docker-compose.dev.yml`. Rails y Sidekiq comparten el token de revisión de traducciones. | Modelo: lectura de una revisión publicada en caché compartida simulada. **Pendiente:** prueba real entre procesos web/Sidekiq en entorno de desarrollo conectado. |
| IDI-034 | `Translate.load_from_file` preserva valores existentes; únicamente `overwrite: true` los reemplaza. Permite `dry_run: true`. El Rake task expone `OVERWRITE=1`, `DRY_RUN=1`. Los seeds respetan overrides persistidos. | RSpec: primera importación, override intacto, reemplazo explícito y dry run sin escrituras. |
| IDI-035 | Selector «Mostrar» y enlaces de paginación se ocultan si hay como máximo el tamaño mínimo de página y solo una página de resultados, manteniéndolos al crecer el catálogo. | Request: catálogo pequeño y página con más registros; Browser responsive. |
| IDI-036 | Nuevos request specs: permisos denegados, DELETE con filtros, navegación, paginación reducida y pequeña. Chrome: eliminación filtrada, ordenación+historial, Escape/Cancelar con foco y anchos 320/768/1440. | Ejecutar Languages CI completo; contraste visual/lector de pantalla y zoom al 200 % **requieren validación manual**, no sustituidos por specs. |

**Uso de importación:**
```bash
bin/rails translations:load                 # Importa claves que aún no existen; conserva personalizaciones
DRY_RUN=1 bin/rails translations:load       # Recorre los archivos sin escribir en PostgreSQL
OVERWRITE=1 bin/rails translations:load     # Reemplaza explícitamente los valores existentes con YAML
```

La importación forzada puede sobrescribir personalizaciones; usar solo después de respaldo y revisión del archivo. El modo sin `OVERWRITE` no modifica los overrides.

**Estado de aceptación:** cambios de código y regresiones preparados para CI en el momento de escribir; **NO declarar aprobados** RSpec, RuboCop, migraciones ni revisión visual antes de verificar los resultados concretos. No tocar la prueba de rendimiento ajena de Clientes ni fusionar ramas hasta cumplir la puerta global.

### Cobertura adicional de integración (IDI-033/036)

Se incorporó una prueba para `Translate.cache_revision` con **dos instancias independientes de `ActiveSupport::Cache::RedisCacheStore`** y un namespace temporal. Con el servicio Redis disponible (`REDIS_URL`, en Languages CI), una instancia publica la revisión y otra la lee. La simulación con MemoryStore continúa probando la vía local. Las pruebas aisladas no sustituyen la prueba operativa con web y Sidekiq reales.

El flujo `.github/workflows/languages-ci.yml` ahora escucha también cambios en `modal_controller.js` y `config/environments/development.rb`, además de los archivos de Idiomas, para evitar regresiones inadvertidas.

**Evidencia:** pruebas y nuevo flujo pendientes de ejecución sobre el commit que incluya estos dos cambios. El requisito de validación visual manual con lector de pantalla y zoom al 200 % permanece abierto.

### Reauditoría tras implementación — evidencia del 10 de noviembre de 2026

- **IDI-030/031/032/034/035/036:** cubiertos por nuevos casos de solicitud, navegador Chrome y modelo; el commit `132e7d5637f8732f6f696ec24cf7450ef95357f8` aprobó [Languages CI #42811652479](https://github.com/AliRodri1992/sales_point/actions/runs/42811652479) con **110 ejemplos, 0 fallos**, RuboCop focal e integridad de traducciones aprobados.
- **IDI-033:** la ejecución anterior incluyó una prueba de dos clientes Redis independientes que comprueba la visibilidad de una revisión entre conexiones. Se mantiene **pendiente** prueba operativa entre dos procesos reales de aplicación/Sidekiq en el entorno local.
- **Preparación de semillas:** el primer CI global señaló `Style/RedundantReturn` en `db/seeds.rb`, corregido en `c1dec6f2cffd8399e43c8ae85bfc85cccc993b44`. El workflow Languages CI incorpora ahora también `db/seeds.rb` y `config/environments/development.rb` en RuboCop focal para que no se repita este vacío de cobertura.
- **CI global:** no se confunde éxito focal con aceptación global. Con anterioridad, la puerta general estuvo bloqueada por un test de rendimiento N+1 de Clientes; el resultado final del nuevo CI global debe verificarse por separado.
- **Aceptación visual:** pruebas automatizadas Chrome a 320, 390, 768, 1280 y 1440 px; la inspección visual humana con zoom al 200 %, contraste real, teclado completo y lector de pantalla permanece **PENDIENTE**.

**Estado:** los hallazgos IDI-030 a IDI-036 tienen adecuación de código y cobertura focal verificada en el SHA indicado; **NO CERRADO FORMALMENTE** hasta que pasen las puertas restantes en el SHA final. Sin fusiones.


## Reauditoría posterior a IDI-030–036 — 2026-11-10

**Rama inspeccionada:** `feature/fixes`, commit de partida `db8e44d07df1d95d7e1d9d8054ec014e155b1404` y sus dependencias del catálogo. **Método:** revisión del código fuente ERB/Ruby/Stimulus, políticas, asociaciones/soft-delete, specs y resultados GitHub Actions. Se consultó el contenido textual de la pestaña abierta en `http://localhost:3000/admin/languages` (3 idiomas), sin interactuar con controles ni efectuar mediciones de contraste/zoom o lector de pantalla. Procedimientos AI Dev Suite `impeccable-audit` y `ponytail-engineering`; **no se ejecutó el CLI externo de Impeccable**.

### Revalidación de hallazgos anteriores

- **IDI-030:** `_row_actions.html.erb` conserva `request.query_parameters` en DELETE; el listado se reconstruye con filtros. La paginación limita internamente `@current_page` cuando el resultado disminuye.
- **IDI-031:** enlaces de orden y paginación usan `frame: '_top'`, de modo que la navegación mantiene los controles de filtro y la URL sincronizados.
- **IDI-032:** `modal_controller.js` ya protege los cierres manuales y clic exterior mediante `isOpen`; la prueba Chrome incluye foco tras Escape/Cancelar.
- **IDI-033:** desarrollo usa caché Redis compartida; hay prueba con dos clientes Redis, **pero no** ensayo operativo entre procesos Rails/Sidekiq separados.
- **IDI-034:** importación `Translate.load_from_file` no modifica registros existentes por defecto; seeds preservan valores; `OVERWRITE=1` habilita reemplazo y `DRY_RUN=1` evita escritura.
- **IDI-035:** el selector «Mostrar» se omite para un catálogo global de hasta cinco idiomas (salvo necesidad de varias páginas); la condición actual no considera si un filtro reduce el resultado a pocos registros.
- **IDI-036:** cobertura añadida de permisos, validaciones, filtros, navegación, cierre/foco y anchos 320/390/768/1280/1440. Se mantienen sin validar manualmente lector de pantalla, zoom 200% y contraste.
- **IDI-029:** el título mantiene el subtítulo y botón «Nuevo idioma» en `.languages-description-row`, **misma fila en escritorio y fuera del panel de filtros**. No rediseñar esa disposición salvo nuevo requisito.

### Hallazgos nuevos

| ID | Prioridad | Tipo y evidencia de código | Riesgo / adecuación recomendada | Estado |
|---|---|---|---|---|
| **IDI-037** | **P2** | **Desincronización reproducible por lógica:** `db:seed` carga las claves YAML a `translates`. `i18n_database_backend.rb` da prioridad a PostgreSQL sobre YAML. Después, `db/seeds.rb#persist_translation` y `Translate.load_from_file(overwrite: false)` dejan intactos **todos** los valores existentes, incluso los que son simples copias de un YAML anterior. | Un cambio de traducción distribuido por código no aparecerá para las claves existentes al sembrar/importar normalmente. Diferenciar traducción base vs. override personalizado (procedencia/hash/estado) y sincronizar solo las bases no personalizadas, conservando overrides. Añadir integración que cambie YAML y verifique I18n tras `db:seed` y recarga. | **ABIERTO, confirmado por rutas de código; requiere test E2E** |
| **IDI-038** | **P3** | `_list.html.erb` muestra paginación/selector si `unfiltered_count > TablePagePreference::OPTIONS.min` aunque `total_count` filtrado sea 1. | Un filtro muy restrictivo sigue mostrando «Mostrar 5/10/15/25/50» sin aportar utilidad. Ajustar visibilidad al resultado efectivo sin perder preferencias. | **ABIERTO (UX)** |
| **IDI-039** | **P2** | `Admin::LanguagesListing#apply_sorting` ordena únicamente por `name`, `code` o `status`. `status` tiene muchos empates, y los nombres también pueden repetirse; no hay desempate estable. | PostgreSQL no garantiza orden relativo de filas empatadas; al paginar pueden cambiar posiciones. Añadir desempate `id` y specs con registros del mismo estado/nombre en varias páginas. | **ABIERTO, riesgo confirmado de orden no determinista** |
| **IDI-040** | **P2** | `Admin::LanguagesController#destroy` usa `update(deleted_at: Time.current)` y no `destroy`, por lo que `Language.has_many :translates, dependent: :destroy` no se ejecuta. `languages.code` tiene índice único parcial en registros activos y `translates` referencia `language_id`. | Retirar y registrar otra vez el mismo código crea un nuevo ID; las traducciones del registro antiguo no se reasignan automáticamente. Definir conservación/restauración de traducciones y comportamiento de reactivación, y añadir pruebas de retiro/re-registro con overrides. **No realizar borrado masivo sin política de retención.** | **ABIERTO, comportamiento de lifecycle no cubierto** |
| **IDI-041** | **P2** | `index.html.erb` genera `hidden_field_tag :per_page` (id `per_page`) cuando hay parámetro explícito; `_list.html.erb` también genera `select_tag :per_page` (mismo id) cuando hay paginación. | IDs HTML duplicados en ese escenario; el `label for="per_page"` puede apuntar al campo oculto en lugar del selector, dificultando accesibilidad y automatización. Asignar id exclusivo al campo oculto; probar `per_page=5` con >5 idiomas. | **ABIERTO, confirmado por ERB** |
| **IDI-042** | **P3** | `LanguagesListing#paginate` ajusta `@current_page` cuando la última fila se retira, pero DELETE solo actualiza `languages_list` por Turbo Stream, sin actualizar `page` en la URL. | La pantalla puede mostrar la página anterior correctamente mientras la barra de dirección conserva una página ya fuera de rango. Ajustar historial con URL canónica o redireccionar si fue necesario reducir la página; prueba Chrome de borrado de la última fila de la última página. | **ABIERTO** |

### Evidencia CI y límites

- [Languages CI #42812845652](https://github.com/AliRodri1992/sales_point/actions/runs/42812845652) sobre commit `871f371006c7ded8043b9335c8e9c34335a520bd`: **110 ejemplos RSpec, 0 fallos**, 3 jobs **APROBADOS** (Chrome/request/model, RuboCop focal, integridad de locales). Comparación hasta `41afb15dbcb4c9b136a9888db970813a1669579a`: **17 archivos modificados, ninguno de Idiomas o sus dependencias directas**. No extrapolar automáticamente a un HEAD futuro.
- [CI global #42813710970](https://github.com/AliRodri1992/sales_point/actions/runs/42813710970), commit `db8e44d07df1d95d7e1d9d8054ec014e155b1404`: **NO APROBADO**. RuboCop: 17 infracciones en archivos de Productos; seguridad: Brakeman sin alertas, pero falla por error de parseo de `app/views/admin/products/_filters.html.erb:116`; RSpec/prepare: error de seeds de Productos por categoría inválida. Estos fallos **no acreditan un defecto de Idiomas**, pero impiden el cierre de la puerta global.
- No se ejecutaron nuevas specs en esta reauditoría; las cifras citadas corresponden a ejecuciones verificadas de GitHub Actions. Tampoco se validó lector de pantalla o zoom 200 %, ni una sesión operativa web/Sidekiq real. No se modificaron modelos, vistas, migraciones ni datos durante la auditoría.

**Estado de esta reauditoría: IMPLEMENTACIONES ANTERIORES REVALIDADAS EN CÓDIGO, SEIS HALLAZGOS NUEVOS ABIERTOS (IDI-037–042) Y ACEPTACIÓN GLOBAL PENDIENTE. NO CERRADO.**


## Implementación correctiva — IDI-037 a IDI-042 (2026-11-10)

**Alcance:** Delta POS, rama `feature/fixes`, cambios de código y pruebas focalizadas sin fusionar ramas. Se conserva sin cambios la disposición del encabezado: «Administra los idiomas disponibles en Delta POS.» y «Nuevo idioma» en la misma fila y fuera de filtros.

| ID | Adecuación realizada | Aceptación automatizada |
|---|---|---|
| **IDI-037** | Migración `20261110170000_add_yaml_value_to_translates` añade la columna opcional `translates.yaml_value` como referencia de la última versión YAML. La importación y `db:seed` comparten `Translate.load_from_file`: si `value == yaml_value` (entrada sin personalizar), las actualizaciones de YAML modifican ambos; en caso contrario, solo actualizan la referencia de origen y **preservan la personalización**. `OVERWRITE=1` sustituye explícitamente el valor y el origen, `DRY_RUN=1` no escribe. Las filas históricas con `yaml_value = NULL` no se sobrescriben en su primera sincronización para evitar pérdidas irreversibles: se establece el origen y se requiere revisión manual si divergen. | RSpec de primera importación, actualización de base, override, legado y dry-run. Carga de semillas usa exactamente el mismo importador. |
| **IDI-038** | El footer de tamaño de página se muestra según `total_count` efectivo (tras filtros), no `unfiltered_count`. | Request spec: un catálogo grande filtrado a un resultado no muestra el selector. |
| **IDI-039** | El `ORDER BY` de Idiomas utiliza `id ASC` como desempate para todo ordenamiento. | Request spec: compara los códigos paginados con consulta determinista ante estados repetidos. |
| **IDI-040** | Si «Nuevo idioma» usa un código previamente retirado, la operación **reactiva el registro histórico** y conserva su ID, `translates`, referencias y auditoría; permite actualizar nombre, bandera y estado. Se conserva validación y autorización existentes; el modelo ignora bajas lógicas en unicidad activa. Se bloquea reactivación con datos inválidos. | Model/request specs: reactivación con traducciones y protección frente a duplicados/invalidaciones. No hay borrado masivo ni reclasificación silenciosa de claves. |
| **IDI-041** | El input oculto para enviar `per_page` usa ID exclusivo `languages_filter_per_page`, mientras el selector visible conserva `id=per_page` y su label. | Request spec: IDs únicos y label asociado al campo correcto con `per_page=5`. |
| **IDI-042** | Al limitar `page` después de eliminar la última fila, la respuesta renderiza `languages-page-state` con URL canónica. Stimulus actualiza `history.replaceState` sin recargar la lista; funciona también con URLs de página fuera de rango en GET. La URL usa una lista blanca de origen y pathname y elimina `page` anterior antes de reconstruirlo. | Request spec del URL canónico y Chrome de eliminación en última página con URL/paginación sincronizadas. |

### Condiciones de seguridad y datos

**La migración no modifica contenidos existentes.** Las filas previas sin `yaml_value` se tratan de manera conservadora hasta su primer paso por el importador: *no hay manera fiable de distinguir una traducción previamente importada de una modificación manual si no existe una referencia histórica*. Se puede forzar sustitución únicamente mediante `OVERWRITE=1 bin/rails translations:load` después de revisar respaldos, y el comando `DRY_RUN=1 bin/rails translations:load` sigue siendo solo lectura.

La baja lógica de `languages` no purga traducciones. La reactivación por un alta del mismo código utiliza el ID antiguo; no duplica registros ni modifica `users.language_id`. La reactivación necesita las mismas comprobaciones Pundit del alta.

**Punto de aceptación:** resultados del CI focalizado, CI global, migraciones en base limpia, pruebas de Chrome, inspección visual/teclado/zoom 200 % y lector de pantalla deben verificarse y registrarse antes de dar cierre definitivo. No afirmar que las últimas puertas pasaron antes de consultar los runs correspondientes.

## Auditoría transversal I18n — 2026-11-22

- Base: `069284a17ab1c9a3f11179c09c1e4d30efca256b`, rama `feature/fixes`.
- Alcance: exclusivamente traducciones de todos los módulos y controles de regresión, sin cambios de autorización, datos de negocio ni diseño.
- Estado: correcciones locales verificadas por auditoría estática; verificación Rails/CI y revisión visual pendientes.

| ID | Prioridad | Hallazgo y adecuación | Evidencia |
|---|---|---|---|
| I18N-001 | P1 | Siete claves usadas ausentes en los tres locales; añadidas o trasladadas a su ámbito correcto. | Auditor de referencias y RSpec de resolución. |
| I18N-002 | P1 | La paridad no detectaba ausencias comunes; se auditan referencias literales de Rails y claves relativas de vistas. | `test/audit_i18n_test.py` y auditor estricto. |
| I18N-003 | P1 | Diez claves por idioma se interpretaban como booleanos; ahora se delimitan con comillas. | Carga YAML estricta y RSpec. |
| I18N-004 / I18N-005 | P2 | `new_sale` nulo y `save_changes` concatenado en inglés; separados y corregidos. | Auditor de tipos/vacíos y RSpec. |
| I18N-006 | P2 | 243 conflictos entre archivos; se alinearon los valores con la última definición efectiva de Rails, sin cambiar el texto efectivo de otras claves. | Comparación antes/después de los catálogos y auditor de conflictos. |
| I18N-007 | P1 | Request specs podían comparar dos mensajes ausentes; ahora exigen resolución y mensajes esperados en los tres idiomas. | RSpec de altas, edición y baja. |

Validación local: 282 archivos YAML, 5,388 claves por idioma, 2,594 referencias literales, cero hallazgos del auditor estricto; cuatro pruebas Python sin fallos. Ruby y Docker no están disponibles en el entorno de trabajo: RSpec, RuboCop, Brakeman, Bundler Audit, `i18n-tasks health` y auditoría del registro modular requieren CI o un entorno Rails. La revisión semántica exhaustiva, claves dinámicas no enumeradas, formatos regionales y renderizados reales siguen pendientes. No se escribió en PostgreSQL; el importador conserva los overrides mediante `yaml_value`.

## IDI-043 — Encabezado y título de pestaña compartidos (2026-11-22)

Base `f10b79d59a889e215ab91aed88ff68cd5fc6004d`, `feature/fixes`. El listado usa
el contexto localizado «Catálogos» y el encabezado común de los cuatro catálogos;
Nuevo idioma conserva su posición junto al subtítulo. Las vistas HTML de listado,
alta, edición y detalle muestran `Delta POS | Idiomas` (nombre localizado), incluso
si una vista aporta un título de registro. Contrato y pruebas compartidas en
`catalog_presentation_spec` / `catalog_presentation_browser_spec`; seguimiento de
validación en **CATEGORIES-043**. Se conserva la política de overrides de I18n.


## IDI-044 — Listado alineado con Categorías (2026-11-22)

**Base:** `fe96a7fb3c1d6719c1cb7438aa1d5966dc9af716`, `feature/fixes`.
Alcance solicitado: diseño completo de los listados de Categorías, Productos,
Idiomas y Unidades de medida. Sin cambios de modelos, controladores o permisos.

El listado adopta el ancho, encabezado, filtros, tabla/tarjetas, acciones y pie de
Categorías. Se mantienen banderas, idioma predeterminado y sus restricciones. El
pie común también se muestra en catálogos pequeños con resultados, igual que en
Categorías. La limpieza del CSS conserva los estilos específicos del editor, modal
y detalle, incluida la etiqueta de códigos.

Los tres catálogos adaptados ofrecen ordenamiento desde tarjetas móviles mediante
un `details` nativo con enlaces GET; conserva filtros y tamaño de página, y reinicia
la página al cambiar el orden. El parcial de paginación conserva el frame propio
de cada módulo, IDs exclusivos y etiquetas asociadas, ventana compacta y controles
de 44 px para enlaces/acciones. Nuevos textos equivalentes en es/en/ko.

Regresión request inicial reproducida (seed 61402); contrato compartido y matriz
de 48 páginas es/en/ko aprobados: 5 ejemplos, 0 fallos (seed 11945). Capturas
previas de los cuatro listados en 1440/390 px: 1 escenario aprobado (seed 18301),
`tmp/capybara/catalog-list-before-*.png`. Verificación final y CI pendientes.
No se certifica el cierre de hallazgos anteriores del módulo.

**Resultado local de la adecuación:** 221 ejemplos, 0 fallos (seed 38465), con
requests de los cuatro catálogos, paginación, títulos, filtros avanzados y flujos
Chrome de alta/edición/eliminación, modales y tarjetas responsive. La primera
ejecución detectó seis expectativas incompatibles con el nuevo layout/texto y
un fixture que dejaba el catálogo vacío; se corrigieron y se repitió la suite.

Después se reprodujo y corrigió el destino de enlaces tras Turbo (CATEGORIES-045):
62 ejemplos, 0 fallos (seed 1913), incluyendo helpers, matriz es/en/ko, navegación
móvil y regresión de actualización. Capturas definitivas de los cuatro listados
en es/en/ko, 320/390/768/1440 px: 1 escenario, 0 fallos (seed 53024), sin overflow
de página ni de las tablas desktop. Artefactos `tmp/capybara/catalog-list-after-*.png`
y paneles `tmp/capybara/catalog-listing-*.png`. Revisión independiente de UI y
rutas sin hallazgos pendientes; el estilo del detalle de Idiomas fue preservado.
I18n estricto: 291 archivos, 5,418 claves por idioma, 0 hallazgos de paridad.
Registro modular válido: 32 módulos / 28 recursos. CSS compilado correctamente
(con advertencia previa de `@position-try` del proveedor telefónico).
CI del SHA publicado y aceptación integral de hallazgos anteriores pendientes;
no se certifica accesibilidad exhaustiva con lector de pantalla o zoom manual.

**Verificación final de navegación:** 63 ejemplos, 0 fallos (seed 62874),
`tmp/catalog-list-navigation-final.log`. Incluye parámetros Unicode/`&`, página
única en query, actualización Turbo y navegación real en móvil. La generación
manual de href se sustituyó por opciones explícitas de `url_for`; Brakeman final
8.0.6: 0 errores y 0 advertencias (`tmp/catalog-list-security-final.log`). RuboCop:
8 archivos, 0 ofensas. Revisión independiente final sin hallazgos. El workflow de
Categorías ejecuta también los contratos compartidos y helpers de navegación.

## IDI-045 — Etiqueta compartida «Regresar» (2026-11-22)

Base `17f19d050f0043cd60355271c7556f74d38555bb`, `feature/fixes`.
A petición del usuario, `admin.catalog_design.back` cambia en español de
«Volver al listado» a «Regresar». Sus siete referencias cubren botones de
Categorías, Productos, Idiomas, Listas de precios y Promociones. Se conservan
los destinos y atributos Turbo; inglés/coreano conservan sus traducciones.
No se añaden claves, lógica, pruebas nuevas ni cambios de navegación.

Verificación: I18n estricto PASS, 291 archivos y cero hallazgos de paridad;
11 ejemplos existentes aprobados (seed 7302), cobertura de locales y páginas de
catálogo. La instancia local contenía además una traducción española legada
con el texto exacto anterior y yaml_value nulo; se actualiza únicamente esa
entrada mediante Translate para aplicar el rótulo e invalidar su caché,
conservando otros textos personalizados. CI del SHA publicado pendiente.

## Paridad del directorio de Idiomas con Promociones — 2026-11-28

- **IDI-020 · IMPLEMENTADO; VERIFICACIÓN EN CI PENDIENTE:** el índice de Idiomas conserva sus acciones, modal y selector propio, y adopta los patrones del directorio de Promociones: cuatro métricas reales (total, activos, inactivos, predeterminado), tarjeta de filtros con búsqueda y estado, panel Avanzados (código ISO exacto y predeterminado), filtros removibles, **Ordenar por** con Delta Select y botón de inversión de dirección, ayudas contextuales a la derecha de cada sección con Deltin y paginación con flechas anteriores/siguientes del mismo estilo de Promociones.
- **Fuentes de datos y autorización:** métricas basadas en `Language.not_deleted`, filtrado SQL parametrizado (código exacto), orden limitado a la whitelist existente; no se alteran políticas, persistencia de idiomas, protección del locale predeterminado ni aislamiento de solicitudes.
- **Actualización Turbo:** los chips y resultados se actualizan dentro del frame; los contadores globales se refrescan explícitamente después de alta, edición o retiro, sin mostrar controles de paginación cuando la búsqueda queda vacía.
- **Responsive:** ordenación disponible también en móvil (sustituye el antiguo menú móvil redundante); estilo de ayuda y controles conserva foco, ARIA y accesibilidad por teclado. Se mantienen las tarjetas móviles, el comportamiento de búsqueda con debounce y composición IME.
- **Pruebas:** cobertura añadida para filtros avanzados, menú de ordenación, Deltin, ausencia de paginación sin resultados, flechas con una página, Turbo y breakpoints. **No marcar VERIFICADO hasta comprobar RSpec, RuboCop, I18n y revisión visual real del SHA definitivo.**

## Cambio de contrato — YAML como fuente exclusiva de ejecución

Decisión del usuario: al iniciar Rails, navegar o cambiar idioma, resolver traducciones desde YAML. La tabla `translates` es respaldo; no participa en el lookup de I18n. Se elimina el inicializador de backend de BD y su invalidación de revisión en Redis. Se conservan los modelos, datos, importación explícita `translations:load` y semillas existentes. La selección de idioma sigue consultando su catálogo para disponibilidad y preferencias. No se implementa todavía la futura acción administrativa de sincronización. Los hallazgos históricos IDI-002 e IDI-003 reflejan el contrato anterior, ahora sustituido. Pruebas de regresión: `translate_spec` y `application_locale_spec`, con instrumentación SQL. Estado: implementado, pendiente de ejecución y CI.

## Restauración del backend PostgreSQL + YAML — 2026-11-29

**Decisión posterior a la sección histórica de YAML exclusivo:** restaurar
`config/initializers/i18n_database_backend.rb` sin devolver la carga completa
a cada navegación. PostgreSQL vuelve a preceder a YAML, con el backend de Rails
conservado como respaldo. El backend no accede a la BD durante el arranque,
comprueba revisión compartida (Redis mediante `Rails.cache`) como máximo cada
10 segundos por proceso y reconstruye la memoria solo si cambia dicha revisión.
Los callbacks de `Translate` y `Language` invalidan inmediatamente el proceso
que escribe y publican una nueva revisión tras commit. Si las tablas no existen
o la BD falla, conserva el último snapshot válido y YAML sigue disponible.

**Contrato de rendimiento:** una navegación no implica una recarga completa;
después de reiniciar Rails cada proceso hace una carga inicial al primer uso
si la BD ya está preparada. Los cambios efectuados en otro proceso pueden
tardar hasta 10 segundos en reflejarse en la interfaz. La caché compartida
depende del almacén Redis configurado en producción/desarrollo.

**Pruebas:** `spec/models/translate_spec.rb` comprueba prioridad de BD,
fallback después de borrado lógico, no consultar SQL en búsquedas repetidas,
cambio de revisión remoto y ausencia de esquema. **Estado: IMPLEMENTADO; la
verificación mediante RSpec, RuboCop y CI del SHA final sigue pendiente.**

## Administración de traducciones y respaldo (opción C)

Contrato posterior: YAML es fuente exclusiva de ejecución. Se retira el backend de BD restaurado en la sección anterior y su invalidación. Se amplía Idiomas con rutas miembro para directorio, sincronización incremental, historial, exportación y revisión de importaciones. Los permisos languages.translations.* exigen acceso a Idiomas; no se añade entrada al sidebar. La restauración descarga un YAML para revisión y despliegue, nunca modifica archivos activos. Los respaldos son globales al catálogo de idiomas, no por tenant. Pendientes: ejecutar RSpec, RuboCop, I18n, migraciones y verificar navegador y CI antes de cerrar.

Verificación inicial `57e8b2f`: I18n de paridad aprobado, seguridad global aprobada; RuboCop focalizado reportó 13 infracciones corregidas en seguimiento. Se añadió huella SHA-256 por clave (tipada), además de la huella del snapshot. La primera sincronización valida y completa las huellas de los registros históricos que todavía no las tengan; las posteriores solo procesan diferencias. El registro de Impuestos se ajusta exclusivamente en su metadato documental para desbloquear la auditoría de calidad, sin declarar su cierre.

## Traducciones — adecuación visual del submódulo

Reporte del usuario: la pantalla de traducciones carecía de la presentación esperada. Causa estática: el wrapper no activaba `.languages-directory-workspace` y se utilizaron clases genéricas en vez de contratos reales del catálogo. Se reaprovechan encabezado, métricas, filtros, orden, ayudas, tabla y paginación de Idiomas; CSS específico importado para pestañas, distribución, tarjetas móviles y estados. Se añaden pruebas de estilos computados y desbordamiento. Lectura de la pestaña local disponible; captura y comprobación visual real PENDIENTES. Estado IMPLEMENTADO, NO CERRADO.

## Homologación del hover de indicadores KPI — 2026-12-01

- **Alcance:** tarjetas KPI del módulo Idiomas en su pantalla de catálogo/resumen; los textos y métricas conservan sus contratos originales.
- **Tratamiento:** reutiliza `delta-kpi-hover`, patrón de Idiomas, con `border-color: #34d399` y `background-color: #f7fefb` al hover/focus visible; conserva sus estados seleccionados y sus permisos/navegación existentes.
- **Accesibilidad y UI:** las tarjetas que antes no eran interactivas no se convierten en enlaces; respeta `prefers-reduced-motion`. Incluido en `spec/views/shared/delta_kpi_hover_spec.rb`.
- **Estado:** IMPLEMENTADO EN CÓDIGO; validación en CI y comprobación visual responsive pendientes del SHA definitivo.

### Botón de filtros avanzados — homologación con Productos (2026-12-07)

Base `8fe15b3ba0952640d8902670a2a6b9040c9daa21`, rama `feature/fixes`. Se comparte el contenido del botón (SVG de ajustes, etiqueta traducida y contador) mediante `admin/shared/advanced_filter_trigger` y las reglas visuales del botón de Productos. Se conservan clases de integración, condiciones de apertura, identificadores ARIA, campos, lógica GET/Turbo y disposición propia del módulo; el alcance excluye otros módulos. Se añade regresión de estilos computados y apertura/cierre por teclado a 1440/390/320 px en `spec/features/catalog_presentation_browser_spec.rb`. Inspección estática realizada; RSpec, RuboCop, CI y revisión visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Encabezado de filtros de búsqueda — 2026-12-07

Base `bd43f1e2f41a084a72870934792fb5b19ddb6597`, rama `feature/fixes`. Se homologa únicamente el título de la sección de filtros y el título de su ayuda contextual mediante `admin.catalog_directory.search_filters_title`, con traducciones es/en/ko. Se conserva el nombre de los campos, las etiquetas accesibles vinculadas al encabezado, los filtros y la disposición existente. Se mantienen las claves anteriores para los demás consumidores. Regresión de navegador en `spec/features/catalog_presentation_browser_spec.rb`; inspección estática realizada, ejecución de pruebas y CI pendientes. Estado: IMPLEMENTADO, NO CERRADO.
