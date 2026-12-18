# Fase 1: núcleo de recursos humanos

**Estado: CERRADA.** Requisito previo: [Core cerrado](SPEC_FASE_0_CORE.md). Destino único: `ScrathPracticas`, Developer Edition verificada. No importar identidades, salarios ni archivos reales. No activar Experience Cloud ni publicar archivos.

## Modelo y permisos

Catálogo de campos, nombres API y tipos conforme a la sección 5 del [maestro](../instrucciones_copilot_sistema_rh_salesforce.md). Todos los campos de dominio llevan `HR_` y `__c`. Matriz de implementación (además del campo estándar `Name`):

| Objeto | Campos | OWD y acceso |
|---|---|---|
| `HR_Department__c` | Code (clave externa única), Parent_Department (lookup propio), Manager (empleado), Cost_Center (texto), Is_Active (checkbox) | Private; Admin mantiene, el resto lee estructura compartida. |
| `HR_Position__c` | Code (externa), Department (lookup), Min_Salary/Max_Salary (moneda), Level (picklist) | Private; bandas salariales solo Admin/Nómina. |
| `HR_Employee__c` | Nombre autonumérico, User (lookup), First_Name, Last_Name, Email (único), Tax_ID (externo único), SSN (EncryptedText), Hire_Date, Termination_Date, Status (Activo/Inactivo/Licencia/Baja), Department, Position, Manager (lookups), Current_Salary (moneda), Bank_Account (texto protegido por FLS) | Private; Admin mantiene. Nómina lee los datos retributivos. Gerente/Empleado solo leen los campos de directorio y las filas que se les comparten. El lookup `HR_Shift__c` se incorpora en Fase 2, cuando exista la tabla destino. |
| `HR_Contract__c` | Employee (master), Contract_Type (Indeterminado/Determinado/Prueba/Honorarios), Start_Date, End_Date, Status, Signed_Date | ControlledByParent; Admin mantiene, Nómina lee. Files privados vinculados al contrato, sin enlaces públicos. |
| `HR_Salary_History__c` | Employee (master), Previous_Salary, New_Salary, Effective_Date, Reason (picklist), Approved_By (User) | ControlledByParent; solo Admin y Nómina autorizados a leer. Los cambios de salario generan historial masivo; no se atribuye aprobación humana por el mero hecho de editar. |
| `HR_Emergency_Contact__c` | Employee (master), Contact_Name, Relationship, Phone | ControlledByParent; acceso administrativo, no visible en directorio ni organigrama. |
| `HR_Audit_Log__c` | Object_Name, Record_Id, Action (CREATE/UPDATE/DELETE/APPROVE/PAYROLL_RUN/CALLOUT), Field_Changes_JSON (texto largo), Executed_By (User), Timestamp (DateTime) | Private; solo anexado desde el servicio, sin edición ni eliminación por la aplicación. La evidencia no incluye valores de salario, cuenta, SSN ni identificadores fiscales. |

`HR_Admin_PS`, `HR_Nomina_PS`, `HR_Gerente_PS`, `HR_Empleado_PS` no otorgan View All Data, Modify All Data ni View Encrypted Data. Las filas se distribuyen por propietario, jerarquía de roles alineada con la organización y compartición nativa explícita. El lookup Manager no otorga acceso por sí mismo. La asignación conjunta de los cuatro permisos se limita al usuario de instalación de prácticas, nunca como prueba de segregación. El test de permisos usa usuario de acceso mínimo y un solo conjunto funcional.

La [matriz de FLS](FASE_1_ACCESOS.csv) enumera los 46 campos: `r` lectura, `c` alta, `e` edición, `-` sin concesión. El acceso a campos obligatorios y master-detail lo determina la plataforma junto al CRUD del objeto. La app Lightning `HR_People` expone las pestañas de directorio, organigrama, empleados, departamentos, puestos y contratos; su disponibilidad no concede acceso a filas ni a Files.

## Contratos de ejecución

