# AS-IS: Core HR comercial en Salesforce

**Corte: 2026-12-22, Fases 0 a 9 y pulido Lightning.** El sistema ya no es el proceso manual inicial. La unidad de operación es el expediente `HR_Employee__c`, que puede existir sin `User`. El líder con licencia actúa con su propia identidad; el empleado no recibe una sesión prestada. «Activo» significa disponible con los permisos, filas y configuración correspondientes, no habilitado para todos los usuarios de cualquier cliente.

```mermaid
flowchart LR
    Lead[Líder con licencia] --> Team[Equipo visible]
    HR[Administración RH] --> Control[Configuración RH]
    Team --> Person[Expediente sin licencia]
    Person --> Leave[Vacaciones delegadas]
    Person --> Help[Solicitudes RH]
    Person --> Ack[Acuses y documentos]
    HR --> Talent[Contratos y talento]
    Control -.-> Attendance[Asistencia opcional]
    Control -.-> Payroll[Nómina opcional]
```

## Qué se puede operar hoy

| Área | Operación actual | Frontera importante |
|---|---|---|
| Organización y expediente | Sucursales, departamentos, puestos, directorio, organigrama, expediente digital y Files. | CRUD, FLS y sharing; acceso al directorio no implica acceso a sueldo, banco ni disciplina. |
| Relaciones laborales | Contratos con ruta secuencial de aprobación, cambios salariales e historial, vencimientos, disciplina y evidencia en el acta. | Admin RH/Legal para disciplina. El correo externo no otorga derecho a aprobar anónimamente. |
| Vacaciones | Solicitud propia o de descendiente visible; PIN, saldo, festivos, decisión de jefe/RH, documento de aprobación. Bandas por país/antigüedad editables. | La política operativa activa prevalece sobre CMDT; no se recalculan derechos ya concedidos. |
| Ciclo laboral y activos | El alta por ATS crea tres `HR_Lifecycle_Task__c`; baja, tareas de salida, resguardos, devolución y responsiva. | No se crean `Task` estándar. Activos pendientes pueden impedir la baja. |
| Atención y cumplimiento | Helpdesk, cambio de datos aprobado con auditoría, políticas versionadas en PDF y acuse propio/delegado. Constancia y responsiva descargables o enviables. | Destinatario desde el expediente; la auditoría no demuestra entrega al buzón ni firma legal del trabajador. |
| Talento | Vacantes, candidatos/CV, postulaciones, contratación, evaluación de desempeño y catálogo unificado de formación. | Inscripción propia requiere identidad ESS; no todas las operaciones de formación son delegadas. |
| Control y análisis | Branding, cuatro roles Core, bandas de vacaciones, festivos, contratos/alertas y opciones. Informes y panel según el lector. | Se necesitan permisos nativos para asignar sets; hoy el dashboard mezcla métricas Core con coste y ausentismo. |

**Instalados, apagados por defecto:** `HR_Enable_Attendance_Module__c` y `HR_Enable_Payroll_Module__c` son falsos en la base inicial. Kiosko y matriz requieren además la concesión del set de kiosko; nómina/periodos la del set de nómina. No se eliminan código, pruebas, jobs existentes ni registros al ocultarlos. Existen checador, geocercas, tablet, incidencias, cálculo sintético, recibos y transporte PAC/banco desactivado; no son integraciones productivas certificadas.

## Inventario en fuente

Raíz `force-app/main/default`, API 68. Se cuenta cada definición, no la carpeta contenedora. Las cifras históricas de componentes desplegados y las pruebas de la org tienen denominadores distintos.

| Métrica en fuente | Cantidad | Qué incluye |
|---|---:|---|
| Objetos de negocio | 40 | 16 privados, 22 controlados por maestro y 2 de lectura interna (`HR_Holiday__c`, `HR_Policy_Config__c`). |
| Tipos CMDT | 6 | Configuración, consultas, handlers, reglas fiscales, vacaciones e integraciones. |
| Custom settings | 1 | Setting protegido; total de definiciones de objeto: 47. `ContentVersion` es estándar, no otra cabecera personalizada. |
| Campos XML | 415 | 372 de negocio, 40 CMDT, 1 del setting y 2 en `ContentVersion`. |
| Registros CMDT | 466 | 215 de consulta, 155 de configuración, 66 rutas de runtime, 26 de vacaciones, 2 de nómina y 2 de integración. |
| Custom Labels | 497 | Valores de la colección; no se cuenta el contenedor. |
| Clases Apex | 129 | 60 ejecutables, 4 interfaces y 65 fuentes de pruebas (64 suites y una fábrica). |
| Métodos de prueba Apex | 130 | Métodos locales anotados; no incluye `@testSetup`. No equivale al total de `RunLocalTests` de la org. |
| Triggers | 20 | Un archivo por objeto con trigger. |
| Bundles LWC | 38 | 37 consumidores y `hrDesignSystem`, biblioteca CSS sin pantalla. Se conservan 36 plantillas HTML, incluida la celda, y el utilitario JS sin plantilla. |
| Flows | 5 | Alta ATS, devengo, decisión de vacaciones, decisión contractual y cupo. |
| Permission sets | 8 | Cuatro roles Core más nómina, kiosko, fachada Guest y webhook; 9 custom permissions. |
| Páginas Visualforce PDF | 4 | Constancia, responsiva, aprobación de vacaciones y recibo de nómina. |
| Pestañas custom | 24 | 1 aplicación; 19 entradas en la barra comercial, incluidas Informes y Paneles estándar. |
| FlexiPages | 6 | Sucursal, departamento, puesto, empleado, turno y contrato. |
| Page layouts | 22 | Además, 22 compact layouts y 15 reglas declarativas de validación. |
| Tipos de informe | 4 | 5 informes y 1 dashboard dinámico. |

## Evidencia y límites

La [regresión de Fase 9](specs/SPEC_FASE_9_SUITE_CORE_COMERCIAL.md) verificó 1732/1732 componentes, 173 pruebas de org y mínimo individual 88 %. El [registro del pulido](PROGRESS.md) acredita su propia revisión. El auditor de plantillas y las pruebas Node validan estructura, límites y manejadores con datos sintéticos, no una captura visual de Lightning ni todos los lectores de pantalla.

No se han acreditado una beta 2GP con namespace, una instalación real en org virgen, entrega de correo externo, importación masiva de clientes, carga concurrente a escala ni homologación fiscal/bancaria. Antes de migrar, conciliar identidades y saldos, definir retención de Files y validar licenciamiento. No cargar expedientes reales en `ScrathPracticas`. Véanse el [roadmap](TO-BE.md), el [flujo operativo](FLUJO_OPERACION.md) y el [expediente de revisión externa](EXPEDIENTE_REVISION_EXTERNA.md).