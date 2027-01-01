import express from "express";
import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import { fileURLToPath } from "node:url";
import { WebSocketServer } from "ws";
import { nanoid } from "nanoid";
import QRCode from "qrcode";
import {
  activeSeatCount,
  addPlayer,
  applyTurnTimeout,
  boardExpiresAt,
  boardLastActivityAt,
  claimSeat,
  createGame,
  freeDisconnectedSeat,
  isBoardExpired,
  joinWaitingList,
  leavePlayerAfterOpponentGrace,
  leaveWaitingList,
  makeMove,
  markPlayerDisconnected,
  normalizeMoveTimeLimitMs,
  occupiedSeatCount,
  pauseGame,
  publicGame,
  rejoinPlayerByClient,
  releaseExpiredDisconnectedSeats,
  resetGame,
  resumeGame,
} from "./game.js";

const PORT = process.env.PORT || 3000;
const app = express();
const server = createServer(app);
const wss = new WebSocketServer({ server, path: "/ws" });
const rooms = new Map();
const sockets = new Map();
const roomTimers = new Map();
const elmShellPath = fileURLToPath(
  new URL("../public/elm.html", import.meta.url),
);

function servePrimaryShell(_req, res) {
  res.type("html").send(readFileSync(elmShellPath, "utf8"));
}

function serveElmShell(_req, res) {
  res.type("html").send(readFileSync(elmShellPath, "utf8"));
}

app.get("/", servePrimaryShell);
app.get("/elm", serveElmShell);
app.get("/room/:roomId", (req, res) => {
  const roomId = safeRoomId(req.params.roomId);
  if (!roomId) return res.redirect(302, "/");
  return res.redirect(302, `/?board=${encodeURIComponent(roomId)}`);
});

app.use(express.static("public", { extensions: ["html"], index: false }));

app.get("/api/health", (_req, res) => {
  cleanupExpiredRooms();
  res.json({ ok: true, rooms: rooms.size, uptime: process.uptime() });
});

app.post("/api/rooms", express.json(), (req, res) => {
  cleanupExpiredRooms();
  const roomId = nanoid(8);
  const creatorClientId = cleanClientId(req.body?.clientId);
  const moveTimeLimitMs = normalizeMoveTimeLimitMs(
    Number(req.body?.moveTimeLimitSeconds) * 1000,
    15000,
  );
  const game = createGame(roomId, { moveTimeLimitMs, creatorClientId });
  rooms.set(roomId, game);
  const shareUrl = roomUrl(roomId, originFromRequest(req));
  res.json({
    roomId,
    boardCode: roomId,
    url: shareUrl,
    inviteUrl: shareUrl,
    moveTimeLimitMs: game.moveTimeLimitMs,
  });
});

app.get("/api/rooms", (req, res) => {
  cleanupExpiredRooms();
  const origin = originFromRequest(req);
  const requestClientId = cleanClientId(req.query.clientId);
  const summaries = [...rooms.values()]
    .map((game) => publicRoomSummary(game, origin, requestClientId))
    .sort((a, b) => Number(b.updatedAt || 0) - Number(a.updatedAt || 0));
  res.json({ rooms: summaries });
});

app.delete("/api/rooms/:roomId", (req, res) => {
  cleanupExpiredRooms();
  const roomId = safeRoomId(req.params.roomId);
  if (!roomId) return res.status(400).json({ error: "Invalid room code." });
  const game = rooms.get(roomId);
  if (!game)
    return res.status(404).json({ error: "Game not found or expired." });
  const requestClientId = cleanClientId(req.query.clientId);
  if (!requestClientId || requestClientId !== game.creatorClientId) {
    return res.status(403).json({
      error: "Only the board creator can delete this board.",
    });
  }
  deleteRoom(roomId, {
    notifyType: "BoardNotFound",
    payload: {
      boardCode: roomId,
      reason: "deleted_by_owner",
      message: "Board deleted by owner.",
    },
  });
  return res.json({ ok: true, roomId });
});

app.get("/api/rooms/:roomId", (req, res) => {
  cleanupExpiredRooms();
  const roomId = safeRoomId(req.params.roomId);
  if (!roomId) return res.status(400).json({ error: "Invalid room code." });
  const game = rooms.get(roomId);
  if (!game)
    return res.status(404).json({ error: "Game not found or expired." });
  const shareUrl = roomUrl(roomId, originFromRequest(req));
  res.json({
    roomId,
    boardCode: roomId,
    url: shareUrl,
    inviteUrl: shareUrl,
    moveTimeLimitMs: game.moveTimeLimitMs || 0,
  });
});

