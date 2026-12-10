# Integración de componentes

> **Proyecto:** ReservaYa Ayacucho · **Sprint:** 3 (integración y despliegue) · **Versión:** 1.0 (03/12/2026)  
> **Spec:** `specs/018-integracion-y-despliegue/spec.md` · **Despliegue:** [`03-despliegue.md`](03-despliegue.md)

El sistema está **desplegado y sus componentes se comunican en producción**: la aplicación Next.js en Vercel atiende la web y la API REST, y habla con Supabase (PostgreSQL, Auth y Storage) y con OpenRouter. La comunicación se comprueba en vivo con `GET /api/salud` y en cada push con 28 pruebas E2E que recorren los flujos completos.

---

## 1. Dónde corre cada componente

```mermaid
flowchart TB
    U["Jugador, dueño o admin<br/>navegador o celular"]
    DNS["Name.com<br/>DNS del dominio"]
    OSM["OpenStreetMap<br/>teselas del mapa"]
    WA["WhatsApp<br/>enlaces wa.me"]
    subgraph Vercel["Vercel"]
        CDN["CDN y HTTPS<br/>caché de 5 a 60 s"]
        APP["Next.js 16 · Washington (iad1)<br/>web + API REST · 10 módulos"]
    end
    subgraph Supabase["Supabase · us-east-1 (Virginia)"]
        DB[("PostgreSQL<br/>fn_*, RLS, EXCLUDE")]
        AUTH["Auth<br/>cuentas y JWT"]
        ST["Storage<br/>comprobantes"]
    end
    OR["OpenRouter<br/>IA gratuita"]

    U -- "HTTPS" --> CDN
    U -.- DNS
    U -.- OSM
    U -.- WA
    CDN -- "si no está en caché" --> APP
    APP -- "RPC fn_*" --> DB
    APP -- "sesión" --> AUTH
    APP -- "archivos" --> ST
    APP -- "lectura y asistente" --> OR
```

| Componente | Proveedor | Configuración clave |
|---|---|---|
| Aplicación (web + API) | Vercel, proyecto `reservaya-ayacucho`, Root Directory `apps/web` | Variables `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` y `OPENROUTER_API_KEY` (Secret) |
| CDN y HTTPS | Vercel | `Cache-Control` en cada respuesta pública; certificado automático |
| Dominio | Name.com | `A @ → 216.198.79.1` y `CNAME www → Vercel`; `reservaya-ayacucho.app` redirige con 308 a `www` |
| Base de datos | Supabase PostgreSQL | `database/supabase_inicial.sql` + migraciones 004 a 015; `pg_cron` libera apartados vencidos |
| Cuentas | Supabase Auth | Site URL y Redirect URLs del dominio propio y de `localhost` |
| Archivos | Supabase Storage | Bucket privado `comprobantes`, solo enlaces firmados de 15 min |
| IA | OpenRouter | Modelos `:free` definidos en la tabla `ai_model_configs` |

---

## 2. Cómo se comunican

| Origen → destino | Protocolo | Autenticación | Qué viaja |
|---|---|---|---|
| Navegador → Vercel | HTTPS (HTTP/2) | Cookie de sesión `sb-…-auth-token` (solo en rutas privadas) | Páginas, JSON de la API |
| Navegador → Supabase Auth | HTTPS | Clave publishable | Registro e inicio de sesión; devuelve el JWT que queda en la cookie |
| Aplicación → PostgreSQL | HTTPS · PostgREST (`/rest/v1/rpc/fn_*`) | Clave publishable + JWT del usuario | Llamadas a funciones; PostgreSQL valida el rol con `auth.uid()` y RLS |
| Aplicación → Supabase Auth | HTTPS | JWT de la cookie | Verificar quién llama (`getUser`) y renovar la sesión (`src/proxy.ts`) |
| Aplicación → Supabase Storage | HTTPS | JWT del usuario | Subir la captura y pedir enlaces firmados |
| Aplicación → OpenRouter | HTTPS · REST | `OPENROUTER_API_KEY` (solo servidor) | Imagen del comprobante o mensaje del asistente; responde JSON validado |
| GitHub → Vercel | Webhook de Git | Integración de Vercel con GitHub | Cada push a `main` compila y publica |

Dentro de la aplicación, cada ruta de `src/app/api` llama a un **caso de uso** del módulo, que usa **puertos**; los **adaptadores** de `infraestructura/` son los únicos que hablan con Supabase u OpenRouter (Clean Architecture, ADR-002).

---

## 3. Flujo funcional integrado: reservar, pagar y confirmar

Es el flujo que se muestra en la demostración. Atraviesa todos los componentes: navegador, CDN, aplicación, PostgreSQL, Storage, OpenRouter y Auth.

