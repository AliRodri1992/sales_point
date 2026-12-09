# Auditoría de mantenimiento: specs y traducciones

Fecha: 2026-12-08. Rama: `feature/fixes`. SHA base: `4ffb07b7a69c9f0e460abe43ad37916fdb8f7448`.

## Inventario y evidencias

- Árbol completo remoto: 3,133 archivos; 568 specs `*_spec.rb`; 360 archivos YAML de locales.
- Comparación de SHA de todos los specs: no hay archivos idénticos ni vacíos. La ausencia de un archivo de aplicación con nombre equivalente no prueba que un spec esté obsoleto. Se comprobaron rutas activas del dashboard público y el selector de idiomas, entre otros casos. Se mantienen los specs y las pruebas de seguridad, migraciones, permisos, servicios e I18n.
- Comparación estática de 20 archivos españoles seleccionados y revisión de los seis archivos general/específico de Usuarios: 73 valores idénticos por cada locale es/en/ko. Se retiran 219 definiciones redundantes (258 líneas contando cabeceras) de `es.yml`, `en.yml` y `ko.yml`. Se conservan las definiciones canónicas en `users.*.yml` y las traducciones únicas de temas.
- El catálogo efectivo de las claves comparadas conserva sus valores. No se retiran claves efectivas ni datos de PostgreSQL. Se añade una regresión de separación de fuentes.
- El CI de la base había confirmado el trabajo de I18n, RuboCop, seguridad y migraciones/semillas; el trabajo de RSpec aún estaba en ejecución al consultarlo. Esa evidencia no certifica el commit nuevo.

## Reproducción del inventario de todo el código

Desde la raíz del repositorio:

```bash
python -m unittest discover -s test -p 'audit_unused_assets_test.py'
python -m script.audit_unused_assets
```

El script recorre los archivos versionados, los specs y los YAML, y deja `tmp/unused-assets-audit.json`. El CI publica ese informe como artefacto `unused-assets-audit`. Distingue copias idénticas, conflictos, specs sin ejemplos reconocibles y candidatos a claves administrativas sin evidencia textual. No modifica archivos. Las referencias dinámicas, scopes relativos, convenciones de Rails, valores de base de datos, gemas y shared examples requieren revisión adicional antes de eliminar una clave o una prueba. Los candidatos no son hallazgos confirmados.

## Estado

Limpieza de Usuarios: IMPLEMENTADA. Inventario estático global de metadatos: REALIZADO. Pruebas del generador: dos casos sobre fixtures aislados en el entorno de trabajo, correctos. El entorno no dispone de checkout Rails, Docker ni acceso Git directo; la ejecución completa del generador con todo el código, I18n/RSpec/RuboCop en el SHA final y la revisión de candidatos restantes quedan pendientes de evidencia de CI. Auditoría global NO CERRADA.
