# Arquitectura técnica del HRIS

## Capas y límites

Lightning/SLDS, Files, Flow y Visualforce consumen servicios de aplicación. Los servicios no aceptan fragmentos SOQL ni nombres de clases de clientes. El selector recibe la clave de una consulta mantenida en CMDT y valores bind. El dispatcher selecciona handlers activos por evento, los ordena e invoca interfaces conocidas. Los triggers solo reenvían el contexto. Ninguna configuración extensible sustituye CRUD, FLS o sharing.

```mermaid
flowchart TB
    UI[LWC y Flows] --> Servicio[Servicios de aplicación]
    Trigger[Trigger por objeto] --> TD[Trigger dispatcher]
    TD --> Runtime[Runtime dispatcher]
    Servicio --> Runtime
    Runtime --> Dominio[Handlers]
    Dominio --> Selector[Selector dinámico]
    Selector --> DB[(Salesforce USER_MODE)]
    CMDT[Custom Metadata] --> Selector
    CMDT --> Runtime
    Dominio --> Audit[Auditoría solo anexado]
    Dominio --> Async[Batch o Queueable]
    Async --> NC[Named Credential]
```

## Modelo objetivo

```mermaid
erDiagram
    HR_Department__c ||--o{ HR_Position__c : contiene
    HR_Department__c ||--o{ HR_Employee__c : agrupa
    HR_Position__c ||--o{ HR_Employee__c : ocupa
    HR_Employee__c ||--o{ HR_Employee__c : supervisa
    HR_Employee__c ||--o{ HR_Contract__c : formaliza
    HR_Employee__c ||--o{ HR_Salary_History__c : genera
    HR_Employee__c ||--o{ HR_Emergency_Contact__c : registra
    HR_Employee__c ||--o{ HR_Audit_Log__c : referencia_logica
    HR_Shift__c ||--o{ HR_Employee__c : programa
    HR_Employee__c ||--o{ HR_Attendance_Log__c : marca
    HR_Employee__c ||--o{ HR_Vacation_Balance__c : acumula
    HR_Employee__c ||--o{ HR_Leave_Request__c : solicita
    HR_Payroll_Period__c ||--o{ HR_Payroll_Receipt__c : liquida
    HR_Employee__c ||--o{ HR_Payroll_Receipt__c : recibe
    HR_Payroll_Receipt__c ||--o{ HR_Payroll_Line__c : detalla
    HR_Payroll_Receipt__c ||--o{ HR_Integration_Log__c : correlaciona
    HR_Position__c ||--o{ HR_Job_Requisition__c : solicita
    HR_Job_Requisition__c ||--o{ HR_Application__c : recibe
    HR_Candidate__c ||--o{ HR_Application__c : postula
    HR_Employee__c ||--o{ HR_Performance_Review__c : recibe
    HR_Training_Course__c ||--o{ HR_Course_Enrollment__c : ofrece
    HR_Employee__c ||--o{ HR_Course_Enrollment__c : cursa
```

## Seguridad objetivo

| Dominio | OWD | HR_Admin_PS | HR_Nomina_PS | HR_Gerente_PS | HR_Empleado_PS |
|---|---|---|---|---|---|
| Expediente y estructura | Private | Mantener | Leer datos necesarios para pago | Lectura de equipo sin banca, SSN ni salario | Lectura propia limitada |
| Detalle de expediente | ControlledByParent en master-detail | Mantener | Según FLS | Sin datos sensibles | Solo campos autorizados |
| Asistencia y vacaciones | Privado o heredado del empleado | Resolver incidencias | Lectura de incidencias | Aprobar equipo | Marcar y solicitar para sí |
| Periodos, recibos e integración | Privado o heredado | Supervisar | Procesar | Sin acceso bancario | Solo recibo propio autorizado |
| Talento | Privado o heredado | Gestionar | Sin acceso | Evaluar equipo | Formación propia |
| Auditoría | Private; sin acceso por jerarquía | Lectura restringida | Sin mutación | Sin mutación | Sin mutación |

