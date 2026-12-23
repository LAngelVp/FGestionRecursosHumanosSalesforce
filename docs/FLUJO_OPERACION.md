# Operación de RH de punta a punta

Guía comercial de instalación y operación. Las verificaciones remotas de este proyecto se realizan exclusivamente en `ScrathPracticas`; los nombres del siguiente ejemplo son ilustrativos.

## Instalación limpia en un sandbox

Desde la raíz del proyecto, con Node y Salesforce CLI (`sf`) instalados, use un alias **ya autenticado** y un operador autorizado para desplegar metadata, consultar el usuario y asignar permisos. Para instalar y habilitar Administración RH al usuario conectado:

```bash
node scripts/install_client_sandbox.cjs --target-org SandboxCliente
```

Para un administrador distinto, añada `--admin-user` seguido de su **username Salesforce**, no de un alias ni de un correo alternativo. El [instalador](../scripts/install_client_sandbox.cjs) verifica `Organization.IsSandbox`, liga las operaciones al Id y usuario autenticados y comprueba la asignación al terminar. No acepta producción ni una Developer Edition no sandbox. Si el despliegue acaba pero la asignación falla, corrija licencia/permisos y repita: no se duplican asignaciones. No se piden credenciales por consola ni se imprimen datos de autenticación.

El comando despliega la metadata de `force-app`, incluidas sus configuraciones predeterminadas. **No ejecuta el BAT 05**, no crea registros demo, no inicializa datos operativos y no programa procesos. No use el verificador de releases de prácticas como instalador comercial. El país y las reglas de simulación no sustituyen la configuración laboral/fiscal que el cliente debe validar antes de operar.

## Primer arranque desde Configuración RH

**Ruta Core vigente.** El primer responsable necesita licencia, asignación de `HR_Admin_PS` y acceso nativo suficiente para gestionar asignaciones. Abra **Empresa y branding** y complete la política de país; después revise **Usuarios y roles RH**, **Políticas de vacaciones**, **Días festivos** y **Aprobación de contratos y alertas**. **Módulos opcionales** permite cambiar los switches de la política primaria. No es necesario activar relojes, configurar una tablet, programar un cierre de jornada ni abrir una nómina para crear y operar expedientes. En una instalación de fuentes no se ejecuta automáticamente `InstallHandler`; para distribución gestionada véase la [guía 2GP](GUIA_EMPAQUETADO_2GP.md).

**Herramientas heredadas del centro de control.** Las referencias siguientes a Arranque, catálogos e invitados describen herramientas del circuito opcional, montadas bajo **Módulos opcionales** con asistencia habilitada y su concesión. No son pestañas iniciales obligatorias del Core:

