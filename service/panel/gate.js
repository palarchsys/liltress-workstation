import crypto from "crypto";
import { spawnSync } from "child_process";
import express from "express";

const HOUR = 3600 * 1000;

function isFlag(pathname) {
  return /^\/flags\/[a-z]{2}\.svg$/.test(pathname);
}

function isStatic(pathname) {
  if (pathname === "/base.css" || pathname === "/favicon.ico" || pathname === "/panel.js" || isFlag(pathname)) {
    return true;
  }
  return pathname.startsWith("/client/");
}

function isRead(method) {
  return method === "GET" || method === "HEAD";
}

function gatePage(pathname) {
  return (
    pathname === "/login" ||
    pathname === "/login.html" ||
    pathname === "/login-reset" ||
    pathname === "/login-reset.html"
  );
}

function isGate(req) {
  if (isRead(req.method) && gatePage(req.path)) {
    return true;
  }
  if (req.method === "POST" && (req.path === "/login" || req.path === "/login/reset")) {
    return true;
  }
  return isStatic(req.path);
}

function readCookie(req) {
  const raw = String(req.headers.cookie || "");
  const match = raw.match(/(?:^|; )liltress-panel=([A-Fa-f0-9]{64})(?:;|$)/);
  return match ? match[1] : "";
}

function sessionLive(sessions, token, now) {
  const born = sessions.get(token);
  if (!born) {
    return false;
  }
  if (now - born > HOUR) {
    sessions.delete(token);
    return false;
  }
  return true;
}

function writeCookie(res, token) {
  res.setHeader("Set-Cookie", `liltress-panel=${token}; HttpOnly; SameSite=Lax; Path=/`);
}

function runPin(options, command, pin) {
  const bin = options.useSudo ? "sudo" : "bash";
  const args = options.useSudo ? ["-n", options.script, command] : [options.script, command];
  const result = spawnSync(bin, args, {
    input: pin,
    encoding: "utf8",
    env: { ...process.env, INSTALL_DIRECTORY: options.installDirectory },
  });
  return result.status;
}

function acceptForm(req, res, next) {
  express.urlencoded({ extended: false, limit: "1kb" })(req, res, (err) => {
    if (err) {
      res.redirect(302, "/login");
      return;
    }
    next();
  });
}

function takePin(body) {
  const pin = typeof body?.pin === "string" ? body.pin : "";
  if (!/^[0-9]{8}$/.test(pin)) {
    return "";
  }
  return pin;
}

export function attachGate(app, options) {
  const sessions = new Map();
  if (options.demo) {
    runPin(options, "issue", "");
  }
  app.post("/login", acceptForm, (req, res) => {
    const pin = takePin(req.body);
    if (!pin || runPin(options, "check", pin) !== 0) {
      res.redirect(302, "/login");
      return;
    }
    const token = crypto.randomBytes(32).toString("hex");
    sessions.set(token, Date.now());
    writeCookie(res, token);
    res.redirect(302, "/");
  });
  app.post("/login/reset", (req, res) => {
    if (runPin(options, "reset", "") === 0) {
      sessions.clear();
    }
    res.redirect(302, "/login");
  });
  app.use((req, res, next) => {
    if (isGate(req) || sessionLive(sessions, readCookie(req), Date.now())) {
      next();
      return;
    }
    if (req.path.startsWith("/api/")) {
      options.refuse(res);
      return;
    }
    res.redirect(302, "/login");
  });
}
