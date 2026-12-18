# Fase 3: nómina de prácticas e integraciones

**Estado: CERRADA.** Solo `ScrathPracticas`. La org no es fuente de legislación ni pasarela bancaria. No contactar proveedores reales, usar PII real ni poblar secretos; validar transportes con `HttpCalloutMock`. La activación operativa de un PAC o banco requiere contrato, URL/principal y reglas fiscales aprobados fuera de esta entrega de prácticas.

## Modelo y acceso

| Objeto | Campos XML, además del nombre |
|---|---|
| HR_Payroll_Period__c | HR_Frequency__c picklist (Semanal/Catorcenal/Quincenal/Mensual), HR_Start_Date__c, HR_End_Date__c, HR_Payment_Date__c, HR_Status__c (Abierto/Calculando/Calculado/Timbrando/Cerrado/Pagado/Error), HR_Total_Gross__c, HR_Total_Deductions__c, HR_Total_Net__c (moneda), HR_Job_Id__c, HR_Country_Code__c. Cabecera privada. |
| HR_Payroll_Receipt__c | HR_Payroll_Period__c master, HR_Employee__c lookup, HR_Worked_Days__c, HR_Total_Perceptions__c, HR_Total_Deductions__c, HR_Net_Pay__c, HR_Fiscal_UUID__c (externa única), HR_Stamp_Status__c (Pendiente/Timbrado/Error/Cancelado), HR_Error_Message__c, HR_Key__c (periodo/empleado, única). |
| HR_Payroll_Line__c | HR_Payroll_Receipt__c master, HR_Concept_Code__c, HR_Concept_Name__c, HR_Line_Type__c (Percepcion/Deduccion/Otros_Pagos), HR_Taxable_Amount__c, HR_Exempt_Amount__c, HR_Total_Amount__c. |
| HR_Integration_Log__c | HR_Provider_Key__c, HR_Direction__c (Outbound/Inbound), HR_Status_Code__c, HR_Request_Payload__c, HR_Response_Payload__c, HR_Success__c, HR_Related_Record_Id__c, HR_Event_Key__c única para deduplicar notificaciones. Registro privado; solo estado/correlación, no almacenar payload, credencial o cuenta bancaria en claro. |

Solo Admin/Nómina pueden operar en la consola; se requiere custom permission, CRUD, FLS y acceso de fila. Un usuario de webhook dedicado necesita otro permiso; no se asigna a los cuatro perfiles de negocio ni al instalador por defecto. Sin acceso de invitados.

El [diccionario de campos](FASE_3_MODELO.json) fija tipos, relaciones y nombres de clave. `HR_File_Id__c` vincula la versión privada de PDF para no regenerarla por repetición. SheetJS CE 0.20.3, distribución oficial `xlsx-0.20.3.tgz` (SHA-256 `8dc73fc3b00203e72d176e85b50938627c7b086e607c682e8d3c22c02bb99fe8`), se entrega como ZIP local con licencia Apache incluida. Se comprobó ida/vuelta de XLSX con importe numérico y texto de apariencia de fórmula que no se ejecuta.

## Contratos de cálculo y entrega

