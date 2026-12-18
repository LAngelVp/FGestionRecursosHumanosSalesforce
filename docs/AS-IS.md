# AS-IS: gestión previa a Salesforce

La línea base funcional procede del encargo, no de entrevistas ni del análisis de datos personales. El repositorio contiene una estructura DX, no evidencias de que estos procesos estén ya automatizados.

```mermaid
flowchart LR
    Alta[Alta por correo] --> Maestro[Hojas de empleados por área]
    Maestro --> Marcajes[Consolidación manual de asistencia]
    Maestro --> Solicitud[Solicitud de vacaciones]
    Solicitud --> Jefe[Aprobación por correo]
    Jefe --> Saldo[Actualización manual de saldo]
    Marcajes --> Nomina[Cruce de incidencias y prenómina]
    Saldo --> Nomina
    ATS[Lista de candidatos] --> Alta
    Nomina --> Archivo[Distribución de copias y recibos]
```

| Proceso | Punto de fallo | Consecuencia |
|---|---|---|
| Expediente | Varias copias de identidad, salario y cuenta bancaria | No hay un propietario único ni revocación central del acceso. |
| Vacaciones | Correo y hoja de saldos se actualizan por separado | Dos aprobaciones pueden consumir los mismos días; reconstruir la decisión requiere buscar mensajes. |
| Asistencia | Marcajes se vuelcan al cierre | Incidencias de horario llegan tarde a nómina. |
| Nómina | Cruces y fórmulas locales | No queda ligada cada percepción o deducción a su regla y su periodo. |
| Reclutamiento | CV, oferta y alta siguen circuitos separados | Se recapturan datos; el tiempo de contratación no se puede reproducir de forma fiable. |

Antes de migrar: conciliar identidades y saldos con sus responsables, acordar retención y retirar copias conforme a la política aplicable. No cargar expedientes reales en la scratch org.