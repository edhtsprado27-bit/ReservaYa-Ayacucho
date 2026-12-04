// Verificación de salud del sistema desplegado (GET /api/salud):
// dominio, caso de uso y adaptadores, sin conectarse a Supabase.
import { codigoSeguro } from "@/modules/compartido/dominio/salud";
import { verificarSalud, type DependenciasSalud } from "@/modules/compartido/aplicacion/verificar-salud";

const select = jest.fn();
const config: { url?: string; clave?: string } = { url: "https://proyecto.supabase.co", clave: "sb_publishable_prueba" };
jest.mock("@/modules/compartido/infraestructura/supabase/cliente-publico", () => ({
  get URL_SUPABASE() {
    return config.url;
  },
  get CLAVE_PUBLICA() {
    return config.clave;
  },
  getSupabase: jest.fn(() => ({ from: jest.fn(() => ({ select })) })),
}));

function deps(cambios: Partial<DependenciasSalud> = {}): DependenciasSalud {
  let t = 0;
  return {
    comprobarBaseDeDatos: jest.fn(async () => undefined),
    comprobarAutenticacion: jest.fn(async () => undefined),
    iaConfigurada: () => true,
    reloj: () => (t += 10),
    ...cambios,
  };
}

describe("codigoSeguro", () => {
  it("deja pasar los códigos propios", () => {
    expect(codigoSeguro(new Error("BASE_NO_RESPONDE"))).toBe("BASE_NO_RESPONDE");
  });
  it("resume cualquier otro error para no mostrar datos internos", () => {
    expect(codigoSeguro(new Error("connect ECONNREFUSED 10.0.0.1:5432"))).toBe("NO_RESPONDE");
    expect(codigoSeguro("texto")).toBe("NO_RESPONDE");
  });
});

describe("verificarSalud", () => {
  it("todo responde: ok, con el tiempo de cada componente", async () => {
    const r = await verificarSalud(deps());
    expect(r.ok).toBe(true);
    expect(r.estado).toBe("ok");
    expect(r.componentes.web).toEqual({ ok: true });
    expect(r.componentes.baseDeDatos).toEqual({ ok: true, ms: expect.any(Number) });
    expect(r.componentes.autenticacion.ok).toBe(true);
    expect(r.componentes.ia).toEqual({ configurada: true });
  });

  it("si la base falla queda degradado y dice por qué", async () => {
    const r = await verificarSalud(deps({ comprobarBaseDeDatos: async () => Promise.reject(new Error("BASE_NO_RESPONDE")) }));
    expect(r.ok).toBe(false);
    expect(r.estado).toBe("degradado");
    expect(r.componentes.baseDeDatos).toMatchObject({ ok: false, detalle: "BASE_NO_RESPONDE" });
    expect(r.componentes.autenticacion.ok).toBe(true);
  });

  it("si la autenticación falla también queda degradado", async () => {
    const r = await verificarSalud(deps({ comprobarAutenticacion: async () => Promise.reject(new Error("x")) }));
    expect(r.ok).toBe(false);
    expect(r.componentes.autenticacion).toMatchObject({ ok: false, detalle: "NO_RESPONDE" });
  });

  it("una comprobación que no termina se corta con TIEMPO_AGOTADO", async () => {
    const r = await verificarSalud(deps({ comprobarBaseDeDatos: () => new Promise(() => undefined), limiteMs: 20 }));
    expect(r.componentes.baseDeDatos).toMatchObject({ ok: false, detalle: "TIEMPO_AGOTADO" });
  });

  it("sin clave de IA sigue ok: la IA es opcional", async () => {
    const r = await verificarSalud(deps({ iaConfigurada: () => false }));
    expect(r.ok).toBe(true);
    expect(r.componentes.ia.configurada).toBe(false);
  });
});

describe("adaptadores de salud", () => {
  const { comprobarAutenticacion, comprobarBaseDeDatos, dependenciasSalud } = require("@/modules/compartido/infraestructura/salud");

  it("base de datos: cuenta distritos sin traer filas", async () => {
    select.mockResolvedValueOnce({ error: null, count: 16 });
    await expect(comprobarBaseDeDatos()).resolves.toBeUndefined();
    expect(select).toHaveBeenCalledWith("id", { count: "exact", head: true });
  });

  it("base de datos: un error de Supabase se informa como BASE_NO_RESPONDE", async () => {
    select.mockResolvedValueOnce({ error: { message: "timeout" } });
    await expect(comprobarBaseDeDatos()).rejects.toThrow("BASE_NO_RESPONDE");
  });

  it("autenticación: llama al punto de salud de Supabase Auth con la clave pública", async () => {
    const pedir = jest.fn(async () => ({ ok: true }) as Response);
    await expect(comprobarAutenticacion(pedir)).resolves.toBeUndefined();
    expect(pedir).toHaveBeenCalledWith("https://proyecto.supabase.co/auth/v1/health", {
      headers: { apikey: "sb_publishable_prueba" },
      cache: "no-store",
    });
  });

  it("autenticación: si no responde 200 es AUTH_NO_RESPONDE", async () => {
    const pedir = jest.fn(async () => ({ ok: false }) as Response);
    await expect(comprobarAutenticacion(pedir)).rejects.toThrow("AUTH_NO_RESPONDE");
  });

  it("autenticación: sin URL o clave de Supabase avisa FALTA_CONFIGURAR_SUPABASE", async () => {
    const guardada = config.url;
    config.url = undefined;
    const pedir = jest.fn();
    try {
      await expect(comprobarAutenticacion(pedir)).rejects.toThrow("FALTA_CONFIGURAR_SUPABASE");
      expect(pedir).not.toHaveBeenCalled();
    } finally {
      config.url = guardada;
    }
  });

  it("composition root: arma las cuatro dependencias", async () => {
    const d = dependenciasSalud();
    expect(typeof d.reloj()).toBe("number");
    expect(typeof d.iaConfigurada()).toBe("boolean");
    const original = global.fetch;
    global.fetch = jest.fn(async () => ({ ok: true }) as Response);
    try {
      await expect(d.comprobarAutenticacion()).resolves.toBeUndefined();
    } finally {
      global.fetch = original;
    }
  });
});
