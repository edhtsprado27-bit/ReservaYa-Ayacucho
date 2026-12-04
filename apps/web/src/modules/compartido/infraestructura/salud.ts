// Adaptadores de las comprobaciones de salud: hablan con Supabase de verdad.

import type { DependenciasSalud } from "../aplicacion/verificar-salud";
import { iaConfigurada } from "./openrouter";
import { CLAVE_PUBLICA, getSupabase, URL_SUPABASE } from "./supabase/cliente-publico";

/** Base de datos: cuenta los distritos (tabla pública y pequeña) sin traer filas */
export async function comprobarBaseDeDatos(): Promise<void> {
  const { error } = await getSupabase().from("districts").select("id", { count: "exact", head: true });
  if (error) throw new Error("BASE_NO_RESPONDE");
}

/** Supabase Auth: su punto de salud responde 200 si el servicio de cuentas está activo */
export async function comprobarAutenticacion(pedir: typeof fetch = fetch): Promise<void> {
  if (!URL_SUPABASE || !CLAVE_PUBLICA) throw new Error("FALTA_CONFIGURAR_SUPABASE");
  const r = await pedir(`${URL_SUPABASE}/auth/v1/health`, { headers: { apikey: CLAVE_PUBLICA }, cache: "no-store" });
  if (!r.ok) throw new Error("AUTH_NO_RESPONDE");
}

/** Composition root de la verificación de salud */
export function dependenciasSalud(): DependenciasSalud {
  return {
    comprobarBaseDeDatos,
    comprobarAutenticacion: () => comprobarAutenticacion(),
    iaConfigurada,
    reloj: () => performance.now(),
  };
}
