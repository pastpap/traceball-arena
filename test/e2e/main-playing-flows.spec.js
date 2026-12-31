import { mkdirSync } from "node:fs";
import { expect, test } from "@playwright/test";
import {
  createBoardAsBlue,
  fetchRoomDetails,
  fetchRoomSummary,
  joinRed,
  openBoard,
  safeClose,
  selectMoveTimer,
  showHomeIfNeeded,
  showMatchIfNeeded,
  showPlayIfNeeded,
} from "./helpers/elm-shell.js";

mkdirSync("test-results/screenshots", { recursive: true });

async function captureScenario(page, name) {
  await page.screenshot({
    path: `test-results/screenshots/${name}.png`,
    fullPage: true,
  });
}

async function clickOwnTurnMove(page, key) {
  const move = page
    .locator(
      `[data-elm-legal-context="own-turn"][data-elm-legal-move="${key}"]`,
    )
    .first();
  await expect(move).toHaveCount(1);
  await move.click({ force: true });
}

async function playLocalSequence(page, moves) {
  for (const move of moves) {
    await clickOwnTurnMove(page, move);
  }
}

async function startLocalMatch(page, names = { blue: "Blue", red: "Red" }) {
  await page.goto("/");
  await showHomeIfNeeded(page);
  await page.getByRole("button", { name: "Local" }).click();
  await page.getByRole("textbox", { name: "Blue" }).first().fill(names.blue);
  await page.getByRole("textbox", { name: "Red" }).first().fill(names.red);
  await selectMoveTimer(page, "localMoveTimer", 10);
  await page.getByRole("button", { name: "Start local match" }).click();
  await showPlayIfNeeded(page);
}