1. Abra **Recursos humanos → Configuración RH → Módulos opcionales** y, con el acceso de asistencia, revise **Arranque y automatizaciones**. **Inicializar espacio de trabajo** crea la política operativa ausente y programa cierre de asistencia y alertas con las expresiones de CMDT. No es el postinstalador 2GP. Repetir no crea más registros ni sobrescribe ajustes; el estado del semáforo no activa por sí solo funciones opcionales.
2. En **Sucursales y turnos**, cree o edite sucursales, geocercas y horarios. Las coordenadas se introducen en pareja; el radio se expresa en metros. Se admiten turnos que terminan al día siguiente. Seleccione los días laborales reales. Desactive una sucursal que ya no se utilice en vez de borrarla. Complete branding y reglas en la pestaña de política del país; festivos y tablets conservan sus propios paneles.
3. En **Usuarios y roles RH**, busque por nombre o correo, navegue por páginas y seleccione explícitamente a la persona. Las casillas modifican **asignaciones directas**: no quitan acceso heredado de un perfil o grupo. El operador necesita `HR_Manage_Enterprise` y autorización nativa de Salesforce para asignar ese set al usuario. No se concede `Manage Users`, `Modify All Data` ni una excepción a `USER_MODE` para eludir estas restricciones. Nadie puede retirarse su propio `HR_Admin_PS` desde el panel. Tras un cambio se encola la evidencia de alta/baja en una transacción separada; «encolada» no equivale a «ya persistida». Una licencia incompatible requiere otro usuario o una licencia adecuada, no más FLS.
4. En **Invitados de Experience**, solo se ofrece el set de una clase del kiosko, nunca un rol interno. Si no existe asignación directa pero el perfil del invitado tiene acceso a `HR_PublicKioskService`, el semáforo también puede indicar **Listo**. Si Salesforce no permite asignar un set al Guest, use los tres pasos guiados de Experience. No conceda acceso a objetos RH. La comprobación no publica el sitio, no certifica el resto de los permisos de un perfil y no sustituye la prueba física en una tablet.
5. Cada tarjeta de automatización muestra estado, expresión de CMDT, próxima ejecución y zona del horario existente. **Pausar** elimina solo la programación identificada por el nombre reservado del proceso RH: no cancela un Batch de negocio que ya esté en marcha. **Activar** vuelve a programar con la expresión configurada y la zona horaria del operador. Si una expresión vigente difiere, revise antes de pausar y activar. No reutilice los nombres de estos dos jobs para procesos externos. El envío periódico de recibos sigue siendo una operación separada y no se activa al inicializar.

El semáforo comprueba filas visibles al operador. **Pendiente** indica que no encontró el requisito; **Requiere revisión** cubre preparación parcial, disparidad de horarios o imposibilidad de verificar una lectura. No amplíe permisos globales solo para obtener seis indicadores verdes. Consulte los [gates de entrega](PROGRESS.md) para distinguir la regresión real del ensayo local del instalador.

**Evidencia histórica del centro de control anterior a la ampliación comercial:** 1534/1534 componentes y 155/155 pruebas en `ScrathPracticas`. El instalador de sandbox no ejecuta el seed y sus 6 pruebas usan CLI simulada. Para la revisión vigente consulte los [gates por entrega](PROGRESS.md) y el [inventario real](AS-IS.md).

## Recorrido operativo

**Carga por CSV con mapeador.** En Configuración RH → Importación masiva, elegir sucursales, departamentos, puestos o empleados. Ese orden facilita una carga inicial, pero cada entidad se puede importar por separado si sus referencias ya existen. Descargar la plantilla completa o la de solo obligatorios, o cargar un CSV con encabezados propios. Conservar los códigos externos como texto para no perder ceros iniciales.

