# Registro de calidad — Categorías (Delta POS)

- **Módulo y ruta principal:** Categorías — `/admin/categories`
- **Rutas y acciones propias:** `index`, `show`, `new`, `create`, `edit`, `update`, `destroy`; respuestas HTML y Turbo Stream.
- **Fuera de alcance:** interior de Productos, Promociones, Inventario, roles globales y componentes compartidos; solo se auditan sus contratos visibles desde Categorías.
- **Contratos externos:** Productos y condiciones de Promociones referencian `category_id`; Noticed y Turbo notifican cambios; Pundit autoriza acciones; preferencias de paginación.
- **SHA auditado inicialmente:** `0481ca54046b633aa5b84667455fd134ba3139a4` (2026-11-09). **Última reauditoría:** `c060555d780639140790119643085f010a1fa9fc` (2026-11-11, `feature/fixes`).
- **SHA de aceptación:** PENDIENTE. **Responsable de las correcciones y revisor independiente:** POR ASIGNAR.
- **Estado inicial de auditoría:** **AUDITADO POR INSPECCIÓN ESTÁTICA; NO VERIFICADO EN EJECUCIÓN; NO CERRADO**. **Estado actual:** implementado y verificado en CI focalizado; cierre global aún pendiente.
- **Método:** AI Dev Suite — `impeccable-audit` + `ui-ux-pro-max` + `ponytail-engineering`; estándar `docs/quality/module-quality-standard.md`.
- **Última revisión:** 2026-11-11. Revisión de código GitHub, historial comparado y GitHub Actions sobre `c060555d780639140790119643085f010a1fa9fc`. AI Dev Suite aplicado como metodología (`impeccable-audit`, `ui-ux-pro-max`, `ponytail-engineering`); sin CLI de terceros ni acceso local al navegador.

## Mapa de alcance y cobertura

| Pantalla / acción | Archivos principales | Permisos | Evidencia existente |
|---|---|---|---|
| `GET /admin/categories` | `app/controllers/admin/categories_controller.rb`, `index.html.erb`, `_list.html.erb`, `categories_search_controller.js`, `table_page_size_controller.js` | `categories.access` + `categories.index` | `spec/requests/admin/categories_spec.rb`, `catalog_pagination_spec.rb` |
| `show/new/edit` y modal | `_show.html.erb`, `_panel.html.erb`, `_form.html.erb`, `modal_controller.js` | `categories.show/create/update` | requests básicos; sin flujo JS focalizado |
| `create/update` | controlador, `Category`, `create/update.turbo_stream.erb`, `CategoryNotification` | `categories.create/update` | requests positivos y algunos negativos |
| `destroy` | controlador, `destroy.turbo_stream.erb`, SweetAlert | `categories.destroy` | request de soft delete y notificación; faltan dependencias activas |
| Validación/datos | `app/models/category.rb`, `db/schema.rb`, `CategoryPolicy`, `CatalogAuthorization` | Pundit | `spec/models/category_spec.rb`, `spec/policies/category_policy_spec.rb`, `granular_catalog_permissions_spec.rb` |
| Idiomas | `config/locales/es.yml`, `en.yml`, `ko.yml` | según pantalla | claves `admin.categories` presentes en los tres archivos |

## Registro único de hallazgos

IDs permanentes de esta primera auditoría. **Confirmado por código** significa que la condición indicada se observa en el código, **NO** que se haya reproducido en un navegador o en una ejecución de RSpec. Todos los estados son **ABIERTO**, salvo indicación contraria.

### CATEGORIES-001 · P1 · PROPIO + INTEGRACIÓN · Modelo global sin aislamiento por organización
- **Evidencia:** `db/schema.rb` (`categories` no tiene `organization_id`); `app/models/category.rb`; `CategoriesController#index/set_category/create/update/destroy` usan `Category` sin alcance tenant; `CategoryPolicy::Scope#resolve` devuelve `scope.all`. `Product` sí pertenece a `Organization` y contiene `category_id`.
- **Confirmado por código:** todos los usuarios con permiso de Categorías usan el mismo espacio de registros. **Pendiente de verificar:** una reproducción con dos organizaciones y usuarios de permisos distintos, y la decisión funcional de si el catálogo debe ser global.
- **Riesgo:** una categoría modificada o retirada por un negocio puede afectar clasificaciones compartidas por otro si el catálogo está pensado como dato de cada empresa. El subtítulo de la pantalla habla de categorías «de tu negocio».
- **Corrección requerida:** definir explícitamente titularidad. Si las categorías son de negocio, añadir relación/índices/alcance por organización, migración controlada de datos y reglas de asignación a Productos. Si deben ser globales, convertirlas en un catálogo administrado centralmente y impedir mutaciones intertenant de operadores de negocio.
- **Regresión:** dos organizaciones con categoría homónima, index/show/create/update/destroy cruzados, y relación de producto a categoría del tenant correcto.

### CATEGORIES-002 · P1 · PROPIO + INTEGRACIÓN · Borrado lógico permite referencias activas
- **Evidencia:** `CategoriesController#destroy` ejecuta `@category.update!(deleted_at: Time.current)` sin consultar dependencias; `Product#belongs_to :category` y `PromotionCondition#belongs_to :category` referencian el registro; `ApplicationRecord` utiliza `acts_as_paranoid`.
- **Confirmado por código:** no hay bloqueo de eliminación por productos ni condiciones de promociones asociadas. **Pendiente de verificar:** efectos concretos en pantallas operativas.
- **Riesgo:** la clave foránea sigue apuntando a la fila conservada, pero el acceso normal a la asociación puede ocultar la categoría retirada y dejar clasificación o condición comercial sin etiqueta accesible.
- **Corrección requerida:** impedir retirar una categoría en uso y mostrar explicación/alternativa «Inactivar», o definir explícitamente una política integral de conservación histórica. No ampliar la auditoría al interior de Productos o Promociones.
- **Regresión:** borrar categoría sin referencias, con producto activo, con promoción dependiente, asociaciones históricas, repetición y permisos.

### CATEGORIES-003 · P2 · PROPIO · Campo Descripción inaccesible
- **Evidencia:** `Category` valida `description` (máximo 500); columna en `db/schema.rb` y claves `form.description` en `es/en/ko.yml`. Sin embargo, `category_params` permite solo `name/code/status` y `_form.html.erb` / `_show.html.erb` no muestran descripción.
- **Confirmado por código:** imposible crear/editar/ver la descripción desde este CRUD.
- **Corrección:** integrar textarea opcional, máximo 500, validación bajo campo, vista detalle y strong parameters.
- **Regresión:** guardar, mostrar, editar, conservar al fallar otro campo y rechazar descripción demasiado larga.

### CATEGORIES-004 · P2 · PROPIO · Accesibilidad y visualización de validaciones incompletas
- **Evidencia:** `_form.html.erb` usa `form_state_classes` y `error_message_for`, pero etiquetas `code/name` carecen de `required_field_label` y campos carecen de `aria-invalid`, `aria-describedby` hacia sus errores y pistas. `FormValidationHelper` ya ofrece utilidades compatibles.
- **Confirmado por código:** asteriscos rojos y asociación programática de errores no implementados.
- **Corrección:** asteriscos a los campos requeridos, IDs de ayuda, atributos ARIA y errores individuales `nombreCampo mensajeValidación`, sin resumen duplicado ni depender de `required` HTML5.
- **Regresión:** 422 con nombre/código vacíos o inválidos, foco, errores visibles y asociados, datos conservados, es/en/ko.

### CATEGORIES-005 · P2 · PROPIO · Selects nativos frente al estándar visual
- **Evidencia:** `_form.html.erb` (estatus), `index.html.erb` (filtro estatus) y `_list.html.erb` (filas por página) usan `form.select`/`select_tag` sin componente visual propio.
- **Confirmado por código:** no siguen el dropdown Delta POS sin radios internos definido en el estándar.
- **Corrección:** adaptar al componente dropdown compartido preservando teclado, filtros, guardado de preferencia y errores ARIA.
- **Regresión:** abrir/cerrar/opciones/teclado/foco, filtros y persistencia del tamaño de tabla; móvil a 320/390 px.

### CATEGORIES-006 · P2 · PROPIO · Estado vacío confunde búsqueda sin resultados con catálogo vacío
- **Evidencia:** `_list.html.erb` muestra «Aún no hay categorías» y «Crea tu primera categoría» cuando `categories.any?` es falso, incluso si los filtros dejan cero filas sobre un catálogo que sí contiene registros.
- **Confirmado por código:** misma copia para dos estados funcionalmente distintos.
- **Corrección:** diferenciar sin registros de sin coincidencias; botón para limpiar filtros y CTA de creación solo con autorización.
- **Regresión:** catálogo vacío y catálogo con resultados filtrados a cero, con/sin `create?`.

### CATEGORIES-007 · P2 · INTEGRACIÓN (UI compartida) · Control de foco de la modal incompleto
- **Evidencia:** `modal_controller.js` coloca foco inicial, pero no implementa ciclo de Tab dentro del diálogo ni restaura foco al disparador al cerrar; `_panel.html.erb` y `_show.html.erb` declaran `role=dialog`, `aria-modal=true`.
- **Confirmado por código:** faltan esas rutinas; **pendiente de verificar:** comportamiento con lector de pantalla, Escape, fondo y navegador real.
- **Corrección:** solución mínima en componente modal compartido, justificada como contrato de UI usado aquí; no rediseñar otras modales.
- **Regresión:** apertura, Tab/Shift+Tab, Escape, retorno al botón disparador, cambios Ver→Editar y 422.

### CATEGORIES-008 · P2 · PROPIO · Unicidad frente a categorías retiradas
- **Evidencia:** índice único parcial `index_categories_on_code WHERE deleted_at IS NULL` en `db/schema.rb`, mientras `Category` usa `validates :code, uniqueness: true` sin condición explícita.
- **Hipótesis por verificar:** el validador puede rechazar reutilizar el código de una categoría eliminada aunque el índice de BD permita registros activos con ese código; podría haber una interacción específica con Paranoia.
- **Corrección:** confirmar la regla de negocio y alinear validador e índice sin pérdida de integridad.
- **Regresión:** retirada + alta con el mismo código, intento duplicado concurrente, diferencia por mayúsculas y recuperación si se habilita.

### CATEGORIES-009 · P2 · PROPIO · Integridad de base de datos incompleta
- **Evidencia:** la tabla `categories` permite `NULL` en `name`, `code`, `status`, y no tiene CHECK para `status`; las restricciones existen en modelo, no en BD.
- **Confirmado por esquema:** una escritura que evite validaciones ORM podría dejar categorías inválidas.
- **Corrección:** tras limpieza de datos, `NOT NULL` apropiados y CHECK para valores admitidos; migración reversible y `db:migrate` desde cero.
- **Regresión:** modelo y constraints de PostgreSQL para null, estado incorrecto y duplicados.