Master-detail exige `ControlledByParent`: la privacidad efectiva parte del maestro privado. Los permission sets son aditivos, no conceden filas por sí solos. Asignar los cuatro al usuario técnico de scratch sirve para instalación, no para probar el aislamiento de personas ni como patrón de producción.

## Límites e integraciones

Accesores estáticos CMDT sin SOQL, un plan por consulta, binds y límite validado. DML por colección; controlar todos los `SaveResult`. Probar 200 entradas en una transacción. Batch para nómina, Queueable para callouts y PDF, con tamaño configurable; acotar volumen y fallar expresamente antes de perder datos por truncamiento. No registrar cuentas bancarias, identificadores fiscales, secretos ni payloads sensibles en claro.

| Frontera objetivo | Dirección | Controles |
|---|---|---|
| PAC / banco / checador | Salesforce a proveedor | Named/External Credential, principal autorizado, tiempo de espera, clave de correlación, mock HTTP. |
| Webhook de proveedor | Proveedor a Apex REST | Identidad autorizada, validación de mensaje, deduplicación, registro mínimo. |
| PDF y exportación | Salesforce a Files o descarga autorizada | Selección bajo FLS/sharing, documento privado, sin publicación anónima. |

## Registro de implementación

Línea base: `sfdx-project.json` declara `force-app` y API `68.0`. No había clases ni objetos del HRIS al iniciar. Los diagramas y la matriz describen diseño objetivo, no un despliegue verificado.

### Fase 0: componentes presentes en fuente

| Responsabilidad | Implementación | Límite actual |
|---|---|---|
| Configuración | `HR_System_Config__mdt`, `HR_Query_Config__mdt`, `HR_Runtime_Handler__mdt`, `HR_Payroll_Rule__mdt`, `HR_Vacation_Policy__mdt`, `HR_Integration_Config__mdt`; `HR_ConfigService` y `HR_Exception` | Cinco registros base. Los tipos fiscales y de integración no contienen datos fiscales activos, credenciales ni destinos externos. La clave efectiva de configuración es DeveloperName. |
| Lectura | `HR_DynamicSelector.executeQuery` | Valida proyección, filtros y orden mediante Describe; solo predicados enlazados. Rechaza Long Text potencialmente truncado, campos no accesibles y límites por encima del presupuesto de filas. |
| Ejecución | `HR_RuntimeDispatcher`, `HR_RuntimeOrderComparator`, `HR_TriggerDispatcher`; interfaces `HR_IRuntimeHandler`, `HR_ITriggerHandler`, `HR_IPayrollCalculator`, `HR_IIntegrationProvider` | Orden por prioridad y DeveloperName. Las rutas de trigger exigen el subtipo de trigger. No hay handlers de negocio ni triggers de objeto instalados. |
| Evidencia | `HR_AuditService.changedFields` y `append` | Registra solo nombres de campos cambiados. Inserta una colección del tipo configurado, con savepoint y rollback ante fallo. La materialización de `HR_Audit_Log__c`, su trigger de protección y sus permisos corresponden a Fase 1: la inmutabilidad de registros reales aún no está demostrada. |
| Calidad | `HR_TestDataFactory` y ocho clases `*_Test` | Fábrica aislada, 200 filas, `System.runAs`, prueba negativa de lectura, fallos de configuración y evidencia. Los dobles de nómina y transporte prueban contratos; no acreditan un callout o cálculo fiscal real. |
| Operación | Cuatro BAT de entrada y auxiliar `_verify_scratch.bat` | Alias fijado. El auxiliar comprueba la conexión y el tipo de la única org de prácticas autorizada antes de actuar. No consulta el inventario global. |

Fase 0 cerrada en `ScrathPracticas` (Developer Edition, no sandbox) mediante los BAT de despliegue y pruebas. `RunLocalTests`: 33 pasadas, 0 fallidas; siete clases del Core: 96,05 % ponderado, 90 % mínimo por clase. La matriz de permisos de negocio sigue siendo diseño objetivo hasta Fase 1. Véanse [el registro de evidencias](PROGRESS.md) y [los criterios de Fase 0](specs/SPEC_FASE_0_CORE.md).