app.get("/api/qr", async (req, res) => {
  const url =
    typeof req.query.url === "string"
      ? req.query.url
      : roomUrl(String(req.query.room || ""), originFromRequest(req));
  try {
    const png = await QRCode.toBuffer(url, {
      type: "png",
      margin: 1,
      scale: 8,
      color: { dark: "#102a1a", light: "#ffffff" },
    });
    res.setHeader("content-type", "image/png");
    res.send(png);
  } catch (error) {
    res.status(500).json({ error: "Could not generate QR code." });
  }
});

wss.on("connection", (ws) => {
  const socketState = { roomId: null, playerId: null, clientId: null };
  sockets.set(ws, socketState);

  ws.on("message", (raw) => {
    let msg;
    try {
      msg = JSON.parse(raw.toString());
    } catch {
      return send(ws, "error", { error: "Invalid JSON." });
    }
    cleanupExpiredRooms();

    if (msg.type === "join") {
      const roomId = readBoardCode(msg);
      if (!roomId) return send(ws, "error", { error: "Invalid room code." });
      const game = rooms.get(roomId);
      if (!game)
        return send(ws, "error", { error: "Game not found or expired." });
      const result = addPlayer(game, msg.name, msg.clientId);
      if (!result.ok) return send(ws, "error", { error: result.error });
      socketState.roomId = roomId;
      socketState.playerId = result.playerId;
      socketState.clientId = cleanClientId(msg.clientId);
      send(ws, "joined", {
        playerId: result.playerId,
        roomId,
        boardCode: roomId,
        url: roomUrl(roomId),
      });
      broadcast(roomId);
      return;
    }

    if (msg.type === "watch") {
      const roomId = readBoardCode(msg);
      if (!roomId) return send(ws, "error", { error: "Invalid room code." });
      const game = rooms.get(roomId);
      if (!game)
        return send(ws, "error", { error: "Game not found or expired." });
      if (socketState.roomId !== roomId) socketState.playerId = null;
      socketState.roomId = roomId;
      socketState.clientId = cleanClientId(msg.clientId);
      const rejoin = rejoinPlayerByClient(game, msg.clientId);
      if (rejoin.ok) {
        socketState.playerId = rejoin.playerId;
        send(ws, "joined", {
          playerId: rejoin.playerId,
          roomId,
          boardCode: roomId,
          rejoined: true,
        });
      }
      broadcast(roomId);
      return;
    }

    if (msg.type === "claimSeat") {
      const roomId = readBoardCode(msg);
      if (!roomId) return send(ws, "error", { error: "Invalid room code." });
      const game = rooms.get(roomId);
      if (!game)
        return send(ws, "error", { error: "Game not found or expired." });
      const result = claimSeat(game, msg.seatId, msg.name, msg.clientId);
      if (!result.ok) return send(ws, "error", { error: result.error });
      socketState.roomId = roomId;
      socketState.playerId = result.playerId;
      socketState.clientId = cleanClientId(msg.clientId);
      send(ws, "joined", {
        playerId: result.playerId,
        roomId,
        boardCode: roomId,
        rejoined: Boolean(result.rejoined),
      });
      broadcast(roomId);
      return;
    }

    if (msg.type === "joinWaitingList") {
      const roomId = readBoardCode(msg);
      if (!roomId) return send(ws, "error", { error: "Invalid room code." });
      const game = rooms.get(roomId);
      if (!game)
        return send(ws, "error", { error: "Game not found or expired." });
      const result = joinWaitingList(game, msg.name, msg.clientId);
      if (!result.ok) return send(ws, "error", { error: result.error });
      socketState.roomId = roomId;
      socketState.clientId = cleanClientId(msg.clientId);
      send(ws, "waitingListJoined", {
        roomId,
        boardCode: roomId,
        rejoined: Boolean(result.rejoined),
      });
      broadcast(roomId);
      return;
    }

    if (msg.type === "leaveWaitingList") {
      const roomId = safeRoomId(readBoardCode(msg) || socketState.roomId);
      if (!roomId) return send(ws, "error", { error: "Invalid room code." });
      const game = rooms.get(roomId);
      if (!game)
        return send(ws, "error", { error: "Game not found or expired." });
      const result = leaveWaitingList(game, msg.clientId);
      if (!result.ok) return send(ws, "error", { error: result.error });
      socketState.roomId = roomId;
      socketState.clientId = cleanClientId(msg.clientId);
      send(ws, "waitingListLeft", { roomId, boardCode: roomId });
      broadcast(roomId);
      return;
    }

    const game = socketState.roomId ? rooms.get(socketState.roomId) : null;
    if (!game) return send(ws, "error", { error: "Join a room first." });

    if (msg.type === "move") {
      const timeout = applyTurnTimeout(game);
      if (timeout.ok) {
        broadcast(socketState.roomId);
        const timeoutMessage = timeout.paused
          ? timeout.origin === "repeated-player-timeouts"
            ? "Same player timed out too often — game paused."
            : "Both players timed out — game paused."
          : "Time expired — turn passed.";
        return send(ws, "error", { error: timeoutMessage });
      }
      const result = makeMove(game, socketState.playerId, msg.to);
      if (!result.ok) return send(ws, "error", { error: result.error });
      broadcast(socketState.roomId);
      return;
    }

    if (msg.type === "leave") {
      if (!socketState.playerId)
        return send(ws, "error", { error: "You are not occupying a seat." });
      const leavingPlayerId = socketState.playerId;
      const result = leavePlayerAfterOpponentGrace(game, leavingPlayerId);
      if (!result.ok) return send(ws, "error", { error: result.error });
      socketState.playerId = null;
      clearPlayerSocketState(socketState.roomId, leavingPlayerId);
      send(ws, "left", {
        playerId: leavingPlayerId,
        roomId: socketState.roomId,
        boardCode: socketState.roomId,
        forfeit: result.forfeit,
        winner: result.winner,
      });
      broadcast(socketState.roomId);
      return;
    }

    if (msg.type === "freeSeat") {
      if (!socketState.playerId)
        return send(ws, "error", {
          error: "Only the seated opponent can free a disconnected seat.",
        });
      const result = freeDisconnectedSeat(
        game,
        socketState.playerId,
        msg.seatId,
      );
      if (!result.ok) return send(ws, "error", { error: result.error });
      send(ws, "seatFreed", {
        playerId: result.playerId,
        roomId: socketState.roomId,
        boardCode: socketState.roomId,
        winner: result.winner,
        forfeit: result.forfeit,
      });
      broadcast(socketState.roomId);
      return;
    }

    if (msg.type === "pause") {
      if (!socketState.playerId)
        return send(ws, "error", { error: "Only joined players can pause." });
      const result = pauseGame(game, {
        reason: "manual",
        byPlayerId: socketState.playerId,
      });
      if (!result.ok) return send(ws, "error", { error: result.error });
      broadcast(socketState.roomId);
      return;
    }

    if (msg.type === "resume") {
      if (!socketState.playerId)
        return send(ws, "error", { error: "Only joined players can resume." });
      const result = resumeGame(game, Date.now(), socketState.playerId);
      if (!result.ok) return send(ws, "error", { error: result.error });
      broadcast(socketState.roomId);
      return;
    }

    if (msg.type === "reset") {
      if (!socketState.playerId)
        return send(ws, "error", {
          error: "Only joined players can start a new round.",
        });
      if (
        game.status === "paused" &&
        game.pause?.byPlayerId &&
        game.pause.byPlayerId !== socketState.playerId
      ) {
        return send(ws, "error", {
          error:
            "Only the player who paused or timed out can start a new round while paused.",
        });
      }
      resetGame(game);
      broadcast(socketState.roomId);
      return;
    }
  });

  ws.on("close", () => {
    const state = sockets.get(ws);
    sockets.delete(ws);
    if (!state?.roomId || !state.playerId) return;
    if (hasOpenPlayerSocket(state.roomId, state.playerId)) return;
    const game = rooms.get(state.roomId);
    if (!game) return;
    const result = markPlayerDisconnected(game, state.playerId);
    if (result.ok) broadcast(state.roomId);
  });
});

