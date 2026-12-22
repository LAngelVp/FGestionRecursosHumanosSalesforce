# TO-BE: distribución comercial y evolución

**Objetivo:** una empresa que ya licencia Salesforce a sus líderes puede instalar Core HR, cargar su estructura, delegar vacaciones y acuses y emitir cartas sin contratar checador ni nómina. El [AS-IS](AS-IS.md) define lo que ya existe. Esta hoja de ruta no acredita una versión Managed, una integración productiva ni una autorización de licenciamiento.

```mermaid
flowchart LR
    Sponsor[Administrador del cliente] --> Install[Instalación Core HR]
    Install --> Setup[Branding y roles mínimos]
    Setup --> Lead[Líder con licencia]
    Lead --> Scope[Empleados de su equipo sin User]
    Scope --> Work[Vacaciones y acuses delegados]
    Scope --> Desk[Solicitudes y documentos]
    Work --> Audit[Evidencia del actor y beneficiario]
    Desk --> Audit
```

## Fase 10: criterio de salida

| Prioridad | Entrega propuesta | Prueba de aceptación antes de venderla |
|---|---|---|
| 1 | Importador CSV/Excel para sucursales, departamentos, puestos y empleados. Vista previa, mapeo, errores por fila y claves externas. | Ensayar alta, actualización, duplicados, jerarquía cíclica y reintento sin duplicar; permisos mínimos, volúmenes del cliente y trazas sin valores personales. No usar el seed como migración. |
| 2 | Dashboard sólo Core: plantilla activa, altas/bajas, vacantes, antigüedad, acuses y solicitudes pendientes. | Conciliar denominador, fecha de corte y ámbito del lector con registros; probar una empresa sin un solo marcaje o periodo de nómina. |
| 3 | Remitente corporativo verificado (`Org-Wide Email Address`), entregabilidad y operación de rebotes. | En entorno expresamente autorizado, render real de ambos PDF con identidad mínima; recepción en buzón controlado, remitente correcto, consentimiento y ausencia de destinatarios libres. |
| 4 | Namespace, paquete Managed 2GP, instalación y upgrade reproducible. | Beta en org virgen representativa; postinstalador sin demo ni permisos masivos, resolución con namespace, primera asignación de RH, upgrade que conserva política y bandas. Seguir la [guía 2GP](GUIA_EMPAQUETADO_2GP.md). |

## Evolución opcional

```mermaid
flowchart TB
    Core[Core HR verificado] --> F10[Importación, dashboard, correo y 2GP]
    F10 --> Pilot[Piloto de cliente autorizado]
    Pilot --> Bio[Add-on checador y biométricos]
    Pilot --> Pay[Add-on nómina operativa]
    Bio --> Trace[Conciliación de incidencias]
    Trace --> Pay
    Pay --> Fiscal[PAC y CFDI 4.0]
    Pay --> Bank[Layouts y conciliación bancaria]
```

**Mediano plazo.** Para asistencia: contrato de eventos del proveedor, identidad del dispositivo, zona del turno, duplicados, desconexiones, revocación, capacidad y tratamiento legal de datos biométricos. Para nómina: cálculo fiscal validado por ejercicio, pruebas de timbrado/cancelación con PAC, correlación y reintentos, layouts por banco y conciliación; usar Named/External Credentials, no secretos en CMDT. Activar por cliente con set y switch sólo tras homologación. Ningún add-on puede convertirse en requisito para altas, vacaciones o expedientes Core.

**Decisiones previas al piloto:** confirmar la SKU, los términos Salesforce y quién puede efectuar cada operación delegada; definir política de retención/almacenamiento de Files, riesgos de correo y muestras de accesibilidad en escritorio y móvil. La validación LWC mejora la captura pero no sustituye FLS, sharing, invariantes Apex ni revisiones legales. No se autoriza ninguna operación sobre Dev Hub, PAC, banco u org de cliente en el cierre actual.