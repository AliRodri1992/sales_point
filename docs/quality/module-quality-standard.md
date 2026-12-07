# Estándar de calidad modular — Delta POS

**Aplicación:** todos los módulos actuales y futuros de Delta POS. **Versión:** 1.0.
**Responsable del cierre:** quien implementa la adecuación; una revisión independiente verifica las evidencias antes de declarar el módulo cerrado.
**Documentos:** [plantilla de auditoría](module-audit-template.md) · [primer registro: Sucursales](modules/branches.md).

## 1. Principio de alcance

- Una auditoría de módulo se define por sus rutas, pantallas y acciones **propias**, no por todas las asociaciones de su modelo.
- Se revisan sus vistas, componentes usados, formularios, controladores, permisos, modelos y servicios que implementan directamente esas acciones, mensajes y traducciones `es/en/ko`, más sus pruebas.
- Los módulos vecinos se evalúan **solo mediante contratos de integración observables desde el módulo auditado**: respuesta, autorización, restricción y retroalimentación de la acción propia.
- Un defecto interno identificado en otro módulo se registra como `EXTERNO`, con propietario y seguimiento independiente. **No se contabiliza como hallazgo interno** ni autoriza refactorizar indiscriminadamente el vecino.
- Solo se cambia código externo cuando la corrección del contrato lo exige y se deja explícita la justificación, el alcance y la prueba de integración.
- Antes de comenzar, consultar el registro existente. **No reiniciar hallazgos ni llamar «nuevo» a uno ya documentado**.

## 2. Flujo obligatorio para cada auditoría o adecuación

1. **Delimitar:** rutas y acciones incluidas/excluidas, dependencias en frontera, usuarios/roles, SHA inicial, pantallas y escenarios de uso.
2. **Inventariar:** rutas → controladores → permisos/modelos/servicios propios → vistas/JS/CSS → traducciones → specs. Verificar que las acciones y errores de cada pantalla estén representados.
3. **Auditar:** funcionalidad (altas, lecturas, cambios, borrado, errores, concurrencia), servidor/autorización/aislamiento, experiencia visual (desktop/móvil), accesibilidad, i18n y rendimiento cuando aplique.
4. **Registrar:** cada hallazgo recibe ID permanente, prioridad, evidencia reproducible (archivo/línea, paso, resultado esperado/observado), causa raíz, responsable y prueba de regresión requerida. Separar `confirmado` de `hipótesis por verificar`.
5. **Corregir:** atacar la causa raíz, preservar contratos, actualizar las pruebas que correspondan y mantener el cambio limitado al módulo. Antes de tocar un módulo vecino, documentar por qué es indispensable.
6. **Verificar:** comprobar sintaxis, tests focalizados, casos negativos, regresiones de interfaces y contratos, RuboCop, traducciones y CI global. Para UI, probar con navegador real cuando haya acceso.
7. **Reauditar:** verificar **los mismos hallazgos originales** más efectos secundarios, en el SHA publicado. Registrar cualquier falla nueva con su relación a los cambios previos.
8. **Cerrar o bloquear:** concluir únicamente cuando se cumplan los criterios de aceptación del punto 5. Si falta una herramienta o evidencia, dejar `pendiente de verificación`; nunca certificar resultados por inspección estática.

## 3. Matriz mínima de revisión por pantalla

| Dimensión | Comprobación |
|---|---|
| Estado y navegación | Carga, vacío, error de red/401/403/404/422, éxito, reintento, atrás/adelante, paginación y filtros cuando existan |
| Estados del directorio | Aplicar el contrato compartido: vacío inicial sin filtros, ordenación ni paginación; cero coincidencias conserva filtros y limpieza, sin ordenación ni paginación; con resultados muestra controles disponibles. |
| Formularios | Reglas **del modelo/servidor**, campos obligatorios con asterisco rojo, mensajes individuales debajo del campo con formato «nombreCampo mensajeValidación», sin `required` HTML5 como sustituto y sin resumen duplicado de errores |
| Acceso e integridad | Autenticación, Pundit, aislamiento por organización, cambios concurrentes, estados prohibidos, soft delete y auditoría si aplican |
| Componentes | Identidad visual Delta POS, dropdowns propios sin radios internos, consistencia en botones, tooltips y confirmaciones SweetAlert2 según uso actual |
| Accesibilidad | Etiquetas, `aria-invalid` / `aria-describedby`, teclado/foco visible, lectores de pantalla, zoom 200 %, contraste y `prefers-reduced-motion` |
| Adaptabilidad e i18n | Anchuras móviles y escritorio, textos largos, locales `es`/`en`/`ko` y formatos correctos |
| Calidad y rendimiento | N+1, consultas, fallos de JavaScript, acciones repetidas/idempotencia, specs del módulo y límites de integración |