### Fase 1: núcleo RH desplegado

Siete objetos y 46 campos (detalle en la [spec cerrada](specs/SPEC_FASE_1_CORE_HR.md)). Cabeceras privadas; contratos, historial salarial y contactos heredan del empleado. La [matriz explícita](specs/FASE_1_ACCESOS.csv) alimenta cuatro permission sets; empleados y gerentes no reciben acceso a identificadores fiscales, SSN, banco, salario ni contactos de emergencia. La jerarquía de roles y la propiedad/compartición de registros se administran nativamente. No se crean roles ni usuarios persistentes de prueba.

`HR_EmployeeTrigger` y `HR_AuditLogTrigger` delegan a los dispatchers. Seis rutas CMDT activan `HR_EmployeeHandler` y `HR_AuditGuard`. La escritura de auditoría e historial es síncrona y atómica con el cambio de empleado. El log conserva actor, fecha, registro, acción y nombres de campos, no sus valores. Los servicios no exponen un endpoint de alta o modificación de evidencia. Un administrador capaz de cambiar metadata no forma parte de la garantía de inmutabilidad.

`HR_People` expone el directorio, organigrama y registros por pestañas nativas. `HR_DirectoryController` devuelve solo proyecciones permitidas por el selector. `HR_Contract_Record` se activa en vista de contrato y usa `hrEmployeeDocuments`, `lightning-record-form` y Salesforce Files sin publicación anónima. `hrEmployeeDirectory` y `hrOrgChart` usan navegación nativa. Resultado final: 187/187 desplegados, cuatro permission sets asignados, 39 pruebas pasadas. La UI se verificó en fuente y por despliegue; no se certifica una sesión visual o una carga de archivo real.

### Fase 2: operación desplegada

`HR_Operations` obtiene el expediente del usuario conectado y controla el contexto de escritura. `HR_AttendanceService` usa turno local, clave diaria y clave única de marcaje abierto. `HR_VacationService` bloquea solicitud/saldo por planes CMDT bajo USER_MODE. El jefe debe ser el asignado; el decisor final debe ser otra persona y tener `HR_Approve_Leave`. `HR_OperationGuard` impide DML directo sobre marcajes y solicitudes. Los permisos incrementales están en la [matriz de operación](specs/FASE_2_ACCESOS.csv).

`HR_AnnualAccrual` invoca `HR_AccrualService`; el país `TEST` y las bandas de práctica no son reglas laborales reales. `HR_LeaveDecision` invoca `HR_LeaveDecisionAction` en la misma transacción; un fallo de evidencia aborta la decisión. `hrSelfServicePortal` y `hrAttendanceClock` están en la app autenticada. Resultado y limitaciones en la [spec de operación](specs/SPEC_FASE_2_OPERACION.md): 47 pruebas pasadas, sin ejecución manual del planificador sobre datos persistentes.

### Fase 3: nómina de prácticas desplegada

`HR_PayrollCalculationBatch` procesa scopes configurados, deduplica fechas y resuelve `HR_PracticeCalculator` por metadata. Guarda cabecera, recibos y conceptos privados; rechaza un cierre repetido o una ventana potencialmente truncada. `HR_ReceiptPdfBatch` genera Files con bloqueo posterior al render; `HR_ReceiptPDFController` y Visualforce aplican permisos de nómina. La consola Lightning consulta el job real y exporta XLSX con SheetJS CE local y licencia incluida.

`HR_IntegrationService` construye peticiones para Named Credentials, `HR_PayrollTransport` usa el runtime y `HR_PayrollStampQueueable` separa callout y DML. `HR_PayrollWebhook` exige permiso dedicado y despacha `HR_StampConfirmation` con deduplicación. Ambos proveedores están desactivados, sin secretos, con dominio reservado `.invalid`; no se ha enviado dinero ni información personal. La [spec cerrada](specs/SPEC_FASE_3_NOMINA_INTEGRACIONES.md) distingue comprobaciones reales de simulaciones. 60/60 pruebas, 96 % mínimo en las clases nuevas.

