# Fase 9 | Suite Core HR comercial

Estado: CERRADA. Destino exclusivo de validación: `ScrathPracticas`. Esta ampliación no sustituye la [entrega anterior del centro de control](SPEC_FASE_9_CENTRO_CONTROL.md). Cliente objetivo: líderes con licencia que administran expedientes de personas sin `User`. Ningún proceso Core requiere turno, checador, nómina, sitio público ni credencial externa.

## 1. Alcance y aislamiento

La aplicación ofrece, en orden, Autoservicio, Directorio, Organigrama, Sucursales, Departamentos, Puestos, Empleados, Contratos, Activos y Resguardos, Solicitudes RH, Políticas, Vacantes, Candidatos, Postulaciones, Desempeño, Formación y Cursos, Informes, Paneles y Configuración. Las pestañas opcionales siguen instaladas: Kiosko y Matriz sólo en `HR_Kiosk_PS`; Nómina y Periodos sólo en `HR_Nomina_PS`. No se eliminan registros, pruebas ni servicios históricos. El administrador puede asignarse un set opcional explícitamente.

`HR_Policy_Config__c.HR_Enable_Attendance_Module__c` y `HR_Enable_Payroll_Module__c` son Checkbox, ambos con `defaultValue=false`. Una política ausente equivale a ambos apagados. Autoservicio, expediente y configuración no montan componentes ni ejecutan lecturas del módulo oculto. La configuración de los switches queda accesible al administrador incluso cuando están apagados. La visibilidad no concede permisos; los controles de servidor existentes siguen vigentes. La verificación de identidad para vacaciones y acuses no requiere activar asistencia.

## 2. Contrato de metadata

Se entregan **cinco** objetos (la enumeración del encargo incluye cinco). XML DX descompuesto bajo `objects/<API>/fields`. Las cabeceras independientes son `Private` interna y externamente; los detalles son `ControlledByParent` sobre un maestro privado, exigencia de Metadata API. Ningún permission set concede `View All` ni `Modify All`. Para LongTextArea obligatorio se valida texto no vacío también fuera del formulario.

| Objeto | Campos y contrato |
|---|---|
| `HR_Disciplinary_Action__c` | Master-Detail `HR_Employee__c`; `HR_Action_Type__c` (Llamada_Atencion, Amonestacion_Escrita, Acta_Administrativa, Suspension); `HR_Incident_Date__c` Date requerida; `HR_Reported_By__c` lookup User; `HR_Description__c` LongTextArea(4000) obligatoria; `HR_Policy_Clause__c`, `HR_Witnesses__c` Text(255); `HR_Resolution__c` LongTextArea(2000); `HR_Status__c` (Abierta, Firmada, Cerrada). |
| `HR_Service_Request__c` | Master-Detail `HR_Employee__c`; `HR_Requested_By__c`, `HR_Resolved_By__c` lookup User; `HR_Request_Type__c` (Constancia_Laboral, Cambio_Domicilio, Cambio_Telefono_Correo, Cambio_Contacto_Emergencia, Consulta_RH); `HR_Details__c` LongTextArea(2000) obligatoria; `HR_Proposed_Value__c` LongTextArea(500); `HR_Status__c` (Abierta, En_Revision, Aprobada, Rechazada); `HR_Resolution_Notes__c` LongTextArea(1000); `HR_Resolved_Date__c` DateTime. |
| `HR_Company_Policy__c` | Name de texto, `HR_Version__c` Text(20); `HR_Category__c` (Reglamento_Interior, Seguridad_Higiene, Privacidad, Teletrabajo_NOM037, Codigo_Etica); `HR_Publish_Date__c` Date; `HR_Is_Mandatory__c` Checkbox; `HR_Is_Active__c` Checkbox por defecto true; `HR_Summary__c` LongTextArea(2000). Cada edición que requiere nuevo acuse se publica como una versión distinta. Archivo PDF privado en Files. |
| `HR_Policy_Ack__c` | Master-Detail `HR_Company_Policy__c`; lookup `HR_Employee__c`; `HR_Key__c` Text(80) única, construida en servidor por política/empleado; `HR_Accepted_At__c` DateTime; `HR_Accepted_By__c` lookup User; `HR_Method__c` (Usuario_SF, Delegado_Lider_PIN). Inmutable para el actor. |
| `HR_Vacation_Policy_Rule__c` | `HR_Country_Code__c` Text; `HR_Min_Years__c`, `HR_Max_Years__c`, `HR_Entitled_Days__c` enteros; `HR_Is_Active__c` Checkbox; `HR_Key__c` única. Bandas inclusivas, no negativas, sin solapes por país; días positivos. |

## 3. Contratos y fronteras de confianza

