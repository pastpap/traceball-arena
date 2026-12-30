import { expect, test } from "@playwright/test";
import { showBoardsIfNeeded, showHomeIfNeeded } from "./helpers/elm-shell.js";

async function motionStyles(locator) {
  return locator.evaluate((element) => {
    const style = getComputedStyle(element);
    return {
      animationName: style.animationName,
      animationDuration: style.animationDuration,
      transitionDelay: style.transitionDelay,
      transitionDuration: style.transitionDuration,
      transform: style.transform,
    };
  });
}

test.describe("Lobby motion contract", () => {
  test("exposes scoped, confirmed motion with stable keyboard semantics", async ({
    page,
  }) => {
    await page.goto("/");
    await showHomeIfNeeded(page);

    const main = page.locator("main.shell");
    const setupTab = page.getByRole("button", { name: "Setup" });
    const onlineTab = page.getByRole("button", { name: "Online" });
    const localTab = page.getByRole("button", { name: "Local", exact: true });
    const lobbyPanel = page.locator(".tb-lobby-card");

    await expect(main).toHaveAttribute("data-elm-lobby-open", "true");
    await expect(lobbyPanel).toHaveAttribute(
      "data-motion-surface",
      "lobby-panel",
    );
    await expect(setupTab).toHaveAttribute("aria-pressed", "true");
    await expect(onlineTab).toHaveAttribute("aria-pressed", "true");
    await expect(localTab).toHaveAttribute("aria-pressed", "false");

    const panelMotion = await motionStyles(lobbyPanel);
    expect(panelMotion.animationName).toBe("tb-lobby-enter");
    expect(panelMotion.animationDuration).toBe("0.22s");

    const onlineContent = page.locator('[data-motion-panel="online"]');
    await expect(onlineContent).toBeVisible();
    await localTab.focus();
    await page.keyboard.press("Enter");
    await expect(localTab).toHaveAttribute("aria-pressed", "true");
    await expect(page.locator('[data-motion-panel="local"]')).toBeVisible();
    await expect(localTab).toBeFocused();

    const tabMotion = await motionStyles(localTab);
    expect(tabMotion.transitionDuration).not.toBe("0s");
  });

  test("animates confirmed board results and timer sheets, not active play", async ({
    page,
  }) => {
    await page.route("**/api/rooms**", async (route) => {
      await route.fulfill({
        status: 200,
        contentType: "application/json",
        body: JSON.stringify({
          rooms: [
            {
              roomId: "MOTN01",
              state: "OneSeatOccupied",
              occupancy: {
                activeCount: 1,
                occupiedCount: 1,
                vacantCount: 1,
                p1: "active",
                p2: "vacant",
              },
              moveCount: 0,
              isOwner: false,
              lastActivityAt: Date.now(),
            },
          ],
        }),
      });
    });

    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto("/");
    await showBoardsIfNeeded(page);
    await page.locator("#refreshBoards").click();

    const card = page.locator('[data-elm-board-card="MOTN01"]');
    await expect(card).toBeVisible();
    await expect(card).toHaveAttribute("data-motion-state", "confirmed");
    await expect(card).toHaveAttribute("data-board-state", "OneSeatOccupied");
    expect((await motionStyles(card)).animationName).toBe("tb-lobby-reveal");

    await showHomeIfNeeded(page);
    const timerButton = page.getByRole("button", {
      name: /Selected timer|Change/i,
    });
    await timerButton.click();
    const sheet = page.locator(".tb-timer-sheet");
    await expect(sheet).toBeVisible();
    await expect(page.locator(".tb-timer-sheet-overlay")).toHaveAttribute(
      "data-motion-state",
      "entered",
    );
    expect((await motionStyles(sheet)).animationName).toBe("tb-sheet-enter");
  });

  test("provides a zero-motion, zero-delay reduced-motion equivalent", async ({
    page,
  }) => {
    await page.emulateMedia({ reducedMotion: "reduce" });
    await page.goto("/");
    await showHomeIfNeeded(page);

    for (const selector of [
      ".tb-lobby-card",
      ".tb-online-content",
      ".tb-segment-btn",
      "#elmCreateBoard",
    ]) {
      const styles = await motionStyles(page.locator(selector).first());
      expect(styles.animationName, selector).toBe("none");
      expect(styles.transitionDuration, selector).toBe("0s");
      expect(styles.transitionDelay, selector).toBe("0s");
      expect(styles.transform, selector).toBe("none");
    }

    await page
      .getByRole("button", { name: "Local", exact: true })
      .focus();
    await page.keyboard.press("Enter");
    await expect(page.locator('[data-motion-panel="local"]')).toBeVisible();
    expect(
      (await motionStyles(page.locator('[data-motion-panel="local"]')))
        .animationName,
    ).toBe("none");
  });

  test("keeps toast status text while entering and exiting", async ({ page }) => {
    await page.addInitScript(() => {
      Object.defineProperty(Navigator.prototype, "clipboard", {
        configurable: true,
        get() {
          return {
            writeText: () => Promise.reject(new Error("clipboard unavailable")),
          };
        },
      });
    });
    await page.route("**/api/rooms**", async (route) => {
      await route.fulfill({
        status: 200,
        contentType: "application/json",
        body: JSON.stringify({
          rooms: [
            {
              roomId: "TOAST1",
              state: "WaitingForPlayers",
              occupancy: {
                activeCount: 0,
                occupiedCount: 0,
                vacantCount: 2,
                p1: "vacant",
                p2: "vacant",
              },
              moveCount: 0,
              isOwner: false,
              lastActivityAt: Date.now(),
            },
          ],
        }),
      });
    });

    await page.goto("/");
    await showBoardsIfNeeded(page);
    await page.evaluate(() => {
      window.__toastMotionStates = [];
      new MutationObserver(() => {
        const toast = document.querySelector("#toast");
        const state = toast?.getAttribute("data-motion-state");
        if (state) window.__toastMotionStates.push(state);
      }).observe(document.body, {
        attributes: true,
        attributeFilter: ["data-motion-state"],
        childList: true,
        subtree: true,
      });
    });
    const card = page.locator('[data-elm-board-card="TOAST1"]');
    await card.getByRole("button", { name: "Copy" }).click();

    const toast = page.locator("#toast");
    await expect(toast).toHaveAttribute("role", "status");
    await expect(toast).toHaveAttribute("aria-live", "polite");
    await expect(toast).toHaveAttribute("data-motion-state", "entered");
    await expect(toast).toContainText("Could not copy invite link.");
    await expect
      .poll(
        () =>
          page.evaluate(() => window.__toastMotionStates.includes("exiting")),
        { timeout: 3500 },
      )
      .toBe(true);
    await expect(toast).toHaveCount(0);
  });
});
