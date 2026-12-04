// GET /api/salud -> estado del sistema desplegado: la web responde y se comunica
// con la base de datos y la autenticación de Supabase; indica si la IA está configurada.
// Capa: presentación. Nunca se guarda en caché: cada llamada comprueba en vivo.

import { connection, NextResponse } from "next/server";
import { verificarSalud } from "@/modules/compartido/aplicacion/verificar-salud";
import { dependenciasSalud } from "@/modules/compartido/infraestructura/salud";
import { SIN_CACHE } from "@/modules/compartido/presentacion/http";

export async function GET() {
  await connection();
  const reporte = await verificarSalud(dependenciasSalud());
  return NextResponse.json(
    {
      ...reporte,
      despliegue: {
        // Variables que Vercel define solo; en local se ve "local"
        version: (process.env.VERCEL_GIT_COMMIT_SHA ?? "local").slice(0, 7),
        entorno: process.env.VERCEL_ENV ?? "local",
        region: process.env.VERCEL_REGION ?? "local",
      },
      fecha: new Date().toISOString(),
    },
    { status: reporte.ok ? 200 : 503, headers: SIN_CACHE },
  );
}
