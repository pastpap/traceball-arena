import { mkdirSync } from "node:fs";
import { expect, test } from "@playwright/test";
import {
  createBoardAsBlue,
  showBoardsIfNeeded,
  showHomeIfNeeded,
} from "./helpers/elm-shell.js";

mkdirSync("test-results/screenshots", { recursive: true });

async function captureScenario(page, name) {
  await page.screenshot({
    path: `test-results/screenshots/${name}.png`,
    fullPage: true,
  });
}

function fixtureRooms(now = Date.now()) {
  return [
    {
      roomId: "WAIT01",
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
      lastActivityAt: now - 60_000,
    },
    {
      roomId: "PLAY02",
      state: "SessionActive",
      occupancy: {
        activeCount: 2,
        occupiedCount: 2,
        vacantCount: 0,
        p1: "active",
        p2: "active",
      },
      moveCount: 15,
      isOwner: true,
      lastActivityAt: now - 5_000,
    },
    {
      roomId: "DISC03",
      state: "OneSeatOccupied",
      occupancy: {
        activeCount: 0,
        occupiedCount: 1,
        vacantCount: 1,
        p1: "disconnected",
        p2: "vacant",
      },
      moveCount: 2,
      isOwner: true,
      lastActivityAt: now - 4 * 60_000,
    },
  ];
}

