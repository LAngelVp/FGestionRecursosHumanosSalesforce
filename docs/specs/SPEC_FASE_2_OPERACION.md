# Fase 2: operación diaria y autoservicio

**Estado: CERRADA.** Requisito: Fase 1 cerrada. Solo `ScrathPracticas`. Los días y límites son ejemplos de prácticas, no interpretación jurídica. ESS/MSS se entrega dentro de Lightning autenticado, no como sitio público.

## Modelo

| Objeto | Campos XML, además del nombre estándar | Restricción |
|---|---|---|
| `HR_Shift__c` | HR_Start_Time__c, HR_End_Time__c (Time), HR_Tolerance_Minutes__c (entero), HR_Work_Days__c (multiselect ISO de 1 a 7) | Private; solo administración mantiene. Fase 2 incorpora `HR_Employee__c.HR_Shift__c` lookup. Horario local del usuario de marcaje. |
| `HR_Attendance_Log__c` | HR_Employee__c master, HR_Date__c, HR_Check_In__c, HR_Check_Out__c, HR_Status__c (Puntual/Retardo/Falta/Justificado/HomeOffice), HR_Worked_Hours__c fórmula, HR_Geo_Location__c (Location), HR_Source__c (Web/Movil/Biometrico), HR_Key__c texto externo único | Una entrada por empleado y fecha de inicio. No aceptar horas, empleado ni estado proporcionados por el navegador. Salida ligada a la entrada abierta; no insertar otra fila. Geolocalización opcional. |
| `HR_Vacation_Balance__c` | HR_Employee__c master, HR_Period_Year__c, HR_Entitled_Days__c, HR_Taken_Days__c, HR_Available_Days__c fórmula, HR_Expiration_Date__c, HR_Key__c externa única | Una asignación por empleado/año, repetición sin duplicar ni reiniciar días consumidos. |
| `HR_Leave_Request__c` | HR_Employee__c master, HR_Leave_Type__c (Vacaciones/Permiso_Con_Goce/Permiso_Sin_Goce/Incapacidad), HR_Start_Date__c, HR_End_Date__c, HR_Total_Days__c, HR_Status__c (Borrador/Pendiente_Jefe/Pendiente_RH/Aprobada/Rechazada/Cancelada), HR_Approver__c (User), HR_Comments__c | Controlado por empleado. Rango inclusivo de días naturales dentro de un periodo en esta política de prácticas. Un permiso no consume días de vacaciones. No aceptar jefes elegidos por el solicitante. |

## Contratos de operación

- `HR_Operations` resuelve exactamente un empleado visible cuyo `HR_User__c` sea `UserInfo.getUserId()`; cero o varios fallan sin seleccionar uno arbitrario. Resuelve el aprobador desde `User.ManagerId` del solicitante. Los vinculados al mismo equipo necesitan además sharing sobre sus registros.
- `HR_AttendanceService`: comandos Apex `checkIn(latitude,longitude)` y `checkOut()`; reloj del servidor, turno y tolerancia de metadata/registro. Validar día laboral y coordenadas; permitir cerrar un turno nocturno en la fecha siguiente. Clave única y bloqueo excluyen duplicados/races. No se concede permiso de cambiar marcajes por API directa: un trigger delegado exige contexto de servicio.
- `HR_VacationService`: `request(startDate,endDate,leaveType,comments)`, `decide(requestId,approve)`, `mine()`, `inbox()`. No aceptar empleado ni aprobador desde cliente. Pasos: jefe asignado (no el solicitante), después RH con custom permission `HR_Approve_Leave`; denegación terminal desde cada paso. No se puede aprobar para uno mismo. Revalidar saldo bajo `FOR UPDATE` antes del descuento final, con rollback de decisión y consumo si falla. La lista de pendientes para MSS se filtra por actor y estado, no solo por visibilidad de la fila. El portal muestra también saldo y mis datos. No habilitar edición directa de estados incluso con CRUD de objeto.
- `HR_LeaveDecision` Flow after-save: al pasar a Aprobada/Rechazada genera evidencia inmutable del resultado mediante una acción Apex masiva en la misma transacción; si no hay evidencia la decisión no se confirma. El motor de decisión valida identidad y transición, el Flow registra el resultado. No hay un aprobador nominal fijado en XML.
- `HR_AnnualAccrual` scheduled Flow diario sobre empleados: invocable bulk `HR_AccrualService` filtra aniversarios, selecciona una única política CMDT activa por país y antigüedad y crea saldos faltantes. Repetir el mismo día conserva el saldo ya creado. No se conceden permisos de saldo al empleado. El usuario de automatización requiere CRUD/FLS apropiados.
- Extensión del selector: modo de bloqueo interno, mismos identificadores descritos/binds/USER_MODE/LIMIT, sin ORDER BY en consulta bloqueante. Todos los conjuntos masivos sujetos a límite deben detectar truncamiento o tratar claves únicas explícitamente.
- `hrAttendanceClock` y `hrSelfServicePortal`: componentes Lightning, etiquetas traducibles, carga y errores controlados, pestañas de identidad, asistencia, vacaciones y bandeja de equipo; acciones de decisión explícitas. No comunicar datos sensibles en mensajes.

