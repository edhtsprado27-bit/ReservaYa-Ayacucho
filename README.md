# ReservaYa Ayacucho · Sistema de reservas de canchas sintéticas

## Nombre

PRADO GOMEZ EDHTS YHURDIN

## Descripción

Plataforma para buscar, reservar y pagar canchas sintéticas en los distritos de Huamanga (Ayacucho, Carmen Alto, San Juan Bautista, Jesús Nazareno, Andrés Avelino Cáceres), con disponibilidad en tiempo real, mapa de locales con rutas en Google Maps y Waze, pagos por Yape/Plin y un asistente con inteligencia artificial. El mapa también muestra, como directorio, las canchas que todavía no reciben reservas por la web (spec 019).

| | Dirección |
|---|---|
| **Web (producción)** | https://www.reservaya-ayacucho.app |
| **API REST (Swagger)** | https://www.reservaya-ayacucho.app/api-docs |
| **Estado del sistema** | https://www.reservaya-ayacucho.app/api/salud |
| **Dirección de Vercel** | https://reservaya-ayacucho.vercel.app |

## Caso de estudio

Locales de canchas sintéticas de Huamanga que hoy reciben sus reservas por WhatsApp y llamadas.

## Curso

Arquitectura de Software

---

## Despliegue

El sistema es un **monolito modular** (ADR-001, ADR-009): una sola aplicación Next.js con la web y la API REST, desplegada en Vercel, que usa servicios administrados para la base de datos, las cuentas, los archivos y la IA.

| Componente | Proveedor y servicio | Qué corre ahí |
|---|---|---|
| Aplicación web + API REST | **Vercel** (funciones en Washington, D. C., `iad1`, junto a la base; ADR-019) | Next.js 16: páginas, 31 operaciones REST en `/api`, 10 módulos con Clean Architecture |
| CDN y HTTPS | **Vercel** (red global) | Caché de respuestas públicas (catálogo 60 s, grilla 5 s) y certificado automático |
| Dominio y DNS | **Name.com** | `reservaya-ayacucho.app` apuntando a Vercel (ADR-016) |
| Base de datos | **Supabase** · PostgreSQL (us-east-1, Virginia del Norte, EE. UU.) | Tablas, reglas en funciones `fn_*`, RLS y la restricción `EXCLUDE` contra la doble reserva |
| Cuentas | **Supabase** · Auth | Registro, inicio de sesión y roles (jugador, dueño, admin) |
| Archivos | **Supabase** · Storage | Capturas de Yape/Plin en el bucket privado `comprobantes` |
| Inteligencia artificial | **OpenRouter** (modelos gratuitos) | Lectura del comprobante y asistente de canchas |
| Mapa | **OpenStreetMap** + Leaflet | Teselas del mapa, sin clave |
| CI/CD | **GitHub Actions** + Vercel | Cada push a `main` se prueba (`ci.yml`) y Vercel lo publica solo |
| Copias de seguridad | **GitHub Actions** | Respaldo semanal cifrado de la base (`respaldo.yml`; en pausa hasta la prueba piloto) |

Detalle: [`docs/05-implementacion/03-despliegue.md`](docs/05-implementacion/03-despliegue.md) · Integración entre componentes: [`docs/05-implementacion/05-integracion.md`](docs/05-implementacion/05-integracion.md)

---

## Estructura del repositorio

```
ReservaYa-Ayacucho/
├── apps/web/                  Aplicación Next.js (web + API REST)
│   ├── src/app/               Páginas y rutas de la API (src/app/api/**/route.ts)
│   ├── src/modules/           10 módulos con Clean Architecture (dominio, aplicacion, infraestructura)
│   ├── public/openapi.yaml    Documentación OpenAPI (se ve en /api-docs)
│   ├── pruebas/               Pruebas unitarias y de integración (Jest)
│   ├── pruebas-e2e/           Pruebas E2E (Playwright) y Supabase de pruebas local
│   └── .env.example           Variables de entorno de ejemplo
├── database/
│   ├── supabase_inicial.sql   Esquema inicial (tablas, restricciones, distritos)
│   ├── migrations/            Funciones, permisos y cambios (004 a 015, en orden)
│   ├── pruebas/               Pruebas de las reglas de la base (se corren en la base local)
│   └── analisis/              Análisis de la base, datos de un año para medir y resultados
├── docs/                      Documentación (análisis, arquitectura, diseño, C4, implementación, pruebas)
├── specs/                     Constitución SDD y especificaciones de cada funcionalidad
├── pruebas-carga/             Pruebas de carga y de calidad con k6
├── postman/                   Colección de Postman para probar la API publicada
├── img/evidencias/            Capturas de las pruebas
└── .github/workflows/         CI (ci.yml) y respaldo de la base (respaldo.yml)
```

---

## Cómo ejecutarlo

Requisitos: **Node.js 22 o superior** y **Git**.

```bash
git clone https://github.com/edhtsprado27-bit/ReservaYa-Ayacucho.git
cd ReservaYa-Ayacucho/apps/web
npm install
```

Hay dos formas de tener la base de datos.

### Opción A · Con tu propio proyecto de Supabase (igual que producción)