| Componente | Contrato |
|---|---|
| `HR_EmployeeTrigger`, `HR_EmployeeHandler` | Un único trigger en empleado, delegación a `HR_TriggerDispatcher.run`. `AFTER_INSERT`, `AFTER_UPDATE`, `AFTER_DELETE` configurados en `HR_Runtime_Handler__mdt`. `handle` procesa toda la lista; audita altas/bajas y cambios de estado, salario o cuenta; compara por Id, no por posición de iteración sobre mapas. Registra el historial de cada cambio salarial una vez por lote. Fallo de escritura crítica: rollback. |
| `HR_AuditLogTrigger`, `HR_AuditGuard` | Eventos BEFORE_INSERT/BEFORE_UPDATE/BEFORE_DELETE, despachados por metadata. Solo admite altas si `HR_AuditService.isAppending`; rechaza el resto con etiqueta. No existe bypass de pruebas o perfil. |
| `HR_DirectoryController` | Métodos de lectura cacheables `search(String, Id)` y `chart()`: siempre `List<SObject>`, campos mínimos de directorio, `USER_MODE`, límite desde CMDT; nunca devuelven columnas de salario, fiscalidad, banca o contacto privado. `search` acepta prefijo de apellido y departamento opcional, nunca nombres API o trozos de consulta. |
| `hrEmployeeDirectory` | Tabla SLDS, búsqueda por apellido y filtro de departamento, carga, error y estado sin resultados. |
| `hrOrgChart` | `lightning-tree` sobre empleados visibles, sin perder huérfanos de la ventana ni bloquearse con ciclos; se indica que la vista está limitada. |
| `hrEmployeeDocuments` | En página de contrato, `lightning-file-upload` con `recordId` y navegación a la lista relacionada de Files; CRUD/sharing nativos, sin URL pública. |

CMDT: planes `Directory`, `DirectoryDepartment`, `OrgChart` y lecturas acotadas para evidencias de prueba; las seis rutas de trigger anteriores. Parámetros de acción de auditoría y motivo de historial en `HR_System_Config__mdt`. Labels: familias `HR_EMP_HDR_*`, `HR_EMP_LBL_*`, `HR_EMP_BTN_*`, `HR_EMP_ERR_*`, `HR_ORG_HDR_*`, `HR_ORG_MSG_*`, `HR_AUD_ERR_*` para UI/errores; metadatos de objeto y campo conservan sus etiquetas nativas.

```mermaid
flowchart LR
    Cambio[Alta o modificación autorizada] --> Evento[Trigger único de empleado]
    Evento --> Runtime[Dispatcher y ruta CMDT]
    Runtime --> Diferencia[Nombres de campos modificados]
    Diferencia --> Evidencia[Inserción atómica de evidencia]
    Diferencia --> Historial[Historial si cambió el salario]
    Evidencia --> Bloqueo[Guardia de solo anexado]
    Vista[LWC directorio u organigrama] --> Selector[Selector bajo FLS y sharing]
```

## Puertas de aceptación

1. Validar relaciones/OWD, campos cifrados, FLS y referencias CMDT. Desplegar mediante el BAT, asignar los cuatro permission sets mediante BAT y verificar éxito final.
2. Pruebas reales de 200 empleados: altas, actualización salarial, cambio no crítico, baja y duplicados; comprobar número y clase de evidencias, historial y ausencia de valores sensibles. Rechazar alta directa, actualización y borrado de auditoría.
3. La búsqueda no devuelve empleados ajenos ni campos sensibles a un usuario de acceso mínimo con `HR_Empleado_PS`. Comprobar filtro por departamento y lista vacía. Verificar jerarquía con raíces, huérfanos y ciclos, y que Files solo se vincule al contrato actual.
4. `RunLocalTests` sin fallos y cobertura >=85% por clase nueva. No declarar cierre por mera conversión de archivos. Actualizar progreso y arquitectura con los resultados y las limitaciones de validación UI.

## Resultado

2026-12-17: despliegue `Succeeded` (187/187 componentes acumulados), cuatro permisos asignados mediante BAT. `RunLocalTests`: 39 pasadas, 0 fallidas. `HR_EmployeeHandler` 95 %; `HR_AuditGuard`, `HR_DirectoryController` y ambos triggers 100 %. Métrica org-wide: 57 %. El caso negativo de usuario sin acceso elevó el controlador de 83 % a 100 %. Sin IDs ni datos de autenticación en la evidencia.

La prueba remota cubre 200 altas, salarios, cambios no críticos y bajas, rechazo de duplicados, auditoría de solo anexado y segregación de filas/FLS. La prueba local de organigrama conservó raíz, subordinado, huérfano, ciclo y autorreferencia. La ficha de contrato activada usa `lightning-record-form` y `lightning-file-upload` con el `recordId` actual; metadatos y referencias desplegados. No se efectuó carga real de archivos ni inspección visual autenticada. En rutas de trigger, la ausencia de handlers activos ahora falla de forma cerrada; los eventos generales sin handlers siguen siendo no-op.