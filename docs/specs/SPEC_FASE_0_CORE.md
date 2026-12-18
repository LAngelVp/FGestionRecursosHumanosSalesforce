# Fase 0: contrato del framework

**Estado: CERRADA.** Destino: `ScrathPracticas`. No comprende pantallas, objetos de empleados, reglas fiscales reales ni conexiones externas. Se conserva el descriptor DX existente (API 68.0).

## Metadata contractual

Cada tipo es público y sus campos son configurables por el suscriptor. `DeveloperName` identifica unívocamente un registro dentro del tipo; los accesores estáticos no requieren SOQL. No depender de índices únicos en campos CMDT. Las listas de campos y filtros conservan Long Text de 1000 caracteres en XML. `getInstance()` puede truncarlos a 255; el selector rechaza cualquier resultado de 255 o más antes de construir SOQL. Una expresión más larga requiere otro diseño. Los campos obligatorios se validan también al compilar el plan.

| Tipo `__mdt` | Campos XML (sin omitir sufijo `__c` en el XML) |
|---|---|
| HR_System_Config | Config_Key Text(80), Config_Value Text(255), Numeric_Value Number(18,4), Boolean_Value Checkbox, Module Picklist(Core,Operacion,Nomina,Integraciones,Talento), Is_Active Checkbox |
| HR_Query_Config | Object_API_Name Text(80), Fields_CSV LongText(1000), Where_Clause LongText(1000), Order_By Text(255), Query_Limit Number(6,0), Is_Active Checkbox |
| HR_Runtime_Handler | Event_Key Text(100), Apex_Class_Name Text(80), Execution_Order Number(4,0), Is_Active Checkbox |
| HR_Payroll_Rule | Country_Code Text(5), Fiscal_Year Number(4,0), Rule_Type Picklist(ISR_TABLE,SOCIAL_SECURITY,PERCEPTION,DEDUCTION,BONUS), Concept_Code Text(40), Lower_Limit/Upper_Limit/Fixed_Fee Number(18,4), Rate_Percent Percent(5,4), Is_Active Checkbox |
| HR_Vacation_Policy | Country_Code Text(5), Min_Years/Max_Years Number(3,0), Entitled_Days Number(4,0), Vacation_Bonus_Percent Percent(5,2), Is_Active Checkbox |
| HR_Integration_Config | Provider_Key Text(60), Named_Credential Text(80), Endpoint_Path Text(255), Http_Method Picklist(GET,POST,PUT,PATCH), Timeout_Ms Number(6,0), Batch_Size Number(4,0), Apex_Provider_Class Text(80), Is_Active Checkbox |

Registros Core: `HR_System_Config.DefaultQueryLimit` fija el límite común, `HR_System_Config.AuditTarget` fija el API del destino de evidencia y `HR_Query_Config.CurrentUserById` permite consultar únicamente `User.Id` por bind. Para la prueba de permisos en scratch, `HR_System_Config.TestMinimumProfile` y `HR_Query_Config.ProfileByName` resuelven un perfil mínimo sin fijar su ID ni su nombre en Apex. No habrá handlers de negocio ni conectores activos hasta su oleada. No se asignan permisos anticipados.

## Contratos Apex

| Elemento | Contrato y fallo observable |
|---|---|
| HR_Exception | Excepción de dominio con mensaje procedente de Custom Label. |
| HR_ConfigService | `getDefaultQueryLimit(): Integer`, `getText(String): String`; rechaza configuración ausente, inactiva o inválida. |
| HR_DynamicSelector | `executeQuery(String, Map<String,Object>): List<SObject>`. Campos locales identificados con Describe; proyección CSV, conjunciones AND de `campo operador :bind` y orden por campos con ASC/DESC opcional. Sin relaciones, literales, subconsultas ni SQL libre. LIMIT positivo de metadata; `Database.queryWithBinds` en USER_MODE. |
| HR_IRuntimeHandler | `void execute(Map<String,Object> context)`; el mismo mapa pasa por toda la cadena. |
| HR_ITriggerHandler | Extiende HR_IRuntimeHandler; `handle(System.TriggerOperation,List<SObject>,List<SObject>)` recibe operación, nuevas y antiguas desde el adaptador `execute`. |
| HR_IPayrollCalculator | Extiende HR_IRuntimeHandler; `calculate(Decimal,HR_Payroll_Rule__mdt): Decimal` aplica la regla a la base. |
| HR_IIntegrationProvider | Extiende HR_IRuntimeHandler; `send(HttpRequest): HttpResponse` opera sobre una petición ya construida mediante Named Credential. |
| HR_RuntimeOrderComparator | Implementa `Comparator<HR_Runtime_Handler__mdt>`: orden numérico ascendente, desempate por DeveloperName. |
| HR_RuntimeDispatcher | `dispatch(String, Map<String,Object>)`; filtra activos por evento, ordena y ejecuta `Type.forName().newInstance()`. Evento sin registros: no-op. Clase ausente, no construible o incompatible: falla sin omitir el paso. |
| HR_TriggerDispatcher | `run(Schema.SObjectType)` solo en trigger; evento `API.OPERACION`, contexto `newRows`, `oldRows`, `newMap`, `oldMap`, `operation`. La fase 1 prueba la entrada desde un trigger real. |
| HR_AuditService | `changedFields(SObject,SObject,List<Schema.SObjectField>): List<String>` devuelve nombres, nunca valores. `append(List<SObject>)` admite solo filas nuevas del objeto AuditTarget, sin HTTP ni lectura; una sola inserción USER_MODE, procesa resultados y revierte el lote de evidencia si alguna fila falla. `isAppending` de solo lectura permite al trigger de fase 1 impedir escrituras directas. El constructor de la evidencia de empleado y el objeto físico pertenecen a la fase 1. |
| HR_TestDataFactory | `@isTest`: crea entradas sintéticas de cuenta, usuario de prueba y configuración transitoria; sin datos de negocio preexistentes. |

