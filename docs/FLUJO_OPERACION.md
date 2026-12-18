# Operación de RH de punta a punta

Guía de roles y disparadores para `ScrathPracticas`. El origen de cada paso es un registro Salesforce, no una copia en una hoja de cálculo. La [spec cerrada de Fase 5](specs/SPEC_FASE_5_UX_EMPRESARIAL.md) registra las capacidades desplegadas y sus pruebas.

```mermaid
flowchart LR
    E[Estructura y turnos] --> V[Vacante y postulaciones]
    V -->|Etapa Contratado| O[Alta y tres tareas]
    O --> C[Expediente y contrato]
    C --> A[Marcajes y ausencias]
    A -->|Cierre autorizado| N[Periodo y recibos]
    C --> T[Evaluación y formación]
    N --> P[People Analytics]
    V --> P
    A --> P
    T --> S[Seguimiento individual]
```

1. **Preparar estructura (RH).** Crear departamento, presupuesto y responsable; crear los puestos y sus bandas salariales. Asignar turno y modalidad. Una plaza autorizada da lugar a una vacante; guardar un departamento no contrata a nadie.
2. **Reclutar (RH).** Registrar vacante con jefe, plazas y fechas, candidato y postulación. Mover la etapa tras cada decisión. En la lista Pipeline, Kanban y su agrupación por Etapa son preferencias personales de Lightning.
3. **Incorporar (Flow).** Al entrar en Contratado, el Flow valida candidato y jefe, crea el empleado y vincula la postulación. Crea tres tareas: TI prepara accesos, RH valida expediente y el jefe organiza la bienvenida. Un fallo revierte el alta completa; reabrir el registro no repite tareas.
4. **Formalizar (RH).** Completar datos laborales y vínculo de usuario, añadir contrato, salario y vigencia; cargar el documento en Files privados del contrato. Activar y firmar solo tras la decisión real. La fecha y la evidencia de firma son diferentes del archivo adjunto. La baja exige fecha, no borrar el expediente.
5. **Operar (Empleado, jefe, RH).** El empleado registra entrada/salida sobre el turno asignado. Al solicitar vacaciones se comprueba rango y saldo; el jefe decide, después RH vuelve a comprobar el saldo bajo bloqueo. Solo la aprobación final consume días. El rechazo conserva la evidencia. La visibilidad de equipo requiere propiedad/sharing además de permisos de objeto.
6. **Liquidar (Nómina).** Abrir periodo y calcular con las reglas configuradas para país/ejercicio. Se consideran marcajes cerrados y vacaciones aprobadas sin contar dos veces el mismo día. El Batch produce recibos y conceptos; un proceso separado genera el PDF privado. Revisar totales, descargar prenómina y cerrar el periodo. Los conectores de prácticas continúan desactivados: cerrar no paga ni timbra.
7. **Desarrollar talento (Gerente, RH, Empleado).** El evaluador registra ciclo, objetivos, notas y plan para un empleado visible. RH publica el curso y cupo; el empleado se inscribe una vez, registra avance y termina la formación. Una nota de evaluación no produce un cambio salarial automático.
8. **Revisar resultados (lectores autorizados).** Informes y panel usan las filas visibles al lector. Consultar rotación de cohorte, ausentismo sobre marcajes clasificados, coste por departamento al cálculo, antigüedad y tiempo de contratación. Los registros sin la fecha necesaria no equivalen a cero días.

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

### Presentación de Fase 6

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