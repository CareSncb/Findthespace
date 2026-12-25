import { test, expect } from "@playwright/test";
for (const [width, height] of [
  [430, 932],
  [932, 430],
  [820, 1180],
  [1180, 820],
]) {
  test(width + " × " + height, async ({ page }, info) => {
    await page.setViewportSize({ width, height });
    const errors: string[] = [];
    page.on("pageerror", (e) => errors.push(e.message));
    await page.goto("/");
    const button = (name: string) =>
      page.getByRole("button", { name, exact: true });
    const snap = async (name: string) => {
      await page.waitForTimeout(600);
      await page.screenshot({ path: info.outputPath(name + ".png") });
      expect(
        await page.evaluate(
          () =>
            [...document.querySelectorAll("button")].every(
              (b) =>
                b.getClientRects().length === 0 ||
                (b.offsetWidth >= 64 && b.offsetHeight >= 64),
            ) && document.documentElement.scrollWidth <= innerWidth,
        ),
      ).toBe(true);
    };
    await snap("home");
    await page.getByText("Je m’amuse").click();
    await page.getByText("🐱").click();
    await snap("studio");
    await button("ventre large").click();
    await button("Annuler").click();
    await button("Rétablir").click();
    await button("Suite").click();
    await button("tête rond").click();
    await button("Suite").click();
    await button("bouche").click();
    await button("bouche rond").click();
    await button("Suite").click();
    await button("pieds").click();
    await button("pieds rond").click();
    await button("Suite").click();
    await button("couronne").click();
    await button("couronne rond").click();
    await button("Suite").click();
    await button("Peindre bleu").click();
    const box = await page.locator(".scene").boundingBox();
    if (!box) throw Error("Scène absente");
    await page.touchscreen.tap(
      box.x + box.width / 2,
      box.y + box.height * 0.59,
    );
    await snap("paint");
    await page.getByLabel("Lettres du socle").fill("LEO");
    await page.reload();
    await page.getByText("Mes jouets").click();
    await button("Ouvrir").click();
    await expect(page.getByLabel("Lettres du socle")).toHaveValue("LEO");
    await button("Terminer").click();
    await snap("podium");
    await page.getByText("Donner à papa").click();
    await button("Accueil").click();
    const lock = button("Parents");
    await lock.hover();
    await page.mouse.down();
    await page.waitForTimeout(3200);
    await page.mouse.up();
    const [a, b] = (await page.locator("form").innerText())
      .match(/\d+/g)!
      .map(Number);
    await page.locator("form input").fill(String(a * b));
    await page.locator("form button").click();
    await page.waitForTimeout(1200);
    await snap("parent");
    for (const name of ["3MF multicolore", "STL monochrome"]) {
      const download = page.waitForEvent("download");
      await button(name).click({ timeout: 8000 });
      expect(await (await download).failure()).toBeNull();
    }
    if (width === 430) {
      await button("Conception 3D avancée").click();
      await page.getByLabel("Nouveau projet").selectOption("5");
      await expect(page.locator(".metrics")).toContainText("64 × 64", {
        timeout: 15000,
      });
      await button("‹ Parent").click();
      await page.getByLabel("Projet CAO").selectOption("1");
      await expect(
        page.getByText(/Un solide fermé après combinaison/),
      ).toBeVisible({ timeout: 18000 });
      await page.locator("article canvas").scrollIntoViewIfNeeded();
      await page.screenshot({ path: info.outputPath("fusion.png") });
      const download = page.waitForEvent("download");
      await button("3MF multicolore").click();
      await (await download).saveAs(info.outputPath("Leo-socle.3mf"));
    }
    await button("Accueil").click();
    await page.getByText("Je crée").click();
    await page.getByText("🤖").click();
    await button("Étirer").click();
    await button("Copier").click();
    await button("Trouer").click();
    await snap("free");
    expect(errors).toEqual([]);
  });
}
for (const [width, height] of [
  [430, 932],
  [932, 430],
  [820, 1180],
  [1180, 820],
]) {
  test("CAO " + width, async ({ page }, info) => {
    test.setTimeout(100000);
    await page.setViewportSize({ width, height });
    const errors: string[] = [];
    page.on("pageerror", (e) => errors.push(e.message));
    page.on("console", (e) => {
      if (e.type() === "error") console.log(e.text().slice(0, 200));
    });
    const click = (name: string) =>
      page.getByRole("button", { name, exact: true }).click();
    async function open() {
      await page.goto("/");
      await page.getByLabel("Parents").hover();
      await page.mouse.down();
      await page.waitForTimeout(3200);
      await page.mouse.up();
      const [a, b] = (await page.locator("form").innerText())
        .match(/\d+/g)!
        .map(Number);
      await page.locator("form input").fill(String(a * b));
      await page.locator("form button").click();
      await click("Conception 3D avancée");
    }
    await open();
    const metrics = page.locator(".metrics");
    const snap = async (name: string) => {
      await page.waitForTimeout(500);
      await page.screenshot({ path: info.outputPath(name + ".png") });
      expect(
        await page
          .locator(".viewer")
          .evaluate((e) => e.clientHeight > 140 && e.clientWidth > 180),
      ).toBe(true);
    };
    await page.locator(".metrics,.warning").first().waitFor({ timeout: 18000 });
    await snap("cao");
    await expect(metrics).toContainText("64 × 64");
    await click("Cotes");
    await page
      .getByLabel("Formules")
      .fill("rayon = 36\nhauteur = 8\njeu = 0.3\nvis = 5 + jeu");
    await click("Appliquer les cotes");
    await expect(metrics).toContainText("72 × 72", { timeout: 15000 });
    await click("Annuler CAO");
    await expect(metrics).toContainText("64 × 64", { timeout: 15000 });
    await click("Rétablir CAO");
    await expect(metrics).toContainText("72 × 72", { timeout: 15000 });
    await click("Exporter");
    for (const name of ["STEP", "3MF", "STL", "Plan SVG", "Projet JSON"]) {
      const download = page.waitForEvent("download", { timeout: 15000 });
      await click(name);
      expect(await (await download).failure()).toBeNull();
    }
    await page.getByLabel("Nouveau projet").selectOption("4");
    await click("Esquisse extrudée");
    await click("Modifier le profil");
    await snap("profil");
    await click("Revoir en 3D");
    await expect(metrics).toContainText("34 × 26", { timeout: 15000 });
    await open();
    await expect(metrics).toContainText("72 × 72", { timeout: 15000 });
    expect(errors).toEqual([]);
  });
}
