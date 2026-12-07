# Compras, recepción y trazabilidad — Delta POS (fase 5)

El módulo reside bajo `/admin`. Requiere una organización activa y una membresía activa. Las autorizaciones individuales son administradas por Pundit (`purchases.view`, `purchases.create`, `purchases.approve`, `purchases.receive`, `purchases.returns`).

## Flujo operativo

1. **Solicitud de compra:** `PurchaseRequest` con sus `PurchaseRequestItem` por sucursal. Borrador → enviada → aprobada o rechazada. Se impide aprobar la solicitud propia.
2. **Cotización:** `PurchaseQuotation` con precios, moneda, presentación y fecha de validez. La cotización aceptada permite prellenar una orden conservando los precios negociados.
3. **Orden:** `PurchaseOrder` y `PurchaseOrderItem`. Borrador → pendiente de aprobación → aprobada → enviada (`ordered`). Se registran decisiones en `PurchaseApproval`; las órdenes con recepciones no pueden cancelarse.
4. **Recepción:** `GoodsReceipt` y `GoodsReceiptItem`. Cada entrega puede ser total o parcial; registra cantidades entregadas, aceptadas, dañadas y no clasificadas. La cantidad aceptada ingresa a `Inventory` de la sucursal mediante `Purchases::Receive`, `Purchases::ReceiveLine` y `Purchases::ReceiveStock`, usando transacciones y bloqueos. La operación requiere `idempotency_key` para prevenir doble contabilización.
5. **Lotes y series:** `InventoryLot` e `InventorySerial`. Los productos pueden configurarse como `none`, `lot` o `serial`. El stock dañado permanece en cuarentena y no suma a las existencias disponibles. No se acepta stock caducado como disponible.
6. **FEFO y devoluciones:** `Inventories::FefoAllocator` prioriza las caducidades más próximas al consumir inventario. `PurchaseReturn` y `PurchaseReturnItem` permiten devolver unidades aceptadas (descontando stock) o dañadas en cuarentena (sin descontar el stock disponible por segunda vez), con control de cantidades y estado.
7. **Costeo:** `Purchases::Costing` calcula `landed_unit_cost` y guarda `PurchaseCostAllocation`, considerando el valor negociado, descuentos, fletes, seguros, gastos reales, impuestos no recuperables ya incluidos en la orden y tipo de cambio definido en la orden. Se conservan los importes asignados por recepción.

## Contrato de navegación, creación y continuidad documental (2026-12-07)

**Regla normativa de Delta POS:** independencia de los módulos en navegación y administración; dependencia de sus documentos según el negocio. Cada catálogo debe ofrecer un punto de inicio de alta autorizado, y los detalles deben ofrecer las acciones de continuidad válidas para su estado. Un botón de alta no elimina las dependencias obligatorias ni implica persistir otro documento automáticamente.

| Documento | Alta desde su catálogo | Continuidad contextual | Dependencia de origen |
|---|---|---|---|
| Solicitud de compra | Nueva solicitud | No requiere origen | Ninguna |
| Cotización | Nueva cotización | Cotizar solicitud aprobada | Solicitud opcional; si se vincula, debe estar aprobada |
| Orden de compra | Nueva orden | Generar orden desde cotización aceptada y vigente; desde solicitud aprobada cuando corresponda | Solicitud y cotización opcionales; si se vinculan, deben ser consistentes con la orden |
| Recepción de mercancía | Nueva recepción | Recibir mercancía desde orden elegible | Orden obligatoria, con saldo y estado que permitan recibir |
| Devolución al proveedor | Nueva devolución | Generar devolución desde recepción elegible | Recepción obligatoria, con mercancía susceptible de devolución |
| Nota de crédito del proveedor (Finanzas) | Nueva nota de crédito | Registrar crédito desde devolución procesada, cuando proceda | Ajuste comercial o fiscal justificado; devolución y factura no son universalmente obligatorias |

- El alta desde un catálogo permite seleccionar un origen autorizado cuando sea opcional o exige seleccionarlo antes de continuar cuando sea obligatorio. Si se inicia desde un documento concreto, se precargan sus referencias y los datos pertinentes sin volver a capturarlos; los orígenes obligatorios se mantienen consistentes. Las dos entradas convergen en el mismo formulario, validaciones y servicios.
- Crear o aprobar una solicitud no crea cotizaciones; una solicitud puede relacionarse con varias ofertas de distintos proveedores. Aceptar una cotización no crea por sí mismo una orden. Registrar una recepción no crea por sí mismo una devolución; procesar una devolución no emite automáticamente una nota de crédito. La persistencia de cada documento requiere una acción explícita autorizada (incluida la confirmación cuando corresponda).
- Mantener disponibles las compras directas, planificadas y con cotización sin imponer pasos opcionales. Una nota de crédito no es consecuencia necesaria de toda devolución; el registro financiero conserva las reglas de Cuentas por pagar y la evidencia del ajuste.
- El sidebar es el acceso entre directorios: Solicitudes, Cotizaciones, Órdenes, Recepciones y Devoluciones como destinos propios de Compras; Notas de crédito pertenece a Finanzas/Cuentas por pagar. No reinstalar menús transversales en cada pantalla. Los enlaces de continuidad son acciones de negocio y los enlaces a documentos relacionados son trazabilidad, no navegación redundante.
- En los detalles, exponer los documentos de origen y derivados accesibles, su estado y referencias; en solicitudes, mostrar cotizaciones relacionadas y permitir su comparación. No exponer referencias de otras organizaciones o sucursales fuera del alcance autorizado.
- Aplicar Pundit y relaciones autorizadas tanto en selector como en acceso directo y POST; validar organización, sucursal, estado, consistencia de referencias, cantidades pendientes, lotes y devoluciones previas en servidor. Conservar bloqueos, transacciones, idempotencia y permisos existentes. El borrador de devolución no modifica inventario; el procesamiento es la operación que aplica el movimiento. La nota de crédito se registra y contabiliza con su propio flujo.
- Si no existen orígenes elegibles, mostrar un estado explicativo y una salida segura, sin permitir una operación inválida; no ocultar la recuperación por filtros. Conservar componentes Delta Emerald, Deltín, SVG propios, accesibilidad y traducciones es/en/ko. Los controles de alta se muestran únicamente según autorización.

