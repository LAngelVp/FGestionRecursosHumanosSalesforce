# Fase 5: operación empresarial en Lightning

**Estado: CERRADA.** Verificada el 2026-12-18 en `ScrathPracticas`, Developer Edition autorizada. Base: [Fases 0 a 4](../PROGRESS.md). Despliegue, permisos y pruebas remotas exclusivamente mediante los BAT 01, 02 y 03. El BAT 05 es optativo, para ejecución posterior por el operador. No se habilitaron proveedores ni se efectuaron pagos o cargas de datos reales.

## Campos y seguridad

Nombres de la tabla: añadir `HR_` y `__c` a cada campo. No sustituir campos existentes. Los nuevos datos personales son opcionales; el directorio usa el correo **laboral**, nunca el personal. Escalas se expresan como precisión y decimales. Los textos largos conservan saltos de línea.

| Objeto | Campos adicionales y dominios |
|---|---|
| Department | Description LongText(1000), Location Text(120), Annual_Budget Currency(16,2), Department_Type Picklist(Operativo, Administrativo, Comercial, Tecnologia, Direccion). |
| Position | Description y Requirements LongText(2000), Work_Modality Picklist(Presencial, Hibrido, Remoto), Employment_Type Picklist(Tiempo_Completo, Medio_Tiempo, Practicante, Temporal), Headcount_Budget Number(4,0), Is_Active Checkbox(true). |
| Employee | Employee_Code Text(40) externo único, Birth_Date Date, Phone Phone, Personal_Email Email, Address LongText(500), Marital_Status Picklist(Soltero, Casado, Union_Libre, Divorciado, Viudo), Work_Modality como Position, Payment_Frequency Picklist(Semanal, Catorcenal, Quincenal, Mensual), Bank_Name Text(80), Termination_Reason Picklist(Renuncia_Voluntaria, Despido_Justificado, Despido_Injustificado, Fin_Contrato, Jubilacion). |
| Contract | Base_Salary Currency(16,2), Trial_End_Date Date, Work_Schedule_Desc Text(255), Auto_Renew Checkbox(false), Notes LongText(1000). |
| Training_Course | Description LongText(2000), Objectives LongText(1000), Modality Picklist(Presencial, En_Linea, Hibrido, Autoguiado), Instructor Text(120), Start_Date y End_Date Date, Max_Capacity Number(4,0), Status Picklist(Borrador, Publicado, En_Curso, Finalizado, Cancelado). Contador de inscripciones mantenido por automatización, no editable por las personas. |
| Performance_Review | Period_Start y Period_End Date, Self_Score y Manager_Score Number(4,2), Strengths, Areas_Improvement y Action_Plan LongText(2000). Respetar el máximo representable 99,99 de los dos campos nuevos; la escala de la calificación global sigue en CMDT. |
| Job_Requisition | Description LongText(2000), Salary_Min y Salary_Max Currency(16,2), Priority Picklist(Baja, Media, Alta, Critica), Work_Modality como Position. |
| Candidate | Current_Title Text(120), Years_Experience Number(3,1), Expected_Salary Currency(16,2), Location Text(120), Notes LongText(2000). |

Admin mantiene estructura, expediente, contratos, cursos y reclutamiento. Nómina lee los datos retributivos necesarios y opera periodos; no obtiene ATS ni evaluaciones. Gerente lee estructura/empleados visibles y gestiona evaluaciones de su ámbito; Empleado usa ESS, consulta evaluaciones visibles y actualiza su propia formación. No habilitar borrado, View All, Modify All ni acceso de invitados. Campos sin necesidad funcional se omiten de las concesiones: en permission sets la ausencia de grant es deliberada. Las reglas de sharing siguen vigentes además del CRUD/FLS. Formularios LDS/UI API para CRUD ordinario; Apex con sharing, USER_MODE y auditoría para operaciones críticas.

## Fichas y navegación

