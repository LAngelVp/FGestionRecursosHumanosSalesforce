# AS-IS: Core HR comercial en Salesforce

**Corte: Fases 10–12 verificadas en `ScrathPracticas`, API 68.** La unidad de operación es el expediente `HR_Employee__c`, que puede existir sin `User`. El líder con licencia actúa con su propia identidad; el empleado no recibe una sesión prestada. La [prueba de privacidad de acuses](specs/SPEC_FASE_10_PRE_PILOTO.md) comprobó la revocación en el servicio y en la lectura directa tras el traslado.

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
| Organización y expediente | Importador CSV administrativo de cuatro etapas, directorio por cursor y organigrama por niveles, expediente digital y Files. | CRUD, FLS y sharing; acceso al directorio no implica acceso a sueldo, banco ni disciplina. |
| Relaciones laborales | Contratos con ruta secuencial de aprobación, cambios salariales e historial, vencimientos, disciplina y evidencia en el acta. | Admin RH/Legal para disciplina. El correo externo no otorga derecho a aprobar anónimamente. |
| Vacaciones | Solicitud propia o de descendiente visible; PIN, saldo, festivos, decisión de jefe/RH, documento de aprobación. Bandas por país/antigüedad editables. | La política operativa activa prevalece sobre CMDT; no se recalculan derechos ya concedidos. |
| Ciclo laboral y activos | El alta por ATS crea tres `HR_Lifecycle_Task__c`; baja, tareas de salida, resguardos, devolución y responsiva. | No se crean `Task` estándar. Activos pendientes pueden impedir la baja. |
| Atención y cumplimiento | Helpdesk, cambio de datos aprobado con auditoría, políticas versionadas en PDF, constancia y responsiva. | El acuse operativo tiene OWD privado y lookup obligatorio al empleado. El servicio autoriza identidad y jerarquía; un handler de sharing concede o retira la lectura de la fila. El archivo histórico se conserva separado. Remitente opcional; la auditoría no demuestra entrega al buzón. |
| Talento | Vacantes, candidatos/CV, postulaciones, contratación, evaluación de desempeño y catálogo unificado de formación. | Inscripción propia requiere identidad ESS; no todas las operaciones de formación son delegadas. |
| Control y análisis | Branding, cuatro roles Core, bandas de vacaciones, festivos, contratos/alertas y opciones. El panel del checkout muestra siete métricas Core según el lector. | Se necesitan permisos nativos para asignar sets. Coste y ausentismo conservan sus informes, fuera del tablero comercial. |

**Instalados, apagados por defecto:** `HR_Enable_Attendance_Module__c` y `HR_Enable_Payroll_Module__c` son falsos en la base inicial. Kiosko y matriz requieren además la concesión del set de kiosko; nómina/periodos la del set de nómina. No se eliminan código, pruebas, jobs existentes ni registros al ocultarlos. Existen checador, geocercas, tablet, incidencias, cálculo sintético, recibos y transporte PAC/banco desactivado; no son integraciones productivas certificadas.

## Inventario en fuente

Raíz `force-app/main/default`, API 68. Se cuenta cada definición, no la carpeta contenedora. Las cifras históricas de componentes desplegados y las pruebas de la org tienen denominadores distintos.

| Métrica en fuente | Cantidad | Qué incluye |
|---|---:|---|
| Objetos de negocio | 43 | 18 privados, 23 controlados por maestro y 2 de lectura interna (`HR_Holiday__c`, `HR_Policy_Config__c`). Incluye dos objetos internos de seguimiento de la importación. |
| Tipos CMDT | 6 | Configuración, consultas, handlers, reglas fiscales, vacaciones e integraciones. |
| Custom settings | 1 | Setting protegido; total de definiciones de objeto: 50. `ContentVersion` es estándar, no otra cabecera personalizada. |
| Campos XML | 426 | 383 de negocio, 40 CMDT, 1 del setting y 2 en `ContentVersion`. |
| Registros CMDT | 514 | 248 de consulta, 164 de configuración, 72 rutas de runtime, 26 de vacaciones, 2 de nómina y 2 de integración. |
| Custom Labels | 535 | Valores de la colección; no se cuenta el contenedor. |
| Clases Apex | 136 | 64 ejecutables, 4 interfaces y 68 fuentes de pruebas (67 suites y una fábrica). |
| Métodos de prueba Apex | 150 | Métodos locales anotados; no incluye `@testSetup`. No equivale al total de `RunLocalTests` de la org. |
| Triggers | 21 | Un archivo por objeto con trigger. |
| Bundles LWC | 39 | 38 consumidores y `hrDesignSystem`, biblioteca CSS sin pantalla; 37 plantillas HTML. |
| Flows | 5 | Alta ATS, devengo, decisión de vacaciones, decisión contractual y cupo. |
| Permission sets | 8 | Cuatro roles Core más nómina, kiosko, fachada Guest y webhook; 9 custom permissions. |
| Páginas Visualforce PDF | 4 | Constancia, responsiva, aprobación de vacaciones y recibo de nómina. |
| Pestañas custom | 24 | 1 aplicación; 19 entradas en la barra comercial, incluidas Informes y Paneles estándar. |
| FlexiPages | 6 | Sucursal, departamento, puesto, empleado, turno y contrato. |
| Page layouts | 22 | Además, 22 compact layouts y 15 reglas declarativas de validación. |
| Tipos de informe | 6 | 9 informes y 1 dashboard dinámico. |

## Evidencia y límites

La [regresión final](specs/SPEC_FASE_12_PREPARACION_2GP.md) verificó 1845/1845 componentes, permisos código 0, 187/187 Apex, mínimo individual 90 % en 63 clases y 21 triggers al 100 %. Cobertura org-wide: 86 %. Ambos seeds sin escrituras. Las 17 pruebas UI cubren, entre otros, comportamiento de teclado, foco, contraste y CSV; no acreditan una auditoría WCAG integral con tecnología asistiva en Lightning autenticado. La prueba local de distribución separó 79 fixtures y conservó 1540 archivos de fuente.

La importación y la paginación se midieron con datos sintéticos, no con registros de clientes. No se han acreditado una beta 2GP con namespace, una instalación real en org virgen, entrega de correo externo, carga concurrente a escala ni homologación fiscal/bancaria. Antes de migrar, conciliar identidades y saldos, definir retención de Files y validar licenciamiento. No cargar expedientes reales en `ScrathPracticas`. Véanse el [roadmap](TO-BE.md), el [flujo operativo](FLUJO_OPERACION.md) y el [expediente de revisión externa](EXPEDIENTE_REVISION_EXTERNA.md).