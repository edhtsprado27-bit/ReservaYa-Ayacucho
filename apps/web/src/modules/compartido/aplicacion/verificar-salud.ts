// Caso de uso: verificar la salud del sistema desplegado.
// Recibe las comprobaciones como funciones (puertos), así se prueba sin Supabase.

import { codigoSeguro, type EstadoComponente, type ReporteSalud } from "../dominio/salud";

export interface DependenciasSalud {
  comprobarBaseDeDatos: () => Promise<void>;
  comprobarAutenticacion: () => Promise<void>;
  iaConfigurada: () => boolean;
  /** Reloj en milisegundos (inyectable para las pruebas) */
  reloj: () => number;
  /** Tiempo máximo por comprobación */
  limiteMs?: number;
}

function conLimite(promesa: Promise<void>, ms: number): Promise<void> {
  let temporizador: ReturnType<typeof setTimeout> | undefined;
  const tiempo = new Promise<void>((_, rechazar) => {
    temporizador = setTimeout(() => rechazar(new Error("TIEMPO_AGOTADO")), ms);
  });
  return Promise.race([promesa, tiempo]).finally(() => clearTimeout(temporizador));
}

async function medir(comprobar: () => Promise<void>, reloj: () => number, limiteMs: number): Promise<EstadoComponente> {
  const inicio = reloj();
  try {
    await conLimite(comprobar(), limiteMs);
    return { ok: true, ms: Math.round(reloj() - inicio) };
  } catch (e) {
    return { ok: false, ms: Math.round(reloj() - inicio), detalle: codigoSeguro(e) };
  }
}

/** Comprueba la base de datos y la autenticación al mismo tiempo */
export async function verificarSalud(deps: DependenciasSalud): Promise<ReporteSalud> {
  const limite = deps.limiteMs ?? 5000;
  const [baseDeDatos, autenticacion] = await Promise.all([
    medir(deps.comprobarBaseDeDatos, deps.reloj, limite),
    medir(deps.comprobarAutenticacion, deps.reloj, limite),
  ]);
  const ok = baseDeDatos.ok && autenticacion.ok;
  return {
    ok,
    estado: ok ? "ok" : "degradado",
    componentes: { web: { ok: true }, baseDeDatos, autenticacion, ia: { configurada: deps.iaConfigurada() } },
  };
}