function cleanupExpiredRooms(now = Date.now()) {
  for (const [roomId, game] of rooms.entries()) {
    releaseExpiredDisconnectedSeats(game, now);
    if (!isBoardExpired(game, now)) continue;
    deleteRoom(roomId, {
      notifyType: "BoardNotFound",
      payload: {
        boardCode: roomId,
        reason: "not_found_or_expired",
        message: "Board not found or expired.",
      },
    });
  }
}

function deleteRoom(roomId, { notifyType = null, payload = null } = {}) {
  clearTimeout(roomTimers.get(roomId));
  roomTimers.delete(roomId);
  rooms.delete(roomId);
  for (const [client, state] of sockets.entries()) {
    if (state.roomId !== roomId) continue;
    state.roomId = null;
    state.playerId = null;
    if (notifyType && payload) send(client, notifyType, payload);
  }
}

function safeRoomId(value) {
  const roomId = String(value || "").trim();
  return /^[A-Za-z0-9_-]{6,32}$/.test(roomId) ? roomId : null;
}

function readBoardCode(message) {
  if (!message || typeof message !== "object") return null;
  return safeRoomId(message.roomId || message.boardCode);
}

function cleanClientId(value) {
  const clientId = String(value || "").trim();
  return clientId ? clientId.slice(0, 96) : null;
}

function hasOpenPlayerSocket(roomId, playerId) {
  for (const [client, state] of sockets.entries()) {
    if (
      state.roomId === roomId &&
      state.playerId === playerId &&
      client.readyState === client.OPEN
    )
      return true;
  }
  return false;
}

