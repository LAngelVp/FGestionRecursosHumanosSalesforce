# TO-BE: sistema nativo de recursos humanos

Salesforce será la fuente única de verdad. El empleado (ESS), el responsable de equipo (MSS), RH y nómina operarán sobre registros compartidos explícitamente, no sobre copias. Las dependencias externas solo recibirán el mínimo necesario por canales autenticados.

## Expediente y organización

```mermaid
flowchart LR
    Alta[RH registra alta] --> Empleado[Empleado y posición]
    Empleado --> Directorio[Directorio con FLS]
    Empleado --> Files[Contratos y Salesforce Files]
    Empleado --> Evidencia[Auditoría de alta y cambios sensibles]
```

## Asistencia y vacaciones

```mermaid
flowchart LR
    ESS[Autoservicio ESS] --> Registro[Marcaje contra turno]
    ESS --> Saldo[Validar días disponibles]
    Saldo --> MSS[Decisión del jefe MSS]
    MSS --> RH[Decisión RH]
    RH --> Consumo[Actualizar saldo una sola vez y auditar]
    Registro --> Incidencia[Incidencias del periodo]
```

## Nómina e integraciones

```mermaid
flowchart LR
    Periodo[Periodo e incidencias] --> Batch[Batch con reglas fiscales versionadas]
    Batch --> Recibo[Recibo y conceptos]
    Recibo --> Cola[Queueable por proveedor]
    Cola --> PAC[PAC o banco por Named Credential]
    PAC --> Estado[Correlación y estado de integración]
    Estado --> PDF[PDF privado y Salesforce Files]
```

## Talento y analítica

```mermaid
flowchart LR
    Vacante[Vacante y candidato] --> Kanban[Postulación por etapa]
    Kanban --> Contratado[Contratación]
    Contratado --> Onboarding[Alta y tareas una sola vez]
    Onboarding --> Carrera[Desempeño y capacitación]
    Carrera --> Indicadores[People Analytics con acceso del lector]
```

Reglas, límites y rutas de ejecución en metadata, mensajes en Custom Labels y secretos fuera del repositorio. La evidencia crítica será de solo anexado para los usuarios de la aplicación; no se pretende garantizar inmutabilidad frente a un administrador capaz de cambiar metadata. Los cierres y comunicaciones masivas serán asíncronos, correlacionables y reintentables sin duplicar movimientos.