# Registro de calidad — Clientes (Delta POS)

**Estado:** Aislamiento por empresa IMPLEMENTADO EN CÓDIGO, **SIN VALIDACIÓN CI DEL ÚLTIMO SHA**. **NO CERRADO** por conciliación histórica, regresiones y aceptación visual.  
**Ruta propietaria:** `/admin/clients` (index, new, create, show, edit, update, destroy).  
**Rama:** `feature/fixes`. **SHA de implementación actual:** `9ca9f7059040482f3556b3c9b9e7a75a4f55e4ba`; pruebas focalizadas anteriores en `f4af7f7`, no equivalentes a validación del aislamiento.  
**Fecha:** 2026-11-09 · **Revisión independiente:** PENDIENTE · **Responsable de aceptación:** por asignar.

## Enfoque y alcance

Se aplicaron los procedimientos de **AI Dev Suite**: `ui-ux-pro-max` (estructura, tokens de marca, accesibilidad y estados), `impeccable-audit` (jerarquía, formularios, navegación y respuesta), y `ponytail-engineering` (cambios acotados, pruebas y regresiones). Las bibliotecas CLI originales no se instalaron; se utilizaron sus procedimientos junto con el conector GitHub y GitHub Actions.

**Archivos del módulo:** `app/controllers/admin/clients_controller.rb`, `app/models/client.rb`, `app/services/client_filter.rb`, `app/policies/client_policy.rb`, `app/views/admin/clients/*`, `config/locales/clients.{es,en,ko}.yml`, `spec/models/client_spec.rb`, `spec/requests/admin/clients_spec.rb`, `spec/features/clients_browser_spec.rb` y `.github/workflows/clients-ci.yml`.

**Límite:** Clientes y relaciones directas de contrato con teléfonos (`Phone`), notas (`Note`) y `SatFiscalRegime`. Ventas, facturación, fidelización y demás módulos **no** fueron rediseñados ni auditados internamente. Los problemas ajenos del CI general se reportan como externos.

## Hallazgos permanentes

