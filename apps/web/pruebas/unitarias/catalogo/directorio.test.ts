// Directorio de canchas (RF16, spec 019): locales que se ven en el mapa pero
// todavía no reciben reservas. Pruebas de cada capa con datos falsos: validación,
// repositorios (qué función de la base llaman), cachés, acciones del admin,
// agenda, asistente y mensajes. Las reglas de la base se prueban en PostgreSQL.
import { verLocalesConAgenda } from "@/modules/agenda/aplicacion/agenda.casos-de-uso";
import type { AgendaRepositorio } from "@/modules/agenda/dominio/agenda.repositorio";
import { consultarAsistente } from "@/modules/asistente/aplicacion/asistente.casos-de-uso";
import type { FuenteCanchas } from "@/modules/asistente/dominio/asistente.puertos";
import type { CatalogoRepositorio } from "@/modules/catalogo/dominio/catalogo.repositorio";
import { validarNuevaCancha } from "@/modules/catalogo/dominio/validar-nueva-cancha";
import { CatalogoEnCache } from "@/modules/catalogo/infraestructura/catalogo-en-cache";
import { filaACancha, SupabaseCatalogoRepositorio, type FilaCatalogo } from "@/modules/catalogo/infraestructura/supabase-catalogo.repositorio";
import { enlaceWhatsApp, MENSAJES_WHATSAPP } from "@/modules/compartido/dominio/whatsapp";
import { gestionarLocal } from "@/modules/locales/aplicacion/locales.casos-de-uso";
import type { LocalesRepositorio } from "@/modules/locales/dominio/locales.repositorio";
import { validarPedidoAdmin } from "@/modules/locales/dominio/pedidos-locales";
import { LocalesConVistasFrescas, localesConSesion } from "@/modules/locales/infraestructura/composicion";
import { aLocalAdmin } from "@/modules/locales/infraestructura/mapeo-locales";
import { aLocal } from "@/modules/reservas/infraestructura/mapeo-reservas";
import { traducirErrorReservas } from "@/modules/reservas/infraestructura/traducir-error-reservas";
import { CATALOGO, cancha, grilla, local } from "../../apoyo/asistente-datos";
import { crearSupabaseFalso, ID_LOCAL } from "../../apoyo/supabase-falso";

jest.mock("next/cache", () => ({ revalidateTag: jest.fn(), cacheLife: jest.fn(), cacheTag: jest.fn() }));
jest.mock("@/modules/catalogo/infraestructura/composicion", () => ({ olvidarCatalogoPublico: jest.fn() }));

const sinRefrescar = () => undefined;
const lugar = { nombre: "Grass Nuevo", distrito: "Carmen Alto", lat: -13.1755, lng: -74.2222 };

describe("registrar en el directorio", () => {
  it("con «Solo directorio» no se guarda teléfono ni precio", () => {
    expect(validarNuevaCancha({ ...lugar, directorio: true, telefono: "966123456", precioDesde: 50, techada: true })).toEqual({
      ...lugar,
      direccion: undefined,
      referencia: undefined,
      deportes: undefined,
      techada: true,
      directorio: true,
    });
  });

  it("sin la casilla (o con un valor que no es true) es un registro normal", () => {
    for (const directorio of [undefined, false, "true", 1]) {
      const r = validarNuevaCancha({ ...lugar, directorio, telefono: "966123456", precioDesde: 50 });
      expect(r).not.toHaveProperty("directorio");
      expect(r).toEqual(expect.objectContaining({ telefono: "966123456", precioDesde: 50 }));
    }
  });

  it("llama a fn_registrar_directorio sin teléfono ni precio; lo normal sigue en fn_proponer_local", async () => {
    const { db, rpc } = crearSupabaseFalso({
      fn_registrar_directorio: { data: { id: ID_LOCAL, slug: "grass-nuevo", estado: "approved", reservas: false } },
      fn_proponer_local: { data: { id: ID_LOCAL, slug: "grass-nuevo", estado: "pending_review" } },
    });
    const repo = new SupabaseCatalogoRepositorio(db);

    expect(await repo.proponer(validarNuevaCancha({ ...lugar, directorio: true, deportes: ["Vóley"] }))).toEqual(
      expect.objectContaining({ estado: "approved", reservas: false }),
    );
    expect(rpc).toHaveBeenLastCalledWith("fn_registrar_directorio", {
      p_nombre: "Grass Nuevo",
      p_distrito: "Carmen Alto",
      p_lat: -13.1755,
      p_lng: -74.2222,
      p_direccion: null,
      p_referencia: null,
      p_deportes: ["voley"],
      p_techada: false,
    });

    await repo.proponer(validarNuevaCancha({ ...lugar, precioDesde: 40 }));
    expect(rpc).toHaveBeenLastCalledWith("fn_proponer_local", expect.objectContaining({ p_precio: 40, p_telefono: null }));
  });

  it("si no es admin, la base responde SOLO_ADMIN (403)", async () => {
    const { db } = crearSupabaseFalso({ fn_registrar_directorio: { error: { code: "P0001", message: "SOLO_ADMIN" } } });
    await expect(new SupabaseCatalogoRepositorio(db).proponer({ ...lugar, directorio: true })).rejects.toEqual(
      expect.objectContaining({ codigo: "SOLO_ADMIN", status: 403 }),
    );
  });

  it("publicar en el directorio borra la caché del mapa; dejar en revisión no", async () => {
    const origen = {
      leerPublicadas: jest.fn(async () => ({ canchas: [], generado: "2026-12-07T00:00:00.000Z" })),
      proponer: jest.fn(async () => ({ id: ID_LOCAL, slug: "x", estado: "pending_review" })),
    } as unknown as jest.Mocked<CatalogoRepositorio>;
    const cache = new CatalogoEnCache(origen);
    await cache.leerPublicadas();
    await cache.proponer(lugar);
    await cache.leerPublicadas();
    expect(origen.leerPublicadas).toHaveBeenCalledTimes(1);

    origen.proponer.mockResolvedValueOnce({ id: ID_LOCAL, slug: "x", estado: "approved", reservas: false });
    await cache.proponer({ ...lugar, directorio: true });
    await cache.leerPublicadas();
    expect(origen.leerPublicadas).toHaveBeenCalledTimes(2);
  });
});