test.describe("Home and Boards smoke", () => {
  test("persists player name and lists/open board from Boards tab", async ({
    browser,
  }) => {
    const playerName = "Stefan Smoke";
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    await context.addInitScript(() => {
      Object.defineProperty(Navigator.prototype, "clipboard", {
        configurable: true,
        get() {
          return {
            writeText: () => Promise.resolve(),
          };
        },
      });
    });
    const page = await context.newPage();

    try {
      const boardCode = await createBoardAsBlue(page, playerName);

      await captureScenario(page, "qa-home-created-board");
      await expect(page.locator("body")).toContainText(boardCode);

      await showBoardsIfNeeded(page);
      await page.locator("#refreshBoards").click();

      const boardCard = page.locator(`[data-elm-board-card="${boardCode}"]`);
      await expect(boardCard).toBeVisible();

      const openLink = boardCard.locator("a.elm-primary-link");
      await expect(openLink).toBeVisible();
      await expect(openLink).toHaveAttribute(
        "href",
        new RegExp(`\\?board=${boardCode}`),
      );

      await openLink.click();
      await captureScenario(page, "qa-boards-opened-board");
      await expect(page.locator("body")).toContainText(boardCode);

      await showHomeIfNeeded(page);
      await expect(
        page.getByRole("textbox", { name: "Your name" }),
      ).toHaveValue(playerName);
    } finally {
      await context.close();
    }
  });

  test("shows async feedback for create/watch and copy/delete outcomes", async ({
    browser,
  }) => {
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    const page = await context.newPage();

    try {
      await page.addInitScript(() => {
        const NativeWebSocket = window.WebSocket;
        if (!NativeWebSocket) return;
        window.WebSocket = class DelayedOpenWebSocket extends NativeWebSocket {
          constructor(url, protocols) {
            super(url, protocols);
            let delayedOnOpen = null;
            Object.defineProperty(this, "onopen", {
              configurable: true,
              get() {
                return delayedOnOpen;
              },
              set(fn) {
                delayedOnOpen = fn;
              },
            });
            super.addEventListener("open", (event) => {
              window.setTimeout(() => {
                delayedOnOpen?.call(this, event);
              }, 450);
            });
          }
        };
      });

      await page.goto("/");
      await showHomeIfNeeded(page);
      await page.getByRole("textbox", { name: "Your name" }).fill("Async QA");

      await page.route("**/api/rooms", async (route, request) => {
        if (request.method() === "POST") {
          await page.waitForTimeout(500);
        }
        await route.continue();
      });

      const createButton = page.locator("#elmCreateBoard");
      await createButton.click();
      await expect(createButton).toHaveAttribute("aria-busy", "true");
      await expect(createButton).toContainText("Creating board…");
      await expect(page.locator(".tb-inline-status")).toContainText(
        "Creating board…",
      );

      await expect(page).toHaveURL(/\?board=/);
      const boardCode = new URL(page.url()).searchParams.get("board");
      expect(boardCode).toBeTruthy();

      await showHomeIfNeeded(page);
      await page.locator("#boardCodeInput").fill("ZZZZZZ");
      const watchButton = page.locator("#watchBoardButton");
      await watchButton.click();
      await expect(watchButton).toHaveAttribute("aria-busy", "true");
      await expect(watchButton).toContainText("Opening board…");
      await expect(page.locator(".tb-inline-status")).toContainText(
        "Opening board…",
      );
      await expect(page.locator(".tb-field-error")).toContainText(
        "Game not found or expired.",
      );
      await expect(watchButton).toHaveAttribute("aria-busy", "false");

      await page.goto("/");
      await showBoardsIfNeeded(page);
      await page.locator("#refreshBoards").click();

      const boardCard = page.locator(`[data-elm-board-card="${boardCode}"]`);
      await expect(boardCard).toBeVisible();

      await page.route(`**/api/rooms/${boardCode}**`, async (route) => {
        await page.waitForTimeout(400);
        await route.continue();
      });
      const deleteButton = boardCard.getByRole("button", { name: "Delete" });
      await deleteButton.click();
      await expect(page.locator("#toast.show")).toContainText("Board deleted.");
      await expect(boardCard).toHaveCount(0);
    } finally {
      await context.close();
    }
  });

  test("shows error feedback for copy and delete", async ({ browser }) => {
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    await context.addInitScript(() => {
      Object.defineProperty(Navigator.prototype, "clipboard", {
        configurable: true,
        get() {
          return {
            writeText: () => Promise.reject(new Error("clipboard blocked")),
          };
        },
      });
    });
    const page = await context.newPage();

    try {
      const boardCode = await createBoardAsBlue(page, "Error QA");
      await showBoardsIfNeeded(page);
      const boardCard = page.locator(`[data-elm-board-card="${boardCode}"]`);
      await expect(boardCard).toBeVisible();
      await boardCard.getByRole("button", { name: "Copy" }).click();
      await expect(page.locator("#toast.show")).toContainText(
        "Could not copy invite link.",
      );

      await page.route(`**/api/rooms/${boardCode}**`, async (route) => {
        await route.fulfill({
          status: 500,
          contentType: "application/json",
          body: JSON.stringify({ error: "Could not delete board." }),
        });
      });

      await boardCard.getByRole("button", { name: "Delete" }).click();
      await expect(page.locator("#toast.show")).toContainText(
        "Could not delete board.",
      );
    } finally {
      await context.close();
    }
  });

  test("renders board state labels and action visibility from live summaries", async ({
    browser,
  }) => {
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    const page = await context.newPage();

    try {
      const rooms = fixtureRooms();
      await page.route("**/api/rooms**", async (route) => {
        await route.fulfill({
          status: 200,
          contentType: "application/json",
          body: JSON.stringify({ rooms }),
        });
      });

      await page.goto("/");
      await showBoardsIfNeeded(page);
      await page.locator("#refreshBoards").click();

      const waiting = page.locator('[data-elm-board-card="WAIT01"]');
      await expect(waiting).toContainText("Waiting for players");
      await expect(waiting).toContainText("0/2 seated");
      await expect(waiting.getByRole("button", { name: "Delete" })).toHaveCount(
        0,
      );

      const active = page.locator('[data-elm-board-card="PLAY02"]');
      await expect(active).toContainText("In progress");
      await expect(active).toContainText("Full/unavailable");
      await expect(active).toContainText("Owned by you");
      await expect(active.getByRole("button", { name: "Delete" })).toBeVisible();

      const disconnected = page.locator('[data-elm-board-card="DISC03"]');
      await expect(disconnected).toContainText("One seat occupied");
      await expect(disconnected).toContainText("Disconnected/reserved");
      await expect(disconnected).toContainText("Last activity:");
    } finally {
      await context.close();
    }
  });

  test("keeps board cards usable at 320px with no horizontal overflow", async ({
    browser,
  }) => {
    const context = await browser.newContext({
      viewport: { width: 320, height: 700 },
      isMobile: true,
    });
    const page = await context.newPage();

    try {
      const rooms = fixtureRooms();
      await page.route("**/api/rooms**", async (route) => {
        await route.fulfill({
          status: 200,
          contentType: "application/json",
          body: JSON.stringify({ rooms }),
        });
      });

      await page.goto("/");
      await showBoardsIfNeeded(page);
      await page.locator("#refreshBoards").click();

      const hasOverflow = await page.evaluate(
        () =>
          document.documentElement.scrollWidth >
          document.documentElement.clientWidth,
      );
      expect(hasOverflow).toBe(false);

      const buttonHeights = await page
        .locator('[data-elm-board-card="PLAY02"] .tb-board-card-actions .tb-button')
        .evaluateAll((buttons) =>
          buttons.map((button) => Math.round(button.getBoundingClientRect().height)),
        );
      expect(buttonHeights.every((height) => height >= 44)).toBe(true);

      await page
        .locator('[data-elm-board-card="WAIT01"] .tb-board-open-surface')
        .click();
      await expect(page).toHaveURL(/\?board=WAIT01/);
    } finally {
      await context.close();
    }
  });

  test("keeps board cards usable at 390px with no horizontal overflow", async ({
    browser,
  }) => {
    const context = await browser.newContext({
      viewport: { width: 390, height: 844 },
      isMobile: true,
    });
    const page = await context.newPage();

    try {
      const rooms = fixtureRooms();
      await page.route("**/api/rooms**", async (route) => {
        await route.fulfill({
          status: 200,
          contentType: "application/json",
          body: JSON.stringify({ rooms }),
        });
      });

      await page.goto("/");
      await showBoardsIfNeeded(page);
      await page.locator("#refreshBoards").click();

      const hasOverflow = await page.evaluate(
        () =>
          document.documentElement.scrollWidth >
          document.documentElement.clientWidth,
      );
      expect(hasOverflow).toBe(false);

      await expect(
        page.locator('[data-elm-board-card="PLAY02"] .tb-board-card-actions'),
      ).toBeVisible();
    } finally {
      await context.close();
    }
  });
});
