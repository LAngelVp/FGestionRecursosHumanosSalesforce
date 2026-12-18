# Progreso del HRIS Salesforce

Destino exclusivo: `ScrathPracticas`. Un archivo presente no equivale a un componente desplegado. Una fase se cierra con auditoría de fuentes, despliegue y pruebas de org satisfactorios; no se inicia código de la siguiente antes del cierre.

**Estado final (2026-12-17): Fases 0 a 4 CERRADAS.** Paquete acumulado `Succeeded` (550/550), cuatro permisos de negocio activos y `RunLocalTests` en verde (70/70). Cobertura de clases HR: **98,66 % ponderado**; org completa: **74 %**.

## Base documental

- [x] Diagnóstico: [AS-IS](AS-IS.md).
- [x] Objetivo: [TO-BE](TO-BE.md).
- [x] Diseño y registro: [Arquitectura](ARQUITECTURA.md).
- [x] Checklist y punto de reanudación.

El archivo solicitado `docs/copilot-instructions.md` no estaba presente. La referencia leída íntegramente es [el documento maestro disponible](instrucciones_copilot_sistema_rh_salesforce.md).

## Fase 0 | Framework

- [x] [Especificación previa y contratos](specs/SPEC_FASE_0_CORE.md).
- [x] Configuración DX existente validada, seis CMDT, 39 campos, cinco registros y ocho etiquetas.
- [x] Cuatro interfaces, siete clases Core y fábrica de pruebas implementadas.
- [x] Ocho suites escritas y ejecutadas: casos positivos, negativos, permisos, volumen, orden, redacción y rollback.
- [x] Cuatro scripts BAT no interactivos con alias fijo.
- [x] Auditoría local de fuentes, XML, correspondencia con el manifiesto y preflight de destino.
- [x] Despliegue en la org de prácticas verificada, RunLocalTests, cobertura Core >=90% y >=85% por clase medible, registro y cierre.

## Fase 1 | Núcleo RH

- [x] [Especificación de expediente, directorio y organigrama](specs/SPEC_FASE_1_CORE_HR.md).
- [x] Siete objetos, 46 campos, permisos, CMDT, triggers, handlers, app, ficha de contrato y tres LWC.
- [x] Tests de seguridad, cambios de empleado y volumen; prueba local del árbol con ciclos y huérfanos.
- [x] BAT de despliegue (187/187), asignación (cuatro permisos) y pruebas (39/39). Clases nuevas 95–100 %, triggers 100 %. Fase 1 cerrada.

## Fase 2 | Operación

- [x] [Especificación de asistencia, vacaciones y ESS/MSS](specs/SPEC_FASE_2_OPERACION.md).
- [x] Cuatro objetos, lookup de turno, políticas `TEST`, servicios, decisión, dos Flows y dos LWC.
- [x] Tests de saldo, bloqueo y repetición, horario, devengo masivo y segregación; no son una prueba de carga paralela.
- [x] BAT de despliegue 294/294 y pruebas 47/47; componentes Apex nuevos al 100 %. Fase 2 cerrada.

## Fase 3 | Nómina e integraciones

- [x] [Especificación de cálculo, timbrado, exportación y recibos](specs/SPEC_FASE_3_NOMINA_INTEGRACIONES.md).
- [x] Cuatro objetos, reglas sintéticas, Batch, Queueable, credenciales desactivadas, webhook, VF/Files, XLSX y consola.
- [x] Tests de cálculo masivo, duplicados, fallos externos, PDF privado sintético y `HttpCalloutMock`.
- [x] BAT de despliegue 420/420 y pruebas 60/60; clases nuevas 96–100 %. Fase 3 cerrada.

## Fase 4 | Talento y analítica

- [x] [Especificación de ATS, onboarding, desempeño, formación e indicadores](specs/SPEC_FASE_4_TALENTO_ANALYTICS.md).
- [x] Seis objetos de talento, lista `HR_Pipeline` con etapa agrupable, Flow de onboarding, dos LWC, cuatro report types, cinco informes y un dashboard dinámico. Kanban es una preferencia personal, no un ajuste desplegado por usuario.
- [x] Tests de 200 conversiones, 600 tareas, idempotencia, rollback, cuatro personas y cinco indicadores.
- [x] BAT de despliegue final 550/550, BAT de permisos con código 0 y BAT de pruebas 70/70. Cobertura de los dos servicios y dos triggers nuevos: 100 %.

## Evidencia histórica de Fase 0

**Fase 0 CERRADA.** El 2026-12-17 la consulta dirigida `SELECT OrganizationType, IsSandbox FROM Organization LIMIT 1` devolvió **Developer Edition**, `IsSandbox=false`, para `ScrathPracticas`. `sf org display` confirmó el alias exacto y `Connected`. Es la única org autorizada. La política anterior, exclusiva de scratch, explica el bloqueo histórico; no se ha cambiado el alias ni consultado otra org para esta verificación.

| Evidencia local | Resultado |
|---|---|
| Conversión oficial DX a Metadata API | Manifiesto con 20 componentes Apex (7 clases Core, 4 interfaces, 1 fábrica, 8 suites), 6 tipos y 5 registros CMDT. XML bien formado. |
| Auditoría de fuentes | 39 campos comprobados; las referencias Apex resuelven a ocho etiquetas. Un único `Database.queryWithBinds`, con límite desde metadata y `USER_MODE`. Inserciones por colección en USER_MODE. Sin SOQL inline, `SeeAllData=true` ni URLs en Apex. No hay triggers ni UI de negocio en Fase 0. |
| BAT de seguridad | La regla inicial bloqueó correctamente el destino no scratch. La regla autorizada posterior acepta el alias conectado y Developer Edition, rechaza un argumento de alias distinto antes de invocar `sf` y pasó cinco escenarios sintéticos de tipo de org. |
| Resultado remoto | Despliegue: código 0, componentes creados. `RunLocalTests`: `Passed`, 33 pruebas, 0 fallos. Cobertura de Fase 0: 146/152 líneas (96,05 %); todas las clases medibles >=90 %. El 53 % informado para la org completa no acredita un 85 % global. |

## Inventario final

| Área | Entrega acumulada |
|---|---|
| Datos y reglas | 21 objetos RH, seis CMDT, 194 campos (155 de negocio y 39 CMDT), 121 registros CMDT y 78 etiquetas. |
| Apex y UI | 29 clases ejecutables, cuatro interfaces, 31 suites y una fábrica de pruebas, seis triggers, ocho LWC, una app Lightning, 15 pestañas, una FlexiPage, una página Visualforce y un recurso estático. |
| Seguridad, operación y analítica | Cinco permission sets (cuatro de negocio asignados), cuatro custom permissions, tres Flows, dos colas, un grupo, dos Named Credentials desactivadas y una External Credential. Una lista ATS, cuatro tipos de informe, cinco informes y un dashboard, con una carpeta de informes y una de dashboards. |

**Cierre:** se contrastaron los cinco informes y el dashboard recuperados del destino con el catálogo SDD, sin consultar filas de RH. Las 29 clases de negocio y Core cubren 661/670 líneas (98,66 %); todas superan el 85 %. Los seis triggers cubren 6/6 por separado. El 74 % de la org no se presenta como cobertura del proyecto. Véanse la [evidencia de Fase 4](specs/SPEC_FASE_4_TALENTO_ANALYTICS.md) y el [inventario técnico](ARQUITECTURA.md).

**Siguiente archivo pendiente:** ninguno en las Fases 0–4. La selección Kanban personal y la visualización autenticada del tablero no forman parte de la evidencia automatizada. No se asignó `HR_Webhook_PS` ni se activaron conectores externos.