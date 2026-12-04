// El mapa sigue funcionando al volver a la portada (botón atrás o enlace).
// Next.js guarda la página anterior oculta (cacheComponents) y, al volver, el
// mapa de Leaflet tiene que crearse de nuevo sin chocar con el anterior.
import { expect, test } from "@playwright/test";

test("al volver al mapa desde una cancha, el mapa se ve y no hay errores", async ({ page }) => {
  const errores: string[] = [];
  page.on("pageerror", (e) => errores.push(e.message));

  await page.goto("/");
  await expect(page.locator(".leaflet-container")).toBeVisible();
  const tarjeta = page.locator("article.tarjeta", { hasText: "Complejo Los Andes" });
  await tarjeta.getByRole("link", { name: "Reservar" }).click();
  await expect(page).toHaveURL(/\/cancha\/complejo-los-andes/);

  // Botón atrás del navegador
  await page.goBack();
  await expect(page).toHaveURL(/\/$/);
  await expect(page.locator(".leaflet-container")).toBeVisible();
  await expect(page.locator(".leaflet-marker-icon").first()).toBeVisible();

  // Ida y vuelta otra vez, ahora con un enlace de la web
  await tarjeta.getByRole("link", { name: "Reservar" }).click();
  await expect(page).toHaveURL(/\/cancha\/complejo-los-andes/);
  await page.goBack();
  await expect(page.locator(".leaflet-container")).toBeVisible();
  await page.goForward();
  await page.goBack();
  await expect(page.locator(".leaflet-marker-icon").first()).toBeVisible();

  expect(errores).toEqual([]);
  await expect(page.getByText("This page couldn't load")).toHaveCount(0);
});