Un layout por cada uno de los 21 objetos de negocio, con `Name`, todos sus campos, secciones de dos columnas, fórmulas/autonuméricos solo lectura. Las relaciones usan el **campo de lookup o master real**; no inventar relaciones para los identificadores lógicos de auditoría o integración. Los layouts no otorgan FLS. Habilitar la presentación para las personas de prácticas, no dejar layouts nuevos sin uso. Compactos primarios en los 21 objetos (4–5 campos pertinentes, sin SSN, banco ni identificación fiscal). Los siete principales son empleado, departamento, puesto, contrato, periodo, vacante y curso.

| Ficha | Secciones y relacionados principales |
|---|---|
| Departamento / puesto | Información general y presupuesto/estructura; datos del puesto, compensación/modalidad y requisitos. Puestos, empleados y vacantes por su vínculo real. |
| Empleado | Identificación/contacto; organización y turno; compensación/fiscalidad; fechas y baja. Contratos, salarios, emergencias, asistencia, saldos, ausencias, recibos, evaluaciones e inscripciones. |
| Contrato / curso | Datos, vigencia y salario, notas y Files; información, logística/capacidad, descripción/objetivos e inscripciones. |
| Periodo / recibo | Datos del periodo, fechas, totales/proceso y recibos; resumen, totales, timbrado, conceptos y Files. |
| Vacante / candidato / postulación | Perfil y plazas, ubicación/condiciones, expediente y trayectoria, etapa/oferta e incorporación; postulaciones por vacante y candidato. |
| Turno / marcaje / saldo / solicitud | Horario, semana y empleados; identidad y jornada; periodo y movimientos; tipo, fechas, decisión y comentarios. |
| Evaluación / inscripción / salario / emergencia | Evaluador y ciclo, notas/plan; curso y seguimiento; empleado, importe y vigencia; contacto y vínculo. |
| Auditoría / integración / concepto | Evidencia y actor; correlación y respuesta sin datos privados; recibo, concepto e importes. Sin mutación de historia desde la UI. |

Navegación: autoservicio, directorio, organigrama, departamentos, puestos, empleados, contratos, turnos, consola, periodos, ATS, desempeño, formación, informes y paneles. Conservar las pestañas útiles existentes. Los encabezados, campos y picklists nativos salen de metadata traducible. En LWC y Apex, mensajes/acciones de producto desde Custom Labels. Un `ValidationRule.errorMessage` de Metadata API es texto estático, no evalúa `$Label`: derivar el literal del mismo catálogo de etiquetas, sin mostrar un token técnico al usuario.

## Validaciones

Validar bandas min/max de puesto y vacante cuando ambos extremos existan. Baja exige fecha y la baja no precede al alta. Contrato, ausencia, periodo y curso no admiten fin anterior al inicio. Pago no precede al fin del periodo. Capacidad de curso estrictamente positiva cuando se informe. Plazas de vacante positivas (valor inicial 1). No exigir valores opcionales a filas históricas para operaciones no relacionadas. Errores específicos por condición, con campo de error si corresponde.

## Contratos de interacción