describe("lo que ve el jugador", () => {
  const fila: FilaCatalogo = {
    id: ID_LOCAL, slug: "grass-nuevo", nombre: "Grass Nuevo", distrito: "Carmen Alto", direccion: "Por confirmar",
    referencia: null, lat: "-13.1755", lng: "-74.2222", deportes: ["futbol"], techada: false, precio_desde: null,
    telefono: null, rating: null, total_resenas: null,
  };

  it("el mapa sabe qué locales están en el directorio (antes de 014, todos con reservas)", () => {
    expect(filaACancha({ ...fila, reservas: false }).reservas).toBe(false);
    expect(filaACancha({ ...fila, reservas: true }).reservas).toBe(true);
    expect(filaACancha(fila).reservas).toBe(true);
  });

  it("la ficha también", () => {
    const base = { id: ID_LOCAL, slug: "grass-nuevo", nombre: "Grass Nuevo", distrito: "Carmen Alto", lat: -13.17, lng: -74.22 };
    expect(aLocal({ ...base, reservas: false }).reservas).toBe(false);
    expect(aLocal(base).reservas).toBe(true);
  });

  it("reservar en el directorio responde 409 con un mensaje claro", () => {
    const e = traducirErrorReservas({ code: "P0001", message: "LOCAL_SIN_RESERVAS" });
    expect(e).toEqual(expect.objectContaining({ codigo: "LOCAL_SIN_RESERVAS", status: 409 }));
    expect(e.message).toMatch(/todavía no recibe reservas/);
  });

  it("el asistente no recomienda locales del directorio", async () => {
    const directorio = cancha({ slug: "grass-directorio", nombre: "Grass del Directorio", precioDesde: 10, servicios: ["duchas"], reservas: false });
    const fuente: FuenteCanchas = {
      publicadas: jest.fn(async () => [directorio, ...CATALOGO]),
      local: jest.fn(async (slug: string) => local(slug)),
      turnos: jest.fn(async (localId: string, fecha: string) => grilla(`${localId.replace("local-", "")}-c1`, fecha, ["19:00"])),
    };
    const deps = { fuente, ia: null, ahora: new Date("2026-11-22T15:30:00Z") };

    const conDuchas = await consultarAsistente(deps, { mensaje: "canchas con duchas en Carmen Alto" });
    expect(conDuchas.recomendaciones.map((r) => r.slug)).toEqual(["los-andes"]);

    const futbol = await consultarAsistente(deps, { mensaje: "fútbol en Carmen Alto mañana a las 7" });
    expect(futbol.recomendaciones.map((r) => r.slug)).not.toContain("grass-directorio");
    expect(fuente.local).not.toHaveBeenCalledWith("grass-directorio");
  });

  it("el dueño escribe al soporte con el mensaje ya escrito", () => {
    expect(MENSAJES_WHATSAPP.activarDirectorio("Grass Nuevo")).toBe(
      "Hola, soy el dueño de Grass Nuevo y lo vi en el directorio de ReservaYa Ayacucho. Quiero recibir reservas por la web.",
    );
    expect(MENSAJES_WHATSAPP.quitarDelDirectorio("Grass Nuevo")).toMatch(/no quiero que aparezca en el directorio/);
    expect(enlaceWhatsApp("966 123 456", MENSAJES_WHATSAPP.activarDirectorio("Grass Nuevo"))).toMatch(
      /^https:\/\/wa\.me\/51966123456\?text=Hola%2C%20soy%20el%20due%C3%B1o/,
    );
  });
});