1. Crea un proyecto gratuito en [supabase.com](https://supabase.com).
2. En **SQL Editor** ejecuta, en este orden: `database/supabase_inicial.sql` y luego `database/migrations/004_…` hasta `015_…`.
3. En **Authentication → URL Configuration** agrega `http://localhost:3000/**` a las Redirect URLs.
4. Copia `apps/web/.env.example` como `apps/web/.env.local` y completa la URL y la clave **publishable** del proyecto (Project Settings → API Keys). `OPENROUTER_API_KEY` es opcional: sin ella los pagos pasan a revisión manual y el asistente responde con reglas.
5. Inicia la web:

```bash
npm run dev
```

6. Abre http://localhost:3000. Para tener una cuenta de administrador, regístrate y luego ejecuta en el SQL Editor: `UPDATE users SET role = 'admin' WHERE email = 'tu-correo';`

### Opción B · Todo en tu PC, sin cuenta en la nube (base de pruebas)

Usa el mismo esquema y las mismas migraciones en un **PostgreSQL local**, con el Supabase de pruebas del proyecto (`pruebas-e2e/supabase-de-pruebas`). Trae cuentas y canchas de ejemplo. Necesitas PostgreSQL 16 instalado (usuario `postgres`, contraseña `postgres`; si es otra, cámbiala en la primera línea).

```powershell
# PowerShell, dentro de apps/web
$env:E2E_DATABASE_URL = "postgres://postgres:postgres@127.0.0.1:5432/reservaya_e2e"
$env:NEXT_PUBLIC_SUPABASE_URL = "http://127.0.0.1:54321"
$env:NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY = "sb_publishable_e2e"
npm run e2e:base                                     # crea la base: esquema + migraciones + datos
node pruebas-e2e/supabase-de-pruebas/servidor.mjs    # déjalo abierto (Supabase de pruebas en el puerto 54321)
```

En otra terminal, en `apps/web` y con las mismas variables `NEXT_PUBLIC_…`:

```powershell
npm run dev
```

Cuentas de ejemplo (contraseña `Prueba-E2E-2026`): `jugador@e2e.pe`, `dueno@e2e.pe` y `admin@e2e.pe`.

### Comprobar que funciona

- http://localhost:3000/api/salud debe responder `"estado": "ok"` (web, base de datos y autenticación conectadas).
- http://localhost:3000/api-docs muestra la API.

---

## Comandos (en `apps/web`)

| Comando | Qué hace |
|---|---|
| `npm run dev` | Web en modo desarrollo (http://localhost:3000) |
| `npm run build` / `npm start` | Compilar y ejecutar como en producción |
| `npm test` | Pruebas unitarias y de integración (Jest) |
| `npm run test:cobertura` | Pruebas con reporte de cobertura |
| `npm run lint` / `npm run typecheck` | Revisar estilo y tipos |
| `npm run e2e:base` y `npm run e2e` | Crear la base de pruebas y ejecutar las pruebas E2E (Playwright) |
| `psql "$E2E_DATABASE_URL" -f ../../database/pruebas/014_directorio.sql` | Probar las reglas del directorio en la base de pruebas (después de `npm run e2e:base`) |
| `psql "$E2E_DATABASE_URL" -f ../../database/pruebas/015_rendimiento.sql` | Probar que el conteo de reservas por atender da lo mismo que antes de la migración 015 |
| `psql "$E2E_DATABASE_URL" -q -f ../../database/analisis/datos-de-volumen.sql` | Llenar la base de pruebas con un año de uso (≈ 500 mil reservas); después, `medir-volumen.sql` mide cada pantalla. Solo corre en la base local |

Pruebas de carga con k6: ver [`pruebas-carga/README.md`](pruebas-carga/README.md).

Pruebas de la API sin instalar nada: en **Postman**, *Import* → `postman/ReservaYa-Ayacucho.postman_collection.json` → *Run collection*. Prueba la web publicada (33 pedidos, 111 comprobaciones; 111 de 111 el 09/12/2026), no pide contraseñas y no cambia ningún dato. Para probar tu PC, elige el entorno `postman/local.postman_environment.json`.

---

## Documentación

| Tema | Dónde |
|---|---|
| Requerimientos, atributos de calidad y decisiones (ADR) | [`docs/01-analisis-de-sistema`](docs/01-analisis-de-sistema) |
| Estilo y enfoque arquitectónico | [`docs/02-arquitectura-software`](docs/02-arquitectura-software) |
| Diseño interno, SOLID y patrones | [`docs/03-diseño-de-software`](docs/03-dise%C3%B1o-de-software) |
| Modelo C4 (niveles 1 a 4) | [`docs/04-modelo-c4`](docs/04-modelo-c4) |
| Modelo de datos, API, despliegue, plan e integración | [`docs/05-implementacion`](docs/05-implementacion) |
| Pruebas automatizadas, de carga y E2E | [`docs/06-pruebas-y-calidad`](docs/06-pruebas-y-calidad) |
| Especificaciones SDD | [`specs`](specs); reglas que todas cumplen: [`specs/constitution.md`](specs/constitution.md) |