### Fase 4: talento y analítica desplegados

Seis objetos de ATS, desempeño y formación, dos colas de tareas y un grupo de lectores, sin miembros nominales precargados. `HR_Onboarding` invoca `HR_OnboardingService`: bloquea las postulaciones, usa una clave única por candidato y registra empleado, vínculo y tres tareas en una transacción. Los asuntos se obtienen de las etiquetas indicadas en CMDT con el idioma del actor. `HR_TalentService` deriva la identidad de inscripción/evaluación en el servidor; `HR_EnrollmentTrigger` y `HR_ReviewTrigger` delegan al runtime. Las prestaciones por persona están en la [matriz FLS](specs/FASE_4_ACCESOS.csv). El coste conserva el departamento al calcular la nómina, sin backfill histórico. `HR_Pipeline` se desplegó con la picklist de etapa; no se modificó una preferencia Kanban personal.

`hrPerformanceEvaluation` y `hrTrainingCatalog` están desplegados con sus pestañas y permisos. Cuatro report types sustentan cinco informes Summary. Se recuperaron sus definiciones y el [dashboard desplegado](../force-app/main/default/dashboards/HR_Dashboards/HR_People_Analytics.dashboard-meta.xml): los cinco gráficos `Bar` usan columnas manuales, medida en el eje `y` y agrupación conforme al [catálogo](specs/FASE_4_ANALYTICS.json). El dashboard usa `LoggedInUser` y carpetas restringidas; no se certifica una sesión visual. La [spec cerrada](specs/SPEC_FASE_4_TALENTO_ANALYTICS.md) detalla las pruebas de comportamiento y el [registro de progreso](PROGRESS.md) conserva la evidencia por oleada.

## Inventario desplegado

Manifiesto DX final, API 68.0, verificado el 2026-12-17 en `ScrathPracticas`: **550 miembros**. El manifiesto incluye también el contenedor `CustomLabels` y las carpetas analíticas; no confundirlos con etiquetas, informes ni tableros adicionales.

| Capa | Componentes |
|---|---|
| Dominio y configuración | 27 `CustomObject`: 21 objetos de negocio y seis tipos CMDT. 194 `CustomField`: 155 de negocio y 39 de configuración. 121 registros `CustomMetadata`, 78 `CustomLabel` y un contenedor de etiquetas. |
| Ejecución | 65 `ApexClass`: 29 clases ejecutables (7 Core, 3 núcleo RH, 6 operación, 11 nómina/integración, 2 talento), 4 interfaces y 32 clases `@isTest` (31 suites y una fábrica). Seis triggers: empleado, auditoría, asistencia, ausencias, inscripción y evaluación. |
| Presentación | Una aplicación, 15 pestañas, una FlexiPage, ocho LWC, una página Visualforce y un Static Resource de SheetJS. |
| Automatización y seguridad | Tres Flows (`HR_Onboarding`, `HR_AnnualAccrual`, `HR_LeaveDecision`), cinco permission sets, cuatro custom permissions, dos colas y un grupo. Dos Named Credentials desactivadas y una External Credential. El BAT de asignación verifica el usuario y el estado activo; solo asigna permisos de negocio ausentes. |
| Analítica | Una vista de lista ATS, cuatro report types, cinco informes y una carpeta de informes; un dashboard dinámico y una carpeta de dashboards. |

**Verificación final:** despliegue 550/550 y 70/70 pruebas. `ApexCodeCoverageAggregate`, conciliado con `ApexClass` y las fuentes del proyecto: **661/670 líneas en las 29 clases ejecutables = 98,66 %**, mínimo individual 92,42 %. Los seis triggers aportan 6/6 líneas y se informan aparte. `ApexOrgWideCoverage`: **74 %**. No se incluyeron las interfaces ni los tests en el denominador de clases HR.