| ID | Prioridad | Clase | Evidencia, causa raíz y adecuación | Estado |
|---|---|---|---|---|
| CLIENTS-001 | **P1** | PROPIO / Seguridad | Antes, `clients` no tenía `organization_id` y el controlador usaba un catálogo global. Se añadió columna/FK, índices únicos por empresa, asociación del modelo, `ClientPolicy::Scope`, rutas filtradas por `current_organization` y asignación segura en nuevas altas. La migración solo atribuye registros históricos cuando teléfonos/notas coinciden en una sola organización. | **IMPLEMENTADO; PENDIENTE validar CI y conciliar propietarios ambiguos** |
| CLIENTS-002 | P2 | PROPIO / UI | `index.html.erb`, `_list.html.erb`, `_panel.html.erb`, `_show.html.erb`: diseño anterior con acentos azules y jerarquía débil; reemplazado por tarjeta, tablas, estados y acciones de identidad esmeralda Delta POS. | IMPLEMENTADO / RSpec focalizado PASÓ |
| CLIENTS-003 | P2 | PROPIO / UX | `ClientFilter` y listado tenían solo búsqueda y estado. Se incorporaron crédito, presencia de RFC y régimen fiscal, parámetros restringidos y escape de comodines SQL. | IMPLEMENTADO / RSpec focalizado PASÓ |
| CLIENTS-004 | P2 | PROPIO / UX | Paginación mostraba todas las páginas sin ventana, incluso para grandes cantidades. Reutilización de `pagination_links(..., window: 2)` y tamaño configurable. | IMPLEMENTADO / RSpec focalizado PASÓ |
| CLIENTS-005 | P2 | PROPIO / Formularios | `_form.html.erb`: campos sin secciones claras ni obligatoriedad visual. Ahora agrupados en General, Contacto, Fiscal y Comercial, con asteriscos de modelo, mensajes debajo de cada input y `novalidate` para que la validación de servidor sea la fuente de verdad. | IMPLEMENTADO / RSpec y Chrome PASARON |
| CLIENTS-006 | P2 | PROPIO / Persistencia | El campo `notes` se guarda en la tabla polimórfica. El nuevo `Client#organization` permite comprobar su organización en `Note` y `Phone` para escrituras nuevas. Los históricos contradictorios permanecen sin dueño para revisión. | IMPLEMENTADO EN CÓDIGO / pendiente revalidar después del cambio multiempresa |
| CLIENTS-007 | P2 | PROPIO / SAT | Permitir régimen SAT no vigente para nueva asociación fiscal era un riesgo. El modelo valida `SatFiscalRegime.current` al crear o cambiar de referencia; se conserva referencia histórica al editar otros campos. | IMPLEMENTADO / RSpec focalizado PASÓ |
| CLIENTS-008 | P2 | PROPIO / Errores | Colisiones de índice único antes mostraban error global; ahora se asocian a código o RFC según índice, con feedback bajo campo. | IMPLEMENTADO / RSpec focalizado PASÓ |
| CLIENTS-009 | P2 | PROPIO / Turbo | Baja lógica por Turbo no siempre actualizaba listado ni indicadores. Respuesta `destroy.turbo_stream.erb` actualiza tabla y métricas junto con notificación SweetAlert. | IMPLEMENTADO / pruebas HTTP focalizadas |
| CLIENTS-010 | P2 | PROPIO / Pruebas | Los requests de Clientes carecían de membresía de organización válida en el fixture (403 esperado incorrectamente como 200); corregidos contexto y pruebas de flujos. | IMPLEMENTADO / RSpec focalizado PASÓ |
| CLIENTS-011 | P2 | PROPIO / I18n | Nueva UX requiere textos en español, inglés y coreano. Se añadieron y pasó revisión general I18n/YAML del commit correspondiente. | IMPLEMENTADO / revisión semántica manual pendiente |
| CLIENTS-012 | P3 | PROPIO / Accesibilidad | Hay cobertura en Chrome móvil y escritorio, pero **no** se ha completado evaluación manual de zoom 200 %, lector de pantalla, reducción de movimiento y contraste. | PENDIENTE |

## Aislamiento y conciliación de datos históricos

Se publicaron las siguientes medidas sin recrear ni eliminar la base de datos:

1. Migración `20261110130200_scope_clients_to_organizations.rb`: añade propiedad opcional de cliente con FK, recupera únicamente propietarios sustentados por evidencias coincidentes en `phones.organization_id` y `notes.organization_id`. Los registros ambiguos o sin evidencia **conservan su ID y permanecen sin asignar**.
2. Unicidad de código/RFC por organización con índices parciales, manteniendo unicidad independiente para registros históricos sin propietario.
3. `ClientsController` consulta únicamente `current_organization.clients.not_deleted`, construye las altas bajo la organización autenticada y devuelve 404 para IDs ajenos. La empresa no se acepta desde los parámetros del formulario.
4. `ClientPolicy::Scope`, `Organization#clients` y `Client#organization` habilitan comprobaciones coherentes de pertenencia para teléfonos y notas.
5. Especificaciones nuevas: `spec/requests/admin/clients_tenant_spec.rb` cubre listado, lectura, edición, baja, alta con `organization_id` falsificado, homónimos fiscales entre organizaciones, cuarentena de huérfanos y referencias de notas/teléfonos.
6. Se incorporó `bin/rails clients:ownership_audit` (solo lectura): presenta totales de clientes asignados, pendientes, con evidencia contradictoria y sin evidencia; **no** imprime datos personales ni modifica registros.

**Riesgo operativo deliberado:** tras migrar, los clientes que permanezcan sin `organization_id` dejarán de aparecer en el directorio hasta reconciliar su propiedad. Esto evita una exposición entre empresas, pero requiere auditoría de los datos reales y resolución supervisada. No debe asignárseles la primera empresa ni inferirse su pertenencia mediante RFC o nombre.

**Pendiente para cerrar CLIENTS-001:** comprobar la migración en una base histórica representativa, verificar los totales con `clients:ownership_audit`, resolver los registros ambiguos de forma trazable, ejecutar regresiones de dos organizaciones y lograr CI y aceptación independiente. No se ha certificado ninguna ejecución en la base de datos del usuario.

