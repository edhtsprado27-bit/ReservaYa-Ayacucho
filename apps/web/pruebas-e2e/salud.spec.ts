// Integración (Sprint 3): la web compilada se comunica con sus componentes.
// GET /api/salud comprueba en vivo la base de datos y Supabase Auth; la página
// principal muestra canchas que salen de PostgreSQL a través de la API.
import { expect, test } from "@playwright/test";

test("la web responde y se comunica con la base de datos y la autenticación", async ({ page, request }) => {
  const r = await request.get("/api/salud");
  expect(r.status()).toBe(200);
  expect(r.headers()["cache-control"]).toBe("no-store");
  const salud = await r.json();
  expect(salud).toMatchObject({
    ok: true,
    estado: "ok",
    componentes: { web: { ok: true }, baseDeDatos: { ok: true }, autenticacion: { ok: true } },
  });

  // La misma cadena que usa una persona: navegador -> API -> PostgreSQL
  const catalogo = await request.get("/api/canchas");
  expect(catalogo.status()).toBe(200);
  const { canchas } = await catalogo.json();
  expect(canchas.map((c: { nombre: string }) => c.nombre)).toContain("Complejo Los Andes");
  await page.goto("/");
  await expect(page.locator("article.tarjeta", { hasText: "Complejo Los Andes" })).toBeVisible();
});
