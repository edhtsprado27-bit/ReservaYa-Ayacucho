// Integración de GET /api/salud: la ruta real con las comprobaciones reemplazadas.
jest.mock("next/server", () => ({ ...jest.requireActual("next/server"), connection: jest.fn(async () => undefined) }));

const comprobaciones = { base: jest.fn(async () => undefined), auth: jest.fn(async () => undefined) };
jest.mock("@/modules/compartido/infraestructura/salud", () => ({
  dependenciasSalud: () => ({
    comprobarBaseDeDatos: comprobaciones.base,
    comprobarAutenticacion: comprobaciones.auth,
    iaConfigurada: () => false,
    reloj: () => 0,
  }),
}));

import { GET } from "@/app/api/salud/route";

describe("GET /api/salud", () => {
  afterEach(() => {
    delete process.env.VERCEL_GIT_COMMIT_SHA;
    delete process.env.VERCEL_ENV;
    delete process.env.VERCEL_REGION;
  });

  it("200 con el estado de cada componente y sin caché", async () => {
    process.env.VERCEL_GIT_COMMIT_SHA = "4594acc1234567";
    process.env.VERCEL_ENV = "production";
    process.env.VERCEL_REGION = "gru1";
    const r = await GET();
    expect(r.status).toBe(200);
    expect(r.headers.get("Cache-Control")).toBe("no-store");
    const j = await r.json();
    expect(j).toMatchObject({
      ok: true,
      estado: "ok",
      componentes: { web: { ok: true }, baseDeDatos: { ok: true }, autenticacion: { ok: true }, ia: { configurada: false } },
      despliegue: { version: "4594acc", entorno: "production", region: "gru1" },
    });
    expect(Date.parse(j.fecha)).not.toBeNaN();
  });

  it("503 si la base de datos no responde", async () => {
    comprobaciones.base.mockRejectedValueOnce(new Error("BASE_NO_RESPONDE"));
    const r = await GET();
    expect(r.status).toBe(503);
    const j = await r.json();
    expect(j).toMatchObject({ ok: false, estado: "degradado", componentes: { baseDeDatos: { ok: false, detalle: "BASE_NO_RESPONDE" } } });
    expect(j.despliegue).toEqual({ version: "local", entorno: "local", region: "local" });
  });
});
