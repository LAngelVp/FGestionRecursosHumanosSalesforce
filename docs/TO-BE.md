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

## Estado tras Fases 10–12

| Prioridad | Entrega comprobada en prácticas | Evidencia aún necesaria en cliente |
|---|---|---|
| 1 | Cuatro plantillas CSV, prevalidación, resultados por fila, referencias por código y reintento idempotente. Volumen demostrado: 200 empleados en dos lotes. | Medir tamaño, concurrencia, datos y jerarquía reales del cliente; no prometer importación XLSX ni rendimiento de 10 000 a partir del ensayo. |
| 2 | Dashboard solo Core, acuses privados y revocación en el mismo traslado. PIN 6–8 y validación fiscal por país. | Conciliar métricas, rol, retención y fecha de corte con el cliente; validar normativa y licencias locales. |
| 3 | Remitente corporativo verificado cuando es visible; fallback al remitente predeterminado. | Ensayar recepción, dominio autenticado, perfiles permitidos, consentimiento y rebotes en buzón controlado. |
| 4 | Resolución de namespace en selector/dispatcher, fuente separada de demo, instalación inicial y upgrade sin DML probados con `Test.testInstall`. | Crear beta autorizada en Dev Hub y probar instalación y upgrade reales en suscriptor. Completar auditoría asistiva de Lightning. Seguir la [guía 2GP](GUIA_EMPAQUETADO_2GP.md). |

## Evolución opcional

```mermaid
flowchart TB
    Core[Core HR verificado] --> F10[Privacidad, CSV y preparación 2GP verificadas]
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