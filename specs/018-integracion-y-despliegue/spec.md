# 018 · Integración y despliegue (Sprint 3)

> **Estado:** implementado (iteración 15) · **Fecha:** 03/12/2026 · **Sprint:** 3  
> **Documentos:** [`docs/05-implementacion/05-integracion.md`](../../docs/05-implementacion/05-integracion.md), [`03-despliegue.md`](../../docs/05-implementacion/03-despliegue.md), [README principal](../../README.md)

## 1. Historias de usuario

- **Docente / revisor:** quiero abrir el sistema en una URL pública y comprobar que sus componentes se comunican, sin confiar solo en capturas.
- **Desarrollador nuevo:** quiero clonar el repositorio y ejecutar el sistema en mi PC siguiendo instrucciones, con o sin una cuenta de Supabase.
- **Administrador:** quiero saber en un clic si la web en producción llega a la base de datos y a las cuentas, y qué versión está publicada.

## 2. Requisitos

| Código | Requisito |
|---|---|
| RF-1 | `GET /api/salud` (público, sin caché) comprueba en vivo PostgreSQL y Supabase Auth, cada uno con un límite de 5 s, e informa si la IA está configurada sin llamarla. |
| RF-2 | Responde `200` con `estado: "ok"` o `503` con `estado: "degradado"` y el código del problema; incluye el commit, el entorno y la región de Vercel. |
| RF-3 | El README principal explica la plataforma de despliegue, la estructura del repositorio y cómo ejecutar el sistema: con un proyecto de Supabase propio (opción A) o todo en local con PostgreSQL y el Supabase de pruebas (opción B). |
| RF-4 | `apps/web/README.md` describe la aplicación, sus carpetas, comandos y variables de entorno (reemplaza el texto por defecto de Next.js). |
| RF-5 | Un documento de integración muestra dónde corre cada componente, cómo se comunican (protocolo y autenticación), el flujo funcional completo y el CI/CD, con diagramas Mermaid. |
| RNF-1 | `/api/salud` no muestra mensajes internos: solo códigos propios (`BASE_NO_RESPONDE`, `AUTH_NO_RESPONDE`, `TIEMPO_AGOTADO`, `FALTA_CONFIGURAR_SUPABASE`) o `NO_RESPONDE`. |
| RNF-2 | `/api/salud` no pasa por el proxy de sesión ni gasta el cupo de la IA. |
| RNF-3 | Sigue Clean Architecture: dominio (`compartido/dominio/salud.ts`), caso de uso con puertos (`compartido/aplicacion/verificar-salud.ts`), adaptadores (`compartido/infraestructura/salud.ts`) y ruta (`app/api/salud/route.ts`). |

## 3. Plan técnico

```
GET /api/salud ─▶ verificarSalud(deps)                    (aplicación)
                   ├─ comprobarBaseDeDatos  ─▶ HEAD /rest/v1/districts (conteo, sin filas)
                   ├─ comprobarAutenticacion ─▶ GET /auth/v1/health
                   └─ iaConfigurada          ─▶ ¿existe OPENROUTER_API_KEY?
               ◀─ { ok, estado, componentes, despliegue: { version, entorno, region }, fecha }
```

| Archivo | Cambio |
|---|---|
| `apps/web/src/app/api/salud/route.ts` | Ruta nueva |
| `apps/web/src/modules/compartido/{dominio,aplicacion,infraestructura}/…salud.ts` | Dominio, caso de uso y adaptadores |
| `apps/web/src/proxy.ts` | `/api/salud` fuera del proxy de sesión |
| `apps/web/src/components/MapaCanchas.tsx` | El mapa de Leaflet se crea de nuevo cada vez que la página vuelve a verse (corrige el error al volver atrás) |
| `apps/web/public/openapi.yaml` | Tag «Sistema», operación `verificarSalud` y esquemas `Salud` y `EstadoComponente` (31 operaciones). Se corrigieron dos errores previos del contrato: un `operationId` repetido y la seguridad opcional del asistente |
| `apps/web/pruebas-e2e/supabase-de-pruebas/servidor.mjs` | Atiende `/auth/v1/health` y `HEAD /rest/v1/districts` |
| `README.md`, `apps/web/README.md`, `tecnologia/README.md` | Instrucciones para reproducir y desplegar |
| `docs/05-implementacion/05-integracion.md` y `06-demostracion.md` | Integración y guion de la demostración |

## 4. Criterios de aceptación

| # | Caso | Resultado esperado | Prueba |
|---|---|---|---|
| 1 | Base y Auth responden | `200`, `estado: "ok"`, `Cache-Control: no-store` | Jest `integracion/salud.test.ts` ✔ y E2E `salud.spec.ts` ✔ |
| 2 | La base no responde | `503`, `degradado`, `BASE_NO_RESPONDE` | Jest ✔; a mano con el Supabase apagado: `TIEMPO_AGOTADO` a los 5 s ✔ |
| 3 | Una comprobación se cuelga | Se corta a los 5 s con `TIEMPO_AGOTADO` | Jest `unitarias/compartido/salud.test.ts` ✔ |
| 4 | Error con datos internos | Se informa como `NO_RESPONDE` | Jest ✔ |
| 5 | Sin clave de IA | Sigue `ok`, `ia.configurada: false` | Jest ✔ |
| 6 | Navegador → API → PostgreSQL | La portada muestra los locales de la base | E2E `salud.spec.ts` ✔ |
| 7 | Contrato OpenAPI | 31 operaciones, todas con `operationId` único; Redocly sin errores | Jest `openapi.test.ts` ✔ |
| 8 | Opción B del README | `npm run e2e:base` + Supabase de pruebas + `npm run dev` → `/api/salud` en `ok` y canchas de ejemplo | A mano el 03/12/2026 ✔ |
| 9 | Volver al mapa con el botón atrás (encontrado en el ensayo del 03/12) | El mapa se dibuja de nuevo y la página no falla | E2E `mapa.spec.ts` ✔ (antes fallaba con «This page couldn't load») |
| 10 | Producción | `https://www.reservaya-ayacucho.app/api/salud` responde `200` con el commit publicado | Después del push |

## 5. Tareas

- [x] Caso de uso y adaptadores de salud con pruebas (13 unitarias + 2 de integración)
- [x] Ruta `/api/salud`, fuera del proxy, documentada en OpenAPI
- [x] Supabase de pruebas con los puntos de salud y prueba E2E de integración
- [x] README principal y de `apps/web` con instrucciones para reproducir
- [x] Documento de integración con diagramas de despliegue, secuencia y CI/CD
- [x] Guion de la demostración de 5 minutos
- [x] Comprobar `/api/salud` en producción después del push (03/12/2026: `ok`, versión `8fb53e7`, región `gru1`)
- [x] Corregir el error del mapa al volver atrás, con su prueba E2E