function clearPlayerSocketState(roomId, playerId) {
  for (const state of sockets.values()) {
    if (state.roomId === roomId && state.playerId === playerId)
      state.playerId = null;
  }
}

function broadcast(roomId) {
  const game = rooms.get(roomId);
  if (!game) return;
  releaseExpiredDisconnectedSeats(game);
  applyTurnTimeout(game);
  const payload = statePayloadFromGame(game);
  for (const [client, state] of sockets.entries()) {
    if (state.roomId === roomId && client.readyState === client.OPEN) {
      send(client, "state", payload);
    }
  }
  scheduleRoomTimeout(roomId);
}

function scheduleRoomTimeout(roomId) {
  clearTimeout(roomTimers.get(roomId));
  roomTimers.delete(roomId);
  const game = rooms.get(roomId);
  if (!game) return;
  const now = Date.now();
  const delays = [];
  if (game.status === "playing" && game.moveTimeLimitMs && game.turnStartedAt) {
    delays.push(game.turnStartedAt + game.moveTimeLimitMs - now + 30);
  }
  for (const playerId of ["p1", "p2"]) {
    const canBeFreedAt =
      game.players?.[playerId]?.status === "disconnected"
        ? game.players[playerId].canBeFreedAt
        : null;
    if (Number.isFinite(canBeFreedAt)) delays.push(canBeFreedAt - now + 30);
  }
  if (!delays.length) return;
  const delay = Math.max(0, Math.min(...delays));
  const timer = setTimeout(() => {
    const current = rooms.get(roomId);
    if (!current) return;
    const released = releaseExpiredDisconnectedSeats(current);
    const timeout = applyTurnTimeout(current);
    if (released.ok || timeout.ok) broadcast(roomId);
    else scheduleRoomTimeout(roomId);
  }, delay);
  roomTimers.set(roomId, timer);
}

function send(ws, type, payload) {
  if (ws.readyState === ws.OPEN) ws.send(JSON.stringify({ type, ...payload }));
}

function statePayloadFromGame(game) {
  return {
    boardCode: game.roomId,
    version: Number(game.version || 1),
    game: publicGame(game),
  };
}

function publicRoomSummary(game, requestOrigin, requestClientId = null) {
  const activeCount = activeSeatCount(game);
  const occupiedCount = occupiedSeatCount(game);
  const publicState = publicGame(game);
  const lastResult = publicState.history.length
    ? publicState.history[publicState.history.length - 1]
    : null;
  return {
    roomId: game.roomId,
    boardCode: game.roomId,
    url: roomUrl(game.roomId, requestOrigin),
    inviteUrl: roomUrl(game.roomId, requestOrigin),
    elmUrl: elmRoomUrl(game.roomId, requestOrigin),
    status: game.status,
    state:
      publicState.status === "finished"
        ? "BetweenRounds"
        : publicState.status === "playing"
          ? "SessionActive"
          : publicState.status === "paused"
            ? "SessionPaused"
            : occupiedCount === 1
              ? "OneSeatOccupied"
              : "WaitingForPlayers",
    players: publicState.players,
    occupancy: {
      activeCount,
      occupiedCount,
      vacantCount: 2 - occupiedCount,
      p1: publicState.players.p1?.status || "vacant",
      p2: publicState.players.p2?.status || "vacant",
    },
    score: publicState.score,
    moveCount: Array.isArray(game.moves) ? game.moves.length : 0,
    historyCount: Array.isArray(game.history) ? game.history.length : 0,
    isOwner:
      Boolean(requestClientId) && requestClientId === game.creatorClientId,
    lastResult,
    createdAt: game.createdAt,
    updatedAt: game.updatedAt,
    lastActivityAt: boardLastActivityAt(game),
    expiresAt: boardExpiresAt(game),
  };
}

function roomUrl(roomId, requestOrigin) {
  const base =
    requestOrigin ||
    process.env.PUBLIC_URL ||
    (process.env.RAILWAY_PUBLIC_DOMAIN &&
      `https://${process.env.RAILWAY_PUBLIC_DOMAIN}`) ||
    `http://localhost:${PORT}`;
  return `${base}/?board=${encodeURIComponent(roomId)}`;
}

function elmRoomUrl(roomId, requestOrigin) {
  return roomUrl(roomId, requestOrigin);
}

function originFromRequest(req) {
  const host = req.get("x-forwarded-host") || req.get("host");
  if (!host) return null;
  const protocol = req.get("x-forwarded-proto") || req.protocol || "http";
  return `${protocol}://${host}`;
}

server.listen(PORT, () => {
  console.log(`Traceball Arena listening on ${PORT}`);
});