1. `HR_PayrollCalculationBatch` implementa `Database.Batchable<SObject>, Database.Stateful`. Inicio autorizado sobre periodo abierto, bloqueo y marca `Calculando` antes de encolar. Lote desde CMDT; claves únicas por empleado/periodo, sin recálculo duplicado. Selección de empleados, asistencia y ausencias aprobadas con `HR_DynamicSelector`, binds, USER_MODE y límite comprobado; si la ventana no cabe se rechaza la ejecución en lugar de producir nómina parcial como válida. `finish` no marca `Calculado` si hubo scopes fallidos; persiste totales y evidencia del cierre. Una ejecución fallida no autoriza dispersión.
2. `HR_IPayrollCalculator` resuelto por ruta CMDT del runtime. País sintético `TEST`, ejercicio de prácticas explícito. Salario mensual de referencia convertido a base diaria por divisor configurado. Días pagados según fechas con asistencia cerrada y vacaciones aprobadas, sin sumar dos veces la misma fecha ni exceder el periodo. Para el ejercicio configurado debe existir el conjunto de reglas aplicable, con percepción y deducción por tramo (límite inferior/superior, cuota fija y porcentaje). Redondeo monetario; sin tasas o importes fiscales en Apex. Si falta regla, denegar. No etiquetar el resultado como cálculo legal ISR/IMSS.
3. `HR_IntegrationService` construye peticiones desde `HR_Integration_Config__mdt`; `HR_IIntegrationProvider` usa Named/External Credential. Ruta relativa, método, timeout y tamaño desde metadata; ninguna URL o secreto en Apex. `HR_PayrollStampQueueable` realiza el callout antes de DML, procesa respuestas controladas, correlaciona y actualiza recibo, y registra resultado sin payload privado. PAC y dispersión se mantienen desactivados sin contrato efectivo. Sin reintentar un cargo incierto sin clave de idempotencia. Webhook `@RestResource(urlMapping='/hr/webhooks/v1/*')` exige el usuario autorizado, estructura conocida y registro único de evento; runtime para la acción permitida, nunca ejecutar un nombre de clase o evento arbitrario del body.
4. `HR_PayrollReceiptPDF` con controlador `with sharing`, textos por Custom Labels, selección por Id en USER_MODE. PDF privado vinculado mediante `ContentVersion.FirstPublishLocationId` al recibo tras cálculo/timbrado. No generar enlaces públicos. La prueba de persistencia usa Blob sintético porque Apex test no permite renderizado PDF real.
5. `hrPayrollConsole` usa componentes Lightning, esquema y etiquetas: seleccionar periodo, solicitar cierre, consultar estado real de `AsyncApexJob`, exportar las filas permitidas como `.xlsx` usando Static Resource SheetJS local con licencia, sin cargar scripts de CDN en el navegador. Fuente publicada y versión verificable; no sustituir el artefacto con un nombre engañoso ni instalar software ajeno.

## Configuración y pruebas

CMDT: planes para periodo, empleados, asistencia, ausencias, recibos, líneas y job; sistema para divisor, lotes, estados y claves de ruta; reglas de prueba para ejercicio/country; rutas para cálculo, transporte y notificación entrante; configuración de PAC y banco sin habilitar. Etiquetas `HR_NOM_*` y `HR_INT_*` para consola, PDF y errores. Un `HttpCalloutMock` no acredita interoperabilidad con un PAC real.

```mermaid
flowchart LR
    Consola[Periodo autorizado] --> Lock[Bloqueo y batch]
    Lock --> Base[Marcajes y ausencias]
    Base --> Reglas[Calculador dinámico CMDT]
    Reglas --> Recibos[Recibos y líneas privadas]
    Recibos --> PDF[PDF a Files]
    Recibos --> Cola[Queueable por proveedor]
    Cola --> NC[Named Credential]
    NC --> Log[Correlación y estado]
    Callback[Webhook autenticado] --> Log
```

Aceptación: pruebas positivas, negativas y bulk con 200 empleados, límites de ventana, bloqueo/repetición, tramo/periodo ausentes, respuesta HTTP válida/rechazo, webhook duplicado/no autorizado, recibo privado, contenido XLSX válido y protección de celdas de texto. Desplegar y correr los BAT, >=85 % por clase nueva. Separar pruebas con mocks y artefactos generados de servicios externos reales.

## Resultado

2026-12-17: `Succeeded`, 420/420 componentes acumulados. `RunLocalTests`: 60 aprobadas, cero fallidas. El Batch de cálculo obtuvo 98 %, el Queueable 96 % y las otras nueve clases nuevas 100 %. `Org Wide Coverage`: 72 %. Pruebas reales de DML, USER_MODE y Batch con datos transitorios; un scope de 200 empleados verificó que una fecha con asistencia y ausencia se paga una sola vez. PDF: controlador, vínculo privado y no duplicación de Files probados con bytes sintéticos; Salesforce no admite `getContentAsPDF` en contexto de test, incluida la transacción encadenada. No se afirmó renderizado visual.

Los dos Named Credentials y ambos registros de integración están desactivados. Los tests habilitan únicamente copias CMDT en memoria y usan `HttpCalloutMock`. La entrega/repetición del webhook se probó en `RestContext` de prueba, sin red externa. El conjunto Webhook no se asignó a ningún usuario persistente. El [acceso por persona](FASE_3_ACCESOS.csv) no concede lectura o escritura de payloads. La exportación probó el binario SheetJS local; no se probó una descarga desde un navegador autenticado.