test.describe("main realtime playing flows", () => {
  test("legal move halos improve 320px and 360px touch dimensions without changing geometry", async ({
    browser,
  }) => {
    for (const viewport of [
      { width: 320, height: 740, isMobile: true },
      { width: 360, height: 844, isMobile: true },
    ]) {
      const context = await browser.newContext({
        viewport: { width: viewport.width, height: viewport.height },
        isMobile: viewport.isMobile,
      });
      const page = await context.newPage();

      try {
        await startLocalMatch(page);

        const target = page
          .locator('[data-elm-legal-context="own-turn"][data-elm-legal-move]')
          .first();
        await expect(target).toBeVisible();

        const evidence = await page.evaluate(() => {
          const board = document.querySelector("#board");
          const legal = document.querySelector(
            '[data-elm-legal-context="own-turn"][data-elm-legal-move]',
          );
          if (!(board instanceof SVGSVGElement) || !(legal instanceof SVGGElement)) {
            return null;
          }

          const boardRect = board.getBoundingClientRect();
          const targetRect = legal.getBoundingClientRect();
          const scale = boardRect.width / 720;
          const nearestCoordinateSpacingPx = 67 * scale;
          const true44pxDisjointCount = 44 / nearestCoordinateSpacingPx;

          return {
            boardWidth: boardRect.width,
            targetWidth: targetRect.width,
            targetHeight: targetRect.height,
            nearestCoordinateSpacingPx,
            true44pxDisjointCount,
          };
        });

        expect(evidence).not.toBeNull();
        expect(evidence.targetWidth).toBeGreaterThanOrEqual(26);
        expect(evidence.targetHeight).toBeGreaterThanOrEqual(26);
        expect(evidence.targetWidth).toBeLessThan(44);
        expect(evidence.targetHeight).toBeLessThan(44);
        expect(evidence.nearestCoordinateSpacingPx).toBeGreaterThan(26);
        expect(evidence.nearestCoordinateSpacingPx).toBeLessThan(44);

        await target.click({ force: true });
        await expect(
          page.locator(
            '#replayText, .elm-mobile-replay-card',
          ).filter({ hasText: /Move 1 of 1/ }).first(),
        ).toContainText(/Move 1 of 1/);
      } finally {
        await safeClose(context);
      }
    }
  });

  test("Phase 4+5 finish pass keeps play controls accessible at release widths", async ({
    browser,
  }) => {
    for (const viewport of [
      { width: 320, height: 740, isMobile: true },
      { width: 360, height: 844, isMobile: true },
      { width: 390, height: 844, isMobile: true },
      { width: 1280, height: 800, isMobile: false },
    ]) {
      const context = await browser.newContext({
        viewport: { width: viewport.width, height: viewport.height },
        isMobile: viewport.isMobile,
      });
      const page = await context.newPage();

      try {
        await startLocalMatch(page);

        await expect(
          page.locator('[data-motion-surface="play-status"]').first(),
        ).toHaveAttribute("aria-live", "polite");
        await expect(
          page.locator('[data-motion-surface="play-status"]').first(),
        ).toHaveAttribute("aria-atomic", "true");

        const geometry = await page.evaluate(() => {
          const controls = Array.from(
            document.querySelectorAll(
              'main[data-elm-mode="playing"] button, main[data-elm-mode="playing"] [role="button"]:not([data-elm-legal-move])',
            ),
          ).filter((node) => {
            const rect = node.getBoundingClientRect();
            return rect.width > 0 && rect.height > 0;
          });

          return {
            overflow:
              document.documentElement.scrollWidth >
              document.documentElement.clientWidth + 1,
            shellSpacing: (() => {
              const shell = document.querySelector(".shell");
              if (!shell) return null;
              const style = getComputedStyle(shell);
              return {
                top: parseFloat(style.paddingTop),
                right: parseFloat(style.paddingRight),
                bottom: parseFloat(style.paddingBottom),
                left: parseFloat(style.paddingLeft),
              };
            })(),
            shortTargets: controls
              .filter((node) => node.getBoundingClientRect().height < 44)
              .map((node) => ({
                name:
                  node.getAttribute("aria-label") ||
                  node.textContent?.trim() ||
                  node.className,
                height: Math.round(node.getBoundingClientRect().height),
              })),
          };
        });

        expect(geometry.overflow).toBe(false);
        expect(geometry.shortTargets).toEqual([]);
        if (viewport.width <= 390) {
          expect(geometry.shellSpacing).not.toBeNull();
          expect(geometry.shellSpacing.top).toBeGreaterThanOrEqual(8);
          expect(geometry.shellSpacing.right).toBeGreaterThanOrEqual(6);
          expect(geometry.shellSpacing.bottom).toBeGreaterThanOrEqual(8);
          expect(geometry.shellSpacing.left).toBeGreaterThanOrEqual(6);
        }

        await page.emulateMedia({ reducedMotion: "reduce" });
        const reducedMotion = await page
          .locator(
            '[data-motion-surface="play-status"], [data-motion-surface="play-replay"], .elm-mobile-card',
          )
          .first()
          .evaluate((node) => {
            const style = getComputedStyle(node);
            return {
              animationName: style.animationName,
              transitionDuration: style.transitionDuration,
            };
          });
        expect(reducedMotion.animationName).toBe("none");
        expect(reducedMotion.transitionDuration).toBe("0s");
      } finally {
        await safeClose(context);
      }
    }
  });

  test("play mode Phase 4 keeps stable status messaging, keyboard affordances, and responsive motion", async ({
    page,
  }) => {
    await startLocalMatch(page);

    await expect(
      page.locator('[data-motion-surface="play-status"]').first(),
    ).toHaveAttribute("data-motion-state", "confirmed");
    await expect(
      page.locator('[data-motion-surface="play-replay"]').first(),
    ).toHaveAttribute("data-motion-state", "live");

    const status = page
      .locator("#playStatus, [role='status'].elm-mobile-status-banner")
      .first();
    await expect(status).toHaveAttribute("aria-live", "polite");
    await expect(status).toHaveAttribute("aria-atomic", "true");

    const legalMove = page
      .locator('[data-elm-legal-context="own-turn"][data-elm-legal-move]')
      .first();
    await expect(legalMove).toHaveCount(1);
    await legalMove.focus();
    await expect(legalMove).toBeFocused();
    const keyboardFocus = await legalMove.evaluate((node) => {
      const style = getComputedStyle(node);
      return {
        outlineStyle: style.outlineStyle,
        outlineWidth: style.outlineWidth,
        filter: style.filter,
      };
    });
    expect(
      keyboardFocus.outlineStyle !== "none" ||
        parseFloat(keyboardFocus.outlineWidth) > 0 ||
        keyboardFocus.filter !== "none",
    ).toBe(true);

    for (const viewport of [
      { width: 320, height: 740 },
      { width: 360, height: 844 },
      { width: 390, height: 844 },
    ]) {
      await page.setViewportSize(viewport);
      await page.evaluate(() => window.scrollTo(0, 0));
      const overflowSafe = await page.evaluate(
        () =>
          document.documentElement.scrollWidth <=
          document.documentElement.clientWidth + 1,
      );
      expect(overflowSafe).toBe(true);
    }

    await page.emulateMedia({ reducedMotion: "reduce" });
    for (const selector of [
      '[data-motion-surface="play-status"]',
      '[data-motion-surface="play-replay"]',
    ]) {
      const styles = await page.locator(selector).first().evaluate((node) => {
        const style = getComputedStyle(node);
        return {
          animationName: style.animationName,
          transitionDuration: style.transitionDuration,
        };
      });
      expect(styles.animationName).toBe("none");
      expect(styles.transitionDuration).toBe("0s");
    }
  });

  test("mobile play board keeps board dominant with touch-sized controls and supports lobby return", async ({
    browser,
  }) => {
    const context = await browser.newContext({
      viewport: { width: 390, height: 844 },
      isMobile: true,
    });
    const page = await context.newPage();
    try {
      await startLocalMatch(page);

      const topCard = page.locator(".elm-mobile-top-card").first();
      const boardStage = page.locator(".board-stage").first();
      const replayCard = page.locator(".elm-mobile-replay-card").first();

      await expect(topCard).toBeVisible();
      await expect(topCard.locator(".elm-mobile-status-banner")).toContainText(
        /Blue|Red/,
      );
      await expect(boardStage).toBeVisible();
      await expect(replayCard).toBeVisible();

      const topBox = await topCard.boundingBox();
      const boardBox = await boardStage.boundingBox();
      expect(topBox).toBeTruthy();
      expect(boardBox).toBeTruthy();
      expect(boardBox.height).toBeGreaterThan(topBox.height);

      const controlButtons = page.locator(
        '.elm-mobile-top-card [role="button"], .elm-mobile-replay-card [role="button"]',
      );
      await expect(controlButtons.first()).toBeVisible();
      const controlHeights = await controlButtons.evaluateAll((nodes) =>
        nodes
          .slice(0, 6)
          .map((node) => node.getBoundingClientRect().height),
      );
      controlHeights.forEach((value) => expect(value).toBeGreaterThanOrEqual(44));

      const noHorizontalOverflow = await page.evaluate(
        () =>
          document.documentElement.scrollWidth <=
          window.innerWidth + 1,
      );
      expect(noHorizontalOverflow).toBe(true);

      await page.getByRole("button", { name: "Open lobby" }).click();
      await expect(page.getByRole("button", { name: "Open Game" })).toBeVisible();
      await showPlayIfNeeded(page);
      await expect(boardStage).toBeVisible();
    } finally {
      await safeClose(context);
    }
  });

  test("390px play chrome maps to the lobby visual token and component contract", async ({
    browser,
  }) => {
    const context = await browser.newContext({
      viewport: { width: 390, height: 844 },
      isMobile: true,
    });
    const page = await context.newPage();

    try {
      await startLocalMatch(page);

      const playHeader = page.locator(".tb-play-header").first();
      const topCard = page.locator(".elm-mobile-top-card").first();
      const replayCard = page.locator(".elm-mobile-replay-card").first();
      const actionButton = topCard.locator(".tb-button").first();
      const replayButton = replayCard.locator(".tb-segment-btn").first();

      await expect(playHeader).toHaveClass(/tb-mobile-lobby-header/);
      await expect(playHeader).toHaveClass(/tb-surface/);
      await expect(topCard).toHaveClass(/tb-lobby-card/);
      await expect(topCard.locator(".elm-mobile-card")).toHaveClass(
        /tb-lobby-card/,
      );
      await expect(replayCard).toHaveClass(/tb-surface/);
      await expect(replayCard.locator(".elm-mobile-card")).toHaveClass(
        /tb-lobby-card/,
      );
      await expect(actionButton).toHaveClass(/tb-button/);
      await expect(replayButton).toHaveClass(/tb-segment-btn/);

      const contract = await page.evaluate(() => {
        const main = document.querySelector(
          'main[data-elm-mode="playing"][data-elm-lobby-open="false"]',
        );
        const header = document.querySelector(".tb-play-header");
        const card = document.querySelector(
          ".elm-mobile-top-card .elm-mobile-card",
        );
        const board = document.querySelector("#board");
        if (!main || !header || !card || !board) return null;

        const mainStyle = getComputedStyle(main);
        const headerStyle = getComputedStyle(header);
        const cardStyle = getComputedStyle(card);
        const boardStyle = getComputedStyle(board);

        return {
          playLine: mainStyle.getPropertyValue("--play-line").trim(),
          lobbyLine: mainStyle.getPropertyValue("--lobby-hairline").trim(),
          headerColor: headerStyle.color,
          cardColor: cardStyle.color,
          headerBackground: headerStyle.backgroundColor,
          cardBackground: cardStyle.backgroundColor,
          cardShadow: cardStyle.boxShadow,
          boardBackground: boardStyle.backgroundImage,
        };
      });

      expect(contract).not.toBeNull();
      expect(contract.playLine).toBe(contract.lobbyLine);
      expect(contract.headerColor).toBe(contract.cardColor);
      expect(contract.headerBackground).not.toBe("rgba(0, 0, 0, 0)");
      expect(contract.cardBackground).not.toBe("rgba(0, 0, 0, 0)");
      expect(contract.cardShadow).not.toBe("none");
      expect(contract.boardBackground).toContain("linear-gradient");

      await captureScenario(page, "qa-play-lobby-harmonized-390");
      await replayCard.screenshot({
        path: "test-results/screenshots/qa-play-replay-lobby-harmonized-390.png",
      });
    } finally {
      await safeClose(context);
    }
  });

  test("mobile play board width is stable while scrolling and stays within the viewport", async ({
    browser,
  }) => {
    for (const viewport of [
      { width: 360, height: 844 },
      { width: 320, height: 740 },
    ]) {
      const context = await browser.newContext({ viewport, isMobile: true });
      const page = await context.newPage();

      try {
        await page.goto("/");
        await showHomeIfNeeded(page);
        const timerTrigger = page.locator(".tb-timer-trigger").first();
        await expect(timerTrigger).toBeVisible();

        const timerLayout = await timerTrigger.evaluate((node) => {
          const rect = (selector) =>
            node.querySelector(selector).getBoundingClientRect();
          return {
            triggerWidth: node.getBoundingClientRect().width,
            caption: rect(".tb-timer-caption"),
            value: rect(".tb-timer-value"),
            change: rect(".tb-timer-change"),
          };
        });
        expect(timerLayout.triggerWidth).toBeGreaterThanOrEqual(240);
        expect(timerLayout.caption.width).toBeGreaterThanOrEqual(70);
        expect(timerLayout.caption.height).toBeLessThan(24);
        expect(timerLayout.value.width).toBeGreaterThanOrEqual(18);
        expect(timerLayout.value.height).toBeLessThan(24);
        expect(timerLayout.change.width).toBeGreaterThanOrEqual(40);
        expect(timerLayout.change.height).toBeLessThan(24);

        await startLocalMatch(page);

        const boardStage = page
          .locator(
            'main[data-elm-mode="playing"][data-elm-lobby-open="false"] .board-stage',
          )
          .first();
        await expect(boardStage).toBeVisible();

        const measure = () =>
          boardStage.evaluate((node) => {
            const rect = node.getBoundingClientRect();
            return {
              left: rect.left,
              right: rect.right,
              width: rect.width,
            };
          });

        await page.evaluate(() => window.scrollTo(0, 0));
        const initial = await measure();
        expect(initial.left).toBeGreaterThanOrEqual(0);
        expect(initial.right).toBeLessThanOrEqual(viewport.width);

        await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
        await page.waitForTimeout(100);
        const atBottom = await measure();

        expect(atBottom.width).toBeCloseTo(initial.width, 1);
        expect(atBottom.left).toBeGreaterThanOrEqual(0);
        expect(atBottom.right).toBeLessThanOrEqual(viewport.width);

        const noHorizontalOverflow = await page.evaluate(
          () =>
            document.documentElement.scrollWidth <=
            window.innerWidth + 1,
        );
        expect(noHorizontalOverflow).toBe(true);
      } finally {
        await safeClose(context);
      }
    }
  });

  test("desktop and mobile board flow keeps status/timer semantics and reconnect presentation", async ({
    browser,
  }) => {
    const p1Context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    const p2Context = await browser.newContext({
      viewport: { width: 390, height: 844 },
      isMobile: true,
    });
    const p1 = await p1Context.newPage();
    const p2 = await p2Context.newPage();
    try {
      const boardCode = await createBoardAsBlue(p1, "P1");
      await openBoard(p2, boardCode, "P2");
      await joinRed(p2, "P2");

      await showPlayIfNeeded(p2);
      await showPlayIfNeeded(p1);
      await expect(p1.locator("#status")).toHaveAttribute("role", "status");
      await expect(p1.locator(".elm-play-turn-indicator")).toHaveCount(1);
      await expect(p1.locator(".elm-play-turn-indicator")).toContainText(
        /Your turn|Opponent turn|Waiting/,
      );
      await expect(p1.locator(".elm-timer-display")).toContainText("Timer:");
      const pauseButton = p1.getByRole("button", { name: "Pause game" });
      if (await pauseButton.isVisible().catch(() => false)) {
        await pauseButton.focus();
        const focusVisible = await pauseButton.evaluate((node) => {
          const style = window.getComputedStyle(node);
          return (
            style.outlineStyle !== "none" ||
            Number.parseFloat(style.outlineWidth || "0") > 0 ||
            style.boxShadow !== "none"
          );
        });
        expect(focusVisible).toBe(true);
      }

      const boardBox = await p1.locator(".board-stage").first().boundingBox();
      const matchBox = await p1.locator(".elm-play-match-aside").first().boundingBox();
      expect(boardBox).toBeTruthy();
      expect(matchBox).toBeTruthy();
      expect(boardBox.width).toBeGreaterThan(matchBox.width);

      await p2.close();
      const p1PausePanel = p1.locator('[data-elm-pause-panel="true"]');
      await expect(p1PausePanel).toBeVisible({ timeout: 20_000 });

      const p2Reopen = await p2Context.newPage();
      await openBoard(p2Reopen, boardCode, "P2");
      await showPlayIfNeeded(p2Reopen);
      await expect(
        p2Reopen.getByRole("button", { name: /Leave|Leave game/i }).first(),
      ).toBeVisible();
    } finally {
      await safeClose(p1Context);
      await safeClose(p2Context);
    }
  });

  test("local timer changes do not leak into online board creation when online timer is off", async ({
    page,
    baseURL,
  }) => {
    await page.goto("/");
    await showHomeIfNeeded(page);
    await page.getByRole("button", { name: "Local" }).click();
    await page.getByRole("textbox", { name: "Blue" }).first().fill("Blue");
    await page.getByRole("textbox", { name: "Red" }).first().fill("Red");
    await selectMoveTimer(page, "localMoveTimer", 10);

    await page.getByRole("button", { name: "Online" }).click();
    await selectMoveTimer(page, "onlineMoveTimer", 0);
    await page.getByRole("button", { name: "Create board as Blue" }).click();
    await expect(page).toHaveURL(/\?board=/);

    const openGameNow = page.getByRole("button", { name: "Open game now" });
    if (await openGameNow.isVisible().catch(() => false)) {
      await openGameNow.click({ force: true });
    }

    const boardCode = new URL(page.url()).searchParams.get("board");
    expect(boardCode).toBeTruthy();

    const room = await fetchRoomDetails(page, baseURL, boardCode);
    expect(room.moveTimeLimitMs).toBe(0);
  });

  test("same-client board reopen does not let an old socket disconnect P1 or blank the board", async ({
    browser,
    baseURL,
  }) => {
    const p1Context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    const p2Context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    const p1 = await p1Context.newPage();
    const p2 = await p2Context.newPage();
    const p1Dialogs = [];
    p1.on("dialog", async (dialog) => {
      p1Dialogs.push(dialog.message());
      await dialog.dismiss();
    });
    p2.on("dialog", async (dialog) => dialog.accept());

    try {
      const boardCode = await createBoardAsBlue(p1, "P1");
      await openBoard(p2, boardCode, "P2");
      await joinRed(p2, "P2");
      await expect(p1.locator("body")).toContainText(boardCode);

      const p1Reopen = await p1Context.newPage();
      await openBoard(p1Reopen, boardCode, "P1");
      await expect(p1Reopen.locator("body")).toContainText("You are Blue");
      await p1.close();

      await showPlayIfNeeded(p1Reopen);
      await expect(p1Reopen.locator("body")).toContainText(boardCode);
      await expect(p2.locator("body")).toContainText(/P1|Blue/);
      await expect(p2.locator("body")).toContainText(boardCode);

      await showMatchIfNeeded(p2);
      await p2
        .getByRole("button", { name: /Leave|Leave game/i })
        .first()
        .click();
      await expect(
        p1Reopen.getByRole("button", { name: "Join Red" }),
      ).toHaveCount(0);
      await expect(p1Reopen.locator("body")).toContainText("You are Blue");
      expect(p1Dialogs).toEqual([]);

      const room = await fetchRoomSummary(p1Reopen, baseURL, boardCode);
      expect(room.occupancy.p1).toBe("active");
      expect(room.occupancy.p2).toBe("vacant");
    } finally {
      await safeClose(p1Context);
      await safeClose(p2Context);
    }
  });

  test("idle timeout pause keeps both players on the board and only the timed-out player can resume", async ({
    browser,
  }) => {
    const p1Context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    const p2Context = await browser.newContext({
      viewport: { width: 390, height: 844 },
      isMobile: true,
    });
    const p1 = await p1Context.newPage();
    const p2 = await p2Context.newPage();
    try {
      const boardCode = await createBoardAsBlue(p1, "P1");
      await openBoard(p2, boardCode, "P2");
      await joinRed(p2, "P2");

      await showPlayIfNeeded(p2);
      const p2PausePanel = p2.locator('[data-elm-pause-panel="true"]');
      await expect(p2PausePanel).toContainText("Game paused", {
        timeout: 20000,
      });
      await expect(
        p2PausePanel.getByRole("button", { name: "Resume game" }),
      ).toBeVisible();

      await showPlayIfNeeded(p1);
      const p1PausePanel = p1.locator('[data-elm-pause-panel="true"]');
      await expect(p1PausePanel).toBeVisible({ timeout: 20_000 });
      await expect(
        p1PausePanel.getByRole("button", { name: "Resume game" }),
      ).toHaveCount(0);
      await expect(p1.locator("body")).toContainText(boardCode);
      await expect(p2.locator("body")).toContainText(boardCode);
    } finally {
      await safeClose(p1Context);
      await safeClose(p2Context);
    }
  });

  test("manual pause only allows the pausing player to resume or start a new round", async ({
    browser,
  }) => {
    const p1Context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    const p2Context = await browser.newContext({
      viewport: { width: 390, height: 844 },
      isMobile: true,
    });
    const p1 = await p1Context.newPage();
    const p2 = await p2Context.newPage();
    try {
      const boardCode = await createBoardAsBlue(p1, "P1");
      await openBoard(p2, boardCode, "P2");
      await joinRed(p2, "P2");
      await showPlayIfNeeded(p1);

      await p1.getByRole("button", { name: "Pause game" }).click();

      const p1PausePanel = p1.locator('[data-elm-pause-panel="true"]');
      const p2PausePanel = p2.locator('[data-elm-pause-panel="true"]');
      await expect(p1PausePanel).toBeVisible();
      await expect(p2PausePanel).toBeVisible();
      await captureScenario(p1, "qa-pause-owner-controls");

      await expect(
        p1PausePanel.getByRole("button", { name: "Resume game" }),
      ).toBeVisible();
      await expect(
        p1.getByRole("button", { name: "Start new round" }),
      ).toHaveCount(0);

      await expect(
        p2PausePanel.getByRole("button", { name: "Resume game" }),
      ).toHaveCount(0);
      await expect(
        p2.getByRole("button", { name: "Start new round" }),
      ).toHaveCount(0);

      await p1PausePanel
        .getByRole("button", { name: "Resume game" })
        .click({ force: true });

      await expect(p1PausePanel).toHaveCount(0);
      await expect(p2PausePanel).toHaveCount(0);
      await expect(p1.locator("body")).toContainText(boardCode);
      await expect(p2.locator("body")).toContainText(boardCode);
    } finally {
      await safeClose(p1Context);
      await safeClose(p2Context);
    }
  });

  test("local replay controls step through moves and return to live board", async ({
    browser,
  }) => {
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    const page = await context.newPage();
    try {
      await startLocalMatch(page);

      await expect(page.locator(".board-stage")).toBeVisible();
      await expect(page.locator("#replayText")).toContainText(
        "Replay appears once moves are made.",
      );

      await playLocalSequence(page, ["3,5", "2,4"]);

      await expect(page.locator("#replayText")).toContainText(
        "Move 2 of 2 - live board",
      );

      await page.getByRole("button", { name: "Start" }).click();
      await captureScenario(page, "qa-replay-step-through");
      await expect(page.locator("#replayText")).toContainText("Move 0 of 2");
      await expect(page.getByRole("button", { name: "Start" })).toHaveAttribute(
        "aria-pressed",
        "true",
      );
      await expect(page.getByRole("button", { name: "Live" })).toHaveAttribute(
        "aria-pressed",
        "false",
      );

      await page.getByRole("button", { name: "Next" }).click();
      await expect(page.locator("#replayText")).toContainText("Move 1 of 2");

      await page.getByRole("button", { name: "Live" }).click();
      await expect(page.locator("#replayText")).toContainText(
        "Move 2 of 2 - live board",
      );
      await expect(page.getByRole("button", { name: "Live" })).toHaveAttribute(
        "aria-pressed",
        "true",
      );
    } finally {
      await safeClose(context);
    }
  });

  test("winner overlay appears after a scored local round and new round clears it", async ({
    browser,
  }) => {
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
      isMobile: false,
    });
    const page = await context.newPage();
    try {
      await startLocalMatch(page);

      await playLocalSequence(page, [
        "3,5",
        "2,4",
        "1,3",
        "0,2",
        "1,1",
        "1,2",
        "2,1",
        "2,2",
        "1,1",
      ]);

      const winnerOverlay = page.locator(".winner-overlay");
      await expect(winnerOverlay).toBeVisible();
      await captureScenario(page, "qa-winner-overlay");
      await expect(winnerOverlay).toContainText(/Blue/i);
      const winnerNewRound = page.getByRole("button", {
        name: "New Round",
        exact: true,
      });
      await expect(winnerNewRound).toBeVisible();

      await winnerNewRound.click();

      await expect(winnerOverlay).toHaveCount(0);
      await expect(page.locator("body")).toContainText(/Board LOCAL/i);
      await expect(page.locator("#replayText")).toContainText(
        /Replay appears once moves are made.|Move 0 of 0 - live board/i,
      );
    } finally {
      await safeClose(context);
    }
  });

  test("winner overlay keeps long winner names within modal bounds", async ({
    browser,
  }) => {
    const winnerName = "Turbo Slow Hand Luke";
    const winnerMoves = ["3,5", "2,4", "1,3", "0,2", "1,1", "1,2", "2,1", "2,2", "1,1"];

    for (const viewport of [
      { width: 1280, height: 800, isMobile: false },
      { width: 390, height: 844, isMobile: true },
    ]) {
      const context = await browser.newContext({
        viewport: { width: viewport.width, height: viewport.height },
        isMobile: viewport.isMobile,
      });
      const page = await context.newPage();

      try {
        await startLocalMatch(page, { blue: winnerName, red: "Red" });
        await playLocalSequence(page, winnerMoves);

        const winnerOverlay = page.locator(".winner-overlay");
        const winnerCard = page.locator(".winner-card");
        const winnerText = page.locator(".winner-name");
        await expect(winnerOverlay).toBeVisible();
        await expect(winnerText).toHaveText(winnerName);

        const winnerGeometry = await page.evaluate(() => {
          const card = document.querySelector(".winner-card");
          const name = document.querySelector(".winner-name");
          if (!card || !name) return null;
          const cardRect = card.getBoundingClientRect();
          const nameRect = name.getBoundingClientRect();
          return {
            cardTop: cardRect.top,
            cardBottom: cardRect.bottom,
            cardLeft: cardRect.left,
            cardRight: cardRect.right,
            nameTop: nameRect.top,
            nameBottom: nameRect.bottom,
            nameLeft: nameRect.left,
            nameRight: nameRect.right,
            nameScrollWidth: name.scrollWidth,
            nameClientWidth: name.clientWidth,
          };
        });

        expect(winnerGeometry).toBeTruthy();
        expect(winnerGeometry.nameTop).toBeGreaterThanOrEqual(
          winnerGeometry.cardTop - 1,
        );
        expect(winnerGeometry.nameBottom).toBeLessThanOrEqual(
          winnerGeometry.cardBottom + 1,
        );
        expect(winnerGeometry.nameLeft).toBeGreaterThanOrEqual(
          winnerGeometry.cardLeft - 1,
        );
        expect(winnerGeometry.nameRight).toBeLessThanOrEqual(
          winnerGeometry.cardRight + 1,
        );
        expect(winnerGeometry.nameScrollWidth).toBeLessThanOrEqual(
          winnerGeometry.nameClientWidth + 1,
        );
      } finally {
        await safeClose(context);
      }
    }
  });
});