### Contrato obligatorio de directorios

Usar `CatalogDirectoryState` con el conteo de la relación autorizada antes de filtros y el conteo filtrado. No deducir el estado a partir de parámetros URL ni del tamaño de una página. Renderizar filtros con `catalog_filters_visible?`, ordenamiento y paginación con `catalog_results_visible?`, y estados vacíos con `admin/shared/catalog_directory_empty`, pasando mensajes y SVG del módulo, rutas autorizadas y etiquetas traducidas. Conservar el helper Deltín fuera del bloque condicionado por resultados. En formularios GET Turbo, usar `catalog_filter_button` (o su atributo equivalente `data-turbo-submits-with` cuando exista marcado nativo), con la traducción `admin.catalog_directory.filtering`. Las actualizaciones Turbo Stream que agreguen o eliminen el primer/último registro deben reevaluar la visibilidad usando el mismo contrato. Las consultas sin coincidencias son respuestas exitosas, no errores SweetAlert2. Todo directorio nuevo debe incluir regresiones de los tres estados, incluyendo aislamiento y conservación de filtros. No introducir acciones de alta si la política no las autoriza.

No marcar como verificado ningún escenario que no se haya ejecutado realmente.

### Acciones de directorio

El encabezado de columna «Acciones» debe utilizar `delta-table-actions-heading` y permanecer centrado en todos los módulos. Los grupos de iconos por fila también se centran horizontalmente en la celda, incluso si existen distintos permisos, cantidades de acciones o varias líneas. En tarjetas móviles, centrar el grupo dentro de su espacio disponible. No introducir utilidades o reglas locales que vuelvan a alinear las acciones a la derecha. Los controles individuales de acciones por registro, incluidos disparadores de menús en expedientes secundarios, también usan `delta-table-action` sin depender de un contenedor particular. En tarjetas sin columna de acciones, mantener el contexto y centrar los grupos dedicados; las acciones de navegación, formularios y menús mantienen sus semánticas. Las acciones por registro utilizan `catalog-list-row-actions delta-table-actions` y controles `catalog-list-icon-button delta-table-action`. La fuente visual es `components/table_actions.css`, derivada de Promociones: 44 × 44 px, SVG de 16 px, borde neutro, separación de 6 px, foco visible y hover semántico. Las operaciones destructivas usan `delta-table-action--danger`. Mantener etiquetas accesibles y tooltips traducidos; no introducir tamaños, colores ni estilos de botones propios del módulo. Conservar políticas, métodos HTTP, confirmaciones y destinos Turbo. Las opciones de menús complejos y botones de formulario mantienen sus textos y semántica.

## 4. Registro único y clasificación

Cada módulo dispone de `docs/quality/modules/<slug>.md`, creado a partir de la [plantilla](module-audit-template.md).
Mantener **un único registro por módulo**; usar enlaces a issues/PR si aportan seguimiento, pero no duplicar la fuente de verdad.

- **P0 Bloqueante:** riesgo crítico, ruptura de CI o del flujo esencial, exposición de datos, bloqueo global.
- **P1 Alto:** error funcional, autorización/aislamiento, pérdida o corrupción de datos, imposibilidad de completar una acción esencial.
- **P2 Medio:** degradación significativa de UX, accesibilidad, validaciones, rendimiento o errores recuperables.
- **P3 Pulido:** mejora estética o comodidad sin fallo de negocio.

Cada hallazgo distingue `confirmado por código`, `reproducido en pruebas/navegador` o `hipótesis`; incluye estado `abierto / en corrección / implementado sin verificar / verificado / cerrado / aceptado con riesgo`, responsable, test y SHA. Nunca cerrar un hallazgo solo por un commit.

## 5. Puertas de aceptación: implementado ≠ verificado ≠ cerrado