- Lecturas de negocio: `HR_DynamicSelector`, plan `HR_Query_Config__mdt`, proyección mínima, binds, `LIMIT` configurado y `AccessLevel.USER_MODE`. Escrituras por colección; verificar resultados y revertir la operación completa si falla evidencia. El cliente no elige campos, actor, destinatario, estado de auditoría ni método de identidad.
- Disciplina: Admin RH y el nuevo `HR_Legal_Confidential_PS` pueden leer/crear exclusivamente sobre filas de empleado accesibles. Sin CRUD para gerente/empleado, sin borrado de actas. Expediente consulta acceso antes de montar la sección; evidencia en Files vinculada al acta, nunca al expediente ni a una distribución pública.
- `HR_ServiceRequestService`: crear para sí/equipo comprobado en servidor; resolver sólo como RH, una vez, con bloqueo de solicitud. Aprobación de domicilio/teléfono/correo: aplicar sólo el campo permitido en el empleado y escribir auditoría sin valores personales. Rechazo: resolución y evidencia, ningún cambio al empleado. Solicitud de constancia aprobada habilita emisión; sin envío automático al aprobar. Contacto de emergencia y consulta se atienden mediante resolución RH.
- Acuse: empleado activo, política vigente, aceptación propia derivada del User o aceptación por líder de su equipo con PIN individual verificado en servidor. No guardar PIN en el acuse, evidencia, mensajes ni logs. Restricción única en DB, no sólo comprobación de pantalla. KPI por política: empleados activos distintos con acuse / empleados activos del ámbito autorizado; nunca usar la longitud de una página truncada como plantilla total.
- `HR_EmploymentLetterPDFController` y `HR_AssetReceiptPDFController`: Visualforce `renderAs="pdf"`, textos de Custom Labels y salidas escapadas. Constancia: razón social, RFC, registro patronal y dirección de configuración, nombre, puesto, departamento, ingreso y salario opcional bajo FLS. Responsiva: activos asignados con serie, valor, condición y firma. Validar de nuevo alcance en render y envío. Para enviar, leer `HR_Email__c` del empleado, renderizar antes de DML, validar resultado de Messaging y registrar evidencia sin correo, sueldo ni PDF. Descargar no crea enlaces públicos. Pruebas de correo usan contenido sintético, sin destinatarios reales.
- `HR_UserRoleAdminService`: reutilizar controles del gestor anterior. Sólo Admin RH; User activo y allowlist cerrada de cuatro sets (Admin, Gerente, Empleado, Legal). Operación idempotente y prohibición de revocar el propio Admin aun invocando Apex directamente. DML de `PermissionSetAssignment` separado de auditoría de negocio para evitar Mixed DML.
- Vacaciones: resolver por país y antigüedad desde reglas operativas activas; sólo si no hay reglas activas para ese país usar `HR_Vacation_Policy__mdt`. Una banda ausente no autoriza mezclar tablas. Mantener el devengo masivo y los saldos existentes.

## 4. Presentación y configuración

Lightning base components y utilidades SLDS, sin librerías CSS. `hrServiceRequests` en pestaña y portal; `hrPolicyCenter` para publicación con Files, acuse y KPI; expediente con documentos, acciones PDF/correo y disciplina condicional. Separar carga, vacío, error y comando en curso; no duplicar una operación al hacer doble clic. `hrAdminSettings` organiza Empresa y Branding, Usuarios y Roles RH, Políticas de Vacaciones (alta, edición, baja), Días Festivos, Aprobación de Contratos y Alertas y Módulos Opcionales. Mantener las herramientas existentes de primer arranque útiles al administrador.

## 5. Distribución 2GP

`HR_InstallHandler implements InstallHandler`: inicialización idempotente al instalar o actualizar; no sobrescribe switches ni reglas personalizadas. Política base sin módulos opcionales y bandas iniciales MX a partir de metadata mantenible. Nunca invoca el seed. Sólo `force-app` es raíz productiva: los scripts de prácticas quedan fuera. La guía documentará namespace, Dev Hub, versión beta, test install, promoción y dependencias; ninguna operación sobre Dev Hub o cliente está autorizada en este trabajo.

## 6. Aceptación y cierre

Probar CRUD/FLS positivo y negativo en `runAs`, maestro privado, Files, aprobación y rechazo atómicos, duplicados y PIN ajeno/incorrecto, dos tipos de PDF y destinatario controlado, asignación/revocación/autoprotección, devengo con fallback y `Test.testInstall`. Seed optativo: dos políticas, dos solicitudes (abierta y aprobada) y bandas MX, sin duplicados ni escrituras en segunda ejecución. Conservar regresión de módulos opcionales. En `ScrathPracticas` exclusivamente: BAT 01, BAT 02, BAT 03 (100 % aprobadas y cada clase HR ejecutable >=85 %), BAT 05 dos veces. Registrar cifras y limitaciones reales antes de declarar CERRADA; las evidencias de la entrega anterior no acreditan esta ampliación.

**Evidencia de cierre, 2026-12-22.** El [verificador autorizado](../../scripts/bat/verify_release.cjs) completó la revisión final en `ScrathPracticas` después del ajuste de branding para sucursales sin país y de la etiqueta nativa «Activos y Resguardos».

| Gate | Resultado |
|---|---|
| BAT 01 | `Succeeded`, 1732/1732 componentes, código 0. |
| BAT 02 | Código 0; asignaciones verificadas para el usuario técnico. Legal no se asigna automáticamente a todos los operadores. |
| BAT 03 | 173/173 aprobadas, cero fallos; 60 clases HR ejecutables con mínimo individual 88 %, 20 triggers al 100 %. Cobertura org-wide 85 %, métrica distinta del mínimo por clase. |
| BAT 05 | En la primera secuencia completa: presentación creada y verificada; segunda ejecución sin escrituras. En la revisión final: dos pasadas consecutivas con `Presentacion verificada sin escrituras.`, ambas con código 0. |

Las suites ejecutan las rutas de autorización, resolución, Files, acuse, envío en contexto de test, devengo e instalación simulada. Las pruebas de render usan los controladores y un contenido PDF de prueba para el transporte; no se certifica una inspección visual autenticada ni entrega a un buzón externo. La [guía 2GP](../GUIA_EMPAQUETADO_2GP.md) conserva como gates de distribución el namespace, la beta, la instalación real en suscriptor y la promoción: ninguno se ejecutó en esta fase.