### Estado de adopción y criterios de aceptación

Aprobado como estándar funcional; no equivale a implementación ni cierre de auditoría. Base observada: `acc5515de9c259f35e3f9f49f9f8bd04443f7920`.

- Ya presentes por código: altas en los catálogos de solicitudes, cotizaciones y órdenes; solicitud aprobada → cotización precargada; cotización aceptada → orden precargada; orden → recepción; recepción → devolución; alta de nota de crédito en Finanzas.
- Pendientes de adecuación: directorio global y alta autorizada de Recepciones, acceso de alta de Devoluciones desde su catálogo con selección de origen, continuidad de crédito desde devolución cuando aplique, trazabilidad/contraste de cotizaciones y documentos derivados, e integración del destino Recepciones en el sidebar. Verificar las acciones de solicitud → orden y la precarga/consistencia al seleccionar un origen desde el catálogo; no asumir que ya están completas.
- Probar ambos puntos de entrada, alta directa donde se admita, precarga sin duplicar formularios, guardado explícito, múltiples cotizaciones por solicitud, permisos y aislamiento de origen (incluidos parámetros manipulados), estados no elegibles, límites de recepción/devolución, reintentos sin duplicar movimientos y ausencia de créditos automáticos. Revisar estado vacío, navegación, accesibilidad, locales y CI. Registrar evidencia en [el expediente de calidad](../quality/modules/purchases.md); para notas de crédito, aplicar también [su expediente](../quality/modules/supplier-credit-notes.md).

## Consideraciones contables y operativas

- La `quantity` de órdenes y recepciones está expresada en unidades base; `units_per_package` convierte los precios cotizados por presentación.
- La moneda de la orden se mantiene separada del valor convertido con `exchange_rate`. El tipo de cambio es un dato explícito, no una cotización en tiempo real.
- Una devolución requiere disponibilidad física en el lote correspondiente; la cantidad original recibida no es equivalente a la cantidad aún disponible.
- Las entradas y salidas de mercancía aceptada generan `InventoryMovement` con origen polimórfico. Los movimientos son inmutables; los registros de cuarentena conservan su trazabilidad en los lotes y versiones de PaperTrail.
- La recepción parcial deja saldo pendiente en la orden. El cierre con diferencias impide nuevas recepciones y conserva el historial existente.
- **Integración futura con ventas:** los módulos que descuenten productos con control por lotes o series deben invocar `Inventories::FefoAllocator` para mantener la selección FEFO. El módulo de ventas no forma parte de la fase 5.

## Pruebas y calidad

```bash
docker compose -f docker-compose.dev.yml exec web bin/rails db:migrate
docker compose -f docker-compose.dev.yml exec web bin/rails db:seed
docker compose -f docker-compose.dev.yml exec web env COVERAGE=true bundle exec rspec
docker compose -f docker-compose.dev.yml exec web bundle exec rubocop
```

Pruebas principales: `spec/services/purchases/receive_spec.rb`, `process_return_spec.rb`, `costing_spec.rb`, `purchase_workflow_spec.rb`, `spec/requests/admin/purchase_cycle_spec.rb` y `spec/requests/admin/purchase_requests_integration_spec.rb`.

En el despliegue de una organización, conceder sólo los permisos necesarios a compradores, autorizadores, receptores y responsables de devoluciones. No fusionar ni desplegar si GitHub Actions detecta errores.

### Avance de implementación del contrato (2026-12-07)

La rama activa contiene el destino independiente de Recepciones, los dos accesos de alta de Recepciones y Devoluciones, la precarga de órdenes desde solicitudes aprobadas y la presentación de documentos relacionados. Las cifras de cotizaciones se presentan en la moneda de cada oferta; no se realiza una selección automática. La recepción exige registro explícito de cantidades, conserva su idempotencia y las devoluciones muestran disponibilidad física por condición antes de guardar. El procesamiento mantiene la validación transaccional de inventario. Pendientes: verificación de navegador/CI, prueba exhaustiva de permisos por sucursal y continuidad contextual a nota de crédito según contrato de Finanzas. Consultar el expediente de calidad para el estado de aceptación.
