# Delta POS — Mensajes de error

Los mensajes deben explicar **qué ocurrió** y **qué puede hacerse a continuación**.
El texto se redacta para las personas, no para quienes implementan el sistema.

## Convenciones obligatorias

- Redactar mensajes breves, claros y neutrales; evitar culpar a quien utiliza el sistema.
- No utilizar «Oops», bromas, disculpas innecesarias ni «por favor» como muletilla.
- No mostrar nombres de servicios internos, endpoints, excepciones, consultas o códigos de error técnicos.
- Si un mensaje es solo un título, asegurar que el cuerpo o la ayuda cercana ofrece la solución.
- No repetir el mismo mensaje en flash y SweetAlert2; elegir un único canal.
- Un error de campo puede ser breve si la etiqueta y ayuda indican claramente el formato o requisito.
- Para campos vacíos, mostrar solo el error de obligatoriedad, no errores de longitud o formato adicionales.
- Un error de acceso debe describir la restricción y ofrecer una opción autorizada, sin revelar datos de otras cuentas.
- Para credenciales, mantener respuestas indistinguibles entre cuenta inexistente y contraseña incorrecta.
- En fallas temporales, indicar si se puede reintentar; nunca insinuar que una operación falló si todavía puede estar ejecutándose.
- Traducir los mismos significados en es, en y ko y validar accesibilidad (aria-describedby, aria-live y foco).

## Ejemplos de referencia

| Situación | Texto |
|---|---|
| Guardar | No se pudo guardar. Revisa los campos señalados e inténtalo nuevamente. |
| Conexión | No se pudo completar la operación por un problema de conexión. Comprueba la conexión e inténtalo nuevamente. |
| Correo | El correo no tiene el formato esperado. Usa uno como nombre@empresa.com. |
| Contraseñas | Las contraseñas no coinciden. Escribe la misma en ambos campos. |
| Registro no encontrado | No se encontró el registro. Regresa al listado y comprueba si sigue disponible. |
| Proceso prolongado | La operación sigue en curso. Comprueba el resultado antes de intentarlo nuevamente. |

## Verificación

Ejecutar `python script/audit_ux_messages.py` para obtener candidatos de revisión
y `python -m unittest discover -s script -p 'test_audit_ux_messages.py'` para probar las reglas.
El auditor de textos es orientativo: requiere revisión visual y funcional en contexto.
