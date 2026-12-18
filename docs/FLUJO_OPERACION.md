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

### Datos de prácticas opcionales

El operador puede ejecutar [05_seed_demo_data.bat](../scripts/bat/05_seed_demo_data.bat) desde Windows. Requiere el alias conectado y verificado, el permiso de administración empresarial y que el usuario no esté ya vinculado a un empleado ajeno a la demo. Se crean tres departamentos, seis puestos, dos turnos, cinco empleados en jerarquía, sus cinco contratos y saldos, un periodo abierto, dos cursos publicados, una vacante con dos postulaciones y una evaluación. No se calculan nóminas ni se activan proveedores. El fixture completo se deja intacto al repetir; una colisión o un conjunto parcial requiere revisión, no borrado automático. Este BAT no se ejecuta en las pruebas ni en los despliegues.