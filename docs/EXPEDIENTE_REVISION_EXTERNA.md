# Expediente para revisión externa: Suite Core HR Salesforce

**Encargo al revisor.** Evalúe si un cliente que ya usa Salesforce para sus líderes podría adoptar el producto con un riesgo operativo aceptable. Separe hechos comprobados, supuestos contractuales y propuestas. Priorice cada recomendación por impacto, coste y una prueba de aceptación. No hacen falta datos personales, PIN de muestra, credenciales ni acceso a una org para esta revisión.

## Resumen ejecutivo

**Fase 11:** `hrBulkImporter` en Configuración RH usa plantillas CSV y claves externas. `HR_Import_Run__c` conserva avance y último resultado; `HR_Import_Code__c` detecta códigos repetidos entre lotes. La prueba real de 200 empleados y sus límites se documentan en la [especificación de volumen](specs/SPEC_FASE_11_IMPORTADOR_ESCALABILIDAD.md).

**Alcance de este expediente:** las cifras de la base original describen las Fases 0 a 9. Consultar el [inventario del checkout](AS-IS.md) y la [evidencia de prepiloto](specs/SPEC_FASE_10_PRE_PILOTO.md) para el modelo posterior. `HR_Employee_Policy_Ack__c` ya es privado: incluso conservando el acceso al expediente, el gerente ajeno y el antiguo gerente obtuvieron cero acuses directamente en `USER_MODE`. El archivo administrativo se conservó.

Producto nativo Lightning, API 68, Fases 0 a 9. `User` identifica al actor con licencia; el personal operativo puede existir sólo como `HR_Employee__c`. El líder opera sobre beneficiarios permitidos, nunca inicia sesión como ellos. Puede gestionar ciertas solicitudes y obtener acuses delegados; el PIN deja evidencia de la operación, no acredita firma electrónica cualificada ni habilita una sesión Salesforce. No se presupone que toda función ESS esté disponible a un empleado sin licencia. El alta, los contratos, el helpdesk y los documentos Core no requieren checador ni nómina.

**Inventario medido en fuente:** 40 objetos de negocio, 6 tipos CMDT, 1 custom setting protegido, 415 campos XML (incluidos 2 en `ContentVersion`), 466 registros CMDT, 497 Custom Labels, 129 clases Apex (60 ejecutables, 4 interfaces, 64 suites y 1 fábrica), 130 métodos de prueba locales, 20 triggers, 5 Flows, 38 bundles LWC (37 consumidores y `hrDesignSystem`, biblioteca CSS sin pantalla) y 4 VF PDF. Ocho permission sets, nueve custom permissions, 24 tabs custom y 19 entradas en la app comercial. Hay 22 layouts, 22 compact layouts, 6 FlexiPages, 15 validation rules, 4 tipos de informe, 5 informes y 1 dashboard. Estos números son definiciones, no usuarios, registros de clientes ni capacidad certificada.

## Arquitectura y seguridad

```mermaid
flowchart TB
    Actor[Líder o RH autenticado] --> UI[LWC y LDS]
    UI --> Service[Servicios Apex con sharing]
    Flow[Flows] --> Service
    Service --> Selector[HR_DynamicSelector]
    Selector --> Data[Consultas con binds y USER_MODE]
    Data --> Trigger[HR_TriggerDispatcher]
    Trigger --> Dispatch[HR_RuntimeDispatcher]
    Dispatch --> Evidence[Invariantes y auditoría]
    Settings[CMDT y Custom Labels] --> Service
    Settings --> Selector
    Service --> Files[Files, VF y Messaging]
```

La lectura de negocio recibe una clave de plan y valores bind, no expresiones del navegador. `HR_DynamicSelector` valida campos y límites contra metadata y ejecuta `Database.queryWithBinds` en `AccessLevel.USER_MODE`. `HR_RuntimeDispatcher` ordena handlers de CMDT y verifica interfaces; un trigger por objeto delegado a `HR_TriggerDispatcher`. Las operaciones críticas agrupan DML, comprueban resultados y, donde requieren atomicidad, revierten cambios y evidencia juntos. Batch/Queueable separan volumen, render y callouts. Zero-Hardcode mantiene textos propios en labels, reglas de negocio extensibles en CMDT y secretos fuera de ambos; las restricciones de captura compartidas son código cliente, no política de autorización.

**Las excepciones importan.** No todos los objetos son literalmente `Private`: 16 cabeceras privadas, 22 detalles `ControlledByParent`, y `HR_Holiday__c` y `HR_Policy_Config__c` en `Read` interno. FLS y permisos aditivos no conceden filas privadas por sí mismos. Los ocho sets no conceden `viewAllRecords` ni `modifyAllRecords`. Core: `HR_Admin_PS`, `HR_Gerente_PS`, `HR_Empleado_PS`, `HR_Legal_Confidential_PS`; opcionales/técnicos: `HR_Kiosk_PS`, `HR_Nomina_PS`, `HR_Kiosk_Guest_PS`, `HR_Webhook_PS`. Guest sólo tiene fachada; la pasarela privilegiada de tablet está acotada y no es una consulta general USER_MODE. La auditoría de aplicación no es inmutable frente a un administrador de plataforma capaz de cambiar metadata. Los cambios de roles se auditan asíncronamente para separar setup DML de datos RH.