## Evidencias de verificación

- **PASÓ ANTES DEL AISLAMIENTO:** [Clients CI #42645858299](https://github.com/AliRodri1992/sales_point/actions/runs/42645858299) y [Clients CI #42646678169](https://github.com/AliRodri1992/sales_point/actions/runs/42646678169): cobertura de interfaz/CRUD, hasta **51 ejemplos, 0 fallos**, sobre SHA anteriores.
- **PENDIENTE, NO VALIDADO:** la batería de aislamiento sobre `de717b8`, `7fefa61` y `9ca9f70`. La primera ejecución detectó sintaxis incorrecta en specs y ajustes de RuboCop; ambos fueron corregidos en commits posteriores. [Clients CI #42671903209](https://github.com/AliRodri1992/sales_point/actions/runs/42671903209) finalizó con *failure* pero **sin jobs accesibles** en GitHub API; el intento de relanzar trabajos fallidos devolvió 403 (no reintentable). No es evidencia de tests verdes ni permite atribuir una causa definitiva.
- **CI global:** sigue sin estar verde en el SHA final. El resultado de RuboCop para el commit anterior `7fefa61` encontró solo un espacio en blanco adicional en `ClientsListing`, corregido en `9ca9f70`, pero aún sin resultado verificable de nueva ejecución.
- **Pendiente:** validar migración en base nueva e histórica, RuboCop, RSpec y Chrome del SHA de aislamiento; auditoría manual de zoom al 200 %, lector de pantalla, contraste y foco; conteo real de huérfanos, conciliación y aceptación independiente.

## Dictamen

**Rediseño visual validado previamente; aislamiento por organización incorporado al código, pero aún NO certificado por CI y sin conciliación de datos históricos. Expediente NO CERRADO.** No fusionar a `development` mientras falte la evidencia de cierre.

[Estándar modular](../module-quality-standard.md) · [Índice](README.md).

## Homologación del hover de indicadores KPI — 2026-12-01

- **Alcance:** tarjetas KPI del módulo Clientes en su pantalla de catálogo/resumen; los textos y métricas conservan sus contratos originales.
- **Tratamiento:** reutiliza `delta-kpi-hover`, patrón de Idiomas, con `border-color: #34d399` y `background-color: #f7fefb` al hover/focus visible; conserva sus estados seleccionados y sus permisos/navegación existentes.
- **Accesibilidad y UI:** las tarjetas que antes no eran interactivas no se convierten en enlaces; respeta `prefers-reduced-motion`. Incluido en `spec/views/shared/delta_kpi_hover_spec.rb`.
- **Estado:** IMPLEMENTADO EN CÓDIGO; validación en CI y comprobación visual responsive pendientes del SHA definitivo.

## Homologación de controles del directorio y Deltín — 2026-12-02
Se reutiliza el contexto CSS de Promociones, filtros avanzados (crédito, RFC, régimen fiscal), chips removibles, selector de orden con SVG original, paginación compartida y panel Deltín en directorio, alta, edición y detalle. Se mantiene la navegación GET de filtros y se unifica la navegación de orden/página a nivel superior para conservar el estado de los filtros y URL. La baja Turbo de la último cliente del catálogo oculta filtros; permanece la recuperación cuando no hay coincidencias. Se conserva ClientFilter, permisos, aislamiento y tabla móvil desplazable, sin modificar KPI ni negocio. Se actualizan pruebas con fixtures explícitos y controles nuevos. Estado IMPLEMENTADO, NO CERRADO: CI y aceptación visual pendientes.

## Posición del helper de «Clientes registrados» — 2026-12-02

- **Hallazgo CLIENTS-011 · P3 · UX:** el helper `clients-help-directory` estaba a la derecha del encabezado del directorio, después del selector de ordenamiento, a diferencia de las demás pantallas de catálogo.
- **Corrección IMPLEMENTADA:** el helper se reubicó dentro de `.promotion-directory-title`, junto a `#clients-directory-title` y al contador. El selector `_directory_sort` continúa independiente y conserva el contrato de visibilidad en estados vacíos.
- No se cambió el partial `admin/shared/deltin_section_help`, sus traducciones ni su controlador JavaScript.
- **Regresión agregada:** prueba de request para verificar el parentesco del helper con el título, presencia única y estado sin coincidencias; escenario de navegador a 1440/390/320 px y apertura con Deltín. Pendiente verificar el resultado de CI y revisión visual en el SHA de aceptación.

### Homologación del encabezado y botón de filtros — 2026-12-07

Base `f1142e2ec4efa0653d06a3b38f0d5a86d35dfd1f`, rama `feature/fixes`. Se reutilizan la clave `admin.catalog_directory.search_filters_title` (es/en/ko), el parcial `admin/shared/advanced_filter_trigger` y los estilos de Productos. Se conservan campos y chips de crédito, RFC y régimen fiscal. Se añaden regresiones de petición. Inspección estática realizada; RSpec, RuboCop, CI y aceptación visual pendientes. Estado: IMPLEMENTADO, NO CERRADO.

## Reauditoría funcional, seguridad, UI/UX y código — 2026-12-08

**Base auditada:** `214b0113334bec3a48e3847410468489fd72f202`, rama `feature/fixes`. Alcance: index/new/create/show/edit/update/destroy y contratos de teléfonos, notas, SAT, Pundit, notificaciones y componentes de catálogo. Método: inspección estática de código, esquema, migración, locales, cuatro archivos RSpec y estados del CI. No hubo acceso operativo al navegador de Clientes ni a la base histórica; no se ejecutaron pruebas nuevas en esta sesión. Se registran hallazgos, sin cambios de comportamiento.

### Revalidación de folios históricos

- CLIENTS-001 (P1): aislamiento de registros principales y alta con organización autenticada presente en controlador, asociación e índices. No cerrar hasta ejecutar `clients:ownership_audit` sobre la base histórica, conciliar casos ambiguos y verificar la batería multiempresa. No se ha comprobado una fuga actual.
- CLIENTS-002/003/004: se mantienen estilos Delta Emerald, filtro literal escapado, ordenamiento por lista permitida con desempate por ID y paginación acotada. Pendiente revisión real de distribución, zoom y reflujo móvil.
- CLIENTS-005: REABIERTO PARCIALMENTE; el formulario conserva asteriscos de código/nombre y errores individuales, pero falta leyenda de obligatoriedad (_form.html.erb:135-141). Añadir leyenda compartida es/en/ko en alta/edición; verificar junto a los asteriscos, sin validación HTML5 sustitutiva.
- CLIENTS-006/007: persistencia de notas y validación de régimen nuevo/cambiado presentes. Se preserva el régimen histórico en edición; el listado de filtros requiere revisar CLIENTS-016.
- CLIENTS-008: REABIERTO; `ClientsController#render_duplicate_error` (líneas 121-125) busca `index_clients_on_rfc`, eliminado por la migración de propiedad. El índice activo es `idx_clients_org_rfc_active` (db/schema.rb, tabla clients). Una colisión concurrente de RFC queda asignada a código; los specs actuales simulan RecordNotUnique genérico y no distinguen ambos índices. Prueba: colisiones diferenciadas de código y RFC con respuesta 422 y error en el campo correcto.
- CLIENTS-009/010: se mantienen Turbo Stream para listado/KPI, visibilidad del último registro y fixtures con membresía. Revalidar casos de borrado filtrado y último registro.
- CLIENTS-011: traducciones es/en/ko presentes; revisión semántica y ejecución de I18n pendientes. El expediente histórico reutilizó por error CLIENTS-011 para la ubicación del helper del directorio (2026-12-02); se conservan ambos antecedentes, diferenciados como CLIENTS-011 (I18n) y CLIENTS-011 (UX), sin reutilizar el número en nuevos hallazgos. El helper se encuentra junto al título y contador en _list.html.erb:4-7.
- CLIENTS-012: pendiente aceptación visual/accesibilidad manual, no se cierra mediante inspección.

### Hallazgos nuevos

| ID | Prioridad | Evidencia / causa / escenario de aceptación | Estado |
|---|---|---|---|
| CLIENTS-013 | P2 | Teléfono opcional existente no se puede limpiar desde edición: _primary_mobile_field.html.erb:3-14 envía id y número, no control de baja; Client:9-11 solo rechaza campos vacíos de teléfonos nuevos; Phone:22 exige número. Borrar el número de un cliente con teléfono guardado genera error en vez de retirar el contacto. Añadir acción explícita de quitar, conservando validaciones y organización; probar alta sin teléfono, edición, baja del teléfono y cambio de número. | Confirmado por código, abierto; responsable Clientes/contrato Phone |
| CLIENTS-014 | P2 | Límite de crédito sin máximo: Client:37 admite cualquier número no negativo; db/schema.rb limita decimal(12,2), _form.html.erb:119-123 solo min/step. Enviar 10000000000 puede provocar desbordamiento en persistencia en vez de error de campo. Alinear máximo 9999999999.99 y precisión a dos decimales, definir tratamiento de exceso de decimales; probar frontera válida, exceso, negativos y texto inválido en create/update. | Incompatibilidad confirmada por código; respuesta HTTP por reproducir, abierto |
| CLIENTS-015 | P2 | Navegación con permisos granulares: _panel.html.erb:17-20 enlaza incondicionalmente a admin_clients_path aunque CatalogNavigation permite crear/editar sin index; el botón Cancelar sí usa catalog_back_path. Usuario autorizado para alta/edición sin listado recibe 403 al pulsar Volver. Usar destino autorizado y etiqueta coherente; probar roles con create/update sin index, y administrador. | Confirmado por código, abierto |
| CLIENTS-016 | P2 | Filtro fiscal incompleto para clientes históricos: ClientsController:99-103 carga solo SatFiscalRegime.current en index; _filters.html.erb:52-56 ofrece esa colección, aunque Client:51-58 conserva referencias históricas al editar otros campos. No se puede seleccionar un régimen vencido desde el listado pese a existir clientes con esa referencia. Separar opciones de filtro (regímenes referenciados por clientes autorizados, más vigentes según decisión UX) de opciones de alta/edición; probar filtro y chip de régimen vencido. | Confirmado por código, abierto |
| CLIENTS-017 | P2 | Accesibilidad del teléfono: _primary_mobile_field.html.erb:8-14 muestra mensaje debajo del campo pero no transmite aria-invalid ni aria-describedby; international_phone_controller.js lee aria-invalid inicial para conservar error servidor. Añadir relación de error al input, estado inicial y país guardado como dato del control; comprobar teclado y persistencia de error en 422 con teléfono inválido. | Ausencia de atributos confirmada por código; comportamiento en Chrome pendiente, abierto |

### Riesgos por verificar (no defectos reproducidos)

- Datos históricos de teléfonos/notas: la escritura valida pertenencia, pero las lecturas de asociaciones y ClientFilter:40-44 no incluyen comparación explícita de organization_id del hijo. Verificar integridad real de hijos históricos frente a propietario del cliente, sin exponer datos ni reasignar automáticamente. Vinculado a CLIENTS-001/006.
- Moneda del crédito: _show.html.erb:83-84 usa number_to_currency sin moneda explícita. Definir si el límite corresponde a moneda base de la empresa; comprobar que cambio de idioma no cambie su significado monetario. No modificar modelo financiero sin decisión de negocio.
- Alta/edición/detalle a 320/390/768/1440 px, contraste, teclado, foco, lectores de pantalla, zoom 200 %, acciones y estados de carga. El spec de navegador solo comprueba algunos estados del catálogo a 1440/390/320 y alta; no sustituye aceptación visual.
- Verificar respuesta ante params anidados malformados, doble envío concurrente, notificación fallida después del guardado y estado del filtro al regresar desde detalle. No se califican como defectos confirmados.

### Evidencia de CI y decisión

CI general de la base, run 48235544510: I18n/YAML, seguridad, RuboCop y migraciones/semillas concluyeron correctamente al consultar; RSpec seguía en progreso. El workflow Clients CI se activa al publicar este expediente. No se atribuye a la nueva revisión un resultado anterior ni se declara cobertura porcentual. Priorizar conciliación CLIENTS-001 y corregir CLIENTS-008, 014, 013, 015, 016, 005, 017; reejecutar `spec/models/client_spec.rb`, `spec/requests/admin/clients_spec.rb`, `spec/requests/admin/clients_tenant_spec.rb`, `spec/features/clients_browser_spec.rb`, controles globales y aceptación visual. **Auditoría estática realizada; módulo NO CERRADO.**

## Adecuaciones de la reauditoría — 2026-12-08

Base: `b0321dd62f63ed9b219911dbb69f634dca678505`. Se conservan los folios de la auditoría anterior.

| Hallazgo | Adecuación | Estado |
|---|---|---|
| CLIENTS-005 | Leyenda inferior traducida; distribución de identidad, fiscal y comercial adaptada sin retirar campos. | IMPLEMENTADO |
| CLIENTS-008 | Resolución de restricción PostgreSQL para código/RFC, con los índices actuales por organización. No se disfraza una restricción ajena como duplicado de código. | IMPLEMENTADO |
| CLIENTS-013 | Opción explícita de retirar el teléfono al guardar mediante el contrato existente de atributos anidados y baja del teléfono. El cliente permanece registrado. | IMPLEMENTADO |
| CLIENTS-014 | Máximo 9999999999.99 y validación del valor antes del cast para rechazar fracciones de centavo; máximo/step en formulario. | IMPLEMENTADO |
| CLIENTS-015 | Volver respeta la política index y utiliza el dashboard si el usuario no tiene acceso al listado; etiqueta acorde al destino. | IMPLEMENTADO |
| CLIENTS-016 | Filtro incluye regímenes vigentes y referencias históricas de clientes de la organización; se identifican históricos. Alta/edición mantiene validación de nuevas referencias. | IMPLEMENTADO |
| CLIENTS-017 | Campo telefónico conserva país, estado aria-invalid y enlace al error bajo el campo. | IMPLEMENTADO |
| CLIENTS-001/006 | Lecturas y búsqueda excluyen hijos con organización incompatible, no se reasignan datos; se bloquea reemplazar una nota histórica contradictoria o insertar un nuevo teléfono sobre un conflicto histórico. El comando de auditoría añade conteos agregados de inconsistencias. | IMPLEMENTADO EN CÓDIGO; CONCILIACIÓN Y VERIFICACIÓN PENDIENTES |

El crédito se presenta mediante el contrato monetario compartido de Productos: moneda base de la organización, con el fallback MXN ya utilizado por el sistema si no hay configuración; no se cambia el almacenamiento ni se convierte el importe. Se conserva precisión de dos decimales para la columna existente. El formulario utiliza una etiqueta con código de moneda. No se modifica el contrato de permisos ni se asignan propietarios históricos automáticamente.

Regresiones añadidas a los cuatro archivos RSpec propios: frontera monetaria, exceso y precisión, respuesta 422, restricción RFC, régimen histórico, leyenda, navegación con permisos limitados, error telefónico accesible, retiro del teléfono, aislamiento de hijos históricos y anchos 320/390/768/1440. El campo compartido de móvil conserva su comportamiento en consumidores que no optan por la retirada, con mejora aditiva de accesibilidad. Inspección de código y comprobación de longitud de líneas nuevas Ruby realizadas; no se ejecutó RSpec, RuboCop, Rails ni navegador en esta sesión. Pendiente verificar el SHA publicado en CI, ejecutar `bin/rails clients:ownership_audit` sobre una base histórica representativa y resolver conflictos con el responsable de datos; pruebas de concurrencia/notificación, retorno con filtros, zoom 200 %, contraste y lector de pantalla siguen siendo escenarios de aceptación por ejecutar. No cerrar sin evidencia. **IMPLEMENTADO, NO CERRADO.**
