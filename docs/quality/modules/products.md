# Registro de calidad — Productos y catálogo

- **Módulo:** Productos — `/admin/products`, `/admin/products/:id/quote`, `/admin/product_images`.
- **Rama / SHA de inspección original:** `feature/fixes` / `0481ca54046b633aa5b84667455fd134ba3139a4`. **Reauditoría integral de código:** `feature/fixes` / `4a39eef1c00099c7cc0e48042255571e133d5516`.
- **Auditoría:** 2026-11-09; AI Dev Suite (impeccable-audit, ui-ux-pro-max, ponytail-engineering).
- **Estado:** **IMPLEMENTADO, PENDIENTE DE VERIFICACIÓN — cierre bloqueado por CI y pruebas de navegador**.
- **Rediseño y endurecimiento recientes:** `8bf0d5b`, `f40bf16`; corrección RuboCop registrada en este cambio. **SHA de aceptación:** PENDIENTE. **Revisión independiente:** PENDIENTE.

## Alcance y responsabilidad

| Ruta / operación | Componentes examinados | Contrato externo |
|---|---|---|
| Listado / filtros / orden / paginación | `ProductsController`, `ProductsListing`, `ProductsLookup`, `_list`, `index`, specs requests | Totales de stock consultados por identificadores propios; Inventario es responsable de movimientos |
| Nueva / edición / eliminación lógica | `ProductsController`, `ProductFormWriting`, `SaveCatalogEntry`, `Product`, `ProductCommercialCatalog`, `_form`, `_commercial_row` | Referencias a Categorías, SAT, Proveedores e Inventario sin auditar flujos ajenos |
| Detalle e historial de precios | `_show`, `ProductPriceHistory`, `PriceChangeEvent`, `DecidePriceChange` | Listas de precios y promociones: únicamente interacción visible |
| Imágenes | `ProductImagesController`, `ProductImageAssignment`, `ImageUpload`, `ProductImageValidation`, controlador Uppy | Active Storage: archivos, firma, permisos y ciclo de vida |
| Cotización | `ProductPricingPreview`, `Products::Quote`, `product_quote_controller.js` | Listas y promociones: entradas, salida y errores |

**Fuera del alcance interno:** implementación completa de Categorías, SAT, Proveedores, Inventario, Ventas, Listas de precios, Promociones, Terminales y Onboarding. Cualquier fallo propio de esos módulos debe registrarse en su expediente.

## Hallazgos permanentes

Todos los hallazgos siguientes proceden de **inspección estática** del SHA indicado, excepto el estado de CI, obtenido de GitHub Actions. **No se ha reproducido ninguno en un navegador ni en RSpec durante esta auditoría.** Los riesgos de negocio se señalan como hipótesis cuando faltan escenarios ejecutados.

| ID | Prioridad / propiedad | Evidencia y naturaleza | Corrección y prueba de regresión requeridas | Estado |
|---|---|---|---|---|
| **PRODUCTS-001** | **P1 · PROPIO** | **Desacuerdo de unicidad insensible a mayúsculas.** `Product` valida `code` y `sku` con `case_sensitive: false`; `db/schema.rb` tiene índices únicos convencionales sobre `[organization_id, code]` y `[organization_id, sku]`, sin `lower(...)`. En escrituras simultáneas el índice no garantiza la regla del modelo. **Confirmado por código; concurrencia no reproducida.** | Añadir restricciones PostgreSQL consistentes con la regla, auditar duplicados y verificar escrituras concurrentes y datos legados por organización. | IMPLEMENTADO — NO VERIFICADO |
| **PRODUCTS-002** | **P1 · PROPIO** | **No existe flujo para retirar códigos secundarios obsoletos.** `_commercial_row.html.erb` muestra «Quitar» solo en filas no persistidas; `ProductFormWriting#product_params` no admite `_destroy`; los códigos secundarios no tienen selector de estado. Un código existente sigue utilizable si no se edita su valor. **Confirmado por código; efecto operacional por probar.** | Diseñar retiro lógico seguro de códigos secundarios, mantener el principal sincronizado, revisar referencias, botón/confirmación y specs de autorización, persistencia y reuso de identificador. | IMPLEMENTADO — NO VERIFICADO |
| **PRODUCTS-003** | **P2 · PROPIO** | **Errores de código de barras principal terminan fuera del campo.** `Product` valida unicidad de `barcode` pero no longitud/formato; `ProductCommercialCatalog#synchronize_primary_barcode` crea/actualiza `ProductBarcode`, que valida longitud y `Products::BarcodeFormat`; `SaveCatalogEntry` convierte errores de un registro hijo en `errors[:base]`. **Confirmado por código; probar entrada no imprimible y longitud mayor a 100.** | Validar explícitamente `barcode` en el modelo/servicio antes de guardar; adjuntar error a `barcode` y asegurar rollback. | IMPLEMENTADO — NO VERIFICADO |
| **PRODUCTS-004** | **P2 · PROPIO (helper compartido)** | **Errores de formulario sin asociación accesible y IDs duplicables.** `catalog_field` y `catalog_select` solo establecen `aria-invalid`; no agregan `aria-describedby` apuntando a `error_message_for`. El helper genera IDs basados en clase/atributo, por lo que dos variantes con error en `name` producen el mismo ID. **Confirmado por código; lector de pantalla no probado.** | Generar IDs por campo anidado, conectar el mensaje, conservar el formato «campo validación» y añadir specs para varios renglones inválidos y accesibilidad. | IMPLEMENTADO — NO VERIFICADO |
| **PRODUCTS-005** | **P2 · PROPIO / INTEGRACIÓN precios** | **Cotizador ofrece listas no necesariamente cotizables.** `_show` carga todas las `current_organization.price_lists.active`; `Quote#validate_price_list!` rechaza vigencias o segmentos incompatibles. La UI solo muestra un error genérico tras solicitar la cotización. **Confirmado por código; interacción no probada.** | Filtrar o describir listas según fecha/segmento y mostrar explicación localizada del rechazo, sin revelar datos de otras organizaciones. | IMPLEMENTADO — NO VERIFICADO |
| **PRODUCTS-006** | **P2 · PROPIO** | **Precio sin código de moneda en listado/detalle.** `_list` y `_show` llaman `number_to_currency(product.price)` sin el código de moneda base; `Products::Quote` y eventos sí contemplan la moneda organizacional. Puede confundirse el símbolo `$` entre MXN y USD. **Confirmado por código; impacto visual no probado.** | Mostrar el código de moneda organizacional junto con importes; probar organizaciones con MXN y USD y locale es/en/ko. | IMPLEMENTADO — NO VERIFICADO |
| **PRODUCTS-007** | **P2 · PROPIO** | **SKU del producto y de variantes no comparten restricción de unicidad.** `Product` verifica SKU entre productos; `ProductVariant` entre variantes; existen índices independientes. Un SKU igual puede quedar en ambos tipos de registro de la misma organización. **Confirmado por código; ambigüedad de escaneo es hipótesis.** | Definir formalmente la unicidad global por organización y, si aplica, introducir verificación transaccional/BD y specs de conflicto entre ambos tipos. | IMPLEMENTADO PARCIAL — concurrencia entre tablas no verificada |
| **PRODUCTS-008** | **P1 · INTEGRACIÓN Inventario (hipótesis)** | **Cambio de `tracking_mode` sin barrera explícita por inventario previo.** El formulario y params permiten cambiar `none/lot/serial`; `Product` solo valida enum, y `SaveCatalogEntry` no consulta lotes/series existentes. **Riesgo de coherencia por verificar** con contrato real de Inventario. | Probar producto con movimientos/lotes/series y definir transiciones permitidas en el límite de Productos. No refactorizar internamente Inventario aquí. | IMPLEMENTADO EN CÓDIGO — pendiente de prueba operativa |
| **PRODUCTS-009** | **P3 · DOCUMENTACIÓN** | **Guía funcional desactualizada.** `docs/modules/products.md` describe `stock`, `min_stock`, `max_stock` como atributos de `Product`, mientras `spec/models/product_spec.rb` verifica que el inventario no vive en esos campos. **Confirmado por comparación.** | Sincronizar la documentación con inventario por sucursal y las opciones comerciales actuales. | IMPLEMENTADO — NO VERIFICADO |

