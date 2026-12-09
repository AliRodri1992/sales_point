# Incidencias

## Alcance

Footer del dashboard, alta, lista personal, bandeja de organización para soporte y administradores, detalle, descarga de evidencia y seguimiento administrativo dentro de la organización activa. El formulario abre una pestaña independiente para preservar la operación de origen. El folio comparte una secuencia diaria entre organizaciones y usa la zona horaria global configurada en Rails.

## Integración con GitHub

Instalar la GitHub App en AliRodri1992/sales_point con permiso Issues de escritura. Configurar INCIDENT_GITHUB_APP_ID, INCIDENT_GITHUB_INSTALLATION_ID, INCIDENT_GITHUB_PRIVATE_KEY y DELTA_POS_URL en el entorno del worker y de Rails. Guardar la clave PEM en el gestor de secretos del despliegue. El worker usa tokens de instalación temporales. Los datos libres, referencias operativas y archivos permanecen en Delta POS.

Los reportes pendientes se pueden reencolar con `bin/rails incidents:sync`. Si un envío quedó en estado sending y el job agotó los reintentos, comprobar primero el folio en GitHub. El job busca el issue antes de enlazarlo. Restablecer a pending únicamente después de confirmar que GitHub no creó el issue.

## Estado

NO CERRADO. PENDIENTE verificar RSpec, navegador, despliegue y credenciales de la instalación.

### Estándar transversal de carga y asistencia — 2026-12-07

**IMPLEMENTADO EN CÓDIGO, NO CERRADO.** Aplicar el [estándar de calidad](../module-quality-standard.md) y la [guía de carga](../../skeleton-loading.md). El directorio utiliza una región de carga localizada para las consultas de lectura; conservar estados vacíos, historial, permisos y acciones de página completa. Cargador global para operaciones administrativas aplicables; ayuda contextual es/en/ko. Regresiones añadidas. Base de implementación y correcciones: `e88f45861d87b666262ffe988124fa423e7b3af0`. La ejecución previa de CI mostró infracciones RuboCop, advertencias Brakeman y regresiones de navegador; se publicaron correcciones, pendientes de confirmación en el nuevo SHA. No se certifica cobertura exhaustiva, ni auditoría visual móvil/escritorio, ni cierre de hallazgos.

### Seguimiento CI — 2026-12-08

Base: `8aa837a35c69be8dcdc1d24058ed00b2f86d7798`, ejecución 48230504332. Corrección IMPLEMENTADA, pendiente de validar en el nuevo SHA. No se desactivan analizadores ni pruebas.

Extracción de la consulta de listado a `Admin::IncidentListing` y separación de filtros de clasificación e impacto. Conserva el alcance personal/equipo, estados y paginación; resuelve las causas de ClassLength y AbcSize reportadas.