## Dominios y superficies

| Estado y dominio | Objetos y relaciones principales | Superficie Lightning |
|---|---|---|
| Core: estructura y expediente | `HR_Branch__c`, `HR_Department__c`, `HR_Position__c` y `HR_Employee__c` forman estructura y relación de jefe. `HR_Emergency_Contact__c` y `HR_Salary_History__c` dependen del empleado; `HR_Dossier_Item__c` clasifica Files; `HR_Audit_Log__c` referencia la acción sin copiar valores sensibles. | `hrEmployeeDirectory`, `hrOrgChart`, `hrEmployeeRecordView`, `hrEmployeeSummary`, `hrBranchRecordView`, `hrDepartmentRecordView`, `hrPositionRecordView`, `hrDossierFiles`, `hrAvatarTypes`. |
| Core: contratos | `HR_Contract__c` pertenece al empleado; `HR_Contract_Approval__c` ordena aprobadores y `HR_Contract_Alert__c` deduplica alertas del contrato. Rechazo no aumenta salario. | `hrContractRecordView`, `hrContractApprovals`, `hrEmployeeDocuments`. |
| Core: vacaciones y control | `HR_Vacation_Balance__c` y `HR_Leave_Request__c` heredan del expediente; `HR_Pin_Control__c` soporta verificación. `HR_Vacation_Policy_Rule__c` prevalece sobre CMDT por país; `HR_Holiday__c` y `HR_Policy_Config__c` gobiernan calendario y política. | `hrSelfServicePortal`, `hrAdminSettings`, `hrRoleAdmin`, `hrVacationRules`. El centro histórico `hrControlCenter` y `hrOrgCatalogAdmin` se montan en las opciones de asistencia. |
| Core: atención, disciplina, cumplimiento y activos | `HR_Service_Request__c` y `HR_Disciplinary_Action__c` cuelgan del empleado; Files de evidencia en el acta, sin CRUD para gerentes/empleados. `HR_Company_Policy__c` publica versión; `HR_Policy_Ack__c` hereda de la política y enlaza beneficiario, con clave única. `HR_Lifecycle_Task__c` y `HR_Asset_Assignment__c` vinculan tareas y equipo al empleado. | `hrServiceRequests`, `hrCoreDiscipline`, `hrPolicyCenter`, `hrCoreDocuments`, `hrLifecyclePanel`. |
| Core: talento y analítica | `HR_Job_Requisition__c`, `HR_Candidate__c` y `HR_Application__c`: vacante/candidato a postulación y empleado. `HR_Performance_Review__c` documenta evaluación. `HR_Training_Course__c` y `HR_Course_Enrollment__c`: curso, cupo e inscripción. | `hrCandidateQuickApply`, `hrPerformanceEvaluation`, `hrTrainingCatalog`. Reports/Dashboard usan la visibilidad del lector; el tablero actual todavía mezcla Core y opcionales. |
| Compartido | LDS, Describe, Custom Labels, reglas comunes y vistas compuestas. No son nuevos objetos de negocio. | `hrRecordWorkspace`, `hrEnterpriseDialog`, `hrEnterpriseUi`. |
| Opcional apagado: asistencia | `HR_Shift__c`, `HR_Attendance_Log__c`, `HR_Kiosk_Device__c`, `HR_Kiosk_Attempt__c`. Turno y sucursal, jornada e incidencias, dispositivo y control de intentos; setting `HR_Kiosk_Secret__c` separado del inventario de negocio. | `hrAttendanceClock`, `hrAttendanceKiosk`, `hrAttendanceMatrix`, `hrShiftRecordView`, `hrDeviceAdmin`. `hrTeamAttendance` comparte contexto de vacaciones: no carga marcajes/recibos al estar apagados. |
| Opcional apagado: nómina e integración | `HR_Payroll_Period__c` → `HR_Payroll_Receipt__c` → `HR_Payroll_Line__c`; `HR_Receipt_Dispatch__c`, `HR_Recurring_Deduction__c`, `HR_Paid_Work__c` y `HR_Integration_Log__c` registran entrega, descuentos, liquidación y transporte. | `hrPayrollConsole`, `hrEmployeeCredits`. Exportación XLSX local; no es un importador de clientes ni homologación bancaria. |

Los switches `HR_Enable_Attendance_Module__c` y `HR_Enable_Payroll_Module__c` parten en falso; su visibilidad exige también concesión del módulo. Ocultar pantallas no cancela jobs ya programados. Se conservan las pruebas y el código opcional. Hay 2 Named Credentials y 1 External Credential de prácticas; no hay proveedor productivo activo por defecto.

