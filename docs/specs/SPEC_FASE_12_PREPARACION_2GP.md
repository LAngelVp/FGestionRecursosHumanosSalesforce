# Fase 12: preparación de namespace 2GP, upgrade y accesibilidad

**Estado: cerrada en `ScrathPracticas`.** Base publicada de Fase 11: `00b82779ce10cc4f67780d1b016662926db3713f`. No se creó Dev Hub, namespace, versión ni instalación de suscriptor en esta fase.

| Área | Contrato y prueba |
|---|---|
| Namespace | Derivar el namespace del nombre de la propia clase. Resolver objetos, campos y relaciones de CMDT contra Describe, validar FLS y destino en cada salto, conservar binds y límites `USER_MODE`. No cambiar datos CMDT existentes ni aplicar prefijos a campos estándar, literales SQL o nombres ya calificados. Probar namespace simulado y ausencia de namespace. |
| Runtime | Resolver el handler registrado dentro del namespace del paquete. Sin namespace conservar las clases locales. Fallar cerrado ante una clase inexistente o interfaz incorrecta; no resolver otra clase del suscriptor al perder el handler del paquete. |
| Instalación | Instalación inicial: política de empresa con opcionales apagados y bandas iniciales sin datos demo. Upgrade: cero escrituras, sin recrear bandas retiradas ni alterar switches personalizados. Usar `Test.testInstall`. |
| Accesibilidad | Nombres accesibles contextuales, estado anunciado, orden de foco y controles de teclado en catálogo y modal. Mantener el comportamiento nativo de `LightningModal` para el límite de tabulación y el retorno de foco. Medir contraste de pills del hero. Una prueba local de componentes no equivale a certificar toda la aplicación WCAG. |

Registrar todos los gates y distinguir preparación de código de una beta instalada. Referencias: [guía de distribución](../GUIA_EMPAQUETADO_2GP.md) y [progreso](../PROGRESS.md).

**Resultado:** BAT 01 **1845/1845**, BAT 02 **0**, BAT 03 **187/187**, **63** clases HR con mínimo **90 %**, **21** triggers al **100 %**, cobertura org-wide **86 %**. Ambas pasadas del seed: código 0, `Presentacion verificada sin escrituras.` Se probó FLS negativa al recorrer el lookup del jefe, y preservación de banda editada, banda eliminada y switch personalizado tras upgrade. Los 17 tests Node y la auditoría de 37 plantillas pasaron. Staging productivo local: 1540 archivos fuente, 79 fixtures excluidos. No es una certificación WCAG del producto completo ni una prueba de instalación gestionada en otra org.