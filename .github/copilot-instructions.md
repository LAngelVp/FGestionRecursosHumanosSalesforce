# Instrucciones de Copilot para el HRIS Salesforce

Aplica las [instrucciones maestras del proyecto](../docs/instrucciones_copilot_sistema_rh_salesforce.md) a todo el repositorio.

## Regla de Git automática

Al cerrar cualquier funcionalidad, fase o corrección, ejecuta este cierre automáticamente. Si el usuario pide explícitamente posponer el commit o el push, respeta esa excepción.

1. Continúa sólo cuando el despliegue, la asignación de permisos, todas las pruebas (mínimo 85 % de cobertura por cada clase HR ejecutable) y dos pasadas del seed en `ScrathPracticas` (la segunda sin escrituras) hayan pasado en verde para la misma revisión. Ejecuta también las verificaciones locales aplicables.
2. Desde la raíz en `master`, ejecuta `git status`. Revisa los cambios preparados, no preparados y no rastreados que se incluirían; comprueba el alcance y la ausencia de secretos sin mostrar sus valores. Si hay un secreto, un cambio ajeno o un gate fallido, detén la publicación sin descartar trabajo.
3. Ejecuta `git add .`, verifica el contenido del índice y crea un commit convencional descriptivo. Ejecuta `git push origin master` sin forzar; si el remoto rechaza el push, no reescribas su historial.
4. Compara `git rev-parse HEAD` con el hash que devuelve `git ls-remote --exit-code origin refs/heads/master`. Ejecuta `git status --porcelain --untracked-files=all`: la salida debe estar vacía. Informa el hash confirmado o el bloqueo concreto; no delegues un commit o push pendiente al usuario salvo petición explícita.

## Estándar UI/UX obligatorio

Separa controles y acciones con espaciado SLDS, también al envolver columnas en móvil. En modales, todas las acciones viven en `lightning-modal-footer` o `slds-modal__footer`, nunca en el cuerpo. Cada modal multipaso muestra un indicador de pasos y valida el paso visible antes de avanzar. Antes de guardar con LDS o invocar Apex, valida tipo, formato, longitud, rangos y fechas aplicables con las reglas compartidas de `hrEnterpriseUi`, ejecuta `reportValidity()` y enfoca el primer control inválido. Todos los textos, pasos y mensajes propios proceden de Custom Labels. La validación en cliente no sustituye los controles de servidor.