## Reauditoría focalizada — filtros avanzados (2026-11-09)

**Código base inspeccionado:** `4d2eaf3` en `feature/fixes`. Método de AI Dev Suite: revisión de UX con `impeccable-audit` + criterios de `ui-ux-pro-max` y cambio acotado de `ponytail-engineering`. La identificación de fallos procede de comparación de rutas, Turbo, formularios y componentes; **no** de una sesión visual ejecutada.

| ID | Prioridad / propiedad | Hallazgo y causa comprobable | Remediación publicada | Estado |
|---|---|---|---|---|
| **PRODUCTS-010** | **P1 · PROPIO** | El formulario GET dirigía la actualización exclusivamente a `admin_products_list`, mientras sus filtros quedaban fuera del frame. Los enlaces de orden/paginación también navegaban el frame, dejando `window.location` atrás. `table_page_size_controller.js` usa esa URL visible, por lo que una preferencia nueva perdía parámetros filtrados. | `_filters` usa navegación `_top`, y `_list` hace lo propio con orden/páginas, manteniendo URL, recarga, tamaño de página e historial coherentes. | **CORREGIDO EN CÓDIGO — NO VERIFICADO EN NAVEGADOR** |
| **PRODUCTS-011** | **P2 · PROPIO** | No había chips que identificaran criterios activos ni enlaces para quitar un criterio concreto, pese al estándar modular. Panel de seis campos y botón con tratamiento visual inconsistente frente a Clientes/Sucursales. | Panel reorganizado, dropdowns Delta, categoría con búsqueda, contador de filtros avanzados, chips removibles, limpieza total y botón `Aplicar filtros` compacto (sin ancho completo en móvil). | **CORREGIDO EN CÓDIGO — NO VERIFICADO EN NAVEGADOR** |
| **PRODUCTS-012** | **P2 · PROPIO** | Ya existía `products_search_controller.js` con búsqueda diferida, pero `index.html.erb` no lo conectaba: la búsqueda dependía de pulsar Aplicar. | Se conecta Stimulus al formulario y la entrada de búsqueda, con debounce de 400 ms y protección durante composición IME; la búsqueda incremental actualiza solo el listado y los chips con una respuesta HTML del servidor, sincroniza la URL y mantiene el foco. El botón Aplicar sigue disponible como ruta de recuperación. | **CORREGIDO EN CÓDIGO — NO VERIFICADO EN NAVEGADOR** |

**Evidencia de cambios:** `443b960` (navegación, controles, chips), `5b36ff0` (responsive y `es/en/ko`), `3a70339` (RSpec request y flujo navegador). Las pruebas están escritas, pero no se declara su aprobación hasta obtener resultados efectivos en el SHA de aceptación.

**Criterios adicionales de aceptación:** búsqueda → URL persistida; estado/categoría/destacado/seguimiento/existencias/precios combinados; selección de categorías tenant-safe; chip individual sin perder los otros; botón que nunca ocupa todo el ancho; cambio de página, orden y tamaño sin borrar el filtrado; uso por teclado/lector y en anchos de 320/390/768/1440 px. Se requiere CI focalizado y ejecución visual real.

## Segunda inspección de filtros y listado — 2026-11-09

- **PRODUCTS-013 (P1 · filtros):** la navegación GET normal y el buscador incremental descartaban `sort`, `direction` y `per_page` al construir parámetros, aunque la paginación y el selector de tamaño preservaban la URL. Se añaden campos ocultos validados contra listas permitidas y se prueba su conservación en el formulario y el flujo navegador.
- **PRODUCTS-014 (P2 · UX/estabilidad):** el buscador incremental sustituía el elemento `turbo-frame` completo por otro creado mediante `DOMParser`. Esto interrumpe el ciclo de vida del frame; ahora conserva el nodo y reemplaza solo sus hijos, evitando perder el foco del buscador o el estado del wrapper.
- **PRODUCTS-015 (P2 · presentación):** la página local de Productos en español mostraba un importe con el símbolo **€** acompañado del código **MXN**. `product_money` dependía del símbolo predeterminado del locale; ahora escoge el símbolo explícito para MXN, USD, EUR y KRW sin quitar el código ISO.
- **PRODUCTS-016 (P2 · robustez):** `_filters` llamaba directamente a `current_organization.categories` sin proteger el caso de organización no resuelta, mientras `ProductsLookup` ya contempla ese caso. El selector pasa a devolver opciones vacías sin excepción.
- **PRODUCTS-017 (P3 · comportamiento):** el texto de búsqueda literal `all` se descartaba como si fuera un valor comodín de dropdown; la normalización se limita a los selectores con opción `all` y se elimina el `name=button` innecesario de la petición GET.

**Implementación y verificación:** los cambios de esta reauditoría están publicados en `feature/fixes`, con pruebas de solicitud y de navegador escritas. **No se ha ejecutado una prueba interactiva del localhost**: la conexión de navegador en modo Chat permite inspeccionar el contenido de la pestaña abierta, pero no enviar clics ni introducir valores. El cierre sigue condicionado a RSpec/CI y a una verificación interactiva real tras actualizar el entorno local.

## Controles ya presentes: no duplicar hallazgos anteriores

- `ProductsLookup#accessible_products` limita catálogo y operaciones a la organización actual; `ProductImagesController` valida permisos y organización antes de aceptar imágenes.
- Uppy envía archivos localmente; `ImageUpload` verifica MIME real, tamaño y tokens por organización/usuario con vencimiento.
- `SaveCatalogEntry` registra cambios de precios y crea solicitudes de autorización para usuarios no administradores; la decisión usa bloqueos y revisa precio obsoleto.
- `Quote` valida cantidad, vigencia, opciones, precios y promociones; no equivale a flujo de cobro.
- El formulario de Productos usa `novalidate` y validaciones del modelo; el renderer del catálogo presenta errores individuales, salvo los casos de hallazgo 003/004.
- `spec/features/global_branded_selects_spec.rb` prueba que los selects de Productos se convierten en dropdowns Delta: **no** contabilizar el uso de `form.select` como incumplimiento por sí mismo.
- `ApplicationRecord` usa `acts_as_paranoid`; los modelos que heredan de él excluyen borrados lógicos por defecto. **No** registrar falsos positivos por referencias archivadas o unicidad con soft delete sin considerar este comportamiento.

## Evidencia de implementación (no equivale a aceptación)

Cambios publicados en `feature/fixes` sin fusionar:

| Área | Commits | Estado |
|---|---|---|
| Filtros avanzados compactos, estilos y specs | `dcf6dd6` | IMPLEMENTADO, pendiente de navegador/CI |
| Integridad de código principal/secundario, errores de campos, permisos de retiro y seguimiento | `9e87047`, `ce480cd`, `9c8f18e` | IMPLEMENTADO, pendiente de RSpec/CI |
| Cotización con listas vigentes y mensajes específicos | `b33feb0` | IMPLEMENTADO, pendiente de RSpec y navegador |
| Restricciones de unicidad e integridad de schema | `542e369` | MIGRACIÓN PUBLICADA, pendiente de ejecución |
| Regresiones en modelos y solicitudes | `5bbbca1`, `3c9599f` | PRUEBAS ESCRITAS, ejecución pendiente |
| Guía de Producto actualizada | SHA de este registro | DOCUMENTADO |

