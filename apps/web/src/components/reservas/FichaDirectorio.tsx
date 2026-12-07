// Ficha de un local del directorio (RF16, spec 019): muestra dónde está y cómo
// llegar, pero todavía no recibe reservas, así que no hay grilla. Al dueño se
// le invita a activar las reservas (gratis) o a pedir que lo quitemos, por el
// WhatsApp de ayuda de la plataforma (enlace wa.me, sin API ni costo).
// No se muestra ningún teléfono del local: no lo publicamos sin permiso del dueño.

import { enlaceGoogleMaps, enlaceWaze } from "@/modules/catalogo/dominio/ubicacion";
import { enlaceWhatsApp, MENSAJES_WHATSAPP } from "@/modules/compartido/dominio/whatsapp";
import type { LocalPublico } from "@/modules/reservas/dominio/reserva";

type Props = { local: LocalPublico; whatsappSoporte: string | null };

export default function FichaDirectorio({ local, whatsappSoporte }: Props) {
  const activar = enlaceWhatsApp(whatsappSoporte, MENSAJES_WHATSAPP.activarDirectorio(local.nombre));
  const quitar = enlaceWhatsApp(whatsappSoporte, MENSAJES_WHATSAPP.quitarDelDirectorio(local.nombre));
  const deportes = [...new Set(local.canchas.map((c) => c.deporte))];

  return (
    <>
      <section className="directorio-panel" aria-labelledby="t-directorio">
        <span className="etiqueta etiqueta--directorio">Directorio · aún sin reservas</span>
        <h2 id="t-directorio">Este local todavía no recibe reservas en ReservaYa</h2>
        <p>Te mostramos dónde está para que puedas ir. Para jugar aquí, pregunta por los horarios en el mismo local.</p>
        {deportes.length > 0 && <p className="meta">Canchas: {deportes.join(", ")}</p>}
        <div className="ficha-acciones">
          <a className="boton" href={enlaceGoogleMaps(local)} target="_blank" rel="noopener noreferrer">
            Cómo llegar
          </a>
          <a className="boton boton--claro" href={enlaceWaze(local)} target="_blank" rel="noopener noreferrer">
            Waze
          </a>
        </div>
        <p className="meta">La ubicación la tomó el equipo de ReservaYa. Si algo no coincide, avísanos.</p>
      </section>

      <section className="directorio-panel directorio-dueno" aria-labelledby="t-dueno">
        <h2 id="t-dueno">¿Eres el dueño de {local.nombre}?</h2>
        <p>
          Recibe reservas con adelanto por Yape o Plin y ordena tu agenda, sin pagar nada. Escríbenos y lo activamos con tus
          datos exactos: precios y horario.
        </p>
        {activar && quitar ? (
          <div className="ficha-acciones">
            <a className="boton boton--wsp" href={activar} target="_blank" rel="noopener noreferrer">
              Activa las reservas gratis
            </a>
            <a className="boton boton--claro" href={quitar} target="_blank" rel="noopener noreferrer">
              Pedir que lo quitemos
            </a>
          </div>
        ) : (
          <p className="meta">Escríbenos a ReservaYa Ayacucho para activarlo o para que lo quitemos del directorio.</p>
        )}
      </section>
    </>
  );
}