Revisar el mapeo sugerido por nombre API, etiqueta o alias. Asignar cada obligatorio una sola vez e ignorar las columnas que no se actualizarán. Los opcionales vacíos o no mapeados conservan sus valores anteriores. Prevalidar, revisar las filas con error e importar las válidas. Las muestras sensibles se ocultan y el CSV de resultados contiene solo la fila y su resultado. El [registro del ensayo en prácticas](PROGRESS.md#importador-dinámico-por-esquema) detalla la medición con 200 empleados y 62 campos, sin datos de estrés residuales.

**Correo y acceso.** En Empresa y branding, informar el remitente opcional por país y revisar el indicador. La dirección debe estar verificada y disponible para el actor; el envío tiene como destinatario el expediente, no una dirección elegida en la pantalla. Esc cancela el modal y limpia el PIN; Tab conserva el recorrido nativo. En Formación, al cerrar asistentes se vuelve al control de apertura. No dar por recibida una carta sólo porque Messaging la aceptó.

El origen de cada paso es un registro Salesforce, no una copia en una hoja de cálculo. La [spec de Fase 5](specs/SPEC_FASE_5_UX_EMPRESARIAL.md) conserva la evidencia histórica de ese flujo.

```mermaid
flowchart LR
    E[Estructura y sucursales] --> V[Vacante y postulaciones]
    V -->|Etapa Contratado| O[Alta y tres tareas RH]
    O --> C[Expediente y contrato]
    C --> A[Vacaciones delegadas y helpdesk]
    C --> D[Acuses, cartas y resguardos]
    C -.-> Clock[Asistencia opcional]
    Clock -.-> N[Nómina opcional]
    C --> T[Evaluación y formación]
    N --> Optional[Informes opcionales]
    V --> P[People Analytics Core]
    A --> P
    T --> S[Seguimiento individual]
```

1. **Preparar estructura (RH).** Crear sucursal, departamento, presupuesto y responsable; crear puestos y sus bandas salariales. La modalidad es independiente del turno; éste no es requisito Core. Una plaza autorizada da lugar a una vacante; guardar un departamento no contrata a nadie.
2. **Reclutar (RH).** Registrar vacante con jefe, plazas y fechas, candidato y postulación. Mover la etapa tras cada decisión. En la lista Pipeline, Kanban y su agrupación por Etapa son preferencias personales de Lightning.
3. **Incorporar (Flow).** Al entrar en Contratado, el Flow invoca el servicio que crea el empleado y vincula la postulación. Crea tres tareas `HR_Lifecycle_Task__c` (TI, RH y gerente), no `Task` estándar. Un fallo revierte el alta completa; reabrir el registro no repite tareas.
4. **Formalizar (RH).** Completar datos laborales y vínculo de usuario, añadir contrato, salario y vigencia; cargar el documento en Files privados del contrato. Activar y firmar solo tras la decisión real. La fecha y la evidencia de firma son diferentes del archivo adjunto. La baja exige fecha, no borrar el expediente.
5. **Operar sin licencia de empleado.** En Autoservicio, el líder elige al beneficiario, completa tipo, rango y justificante cuando corresponda; revisa el paso y confirma con el PIN individual. La aprobación final vuelve a comprobar saldo bajo bloqueo. Rechazar exige motivo y no consume días. La visibilidad del equipo requiere sharing además de permisos.
6. **Liquidar sólo con el add-on de nómina.** Abrir periodo y calcular con las reglas de país/ejercicio. Se consideran marcajes cerrados y vacaciones aprobadas sin contar dos veces el mismo día. El Batch produce recibos y conceptos; un proceso separado genera el PDF privado. Los conectores de prácticas continúan desactivados: cerrar no paga ni timbra.
7. **Desarrollar talento (Gerente, RH, Empleado).** El evaluador registra ciclo, objetivos, notas y plan para un empleado visible. RH publica el curso y cupo; el empleado se inscribe una vez, registra avance y termina la formación. Una nota de evaluación no produce un cambio salarial automático.
8. **Revisar resultados (lectores autorizados).** People Analytics RH muestra plantilla activa por departamento y sucursal, rotación, antigüedad, contratación, solicitudes y activos asignados con las filas del lector. Ausentismo y coste permanecen en informes opcionales independientes. Los registros sin la fecha necesaria no equivalen a cero días.

```mermaid
sequenceDiagram
    participant E as Empleado
    participant J as Jefe
    participant R as RH
    participant N as Nómina
    E->>J: Solicitud con fechas y saldo validado
    J->>R: Decisión favorable del jefe asignado
    R->>R: Bloquear saldo y confirmar decisión
    R-->>E: Resultado y saldo actualizado
    N->>N: Calcular periodo y revisar conceptos
    N-->>E: Recibo privado autorizado
```

Ante un error, revisar el registro, el estado, los campos requeridos, CRUD/FLS y el acceso de fila antes de repetir. No añadir permisos globales, publicar Files ni ejecutar el seed para corregir un fallo de acceso.

### Solicitudes, políticas y cartas

1. **Solicitudes RH:** seleccionar empleado, tipo, detalle y valor propuesto cuando corresponda. RH revisa la solicitud y resuelve una sola vez. La aprobación de domicilio/teléfono/correo actualiza el campo permitido y registra evidencia; el rechazo no cambia el expediente. Desde la constancia aprobada se puede emitir el documento.
2. **Políticas:** RH publica una versión con PDF. El líder selecciona política y empleado, comprueba los datos del acuse y pasa a confirmación con PIN. Un acuse propio usa la identidad del operador. La clave única impide duplicar un acuse por persona y versión; el KPI usa plantilla activa visible.
3. **Expediente:** desde Documentos se descarga o envía constancia/responsiva al correo registrado. Salario es opcional, sujeto a FLS. En disciplina, Admin RH/Legal registra el acta y adjunta evidencia **al acta**. En Activos, completar serie, condición, valor y devolución; no vincular evidencia disciplinaria al archivo general del empleado.
4. **Captura:** en los modales del producto, Cancelar/Anterior/Siguiente/Guardar están en el pie. Un error impide avanzar y enfoca el primer control inválido; volver conserva los datos del paso excepto el PIN. Los textos son Custom Labels. Ejemplos: RFC a mayúsculas, identificadores con ceros iniciales como texto, pago no anterior al cierre, fin no anterior al inicio y motivo obligatorio de al menos diez caracteres. En **Políticas de vacaciones** guardar los borradores de la tabla juntos; corregir filas que se solapen antes de repetir.

La política de interfaz para PIN es de 4 a 8 dígitos; la metadata anterior del servidor exige entre 6 y 12. Con estos valores sólo coinciden de 6 a 8. Para un piloto, inventariar la compatibilidad y acordar renovación individual antes de adoptar la nueva pantalla; no se han rebajado controles del servidor ni migrado credenciales.

### Presentación histórica de Fase 6 (asistencia opcional)

La tabla contiene los seis empleados demo cuya asignación de PIN verificó el [BAT de población](../scripts/bat/05_seed_demo_data.bat) en `ScrathPracticas`. La primera ejecución creó y verificó la presentación; la segunda comprobó los mismos datos sin escrituras. No es necesario repetir la carga antes de probar el kiosko. El BAT vincula al usuario conectado exclusivamente al director del fixture; no sustituye identidades, borra datos, calcula nómina ni activa proveedores. Véase la [evidencia de cierre](PROGRESS.md).

| Código demo | Empleado sintético | Sucursal | PIN solo demo |
|---|---|---|---|
| EMP-DEMO-01 | Elena Vega del Río | Matriz | `1001` |
| EMP-DEMO-02 | Mauricio Santos Prado | Matriz | `1002` |
| EMP-DEMO-03 | Gabriela Luna Ortega | Sucursal Norte | `1003` |
| EMP-DEMO-04 | Lucía Robles Solís | Matriz | `1004` |
| EMP-DEMO-05 | Andrés Cano Ruiz | Sucursal Norte | `1005` |
| EMP-DEMO-06 | Sofía Marín Flores | Sucursal Norte | `1006` |

1. Abrir **Kiosko Checador** en una sesión supervisada autorizada con acceso a las filas. Seleccionar una sola sucursal. Matriz (`SUC-MTZ`): 19.43261, -99.13321; Norte (`SUC-NTE`): 19.49891, -99.13992. Ambas geocercas demo tienen 200 m de radio. Permitir ubicación cuando la sucursal lo requiera; no desactivar la geocerca para hacer pasar un intento.
2. Introducir el PIN en el teclado de pantalla o en el físico y pulsar **Aceptar**. El Toast identifica a la persona, el evento y la hora local de la sucursal. Repetir durante la jornada para salida a comer, regreso de comer y salida. Un quinto intento no reabre la jornada. Los cierres históricos sin comida siguen computando la diferencia entre entrada y salida.
3. En **Autoservicio**, el líder elige a un descendiente visible y se usa el PIN del beneficiario. La decisión final corresponde a un actor autorizado distinto del solicitante. El PDF de una solicitud aprobada está restringido; la muestra histórica no representa una firma humana ni un aviso entregado.

Los seis PIN son públicos **solo** para estas identidades sintéticas. Para empleados preexistentes con un verificador antiguo, RH debe restablecer el PIN individualmente para habilitar búsqueda sin código. No se puede deducir un índice nuevo del verificador anterior. No registrar PIN reales ni habilitar trazas con datos sensibles.

**Vigencia de la tabla:** al cierre de Fase 7 se conciliaron los seis PIN sintéticos con el catálogo. La política base quedó inicializada y una segunda ejecución del seed normal verificó las seis asignaciones sin escrituras. Consultar la [evidencia de cierre](PROGRESS.md).

### Operación empresarial

1. **Configuración RH.** Administración RH elige el país y guarda la política de la empresa (la org). La sucursal puede establecer su país; en su ausencia aplica el país base de CMDT. El descuento y el correo están desactivados de origen. La habilitación de sanciones y su importe corresponden al cliente y deben validarse con su área laboral antes del uso real.
2. **Contratos.** En la ficha de un borrador, RH confirma la propuesta salarial y la ruta. Los adicionales pueden retirarse antes del envío. Una vez enviado, solo el usuario de la primera etapa pendiente puede decidir. Una dirección externa recibe un aviso, no un enlace de aprobación anónima: RH puede reasignar la fila a un usuario con identidad verificada y dejar motivo. La última aprobación actualiza salario e historial. Un rechazo no actualiza salario.
3. **Asistencia y nómina.** En Autoservicio o kiosko, el servidor decide cuál de las cuatro marcas procede. La tabla distingue tiempos de comida, horas netas y excepciones. En Configuración RH se puede activar el cierre automático o ejecutar el cierre de jornadas vencidas. La reconciliación revisa los dos días locales anteriores y no crea faltas anteriores a la creación de la política. Un corte de operación de más de dos días requiere revisión. Nómina muestra la deducción como concepto independiente en consola, PDF y hoja de conceptos de Excel.
4. **Mi equipo.** El líder selecciona al subordinado, incluso sin usuario Salesforce. El envío del PDF vacacional exige solicitud aprobada y usa el correo del expediente. Para nómina, la acción registra una solicitud: no descarga el recibo para el líder. RH/Nómina procesa los pendientes o programa su procesamiento con una identidad autorizada. El trabajador revalida pertenencia y permiso, coteja archivo, periodo y empleado, y registra si Salesforce aceptó el mensaje. Ningún marcador acredita entrega final al buzón.

### Suite comercial: Fase 8

**Formación y Cursos.** La app tiene una sola entrada de formación. Catálogo muestra cursos publicados o en impartición, cupo, fechas y modalidad. El empleado se inscribe una vez y consulta **Mis inscripciones**. En **Administrar cursos**, RH crea y publica, selecciona un curso y gestiona sus inscritos y calificaciones. «En impartición» describe el curso, no el avance particular del empleado.

**Calendario, matriz y nómina.** En Configuración RH seleccione el país y registre los festivos activos. Sin sucursal aplican a toda la empresa en ese país; con sucursal solo aplican allí. Si coinciden, vacaciones descuentan la fecha una sola vez. El contador del modal muestra días naturales del rango, no los días descontados del saldo. Un festivo por sí solo no genera falta. La incapacidad admite folio IMSS y justificante PDF/JPEG/PNG: la validación del PIN, extensión, contenido y tamaño ocurre antes de aceptar la solicitud y el archivo privado.

En la **Matriz de incidencias**, seleccione fecha inicial, ventana de 7 o 15 días y filtros. Gerencia solo opera sobre descendientes visibles. Una celda vacía no es una falta. El cierre usa la fecha local del turno, incluidos turnos nocturnos; la salida calcula horas extra sobre tiempo neto. Para justificar o decidir horas extra se exige motivo. Nómina lee solo horas aprobadas; no se modifican desde la matriz las marcas registradas como liquidadas por el cálculo de Fase 8.

En la ficha del empleado, **Créditos y descuentos** permite a RH/Nómina registrar vigencia, cuota fija o porcentaje de la base salarial del periodo y saldo opcional. Al liquidar se genera una línea por concepto; el cobro no supera el saldo. La percepción de extra utiliza salario diario, duración del turno y factor de la política. La razón social, RFC, registro IMSS y domicilio se editan por país; no hay datos fiscales de una empresa real precargados. Los PDF ya emitidos no se regeneran. Los conceptos y reglas fiscales de prácticas no sustituyen validación laboral, fiscal ni timbrado oficial.

**Ciclo laboral.** El alta crea tareas de TI, RH y gerente en el objeto de ciclo laboral. Las actividades históricas de Salesforce no se borran ni migran. Desde **Activos y ciclo laboral** RH registra resguardos, actualiza tareas e inicia el proceso de baja. Devuelto o dañado/extraviado exige fecha de resolución. Una asignación pendiente bloquea la baja definitiva, también fuera de la ficha. Para alertas de contrato, configure el usuario de RH, las notificaciones internas y los días de aviso (iniciales: 30, 15 y 5), y ejecute o programe la revisión. El jefe recibe campana si tiene usuario; no se inventa una identidad para un empleado sin licencia.

### Activación de tablets en Experience Cloud

1. **Publicar el componente.** En Experience Builder, añadir **Kiosko checador** a la página HTTPS prevista. En **Configuración RH → Módulos opcionales**, usar el gestor de roles opcional, seleccionar **Invitados de Experience** y asignar `HR_Kiosk_Guest_PS` al invitado de ese sitio si la org lo admite. Si lo impide, el administrador del sitio puede habilitar únicamente `HR_PublicKioskService` en el perfil invitado. No conceder acceso a `HR_TabletGateway`, objetos, campos o filas de RH. Publicar según el procedimiento del cliente; no se requiere una sesión Salesforce en la tablet.
2. **Vincular la tablet.** En **Configuración RH → Módulos opcionales → Dispositivos kiosko**, RH registra una tablet y su sucursal activa. Copiar el token que se muestra una sola vez. En el navegador gestionado, abrir la página, introducirlo y confirmar que aparece la sucursal correcta. Si la política activa GPS, configurar coordenadas y radio positivo y permitir ubicación precisa. La sucursal nunca se elige desde la página pública.
3. **Probar y operar.** Introducir el PIN en la sucursal autorizada. Verificar Entrada, Salida a comer, Regreso de comer y Salida; el quinto intento no reabre la jornada. Verificar también el rechazo fuera de radio y, con una tablet de prueba, tras revocarla en RH. **Desvincular tablet** solo elimina el token local. Ante pérdida o copia, revocar en RH y emitir uno nuevo; no reactivar el token comprometido.

El navegador conserva solo el token portador en el almacenamiento local de ese origen. El PIN no se almacena. No activar trazas que capturen credenciales. El GPS del navegador y el token no acreditan identidad física del hardware. La pestaña interna de Salesforce conserva el selector de sucursal y `USER_MODE`.

**Actualización desde el puente anterior:** para una instalación que aún contenga los ocho metadatos de transporte heredados, ejecutar una sola vez el BAT 01 con `HR_RETIRE_KIOSK_TRANSPORT=1`. Los manifiestos de migración solo enumeran componentes del paquete; los despliegues normales no aplican borrados. No se eliminan usuarios, aplicaciones cliente, sesiones ni secretos creados por terceros. Revisar por separado posibles credenciales de un cliente que ya no se utilicen.

La [evidencia de aceptación](PROGRESS.md) distingue la prueba Apex bajo usuario mínimo de la prueba física en el sitio publicado. Validar licenciamiento, administración del navegador y carga real antes del uso comercial.