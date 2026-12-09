# Homologación transversal — Delta POS

Base auditada: `b85cb3d3f1b8b180771c8eb892d89c3f1cccc355` (feature/fixes). Hallazgos HOM-001 a HOM-011, auditoría del 8 de diciembre de 2026.

**Marcado:** [x] = implementación en código para el alcance descrito; no equivale a cierre. Aceptación = pruebas focalizadas + CI + navegador responsive en el mismo SHA.

## Implementación
- [x] HOM-001: ampliar títulos de pestañas en clientes, proveedores y subdirectorios, inventario, trazabilidad, demo, finanzas e incidencias.
- [x] HOM-002: filtros avanzados por proveedor/moneda, encabezado/contador/Deltín, ordenación por columnas autorizadas y paginación compartida para facturas, pagos y notas de crédito.
- [x] HOM-003: conteos autorizado/filtrado y recuperación en cuentas por pagar; búsqueda literal y orden por fecha.
- [x] HOM-004: directorio de demo con ayuda, contador, limpieza, filtros de resultados y seguimiento, selectores y ordenación; preservar prioridad predeterminada.
- [x] HOM-005: posición de Deltín en Usuarios y Traducciones y nuevos encabezados de directorio.
- [x] HOM-006: directorio de incidencias con tabla adaptable, filtros, paginación, ordenación, recuperación, acciones y alcance propio/equipo.
- [x] HOM-007: lotes con búsqueda literal/serie, filtros de estado y fecha, paginación y orden FEFO predeterminado. Solo consulta.
- [x] HOM-008 (directorios que usan el parcial compartido): estilo base de Solicitudes de demo (64 px, tipografía y espaciado); conservar selectores históricos sin estilos duplicados.
- [ ] HOM-008 (pantallas secundarias con HTML propio): revisar y migrar donde corresponda.
- [ ] HOM-009: completar homologación de encabezados de todas las pantallas.
- [x] HOM-010 (directorios principales y traducciones/historial): una traducción compartida de mostrados/total en es/en/ko.
- [ ] HOM-010 (expedientes secundarios): revisar contadores y paginación de cada colección.
- [ ] HOM-011: completar expedientes secundarios de proveedores, contactos, usuarios eliminados e historial.
- [ ] Revisar exhaustivamente formularios, detalles, validaciones, confirmaciones, KPI, accesibilidad y cargas.
- [ ] Cierre de siete fallos previos de RSpec: se corrige el fixture de rol protegido en la regresión de desbloqueo usando un rol delegado. Los demás requieren reproducción.
- [ ] CI del SHA nuevo, pruebas locales, auditoría visual móvil/tablet/escritorio.

## Aceptación por módulo
| Módulo | Título | Directorio/filtros/orden/paginación/vacío | Formularios y UX | CI y navegador |
|---|---|---|---|---|
| Clientes, proveedores, inventario | Implementado | Patrón previo, revisión integral pendiente | Pendiente | Pendiente |
| Demo | Implementado | Implementado | Pendiente | Pendiente |
| Cuentas por pagar | Implementado | Implementado | Pendiente | Pendiente |
| Facturas, pagos, notas de crédito | Implementado | Implementado; responsive visual pendiente | Pendiente | Pendiente |
| Incidencias | Implementado | Implementado | Pendiente | Pendiente |
| Lotes | Implementado | Implementado | No hay alta desde este directorio | Pendiente |
| Usuarios, idiomas/traducciones | Patrón previo | Ajuste de posición de ayuda | Pendiente | Pendiente |
| Compras, catálogos, comercial, configuración | Patrón previo | Revalidación integral pendiente | Pendiente | Pendiente |
| Expedientes secundarios | Parcial | Pendiente | Pendiente | Pendiente |

No se deshabilitan pruebas ni se modifican permisos, contabilidad o FEFO operativo. La UI de filtros avanzados y paginación conserva alcance autorizado y preferencias de usuario.

## Correcciones de CI (base 8aa837a, run 48230504332)
- [x] Refactor de CatalogDesignHelper; registro de títulos extraído.
- [x] Refactor de IncidentsController (longitud y complejidad).
- [x] Separar búsqueda literal de AccountPayablesController.
- [x] Usar rango de fecha Rails en lotes.
- [x] Corregir URL de limpiar filtros financieros; validación de preferencias y prueba de regresión.
- [x] Actualizar dos pruebas de Productos al contador compartido y comprobar cantidades.
- [x] Actualizar prueba de Plantillas de correo al contador compartido.
- [ ] Confirmar RSpec completo y cobertura en el nuevo SHA.
- [ ] Contrastar los siete fallos históricos con el resultado completo del nuevo SHA.
- [ ] Confirmar todos los flujos de CI aprobados en el SHA de aceptación.

Los siete primeros puntos marcan implementación, no verificación. RuboCop del SHA base: 5 infracciones. Brakeman: 1 advertencia. Suites focalizadas: Productos 243/2 fallos, Plantillas 315/1 fallo. Categorías: únicamente fallo de RuboCop; modelos y navegador aprobados.

### Seguimiento de Categorías CI — run 48232553481

- [x] Corregir preparación y granularidad de `catalog_presentation_spec.rb` sin relajar HTTP 200 ni títulos en es/en/ko.
- [ ] Confirmar ejecución de las 48 combinaciones y el CI de Categorías en el nuevo SHA; causa raíz de HTTP 302 pendiente de confirmación.
- [x] RuboCop general (1292 archivos, 0 infracciones) y Brakeman (0 advertencias) en fad4d9b.
- [x] Productos (243 y 19 ejemplos, 0 fallos) y Plantillas (315 ejemplos, 0 fallos) en fad4d9b.
- [ ] RSpec general y SimpleCov del SHA de aceptación, incluyendo los siete fallos históricos.