## Configuración y seguridad

CMDT: planes para identidad de empleado, usuario/jefe, turno, marca abierta, saldo individual y anual por claves, solicitudes por actor/etapa y bloqueo de solicitud por Id. `HR_Vacation_Policy__mdt`: bandas de antigüedad no solapadas del país de práctica. `HR_System_Config__mdt`: país, códigos de estado, origen, conceptos, clave de acción de auditoría. Nuevas rutas para evitar escrituras directas en marcajes y solicitudes. Etiquetas `HR_ASI_*`, `HR_VAC_*`, `HR_APR_*` y mensajes generales de configuración. No se conceden permisos organizativos amplios ni se configuran destinatarios externos.

La [matriz incremental de permisos](FASE_2_ACCESOS.csv) mantiene los permisos de Fase 1 no enumerados. El jefe necesita crear evidencia en USER_MODE al rechazar; el guard impide altas directas y nunca se concede editar/borrar el log. La clave `HR_Open_Key__c` es única mientras la asistencia permanece abierta y se libera al salir. Gerencia y ESS operan sobre filas explícitamente compartidas; `HR_Approve_Leave` solo pertenece a Admin.

```mermaid
flowchart LR
    Identidad[Usuario conectado] --> Turno[Entrada o salida sobre su turno]
    Identidad --> Solicitud[Validar rango y saldo]
    Solicitud --> Jefe[Decisión del jefe asignado]
    Jefe --> RH[Decisión de RH autorizado]
    RH --> Bloqueo[Bloqueo y descuento único]
    Bloqueo --> Flow[Flow registra resultado]
    Aniversario[Flow diario] --> Devengo[Devengo por política y clave única]
```

## Aceptación

1. Probar identidad ausente/ambigua, entrada puntual/tardía, salida sin entrada, entrada duplicada y escritura directa denegada. Horas derivadas, no editables. Geolocalización sin datos también funciona.
2. Saldo suficiente/insuficiente; rechazo del autoaprobador o usuario ajeno; cada transición y rechazo; consumo solo en aprobación final y sin repetición. Verificar evidencia y rollback transaccional.
3. Devengo masivo de 200 empleados y reejecución idempotente; frontera de antigüedad y fechas de expiración. No crear saldos por ejecución manual persistente en la org.
4. Desplegar y correr `RunLocalTests` por BAT en el alias verificado, >=85 % por nueva clase. Verificar UI nativa, rutas, permisos y XML; declarar explícitamente qué pruebas asíncronas o visuales no se ejecutaron.

## Resultado

2026-12-17: `Succeeded` (294/294 componentes acumulados), 47 pruebas locales de la org, todas pasadas. Las seis clases de operación y ambos triggers obtuvieron 100 %. `Org Wide Coverage`: 65 %. Se ejecutaron 200 devengos y su repetición en pruebas; la identidad ambigua, marcajes duplicados, turno nocturno, bloqueo de decisión, separación empleado/jefe/RH y evidencia de ambos resultados se comprobaron con DML real en transacciones de test. La secuencia de pruebas verificó reintentos, no dos peticiones paralelas de red. El Flow after-save sí se ejecutó en la prueba de decisión. No se esperó una activación del reloj diario ni se simuló un dispositivo GPS; la acción invocable del Flow programado se probó directamente y los dos Flows y LWC fueron aceptados por Metadata API.