1. **Directorio y organigrama.** Buscar por nombre, apellido, correo laboral o código; combinar departamento, puesto y estado antes del LIMIT. Planes CMDT, binds y Describe; ningún identificador o expresión SOQL del cliente. Resolver nombres de referencias en lotes, sin consultas en ciclos ni divulgar responsables fuera del sharing. Directorio con detalle, alta, edición y baja con fecha; árbol enriquecido con puesto, departamento, estado, correo, modalidad y número de subordinados visibles. Filtro de departamento, expandir/colapsar, alta de departamento/puesto. Modales nativos reutilizables con lookups y validaciones de LDS.
2. **Contratos.** Borrador → Activo → Firmado; terminales Vencido/Terminado. La firma registra o exige fecha. La transición valida estado anterior y permisos en el servidor (también en DML estándar) y registra evidencia sin salario ni documentos. Detalle editable y Files privados mediante la relación nativa, sin distribución pública.
3. **ESS/MSS.** Identidad siempre resuelta del usuario conectado. Mis datos y turno; historial de asistencia, reloj local y marcaje con geolocalización opcional. Tres saldos y modal de solicitud con cálculo inclusivo y validación de servidor. Aprobar/rechazar con comentario sin sustituir el comentario del solicitante. PDFs propios por Salesforce Files y autorización explícita; no compartir un periodo de nómina completo con el empleado para darle un PDF.
4. **Nómina.** Alta de periodo con fechas, frecuencia y país, KPIs y estado real del Batch. Recibos, desglose modal en conceptos, PDF privado y exportación XLSX. Cierre solo desde Calculado y por persona autorizada; impedir doble cierre, mantener consulta/exportación y coste histórico de periodos cerrados. No confundir cierre con timbrado/dispersión.
5. **Desempeño.** Crear y editar borradores, completar una vez, leer detalle y filtrar por ciclo/estado. Identidad de evaluador del servidor. Empleado no crea ni edita evaluaciones; Gerente no edita evaluaciones ajenas fuera de su ámbito. Formularios con fechas, tres notas, fortalezas, mejora, plan y objetivos. Conservar la API de evaluación ya usada en Fase 4.
6. **Formación.** CRUD de cursos para RH con estado, logística y cupo. Catálogo con búsqueda, tarjetas e indicador obligatorio. Inscripción solo en Publicado/En_Curso, una por empleado/curso, sin superar el cupo contando a **todos** los inscritos, no solo los visibles al solicitante. Seguimiento propio Inscrito → En_Progreso → Completado; el servidor resuelve empleado y verifica titularidad, fecha y calificación. Sin edición directa del contador ni de inscripciones ajenas.

## Puertas de aceptación

- Comprobar catálogo aditivo y FLS de los ocho objetos; layout de Nuevo y relacionados correctos en los 21; compactos primarios válidos. Probar reglas con DML permitido y rechazado, no solo por análisis XML.
- Cubrir filtros combinados, filas invisibles, contrato firmado con auditoría, cupo agotado/reintento, completar evaluación, seguimiento, acceso a archivos y cierre de nómina. `System.runAs`, fábrica central, casos bulk y regresión de las Fases 0–4.
- Seed opcional separado: claves estables, 3 departamentos, 6 puestos, 2 turnos, 5 empleados en jerarquía, contratos, saldos, periodo abierto, 2 cursos publicados, vacante con 2 postulaciones y evaluación. Nunca cambiar un expediente real para asociarlo al instalador. No ejecutar el seed durante desarrollo ni pruebas. Verificar sintaxis sin generar datos de demostración persistentes.
- Aceptar solo con BAT 01 `Succeeded`, BAT 02 éxito, BAT 03 `Passed` y >=85 % por clase HR medible. No interpretar despliegue como prueba visual, ni la cobertura org-wide como cobertura del producto. Actualizar inventario y progreso con evidencia final.

## Resultado de aceptación

