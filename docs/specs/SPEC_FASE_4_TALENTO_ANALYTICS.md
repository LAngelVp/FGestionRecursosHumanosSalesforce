# Fase 4: talento y People Analytics

**Estado: CERRADA.** Verificada el 2026-12-17 en `ScrathPracticas`, la Developer Edition autorizada. Requisito previo: Fase 3 cerrada. Los candidatos, usuarios y tareas de las pruebas fueron transitorios.

## Modelo y contratos

| Objeto | Campos XML, además del nombre |
|---|---|
| HR_Job_Requisition__c | HR_Position__c y HR_Department__c (lookup), HR_Hiring_Manager__c (User), HR_Status__c (Abierta/En_Proceso/Cerrada/Cancelada), HR_Openings__c, HR_Target_Date__c. Cabecera privada. |
| HR_Candidate__c | HR_Full_Name__c, HR_Email__c único, HR_Phone__c, HR_Source__c, HR_LinkedIn_URL__c. Cabecera privada. No publicar CV ni contacto fuera del ATS. |
| HR_Application__c | HR_Job_Requisition__c master, HR_Candidate__c lookup, HR_Stage__c (Postulado/Filtro_RH/Entrevista_Tecnica/Oferta/Contratado/Descartado), HR_Score__c, HR_Offer_Salary__c, HR_Converted_Employee__c lookup, HR_Hired_Date__c. Vista nativa `HR_Pipeline` y etapa agrupable para Kanban. |
| HR_Performance_Review__c | HR_Employee__c master, HR_Reviewer__c User, HR_Cycle_Name__c, HR_Review_Type__c (90/180/360), HR_Overall_Score__c, HR_Status__c, HR_Goals_JSON__c. Solo evaluador con persona autorizada puede registrar evaluaciones sobre empleados visibles. |
| HR_Training_Course__c | Name, HR_Category__c, HR_Duration_Hours__c, HR_Is_Mandatory__c, HR_Provider__c. Catálogo con cabecera privada. |
| HR_Course_Enrollment__c | HR_Employee__c master, HR_Training_Course__c lookup, HR_Status__c (Inscrito/En_Progreso/Completado/Vencido), HR_Completion_Date__c, HR_Score__c, HR_Key__c única por empleado/curso. |

- `HR_Onboarding` Flow after-save al entrar en etapa de contratación (incluye creación en esa etapa). Invoca `HR_OnboardingService.convert(List<Id>)`. Verifica etapa, vacante, candidato, jefe y acceso. Inserta un solo empleado por candidato (clave de origen única) y tres Task enlazadas al empleado; asuntos desde labels referenciadas por plantillas `HR_System_Config__mdt`. TI y RH son colas de Task configuradas por DeveloperName; jefe es el usuario `HR_Hiring_Manager__c` de la vacante. Sin destinatarios nominales ni IDs en código. Si no se puede generar todo, revierte; reejecución no crea más tareas ni empleados. El nombre completo se conserva sin adivinar apellidos; no copiar la oferta a nómina si no se ha aprobado un salario.
- `HR_TalentService`: evaluación `review(employeeId,cycle,reviewType,score,goals)` con custom permission, rango desde CMDT, identidad de evaluador del servidor. Validar formato agregado de objetivos; no aceptar ejecutor desde LWC. Catálogo `courses()`, `myEnrollments()`, `enroll(courseId)` derivan identidad del actor y permiten inscribir una sola vez. Escrituras directas de autoservicio no deben poder falsificar empleado, evaluador, puntuación final o finalización. `hrPerformanceEvaluation` y `hrTrainingCatalog` en SLDS y tabs de app.
- Navegación ATS estándar, vista `HR_Pipeline` y picklist de etapa. La metadata `ListView` no contiene modo Kanban/groupBy en el esquema instalado de Metadata API. Verificar también los recursos existentes en el destino. No certificar la preferencia personal por desplegar un XML de lista. Si no es transportable, documentar el paso nativo: abrir **Postulaciones > Pipeline > Mostrar como > Kanban**, configurar agrupación por **Etapa**; no suplantar una sesión interactiva.

## Indicadores y seguridad

Cinco informes Summary con tipos personalizados y un dashboard de usuario conectado, sin `runningUser` nominal. Las carpetas de informes y tableros no son públicas: compartir solo con grupo de lectores de analítica designado, sin inventar sus miembros. No conceder `View All Data`. Probar fórmulas con datos sintéticos, además de validar XML.

| Indicador | Definición y alcance |
|---|---|
| Rotación de cohorte | Porcentaje de empleados que estaban activos al inicio del año natural y causaron baja en ese año, sobre esa misma cohorte, por departamento. Excluir no integrantes con valor nulo, no cero. No es el índice de bajas sobre plantilla media. |
| Ausentismo registrado | Porcentaje de marcajes clasificados como Falta sobre marcajes registrados, por estado o fecha. No presentar jornadas sin marcaje como faltas detectadas automáticamente. |
| Coste de nómina | Suma de percepciones de recibos en periodos calculados, por departamento guardado al calcular. No reconstruir departamento histórico con el organigrama actual. |
| Antigüedad | Media de días entre alta y hoy/baja, por departamento. Excluir fechas faltantes/inválidas. |
| Tiempo de contratación | Media de días entre creación de la vacante y fecha de contratación de sus postulaciones convertidas; candidaturas abiertas sin valor. |

