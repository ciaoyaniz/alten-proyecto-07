# PASO 7: Proteger las ramas

Todo este paso lo hago en el PC, en la web de GitHub y en PowerShell desde la carpeta `solucion` del proyecto.

## La estrategia de ramas

Separo desarrollo de producción con dos ramas fijas y una rama corta por cada cambio:

| Rama | Para qué | Cómo se llega a ella |
|---|---|---|
| `main` | Producción: lo que está en `vm-ubu-web` | Solo con una Pull Request desde `develop`, aprobada por otra persona y con la CI en verde |
| `develop` | Desarrollo: los cambios que ya están integrados pero no publicados | Solo con una Pull Request desde una rama `feature/*` y con la CI en verde |
| `feature/*` | Un cambio concreto, por ejemplo `feature/readme` | Sale de `develop` y se borra al integrarla |

![Estrategia de ramas: un cambio sale de develop en feature/readme, vuelve a develop con la PR 1 y llega a main con la PR 2 y publica la imagen](../img/estrategia-ramas.svg)

> ***Diagrama 02:*** ningún commit se escribe directamente en `develop` ni en `main`. Los cambios entran siempre por una Pull Request, y solo el merge en `main` publica una imagen nueva para producción.

Es una versión reducida de Git Flow. No uso ramas `release/*` ni `hotfix/*` porque con un solo servidor y una sola persona desarrollando no aportan nada. Con `develop` en medio puedo juntar varios cambios y comprobarlos con la CI antes de pasarlos a producción en una sola Pull Request.

## El revisor

La consigna pide que los cambios a la rama principal solo entren con una revisión. GitHub no deja aprobar una Pull Request propia, así que necesito otra cuenta que revise: la de un compañero o una segunda cuenta mía, `MI-REVISOR-GITHUB`.

En el repositorio, en **Settings > Collaborators > Add people**, invito a `MI-REVISOR-GITHUB`. Le llega la invitación por correo y hasta que no la acepta no puede aprobar nada. Un colaborador de un repositorio personal tiene permiso de escritura, y esto es justo lo que hace que su aprobación cuente para la regla de `main`.

## La regla de main

Protejo las ramas con un **ruleset**, un conjunto de reglas de GitHub que se aplica a las ramas que encajan con un patrón. En **Settings > Rules > Rulesets > New ruleset > New branch ruleset** creo el de producción:

| Campo | Valor |
|---|---|
| **Ruleset Name** | `produccion` |
| **Enforcement status** | **Active** |
| **Bypass list** | vacía |
| **Target branches > Add target > Include by pattern** | `main` |
| **Restrict deletions** | marcado |
| **Require a pull request before merging** | marcado |
| **Required approvals** | `1` |
| **Dismiss stale pull request approvals when new commits are pushed** | marcado |
| **Require status checks to pass** | marcado, con **Require branches to be up to date before merging** sin marcar |
| **Status checks that are required** | `pruebas` e `imagen`, de GitHub Actions |
| **Block force pushes** | marcado |

Así queda cada decisión:

- La **Bypass list** vacía hace que la regla valga también para mí aunque sea la administradora del repositorio. Si me dejara fuera, podría subir a `main` sin revisión y la protección no serviría para nada.
- **Dismiss stale pull request approvals** quita la aprobación si alguien sube otro commit a la Pull Request después de aprobarla, porque lo aprobado ya no es lo mismo que se va a integrar.
- Los checks `pruebas` e `imagen` son los dos trabajos de [ci.yml](../.github/workflows/ci.yml). GitHub solo los encuentra en el buscador si se han ejecutado alguna vez en el repositorio, y por eso este paso va después del primer `push` del [PASO 6](06-subir-repositorio.md).
- **Require branches to be up to date before merging** lo dejo sin marcar porque cada merge a `main` crea un commit que `develop` no tiene. Con esa opción GitHub pediría actualizar `develop` con `main` antes de cada Pull Request a producción, y la regla de `develop` no deja subir ese commit sin otra Pull Request.
- **Restrict deletions** y **Block force pushes** impiden borrar `main` o reescribir su historial.

## La regla de develop

Creo un segundo ruleset igual, `desarrollo`, con el patrón `develop` y una diferencia: **Required approvals** en `0`. A `develop` también se llega solo por Pull Request y con la CI en verde, pero la integro yo sola porque la revisión de otra persona la dejo para el paso a producción.

## Probar la protección

Compruebo que no puedo subir nada directamente a `main`. Hago un commit vacío en mi `main` local e intento subirlo:

```powershell
git switch main
# Me cambio a main en local
git commit --allow-empty -m "Prueba de push directo a main"
# Crea un commit sin cambios solo para la prueba
git push origin main
# Tiene que fallar con GH013 y "Changes must be made through a pull request"
git reset --hard origin/main
# Quita el commit de prueba y deja main igual que en GitHub
git switch develop
# Vuelvo a develop, desde donde salen las ramas de trabajo
```

GitHub rechaza el `push` en el servidor, así que el commit de prueba nunca llega al repositorio y el `reset` solo lo quita de mi copia local. En la Pull Request del [PASO 9](09-probar-flujo.md) compruebo la otra mitad de la regla: el botón de **Merge** no se activa hasta que la CI está en verde y `MI-REVISOR-GITHUB` la aprueba.

Siguiente: [PASO 8: Automatizar el despliegue](08-automatizar-despliegue.md)
