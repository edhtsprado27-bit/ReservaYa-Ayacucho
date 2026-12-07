// Directorio de canchas (RF16, spec 019): el admin publica locales que todavía
// no usan ReservaYa. Se ven en el mapa con el pin gris y su ficha dice cómo
// llegar, pero no reciben reservas hasta que el admin las activa.
import { expect, test, type Page } from "@playwright/test";
import { abrirComo, abrirGrilla, mananaLima, principal, sesionDe } from "./apoyo";

test.use({ storageState: sesionDe("admin") });
test.describe.configure({ mode: "serial" });

const NUEVO = "Grass Recién Llegado";
const CANCHA_DIRECTORIO = "e2e00000-0000-4000-8000-0000000000c5"; // de Grass del Directorio (datos-e2e.sql)
const localAdmin = (page: Page, nombre: string) => principal(page).locator("li.local-admin", { hasText: nombre });

async function buscarEnElMapa(page: Page, nombre: string) {
  await page.goto("/");
  await page.getByLabel("Buscar canchas").fill(nombre);
  return page.locator("article.tarjeta", { hasText: nombre });
}

test("el admin publica una cancha en el directorio y se ve al instante, con el pin gris", async ({ page, browser }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "+ Agregar cancha" }).click();
  await expect(page.locator("#f-directorio")).toBeChecked(); // el admin carga sobre todo el directorio
  await expect(page.locator("#f-telefono")).toHaveCount(0); // sin teléfono ni precio
  await expect(page.locator("#f-precio")).toHaveCount(0);

  await page.locator(".leaflet-container").click({ position: { x: 140, y: 120 } });
  await page.locator("#f-nombre").fill(NUEVO);
  await page.getByRole("button", { name: "Publicar en el directorio" }).click();
  await expect(page.getByRole("status").filter({ hasText: "ya aparece en el mapa como directorio" })).toBeVisible();

  const tarjeta = page.locator("article.tarjeta", { hasText: NUEVO });
  await expect(tarjeta.locator(".etiqueta--directorio")).toHaveText("Directorio · aún sin reservas");
  await expect(tarjeta.getByRole("link", { name: "Ver ficha" })).toBeVisible();

  // Un visitante ya la ve, sin pasar por «En revisión»
  const { contexto, page: visitante } = await abrirComo(browser, null);
  const suya = await buscarEnElMapa(visitante, NUEVO);
  await expect(suya.locator(".etiqueta--directorio")).toBeVisible();
  await expect(suya.getByRole("link", { name: "Reservar" })).toHaveCount(0);
  await visitante.getByLabel("Buscar canchas").fill("");
  await expect(visitante.locator(".ry-pin:not(.ry-pin--directorio)").first()).toBeVisible(); // los que reciben reservas
  await visitante.getByLabel("Buscar canchas").fill("Grass");
  await expect(visitante.locator(".ry-pin--directorio")).toHaveCount(2); // el nuevo y Grass del Directorio
  await visitante.locator(".contenido").screenshot({ path: "pruebas-e2e/resultados/evidencia-directorio-mapa.png" });
  await contexto.close();
});

test("la ficha del directorio dice cómo llegar, sin grilla, y la base no deja reservar", async ({ page, browser }) => {
  const { contexto, page: visitante } = await abrirComo(browser, null);
  const { contexto: c2, page: jugador } = await abrirComo(browser, "jugador2");
  try {
    await visitante.goto("/cancha/grass-del-directorio");
    const ficha = principal(visitante);
    await expect(ficha.getByRole("heading", { name: "Este local todavía no recibe reservas en ReservaYa" })).toBeVisible();
    await expect(ficha.getByRole("link", { name: "Cómo llegar" })).toHaveAttribute("href", /google\.com\/maps/);
    await expect(ficha.locator(".grilla")).toHaveCount(0);
    await expect(ficha.getByText("Escríbenos a ReservaYa Ayacucho")).toBeVisible(); // aún sin WhatsApp de ayuda

    // Con el WhatsApp de ayuda configurado, el dueño tiene sus dos botones con el mensaje escrito
    await page.request.put("/api/admin/ajustes", { data: { whatsappSoporte: "966 111 222" } });
    await visitante.reload();
    await expect(ficha.getByRole("link", { name: "Activa las reservas gratis" })).toHaveAttribute(
      "href",
      /^https:\/\/wa\.me\/51966111222\?text=Hola%2C%20soy%20el%20due%C3%B1o%20de%20Grass%20del%20Directorio/,
    );
    await expect(ficha.getByRole("link", { name: "Pedir que lo quitemos" })).toHaveAttribute("href", /no%20quiero%20que%20aparezca/);
    await visitante.screenshot({ path: "pruebas-e2e/resultados/evidencia-directorio-ficha.png", fullPage: true });

    // Aunque alguien llame a la API directo, la base rechaza la reserva
    const fecha = mananaLima();
    const r = await jugador.request.post("/api/reservas", {
      data: { canchaId: CANCHA_DIRECTORIO, inicio: `${fecha}T10:00:00-05:00`, fin: `${fecha}T11:00:00-05:00`, clave: "e2e-directorio-0001" },
    });
    expect(r.status()).toBe(409);
    expect(await r.json()).toEqual(expect.objectContaining({ ok: false, codigo: "LOCAL_SIN_RESERVAS" }));
  } finally {
    await page.request.put("/api/admin/ajustes", { data: { whatsappSoporte: "" } });
    await contexto.close();
    await c2.close();
  }
});

test("el admin activa las reservas (pide precio y Yape) y puede devolverlo al directorio", async ({ page, browser }) => {
  await page.goto("/admin");
  // El recién publicado no tiene precio ni Yape: la base no deja activarlo
  const nuevo = localAdmin(page, NUEVO);
  await expect(nuevo).toContainText("falta una cancha con precio y el Yape o Plin");
  await nuevo.getByRole("button", { name: "Activar reservas" }).click();
  await expect(nuevo.getByRole("alert")).toContainText("necesita al menos una cancha con precio");

  // Grass del Directorio ya tiene precio y Yape (como si el dueño los hubiera cargado)
  const listo = localAdmin(page, "Grass del Directorio");
  await expect(listo.locator(".etiqueta--directorio")).toBeVisible();
  await expect(listo).toContainText("Listo para activar");
  await expect(listo.getByRole("link", { name: "Agenda" })).toHaveCount(0);
  await page.screenshot({ path: "pruebas-e2e/resultados/evidencia-directorio-admin.png", fullPage: true });
  await listo.getByRole("button", { name: "Activar reservas" }).click();
  await expect(listo.getByRole("status")).toContainText("ya recibe reservas");

  const { contexto, page: visitante } = await abrirComo(browser, null);
  try {
    await abrirGrilla(visitante, "grass-del-directorio", mananaLima());
    await expect(principal(visitante).getByRole("heading", { name: "Este local todavía no recibe reservas en ReservaYa" })).toHaveCount(0);

    // Y vuelve al directorio (no tiene reservas futuras)
    await localAdmin(page, "Grass del Directorio").getByRole("button", { name: "Pasar al directorio" }).click();
    await expect(localAdmin(page, "Grass del Directorio").getByRole("status")).toContainText("pasó al directorio");
    await visitante.goto("/cancha/grass-del-directorio");
    await expect(principal(visitante).getByRole("heading", { name: "Este local todavía no recibe reservas en ReservaYa" })).toBeVisible();
  } finally {
    await contexto.close();
  }
});
