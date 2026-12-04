# ReservaYa Ayacucho · Aplicación web (Next.js)

Una sola aplicación con la **web** y la **API REST** del sistema (monolito modular, ADR-009). Se despliega en **Vercel** con Root Directory `apps/web`; cada push a `main` la publica.

## Instalar y ejecutar

Requisitos: Node.js 22 o superior.

```bash
npm install
cp .env.example .env.local      # en Windows: copy .env.example .env.local
npm run dev                     # http://localhost:3000
```

Completa `.env.local` con la URL y la clave publishable de tu proyecto de Supabase (ver `.env.example`). La base se crea con `database/supabase_inicial.sql` y las migraciones `database/migrations/004` a `013`, en orden. Sin Supabase en la nube también se puede ejecutar todo en tu PC: ver la **Opción B** del [README principal](../../README.md#opción-b--todo-en-tu-pc-sin-cuenta-en-la-nube-base-de-pruebas).

Comprobación rápida: http://localhost:3000/api/salud debe responder `"estado": "ok"`.

## Organización

| Carpeta | Contenido |
|---|---|
| `src/app` | Páginas (capa de presentación) y rutas de la API en `src/app/api/**/route.ts` |
| `src/modules` | 10 módulos (catalogo, reservas, pagos, cuentas, agenda, locales, usuarios, soporte, asistente, compartido), cada uno con `dominio`, `aplicacion` e `infraestructura` (ver `src/modules/README.md`) |
| `src/proxy.ts` | Renueva la sesión de Supabase y protege las páginas privadas |
| `public/openapi.yaml` | Contrato OpenAPI 3.0.3 de la API (se ve en `/api-docs`) |
| `pruebas/` | Jest: pruebas unitarias e integración |
| `pruebas-e2e/` | Playwright: pruebas E2E y el Supabase de pruebas local |

## Comandos

| Comando | Qué hace |
|---|---|
| `npm run dev` | Desarrollo con recarga automática |
| `npm run build` / `npm start` | Compilar y ejecutar como en producción |
| `npm test` / `npm run test:cobertura` | Pruebas con Jest (con reporte de cobertura) |
| `npm run lint` / `npm run typecheck` | ESLint y TypeScript |
| `npm run e2e:base` / `npm run e2e` / `npm run e2e:informe` | Base de pruebas, pruebas E2E e informe |

## Variables de entorno

| Variable | Uso | ¿Pública? |
|---|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | URL del proyecto de Supabase | Sí |
| `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | Clave publishable de Supabase (protege RLS) | Sí |
| `OPENROUTER_API_KEY` | IA para comprobantes y asistente (opcional) | **No**: solo en el servidor |

En Vercel se cargan en Settings → Environment Variables (`OPENROUTER_API_KEY` como Secret).