1. **Implementado:** cambio presente en GitHub, con commits y pruebas de regresión añadidas cuando corresponda; no supone que se ejecutaron.
2. **Verificado:** tests focalizados y escenarios manuales de las pantallas afectadas **realmente pasaron**, y la evidencia se vincula al **mismo SHA**.
3. **Cerrado:** sin P0/P1 abiertos, P2 resueltos o aceptados formalmente con justificación y propietario, pruebas funcionales y accesibilidad verificadas, **CI completo verde para el SHA de aceptación** y revisión final del registro.
4. Si el navegador, Docker o GitHub Actions no están disponibles, el módulo queda `implementado, pendiente de verificación` o `bloqueado`. No se usará «finalizado al 100 %».
5. **No fusionar** ramas a integración con checks requeridos fallidos o pendientes. Para hacer vinculante la puerta de CI, configurar protección de rama/rulesets con checks requeridos; un checklist por sí solo **no bloquea** un merge.

Verificar para el SHA final: **RSpec**, **RuboCop**, **Security scans**, **Rails I18n and YAML audit** y demás jobs requeridos por `.github/workflows/ci.yml` (incluidas migraciones limpias donde apliquen). Mantener los controles actuales; no introducir bypass de CI.

## 6. Evidencias y comandos

Registrar el comando, fecha, SHA, resultado, enlace/log y si la ejecución fue local o en GitHub Actions.
Para pruebas aisladas del repositorio:
- Focalizadas: `bash bin/overcommit-rspec spec/requests/admin/<modulo>_spec.rb` (sustituir por specs reales y añadir otras rutas aplicables).
- Suite completa: `bash bin/overcommit-rspec`.
- RuboCop: `docker compose -f docker-compose.dev.yml exec web bundle exec rubocop`.
- Seguridad: `docker compose -f docker-compose.dev.yml exec web bundle exec brakeman --no-pager`.
- CI y traducciones: consultar el job correspondiente en GitHub Actions para el **SHA** exacto.

Para UI, adjuntar evidencia de flujos reales y anchuras móvil/escritorio, errores por campo, foco y teclado. No inventar capturas ni resultados. Si un comando no pudo ejecutarse, anotar `NO EJECUTADO` y motivo.

## 7. Transferencias entre módulos y reapertura

- Contrato roto desde el módulo actual: registrar como **integración** y probar el límite. Error interno del vecino: abrir seguimiento **externo** con dueño, sin expandir su auditoría.
- Una prueba global fallida por código externo bloquea el **cierre técnico**, pero **no cambia la propiedad del hallazgo**.
- Reabrir cuando cambie el contrato, se rompa una prueba, CI dé rojo o una reproducción contradiga la evidencia. Conservar el ID y el historial, sin borrar registros anteriores.
- Durante el desarrollo de un módulo futuro (Onboarding, Terminales, Inventario, Compras), auditar su interior en **su propio registro** y reutilizar los contratos ya registrados sin duplicarlos.

## 8. Inventario de módulos y ampliación futura

El [índice de calidad de todos los módulos](modules/README.md) contiene **31 expedientes iniciales**, incluidos los ámbitos compartidos o embebidos, y [el registro de Sucursales](modules/branches.md). La pertenencia y el estado documental se declaran en `config/module_quality_registry.json`; una entrada no implica auditoría ni aprobación.

- Al introducir una nueva ruta o módulo: decidir su **propietario funcional**, crear `docs/quality/modules/<slug>.md` con la plantilla, incluirlo en el índice y manifest, y declarar el dueño de los recursos administrativos superiores.
- CI comprueba automáticamente presencia e indexación de los expedientes y correspondencia de recursos administrativos mediante `ruby script/audit_module_quality.rb`. El control documental **no reemplaza** RSpec, seguridad, revisiones visuales ni la aprobación de cierre.
- Terminales se registra como ámbito **embebido** en Sucursales hasta que tenga rutas propias; Inventario es un módulo aparte aunque su ruta esté anidada. Los controles cruzados no transfieren propiedad de sus defectos.
- Los registros inicialmente abiertos para Usuarios, Onboarding, Plantillas y otros módulos **no importan ni certifican** auditorías históricas. Cuando se retomen, consolidar hallazgos y evidencias existentes con los IDs del expediente, y evitar duplicados.

Este estándar complementa `AGENTS.md`, el [checklist de Pull Request](../../.github/PULL_REQUEST_TEMPLATE.md) y el CI existente. No sustituye la configuración de protección de rama o rulesets, que debe exigir checks satisfactorios para permitir fusiones.