```mermaid
sequenceDiagram
    autonumber
    actor J as Jugador
    participant W as Web y API (Vercel)
    participant DB as PostgreSQL (Supabase)
    participant ST as Storage (Supabase)
    participant IA as OpenRouter
    actor D as Dueño

    J->>W: GET /api/disponibilidad?local&fecha
    W->>DB: fn_disponibilidad_local
    DB-->>W: turnos libres y precios
    W-->>J: grilla (el CDN la guarda 5 s)
    J->>W: POST /api/reservas (sesión + clave de idempotencia)
    W->>DB: fn_reservar
    Note over DB: EXCLUDE impide la doble reserva<br/>apartado de 15 min
    DB-->>W: reserva "por pagar"
    W-->>J: 201 con código y adelanto
    J->>W: POST /api/reservas/{id}/pago (captura de Yape)
    W->>ST: sube la imagen al bucket privado
    W->>IA: lee monto, operación, fecha y destinatario
    IA-->>W: datos del comprobante (JSON)
    W->>DB: fn_registrar_pago (compara y recomienda)
    W-->>J: 201 "en revisión"
    D->>W: abre /dueno (pagos por revisar)
    W->>DB: fn_pagos_por_revisar
    W->>ST: enlaces firmados de 15 min
    W-->>D: captura + lo que leyó la IA + recomendación
    D->>W: POST /api/pagos/{id}/revisar (confirmar)
    W->>DB: fn_revisar_pago
    DB-->>W: reserva confirmada
    J->>W: GET /reservas/{id}
    W-->>J: "Confirmada"
```

| Paso | Componente que decide | Si falla |
|---|---|---|
| Ver horarios | PostgreSQL (`fn_disponibilidad_local`) | El CDN sigue sirviendo la última grilla hasta 15 s |
| Reservar | PostgreSQL (`fn_reservar` + `EXCLUDE`) | `409 HORARIO_OCUPADO`: la grilla se recarga |
| Subir comprobante | Storage + OpenRouter | Sin IA el pago queda «en revisión» y el dueño lo revisa a mano (ADR-005) |
| Confirmar | El dueño, con `fn_revisar_pago` | Si lo rechaza, la reserva vuelve a «por pagar» con un plazo nuevo |

---

## 4. Integración y despliegue continuos

```mermaid
flowchart LR
    P["git push a main"] --> GH["GitHub"]
    subgraph GA["GitHub Actions · ci.yml"]
        A1["ESLint y TypeScript"] --> A2["Jest + cobertura"] --> A3["Build"] --> A4["Reglas SQL + E2E Playwright"]
    end
    subgraph VC["Vercel"]
        V1["next build"] --> V2["Producción<br/>www.reservaya-ayacucho.app"]
    end
    GH --> A1
    GH --> V1
```

Las dos ramas corren en paralelo: si una prueba falla, el commit queda en rojo en GitHub y se corrige con el siguiente push.

| Paso | Herramienta | Resultado |
|---|---|---|
| Revisar estilo y tipos | ESLint, TypeScript | Sin errores |
| Pruebas unitarias e integración | Jest | 420 pruebas, cobertura de líneas sobre 99 % (mínimo 80 %) |
| Compilar | `next build` | Aplicación lista para Vercel |
| Reglas de la base | `psql` sobre la misma base de pruebas | 46 comprobaciones del directorio (`database/pruebas/014_directorio.sql`) y el conteo de reservas por atender (`015_rendimiento.sql`), cada una en una transacción que se deshace |
| Pruebas E2E | Playwright contra PostgreSQL 16 con el esquema y las migraciones reales | 28 pruebas: jugador, dueño, admin, celular, doble reserva, mapa al volver atrás, salud, directorio |
| Publicar | Vercel | Cada push a `main` queda en producción en 1 a 2 minutos |
| Migraciones | Supabase SQL Editor | Se ejecutan **antes** del push que las necesita (ver `03-despliegue.md`) |

---

## 5. Cómo se verifica que la integración funciona

| Verificación | Qué demuestra | Dónde |
|---|---|---|
| `GET /api/salud` | La aplicación desplegada llega a PostgreSQL y a Supabase Auth en ese momento; dice el commit, el entorno y la región | https://www.reservaya-ayacucho.app/api/salud |
| E2E `salud.spec.ts` | Navegador → API → PostgreSQL: la portada muestra canchas que salen de la base | `apps/web/pruebas-e2e/salud.spec.ts` |
| E2E `jugador.spec.ts`, `dueno.spec.ts`, `admin.spec.ts` | Flujos completos de cada rol contra el SQL real del proyecto | `apps/web/pruebas-e2e/` |
| Jest `integracion/api.test.ts` | Cada ruta llama a su caso de uso y a la función correcta de la base | `apps/web/pruebas/integracion/` |
| Jest `integracion/openapi.test.ts` | El contrato OpenAPI describe exactamente las 31 operaciones del código | `apps/web/pruebas/integracion/` |
| k6 contra producción | Rendimiento, doble reserva y seguridad en el sistema desplegado | `docs/06-pruebas-y-calidad/02-pruebas-de-carga-y-analisis-bd.md` |

Respuesta de `GET /api/salud` en producción (forma):

```json
{
  "ok": true,
  "estado": "ok",
  "componentes": {
    "web": { "ok": true },
    "baseDeDatos": { "ok": true, "ms": 40 },
    "autenticacion": { "ok": true, "ms": 35 },
    "ia": { "configurada": true }
  },
  "despliegue": { "version": "4594acc", "entorno": "production", "region": "gru1" },
  "fecha": "2026-12-04T15:00:00.000Z"
}
```

Si la base o Auth no responden en 5 s, la ruta responde **503** con `"estado": "degradado"` y el código del problema (`TIEMPO_AGOTADO`, `BASE_NO_RESPONDE`, `AUTH_NO_RESPONDE`), sin mostrar datos internos. La IA no se llama (para no gastar el cupo gratuito): solo se informa si está configurada.