CMDT: planes ATS por conjuntos de Id, lookup de colas, catálogo e inscripciones en USER_MODE; claves de etapa, estado de evaluación, puntuación mínima/máxima y tres plantillas de tarea. Labels `HR_ATS_*`, `HR_ONB_*`, `HR_DES_*`, `HR_CAP_*`; nombres de indicadores en metadata de informe. FLS: Admin gestiona, Gerente evalúa su ámbito, Empleado consulta formación propia, Nómina no recibe acceso ATS.

```mermaid
flowchart LR
    Vacante[Vacante y candidato] --> Pipeline[Etapas de postulación]
    Pipeline --> Alta[Flow de contratación]
    Alta --> Empleado[Empleado único por candidato]
    Empleado --> Tareas[Tareas TI, RH y jefe]
    Empleado --> Carrera[Evaluación y formación]
    Carrera --> Reportes[Informes y tablero con sharing]
```

Aceptación: 200 postulaciones en lote, reintento sin duplicados, fallo transaccional ante candidato o jefe inválido, evaluación y formación con permisos, fórmulas por cohorte y casos vacíos. Despliegue y `RunLocalTests` por BAT; >=85% por clase HR y cobertura global del proyecto calculada por líneas. Informar **por separado** la métrica `Org Wide Coverage` de todo el alias, incluidas otras soluciones; si queda bajo 85%, no afirmar que toda la org alcanzó ese umbral.

## Resultado de aceptación

El BAT final de despliegue devolvió `Succeeded`, **550/550 componentes**. El BAT de permisos terminó con código 0: verificó las cuatro asignaciones activas para el usuario conectado sin intentar duplicarlas. No asignó el permiso de webhook. `RunLocalTests` terminó en `Passed`: **70 ejecutadas, 70 pasadas, 0 fallidas**.

| Criterio | Evidencia comprobada |
|---|---|
| Conversión e idempotencia | [HR_OnboardingService_Test](../../force-app/main/default/classes/tests/HR_OnboardingService_Test.cls) cambió la etapa de 200 postulaciones mediante DML en USER_MODE. El Flow creó un empleado por candidato y 600 tareas: por cada empleado, una para TI, una para RH y una para el jefe, con el asunto esperado. Repetir el invocable no produjo DML. Una vacante sin jefe fue rechazada y una colisión de correo en un lote de dos no dejó altas parciales. Las plantillas se resuelven en el idioma del usuario. |
| Personas y seguridad | [HR_TalentService_Test](../../force-app/main/default/classes/tests/HR_TalentService_Test.cls) usó cuatro usuarios de acceso mínimo bajo `System.runAs`, cada uno con un solo permission set de negocio. Admin y Gerente evaluaron un empleado compartido, no uno oculto; se verificaron evaluador, ciclo, perspectiva, nota, estado y objetivos persistidos. Admin, Gerente y Empleado se inscribieron solo en curso visible y para sí mismos, sin duplicados. Empleado no pudo evaluar ni insertar directamente una inscripción. Nómina, aun con expediente válido, no pudo evaluar, listar cursos, inscribirse ni leer inscripciones. |
| Indicadores | [HR_PeopleAnalytics_Test](../../force-app/main/default/classes/tests/HR_PeopleAnalytics_Test.cls) comprobó rotación de cohorte y antigüedad con exclusiones nulas, ausentismo sobre marcajes clasificados y coste solo en periodo calculado manteniendo el departamento original tras un traslado. El test de onboarding comprobó tiempo de contratación nulo antes del alta y siete días en las 200 contrataciones del ejemplo. |
| Metadata analítica | Se recuperaron en solo lectura el [dashboard](../../force-app/main/default/dashboards/HR_Dashboards/HR_People_Analytics.dashboard-meta.xml) y los cinco informes desplegados. Los cinco `Bar` seleccionan columnas manualmente (`autoselectColumnsFromReport=false`, `axisBinding=y`, `useReportChart=false`); medidas, agregaciones y agrupaciones coinciden con los informes Summary y el [catálogo](FASE_4_ANALYTICS.json). El tablero sigue siendo `LoggedInUser`; no se ampliaron las carpetas ni se fijó un usuario privilegiado. |

**Cobertura:** Tooling API devolvió **661 líneas cubiertas y 9 no cubiertas: 661/670 = 98,66 %** para las 29 clases `HR_*` ejecutables. Se conciliaron sus identidades con `ApexClass` y se sumaron las líneas de `ApexCodeCoverageAggregate`, no los porcentajes individuales. Se excluyeron 32 clases `@isTest`, cuatro interfaces y seis triggers. Mínimo individual: `HR_DynamicSelector`, 92,42 %. `HR_OnboardingService` y `HR_TalentService`: 100 % cada una. Triggers por separado: 6/6 líneas, 100 %. `ApexOrgWideCoverage` y el BAT de tests informaron **74 % de toda la org**; el 85 % se superó en el proyecto, no en toda la Developer Edition.

**Límite de verificación:** no se ejecutó una sesión visual autenticada ni se activó Kanban para un usuario. `HR_Pipeline` y la etapa sí están desplegados; la preferencia personal se selecciona en Lightning como se indica en el contrato. No se crearon datos persistentes de demostración ni se habilitaron integraciones. Véanse el [cierre de proyecto](../PROGRESS.md) y el [inventario de arquitectura](../ARQUITECTURA.md).