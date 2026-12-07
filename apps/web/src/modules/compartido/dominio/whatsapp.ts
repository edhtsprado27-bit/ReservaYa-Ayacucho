// Enlaces de WhatsApp (RF15) y avisos de la reserva (RF10). Son enlaces wa.me: abren el chat en el celular o
// en WhatsApp Web con el mensaje ya escrito. No usan la API de WhatsApp, no
// necesitan cuenta de empresa y no cuestan nada.
// Capa: dominio (funciones puras, se usan en el navegador y en el servidor).

/** Celular peruano en 9 dígitos (acepta espacios, guiones y +51), o null */
export function celularPeruano(telefono: string | null | undefined): string | null {
  const d = (telefono ?? "").replace(/\D/g, "").replace(/^51(?=9\d{8}$)/, "");
  return /^9\d{8}$/.test(d) ? d : null;
}

/** https://wa.me/51<celular>?text=<mensaje>, o null si no parece un celular peruano */
export function enlaceWhatsApp(telefono: string | null | undefined, texto?: string): string | null {
  const d = celularPeruano(telefono);
  if (!d) return null;
  return `https://wa.me/51${d}${texto ? `?text=${encodeURIComponent(texto)}` : ""}`;
}

/** "Hola Ana" (solo el primer nombre) o "Hola" */
const saludo = (nombre: string | null | undefined) => {
  const primero = (nombre ?? "").trim().split(/\s+/)[0];
  return primero ? `Hola ${primero}` : "Hola";
};
/** Quita el punto final para poder seguir la oración */
const sinPuntoFinal = (texto: string) => texto.trim().replace(/[.\s]+$/, "");

// Mensajes que ya van escritos al abrir el chat (la persona puede cambiarlos)
export const MENSAJES_WHATSAPP = {
  /** Jugador -> local, desde la ficha del local */
  consultaLocal: (local: string) => `Hola, vi ${local} en ReservaYa Ayacucho y quiero hacer una consulta.`,
  /** Jugador -> local, desde su reserva */
  sobreReserva: (codigo: string, cancha: string, cuando: string) =>
    `Hola, tengo la reserva ${codigo} (${cancha}, ${cuando}) hecha en ReservaYa Ayacucho. Quería consultar:`,
  /** Cualquier persona -> soporte de la plataforma */
  ayuda: (pagina?: string) => `Hola, necesito ayuda con ReservaYa Ayacucho${pagina ? ` (estoy en ${pagina})` : ""}.`,
  /** Cuenta suspendida -> soporte */
  cuentaSuspendida: (nombre?: string | null) =>
    `Hola, mi cuenta de ReservaYa Ayacucho${nombre ? ` (${nombre})` : ""} aparece suspendida y quisiera revisarlo.`,
  /** Local suspendido -> soporte */
  localSuspendido: (local: string) => `Hola, mi local ${local} aparece suspendido en ReservaYa Ayacucho y quisiera revisarlo.`,
  /** Dueño -> jugador, por un pago en revisión */
  pagoAlJugador: (jugador: string | null, local: string, codigo: string) =>
    `Hola${jugador ? ` ${jugador.split(" ")[0]}` : ""}, te escribimos de ${local} por el pago de tu reserva ${codigo}.`,
  /** Dueño de un local del directorio -> soporte: quiere recibir reservas (spec 019) */
  activarDirectorio: (local: string) =>
    `Hola, soy el dueño de ${local} y lo vi en el directorio de ReservaYa Ayacucho. Quiero recibir reservas por la web.`,
  /** Dueño de un local del directorio -> soporte: no quiere aparecer */
  quitarDelDirectorio: (local: string) =>
    `Hola, soy el dueño de ${local} y no quiero que aparezca en el directorio de ReservaYa Ayacucho. Por favor, quítenlo.`,
  /** Admin -> dueño de un local */
  adminAlDueno: (dueno: string | null, local: string) =>
    `Hola${dueno ? ` ${dueno.split(" ")[0]}` : ""}, te escribimos del equipo de ReservaYa Ayacucho por tu local ${local}.`,
  /** Admin -> cualquier cuenta */
  adminAUsuario: (nombre: string) => `Hola ${nombre.split(" ")[0]}, te escribimos del equipo de ReservaYa Ayacucho.`,

  // Avisos de la reserva (RF10). `cuando` sale de cuandoTexto(); los montos ya con soles()
  /** Dueño -> jugador, al confirmar el pago del adelanto */
  reservaConfirmada: (jugador: string | null, local: string, codigo: string, cuando: string, falta: string | null) =>
    `${saludo(jugador)}, tu reserva ${codigo} en ${local} para ${cuando} está confirmada. ` +
    `${falta ? `El resto (${falta}) lo pagas en el local. ` : ""}Muestra tu código al llegar. ¡Te esperamos!`,
  /** Dueño -> jugador, al rechazar el pago (puede enviar otra captura mientras siga apartada) */
  pagoRechazado: (jugador: string | null, local: string, codigo: string, motivo: string, enlace: string | null) =>
    `${saludo(jugador)}, revisamos el pago de tu reserva ${codigo} en ${local} y no lo pudimos confirmar: ${sinPuntoFinal(motivo)}. ` +
    `Puedes enviar otra captura desde tu reserva mientras siga apartada${enlace ? `: ${enlace}` : "."}`,
  /** Dueño -> jugador, cuando el local cancela la reserva */
  reservaCancelada: (jugador: string | null, local: string, codigo: string, cuando: string, motivo: string, pagado: string | null) =>
    `${saludo(jugador)}, lo sentimos: cancelamos tu reserva ${codigo} en ${local} (${cuando}). Motivo: ${sinPuntoFinal(motivo)}. ` +
    (pagado
      ? `Ya pagaste ${pagado}: respóndenos para acordar la devolución o pasar tu partido a otra hora.`
      : "Si quieres, respóndenos y te buscamos otra hora."),
  /** Dueño -> jugador, recordatorio antes del partido */
  recordatorio: (jugador: string | null, local: string, codigo: string, cuando: string, falta: string | null) =>
    `${saludo(jugador)}, te recordamos tu partido en ${local}: ${cuando}. Tu código es ${codigo}.` +
    `${falta ? ` Falta pagar ${falta} en el local.` : ""} ¡Te esperamos!`,
};