### CATEGORIES-010 · P2 · PROPIO · Cobertura funcional y de navegador insuficiente
- **Evidencia:** `spec/requests/admin/categories_spec.rb` cubre operaciones principales, filtros, notificaciones y soft delete; `spec/requests/admin/granular_catalog_permissions_spec.rb` cubre permisos. No se identificó un escenario JS específico de Categorías en `spec/features`; tampoco casos de los riesgos CATEGORIES-001/002 ni ARIA/modal/422 de cada campo.
- **Confirmado por inventario de pruebas:** falta evidencia de regresión específica para flujos críticos de categorías.
- **Corrección:** tests negativos por acción y 422, multiempresa, borrado con referencias, concurrencia, filtros con resultados vacíos, modal y viewport móvil.
- **Regresión:** ejecutar nuevos specs, asegurar que fallen antes de arreglos relevantes y pasen después.

### CATEGORIES-011 · P3 · PROPIO · Búsquedas con comodines sin escapar
- **Evidencia:** `CategoriesController#filter_scope` usa parámetro enlazado `ILIKE` con `%#{params[:search]}%`, sin escapar `%` ni `_`.
- **Confirmado por código:** no es interpolación SQL insegura (el valor está parametrizado), pero entradas como `%` y `_` actúan como comodines en vez de texto literal.
- **Corrección:** `ActiveRecord::Base.sanitize_sql_like`, limitar longitud útil y considerar índices trigram solo si volumen/EXPLAIN lo justifican.
- **Regresión:** búsquedas literales con %, _, acentos y espacios; no romper filtros y orden.

### CATEGORIES-012 · P3 · PROPIO · Skeleton de tabla no corresponde a columnas reales
- **Evidencia:** `index.html.erb` renderiza `Ui::SkeletonComponent` con `columns: 5`; `_list.html.erb` presenta cuatro columnas (nombre, código, estado, acciones).
- **Confirmado por código.** **Corrección:** igualar estructura del skeleton a cuatro columnas; verificar ausencia de salto visual.
- **Regresión:** carga y transición Turbo a 320/390/768/1440 px.

### CATEGORIES-013 · P2 · PROPIO · Rutas directas de modal con permisos parciales
- **Evidencia:** `new.html.erb` y `edit.html.erb` solo envuelven `_panel` en `turbo_frame_tag "category_modal"`, mientras `admin_dashboard.html.erb` también incluye un frame global `category_modal`. `CatalogNavigation` puede redirigir un usuario con permiso de alta pero sin permiso de listado hacia `new_admin_category_path`.
- **Hipótesis por verificar:** al visitar directamente `new/edit/show`, puede haber dos IDs de frame y presentación fuera de la modal, especialmente en un perfil sin `index?`.
- **Corrección:** garantizar ruta independiente renderizable o salida contextual sin IDs duplicados.
- **Regresión:** acceso directo, volver/recargar, permiso solo crear/editar/ver, navegación desde listado y 422.

## Elementos favorables verificados en código

- Acceso autenticado y autorización Pundit con permisos granulares por operación; existen request specs de denegación.
- Soft delete respaldado por `acts_as_paranoid` y un índice único parcial para códigos activos.
- Consultas ordenadas con lista blanca de columnas y direcciones; búsqueda parametrizada, no concatenada en SQL.
- Turbo Stream y SweetAlert para retroalimentación; notificaciones Noticed y preferencia por tabla.
- Claves `admin.categories` para las etiquetas visibles presentes en `es.yml`, `en.yml` y `ko.yml`; no se identificó por revisión textual una clave faltante de este grupo.
- La tabla tiene etiquetas accesibles en sus acciones de icono; pendiente prueba real con teclado y lector de pantalla.

## Verificaciones y resultados reales