## 9. Estándar visual permanente — diseño web moderno y elegante

**Vigencia:** a partir del 2026-11-08, obligatorio para **todas las adecuaciones de diseño web** de Delta POS, tanto módulos actuales como nuevos. Los cambios no pueden limitarse a que la pantalla «funcione»: deben alcanzar calidad visual y de interacción de software empresarial moderno.

- **Carácter visual:** moderno, elegante, sobrio, profesional, preciso, confiable y coherente con la marca Delta POS; diseño de producto real, no colección de plantillas genéricas. Conservar tokens, tipografía, iconografía SVG propia y componentes compartidos, y no introducir Heroicons ni estilos inconsistentes.
- **Jerarquía:** un objetivo principal claro por pantalla, títulos escaneables, composición equilibrada, retícula y espaciado sistemáticos, alineación rigurosa y ancho de lectura cómodo. Evitar saturación de cards, adornos, degradados, bordes, etiquetas y sombras. Cada elemento decorativo debe aportar orientación o comunicación.
- **Componentes:** dropdowns con identidad visual sin radio buttons internos, CTAs y estados activos coherentes, menús, modales, tooltips y notificaciones bien resueltos; prevenir saltos de layout al validar y conservar el foco. Cargas con skeleton relacionado con la estructura real cuando sea pertinente.
- **Estados de uso:** diseñar explícitamente normal, hover, foco, seleccionado, pendiente, guardando, éxito, error, vacío, deshabilitado, conflicto, carga y recuperación. Distinguir cambios sin guardar del valor persistido; no comunicar éxito si nada cambió cuando ello pueda confundir.
- **Accesibilidad medible:** contraste WCAG AA mínimo de 4.5:1 para texto normal y 3:1 para texto grande/componentes gráficos relevantes; navegación completamente operable por teclado, etiquetas y errores asociados al campo, foco visible, lectores de pantalla y reducción de movimiento.
- **Responsive y localización:** probar 320, 390, 768 y 1440 px, zoom 200 %, textos largos y traducciones es/en/ko, sin scroll horizontal involuntario, controles cortados ni ventanas desbordadas.
- **Movimiento:** microinteracciones discretas y útiles, sin transiciones innecesarias; respetar `prefers-reduced-motion`. Priorizar rendimiento, estabilidad visual y tiempos de respuesta perceptibles.
- **Puerta visual real:** inspeccionar el resultado renderizado antes/después, incluyendo móvil, escritorio, teclado y estados de validación; adjuntar capturas cuando haya acceso. La lectura del ERB/CSS no acredita por sí sola estética, contraste renderizado ni WCAG completo. Registrar **NO PROBADO** cuando falte acceso al navegador.

El criterio de diseño no sustituye ninguna puerta de seguridad o funcionalidad. Para un cambio visual, además de los tests, verificar coherencia con la biblioteca de componentes existente; documentar el motivo de cualquier excepción.

## Anexo: matriz de preservación para rediseños
Antes de modificar una pantalla, documentar en el expediente del módulo:

| Dimensión | Antes | Después | Evidencia |
|---|---|---|---|
| Campos, tipos y catálogos | Inventario de vistas, modelo y origen real | Sin pérdidas no autorizadas | Vistas/modelo/base de datos |
| Acciones y permisos | Acciones por rol y estado | Contratos conservados | Policies y requests |
| Validaciones y mensajes | Reglas de servidor y cliente | Equivalentes o cambios justificados | Specs y traducciones |
| Navegación, filtros y paginación | Parámetros y estados persistidos | Comportamiento conservado | Specs de sistema |
| UI y accesibilidad | Ayudas, modales, foco y responsive | Estados y teclado comprobados | Capturas y ejecución real |

No copiar reglas de negocio entre módulos por similitud visual. Los catálogos (incluidas monedas) deben proceder de la fuente real configurada. Un inventario estático no acredita una prueba de navegador.

### Filtros de moneda
Los filtros de moneda existentes o nuevos deben usar CurrencyFilterOptions con la relación autorizada sin filtros del directorio (columna currency_id o currency). Mostrar monedas activas del catálogo y las referencias históricas del ámbito, sin ofrecer inactivas o eliminadas sin referencias. Mostrar código, nombre y símbolo del catálogo en SVG decorativo accesible; conservar el valor original del filtro (ID/código). Los conteos, cuando se muestran, se calculan por moneda sobre ese ámbito y no se mezclan organizaciones. No reutilizar esta regla para habilitar monedas inactivas en formularios de alta.