| Bloque | Evidencia aceptada |
|---|---|
| SDD y datos | [Guía operativa](../FLUJO_OPERACION.md), [54 campos y FLS](FASE_5_CAMPOS.csv): 50 corporativos y cuatro auxiliares (ocupación, dos comentarios, destinatario de Files). El tipo de consultas obtuvo además `Optional_Filters__c`. Los cuatro permission sets siguen sin borrado ni permisos globales. |
| Formularios estándar | [Secciones](FASE_5_LAYOUTS.json) para 21 objetos, cada campo de negocio exactamente una vez, 25 listas por relación y dos de Files; [21 compactos primarios](FASE_5_COMPACTOS.json). Los perfiles Admin y Minimum Access - Salesforce reciben los 21 layouts mediante metadata de asignación, sin modificar CRUD de perfil. Otros perfiles personalizados requieren su propia asignación. |
| Reglas | [12 validaciones](FASE_5_VALIDACIONES.csv), incluidas fechas de evaluación. [HR_EnterpriseValidation_Test](../../force-app/main/default/classes/tests/HR_EnterpriseValidation_Test.cls) contrastó cada error de dominio y el límite válido bajo DML de usuario. Los mensajes de regla son literales de metadata iguales a sus etiquetas, no expresiones `$Label` sin evaluar. |
| Directorio y contratos | Búsqueda en nombre, apellido, correo laboral y código combinada con departamento, puesto y estado; cuenta de reportes visibles y nombres resueltos por lotes. La prueba de contrato creó 200 contratos en una transacción, rechazó Borrador → Firmado y verificó firma, fecha y eventos auditados sin valores sensibles. El mismo handler protege DML directo y guardado LDS. |
| Operación y nómina | KPIs, comentarios independientes, historial de asistencia y archivos propios. Dos usuarios de acceso mínimo probaron lectura del PDF por el destinatario y denegación del mismo archivo a otro, sin acceso de objeto a periodos. [HR_PeriodGuard_Test](../../force-app/main/default/classes/tests/HR_PeriodGuard_Test.cls) comprobó cierre directo denegado, requisito de PDF, cierre único, evidencia y consulta de recibos cerrados. Monitorización solo mientras el Batch está en cálculo. |
| Talento | Se comprobaron borradores con datos empresariales, filtros, edición, cierre y denegación tras completar. Dos empleados con el mismo curso visible no pudieron exceder un cupo único ni editar el progreso del otro. El Flow contabiliza todas las inscripciones del curso, no revela sus titulares; la prueba cubre escrituras secuenciales y un bloqueo real, no carga concurrente de red. |
| Entrega | BAT 01 `Succeeded`, **858/858**; BAT 02 código **0**; BAT 03 `RunLocalTests Passed`, **78/78**, cero fallos. Informe humano del BAT: las **31 clases HR ejecutables** están entre **94 % y 100 %** (mínimo `HR_DynamicSelector`); ocho triggers 100 %. Org-wide **78 %**. No se calculó un promedio ponderado con porcentajes redondeados. |

### Contratos implementados

`HR_DirectoryController.directory/filters` usa el [catálogo de consultas](FASE_5_CONSULTAS.csv); se mantienen `search/chart`. `HR_ContractHandler.stages/transition` y `HR_PeriodGuard` usan rutas runtime. `HR_Operations.myPayslips`, `HR_AttendanceService.history`, `HR_VacationService.balanceSummary/decideWithComment` resuelven el actor en servidor. `HR_PayrollConsoleController.summary/concepts/closePeriod` verifica custom permission, estado y fila. `HR_TalentService.catalog/enroll/myLearning/advance/reviews/reviewGoals/saveReview/workflow` restringe los comandos y conserva `review`. Estados parametrizados en [el catálogo de estados](FASE_5_ESTADOS.csv); acciones y mensajes en [el catálogo UX](FASE_5_TEXTOS.csv) y Custom Labels.

### Seed y límites

El [seed anónimo](../../scripts/apex/seed_demo_data.apex) y su [BAT opcional](../../scripts/bat/05_seed_demo_data.bat) no se ejecutaron. Se compiló el **mismo cuerpo** en un método privado transitorio nunca invocado, se retiró y se redesplegó la fábrica original. SHA-256 de los bytes comprobados: `f27628ca4b42587b1019499d66826eff6a502136ed3bd9898df6a6c2954a8972`. El [fixture](FASE_5_DEMO.json) y los [planes de detección](FASE_5_SEED_QUERIES.csv) usan claves reservadas. Con fixture completo, la rama de repetición no tiene DML; con conjunto parcial o identidad ocupada aborta. No se atribuye una doble ejecución real a esta verificación de compilación y estructura.

No se ejecutó navegación autenticada de navegador ni Jest LWC (dependencias no instaladas). Se comprobaron XML, FLS, referencias, jerarquía local con ciclo/huérfano, compilación Lightning y comportamiento Apex real. No se modificaron expedientes históricos: los PDF previos sin destinatario no se publican de forma retroactiva, ni se abre sharing de un periodo para mostrarlos. Para habilitar un curso anterior, RH debe revisar inscripciones, cupo y estado antes de publicarlo. Los proveedores externos siguen desactivados.