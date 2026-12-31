import { expect, test } from "@playwright/test";
import { showBoardsIfNeeded, showHomeIfNeeded } from "./helpers/elm-shell.js";

const viewports = [
  { width: 160, height: 700, isMobile: true },
  { width: 180, height: 700, isMobile: true },
  { width: 195, height: 700, isMobile: true },
  { width: 320, height: 700, isMobile: true },
  { width: 360, height: 780, isMobile: true },
  { width: 390, height: 844, isMobile: true },
  { width: 768, height: 900, isMobile: false },
  { width: 1024, height: 900, isMobile: false },
  { width: 1280, height: 900, isMobile: false },
];

test.describe("Lobby responsive and accessibility contracts", () => {
  for (const viewport of viewports) {
    test(`keeps lobby panels overflow-safe and touch-target safe at ${viewport.width}px`, async ({
      browser,
    }) => {
      const context = await browser.newContext({
        viewport: { width: viewport.width, height: viewport.height },
        isMobile: viewport.isMobile,
      });
      const page = await context.newPage();

      try {
        await page.goto("/");
        await showHomeIfNeeded(page);

        const homeOverflow = await page.evaluate(
          () =>
            document.documentElement.scrollWidth >
            document.documentElement.clientWidth,
        );
        expect(homeOverflow).toBe(false);

        await showBoardsIfNeeded(page);
        const boardsOverflow = await page.evaluate(
          () =>
            document.documentElement.scrollWidth >
            document.documentElement.clientWidth,
        );
        expect(boardsOverflow).toBe(false);

        const targetHeights = await page
          .locator(".tb-segment-btn, .tb-button")
          .evaluateAll((controls) =>
            controls
              .filter((node) => {
                const rect = node.getBoundingClientRect();
                return rect.width > 0 && rect.height > 0;
              })
              .map((node) => Math.round(node.getBoundingClientRect().height)),
          );
        expect(targetHeights.length).toBeGreaterThan(0);
        expect(targetHeights.every((height) => height >= 44)).toBe(true);
      } finally {
        await context.close();
      }
    });
  }

  test("preserves explicit labels, focus visibility, and live status regions", async ({
    page,
  }) => {
    await page.route("**/api/rooms**", async (route) => {
      await route.fulfill({
        status: 200,
        contentType: "application/json",
        body: JSON.stringify({ rooms: [] }),
      });
    });
    await page.goto("/");
    await showHomeIfNeeded(page);

    await page.getByRole("button", { name: "Local" }).click();
    await expect(
      page.getByRole("textbox", { name: "Blue player name" }),
    ).toBeVisible();
    await expect(
      page.getByRole("textbox", { name: "Red player name" }),
    ).toBeVisible();
    await page.getByRole("button", { name: "Online", exact: true }).click();

    await page.getByRole("button", { name: "Create board as Blue" }).focus();
    const focusStyle = await page.evaluate(() => {
      const active = document.activeElement;
      if (!(active instanceof HTMLElement)) {
        return null;
      }
      const style = getComputedStyle(active);
      return {
        tagName: active.tagName,
        id: active.id,
        outlineStyle: style.outlineStyle,
        outlineWidth: style.outlineWidth,
        boxShadow: style.boxShadow,
      };
    });
    expect(focusStyle).not.toBeNull();
    expect(focusStyle.id).toBe("elmCreateBoard");
    expect(
      focusStyle.outlineStyle !== "none" ||
        parseFloat(focusStyle.outlineWidth) > 0 ||
        focusStyle.boxShadow !== "none",
    ).toBe(true);

    await showBoardsIfNeeded(page);
    await expect(
      page.getByRole("button", { name: "Refresh live boards" }),
    ).toBeVisible();
    const status = page.locator(".tb-board-list-empty");
    await expect(status).toHaveAttribute("role", "status");
    await expect(status).toHaveAttribute("aria-live", "polite");
    await expect(status).toContainText(/No live boards yet|Loading|Offline/i);
  });
});