| Fecha | SHA | Herramienta / comprobación | Resultado | Evidencia / límite |
|---|---|---|---|---|
| 2026-11-09 | `0481ca54` | Inspección estática de GitHub + skills AI Dev Suite | **EJECUTADA** | Código citado arriba; no acredita reproducción de interfaz |
| 2026-11-09 | `0481ca54` | `RSpec` global, GitHub Actions | **FALLÓ** | [CI #42615013668](https://github.com/AliRodri1992/sales_point/actions/runs/42615013668); no se atribuye a Categorías sin revisar sus fallas |
| 2026-11-09 | `0481ca54` | `RuboCop` global, GitHub Actions | **FALLÓ** | Misma ejecución; no se atribuye a Categorías sin revisar sus fallas |
| 2026-11-09 | `0481ca54` | `Security scans` | **PASÓ** | Misma ejecución |
| 2026-11-09 | `0481ca54` | `Fresh migrations and seed data` | **PASÓ** | Misma ejecución |
| 2026-11-09 | `0481ca54` | `Rails I18n and YAML audit` | **PASÓ** | Misma ejecución |
| 2026-11-09 | `0481ca54` | RSpec focalizado de categorías en entorno local | **NO EJECUTADO** | No hay proceso Rails/Docker local conectado a esta sesión |
| 2026-11-09 | `0481ca54` | Navegador del módulo protegido | **NO EJECUTADO** | La pestaña local disponible estaba en `http://localhost:3000/` sin sesión de administración; no hubo interacción con rutas protegidas |
| 2026-11-09 | `0481ca54` | Verificación de teclado, WCAG, responsive y lector de pantalla | **NO EJECUTADO** | Requiere navegador autenticado e inspección real |

## Secuencia recomendada de adecuación

1. **P1:** cerrar decisión sobre aislamiento empresarial de Categorías (CATEGORIES-001) y evitar retirada de categorías con referencias activas (CATEGORIES-002); escribir regresiones antes de migraciones/desarrollo.
2. **P2 funcional:** descripción, coherencia de unicidad y constraints, accesibilidad de formularios y rutas directas (003, 004, 008, 009, 013).
3. **P2 visual:** dropdowns, vacíos y modal accesible (005, 006, 007), con pruebas reales de 320, 390, 768 y 1440 px.
4. **Cobertura y pulido:** E2E específico, comodines, skeleton (010–012).
5. **Verificación:** `bash bin/overcommit-rspec spec/requests/admin/categories_spec.rb spec/models/category_spec.rb spec/policies/category_policy_spec.rb spec/requests/admin/granular_catalog_permissions_spec.rb` y nuevos specs; RSpec global, RuboCop, Brakeman, I18n/YAML, migraciones limpias, navegador y CI verde del SHA final. No fusionar con checks fallidos.

## Checklist de cierre

- [x] Alcance, SHA inicial, rutas, componentes, modelo, permisos y contratos identificados.
- [x] Hallazgos de código registrados con IDs estables, distinción confirmado/hipótesis y dueño.
- [x] Estado de las comprobaciones GitHub Actions consultado para SHA auditado.
- [ ] Evidencia de los escenarios P1 con dos organizaciones y asociaciones activas.
- [ ] Formulario y modal accesibles, validaciones por campo verificadas.
- [ ] Estados carga, vacío, 401/403/404/422 y errores de red probados.
- [ ] UI real desktop/móvil, contraste, teclado, zoom 200 %, lector de pantalla y es/en/ko.
- [ ] Regresiones nuevas y specs focalizados ejecutados en SHA final.
- [ ] RuboCop, RSpec, Security, I18n, migraciones y CI global verdes en SHA de aceptación.
- [ ] Sin P1 abiertos, P2 corregidos o aceptados formalmente, revisión independiente.

## Dictamen

- **P0 confirmados:** ninguno por inspección estática; no equivale a una garantía de ausencia.
- **P1 abiertos:** CATEGORIES-001 y CATEGORIES-002 (ambos necesitan prueba de integración).
- **P2 abiertos:** CATEGORIES-003 a CATEGORIES-010 y CATEGORIES-013.
- **P3 abiertos:** CATEGORIES-011 y CATEGORIES-012.
- **Estado final:** **AUDITADO ESTÁTICAMENTE / CORRECCIONES PENDIENTES / NO VERIFICADO / NO CERRADO**.
- **Revisor y fecha de aceptación:** PENDIENTES.

[Estándar modular](../module-quality-standard.md) · [Plantilla](../module-audit-template.md). Los IDs deben mantenerse en todas las reauditorías; no se da por cerrado ningún hallazgo solo por existir un commit.

## Implementación incremental 2026-11-09

- Se publicaron controles de baja de categorías en uso (Productos/Promociones), validación de índice de códigos retirados, constraints preventivos para nuevos datos, captura y visualización de descripción, búsqueda literal y respuestas de conflicto.
- Se ajustaron formularios, selectores, etiquetas ARIA, rutas independientes, estados vacíos, skeleton, foco de modales y textos `es/en/ko`.
- Se añadieron regresiones de solicitud y modelo en `spec/requests/admin/categories_spec.rb` y `spec/models/category_spec.rb`.
- **Estado de los hallazgos:** CATEGORIES-002 a CATEGORIES-009 y 011–013: **IMPLEMENTADO SIN VERIFICAR** (excepto CATEGORIES-009: constraints `NOT VALID`, pendientes de limpieza y validación para registros antiguos). CATEGORIES-010: **EN CORRECCIÓN** (falta escenario de navegador y verificación). CATEGORIES-001: **IMPLEMENTADO SIN VERIFICAR**; migración `20261110043000_scope_categories_to_organizations.rb` crea copias por organización, remapea referencias y conserva filas globales retiradas. No se afirma resuelto antes de migraciones/CI reales.
- **Evidencia:** commits en `feature/fixes`, pendientes de RSpec/RuboCop/CI completos para SHA de aceptación. Se mantiene **NO CERRADO**.

### Segunda etapa — alcance multiorganización

- Categorías nuevas asignadas a `current_organization` desde el controlador; consultas, detalles, cambios y notificaciones restringidos a esa organización.
- `CategoryPolicy::Scope`, la selección de categorías en Productos y las condiciones de Promociones se ajustaron al mismo contrato. Referencias cruzadas con organización distinta se rechazan en validaciones de modelos.
- Migración gradual reversible **a nivel de transacción**; el `down` es deliberadamente irreversible porque los datos de dos organizaciones pueden divergir después de la copia. No se elimina ninguna categoría histórica; se marca como retirada después de reasignar las asociaciones.
- **Bloqueo de aceptación:** revisar la ejecución real del backfill, tiempos y conteos antes/después, validación de constraints legados y pruebas de aislamiento multiorganización.

## Verificación focalizada real — 2026-11-09

**SHA de código verificado:** `e553a5f976e22724c03e365b62681ae63ae5cd00`.
**GitHub Actions:** [Categories CI #42622839776](https://github.com/AliRodri1992/sales_point/actions/runs/42622839776) — **SUCCESS**.

| Comprobación | Resultado real | Evidencia |
|---|---|---|
| RuboCop focalizado | **PASÓ**: 13 archivos, 0 ofensas | Job `129179055065` |
| `db:drop db:create db:migrate` sobre PostgreSQL 16 de pruebas | **PASÓ** | Job `129179055372`; base limpia |
| RSpec focalizado de categorías, permisos, aislamiento y paginación | **PASÓ** | En conjunto, 93 ejemplos, 0 fallos |
| Capybara/Chrome: modal, validaciones y descripción | **PASÓ** | `spec/features/categories_quality_browser_spec.rb` incluido en esos 93 ejemplos |

### Dictamen actualizado

- **Implementado y verificado en CI focalizado:** CATEGORIES-002 a CATEGORIES-008, CATEGORIES-011, CATEGORIES-012 y CATEGORIES-013 respecto de los escenarios automatizados correspondientes. Los cambios de Categorías quedaron comprobados en navegador Chrome del runner y no presentan fallos en los specs focalizados del SHA indicado.
- **CATEGORIES-001 (aislamiento):** controles y regresiones de dos organizaciones verificadas en tests automatizados; la **conversión de datos históricos con organizaciones reales** todavía requiere prueba con un clon/respaldo de datos existentes. Esta evidencia no la proporciona una base de pruebas creada desde cero.
- **CATEGORIES-009 (constraints):** comprobada instalación de esquema de prueba limpio; se mantienen constraints `NOT VALID` para no bloquear registros históricos sin auditar. Falta validación sobre datos de producción/de desarrollo existentes.
- **CATEGORIES-010 (cobertura):** suite focalizada y escenario Chrome verificados. No se realizó inspección manual independiente de viewport 320/390/768/1440, zoom 200 %, todos los lectores de pantalla ni todos los estados 401/422 en navegador.
- **Bloqueos de cierre:** no hay evidencia de **CI global verde del SHA de aceptación**, ni revisión independiente completa del UI; el run global del SHA `e553a5f` fue cancelado por nuevas publicaciones concurrentes en `feature/fixes`. Se mantiene **NO CERRADO**, sin fusionar ramas.
- **Atención a commits posteriores:** cualquier cambio que modifique contratos o estilos debe revalidarse en el nuevo SHA. Actualizar aquí los resultados de la ejecución específica correspondiente.


## Reauditoría visual de Categorías — 2026-11-09

Metodología: AI Dev Suite (impeccable-audit, ui-ux-pro-max y ponytail-engineering), estándar visual Delta POS. Inspección de /admin/categories en feature/fixes y de su CI. No se usó Figma.

### Nuevos hallazgos con IDs permanentes

| ID | Prioridad | Evidencia inicial | Adecuación y verificación |
| --- | --- | --- | --- |
| CATEGORIES-014 | P2 | Encabezado agrupaba CTA, búsqueda y selectores en un espacio reducido | Encabezado independiente, filtro compacto, opciones avanzadas plegables; IMPLEMENTADO, sin verificación visual independiente |
| CATEGORIES-015 | P2 | No existían etiquetas visibles para cada filtro activo | Chips removibles de búsqueda, estado y orden; IMPLEMENTADO, pendiente prueba manual |
| CATEGORIES-016 | P2 | Únicamente tabla con scroll horizontal en móvil | Tarjetas móviles con identidad, descripción, estado y acciones; IMPLEMENTADO, sin viewport real verificado |
| CATEGORIES-017 | P2 | Descripción ausente del listado aunque disponible en modelo y formulario | Columna Descripción y skeleton de cinco columnas; IMPLEMENTADO, pendiente comprobación visual |
| CATEGORIES-018 | P2 | Doble acción Nueva categoría tras el primer rediseño en catálogo vacío | Reproducido en Chrome/Capybara CI, se elimina el CTA duplicado en el estado vacío; CORREGIDO, pendiente CI actualizado |
| CATEGORIES-019 | P2 | Cierre de modal pequeño y espaciado irregular en consulta/edición | Botón cerrar de 44 px, cabecera/pie coherentes y límite de scroll de la modal; IMPLEMENTADO, pendiente validación de foco y lectores |

### Evidencia de ejecución y alcance

- Ejecución Categories CI #42758883558 sobre 4d2eaf3c1b0bf24d1152d98c7677d964a1dbaa9a: RuboCop focalizado aprobó. RSpec ejecutó 94 ejemplos y reportó cuatro fallos: uno de Categorías por el doble CTA y tres de permisos de Clientes.
- Los tres casos de Clientes (consultar, actualizar y eliminar) recibieron 404 en la suite compartida granular_catalog_permissions_spec.rb. Se clasifican como EXTERNOS, sin cambiar código ni ocultar tests de Clientes.
- Las mejoras visuales no modifican el aislamiento de organizaciones, autorización Pundit, reglas de borrado en uso, esquemas ni migraciones.
- Nuevos escenarios request/Chrome cubren filtros, descripciones y tarjetas; se deben ejecutar en el SHA de aceptación.
- Se mantienen pendientes la prueba de migración de datos históricos, validación de restricciones NOT VALID, CI global verde y revisión visual manual en 320, 390, 768 y 1440 px, zoom 200 %, teclado, es/en/ko y lector de pantalla.
- Estado del módulo: IMPLEMENTADO Y EN REAUDITORÍA; NO CERRADO.

## Reauditoría de diseño y navegación — segunda pasada (2026-11-09)

**Método:** AI Dev Suite: impeccable-audit (jerarquía/estados), ui-ux-pro-max (sistema de componentes), ponytail-engineering (cambios acotados). Alcance: /admin/categories y sus contratos visibles; rama feature/fixes. No se utilizó Figma ni se modificaron datos o migraciones.

| ID | Prioridad | Hallazgo confirmado por código | Corrección aplicada | Estado |
|---|---|---|---|---|
| CATEGORIES-020 | P2 | Ordenar nombre descendente dejaba el encabezado ordenado sin chip de filtro activo | Chip eliminable con dirección ascendente/descendente y conservación de los demás parámetros | Implementado; por verificar en nuevo CI |
| CATEGORIES-021 | P2 | Los encabezados de tabla actualizaban resultados por Turbo Frame pero no los controles avanzados fuera del frame | Sincronización de selectores de orden/dirección tras turbo:frame-load; prueba Chrome añadida | Implementado; por verificar en nuevo CI |
| CATEGORIES-022 | P2 | CTA en color --brand podía presentar contraste insuficiente con texto blanco; targets de acciones solo 40 px | Fondo --brand-on-white del sistema, targets de 44 px, foco visible, ajustes suaves de jerarquía y modales | Implementado; por revisar contraste de temas en navegador |
| CATEGORIES-023 | P3 | Consultar dependía de identificar el icono de ojo; nombre sin enlace | El nombre también abre el detalle en modal, solo con permiso show?, en escritorio y móvil | Implementado; pruebas de request añadidas |
| CATEGORIES-024 | P2 | Estado inválido vía URL producía cero coincidencias sin una etiqueta que explicara el filtro | El controlador ignora estados fuera de los enumerados, como se hace con columnas de orden; nueva prueba | Implementado; CI pendiente |

### Comprobaciones y riesgos

- Commit de implementación: 9c59dc8e909f29dc7aab3ad0a0d6e95b18fd2fe7. Nueve archivos alterados en un commit de refuerzo visual, estado de filtros, accesibilidad y pruebas.
- Categories CI #42761545785: RuboCop encontró dos detalles de líneas vacías en las pruebas nuevas; se ajustaron en este commit. El job funcional todavía estaba en ejecución cuando se registró esta nota; consultar el resultado por SHA, no asumir éxito.
- La ejecución anterior #42759712208 incluyó 98 ejemplos, con cuatro fallos fuera de Categorías: tres de Clientes y uno de paginación de Productos. Son contratos de otros módulos y no se borran de la suite para ocultar fallos.
- SIGUE PENDIENTE: inspección renderizada 320/390/768/1440 y zoom 200 %, navegación real por teclado, lector de pantalla, es/en/ko, contraste de todos los temas, backfill de categorías históricas y validación de constraints NOT VALID.
- Cierre de Categorías: NO CERRADO hasta verificar el SHA de aceptación con CI global y revisión visual independiente.

### CI y regresión de la segunda pasada — actualización de verificación

- Categories CI #42761881557 ejecutó **102 ejemplos, 6 fallos**: dos nuevos propios (CATEGORIES-021 por sincronización de orden en Chrome y CATEGORIES-024 por fixture vacío en request spec) y cuatro externos (3 Clientes, 1 paginación de Productos). RuboCop pasó: 13 archivos, 0 ofensas.
- Las dos regresiones propias se atendieron: CATEGORIES-021 también observa cambios de DOM en el Turbo Frame (incluye renders Turbo Stream) y espera de forma explícita la selección actualizada en Chrome; CATEGORIES-024 prepara una categoría del tenant antes de comprobar el filtro desconocido.
- **Estado:** correcciones publicadas, a la espera de nueva ejecución. No atribuir éxitos que correspondan a un SHA anterior. No cerrar sin verificar CI focalizado y global, y completar revisión visual real.

### Verificación de las correcciones CATEGORIES-020 a CATEGORIES-024

**SHA de código verificado:** a821593f3a43751fccce8ea1c8ccef0856cbd2b2. **Ejecución:** Categories CI #42762227534 (2026-11-09 hora local; registros UTC 2026-11-10).

| Comprobación | Resultado observado |
| --- | --- |
| RuboCop focalizado (13 archivos) | SUCCESS, cero ofensas |
| Preparación de PostgreSQL y migraciones de prueba | SUCCESS, condición previa al RSpec |
| RSpec y Chrome del workflow focalizado | 102 ejemplos, 98 aprobados, 4 fallos externos |
| Flujos de Categorías (alta, descripción, aislamiento, filtros, orden, navegación, Chrome) | Sin fallos en el reporte de ejecución |
| Contratos compartidos de Clientes | 3 fallos en permisos show/update/delete, HTTP 404; EXTERNO |
| Contrato compartido de Productos | 1 fallo en etiquetas de paginación; EXTERNO |

En particular, los fallos propios de CATEGORIES-021 (sincronización de orden) y CATEGORIES-024 (fixture de estado inválido) detectados en #42761881557 ya no aparecen en #42762227534. Se conservaron todas las pruebas originales y añadidas.

El CI global #42762227403 ya confirma I18n/YAML y Security scans satisfactorios; RuboCop global aún falla y los demás jobs estaban ejecutándose al registrar la evidencia. El contrato de calidad exige CI global completamente verde para el SHA final.

**Dictamen actualizado:** regresiones automatizadas propias del rediseño VERIFICADAS en CI focalizado; problemas externos de Clientes y Productos abiertos; revisión manual de UI (320/390/768/1440, 200 % zoom, teclado, lector de pantalla y temas) y migración/backfill legados pendientes. Categorías NO CERRADO; no fusionar hasta superar las puertas de aceptación.

## Simplificación de filtros — 2026-11-09 (CATEGORIES-025)

- **CATEGORIES-025 · P3 · UX (confirmado):** el apartado denominado «Filtros avanzados» solo contenía **ordenar por** y **dirección**, sin criterios adicionales de filtrado; añadía complejidad visual injustificada.
- **Adecuación:** eliminado el bloque desplegable y sus estilos exclusivos en `/admin/categories`. Se conservan la búsqueda automática y el filtro principal por estado; el ordenamiento continúa disponible mediante los encabezados de la tabla.
- **Continuidad funcional:** se conservan `sort` y `direction` como entradas ocultas del formulario, sincronizadas al ordenar desde un encabezado con Turbo Frame; evita perder el orden al buscar o cambiar el estado. Las etiquetas removibles de filtros/orden y los parámetros de URL continúan funcionando.
- **Regresiones:** request spec confirma ausencia del panel avanzado y presencia de campos ocultos; Chrome comprueba orden descendente y sincronización sin el panel.
- **Estado:** IMPLEMENTADO, pendiente CI del nuevo SHA y revisión visual manual. No se modificaron reglas de negocio ni migraciones. Este ajuste no cierra las incidencias históricas ajenas de Clientes y Productos.

## Ajuste de ancho y densidad visual de modal — 2026-11-10 (CATEGORIES-026)

- **CATEGORIES-026 · P3 · UX:** la modal de crear/editar Categorías estaba limitada a 560 px y distribuía código, nombre, descripción y estatus en una sola columna, aumentando innecesariamente su altura.
- **Adecuación aplicada:** ancho máximo moderado de **680 px**; código y nombre en dos columnas a partir de 640 px; descripción a todo el ancho; estatus mantiene espacio propio en edición. Se conserva scroll vertical cuando la ventana es baja, botones y validaciones individuales.
- **Responsive:** a menos de 640 px el formulario vuelve a una columna. El detalle de categoría comparte la nueva anchura sin alterar el layout de lectura.
- **Regresión agregada:** test Chrome comprueba ancho, alineación de los campos en escritorio y apilamiento sin desborde horizontal en 390 px. Pendiente ejecución del CI del nuevo SHA y revisión manual de zoom 200 %.
- **Alcance:** solo Categorías; sin cambios en migraciones, validaciones de modelo, roles ni localizaciones.


## Reauditoría integral — 2026-11-10 (sin cambios funcionales)

**SHA inicial y auditado:** `9ac9c227f729bbcc8b045ee8604775d083e41511` (`feature/fixes`). **Método:** AI Dev Suite como procedimientos de `impeccable-audit`, `ui-ux-pro-max` y `ponytail-engineering` aplicados mediante inspección GitHub/CI (no se ejecutaron los CLIs externos). **Alcance propio:** `/admin/categories`, `CategoriesController`, `Admin::CategoryMutations`, `Category`, `CategoryPolicy`, vistas Turbo/ERB, CSS/Stimulus, traducciones y specs. Clientes y Productos se contabilizan solo en su contrato externo. No se usó Figma.

### Reapertura de hallazgos y evidencia

- **CATEGORIES-025 · P2 · REABIERTO (fallos en regresiones, no demostrado como rotura visual):** se retiró el acordeón de orden/dirección y se conservaron entradas ocultas. El run [Categories CI #42809388428](https://github.com/AliRodri1992/sales_point/actions/runs/42809388428) informa dos pruebas propias fallidas: `spec/requests/admin/categories_spec.rb:378` no encuentra `th a[href*="sort=name"]`, pero ese escenario no crea filas y la vista solo renderiza la tabla cuando `categories.any?`; `spec/features/categories_quality_browser_spec.rb:67` usa `have_field` para el `input type="hidden"` de dirección, cuya localización depende del selector de Capybara. **No afirmar que el orden se pierde para el usuario** sin inspección de DOM y prueba correcta. Responsable: Categorías. Regresión: preparar categoría del tenant, inspeccionar `input[type=hidden]` explícitamente y comprobar persistencia de orden al buscar/filtrar. Se mantienen los dos fallos abiertos hasta CI verde.
- **CATEGORIES-026 · P3 · VERIFICADO PARCIALMENTE:** las pruebas Chrome de modal a 1280 px/390 px, dos columnas en escritorio y apilado móvil aparecen entre los ejemplos aprobados de #42809388428. La modal `.categories-modal` tiene `max-width:680px` y altura limitada con scroll. Falta inspección manual 320/768/1440 px, zoom 200%, lector de pantalla y diferentes idiomas/temas.

### Nuevos hallazgos con ID permanente

| ID | Prioridad | Área y estado | Evidencia y comportamiento esperado | Responsable / regresión |
|---|---|---|---|---|
| CATEGORIES-027 | P2 | PROPIO · confirmado por código; reproducción pendiente | `Admin::CategoryMutations#category_saved` invoca `load_categories` con los parámetros de POST/PATCH/DELETE. Los enlaces de nueva/editar y el `button_to` de eliminar no transmiten búsqueda/estado/orden de la lista; `create/update/destroy.turbo_stream.erb` reemplazan `categories_list` mientras el formulario de filtros está fuera del frame. **Riesgo:** resultados y chips que ya no coinciden con el texto/estado del filtro hasta una recarga o broadcast. Se debe conservar el estado visible del listado de forma explícita. | Categorías; Chrome con búsqueda/estado activos + crear, editar, eliminar, comprobando inputs, chips y filas al terminar |
| CATEGORIES-028 | P2 | PROPIO · confirmado por código; reproducción pendiente | `CategoriesController#apply_sorting` aplica solo `scope.order(sort_column => sort_direction)`. `Category` permite nombres repetidos; paginar con `LIMIT/OFFSET` sobre valores de orden no únicos carece de desempate estable por ID. **Riesgo:** duplicados/omisiones entre páginas, especialmente al cambiar datos. | Categorías; ordenar varios registros homónimos por página pequeña y usar segundo criterio estable |
| CATEGORIES-029 | P2 | PROPIO · confirmado por estilos; contraste visual no medido | `categories_workspace.css` aplica verde esmeralda fijo a `.categories-avatar`, `.categories-status`, `.categories-filter-chip`, `.categories-empty-icon` y hovers, mientras el sistema dispone de colores de marca parametrizados por tema. **Riesgo:** el catálogo no adopta completamente temas distintos y sus contrastes pueden variar. | Categorías/identidad visual; comparar temas soportados y medir contraste, preferir tokens semánticos |
| CATEGORIES-030 | P2 | PROPIO · confirmado por vistas; pruebas asistivas pendientes | Los encabezados ordenables de `_list.html.erb` son enlaces `sort_link`, pero los `th` carecen de `aria-sort` para indicar a tecnologías asistivas la columna/dirección vigente. | Categorías; ARIA y teclado sobre orden asc/desc, con lector de pantalla y request spec |

### CI real del SHA auditado

- **Categories CI #42809388428:** RuboCop focalizado **SUCCESS**; RSpec + navegador Chrome **104 ejemplos, 6 fallos**: **2 propios** de pruebas de conservación del orden (`categories_spec.rb` y `categories_quality_browser_spec.rb`), **3 externos de permisos de Clientes** (404 en show/update/destroy), **1 externo de paginación de Productos** (etiquetas de página).
- **CI global #42809388942:** `RuboCop`, `Security scans` y `Rails I18n and YAML audit` **SUCCESS**; `RSpec` **FAILURE**, en job de rendimiento: `spec/performance/n_plus_one_scaling_spec.rb:51` (Clientes, esperaba consultas de teléfonos >=1 y obtuvo 0). `Fresh migrations and seed data` seguía en ejecución en la consulta realizada; no presumir su resultado.
- **Pruebas no realizadas en esta reauditoría:** navegador local autenticado en `/admin/categories` (las pestañas conectadas solo mostraban Idiomas en localhost), lectores de pantalla, zoom, auditoría de contraste por cada tema y migración/backfill sobre copia de datos históricos reales. No se ejecutaron RSpec/RuboCop en el Mac; los resultados proceden exclusivamente de Actions.

### Riesgos ya registrados, no duplicar

- **CATEGORIES-001 / 009:** falta evidencia sobre migración/aislamiento de datos históricos y validación completa de constraints legados `NOT VALID`; base de pruebas nueva no sustituye un clon de datos existentes.
- **CATEGORIES-010:** cobertura de flujos y errores; añadir regresiones enfocadas a los hallazgos 027–030, incluidas rutas directas, estados 422 y restauración de foco cuando corresponda.
- El CI global y el focalizado permanecen rojos, por lo que **no existe SHA de aceptación ni cierre**.

### Dictamen y secuencia de corrección

1. P2: corregir las dos pruebas del contrato de ordenación (CATEGORIES-025), verificar valor oculto y flujo real en Chrome, y reejecutar CI focalizado sin eliminar los escenarios externos.
2. P2: corregir conservación de filtros tras altas/ediciones/bajas (027), estabilizar la paginación (028), añadir accesibilidad de `aria-sort` (030) y revisar tokens/contraste de temas (029).
3. Validar Chrome con escenarios reales y locales es/en/ko, 320/390/768/1440 px, zoom 200%, teclado/foco, errores y estado vacío.
4. Revisar backfill y constraints sobre datos históricos; repetir RSpec, RuboCop, seguridad, I18n y migraciones; pedir revisión independiente y CI global verde antes de cualquier fusión.

**Estado:** REAUDITADO, HALLAZGOS ABIERTOS, NO CERRADO. Esta entrega registra solo auditoría/evidencia, sin cambios en código funcional, datos ni migraciones.

## Implementación de hallazgos CATEGORIES-025 y CATEGORIES-027 a 030 (2026-11-10)

- **CATEGORIES-025 / regresiones propias:** `categories_spec` ahora crea datos antes de buscar el enlace de ordenación; la prueba Chrome verifica el campo de dirección oculto mediante selector CSS explícito, sin confundirlo con un campo visible. **IMPLEMENTADO; CI del nuevo SHA pendiente**.
- **CATEGORIES-027 · filtros tras CRUD:** rutas y acciones de creación, edición, consulta y baja conservan el contexto de filtros del listado mediante query params. El controller Stimulus sincroniza los valores visibles al navegar o enviar un formulario, y usa `history.replaceState` tras refrescos Turbo Frame para que un broadcast no descarte los filtros de la URL. Los formularios preservan dichos parámetros en sus acciones. **IMPLEMENTADO; CI pendiente**.
- **CATEGORIES-028 · orden determinista:** `apply_sorting` introduce `id ASC` como desempate en cualquier columna seleccionada; regresión request para nombres repetidos y páginas múltiples. **IMPLEMENTADO; CI pendiente**.
- **CATEGORIES-029 · identidad de tema:** insignias decorativas, chips de filtros, controles hover e iconografía vacía utilizan `--brand-light` / `--brand-on-white`. El estado «activo» permanece verde por semántica, no por decoración. **IMPLEMENTADO; contraste visual por cada tema pendiente**.
- **CATEGORIES-030 · lector de pantalla:** los encabezados ordenables de Nombre/Código incorporan `aria-sort` únicamente cuando representan la columna activa; request spec nuevo para orden descendente. **IMPLEMENTADO; lector de pantalla físico pendiente**.
- **Cobertura nueva:** escenarios Chrome de búsqueda activa + alta; request con enlaces y formularios que retienen parámetros y persistencia de orden en paginación. Sin migraciones ni cambios de permisos.
- **Bloqueos de cierre externos:** RSpec global en Clientes (rendimiento de teléfonos), permisos granulares Clientes y paginación Productos siguen clasificados como EXTERNOS; se requieren correcciones independientes y CI global verde para cierre. Verificar migración histórica/constraints con una copia de datos reales antes de declarar CATEGORIES-001 / 009 cerrados.

### Verificación adicional de integridad por organización y CRUD (2026-11-10)

- Se adecuó el spec preexistente de `Category#in_use?` para crear producto y categoría en **la misma organización**, coherente con las reglas multitenant del modelo. Antes creaba organizaciones distintas y fallaba con `Category is invalid`; no se relajaron validaciones.
- Dos nuevos casos request comprueban conservación de filtros tras **actualización** y **baja** en Turbo Stream (el caso de creación ya existe).
- Se fortaleció el caso Chrome: espera el cierre de la modal y que la etiqueta de búsqueda siga visible después de crear un registro fuera del filtro.
- La ejecución focalizada del SHA `2ac8400730b4f89697163b824a1882fff06d0388` alcanzó 109 ejemplos, 7 fallos, ninguno en el nuevo flujo Chrome ni en tests request del rediseño. Tres fallos correspondían a una plantilla de Productos con error sintáctico, tres a permisos de Clientes y uno al test de modelo Categoria con fixture cross-tenant ahora corregido.
- **Estado:** corrección de fixture y pruebas adicionales implementadas, CI nuevo pendiente. Bloqueos externos no se ocultan ni se atribuyen al módulo.


### Evidencia focalizada de adecuaciones (2026-11-10)

- **Categories CI #42813087484**, SHA `7688ce658b90e23725d2b88159002c6ab52a59d4`: **111 ejemplos RSpec/Chrome, 6 fallos**, ninguno en Categorías. Los fallos fueron: **3 de Productos** por `ActionView::SyntaxErrorInTemplate` en `app/views/admin/products/_filters.html.erb:116` (parámetro `inputmode` sin cerrar), y **3 de permisos de Clientes** en show/update/destroy (404). Los nuevos tests de create/update/delete filtrados, orden estable, `aria-sort`, modelo con organización consistente y modal/búsqueda pasaron en esta ejecución.
- Ese run reportó una ofensa de RuboCop (`Layout/EmptyLines`) en un spec de Categorías, corregida en `43adcf79369178ab7b00570be67906c06d4b86ec`.
- **Categories CI #42813215996**, SHA `43adcf79369178ab7b00570be67906c06d4b86ec`: **RuboCop focalizado SUCCESS**. El job RSpec/Chrome estaba en ejecución durante esta actualización; verificar su conclusión por SHA.
- **CATEGORIES-025, 027, 028, 030:** cambios implementados y sin fallos propios en el run focalizado #42813087484. **CATEGORIES-029:** tokens actualizados, falta medición independiente de contraste en todos los temas. **CATEGORIES-026:** pruebas de Chrome en desktop/móvil ya incorporadas y pasaron.
- Los fallos externos son bloqueos de la **puerta de CI completa**, pero no se corrigen alterando módulos Clientes/Productos desde este expediente. Mantener responsables externos separados y los tests sin excluir.
- **CATEGORIES-001 / 009:** el CI de base limpia comprueba instalación pero no sustituye prueba de backfill y `VALIDATE CONSTRAINT` sobre copia de datos históricos. No ejecutar conversiones destructivas ni declarar «cerrado» sin evidencia.
- **Estado:** ADECUACIONES IMPLEMENTADAS, VERIFICACIÓN AUTOMATIZADA FOCALIZADA PARCIAL, CI GLOBAL / ACCESIBILIDAD MANUAL / DATOS LEGADOS PENDIENTES. No fusionar.


## Reauditoría independiente de cambios — 2026-11-10 (tercera pasada)

**SHA auditado:** `1fb86a4a9f2001a78c2a7c5269346f519e2017d6`, rama `feature/fixes`. **Herramientas:** inspección de código y GitHub Actions con procedimientos de AI Dev Suite (`impeccable-audit` y `ui-ux-pro-max`). No se ejecutó el CLI original de Impeccable ni se inspeccionó una pantalla local autenticada de Categorías. **Alcance:** controlador, modelo, permisos, modales, catálogo, paginación, Turbo/Stimulus, vistas móvil/escritorio, estilos y specs, más contratos de frontera con Clientes/Productos.

### Estado de hallazgos preexistentes

| Hallazgo | Resultado en el SHA auditado | Estado |
|---|---|---|
| CATEGORIES-025 | Desplegable avanzado retirado; orden mediante encabezados de tabla y campos ocultos. Su regresión request + Chrome aprobó en Categories CI #42814087630. | Verificado **automáticamente**; móvil bajo nueva observación 031 |
| CATEGORIES-026 | Modal de 680 px; pruebas Chrome confirman dos columnas a 1280 px y apilamiento a 390 px. | Verificado **automáticamente**; revisión manual 320/768/1440 px, zoom 200 %, foco, lector de pantalla pendientes |
| CATEGORIES-027 | Filtros transportados a URLs de alta/edición/baja y sincronización Stimulus; casos request y Chrome propios sin fallos en #42814087630. | Verificado **automáticamente** en escenarios cubiertos; nuevo riesgo 032 |
| CATEGORIES-028 | `CategoriesController#apply_sorting` aplica `id ASC` como desempate; spec con nombres repetidos y 2 páginas pasó. | Verificado automáticamente |
| CATEGORIES-029 | Colores decorativos reemplazados por `--brand-light` y `--brand-on-white`; estatus operativo permanece con verde semántico. | Implementado; pendiente contraste real en cada tema y modo accesible |
| CATEGORIES-030 | Encabezados de Nombre y Código emiten `aria-sort` al ordenar y la prueba request pasó. | Verificado automáticamente; lector de pantalla manual pendiente |
| CATEGORIES-001/009/010 | Falta comprobar migración histórica, constraints heredadas y ciertas rutas manuales de error/teclado. | Abiertos según registro previo; sin renumerarlos |

### Hallazgos nuevos

| ID | Prioridad | Confirmación | Evidencia, consecuencia y corrección requerida |
|---|---|---|---|
| **CATEGORIES-031** | **P2 UX / accesibilidad móvil** | **Confirmado por código; navegador móvil manual pendiente** | La vista a `max-width:1099px` oculta `.categories-desktop-table`, que contiene los únicos enlaces visibles para ordenar por Nombre/Código. Tras retirar `details.categories-advanced`, `categories-mobile-list` no proporciona un control propio para cambiar el orden. **Esperado:** conservar alguna opción compacta y accesible para ordenar desde móvil sin reinstalar un falso panel «avanzado». Responsable: Categorías. Regresión: Chrome a 390 y 768 px + teclado. |
| **CATEGORIES-032** | **P2 coherencia de filtros/paginación** | **Confirmado por flujo de código; falta reproducción Chrome** | `categories_search_controller.js#filteredUrl` modifica `search/status/sort/direction` pero preserva `page` de `window.location.href`; el `form_with` de búsqueda/estado no incluye `page`, así que al aplicar un filtro desde `?page=3` el servidor muestra la primera página, mientras `history.replaceState` puede dejar `page=3` en la barra. Una actualización por `broadcast_refresh_to` podría cargar de nuevo la página 3. **Esperado:** quitar `page` cuando cambia búsqueda/estado/orden o sincronizarlo con la página efectivamente renderizada, pero conservarlo en navegación de paginación explícita. Responsable: Categorías. Regresión: Chrome en página 3 -> buscar/filtrar -> URL/página 1 -> broadcast. |
| **CATEGORIES-033** | **P2 actualización entre sesiones con permisos granulares** | **Confirmado por código; caso multiusuario no ejecutado** | `Admin::CategoryMutations#category_saved` ejecuta `return if redirect_without_catalog_listing(@category, action)` **antes** de `broadcast_categories_update`. En un usuario autorizado a crear/editar/eliminar pero no a listar, la mutación puede guardarse y redirigir sin emitir el refresco para otras sesiones de su organización. **Esperado:** notificar los cambios guardados a espectadores autorizados independientemente del permiso `index?` del actor. Responsable: Categorías; spec de permisos granulares + expectativa de broadcast. |

### Ejecuciones y alcance de evidencia

- **Categories CI #42814087630:** SHA `41afb15dbcb4`, **RuboCop focalizado SUCCESS**; **111 ejemplos / 6 fallos**, **ninguno propio de Categorías**. Los seis fallos externos: 3 permisos granulares de **Clientes** (404 en consultar/actualizar/eliminar) y 3 **Productos** (2 paginación y 1 catálogo bajo permisos, con `ActionView::SyntaxErrorInTemplate` en `app/views/admin/products/_filters.html.erb:118`). Los escenarios propios de Categorías en ese run finalizaron sin errores. No atribuir esos fallos al módulo ni excluir los tests.
- **CI global #42814668387** del SHA `1fb86a4a9f2001a78c2a7c5269346f519e2017d6`: **RuboCop, Security scans, Rails I18n/YAML y Fresh migrations and seed data SUCCESS**. Al registrar esta auditoría, **RSpec seguía en ejecución**; el resultado del run no es todavía verde.
- **Limitaciones:** sin Mac/localhost autenticado, sin prueba visual manual 320/390/768/1440, zoom 200 %, todos los temas, `es/en/ko`, lector de pantalla o restauración de foco en errores; sin ensayo del backfill en copia histórica real ni `VALIDATE CONSTRAINT` legacy. Los resultados CI verifican solo sus escenarios, no todas las combinaciones.

### Dictamen

**REAUDITADO · CÓDIGO PREVIO VERIFICADO AUTOMÁTICAMENTE EN SU ALCANCE · 3 NUEVOS P2 ABIERTOS · NO CERRADO.** Se recomienda resolver 031–033, aumentar pruebas de interacción reales y completar las comprobaciones de datos históricos y accesibilidad. Esta pasada es documental: no modifica comportamiento, migraciones ni datos de producción; sin fusión de ramas.

## Adecuaciones de la tercera reauditoría — 2026-11-10 (CATEGORIES-031–033)

**Rama:** `feature/fixes`. Alcance limitado al catálogo Categorías, su controlador, Stimulus, CSS, pruebas y este expediente. **No se fusionan ramas ni se modifican migraciones**.

| ID | Cambio aplicado | Regresión añadida | Estado |
|---|---|---|---|
| CATEGORIES-031 | Selector compacto de orden visible solo cuando la tabla se sustituye por tarjetas (≤1099 px). Mantiene nombres/códigos y otros órdenes compatibles mediante etiquetas ya traducidas es/en/ko, utilizando el dropdown visual estándar. El panel «Filtros avanzados» permanece eliminado. | Chrome a 390 y 768 px: dropdown, cambio a Código descendente, estado oculto y chip activo; request verifica selector sin `name` para no alterar la búsqueda. | Implementado; CI del SHA pendiente |
| CATEGORIES-032 | `paginate` publica `@current_page` real, renderizado en `data-categories-current-page`; `categories-search#syncResults` alinea la URL con esa página después de un Turbo Frame/Stream. Buscar o cambiar estado desde `?page=3` elimina `page` cuando el servidor muestra la primera. Navegación explícita a otra página mantiene el estado. | Request compara páginas 3 y 1; Chrome parte de `?page=3`, filtra y verifica DOM y query string. | Implementado; CI del SHA pendiente |
| CATEGORIES-033 | `broadcast_categories_update` se emite inmediatamente después de notificar una mutación guardada y **antes** de la redirección por ausencia de `index?`. No se envían resultados a quien carece del permiso de consulta: solo se publica señal de actualización acotada por organización. | Request con permiso granular sin `categories.index`: GET 403, altas/ediciones/bajas exitosas y tres broadcasts a la organización autorizada. | Implementado; CI del SHA pendiente |

**Puertas abiertas preexistentes:** CATEGORIES-001/009 requieren validar backfill y constraints sobre copia de datos históricos; CATEGORIES-029 requiere contraste real por temas; CATEGORIES-010, foco de modal, zoom 200 % y lector de pantalla requieren verificación manual independiente. Los fallos de Clientes y Productos en suites compartidas se registran EXTERNOS y no se omiten.

**Dictamen provisional:** ADECUACIONES IMPLEMENTADAS; NO CERRADO hasta resultado focalizado y CI global del SHA, más revisión de accesibilidad/datos históricos.

### Revalidación de CATEGORIES-031–033 y último ajuste de CI (2026-11-10)

- **Categories CI #42817747418**, SHA `f55a86bfe318cc177e8fb9fb0d0d160cb329a95c`: **115 ejemplos, 111 aprobados y cuatro fallos EXTERNOS**. Los fallos son tres de contratos de permisos de **Clientes** (HTTP 404 en show/update/delete) y uno de paginación de **Productos**. **Ninguna prueba propia de Categorías falló**: las nuevas pruebas Chrome de selector de orden a 390/768 px, transición de `page=3` a página 1, y la request de broadcast con permisos de escritura sin `index` aprobaron.
- RuboCop focalizado del mismo SHA detectó una sola ofensa `Layout/EmptyLineAfterGuardClause` en `Admin::CategoryMutations#category_saved`; se agregó el espacio requerido **sin cambiar funcionalidad**.
- Se añadió un escenario Chrome adicional de **paginación explícita a página 2 por Turbo Frame**, que verifica que la URL mantiene `page=2`; se debe ejecutar en CI del commit correspondiente. Con ello se cubren ambos caminos del hallazgo 032 (reiniciar página al filtrar y conservar página al navegar).
- **Estado CATEGORIES-031/032/033:** implementados y **verificados automáticamente en los escenarios originales del CI #42817747418**; la regresión adicional de paginación explícita y RuboCop final esperan nuevo CI. No están formalmente cerrados por existir bloqueos externos y pruebas manuales pendientes.
- **Sin cambios** en productos/clientes, migraciones, base de datos ni ramas de integración. Mantener abiertos los hallazgos históricos de verificación de backfill/constraints, contraste por tema y accesibilidad visual/asistiva hasta obtener evidencias independientes.


### Resultado final de las pruebas de CATEGORIES-031–033 (2026-11-10)

**SHA de código verificado:** `8ee4b938f77d959bdcddc7a889391332823a7c5b`.

- **Categories CI #42818336850**: **116 ejemplos en RSpec/Chrome, 113 aprobados y 3 fallos EXTERNOS**. Los tres fallos restantes son permisos granulares de **Clientes** (404 en show/update/destroy), en `spec/requests/admin/granular_catalog_permissions_spec.rb`. **0 fallos en pruebas de Categorías**, incluida la nueva regresión Chrome de paginación explícita página 2, filtrado desde página 3, selector responsive y broadcast sin permiso de índice.
- **RuboCop focalizado: SUCCESS, cero ofensas**. Los 3 hallazgos **CATEGORIES-031, CATEGORIES-032 y CATEGORIES-033** quedan **VERIFICADOS AUTOMÁTICAMENTE** en los escenarios incluidos en este CI; la implementación no modifica Products, Clients, reglas de validación ni datos.
- **CI global #42818336929** del mismo SHA: Rails I18n/YAML **SUCCESS**, Security scans **SUCCESS**, RuboCop global **FAILURE** por cuatro ofensas ajenas a Categorías (método `paginate` en `Admin::LanguagesListing`, dos métricas de `Translate#import_translation_entry`, formato en `spec/requests/admin/languages_spec.rb`). Migraciones y RSpec global quedaron cancelados por ejecuciones posteriores, así que no se infiere aprobación.
- **Cierre formal todavía bloqueado:** revisar UI en 320/390/768/1440 con zoom 200 %, lector de pantalla/contraste por tema (incluido CATEGORIES-029) y probar migración legada/constraints con una copia histórica (CATEGORIES-001/009), además de resolver bloqueos externos de CI. **No fusionar** hasta completar las puertas del estándar modular.

## Reauditoría AI Dev Suite — 2026-11-11

**SHA revisado:** `c060555d780639140790119643085f010a1fa9fc` en `feature/fixes`. El compare desde el SHA probado por Categories CI (`609cf9c0a2b46845928caac965a31139aee067ea`) muestra ocho commits posteriores y **ningún archivo de Categorías modificado**. Por ello, la última prueba focalizada sigue aplicando al código del módulo en este SHA.

### Revalidación de hallazgos previos

| Hallazgo | Resultado de esta pasada |
|---|---|
| CATEGORIES-025–030 | Las adecuaciones siguen presentes. Orden estable, filtros, modal de 680 px, tokens de marca y `aria-sort` para Nombre/Código permanecen en el código. La medición manual de contraste y tecnologías asistivas sigue pendiente. |
| CATEGORIES-031 | Selector compacto de ordenación responsive: verificado en Chrome por la suite focalizada. |
| CATEGORIES-032 | Filtro desde página 3 y navegación explícita a página 2: pruebas Chrome pasadas en el SHA `8ee4b938`. **No cubren el historial atrás/adelante**; nuevo hallazgo 035. |
| CATEGORIES-033 | Broadcast tras altas/ediciones/bajas sin permiso `index?`: request spec pasado en la suite focalizada. |

### Nuevos hallazgos

| ID | Prioridad / clase | Evidencia y causa raíz | Corrección y prueba requerida | Estado |
|---|---|---|---|---|
| **CATEGORIES-034** | **P2 · INTEGRACIÓN (Promociones)** | `app/models/promotion_condition.rb:25-28`, `same_organization`, solo rechaza una categoría si su `organization_id` está presente y es distinto. La migración `20261110043000_scope_categories_to_organizations.rb:75-78` deja las categorías globales legadas con `organization_id IS NULL` y retiradas; además, el validador no comprueba `deleted_at`. `Admin::PromotionsController#record_params` permite `category_id`. Por tanto, una condición de promoción puede enlazar una categoría global legada o una categoría retirada de la misma organización. Productos sí comprueba organización, estado y baja lógica. | En Promociones, exigir organización coincidente y categoría no retirada en la validación de dominio; probar referencia global `organization_id: nil`, categoría retirada de la misma organización y categoría ajena. Seguimiento propietario: `PROMOTIONS-001`. | **ABIERTO · confirmado por código; regresión no ejecutada** |
| **CATEGORIES-035** | **P2 · PROPIO / navegación** | `app/javascript/controllers/categories_search_controller.js:107-114` sincroniza el URL con `history.replaceState` para toda actualización, incluidas páginas explícitas. `app/helpers/pagination_helper.rb:79` crea enlaces Turbo Frame sin `data-turbo-action="advance"`. La URL cambia, pero el historial no agrega una entrada para la página 2; Atrás no restaura la página anterior. | Usar navegación `advance`/historial para paginación explícita y conservar `replaceState` para búsqueda incremental. Prueba Chrome: página 1 → 2 → Atrás → 1 → Adelante → 2, incluyendo filtros activos. | **ABIERTO · confirmado por código; reproducción navegador pendiente** |
| **CATEGORIES-036** | **P2 · PROPIO / accesibilidad** | `index.html.erb:27-35` ofrece orden por `status`, `created_at` y `updated_at`; sin embargo, `_list.html.erb:64-67` solo asigna `aria-sort` a Nombre/Código y el encabezado Estado no anuncia el orden cuando `sort=status`. Si se cambia de móvil a escritorio con ese orden, la tabla queda ordenada por Estado sin indicar la columna activa a lectores de pantalla. | Anunciar `aria-sort` en Estado cuando corresponda y definir una representación accesible para órdenes de fecha, o retirar opciones que no tengan columna representable. Probar cada valor permitido con ARIA y teclado. | **ABIERTO · confirmado por código** |
| **CATEGORIES-037** | **P2 · INTEGRACIÓN / concurrencia (Productos y Promociones)** | `app/controllers/concerns/admin/category_mutations.rb:23-29` bloquea la fila de Categoría y comprueba `in_use?` antes de marcarla retirada. El contrato de escritura de Productos (`app/models/product.rb:113-119`) consulta estado/baja de la categoría sin adquirir el mismo bloqueo; `PromotionCondition#same_organization` tampoco bloquea. Una escritura concurrente puede validar una categoría activa antes de la baja y persistir la referencia después: la baja lógica conserva la fila y no hace fallar la FK. | Acordar un bloqueo transaccional compartido en las escrituras que asignan `category_id` y en la baja; añadir pruebas concurrentes que garanticen que nunca queda un producto/condición activa apuntando a una categoría retirada. Seguimiento Productos: `PRODUCTS-028`. | **RIESGO CONFIRMADO POR SECUENCIA DE CÓDIGO; reproducción concurrente pendiente** |

### Hallazgos previos que siguen abiertos

- **CATEGORIES-001 / CATEGORIES-009 — constraints y datos históricos:** `20261110042000_harden_category_data_constraints.rb` agrega tres restricciones con `validate: false`; el esquema aún las declara `NOT VALID` y no se encontró migración posterior que ejecute `validate_check_constraint`. La comprobación de filas legadas activas no demuestra que todas las filas históricas, incluidas las retiradas, estén validadas. Se requiere copia representativa, backfill comprobado y plan de validación/limpieza.
- **CATEGORIES-010 — accesibilidad de modal y errores:** el controlador implementa foco inicial, trampa de Tab y restauración, pero faltan pruebas reales de teclado, Escape, lector de pantalla y foco después de respuestas 422.
- **CATEGORIES-029 — tema/contraste:** tokens y estados semánticos están presentes; falta medir contraste real en cada tema y modo.
- **CATEGORIES-026 — responsive:** pruebas automáticas cubren 390, 768 y 1280 px; faltan 320/1440 px, zoom 200 % y revisión visual real.

### Ejecuciones y alcance de evidencia

- **Categories CI #42819051702**, SHA `609cf9c0a2b46845928caac965a31139aee067ea`: RuboCop focalizado **SUCCESS**; RSpec/Chrome **116 ejemplos, 3 fallos**. Los tres son de `Granular catalog authorization customers` (404 en show/update/destroy); **cero fallos en specs propios de Categorías**, incluidas las pruebas de 031–033. [Ejecución focalizada](https://github.com/AliRodri1992/sales_point/actions/runs/42819051702).
- El compare de GitHub confirma que los ocho commits desde ese SHA hasta el actual no modificaron archivos de Categorías.
- **CI global #42821578997**, SHA actual: Security, migraciones/semillas limpias, I18n/YAML y RuboCop **SUCCESS**; RSpec **5,074 ejemplos / 133 fallos globales**. Entre los fallos externos está `spec/requests/admin/catalog_lifecycle_spec.rb:136`, que intenta asignar una categoría ya inactiva a un producto nuevo y choca con la validación de Productos. No es un fallo de la suite de Categorías; requiere alinear la fixture/expectativa del contrato de Productos. [Ejecución global](https://github.com/AliRodri1992/sales_point/actions/runs/42821578997).
- **Limitaciones:** no se ejecutó el CLI original de Impeccable ni Rails/Docker local; no hubo sesión visual autenticada. Contraste, lectores de pantalla, zoom y reproducción de concurrencia quedan explícitamente sin ejecutar.

### Dictamen

**REAUDITORÍA COMPLETADA · CATEGORIES-031–033 VERIFICADOS AUTOMÁTICAMENTE · CATEGORIES-034–037 ABIERTOS · CATEGORIES-001/009/010/026/029 PENDIENTES · MÓDULO NO CERRADO.** Esta pasada es documental: no modifica lógica, migraciones ni datos. Mantener todo en `feature/fixes`; no fusionar ramas.

## CATEGORIES-038 — Aviso de categoría en uso (2026-11-22)

**P2 · UX / propio.** Base: `f2a9190c2d9945bda1eb7d918fcd22ca1725848f`.
Al intentar retirar una categoría referenciada, la respuesta HTML mostraba un
flash inline y la respuesta Turbo actualizaba `categories_alert`. Se unificó
el aviso en SweetAlert2, con título y botón Cerrar localizados (es/en/ko),
icono de advertencia y diálogo sin temporizador. La petición Turbo conserva
el 422; la petición HTML redirige con los filtros. La restricción de dominio,
el registro de categoría y las notificaciones de baja no cambian.

**Validación:** auditor de locales estricto y sintaxis JavaScript aprobados
localmente. Nuevos request specs para HTML/Turbo y regresión Chrome para el
diálogo y la conservación del registro/filtros. RSpec, RuboCop y revisión
visual real pendientes de ejecución en CI; no hay Ruby ni Docker local.

## CATEGORIES-039 — Composición del aviso de categoría en uso (2026-11-22)

**P2 · UX / propio. Base:** `31644b31b2cb38998d7c3bc3ef2442ee3fe11427`.
**Estado: VERIFICADO LOCALMENTE; aceptación del SHA publicado pendiente de CI.**

La prueba Chrome reprodujo el ícono alineado a la izquierda: la regla compartida
`.swal2-popup .swal2-icon:not(.delta-confirm-icon)` reemplazaba el margen automático
de SweetAlert2 por `margin: 0 0 1.125rem`. El aviso ahora opta explícitamente por
`category-in-use`, con estilos limitados a `.delta-category-in-use`: una columna,
ícono de advertencia centrado arriba, título y descripción con jerarquía y ancho
de lectura, acción centrada y scroll vertical con espacio simétrico para evitar
descentrado al ampliar texto. Usa fuentes, colores y acción de tema existentes.

La única modificación del controlador Ruby es el metadato de presentación.
No cambian restricciones, permisos, datos, notificaciones, traducciones es/en/ko,
422 de Turbo ni redirección HTML con filtros. El feedback sigue retirándose del
DOM para evitar repetición al navegar con Turbo. No se toca el CSS global.

**Evidencia local (2026-11-22):** contenedor efímero `sale_point-web`, este checkout
montado en `/rails`, PostgreSQL exclusivo `delta_category_alert_test`; sin utilizar
la base de desarrollo. Compilación JS/CSS aprobada (advertencia previa del proveedor
telefónico sobre `@position-try`). RSpec focalizado: **128 ejemplos, 0 fallos**, seed
13987: modelos/policies, requests de categorías y aislamiento, paginación/permisos
granulares, `categories_quality_browser_spec`, `sweetalert_theme_browser_spec` y
`admin_delete_confirmation_browser_spec`. Se verificaron geometría centrada en
320/390/768/1440 px, texto al 200 % en es/ko, ARIA del diálogo, foco inicial,
cierre con botón/Escape, retorno del foco y dos intentos Turbo consecutivos.

`bundle exec rubocop app/controllers/admin/categories_controller.rb
spec/requests/admin/categories_spec.rb spec/features/categories_quality_browser_spec.rb`:
3 archivos, 0 ofensas. `bundle exec brakeman --no-pager`: 0 errores, 0 advertencias.
`I18N_STRICT_PARITY=1 python script/audit_i18n.py`: PASS, 282 archivos, 0 hallazgos
de paridad completa. `ruby script/audit_module_quality.rb`: 32 módulos y 28 recursos.
Revisión independiente del diff sin hallazgos funcionales; corregida línea vacía
final señalada por `git diff --check`.

Capturas Chrome locales de escritorio/móvil y colores computados en es/en/ko:
`tmp/capybara/category-warning-{es,en,ko}-{1440,390}.png` (artefactos locales, no
versionados). Contraste calculado desde esos colores: título/blanco **17.85:1**,
descripción/blanco **7.58:1**, acción esmeralda/blanco **5.48:1**, advertencia/ámbar
claro **6.84:1**. No supone una certificación WCAG completa de todos los temas.

**Pendiente:** resultado de CI global del commit publicado, lector de pantalla real
y zoom del navegador (la ampliación de texto al 200 % no los sustituye). Los
hallazgos previos del módulo conservan sus estados; esta mejora no cierra el módulo.

## CATEGORIES-040 / 041 — Paginación y reasignación (2026-11-22)

**Base:** `d787ad0b0313db9e4abbb2c0b80ce568dd4fedec`, `feature/fixes`.
**Propiedad:** Categorías; Productos/Promociones solo como contratos de referencias.

- **CATEGORIES-040 · P2 · UX.** El footer usaba `justify-content: space-between`
  sobre el selector y cada enlace de página individual; los botones se repartían
  por todo el ancho. Ahora el selector y el grupo de navegación son dos unidades,
  con ventana de páginas, posición actual, controles de 44 px y salto de línea
  compacto en móvil. Sin cambios al helper global ni a la navegación de otros módulos.
- **CATEGORIES-041 · P2 · funcionalidad/UX.** Desactivar no elimina las referencias:
  el bloqueo del servidor era correcto, pero no existía un flujo propio para
  liberarlas. `GET references` / `PATCH reassign` ofrecen una categoría activa,
  distinta y de la misma organización, con recuentos y errores por campo. Se
  requiere autorización de actualización en Categorías, Productos y Promociones;
  actualmente la política de escritura de Promociones es administrativa. Se
  oculta la acción y se responde 403 sin los permisos; origen ajeno devuelve 404.

La reasignación conserva las validaciones/callbacks de cada producto y condición,
incluye referencias inactivas y promociones archivadas, y excluye filas retiradas
por `acts_as_paranoid`. No modifica redenciones, precios, beneficios ni estados.
Las condiciones apuntarán a la categoría destino; esta consecuencia se explica en
el formulario. La transacción revierte todo ante un registro inválido. Origen y
destino se bloquean en orden por id, y el destino se vuelve a comprobar al guardar.
La categoría original se conserva: su baja continúa siendo una acción explícita,
protegida por `CategoryMutations#destroy` / `Category#in_use?`. El aviso para una
categoría ya inactiva explica la reasignación, en es/en/ko, sin volver a sugerir
desactivarla. Se mantienen filtros, respuesta 422 y actualización Turbo del catálogo.

**Revisión independiente:** detectó un bloqueo incompatible con la edición normal
de productos (categoría `FOR UPDATE` frente a FK `KEY SHARE`). La regresión con
dos conexiones PostgreSQL reprodujo `ActiveRecord::Deadlocked`; `FOR NO KEY UPDATE`
protege estado/baja y permite finalizar al editor que ya tiene el producto bloqueado.
También detectó el merge superficial de los atributos `data` de `form_with`: se
unificaron los hashes del nuevo formulario y del formulario de Categorías reutilizado,
con pruebas de pantalla directa y modal. Ambos hallazgos corregidos y re-revisados.

**Pruebas añadidas:** destinos vacío/no numérico/inexistente/idéntico/inactivo/retirado/
ajeno, destino desactivado después de abrir el formulario, permisos, aislamiento,
referencias inactivas e históricas, rollback real de una promoción inválida,
edición concurrente, reasignación → baja y preservación de filtros HTML/Turbo.
Paginación Chrome en primera/página intermedia y 320/390/768/1440 px. Capturas
locales en `tmp/capybara/category-pagination-*.png` y `category-references-*.png`.

**Validación local final:** contenedor efímero `sale_point-web` y base exclusiva
`delta_category_alert_test`, sin datos de desarrollo. **170 ejemplos, 0 fallos**
(seed 45173, 3m05s): modelos/policy de Categorías, helper de paginación, requests
de categorías/tenant/reasignación/paginación/permisos granulares/catálogo comercial,
concurrencia PG, navegador de categorías/catálogos/alertas/confirmaciones.
RuboCop focalizado: 7 archivos, 0 ofensas. Brakeman: 0 errores, 0 advertencias.
I18n estricto: PASS, 285 archivos, 0 hallazgos de paridad. Registro documental:
32 módulos / 28 recursos. Compilación CSS aprobada; conserva advertencia previa
del proveedor telefónico sobre `@position-try`. Se incorporan a Categories CI el
servicio, nuevas pruebas, estilos y locales.

**Estado:** CATEGORIES-040/041 verificados localmente; aceptación del SHA publicado
pendiente de CI. Los hallazgos históricos 034–037 conservan sus estados; no se
declara cerrado el módulo ni certificada una auditoría completa de accesibilidad.

## CATEGORIES-042 — Contexto del encabezado (2026-11-22)

**P3 · UX / propio. Base:** `e22f4f2ffeee1c15bcc1517ddf107659e36ed8d0`.
`admin.categories.index.kicker` mostraba «Catálogos / Productos» encima de
«Categorías», mezclando el contexto general con otro catálogo. La vista reutiliza
`admin.shared.sidebar.section_catalogs`: «Catálogos» / «Catalogs» / «카탈로그»,
igual que la sección del menú. Esto evita depender del antiguo `kicker`, incluso
si existe una traducción guardada en PostgreSQL que prevalece sobre YAML. Se
conservan el título y los locales existentes; sin datos, estilos ni lógica de negocio nuevos.

**Verificación local:** Chrome en es/en/ko (1 escenario, 0 fallos, seed 31567),
incluyendo un `kicker` antiguo persistido para comprobar la prioridad del backend.
I18n estricto: PASS, 285 archivos, 0 hallazgos de paridad; registro modular y
`git diff --check` aprobados. CI del SHA publicado pendiente de consulta.

## CATEGORIES-043 — Encabezados y títulos de los catálogos (2026-11-22)

**P3 · presentación compartida. Base:** `f10b79d59a889e215ab91aed88ff68cd5fc6004d`.
Los listados de Categorías, Idiomas, Productos y Unidades de medida reutilizan
`admin/shared/catalog_module_heading`: contexto «Catálogos», un único h1 y la
misma jerarquía tipográfica con los tokens Delta existentes. Se conservan los
subtítulos y la ubicación/atributos de botones y filtros de cada módulo.

`CatalogDesignHelper#catalog_module_page_title` asigna `Delta POS | nombre del
módulo` mediante un mapa de cuatro `controller_path`. El layout administrativo
lo utiliza en todas sus acciones HTML (index/new/edit/show y reasignación), con
el nombre localizado y el comportamiento anterior fuera de ese mapa. No se crean
claves ni se escriben traducciones en PostgreSQL.

La navegación de Unidades de medida tenía un fallback en inglés; se añade su
handler localizado. Productos reutiliza el nombre canónico del módulo también
en su breadcrumb, evitando una denominación distinta en coreano. La matriz de
requests comprueba que cada breadcrumb de listado coincide con el encabezado.

**Pruebas:** nuevo request spec con 48 páginas de es/en/ko y una página fuera del
alcance; Chrome comprueba navegación Turbo y encabezados en 320/390/768/1440 px.
**Evidencia local:** 23 ejemplos aprobados (seed 40762), con flujos de catálogo,
formularios/modales de Unidades y posición del botón de Idiomas. Tras corregir
los breadcrumbs, 11 ejemplos aprobados (seed 46278): matriz HTML, Turbo y helper
de navegación. Capturas de los cuatro catálogos en es/en/ko y escritorio/móvil:
1 escenario aprobado (seed 55552), artefactos `tmp/capybara/catalog-heading-*.png`.
RuboCop: 5 archivos sin ofensas; Brakeman: 0 errores/advertencias; I18n estricto:
285 archivos y 0 hallazgos de paridad; registro modular y `git diff --check`
aprobados. Revisión independiente del cambio completo y los breadcrumbs sin
hallazgos. CSS compilado con la advertencia previa de `@position-try` del proveedor
telefónico. Estado: verificado localmente; CI del SHA publicado pendiente de consulta.


## CATEGORIES-044 — Patrón compartido del listado de catálogos (2026-11-22)

**Base:** `fe96a7fb3c1d6719c1cb7438aa1d5966dc9af716`, `feature/fixes`.
Alcance solicitado: diseño completo de los listados de Categorías, Productos,
Idiomas y Unidades de medida. Sin cambios de modelos, controladores o permisos.

Categorías conserva su diseño y sirve como fuente de los estilos opt-in `catalog-list-*`.
La paginación se extrae a un parcial compartido sin cambiar su frame, tamaño de
página, ventana de enlaces ni permisos. Se conservan los hooks de búsqueda y de CRUD.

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

## CATEGORIES-045 — Rutas de colección tras reemplazo Turbo (2026-11-22)

**P2 · compartido / reproducido.** `url_for` en encabezados y pie heredaba la acción
`update` y su ID al renderizar un listado desde Turbo Stream. La regresión de
actualización comprobó enlaces a `/admin/categories/:id`, en lugar del listado
(1 ejemplo fallido, seed 64211). Idiomas y Unidades comparten ese contrato.

`sort_link` y `pagination_links` aceptan ahora una ruta de colección opcional; los
cuatro catálogos la suministran explícitamente, incluyendo orden móvil. El resto
de consumidores conserva el comportamiento previo. Los parámetros se codifican
con `to_query`; cambiar orden reinicia página y conserva criterios/tamaño.
Regresión de requests comprueba tabla, orden móvil y paginación tras actualizar
por Turbo en los tres módulos que reemplazan la lista; Products conserva navegación
completa. Pruebas posteriores al ajuste: 62 ejemplos aprobados (seed 1913).
Estado: verificado localmente, CI pendiente.

**Verificación final de navegación:** 63 ejemplos, 0 fallos (seed 62874),
`tmp/catalog-list-navigation-final.log`. Incluye parámetros Unicode/`&`, página
única en query, actualización Turbo y navegación real en móvil. La generación
manual de href se sustituyó por opciones explícitas de `url_for`; Brakeman final
8.0.6: 0 errores y 0 advertencias (`tmp/catalog-list-security-final.log`). RuboCop:
8 archivos, 0 ofensas. Revisión independiente final sin hallazgos. El workflow de
Categorías ejecuta también los contratos compartidos y helpers de navegación.

## CATEGORIES-046 — Formulario de edición compacto (2026-11-22)

**P2 · UX · implementado.** Base `ca9727523e93b7d959c641d8a0e9a9421213494d`.
La descripción ocupaba una fila completa, seguida del estado y del enlace de
reasignación, aumentando la altura del modal. La edición usa ahora dos filas
de campos en escritorio, descripción de dos líneas ampliable y reasignación
en el mismo pie que las acciones. En móvil los campos vuelven a una columna;
se mantienen los controles de 44 px, los mensajes de validación, el orden de
teclado y el desplazamiento de respaldo cuando la altura disponible no basta.
El formulario de alta conserva su distribución, y los permisos y textos
existentes en es/en/ko permanecen intactos.

Regresión Chrome en es/en/ko: edición a 1280×720 y 390×844 sin desbordamiento,
acciones accesibles a 390×450 y guardado real. Chrome headless reportó áreas
útiles de 1280×520 y 390×644; la primera implementación excedía en 3 y 59 px
la altura disponible respectivamente (run 45075502414). Se ajustó el límite
al espacio interior del overlay y se redujo el espaciado móvil sin reducir
los controles de 44 px. Aceptación del SHA publicado pendiente de verificar.

## Simplificación del texto de filtros — 2026-12-07

En `/admin/categories` se retira únicamente el párrafo `admin.categories.index.filter_hint` del encabezado de filtros, en todos los locales. Se conservan la clave de traducción, el título, Deltín, campos, filtros y lógica. Base `333e9a31dc35c02c839c2de2747a33a657a7b87a`. Se añade una regresión request que comprueba el encabezado sin el párrafo y con su ayuda. Inspección estática del cambio realizada; RSpec, RuboCop, CI y revisión visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Botón de filtros avanzados — homologación con Productos (2026-12-07)

Base `8fe15b3ba0952640d8902670a2a6b9040c9daa21`, rama `feature/fixes`. Se comparte el contenido del botón (SVG de ajustes, etiqueta traducida y contador) mediante `admin/shared/advanced_filter_trigger` y las reglas visuales del botón de Productos. Se conservan clases de integración, condiciones de apertura, identificadores ARIA, campos, lógica GET/Turbo y disposición propia del módulo; el alcance excluye otros módulos. Se añade regresión de estilos computados y apertura/cierre por teclado a 1440/390/320 px en `spec/features/catalog_presentation_browser_spec.rb`. Inspección estática realizada; RSpec, RuboCop, CI y revisión visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Encabezado de filtros de búsqueda — 2026-12-07

Base `bd43f1e2f41a084a72870934792fb5b19ddb6597`, rama `feature/fixes`. Se homologa únicamente el título de la sección de filtros y el título de su ayuda contextual mediante `admin.catalog_directory.search_filters_title`, con traducciones es/en/ko. Se conserva el nombre de los campos, las etiquetas accesibles vinculadas al encabezado, los filtros y la disposición existente. Se mantienen las claves anteriores para los demás consumidores. Regresión de navegador en `spec/features/catalog_presentation_browser_spec.rb`; inspección estática realizada, ejecución de pruebas y CI pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Seguimiento CI — 2026-12-08

Base: `8aa837a35c69be8dcdc1d24058ed00b2f86d7798`, ejecución 48230504332. Corrección IMPLEMENTADA, pendiente de validar en el nuevo SHA. No se desactivan analizadores ni pruebas.

Separación del registro de títulos en `CatalogPageTitleHelper`, incluido por `CatalogDesignHelper`; conserva todas las claves y elimina el exceso de longitud que reportó Categories CI. Las pruebas de modelos y navegador del SHA base aprobaron.

### Seguimiento de la regresión de títulos (2026-12-08)

Ejecución 48232553481, SHA `fad4d9b9a3a684b89d7d8aadd8ee8f32fb0d5d61`: 204 ejemplos, 1 fallo en `catalog_presentation_spec.rb[1:2]` (HTTP 302 en vez de 200). El mismo contrato falló previamente en español (run 47894667916). No se identificó ruta/destino en los logs; la causa raíz de la redirección no está demostrada. RuboCop aprobado.

IMPLEMENTADO, pendiente de verificación: preparar idioma activo, membresía activa y asignación administrativa explícitamente organizacional antes de autenticar; aislar las 48 combinaciones idioma/catálogo/acción en ejemplos independientes con diagnóstico de ruta y Location. Se conserva la obligación de HTTP 200, títulos, encabezados y breadcrumbs; se añade comprobación del idioma HTML. No se cambian permisos, código de autenticación ni controles del CI. Se conserva la prueba de navegación Turbo entre módulos. Si se reproduce, investigar el destino de la redirección; no seguirla ni volver a autenticar para ocultar el fallo.

Seguimiento run 48233546676, SHA `58cb0f1`: RuboCop focalizado detectó dos infracciones Performance/CollectionLiteralInLoop en el spec. Se extraen las colecciones inmutables de recursos y acciones fuera de los bucles, conservando los 48 escenarios y todas las aserciones. IMPLEMENTADO; pendiente de comprobar CI del nuevo SHA.
