// Aviso del resultado de una acción del dueño (pagos y agenda). Cuando la
// acción cambia la reserva de un jugador (confirmar, rechazar, cancelar), trae
// el botón «Avisar al jugador por WhatsApp» con el mensaje ya escrito (RF10).
// Es un enlace wa.me: el dueño lo revisa y lo envía desde su WhatsApp.

export type AvisoDelPanel = {
  error: boolean;
  texto: string;
  /** Enlace wa.me con el aviso; null = el jugador no dejó un celular; undefined = no hay a quién avisar */
  whatsapp?: string | null;
} | null;

export default function AvisoPanel({ aviso }: { aviso: AvisoDelPanel }) {
  if (!aviso) return null;
  const clase = aviso.error ? "aviso aviso--error" : "aviso aviso--ok";
  return (
    <div className={`${clase} aviso-accion`} role={aviso.error ? "alert" : "status"}>
      <span>{aviso.texto}</span>
      {aviso.whatsapp ? (
        <a className="boton boton--wsp boton--chico" href={aviso.whatsapp} target="_blank" rel="noopener noreferrer">
          Avisar al jugador por WhatsApp
        </a>
      ) : aviso.whatsapp === null ? (
        <span className="meta">El jugador no dejó su celular: verá el cambio en su reserva.</span>
      ) : null}
    </div>
  );
}