describe("el admin activa las reservas o pasa un local al directorio", () => {
  it("acepta las dos acciones nuevas", () => {
    expect(validarPedidoAdmin({ accion: "activar_reservas" })).toEqual({ accion: "activar_reservas" });
    expect(validarPedidoAdmin({ accion: "pasar_a_directorio", motivo: "x" })).toEqual({ accion: "pasar_a_directorio" });
    expect(() => validarPedidoAdmin({ accion: "activar" })).toThrow(expect.objectContaining({ status: 400 }));
  });

  it("gestionarLocal llama a cambiarReservas con true o false", async () => {
    const repo = { cambiarReservas: jest.fn(async () => ({ id: ID_LOCAL, slug: "x", reservas: true })) } as unknown as LocalesRepositorio;
    await gestionarLocal(repo, ID_LOCAL, { accion: "activar_reservas" });
    await gestionarLocal(repo, ID_LOCAL, { accion: "pasar_a_directorio" });
    expect((repo.cambiarReservas as jest.Mock).mock.calls).toEqual([[ID_LOCAL, true], [ID_LOCAL, false]]);
    expect(() => gestionarLocal(repo, "no-es-uuid", { accion: "activar_reservas" })).toThrow(expect.objectContaining({ status: 400 }));
  });

  it("llama a fn_reservas_local y renueva la ficha y el mapa del local", async () => {
    const { db, rpc } = crearSupabaseFalso({ fn_reservas_local: { data: { id: ID_LOCAL, slug: "grass-nuevo", reservas: true } } });
    const refrescar = jest.fn();
    expect(await localesConSesion(db, refrescar).cambiarReservas(ID_LOCAL, true)).toEqual({ id: ID_LOCAL, slug: "grass-nuevo", reservas: true });
    expect(rpc).toHaveBeenCalledWith("fn_reservas_local", { p_local: ID_LOCAL, p_activar: true });
    expect(refrescar).toHaveBeenCalledWith("grass-nuevo");
  });

  it.each([
    ["FALTAN_PRECIOS", /una cancha con precio/],
    ["FALTA_YAPE", /Yape o Plin/],
    ["TIENE_RESERVAS_FUTURAS", /reservas pendientes/],
    ["LOCAL_SIN_CAMBIO", /ya está así/],
  ])("si la base responde %s, el admin ve un mensaje claro (409) y no se renueva nada", async (codigo, texto) => {
    const { db } = crearSupabaseFalso({ fn_reservas_local: { error: { code: "P0001", message: codigo } } });
    const refrescar = jest.fn();
    const repo = new LocalesConVistasFrescas(localesConSesion(db, sinRefrescar), refrescar);
    await expect(repo.cambiarReservas(ID_LOCAL, true)).rejects.toEqual(expect.objectContaining({ codigo, status: 409, message: expect.stringMatching(texto) }));
    expect(refrescar).not.toHaveBeenCalled();
  });

  it("la lista del admin dice si está en el directorio y qué le falta para activarlo", () => {
    expect(aLocalAdmin({ id: ID_LOCAL, reservas: false, con_precio: true, con_yape: false })).toEqual(
      expect.objectContaining({ reservas: false, conPrecio: true, conYape: false }),
    );
    expect(aLocalAdmin({ id: ID_LOCAL })).toEqual(expect.objectContaining({ reservas: true }));
  });
});

describe("panel del dueño", () => {
  it("la agenda no muestra los locales del directorio (todavía no reciben reservas)", async () => {
    const repo = {
      misLocales: jest.fn(async () => [
        { id: "a", nombre: "Con reservas", estado: "approved", reservas: true },
        { id: "b", nombre: "Del directorio", estado: "approved", reservas: false },
        { id: "c", nombre: "Suspendido", estado: "suspended", reservas: true },
        { id: "d", nombre: "En revisión", estado: "pending_review", reservas: true },
      ]),
    } as unknown as AgendaRepositorio;
    expect((await verLocalesConAgenda(repo)).map((l) => l.id)).toEqual(["a", "c"]);
  });

  it("en «Publicadas» el dueño ve que su local está en el directorio", async () => {
    const falso = crearSupabaseFalso();
    falso.filasTabla.push({ id: ID_LOCAL, name: "Grass Nuevo", address: "Por confirmar", accepts_bookings: false, districts: { name: "Carmen Alto" } });
    expect(await new SupabaseCatalogoRepositorio(falso.db).listarPublicadasDe("dueno-1")).toEqual([
      { id: ID_LOCAL, nombre: "Grass Nuevo", direccion: "Por confirmar", distrito: "Carmen Alto", reservas: false },
    ]);
    expect(falso.consulta.select).toHaveBeenCalledWith(expect.stringContaining("accepts_bookings"));
  });

  it("el dueño asignado ve su local del directorio para configurarlo", async () => {
    const { db } = crearSupabaseFalso({
      fn_mis_locales_pago: { data: [{ id: ID_LOCAL, nombre: "Grass Nuevo", estado: "approved", reservas: false }] },
    });
    expect(await localesConSesion(db, sinRefrescar).misLocales()).toEqual([
      { id: ID_LOCAL, nombre: "Grass Nuevo", estado: "approved", reservas: false },
    ]);
  });
});
