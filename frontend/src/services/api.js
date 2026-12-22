import { dispatchAdminDataRefresh } from "./adminDataRefresh";

const API_BASE_URL = (
  import.meta.env.VITE_API_BASE_URL || "http://localhost:4000/api/v1"
).replace(/\/+$/, "");
const SESSION_KEY = "adminSession";

export class SessionExpiredError extends Error {
  constructor() {
    super("Your admin session expired. Please sign in again.");
    this.name = "SessionExpiredError";
  }
}

function readSession() {
  const saved = sessionStorage.getItem(SESSION_KEY);
  if (!saved) return null;
  try {
    const session = JSON.parse(saved);
    if (
      session?.role === "admin" &&
      typeof session.accessToken === "string" &&
      typeof session.refreshToken === "string"
    ) {
      return {
        ...session,
        mustChangePassword: session.mustChangePassword === true,
      };
    }
  } catch {
    sessionStorage.removeItem(SESSION_KEY);
  }
  sessionStorage.removeItem(SESSION_KEY);
  return null;
}

function saveSession(data) {
  if (
    typeof data?.accessToken !== "string" ||
    typeof data?.refreshToken !== "string" ||
    data?.user?.role !== "admin"
  ) {
    throw new Error("The backend did not return an admin session.");
  }
  const session = {
    accessToken: data.accessToken,
    refreshToken: data.refreshToken,
    role: "admin",
    mustChangePassword:
      data.mustChangePassword === true || data.user?.mustChangePassword === true,
  };
  sessionStorage.setItem(SESSION_KEY, JSON.stringify(session));
  return session;
}

async function readJsonResponse(response) {
  let payload;
  try {
    payload = await response.json();
  } catch {
    throw new Error("The backend returned an invalid response.");
  }
  if (!response.ok || payload?.success !== true) {
    throw new Error(
      typeof payload?.message === "string"
        ? payload.message
        : `The request failed (${response.status}).`,
    );
  }
  return payload.data ?? {};
}

async function refreshSession() {
  const session = readSession();
  if (!session) throw new SessionExpiredError();
  let response;
  try {
    response = await fetch(`${API_BASE_URL}/auth/refresh`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ refreshToken: session.refreshToken }),
    });
  } catch {
    throw new Error("Could not reach the backend to renew the admin session.");
  }
  try {
    return saveSession(await readJsonResponse(response));
  } catch {
    sessionStorage.removeItem(SESSION_KEY);
    throw new SessionExpiredError();
  }
}

export async function signInAdmin(identifier, password) {
  let response;
  try {
    response = await fetch(`${API_BASE_URL}/auth/login`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ identifier, password, role: "admin" }),
    });
  } catch {
    throw new Error("Could not reach the backend. Check your connection.");
  }
  const data = await readJsonResponse(response);
  if (data.otpRequired !== true) saveSession(data);
  return data;
}

export async function verifyAdminOtp(otpToken, otp) {
  let response;
  try {
    response = await fetch(`${API_BASE_URL}/auth/verify-otp`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ otpToken, otp }),
    });
  } catch {
    throw new Error("Could not reach the backend. Check your connection.");
  }
  const data = await readJsonResponse(response);
  saveSession(data);
  return data;
}

export function hasAdminSession() {
  return readSession() !== null;
}

export function requiresPasswordChange() {
  return readSession()?.mustChangePassword === true;
}

export function clearAdminSession() {
  sessionStorage.removeItem(SESSION_KEY);
}

async function authenticatedFetch(path, options = {}) {
  let session = readSession();
  if (!session) throw new SessionExpiredError();
  const request = (accessToken) =>
    fetch(`${API_BASE_URL}/${path.replace(/^\/+/, "")}`, {
      ...options,
      headers: {
        ...options.headers,
        Authorization: `Bearer ${accessToken}`,
      },
    });

  let response;
  try {
    response = await request(session.accessToken);
  } catch {
    throw new Error("Could not reach the backend. Check your connection.");
  }
  if (response.status === 401) {
    session = await refreshSession();
    try {
      response = await request(session.accessToken);
    } catch {
      throw new Error("Could not reach the backend. Check your connection.");
    }
  }
  if (response.status === 401) {
    sessionStorage.removeItem(SESSION_KEY);
    throw new SessionExpiredError();
  }
  return response;
}

export async function adminRequest(path, { method = "GET", body } = {}) {
  const isFormData = typeof FormData !== "undefined" && body instanceof FormData;
  const response = await authenticatedFetch(path, {
    method,
    headers: body === undefined || isFormData ? {} : { "Content-Type": "application/json" },
    ...(body === undefined ? {} : { body: isFormData ? body : JSON.stringify(body) }),
  });
  const data = await readJsonResponse(response);
  if (method.toUpperCase() !== "GET") dispatchAdminDataRefresh();
  return data;
}

export async function streamAdminEvents(onEvent, signal) {
  const response = await authenticatedFetch("admin/events", {
    headers: { Accept: "text/event-stream" },
    signal,
  });
  if (!response.ok) {
    await readJsonResponse(response);
    throw new Error(`The live update connection failed (${response.status}).`);
  }
  if (!response.body) {
    throw new Error("The browser does not support live admin updates.");
  }

  const reader = response.body.getReader();
  const decoder = new TextDecoder();
  let buffer = "";
  try {
    while (!signal.aborted) {
      const { done, value } = await reader.read();
      if (done) return;
      buffer = (buffer + decoder.decode(value, { stream: true })).replace(/\r\n/g, "\n");
      let boundary = buffer.indexOf("\n\n");
      while (boundary !== -1) {
        const frame = buffer.slice(0, boundary);
        buffer = buffer.slice(boundary + 2);
        const data = frame
          .split("\n")
          .filter((line) => line.startsWith("data:"))
          .map((line) => line.slice(5).trimStart())
          .join("\n");
        if (data) onEvent(JSON.parse(data));
        boundary = buffer.indexOf("\n\n");
      }
    }
  } finally {
    reader.releaseLock();
  }
}

export async function signOutAdmin() {
  const session = readSession();
  let errorMessage = null;
  try {
    if (session?.refreshToken) {
      const response = await fetch(`${API_BASE_URL}/auth/logout`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ refreshToken: session.refreshToken }),
      });
      if (!response.ok) {
        errorMessage = "The backend could not confirm session revocation.";
      } else {
        await readJsonResponse(response);
      }
    }
  } catch (error) {
    errorMessage =
      error instanceof Error ? error.message : "The backend could not revoke the session.";
  } finally {
    sessionStorage.removeItem(SESSION_KEY);
  }
  return errorMessage;
}
