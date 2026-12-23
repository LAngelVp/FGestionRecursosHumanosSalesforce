# Progreso del HRIS Salesforce

Destino exclusivo: `ScrathPracticas`. Un archivo presente no equivale a un componente desplegado. Una fase se cierra con auditoría de fuentes, despliegue y pruebas de org satisfactorios; no se inicia código de la siguiente antes del cierre.

Las fases anteriores conservan sus propios contadores históricos. El cierre de calidad sigue a la Suite Core HR comercial publicada en `022ee2af395c725c5efa4fbc0fcc4399fcb9f44b`. Sus gates se ejecutan sobre una revisión nueva.

## Importador dinámico por esquema

El [mapeador de columnas](FLUJO_OPERACION.md#recorrido-operativo) permite elegir la entidad, descargar una plantilla completa o mínima y asignar encabezados propios a campos editables según FLS. La prevalidación detecta obligatorios faltantes y destinos duplicados; la descarga de resultados contiene solo fila y resultado. En el cierre local pasaron **23/23 pruebas UI** y la auditoría SLDS (37 plantillas, 16 tablas enmarcadas y 74 controles).

Ensayo de volumen ya realizado en `ScrathPracticas`: **200 empleados, 62 campos entre las cuatro entidades**, 2 lotes y 4 páginas. El tramo medido consumió **48 consultas SOQL, 20 sentencias DML y 2006 ms de CPU Apex**. La comprobación posterior encontró **0 residuos `PERF-VOL-`**, incluida la papelera. No se repitió el ensayo para este cierre.

Release final en `ScrathPracticas`: **1877/1877** componentes, permisos código **0** y **193/193** pruebas Apex. Cobertura: **98 %** en `HR_BulkImportService`, mínimo **90 %** en las 64 clases HR, 21 triggers al **100 %** y org **86 %**. Ambas pasadas del seed finalizaron sin escrituras. No fue necesaria una purga de versiones de Flow.

## Fase 12 | Preparación 2GP y accesibilidad (CERRADA)

Base Fase 11 publicada: `00b82779ce10cc4f67780d1b016662926db3713f`. La [especificación final](specs/SPEC_FASE_12_PREPARACION_2GP.md) documenta resolución de nombres, límites del selector, aislamiento de la distribución y pruebas de instalación/upgrade. La raíz productiva temporal excluyó 79 fixtures y conservó 1540 archivos fuente. No se accedió a Dev Hub ni a un suscriptor.

| Release final | Evidencia en `ScrathPracticas` |
|---|---|
| Despliegue y permisos | **1845/1845** componentes y código **0** en BAT 02. |
| Apex | **187/187**, mínimo **90 %** en **63** clases ejecutables HR; **21** triggers al **100 %**; org **86 %**. |
| Seed | Dos pasadas consecutivas con código **0**, ambas sin escrituras. |
| UI | **17/17**, 38 consumidores + biblioteca CSS, 37 plantillas, 15 tablas enmarcadas, 105 elementos de acción y 72 controles. |

## Fase 11 | Importador y volumen (CERRADA)

Base Fase 10 publicada: `c76988ee67ace921c5a4028f1d3daf1917187359`. La [especificación del importador](specs/SPEC_FASE_11_IMPORTADOR_ESCALABILIDAD.md) detalla importación administrativa con resultados por fila, auditoría idempotente y directorio/organigrama por cursor. Carga real aislada de 200 empleados: 2 lotes, 4 páginas, 26 SOQL, 20 sentencias DML, 604 filas DML y 736 ms de CPU Apex; sin residuos en la comprobación independiente. No certifica 10 000 empleados concurrentes.

BAT 01 **1842/1842**, permisos **0**, BAT 03 **184/184**, 62 clases HR con mínimo **90 %**, 21 triggers **100 %**, org **86 %**. Ambos seeds sin escrituras. UI **15/15**, SLDS y docs en verde.

## Fase 10 | Prepiloto (CERRADA)

Base publicada `610ec8cac0f65251b2decdb32df3518dfe3a665d`. El checkout y `ScrathPracticas` contienen avances de PIN 6–8, reglas por país, remitente organizativo, tablero Core, disciplina/Files y revalidación de constancias. La [especificación de Fase 10](specs/SPEC_FASE_10_PRE_PILOTO.md) distingue las revisiones de permisos:

- Antes de retirar CRUD del detalle: 1769/1769 componentes, permisos 0, 177/177 Apex, mínimo individual 88 % y dos seeds sin escrituras. La API filtraba la jerarquía, pero el objeto seguía siendo legible directamente por las dos personas.
- Con los permisos retirados: BAT 01 y 02 pasaron. BAT 03 terminó con código 100 en la creación legítima del primer acuse como empleado; el verificador no avanzó a BAT 05. No se restableció el permiso ni se usó acceso privilegiado para ocultar el fallo.
- Con maestro empleado: esquema y servicio intermedios desplegados sin los permisos operativos candidatos (1782/1782). En pruebas, el registro propio/delegado funciona y el servicio filtra la jerarquía. El release ordinario se revirtió en BAT 01: 177 aprobadas de 178, una fila de acuse visible directamente para cada gerente fuera de equipo con acceso al expediente, antes y después del traslado. No hubo asignación, cobertura ni seed finales. Se encontró un histórico real visible, sin escribirlo ni migrarlo. UI local: 14/14.

El candidato anterior fue reemplazado por un objeto independiente con OWD privado. Modelo verificado en dos APIs; despliegue **1810/1810**, permisos **0**, **181/181** pruebas, **61** clases con mínimo individual **90 %** y **21** triggers al **100 %**. Un histórico fue conciliado y la segunda pasada no escribió. No se generaron datos de estrés en esta fase.

El cierre completo pasó BAT 01/02/03/05/05 en `ScrathPracticas`, con **85 %** de cobertura de la org y `Presentacion verificada sin escrituras.` en ambas pasadas de seed. UI **14/14**, auditoría SLDS independiente y documentación verificadas. No se acredita recepción de correo externo ni una instalación en un suscriptor con namespace.

## Refactorización visual LWC | CERRADA

Base publicada: `bfb8b9f82322d3b0dac8575d845564d6b961f3b1`. El [sistema visual compartido](../force-app/main/default/lwc/hrDesignSystem/hrDesignSystem.css) es un módulo CSS nativo, no otra pantalla. Los 37 bundles anteriores lo importan; las seis fichas siguen delegando su vista en `hrRecordWorkspace`. Formación separa metadatos, cupo e inscripción; Configuración reúne el país en el encabezado y las acciones en una barra; Autoservicio reúne perfil e indicadores. Las consolas opcionales, formularios y el modal usan el mismo espaciado. No se modificaron backend, Custom Labels, wire adapters, reglas de validación ni `wizard.js`.

| Comprobación del 2026-12-22 | Resultado |
|---|---|
| Auditoría de frontend | 37 consumidores + 1 biblioteca CSS, 36 plantillas, 14 tablas enmarcadas y 70 controles. Se contrastaron 165 bindings de evento con la base; el diff de backend fue vacío. |
| Regresión local | 10/10 pruebas UI. Sin acciones de modal fuera del footer; se conservan pasos, foco, borradores y validaciones. |
| Layout en Chromium local | Formación, Configuración, perfil y modal a 320, 360 y 1280 px con datos sintéticos y controles base simulados. Sin desbordamiento horizontal en estos casos; en el catálogo, 6 px de alto para el progreso y 24 px de separación hasta el footer. La pill de estado conserva una palabra en una línea. No constituye inspección visual autenticada de Lightning. |
| BAT 01 y 02, `ScrathPracticas` | `Succeeded` **1759/1759**; permisos, código **0**. |
| BAT 03 | **173/173** aprobadas. **60** clases HR ejecutables, mínimo individual **88 %**; **20** triggers al **100 %**; cobertura org-wide **85 %**. |
| BAT 05 (dos pasadas consecutivas) | Código **0** en ambas: `Presentacion verificada sin escrituras.` |

## Cierre de calidad UI/UX | CERRADO

- [x] Regla permanente de cierre verificado e idempotencia; estándar SLDS y de validación en ambas instrucciones.
- [x] Auditoría de 37 bundles y 36 plantillas; un modal compartido con acciones de footer, indicador y validación por paso. Catálogo de reglas y 10 pruebas Node de estructura y comportamiento.
- [x] [AS-IS e inventario](AS-IS.md), [TO-BE](TO-BE.md), [arquitectura](ARQUITECTURA.md), [operación](FLUJO_OPERACION.md) y [expediente externo](EXPEDIENTE_REVISION_EXTERNA.md). Ningún controlador Apex modificado.
- [x] Verificación documental completa y BAT 01/02/03/05/05 sobre la misma revisión de metadata en `ScrathPracticas`.

| Gate del pulido, 2026-12-22 | Resultado |
|---|---|
| UI local | 10/10 pruebas Node; 37 bundles y 36 plantillas auditados. Incluye acciones exclusivamente en footer, navegación por pasos, campos autorizados, valores inválidos, foco, fechas y tabla de vacaciones. |
| Documentación local | 19 Markdown, 118 enlaces locales y 19 bloques Mermaid aceptados por los parsers de VS Code en Chromium local; inventario comparado con DX. |
| BAT 01 y 02 | `Succeeded` **1758/1758**; asignación de permisos código **0**. |
| BAT 03 | **173/173** aprobadas. **60** clases HR ejecutables, mínimo individual **88 %**; **20** triggers al **100 %**; cobertura org-wide **85 %**. |
| BAT 05 (ambas pasadas) | Código **0**, `Presentacion verificada sin escrituras.` en las dos ejecuciones consecutivas. |

La evidencia local de UI corresponde a estructura y servicios simulados; no se inspeccionó una sesión Lightning autenticada, un dispositivo físico ni un buzón externo. La publicación Git exige además contrastar el índice, el hash remoto efectivo y el árbol limpio; el identificador de un commit no se incorpora al propio contenido que identifica.

## Fase 9 | Suite Core HR comercial (CERRADA)

- [x] Bloque 1: [SDD de la ampliación](specs/SPEC_FASE_9_SUITE_CORE_COMERCIAL.md), modelo de cinco objetos, permisos, contratos, empaquetado y criterios de aceptación.
- [x] Bloque 2 en fuente: navegación ejecutiva y aislamiento de pestañas, switches apagados por defecto y vistas condicionales de portal, expediente y configuración. Control local: 19 entradas y cuatro pestañas opcionales exclusivas.
- [x] Bloque 3 en fuente y compilado: disciplina confidencial con Files; solicitudes propias/delegadas con resolución y auditoría; políticas, PDF, acuses y KPI; constancia/responsiva descargables y enviables al correo del expediente.
- [x] Bloque 4 en fuente y compilado: gestión de cuatro roles RH con autoprotección, CRUD de bandas operativas, precedencia sobre CMDT y consola organizada.
- [x] Bloque 5 en fuente: InstallHandler sin demo, 24 bandas MX y [guía de empaquetado Managed 2GP](GUIA_EMPAQUETADO_2GP.md). No se creó una versión ni se accedió a un Dev Hub.
- [x] Bloque 6: pruebas funcionales y de mínimos privilegios; seed idempotente; BAT 01, 02, 03 y 05 dos veces en `ScrathPracticas`; cobertura individual >=85 %, actualización de arquitectura y cierre con evidencia propia.

Evidencia intermedia: el primer despliegue rechazó un literal booleano localizado en la regla de publicación. Tras sustituirlo por un indicador numérico mantenido en servidor, BAT 01 devolvió `Succeeded` 1731/1731. Con el plan del seed incluido, la primera secuencia completa creó y verificó los datos de presentación y la segunda pasada no hizo escrituras.

**Cierre de la revisión final (2026-12-22):** BAT 01 `Succeeded` **1732/1732**; BAT 02 código **0**; BAT 03 **173/173** aprobadas. **60 clases HR** con mínimo individual **88 %**, **20 triggers** con mínimo **100 %** y cobertura org-wide **85 %**. BAT 05 dos veces, código **0** y `Presentacion verificada sin escrituras.` en ambas. La [arquitectura](ARQUITECTURA.md) describe los límites de acceso; la [especificación cerrada](specs/SPEC_FASE_9_SUITE_CORE_COMERCIAL.md) separa estos resultados de las operaciones 2GP no ejecutadas.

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

## Fase 5 | UX empresarial (CERRADA)

- [x] Bloque 1: [spec previa](specs/SPEC_FASE_5_UX_EMPRESARIAL.md) y [flujo de operación](FLUJO_OPERACION.md).
- [x] Bloque 2: 50 campos corporativos, cuatro auxiliares y FLS por persona. BAT 01 `Succeeded`; regresión 70/70.
- [x] Bloque 3: 21 layouts, 27 listas relacionadas, 21 compactos primarios, 42 asignaciones y 12 reglas. BAT 01: 709/709; regresión 70/70. Pruebas específicas de reglas en el bloque 5.
- [x] Bloque 4: directorio multifiltro, organigrama enriquecido y CRUD organizativo; contratos, firma auditada y Files.
- [x] Bloque 4: ESS/MSS, asistencia, vacaciones, comentarios independientes y PDF privado por destinatario.
- [x] Bloque 4: consola con periodo, KPI, monitorización de Batch, conceptos, PDF, cierre y exportación XLSX.
- [x] Bloque 4: evaluación editable hasta completar, cursos, cupo, seguimiento propio y navegación final.
- [x] Bloque 5: seed y BAT optativo. Compilación sin invocar el seed; controles de existencia y rollback en fuente.
- [x] Bloque 5: reglas, permisos, transiciones y filtros; BAT 01/02/03, cobertura, inventario y cierre.

Resultado final del Bloque 5: **858/858 componentes, 78/78 pruebas y mínimo 94 %** en clases HR. Se mantuvo la segregación de gerencia, empleado y nómina. La aceptación no incluye inspección visual autenticada ni ejecución del seed.

## Fase 6 | Operación avanzada (CERRADA)

- [x] [Especificación previa](specs/SPEC_FASE_6_OPERACION_AVANZADA.md), modelo, seguridad y gates de presentación.
- [x] Sucursales, lookups, relacionados, layouts, compacto, navegación y permisos.
- [x] Reset y validación privada de PIN, control de intentos, geocerca y kiosko supervisado. Regresión 82/82.
- [x] Solicitud propia/delegada con PIN, evidencia, notificación interna y PDF de aprobación. Jerarquía indirecta y rechazo del superior verificados.
- [x] Fotos, categorías, expediente protegido, preview y fichas de empleado/contrato; pruebas de aislamiento de Files aprobadas.
- [x] Alta ATS rápida, parser local sin red con PDF comprimido y fallback sin texto; transacción y deduplicación probadas.
- [x] Revisión de presentación en fuente: correos canónicos de candidatos, seis PIN individuales, selección de sucursal y jornada con comida. Máscara, teclado físico, doble envío, confirmación y limpieza ejercitados localmente con servicios simulados. Las seis filas de la [guía](FLUJO_OPERACION.md) coinciden con metadata.
- [x] Línea base previa al rediseño: BAT 01 1049/1049, BAT 02 código 0, BAT 03 85/85 y mínimo individual 94 %. No se reutiliza como acreditación del kiosko revisado ni de población.
- [x] BAT 01 `Succeeded`, 1077/1077 componentes; BAT 02 código 0; BAT 03 `Passed`, 88/88 pruebas, cero fallos. Las 36 clases HR ejecutables alcanzaron al menos 94 % y los nueve triggers, 100 %. Cobertura de toda la org: 81 %.
- [x] BAT 05, primera ejecución: `Presentacion creada y verificada.` Segunda: `Presentacion verificada sin escrituras.` Ambas con código 0 en `ScrathPracticas`. La [guía de presentación](FLUJO_OPERACION.md) identifica a los seis empleados con su sucursal y PIN demo verificado. No se realizó una prueba visual en tablet con GPS físico.

## Fase 7 | Operación empresarial (CERRADA)

- [x] [Especificación previa](specs/SPEC_FASE_7_POLITICAS_EMPRESARIALES.md). Consola de políticas por org y país, aprobación secuencial de contratos, salario e historial, clasificación y cierre de jornada, sanciones en nómina, Autoservicio delegado y seis fichas Lightning. Doce asignaciones de página verificadas en la app (Large y Small).
- [x] BAT 01 en `ScrathPracticas`: `Succeeded`, **1261/1261** componentes; BAT 02: código **0**.
- [x] BAT 03: **101/101** pruebas aprobadas. **41 clases HR ejecutables**, mínimo individual **94 %**; **12 triggers al 100 %**. Cobertura de la org completa **83 %**, distinta de la cobertura por clase del proyecto. Se probaron las dos fórmulas sobre líneas persistidas y el rechazo de correo tras un traslado de equipo.
- [x] BAT 05: tras el bloqueo inicial `PIN_ROUTE_MISMATCH`, se autorizó conciliar exclusivamente `EMP-DEMO-01` a `EMP-DEMO-06` con `DemoPins`. Primera corrida, código 0: `Presentacion verificada; politica base creada.` Segunda corrida, con el seed normal y código 0: `Presentacion verificada sin escrituras.` No se sustituyó la clave de la org ni se dejó habilitado el restablecimiento automático de PIN.

## Fase 8 | Suite comercial (CERRADA)

Base publicada de Fase 7 en `master`: `3028d7899bfdcd6c216b3e2f1c21d4233d85bbfb`. La [especificación de Fase 8](specs/SPEC_FASE_8_SUITE_COMERCIAL.md) y el [flujo de operación](FLUJO_OPERACION.md) documentan el alcance y las condiciones de activación. Único destino: `ScrathPracticas`.

| Gate del 2026-12-18 | Evidencia final |
|---|---|
| BAT 01 | Código 0, `Succeeded`, **1453/1453** componentes. |
| BAT 02 | Código 0. No asigna automáticamente el principal técnico de tablets ni autoriza al Guest sobre objetos RH. |
| BAT 03 | **114/114** pruebas, sin fallos; **49** clases ejecutables HR con mínimo individual **90 %**; **15** triggers al **100 %**. Org completa: **83 %**. |
| BAT 05 (primera corrida) | Código 0: `Presentacion verificada sin escrituras.` |
| BAT 05 (segunda corrida) | Código 0: `Presentacion verificada sin escrituras.` |

- [x] Formación y Cursos unificados; catálogo publicado, inscripción y gestión administrativa de calificaciones. Alta masiva de 200 empleados con 600 tareas RH, sin escritura en `Task`.
- [x] Dispositivo de sucursal fija, token único, revocación, bloqueo individual y cuatro marcajes. En Apex se probaron el endpoint con un principal mínimo y la fachada con un usuario sin CRUD de RH y transporte simulado. No se habilitó un sitio Guest, se aprovisionaron secretos ni se probó una flota física.
- [x] Festivos globales/locales, solicitudes médicas con archivo privado, cierre nocturno, matriz y decisiones de horas extra; resguardos, tareas de salida y bloqueo de baja.
- [x] Créditos a cuota y porcentaje, saldo limitado, extra aprobada e importes persistidos, branding fiscal en ambos controladores PDF y aviso de contrato sin duplicados al repetir el mismo día.

Las pruebas acreditan el paquete en la Developer Edition de prácticas. No acreditan la disponibilidad de un sitio público de un cliente, condiciones de licenciamiento, homologación fiscal ni concurrencia de 50 dispositivos.

### Revisión del kiosko: gateway Apex interno (CERRADA)

La tabla anterior corresponde al cierre original de Fase 8. Para esta revisión se ejecutó una batería nueva en `ScrathPracticas`, con `CI=true` y `SF_USE_PROGRESS_BAR=false`. La [guía de tres pasos](FLUJO_OPERACION.md) sustituye la configuración OAuth. No se borraron usuarios ni aplicaciones cliente ajenas al paquete.

| Gate del 2026-12-18 | Resultado de esta revisión |
|---|---|
| Generación de Fase 8 y `--check` | Correctos, sin diferencias tras la segunda pasada. Los cinco permission sets de negocio y operador permanecen sin cambios. El set Guest solo habilita la clase de fachada. |
| BAT 01 | Código 0, `Succeeded`, **1455/1455** componentes. Migración explícita de ocho componentes heredados del kiosko; los futuros despliegues normales no solicitan su borrado. |
| BAT 02 | Código 0. No asigna permisos de datos RH al invitado. |
| BAT 03 | **141/141** pruebas aprobadas; **49** clases ejecutables HR, mínimo individual **93 %**; **15** triggers al **100 %**; org completa **83 %**. |
| BAT 05, primera y segunda ejecución | Ambas código 0: `Presentacion verificada sin escrituras.` |

Las pruebas con `System.runAs` y usuario mínimo contrastan vinculación, revocación, PIN, geocerca, jornada completa, quinto marcaje, bloqueo por dispositivo, reducción de escrituras de última actividad, evidencia y proyección exacta sin callouts. El gateway privilegia solo consultas y escrituras fijas; el flujo interno sigue en `USER_MODE`. Las pruebas no equivalen a una sesión Guest real en un sitio publicado ni a una medición de concurrencia física.

## Fase 9 | Centro de control comercial (CERRADA)

Base: `0a31f116b426a4ebfc9a585843e1ef47c739d111`. La [especificación previa](specs/SPEC_FASE_9_CENTRO_CONTROL.md) y la [guía de instalación y primer arranque](FLUJO_OPERACION.md) distinguen el instalador sin seed del verificador exclusivo de prácticas.

| Área | Evidencia |
|---|---|
| Generación | `python scripts/metadata/phase9.py` y `--check` sin diferencias. Consultas, parámetros y etiquetas en metadata; accesos a los tres servicios nuevos solo en `HR_Admin_PS`. |
| Instalador de sandbox | 6/6 pruebas Node aprobadas con CLI simulada. Incluyen dos invocaciones del ejecutable con PATH aislado, comprobación del destino, administrador alternativo, rechazo de producción e instalación sin seed ni asignación duplicada. No se instaló en una org de cliente. |
| BAT 01 y 02 | `Succeeded` **1534/1534**, permisos código **0** en `ScrathPracticas`. El verificador ordinario desactiva expresamente la migración destructiva heredada y lee el JSON del despliegue. |
| BAT 03 | Código 0, `Passed`, **155/155** pruebas (100 %, cero fallos). **52** clases HR ejecutables con mínimo individual **87 %**; **15** triggers al **100 %**; cobertura global de la org **83 %**. |
| BAT 05, primera ejecución | Código 0: `Presentacion verificada sin escrituras.` |
| BAT 05, segunda ejecución | Código 0: `Presentacion verificada sin escrituras.` |

Arranque comprueba seis pilares. Los horarios de asistencia y vencimientos se administran por nombre reservado y cron de CMDT. Roles valida la identidad en servidor, protege el permiso propio y encola auditoría solo tras un cambio efectivo. Catálogos valida coordenadas, radios, turnos nocturnos, tolerancia y días laborales en `USER_MODE`.

**Límites de verificación:** no se publicó un sitio Experience ni se inspeccionó visualmente Lightning autenticado. El editor local señaló `LWC1072` en dos plantillas; la raíz y el anidamiento en disco son válidos y Metadata API compiló ambos bundles en el despliegue acreditado.

## Evidencia histórica de Fase 0

**Fase 0 CERRADA.** El 2026-12-17 la consulta dirigida `SELECT OrganizationType, IsSandbox FROM Organization LIMIT 1` devolvió **Developer Edition**, `IsSandbox=false`, para `ScrathPracticas`. `sf org display` confirmó el alias exacto y `Connected`. Es la única org autorizada. La política anterior, exclusiva de scratch, explica el bloqueo histórico; no se ha cambiado el alias ni consultado otra org para esta verificación.

| Evidencia local | Resultado |
|---|---|
| Conversión oficial DX a Metadata API | Manifiesto con 20 componentes Apex (7 clases Core, 4 interfaces, 1 fábrica, 8 suites), 6 tipos y 5 registros CMDT. XML bien formado. |
| Auditoría de fuentes | 39 campos comprobados; las referencias Apex resuelven a ocho etiquetas. Un único `Database.queryWithBinds`, con límite desde metadata y `USER_MODE`. Inserciones por colección en USER_MODE. Sin SOQL inline, `SeeAllData=true` ni URLs en Apex. No hay triggers ni UI de negocio en Fase 0. |
| BAT de seguridad | La regla inicial bloqueó correctamente el destino no scratch. La regla autorizada posterior acepta el alias conectado y Developer Edition, rechaza un argumento de alias distinto antes de invocar `sf` y pasó cinco escenarios sintéticos de tipo de org. |
| Resultado remoto | Despliegue: código 0, componentes creados. `RunLocalTests`: `Passed`, 33 pruebas, 0 fallos. Cobertura de Fase 0: 146/152 líneas (96,05 %); todas las clases medibles >=90 %. El 53 % informado para la org completa no acredita un 85 % global. |

## Inventario histórico de Fase 4

| Área | Entrega acumulada |
|---|---|
| Datos y reglas | 21 objetos RH, seis CMDT, 194 campos (155 de negocio y 39 CMDT), 121 registros CMDT y 78 etiquetas. |
| Apex y UI | 29 clases ejecutables, cuatro interfaces, 31 suites y una fábrica de pruebas, seis triggers, ocho LWC, una app Lightning, 15 pestañas, una FlexiPage, una página Visualforce y un recurso estático. |
| Seguridad, operación y analítica | Cinco permission sets (cuatro de negocio asignados), cuatro custom permissions, tres Flows, dos colas, un grupo, dos Named Credentials desactivadas y una External Credential. Una lista ATS, cuatro tipos de informe, cinco informes y un dashboard, con una carpeta de informes y una de dashboards. |

**Cierre:** se contrastaron los cinco informes y el dashboard recuperados del destino con el catálogo SDD, sin consultar filas de RH. Las 29 clases de negocio y Core cubren 661/670 líneas (98,66 %); todas superan el 85 %. Los seis triggers cubren 6/6 por separado. El 74 % de la org no se presenta como cobertura del proyecto. Véanse la [evidencia de Fase 4](specs/SPEC_FASE_4_TALENTO_ANALYTICS.md) y el [inventario técnico](ARQUITECTURA.md).

## Inventario final de Fase 5

| Área | Entrega acumulada verificada |
|---|---|
| Modelo | 21 objetos de negocio y seis tipos CMDT; 249 campos: 208 en negocio, 40 en CMDT y uno en `ContentVersion`. 188 registros CMDT y 196 Custom Labels. |
| Formularios y UI | 21 page layouts, 21 compactos primarios, 42 asignaciones de layout, 27 listas relacionadas en layouts y 12 reglas. Diez bundles LWC: ocho vistas y dos utilitarios. Una app, 16 pestañas custom más Informes/Paneles estándar, una FlexiPage, una página VF y un recurso SheetJS. |
| Apex y seguridad | 70 clases Apex: 31 ejecutables, cuatro interfaces, 34 suites y una fábrica. Ocho triggers, cuatro Flows, cinco permission sets, cinco custom permissions, dos colas y un grupo. Dos Named Credentials desactivadas y una External Credential. |
| Analítica | Una vista de lista ATS, cuatro tipos de informe, cinco informes y un dashboard dinámico, con sus carpetas restringidas. |

**Siguiente archivo pendiente:** ninguno en las Fases 0–5. El [seed opcional](../scripts/bat/05_seed_demo_data.bat) queda exclusivamente a decisión del operador. No se ejecutó, no se asignó `HR_Webhook_PS` y no se activaron conectores externos. La [spec cerrada](specs/SPEC_FASE_5_UX_EMPRESARIAL.md) conserva pruebas, alcance de verificación y límites operativos.