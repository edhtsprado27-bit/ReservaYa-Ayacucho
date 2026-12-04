// Estado de salud del sistema desplegado (dominio, sin dependencias).
// Lo usa GET /api/salud para comprobar en vivo que la web se comunica con sus
// componentes: la base de datos y la autenticación de Supabase, y la IA.

/** Resultado de comprobar un componente */
export interface EstadoComponente {
  ok: boolean;
  /** Milisegundos que tardó la comprobación */
  ms: number;
  /** Código del problema, solo si falló (nunca un mensaje interno) */
  detalle?: string;
}

export interface ReporteSalud {
  /** true si todos los componentes obligatorios responden */
  ok: boolean;
  estado: "ok" | "degradado";
  componentes: {
    web: { ok: true };
    baseDeDatos: EstadoComponente;
    autenticacion: EstadoComponente;
    /** La IA es opcional: sin clave, los pagos pasan a revisión manual (ADR-005) */
    ia: { configurada: boolean };
  };
}

/** Solo se muestran códigos propios (MAYUSCULAS_CON_GUION); cualquier otro error se resume */
export function codigoSeguro(e: unknown): string {
  const m = e instanceof Error ? e.message : "";
  return /^[A-Z][A-Z_]{2,40}$/.test(m) ? m : "NO_RESPONDE";
}