**Automatizaciones y documentos.** `HR_Onboarding` crea empleado, vínculo y tres tareas RH de TI/RH/líder sin insertar `Task`; en baja se comprueban resguardos pendientes. `HR_AnnualAccrual`, `HR_LeaveDecision`, `HR_ContractDecision` y `HR_CourseCapacity` cubren devengo, decisiones y cupo. Los PDF son `HR_LeaveRequestPDF`, `HR_EmploymentLetterPDF`, `HR_AssetReceiptPDF` y el opcional `HR_PayrollReceiptPDF`. La emisión vuelve a comprobar alcance y, para salario, FLS; en correo el servidor obtiene el destinatario desde el expediente. Aceptación de Messaging no significa recepción en buzón.

## Experiencia y evidencia

Las vistas usan componentes Lightning y utilidades SLDS, sin CSS externo. `hrEnterpriseDialog` mantiene Cancelar/Anterior/Siguiente/Guardar en `lightning-modal-footer`, nunca en el cuerpo. Los editores densos, vacaciones con PIN y acuse delegado identifican el paso activo. El borrador sobrevive a Anterior; un PIN no se conserva tras confirmar o retroceder. `hrValidationRules.js` centraliza regex y longitudes de nombres, códigos, correo/teléfono, RFC, CURP, NSS, postal, CLABE, PIN y URL. La presencia de una regla no implica que exista un campo CURP o postal en todos los clientes. Las fechas se comparan como fechas de calendario; los límites numéricos y longitudes de texto usan metadata o el contrato de la operación. La tabla de vacaciones detecta solapes antes de guardar. La validación cliente reporta controles visibles, enfoca el primero inválido y no sustituye los permisos del servicio.

Las 10 pruebas Node del pulido ejercitan el modal, formato, FLS simulado, identidad alternativa del aprobador, archivos y borradores; la auditoría analiza todas las plantillas. La revisión de calidad en `ScrathPracticas` desplegó 1758/1758 componentes, verificó permisos y pasó 173/173 pruebas de org: mínimo 88 % entre 60 clases HR, 20 triggers al 100 % y 85 % org-wide. El seed se verificó dos veces sin escrituras. `RunLocalTests` mide la org de prácticas y no debe confundirse con los 130 métodos contados en este checkout. La evidencia de release y sus límites se mantienen en el [registro por entrega](PROGRESS.md). No se acredita una sesión visual de Lightning, funcionamiento offline, recepción externa ni un suscriptor con namespace a partir de esos resultados.

## Riesgos y decisiones de inversión

1. **Licencias e identidad.** Validar SKU, acceso indirecto, Experience Guest y condiciones para acciones delegadas con Salesforce y asesoría del cliente. El PIN de UI admite 4–8 dígitos y el servidor existente 6–12: rango efectivo 6–8; planificar renovación sin rebajar la protección ni registrar PIN. La atestación del líder no es una firma avanzada.
2. **Datos y almacenamiento.** Estimar tamaño de CV, adjuntos, versiones de políticas y descargas privadas de cartas; acordar retención, purga, permisos tras una baja y restauración probada. Un límite de archivo no es un presupuesto de almacenamiento. Revisar exposición de detalles de acuse heredados de la política frente a los roles del cliente.
3. **Volumen y experiencia.** Medir plantillas grandes, consultas limitadas que rechazan truncamiento, CPU, sincronización entre usuarios y bloqueo de saldo/cupo. Probar teclado, lector de pantalla, móvil y mensajes en una sesión real. Preparar nombres internacionales y variaciones fiscales por país antes de vender fuera del alcance mexicano.
4. **Distribución y operación.** `HR_InstallHandler` y `Test.testInstall` preparan la base MX sin seed; faltan namespace, versión beta, instalación en org virgen y upgrade con política del cliente. Verificar nombres dinámicos, licencias y primer administrador. Ensayar correo con Org-Wide Email Address y buzón controlado. Sin importador CSV/Excel ni dashboard exclusivamente Core no se promete onboarding inmediato a escala.
5. **Add-ons.** Aislar PAC CFDI 4.0, cancelación, conciliación bancaria y biométricos detrás de contratos de proveedor y credenciales por cliente. Probar reloj físico, reintentos, calendarios, jurisdicción y segregación de funciones. No presentar el cálculo de prácticas ni el GPS de navegador como garantía fiscal o laboral.

## Preguntas para el revisor

- ¿Qué operación del modelo líder/empleado exige evidencia contractual de licencia distinta? ¿Qué diseño alternativo preservaría trazabilidad y mínimo privilegio?
- ¿Dónde es insuficiente heredar del maestro: evidencia disciplinaria, versiones de políticas, acuses o Files? Proponga una prueba negativa por persona y un criterio de retención.
- ¿Qué proyecciones, límites del selector o rutas del dispatcher complican más una beta con namespace y una plantilla de diez mil personas? ¿Qué mediría primero?
- ¿Qué recorridos del wizard y qué formatos de nombre, fecha o importe excluirían usuarios reales? ¿Qué evidencia de accesibilidad exigiría para aceptar el piloto?
- Frente a competidores de Core HR, ¿qué tres brechas impiden la primera venta repetible? Ordene importación, dashboard Core, correo, Managed 2GP y add-ons por dependencia, valor y riesgo. Para cada una distinga piloto, producción y condición para detener la inversión.