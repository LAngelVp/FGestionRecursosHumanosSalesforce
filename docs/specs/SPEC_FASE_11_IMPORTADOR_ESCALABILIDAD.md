# Fase 11: importación masiva y escalabilidad

**Estado: cerrada en `ScrathPracticas`.** Base publicada de Fase 10: `c76988ee67ace921c5a4028f1d3daf1917187359`.

## Contrato de importación

Configuración RH ofrece al administrador cuatro pasos: sucursales, departamentos, puestos y empleados. Cada paso permite descargar su plantilla CSV, seleccionar un archivo, comprobar sus referencias por código y revisar filas válidas y erróneas antes de aplicar cambios. La vista previa no modifica el catálogo ni los expedientes. El navegador no suministra SOQL, nombres de campos arbitrarios, Id de propietario ni concesiones de acceso.

El servidor vuelve a validar el archivo y la autorización del actor, conserva ceros iniciales en los códigos, aplica FLS y `USER_MODE` y separa filas fallidas de exitosas. Los códigos de importación son claves externas únicas. Un CSV de resultados identifica cada línea y su resultado sin copiar RFC o correos al registro de auditoría. Una importación completada tiene una sola entrada de auditoría resumida, aunque ocupe varios lotes. La misma solicitud de cierre no duplica esa evidencia.

## Consulta y volumen

El directorio navega por cursor estable de Id, respetando filtros, sin `OFFSET` profundo. El organigrama consulta un nivel a la vez. No se debe descargar toda la organización para expandir una rama; ni una página completa ni un límite alcanzado significan que ya no hay más empleados.

**Aceptación:** comprobar filas inválidas mezcladas con válidas, duplicados, coincidencia por código, permisos, referencias inexistentes, paginación sin saltos ni repetición y consumo de SOQL, DML y CPU con al menos 200 empleados. Generar los datos `PERF-VOL-` en la prueba, identificar su ejecución y eliminarlos sin tocar el seed ni registros ajenos. Registrar tamaño y mediciones efectivos: una prueba de 200 no acredita rendimiento de 10 000. Cerrar solo tras los gates locales y el release completo con dos pasadas de seed sin escrituras. Véase [el registro por fase](../PROGRESS.md).

## Ensayo real

El [BAT de volumen](../../scripts/bat/09_import_volume.bat) generó una sucursal, un departamento, un puesto y **200 empleados** con prefijo único. Invocó el importador desplegado, leyó cada Id una sola vez por cursor y revirtió toda la transacción, incluidos auditorías y registros de control. Una consulta independiente, incluida la papelera, confirmó que no quedaron filas de estrés. No se generaron CSV temporales ni se borraron registros por prefijo. Medición tras crear catálogos: **2 lotes, 4 páginas, 26 SOQL, 20 sentencias DML, 604 filas DML y 736 ms de CPU Apex**. No mide concurrencia, latencia de navegador ni una población de 10 000 personas.

El límite de archivo es de 10 000 filas, no un SLA. Las plantillas, sus columnas y el tamaño de lote están en CMDT. El cliente conserva ceros iniciales, detecta referencias internas y separa niveles de jefatura. El servicio vuelve a validar el país de la sucursal, duplicados, ciclos y relaciones en `USER_MODE`. Una dirección o RFC no visible pueden producir un rechazo DML sin revelar el expediente ajeno. Las columnas opcionales vacías no borran una jefatura ya existente. El resumen se emite una vez por archivo terminado, aparte de los eventos normales de auditoría de cada expediente.

**Cierre verificado:** 1842/1842 componentes, BAT 02 código 0, 184/184 Apex, 62 clases ejecutables HR con mínimo 90 %, 21 triggers al 100 % y org 86 %. Las dos ejecuciones consecutivas del seed devolvieron código 0 y `Presentacion verificada sin escrituras.` UI: 15/15, incluido el parser realmente empaquetado. Auditoría: 38 consumidores, 37 plantillas, 15 tablas enmarcadas y 72 controles. Inventario documental contrastado con DX.