### Tooltips compartidos en acciones — 2026-12-02

- El texto de las acciones por registro se presenta ahora mediante una sola capa de tooltip `delta-action-tooltip` para controles `delta-table-action`, `catalog-list-icon-button` y acciones con `data-tooltip` en el contenido principal.
- Prioridad de texto: traducción `data-tooltip`, `title` o nombre accesible `aria-label` (sin agregar el nombre del registro cuando está delimitado con dos puntos); no se infiere el significado a partir de un icono.
- Activación por hover/foco, lectura a través de `aria-describedby`, cierre por Escape/pérdida de foco/desplazamiento/Turbo y superposición fija para no recortarse en tablas y tarjetas móviles. Mantiene las políticas, métodos, confirmaciones y destinos de cada acción.
- **Exclusión explícita:** rutas y contenedores de Roles y permisos no muestran tooltips nuevos; sus componentes no se modifican. Prueba de navegador añadida en `spec/features/table_actions_consistency_browser_spec.rb`.
- **Estado:** implementado en el código compartido, pendiente de confirmación de CI y comprobación visual en navegador para el SHA publicado.

### Carga y asistencia contextual transversal — 2026-12-07

- Turbo Drive para navegación completa; Turbo Frames para directorios y regiones de lectura con actualización parcial; Turbo Streams para flujos existentes que necesiten actualizaciones específicas. Usar Stimulus para interacciones locales y solicitudes especiales. No convertir mutaciones, descargas ni modales existentes en peticiones de catálogo.
- Reutilizar `admin/shared/async_loading_frame`, `Ui::SkeletonComponent` y el controlador `skeleton-loading`. Mostrar un skeleton solo mientras exista una solicitud real sin contenido aprovechable; preservar resultados previos, ofrecer recuperación de error y mantener historial, permisos, foco, estados vacíos y accesibilidad. No añadir demoras artificiales. Las páginas síncronas no necesitan skeletons.
- Cargador global Deltín para navegación y operaciones administrativas de página completa; no superponerlo a actualizaciones parciales, descargas ni interacciones sin red. Limpiar indicadores al finalizar o fallar. Los flujos fetch explícitos deben emitir inicio/fin. Mantener SweetAlert2 donde corresponda.
- Ayuda Deltín reutilizada por sección funcional, con propósito, uso y ejemplo específicos, SVG oficial y locales es/en/ko. Mantener Delta Emerald, movimiento reducido, teclado y responsive.
- Verificación obligatoria: petición con Turbo-Frame correcto, persistencia de filtros, historial, errores, separación de cargadores, permisos y mutaciones, 320/390/768/1440 px, RSpec, pruebas JavaScript, RuboCop, I18n y seguridad. Los resultados se registran por SHA; una implementación publicada no equivale a certificación ni cierre de hallazgos. Referencia: [Skeleton Loading](../skeleton-loading.md).

### Seguimiento de regresiones de fase 6

La ejecución [47846046660](https://github.com/AliRodri1992/sales_point/actions/runs/47846046660), SHA `36bba78d7daea1d3d6f815852e5dee8349e1e0b4`, aprobó RuboCop (1287 archivos, 0 infracciones), Brakeman, auditoría de dependencias, I18n, migraciones, semillas repetibles y pruebas JS de carga; RSpec general reportó 5646 ejemplos y 51 fallos (cobertura líneas 98.46%, ramas 93.14%). Idiomas y Comercial aprobaron sus suites específicas; Productos reportó ocho fallos incluidos en los 51 generales. Los commits `f612ff3b0d964c363a7a9d71b4f59e42fe89b692` y `bcd91759a4d148ba9667db5569e75f0ac27808de` ajustan fixtures, regresiones de permisos y aislamiento, estados vacíos, SVG, selectores accesibles, breadcrumbs, traducciones granulares de impuestos y confirmación de incidencias. Se conserva la política de autorización; no se deshabilitan pruebas ni controles. La revisión posterior ajusta el alcance explícito de roles administrativos, prueba la confirmación JSON y corrige lint detectado en dichos cambios. **IMPLEMENTADO, NO CERRADO.** Falta validar la nueva revisión mediante CI y auditoría visual responsive independiente.