Etiquetas: `HR_GEN_ERR_CONFIG`, `HR_GEN_ERR_QUERY_NOT_FOUND`, `HR_GEN_ERR_INVALID_OBJECT`, `HR_GEN_ERR_INVALID_QUERY`, `HR_GEN_ERR_HANDLER_NOT_FOUND`, `HR_GEN_ERR_HANDLER_INVALID`, `HR_GEN_ERR_TRIGGER_CONTEXT`, `HR_AUD_ERR_APPEND`. Sin textos visibles en Apex. Identificadores de contrato y palabras de la gramática no son mensajes traducibles.

```mermaid
sequenceDiagram
    participant T as Trigger
    participant D as Dispatcher
    participant M as CMDT
    participant H as Handler
    participant S as Selector
    T->>D: objeto y operación
    D->>M: handlers activos del evento
    D->>H: execute(context) por orden
    H->>S: clave y binds
    S->>M: plan y límite
    S-->>H: lista bajo permisos del usuario
```

## Aceptación y pruebas

1. Verificar los seis tipos y sus campos, tipos de datos, registros y etiquetas contra XML; el deploy valida compatibilidad Metadata API.
2. Cubrir cada clase ejecutable con `*_Test`. Interfaces sin bytecode ejecutable se prueban mediante implementaciones en la suite. Excepción y fábrica se prueban también. Configuración ausente/inactiva, plan inválido y binds ausentes fallan sin devolver datos. Una consulta válida sin coincidencias devuelve una lista vacía. Buscar el usuario por identidad con `System.runAs`; probar una lectura denegada con privilegios mínimos.
3. Probar orden, empate, desactivación, evento ajeno y handlers defectuosos; no consumir consultas al resolver metadata. Verificar contrato de trigger fuera y dentro de contexto (la prueba con objeto RH real es puerta adicional de Fase 1).
4. Probar 200 entradas de auditoría en una sola inserción, sin filtrar valores; una fila inválida no deja un lote parcial. Sustituir solo el destino por un objeto estándar en pruebas, nunca en producción.
5. Cuatro BAT invocan `call sf`, resuelven el directorio desde `%~dp0`, propagan fallos y no solicitan entrada. `_verify_scratch.bat` acepta únicamente `ScrathPracticas` y requiere `Connected` en `sf org display` dirigido al alias. Consulta solo `OrganizationType` e `IsSandbox` del mismo destino. Admite Developer Edition, sandbox o scratch activa acreditada; deniega identidad, estado o respuesta ambiguos, y nunca enumera otras orgs. Usa el Node existente sin instalar software. Desplegar y ejecutar RunLocalTests con espera acotada; asignar permisos solo tras su despliegue en fase 1. Abrir el navegador no es un paso nocturno.
6. No cerrar hasta disponer de éxito final del despliegue y de los tests y cobertura Core >=90% (cada clase medible >=85%). Una comprobación local de sintaxis o estructura no equivale a ese resultado.

## Resultado de implementación

**CERRADA el 2026-12-17.** La consulta dirigida de `Organization` confirmó **Developer Edition**, `IsSandbox=false`; la CLI confirmó el alias exacto `ScrathPracticas` y `Connected`. El BAT de despliegue finalizó con éxito y el BAT de `RunLocalTests` informó `Passed`: 33 ejecutadas, 0 fallidas. Tooling API confirmó 146/152 líneas del Core (96,05 % ponderado). Selector: 92 %; dispatcher de triggers: 90 %; las otras cinco clases ejecutables: 100 %. `Org Wide Coverage`: 53 %, un indicador de toda la org, no la cobertura del Core. No se modificaron clases ajenas para elevarlo. Véase el [registro de progreso](../PROGRESS.md).