**Riesgo no cerrado:** `PRODUCTS-007` tiene validaciones cruzadas de SKU por modelo, pero una concurrencia real entre las tablas Productos y Variantes todavía requiere garantía transaccional o decisión documentada del propietario. Mantener abierto hasta resolverlo.

**Revisión visual pendiente:** filtros avanzados, botón compacto, móvil 320/390/768 px, foco/teclado, selector de precio, errores repetidos y zoom 200%.

## Estado de GitHub Actions del SHA auditado

Fuente: [CI #42615013668](https://github.com/AliRodri1992/sales_point/actions/runs/42615013668), SHA `0481ca5`.

| Trabajo | Resultado real | Atribución |
|---|---|---|
| Fresh migrations and seed data | **PASÓ** | Control transversal; no acredita todos los casos de Productos |
| Security scans | **PASÓ** | Control transversal |
| Rails I18n and YAML audit | **PASÓ** | Control transversal |
| RSpec / Guard against N+1 query regressions | **FALLÓ** | El caso específico Productos y su escalado de consultas pasó con conteos `{1=>1,20=>1,100=>1}`; falló `spec/requests/admin/clients_spec.rb:32` por respuesta 403. **EXTERNO: Clientes** |
| RuboCop | **FALLÓ** | 1146 archivos, 28 infracciones; en el reporte no se listaron archivos propios de Productos. Entre los errores hay archivos de Inventario, Compras, Onboarding y utilidades transversales. **Bloqueo transversal, no defecto de Productos** |

**Pruebas focalizadas en esta auditoría:** NO EJECUTADAS por ausencia de un entorno Rails/Docker conectado. La consulta de logs históricos del SHA no sustituye su ejecución ni confirma que toda la suite Productos esté verde.

**Pruebas de navegador (320/390/768/1440 px, zoom 200 %, foco, teclado, errores, scroll):** NO EJECUTADAS EN ESTA AUDITORÍA.

**Matriz de regresión recomendada:**

- `spec/requests/admin/products_spec.rb`, `spec/requests/admin/product_tenant_access_spec.rb`;
- `spec/models/product_spec.rb`, `spec/features/catalog_redesign_browser_spec.rb`, `spec/features/global_branded_selects_spec.rb`;
- `spec/services/products/price_authorization_spec.rb`, `spec/services/products/commercial_integrity_spec.rb`, `spec/services/products/commercial_pricing_spec.rb`, `spec/services/products/image_security_spec.rb`;
- nuevas regresiones para `PRODUCTS-001` a `PRODUCTS-008` y validación de formularios/navegación accesible.

## Traspasos y reglas de cierre

- **Inventario:** verificar únicamente que el cambio de `tracking_mode` desde Productos no invalida existencias, lotes ni números de serie; registrar internals en `docs/quality/modules/inventory.md` si hay un defecto ajeno.
- **Listas/Promociones:** verificar únicamente lista ofrecida → respuesta de cotización → mensaje de error en Productos.
- **Categorías/SAT/Proveedores:** validar referencias seleccionables/archivadas y feedback desde el formulario de Productos; no extender la auditoría al CRUD vecino.
- **CI global:** requiere corregir bloqueos transversales en los módulos propietarios, sin imputarlos a Productos.

## Auditoría integral de Productos y adecuaciones — 2026-11-09 (revisión de código)

**Método:** AI Dev Suite, `impeccable-audit` (pantallas y estados), `ui-ux-pro-max` (diseño y accesibilidad), `ponytail-engineering` (integridad, cambios acotados y regresión). **Revisión estática** de las rutas de Productos y sus contratos visibles. El acceso a una pestaña `localhost:3000/admin/products` permitió leer contenido, pero **no ejecutar clics ni pruebas visuales de navegador**; no se certifica la apariencia final.

### Cobertura comprobada de código

| Flujo | Revisión y evidencia | Riesgo / límite |
|---|---|---|
| Listado, filtros, orden, paginación | `index`, `_filters`, `_list`, `ProductsListing`, `ProductsLookup`, Stimulus, `spec/requests/admin/products_spec.rb` y `spec/controllers/concerns/admin/products_listing_spec.rb` | Rediseño por grupos y acciones compactas; interacciones móviles/zoom no verificadas |
| Crear, actualizar y cancelar | `ProductsController`, `ProductFormWriting`, `SaveCatalogEntry`, `_form`, `Product` y validaciones por campo | Validar visualmente errores 422 anidados, reintentos e historial de precio |
| Variantes, presentaciones y códigos de barras | `ProductCommercialCatalog`, `ProductVariant`, `ProductPresentation`, `ProductBarcode`, `_commercial_row` y `nested_catalog_controller.js` | Unicidad entre tablas de SKU (`PRODUCTS-007`) permanece abierta a concurrencia |
| Detalle, historial y cotización | `_show`, `ProductPriceHistory`, `ProductPricingPreview`, `Products::Quote`, `DecidePriceChange`, `product_quote_controller.js` | Validar en ejecución errores JSON 404, segmentos, listas y movimientos de precios |
| Imágenes | `ProductImagesController`, `ProductImageAssignment`, `ProductImageValidation`, `ImageUpload`, `product_upload_controller.js` | Token con propósito por usuario/organización, MIME real y límite 5 MB presentes en código; completar pruebas funcionales |
| Bajas y permisos | `ProductPolicy`/`CatalogPolicy`, `ProductsController#destroy`, borrado lógico, `granular_catalog_permissions_spec.rb`, `product_tenant_access_spec.rb` | Verificar respuestas 401/403/404 y dependencias con Inventario/Compras; no cambiar políticas de módulos vecinos |
| Traducciones/UX | `catalog_workspace.css`, parciales de listado/detalle/formulario y `catalog_design.{es,en,ko}.yml` | Traducciones de grupos añadidas; zoom 200 % y navegación teclado requieren navegador |

### Seguimiento incremental: IDs permanentes

| ID | Prioridad y ámbito | Evidencia precisa (inspección estática, salvo CI señalado) | Remediación / prueba | Estado |
|---|---|---|---|---|
| **PRODUCTS-018** | **P2 · Productos / UX** | `_filters.html.erb` distribuía categoría, destacado, modalidad de seguimiento, stock y precios en una grilla plana; las acciones estaban al pie del desplegable, desconectadas de búsqueda/estado. | Grupos semánticos **Clasificación**, **Inventario** y **Rango de precios**, con `fieldset`/`legend`, barra principal alineada, búsqueda con lupa y botón Aplicar compacto. Traducciones `es/en/ko`. Requests y navegador móvil añadidos en `8bf0d5b`. | IMPLEMENTADO; NO VERIFICADO EN NAVEGADOR |
| **PRODUCTS-019** | **P2 · Productos / respuesta API** | `ProductPricingPreview#quote_option` usa `scope.find` y `ProductsController` redirige por `RecordNotFound`, incluso si la solicitud de cotización AJAX esperaba JSON. | Se devuelve 404 JSON localizado para opción no accesible. Regresión de variante de otra organización. `f40bf16`. | IMPLEMENTADO; RSpec PENDIENTE |
| **PRODUCTS-020** | **P2 · Productos / presentación y consultas** | `_show` formateaba eventos con `number_to_currency` predeterminado del locale y podía mostrar símbolo ajeno a la divisa del evento; `_list` no incluía explícitamente la organización al sumar existencias, aunque consultaba IDs filtrados. | Historial usa `product_money(..., currency: event.currency)` y total del listado se acota por `organization_id`. `f40bf16`. | IMPLEMENTADO; RSpec PENDIENTE |
| **PRODUCTS-021** | **P2 · Productos / rendimiento y entradas** | `ProductsListing#apply_search_filter` solo dependía de `maxlength=100` en HTML; el servidor aceptaba búsquedas de longitud ilimitada por GET, amplificando filtros `ILIKE`. | Límite server-side a 100 caracteres y prueba de query en `products_listing_spec.rb`. `f40bf16`. | IMPLEMENTADO; RSpec PENDIENTE |
| **PRODUCTS-022** | **P1 · Productos / CI** | En [CI #42764751462](https://github.com/AliRodri1992/sales_point/actions/runs/42764751462), RuboCop reportó `Rails/Pluck` en `spec/requests/admin/products_spec.rb:420`; **1 infracción de 1165 archivos**, causada por `chips.map { ... }`. | Sustituido por `chips.pluck('aria-label')` en esta adecuación. No afirmar éxito hasta la siguiente ejecución en el SHA publicado. | IMPLEMENTADO; CI PENDIENTE |

**No se duplican hallazgos** `PRODUCTS-001`–`PRODUCTS-017`; se mantienen sus IDs, causas y estados. En particular `PRODUCTS-007` sigue abierto a escritura concurrente entre tablas, a pesar de las validaciones cruzadas e índices independientes. El manejo de inventario histórico del `PRODUCTS-008` requiere regresión con movimientos, lotes y números de serie.

### Evidencias efectivas de CI y puertas pendientes

- [CI #42762512143](https://github.com/AliRodri1992/sales_point/actions/runs/42762512143) sobre `1276798`: **migraciones, Seguridad e I18n PASARON**; **RSpec falló** en escalamiento de teléfonos de Clientes (`spec/performance/n_plus_one_scaling_spec.rb:51`, ámbito **externo a Productos**); **RuboCop falló** por una infracción de `products_spec.rb` (propia; corregida aquí).
- [CI #42764751462](https://github.com/AliRodri1992/sales_point/actions/runs/42764751462) sobre `f40bf16`: Seguridad e I18n **PASARON**; RuboCop **FALLÓ** por la misma infracción. Las demás etapas no tenían resultado final completo en la última consulta.
- Los specs escritos **no son evidencia de ejecución aprobada**; la revisión móvil **no** se ha ejecutado. No se han alterado datos ni ejecutado comandos Rails/Docker sobre el equipo del usuario.
- Puertas de aceptación restantes: RSpec del módulo y completo, RuboCop, migraciones, Seguridad, traducciones, navegador (320/390/768/1440 px, zoom 200 %, teclado, dropdowns y botón), concurrencia SKU, y revisión independiente del expediente en el mismo SHA.

**Dictamen de esta reauditoría integral:** cambios publicados, alcance inspeccionado y riesgos trazados; **VERIFICACIÓN PENDIENTE / NO CERRADO**.

## Auditoría de código completa — 2026-11-10 (SHA `f9e5f648b3b4c8f658780bff9bb3b3c5b3a61dc6`)

**Alcance:** reauditoría sobre el estado real de `feature/fixes`, sin reiniciar los hallazgos `PRODUCTS-001` a `PRODUCTS-022`. Método AI Dev Suite: `impeccable-audit` para estados y accesibilidad, `ui-ux-pro-max` para formularios/listado/responsive, `ponytail-engineering` para dominio, seguridad, permisos y rendimiento. La suite se usó como **metodología de inspección**; no se ejecutaron CLIs de terceros. El análisis se hizo con código de GitHub y logs de GitHub Actions, no con Rails/Docker ni con pruebas interactivas del localhost.

### Matriz de alcance integral y resultado

| Pantalla/flujo propio | Componentes examinados | Dictamen sustentado |
|---|---|---|
| Listado, búsqueda, filtros activos, orden y paginación | `index`, `_filters`, `_list`, `ProductsListing`, `ProductsLookup`, `products_search_controller.js`, CSS y request/feature specs | Implementada la disposición compacta y grupos semánticos, autocompletado/búsqueda diferida, enlaces y persistencia de parámetros; **sin interacción visual probada** |
| Alta y edición | `_panel`, `_form`, `ProductsController`, `ProductFormWriting`, `SaveCatalogEntry`, validaciones del modelo, helper de errores | Validaciones por campo y bloqueo de cambio de precio sin justificación; permanecen casos negativos de referencia y anidamiento pendientes |
| Identidad comercial | `Product`, `ProductVariant`, `ProductPresentation`, `ProductBarcode`, `ProductCommercialCatalog`, `_commercial_row`, `nested_catalog_controller.js` | Índices case-insensitive implementados **por tabla**, baja lógica de códigos secundarios, referencias por organización; pendiente aislamiento de SKU en concurrencia cruzada |
| Ver producto y precios | `_show`, `ProductPriceHistory`, `PriceChangeEvent`, `DecidePriceChange`, UI del cotizador | Historial de moneda, permisos y bloqueo de aprobación obsoleta; sin probar navegación de historial, selectores y errores con teclado |
| Cotización | `ProductPricingPreview`, `Products::Quote`, `product_quote_controller.js` | Validaciones de cantidad, lista, vigencia, segmento, organización, variantes y moneda; respuesta JSON 404 para referencias ausentes; falta prueba de navegador |
| Imágenes | `ProductImagesController`, `ProductImageAssignment`, `ImageUpload`, `ProductImageValidation`, Uppy y specs | Comprueba permisos, MIME real, 5 MB, firma con propósito/usuario/organización y expiración; falta prueba visual subida/error/reintento |
| Permisos, eliminación y notificaciones | `ProductPolicy`, `CatalogPolicy`, `ProductsController#destroy`, `CatalogNavigation`, specs de permisos y acceso entre organizaciones | Defensa por acción Pundit, scoping por tenant y retiro lógico con bloqueo de historial; resultados 401/403/404/422 pendientes de ejercicio integral |
| Rendimiento/idiomas | `_list`, `ProductsListing`, CSS, `catalog_design.{es,en,ko}.yml`, pruebas N+1 | La prueba de N+1 de Productos en CI registró 1 consulta de totales para 1/20/100 productos; i18n y lint pasan en el SHA auditado |

### Hallazgos nuevos — conservar estos IDs

| ID y prioridad | Propiedad / evidencia de código | Impacto, reproducción mínima y prueba solicitada | Estado |
|---|---|---|---|
| **PRODUCTS-023 · P1** | **PROPIO / confirmado por lógica de resolución.** `ProductsLookup#find_product_by_id_or_slug` prioriza `find_by(slug: id_param)`; si no hay coincidencia exacta, `find_product_by_code` mezcla `lower(slug)` y `lower(code)` mediante `OR` y toma `.first`. Los índices únicos son independientes para código y slug, así que un código puede coincidir con el slug de otro producto en la misma organización. | Producto A con `code: 'coffee'`, `slug: 'product-a'`; producto B con `slug: 'coffee'`, `code: 'product-b'`: solicitar `/admin/products/coffee` abre B, no A. **La ruta por código es ambigua**; existe riesgo de operar el registro equivocado si se utiliza ese identificador en la URL. Separar semánticamente rutas por código/slug o establecer precedencia inequívoca y probar lectura/edición y variantes de mayúsculas. | **ABIERTO — confirmación de escenario por RSpec pendiente** |
| **PRODUCTS-024 · P2** | **PROPIO / discrepancia de reglas por confirmar.** `_form` usa `current_organization.categories.available`, pero `Product#valid_catalog_references` valida presencia y pertenencia para `category_id`, **no que la categoría esté activa**; también admite `organization_id: nil` en una categoría. | Un POST manipulado podría asignar una categoría inactiva no seleccionable en el formulario. Confirmar si las categorías globales y las inactivas son legadas válidas o si solo deben retenerse al editar **sin permitir asignaciones nuevas**. Añadir pruebas para alta, cambio y conservación histórica en cada caso. | **HIPÓTESIS DE REGLA — aclarar negocio antes de corregir** |
| **PRODUCTS-025 · P2** | **PROPIO / confirmado en formulario.** `_commercial_row` genera los selectores de `product_variant_id` y `product_presentation_id` con `@product.*.select(&:persisted?)`. Las variantes y presentaciones recién agregadas en ese formulario no están persistidas. | En un alta que agrega variante nueva y código secundario, el código **no puede asociarse a la variante recién creada** en el mismo formulario; requiere un guardado y una edición posteriores. Definir si se acepta flujo de dos etapas y explicarlo en UX, o soportar referencias temporales y resolverlas transaccionalmente. Probar el escenario con JS y request. | **ABIERTO — decisión UX/flujo pendiente** |
| **PRODUCTS-026 · P2** | **PROPIO / confirmado por código.** `ProductsListing#apply_price_filter` aplica mínimo y máximo por separado; `_filters` no valida la relación entre ellos ni muestra un error debajo del par. | Solicitar `min_price=200&max_price=100` produce un resultado vacío sin indicar el rango inválido. Implementar validación de cruce en servidor, mensaje localizado en el grupo de precios y control accesible del error; prueba GET y pantalla a 390 px. | **ABIERTO — remediación pendiente** |

**No duplicar causas antiguas:** `PRODUCTS-001` ya tiene índices `LOWER(code)` y `LOWER(sku)` en `db/schema.rb` y migraciones. `PRODUCTS-002` tiene `_destroy` para códigos secundarios; `PRODUCTS-003/004` cuentan con validación del código principal y `aria-describedby` por campo; `PRODUCTS-008` verifica inventarios históricos, movimientos y lotes antes de modificar `tracking_mode`. **PRODUCTS-007 permanece abierto**: la validación cruzada entre `products` y `product_variants` no impide por sí sola escrituras simultáneas en tablas distintas; debe protegerse con una estrategia transaccional demostrable y tests concurrentes.

### Resultado real de controles y atribución

**SHA del código auditado y del CI:** `9ac9c227f729bbcc8b045ee8604775d083e41511` · [CI #42809388942](https://github.com/AliRodri1992/sales_point/actions/runs/42809388942). El SHA inicial de esta sección (`f9e5f64`) únicamente añadió documentación al expediente de Categorías; los archivos inspeccionados de Productos no cambiaron entre ambos SHA.

| Control | Resultado confirmado | Propiedad |
|---|---|---|
| RuboCop | **PASÓ** | Global |
| Security scans | **PASÓ** | Global |
| Rails I18n and YAML audit | **PASÓ** | Global |
| Fresh migrations and seed data | **PASÓ** | Global; no equivale a prueba concurrente |
| RSpec, guardia de N+1 | **FALLÓ** | **EXTERNO: Clientes**. `spec/performance/n_plus_one_scaling_spec.rb:51` esperaba al menos una consulta SQL de teléfonos y obtuvo 0. La prueba de Productos en el mismo job mostró **{1=>1, 20=>1, 100=>1}** para agregaciones de existencias, sin crecimiento de N+1 |

El fallo de Clientes **bloquea la aceptación global**, pero no se atribuye a Productos. El RSpec general no es verde y las suites focalizadas de formularios, cotizaciones, concurrencia y navegador **no se han ejecutado en este trabajo**. Las pruebas existentes se inspeccionaron, sin atribuirles aprobación que no consta en los logs.

### Plan de verificación priorizado, sin aprobar anticipadamente

1. **P1 — Identidad y unicidad:** reproducir `PRODUCTS-023` con código/slug homónimos, resolver precedencia, ejecutar RSpec de lectura/edición; proteger `PRODUCTS-007` entre tablas en concurrencia con transacciones paralelas.
2. **P2 — Alta y edición:** verificar anidamiento de variantes/presentaciones/códigos (`PRODUCTS-025`), catálogos activos e históricos (`PRODUCTS-024`), rollback al fallar nested records, precio con motivo, registro y aprobación concurrente.
3. **P2 — Listado/UI:** probar precios invertidos (`PRODUCTS-026`), combinación de 8 criterios, chips, historial, ordenación, paginación, cambio de tamaño, carga/vacío/error, dropdowns, teclado, foco, lector y zoom 200 %; resoluciones 320/390/768/1440 px.
4. **Seguridad:** verificar 401/403/404/422, protección entre organizaciones, URLs por slug y código, rechazo de archivos falsificados/expirados, tokens de imagen y redirecciones seguras.
5. **CI:** finalizar RSpec focalizado y global, RuboCop, I18n, migraciones y seguridad para **el mismo SHA de aceptación**, más revisión independiente.

**Estado y decisión:** `AUDITADO — NO CERRADO`. Esta reauditoría **no modificó lógica, esquema ni datos**; agrega evidencia y nuevos hallazgos al registro permanente. Faltan pruebas interactivas de navegador real: la única pestaña local accesible en modo de lectura estaba en `/admin/languages`, no en Productos. Ningún resultado de UX/zoom se presenta como observado.

## Adecuaciones de hallazgos abiertos — 2026-11-10

**Rama:** `feature/fixes`. Los cambios siguientes se implementaron tras la auditoría anterior y conservan los IDs originales; **implementado no equivale a verificado**.

| Hallazgo | Adecuación efectuada | Evidencia / estado |
|---|---|---|
| **PRODUCTS-007 (P1)** | Nuevo registro `product_sku_claims`, índice único por organización y SKU normalizado y callbacks transaccionales en `Product` y `ProductVariant`; migración con revisión de conflictos legados y backfill. Las escrituras a través de los modelos compiten por la misma reserva. | `20261110160000_create_product_sku_claims.rb`, concern `ProductSkuReservation`, `product_sku_claim_spec.rb` incluye prueba concurrente. **IMPLEMENTADO, PENDIENTE DE RSpec/DB**. Los cambios por SQL directo que omitan callbacks requieren seguir el contrato de reservas. |
| **PRODUCTS-023 (P1)** | Las URLs generadas utilizan ID numérico estable; resolución por slug/código solo devuelve un resultado si hay una coincidencia única. El modelo rechaza nuevos conflictos cruzados de código y slug y evita generar slugs que colisionen con códigos existentes. | `Product`, `ProductsLookup`, specs de modelo, búsqueda y request; casos legados construidos saltando validación deliberadamente. **IMPLEMENTADO, PENDIENTE DE RSpec**. |
| **PRODUCTS-024 (P2)** | Se rechazan nuevas asignaciones a categorías inactivas, eliminadas y ajenas. Se conserva una categoría histórica inactiva si el campo no cambia. Los datos de demostración seleccionan solamente categorías activas. | `Product#valid_catalog_references`, `db/seeds.rb`, spec del modelo. **IMPLEMENTADO, PENDIENTE DE RSpec/SEEDS**. |
| **PRODUCTS-025 (P2)** | El editor permite seleccionar variantes y presentaciones creadas en el mismo formulario antes del primer guardado. Claves temporales enlazadas con registros anidados dentro de la validación; el servidor rechaza tokens sin coincidencia. | `_commercial_row`, `nested_catalog_controller.js`, `ProductFormWriting`, `ProductCommercialCatalog`, specs request y feature. **IMPLEMENTADO, PENDIENTE DE RSpec/NAVEGADOR**. |
| **PRODUCTS-026 (P2)** | Un mínimo mayor que el máximo ya no elimina todos los resultados sin explicación: aparece un error localizado asociado por ARIA a ambos campos y el listado conserva los demás criterios. La búsqueda dinámica sincroniza el error. | `Products::PriceFilter`, `ProductsListing`, `_filters`, JS, CSS, locales `es/en/ko` y request spec. **IMPLEMENTADO, PENDIENTE DE RSpec/NAVEGADOR**. |

**Hallazgo de CI secundario:** un primer CI tras estas adecuaciones indicó 17 ofensas RuboCop y que Brakeman no podía analizar la expresión de ARIA de precios. Se refactorizaron los métodos señalados y se simplificó el ERB en un commit posterior. El mismo primer CI no llegó a ejecutar la suite de RSpec porque las semillas asignaban categorías inactivas a productos; se ajustó `db/seeds.rb`. Revalidar **en el commit final**.

**Aún pendientes para aceptación:** ejecución completa de RSpec, migraciones y seeds sin errores, Brakeman, RuboCop y traducciones en el SHA publicado; navegador real (formulario anidado, filtros, teclado, resoluciones 320/390/768/1440, zoom 200 %); revisión independiente. No se aplicó ningún cambio a la base de datos de desarrollo del usuario desde esta sesión.

## Verificación focalizada de Productos — 2026-11-10

La primera ejecución real de [Products CI #42817098840](https://github.com/AliRodri1992/sales_point/actions/runs/42817098840) inspeccionó 195 ejemplos de modelos, transacciones, controladores, servicios e integración. **190 aprobaron y 5 fallaron**: dos expectativas incorrectas del atributo HTML booleano `details[open]`, una selección de campos que incluía el contenido de un `template` de filas vacías, una moneda de prueba no creada y una categoría de otra organización usada por el spec de promociones. Las pruebas de reserva compartida de SKU, incluida la concurrencia entre dos inserciones, **pasaron**. La ejecución no llegó al paso de navegador porque los ejemplos anteriores fallaron.

Se actualizaron las expectativas sin alterar el comportamiento correcto de producción: revisión de presencia real del atributo `open`, selector limitado a filas activas, creación explícita de MXN y uso de categoría perteneciente a la organización del producto. Se incorporó también el test de paginación al CI de Productos: su expectativa `admin_products_list` estaba obsoleta desde que los enlaces usan `_top` para mantener los filtros en la URL.

**Estado:** correcciones de regresión publicadas; aceptación condicionada a repetir el CI focalizado completo, incluidas las pruebas de navegador en esta misma rama.

## PRODUCTS-027 — Selección de opciones nuevas en navegador (2026-11-10)

**P1 · Interfaz de alta / impacto real demostrado.** [Products CI #42818044846](https://github.com/AliRodri1992/sales_point/actions/runs/42818044846) pasó modelos, requests, SQL, concurrencia y paginación, pero **falló** una prueba real de navegador: al guardar un código de barras para una variante nueva, el código se persistió **sin** `product_variant_id`. [Products CI #42818823533](https://github.com/AliRodri1992/sales_point/actions/runs/42818823533) aisló la causa: inmediatamente antes del envío el `select` nativo contenía `value=""` aunque la opción `new:1794315018704` estaba disponible y el `client_key` existía en el formulario. `nested_catalog_controller.js#refreshLinks` destruía y recreaba todos los `option` dinámicos ante **cada evento input**, invalidando la selección del navegador.

**Corrección:** actualizar las opciones de forma incremental (crear nuevas, actualizar etiquetas y retirar únicamente las desaparecidas) sin desmontar la opción seleccionada; recuperar el valor temporal únicamente al restaurar errores del formulario. La prueba de navegador `spec/features/products_quality_browser_spec.rb` ahora exige selección real y persistencia de las asociaciones tras modificar otro campo.

**Estado:** CORREGIDO EN CÓDIGO; verificar en CI y navegador antes de marcar CERRADO. No hay modificaciones de datos locales.


## Adecuaciones adicionales de la revisión completa — 2026-11-11

| Hallazgo | Corrección adicional | Verificación |
|---|---|---|
| **PRODUCTS-002** | El retiro de un código secundario ahora asigna `deleted_at` dentro del guardado del producto; la asociación y las búsquedas solo incluyen códigos activos, el índice parcial y la validación liberan el valor retirado para reutilización. El código principal se mantiene protegido contra retiro anidado. | Requests añadidos para conservar historial, reutilizar el valor y bloquear el retiro del principal. **Pendiente de CI**. |
| **PRODUCTS-027** | La regresión de navegador ahora selecciona las variantes/presentaciones mediante el dropdown visual Delta, no manipulando directamente el `select` nativo oculto. | **Products CI #43014643648 PASÓ** (RuboCop y dos flujos de navegador); incluye el cambio de prueba del dropdown real. |
| **PRODUCTS-019** | La expectativa de opción comercial ajena se ajustó al contrato de seguridad existente: 404 JSON localizado, sin redirección HTML. | Request spec actualizado; pendiente de CI actual. |

**CI actual tras el retiro lógico:** Products CI #43015071259 detectó una única infracción de formato RuboCop en `product_barcode.rb`; se corrigió en el commit siguiente. La suite focalizada estaba ejecutándose al actualizar este registro. El CI general previo #42821578997 registró 133 fallos globales; los fallos de Productos identificados fueron la selección de opción nueva y expectativas de sincronización URL en specs de navegador. El resto pertenece a otros módulos y no se atribuye a Productos.

**No cerrar aún:** PRODUCTS-001–027 permanecen sujetos a los controles del mismo SHA final, en particular la prueba completa de códigos retirados, concurrencia SKU, cotizador, tracking con inventario existente, filtros y navegación real. Los hallazgos ya implementados no se marcan como verificados solo por tener código o specs añadidos.

## Dictamen

**IMPLEMENTADO EN CÓDIGO; VERIFICACIÓN PENDIENTE; NO CERRADO.**

Hay **2 hallazgos P1 propios basados en el código**, **1 riesgo P1 de integración pendiente de reproducción**, **5 P2** y **1 P3**. Los estados no acreditan fallas observadas en un entorno de ejecución.

Puertas restantes: corregir P1 y P2 o aceptar riesgos según el estándar, añadir regresiones, ejecutar RSpec/RuboCop/security/I18n y revisión de navegador real, comprobar **GitHub Actions verde en el SHA de aceptación** y obtener revisión independiente. No fusionar ramas en estado rojo.

Política: [Estándar modular](../module-quality-standard.md) · [Plantilla](../module-audit-template.md).

### Riesgo de integración detectado desde Categorías — PRODUCTS-028 (2026-11-11)

| ID | Prioridad / clase | Evidencia y causa raíz | Corrección / prueba | Estado |
|---|---|---|---|---|
| **PRODUCTS-028** | **P2 · INTEGRACIÓN con Categorías** | La baja de Categoría usa `with_lock` y verifica referencias, pero `Product#valid_catalog_reference?` (líneas 113–119) solo consulta `organization_id`, `active?` y `deleted_at`; no bloquea la fila de Categoría. Una creación/actualización concurrente puede validar antes de la baja y persistir `category_id` después de que Categorías marque la fila como retirada. | Usar el mismo bloqueo transaccional al asignar/modificar `category_id` y en la baja lógica; spec concurrente con dos transacciones y aserción de que no se crea referencia activa a categoría retirada. Coordinar con Categorías y Promociones. | **ABIERTO · riesgo confirmado por secuencia de código; concurrencia no reproducida** |

Detectado por la reauditoría de Categorías del 2026-11-11. Este apunte cubre únicamente el contrato de asignación de categoría; no amplía el alcance a una nueva auditoría integral de Productos.

## PRODUCTS-029 — Encabezado y título de pestaña compartidos (2026-11-22)

Base `f10b79d59a889e215ab91aed88ff68cd5fc6004d`, `feature/fixes`. Productos añade
el contexto localizado «Catálogos» y reutiliza la misma jerarquía de encabezado
de Categorías, Idiomas y Unidades de medida. Su título de pestaña pasa a
`Delta POS | Productos`, con el nombre localizado, en listado/alta/edición/detalle;
los títulos de producto capturados por parciales no reemplazan el nombre del módulo.
Pruebas compartidas y resultados de esta adecuación en **CATEGORIES-043**.
El alcance se limita a presentación; PRODUCTS-028 conserva su estado.

## PRODUCTS-030 — Rediseño de filtros avanzados (2026-11-22)

**Base:** `1f2877b10414119a4873a97aee770e4bbb41d382`, `feature/fixes`.
Alcance: panel de filtros de `GET /admin/products` y su feedback de búsqueda.
Capturas previas locales: `tmp/capybara/product-filters-before-{es,en,ko}-*.png`.

Se sustituye la composición de cards anidadas por un acordeón de ancho completo,
icono propio y descripción, tres grupos semánticos con separadores y jerarquía de
campos consistente. Clasificación e Inventario conservan sus dos opciones; Precio
presenta mínimo/máximo en pareja, moneda y ayuda. Aplicar/Limpiar forman una única
fila al final, accesible tras completar los criterios. Controles de al menos 44 px,
foco visible con token de marca, columnas 3/2/1 según el espacio disponible y
respeto por movimiento reducido. Estilos exclusivos en `products_filters.css`;
se retira el bloque duplicado/anterior de `catalog_workspace.css`.

Se conservan campos, IDs, valores, queries GET, filtros de organización, orden,
tamaño de página, búsqueda IME/debounce, chips y validación de rango. Al buscar
con criterios avanzados, `syncBadges` sincroniza también el contador del acordeón:
una regresión previa reprodujo el contador ausente pese a `min_price=5` aplicado.
Se añaden tres textos equivalentes en es/en/ko; sin cambios de modelo o servidor.

**Verificación local:** 76 ejemplos, 0 fallos, seed 36144 (67 requests de Productos,
7 flujos de catálogo y 2 nuevas regresiones de diseño/contador). Incluye teclado,
320/390/768/1440 px, filtros móviles, orden/tamaño de página y persistencia al recargar.
Compilación JS/CSS y RuboCop de los tres specs aprobados; I18n estricto: 288 archivos,
0 hallazgos de paridad. Registro modular: 32 módulos / 28 recursos.
Revisión independiente sin hallazgos. Brakeman: 0 errores y 0 advertencias.
Capturas finales es/en/ko en cuatro anchos: 1 escenario, 0 fallos (seed 61280),
archivos `tmp/capybara/product-filters-after-*.png`. CI del SHA publicado pendiente.
El registro no declara cerrado el módulo ni sus hallazgos previos.

Comprobación adicional de rango invertido en móvil: 1 ejemplo, 0 fallos (seed
11528). Capturas definitivas con transiciones finalizadas: 1 escenario, 0 fallos
(seed 53574), incluido el panel aislado `tmp/capybara/product-advanced-filters.png`.


## PRODUCTS-031 — Listado alineado con Categorías (2026-11-22)

**Base:** `fe96a7fb3c1d6719c1cb7438aa1d5966dc9af716`, `feature/fixes`.
Alcance solicitado: diseño completo de los listados de Categorías, Productos,
Idiomas y Unidades de medida. Sin cambios de modelos, controladores o permisos.

Se reutilizan el encabezado, directorio, tabla, acciones, estado vacío y pie de
Categorías. Las tarjetas móviles muestran código, SKU, imagen, precio, existencias,
categoría, destacado y estado; reutilizan las mismas acciones autorizadas. Se
conservan los filtros avanzados PRODUCTS-030 y las consultas/aislamiento existentes.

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

## PRODUCTS-032 — Información esencial de la tabla (2026-11-22)

**Base:** `6eff756c21c7637aecea1a66dc5a91c1e7f04022`, `feature/fixes`.
Alcance solicitado: reducir la información del listado de Productos a cinco
columnas: Producto, Precio, Existencias, Estado y Acciones. No se modifican
modelos, consultas, importes, validaciones, permisos ni filtros del servidor.

Nombre, código y SKU se agrupan en una identidad compartida por tabla/tarjeta.
El SKU vacío o idéntico al código se omite; los identificadores largos se ajustan
sin recortarse. Destacado pasa a una estrella junto al nombre, con texto accesible.
El nombre enlaza al detalle solo con permiso de consulta. Categoría sigue en el
filtro y detalle. Precio/existencias mantienen formato y agregación existentes.
Se ajusta el skeleton a cinco columnas. El orden por código permanece disponible
en el control de orden, ahora visible también en escritorio para Productos.

Estilos nuevos opt-in en `products_listing.css`; los estilos del control de orden
se reutilizan sin cambiar la visibilidad desktop del resto de catálogos. Se usan
exclusivamente traducciones existentes de es/en/ko. Se conserva el patrón visual
compartido de PRODUCTS-031, el acordeón de filtros de PRODUCTS-030 y sus acciones.

**Verificación local:** regresión inicial reproducida (seed 4634). Suite aplicable:
92 ejemplos, 0 fallos (seed 27320), con requests de Productos, matriz es/en/ko,
paginación y Chrome de filtros, catálogo compartido y nueva presentación. Incluye
320/390/768/1440 px, tabla sin overflow, identificadores, enlace/estrella, orden por
código desde escritorio, conservación de criterios y reinicio de página.
RuboCop: 2 archivos sin ofensas; Brakeman 8.0.6: 0 errores y 0 advertencias.
I18n estricto: 291 archivos, 5,418 claves por idioma, 0 hallazgos de paridad.
Registro modular válido (32 módulos / 28 recursos), CSS compilado y diff limpio.
Revisión independiente sin hallazgos accionables.

Capturas reales con estados activo/inactivo, destacado, existencias y SKU de
50 caracteres: 1 escenario, 0 fallos (seed 9952), es/en/ko en cuatro anchos,
`tmp/capybara/product-information-*.png` y `product-table-redesigned.png`.
Referencia anterior de ocho columnas: `product-list-compact-before.png`.
CI del SHA publicado pendiente; no se certifica el cierre integral del módulo,
ni una auditoría exhaustiva con lector de pantalla o zoom manual.

Permisos granulares de Productos: 6 ejemplos, 0 fallos (seed 38782), incluidos
listado sin escritura, consulta sin edición y acciones autorizadas por separado;
`tmp/product-list-compact-permissions.log`. Total funcional local de esta adecuación:
98 ejemplos aprobados, además del escenario de capturas.

## PRODUCTS-033 — Orden en los encabezados con flechas (2026-11-22)

**Base:** `71afe55a98a1b0bff2668c7a30b1158d85480832`, `feature/fixes`.
El usuario sustituye el control separado de orden de escritorio de PRODUCTS-032
por controles junto al nombre de las columnas. Producto, Precio, Existencias y
Estado ofrecen pares de flechas SVG propias; la dirección efectiva se destaca
y se publica en `aria-sort`. Los enlaces indican la siguiente acción en es/en/ko,
alternan asc/desc, conservan filtros/tamaño de página y reinician la página.
El orden predeterminado Producto ascendente también se refleja sin query explícita.
El menú anterior permanece en las tarjetas móviles, donde no hay cabeceras de tabla.

Se amplía la lista blanca de `ProductsListing` a estado y existencias. El total
ordenado coincide con el mostrado: suma de inventarios de la organización actual
en todas sus sucursales, con cero para productos sin inventarios. Subconsulta Arel
correlacionada por product_id, sin interpolar SQL del usuario, dirección validada
y desempate estable por products.id ASC. Hay índice existente en product_id.
No se modifican modelos, permisos, validaciones, otras tablas ni migraciones.

Nuevo `ProductListingHelper` con rutas de colección explícitas y controles de al
menos 44 px, semántica de tabla y etiquetas de siguiente acción. CSS limitado a
Productos; el resto de catálogos conserva sus controles. Se usan textos existentes.

**Regresión:** 3 ejemplos fallidos (seed 59869) por estado ARIA ausente y orden de
existencias/estado no admitido. **Suite local:** 93 ejemplos, 0 fallos (seed 39460),
requests de Productos/paginación, concern de listado, interfaz de filtros y flujos
Chrome de catálogo. Incluye suma en dos sucursales, inventario vacío, aislamiento,
desempates y teclado asc/desc con filtros. Revisión independiente sin hallazgos.
I18n estricto: 291 archivos, 5,418 claves por idioma, 0 hallazgos; registro modular
válido. Brakeman 8.0.6: 0 errores y 0 advertencias. Capturas y verificación final de
estilo en curso; CI del SHA publicado pendiente. No se certifica cierre del módulo.

**Verificación final:** RuboCop 4 archivos sin ofensas; 3 regresiones de orden
aprobadas (seed 26010) y 2 flujos Chrome aprobados (seed 20064), tras sustituir
el dispatch dinámico por ramas Arel asc/desc explícitas. Capturas es/en/ko en
320/390/768/1440 px: 1 escenario aprobado (seed 8032), sin overflow, mostrando
Precio descendente seleccionado. Archivos `tmp/capybara/product-header-sort-*.png`
y `product-table-column-sorting.png`; logs `tmp/product-header-sort-*.log`.
La inspección confirma ausencia del menú de escritorio y pares de flechas junto
a los cuatro encabezados ordenables. CI del SHA publicado pendiente de consulta.


### Reauditoría de los formularios Nuevo y Editar · 28 de noviembre de 2026

**Responsable:** módulo Productos. **Estado:** verificación parcial. La [ejecución sobre cc6813a](https://github.com/AliRodri1992/sales_point/actions/runs/46153065497) ejecutó los formularios Rails en Chrome con viewports de 1920×1080, 1440×900, 1280×800, 1024×768, 768×1024, 390×844 y 320×568. RSpec mide galería y posición horizontal de las tres tarjetas al inicio, al añadir una y tres filas, al retirar las filas y al mostrar errores de formulario. Los PNG se conservan en el artefacto del workflow. La comparación de tipografía, bordes, espaciado, ayudas y huecos con el original requiere revisión visual. El reconocimiento de la paridad integral sigue pendiente.

El selector fiscal consulta configuraciones internas activas aplicables a productos. El importador admite sat_taxes.csv y las semillas de códigos de impuestos se mantienen separadas. El conteo efectivo de configuraciones del entorno inspeccionado requiere acceso a esa base de datos.

## Integración con Impuestos — 2026-11-29

Se sustituye la referencia directa a `SatTax` por `Tax` de la organización en el formulario y modelo de Productos. Se conserva el diseño y el desplegable existente. La asignación de impuestos de otros tenants se rechaza en el modelo y la base. Esta etapa presupone reconstrucción de la base; no es una actualización compatible con datos anteriores. Pendientes: ejecución de migraciones, semillas, RSpec, RuboCop, CI y navegador.

### Ayuda Deltín de Productos registrados — 2026-12-07

Base `687a8d8533cfd80a01810bf629a719ce870145a8`, rama `feature/fixes`. Se confirma por inspección ERB que el encabezado del directorio no invocaba una ayuda contextual. Se añade el parcial compartido junto al título, fuera de la condición de resultados, con propósito, uso y ejemplo propios en es/en/ko. Se conservan el contador textual, ordenamiento, paginación, filtros, permisos y ayudas de otras secciones. Regresiones request para los tres estados y traducciones, y navegador para apertura por teclado y retorno de foco. Inspección estática realizada; RSpec, RuboCop, I18n, CI y aceptación visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Botón de filtros avanzados — homologación con Productos (2026-12-07)

Base `8fe15b3ba0952640d8902670a2a6b9040c9daa21`, rama `feature/fixes`. Se comparte el contenido del botón (SVG de ajustes, etiqueta traducida y contador) mediante `admin/shared/advanced_filter_trigger` y las reglas visuales del botón de Productos. Se conservan clases de integración, condiciones de apertura, identificadores ARIA, campos, lógica GET/Turbo y disposición propia del módulo; el alcance excluye otros módulos. Se añade regresión de estilos computados y apertura/cierre por teclado a 1440/390/320 px en `spec/features/catalog_presentation_browser_spec.rb`. Inspección estática realizada; RSpec, RuboCop, CI y revisión visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

### Encabezado de filtros de búsqueda — 2026-12-07

Base `bd43f1e2f41a084a72870934792fb5b19ddb6597`, rama `feature/fixes`. Se homologa únicamente el título de la sección de filtros y el título de su ayuda contextual mediante `admin.catalog_directory.search_filters_title`, con traducciones es/en/ko. Se conserva el nombre de los campos, las etiquetas accesibles vinculadas al encabezado, los filtros y la disposición existente. Se mantienen las claves anteriores para los demás consumidores. Regresión de navegador en `spec/features/catalog_presentation_browser_spec.rb`; inspección estática realizada, ejecución de pruebas y CI pendientes. Estado: IMPLEMENTADO, NO CERRADO.

## Alta inteligente por código

Propietario: Productos. Entrada desde el catálogo y desde el campo de código de barras de Nuevo producto. La ruta de lectura `GET /admin/product_scan` exige permiso de alta y una organización accesible. El enlace a la ficha requiere permiso de detalle.

El escaneo resuelve primero códigos locales, incluidos códigos secundarios vinculados a variantes o presentaciones. La consulta externa es explícita y utiliza Open Food Facts v3. El usuario selecciona los campos que desea reemplazar. La fotografía externa se conserva por referencia y el detalle acredita la fuente. El contenido físico del envase se almacena separado de las unidades comerciales. Se mantiene la transacción de alta y el índice único por organización de los códigos de barras.

| Verificación | Evidencia en el árbol de trabajo |
|---|---|
| Contrato HTTP | `bundle exec ruby test/open_food_facts_test.rb`: 5 pruebas, 11 aserciones, cero fallos. Respuestas parciales, código interno, fotografía de origen inválido, 404, 429, 503 y tamaño máximo. |
| Caída de red | El cliente Rails devolvió `unavailable` ante la imposibilidad de resolver el host externo. Consulta real desde Rails verificada con el código 3017620422003 (Nutella). |
| Interfaz e idiomas | JavaScript compilado con esbuild, plantillas ERB compiladas y auditoría I18n aprobada en es/en/ko. El formulario conserva la captura y anuncia los resultados en una región de estado. |
| Análisis | RuboCop focalizado sin infracciones, Brakeman sin advertencias y registro de propiedad de rutas validado. |
| Integración | Las pruebas de solicitudes, concurrencia y navegador se ejecutan en CI de Productos. |

### Seguimiento CI — 2026-12-08

Base: `8aa837a35c69be8dcdc1d24058ed00b2f86d7798`, ejecución 48230504332. Corrección IMPLEMENTADA, pendiente de validar en el nuevo SHA. No se desactivan analizadores ni pruebas.

Se actualizan las dos regresiones del contador compartido para comprobar filas reales por página y el total de la organización, incluido el segundo bloque paginado. Products CI reportó 243 ejemplos y dos fallos por el texto anterior.
