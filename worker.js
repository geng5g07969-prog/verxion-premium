const VERSION = "1.0.0";
const JSON_HEADERS = {
  "Content-Type": "application/json; charset=utf-8",
  "Cache-Control": "no-store",
  "X-Content-Type-Options": "nosniff",
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type"
};
function response(data, status = 200) {
  return new Response(JSON.stringify(data, null, 2), { status, headers: JSON_HEADERS });
}
function isValidHost(host) {
  const value = host.toLowerCase();
  if (value === "localhost" || value.endsWith(".localhost") || value.endsWith(".local") || value.startsWith("[") || /^[0-9.]+$/.test(value)) return false;
  return true;
}
function isAllowedHost(host, env) {
  const configured = (env.ALLOWED_HOSTS || "").split(",").map(item => item.trim().toLowerCase()).filter(Boolean);
  return configured.some(domain => host === domain || host.endsWith("." + domain));
}

// --- Google Sign-In (VERXION Hub) — siap deploy, menunggu GOOGLE_WEB_CLIENT_ID ---
// Endpoint: POST /api/v1/auth/google  body { idToken }
// Verifikasi ID token Google: tanda tangan RS256 via JWKS Google,
// aud == GOOGLE_WEB_CLIENT_ID, iss Google, exp belum lewat, email_verified.
// Mengembalikan profil dasar saja; sesi/token aplikasi dibuat tahap berikutnya.
const GOOGLE_JWKS_URL = "https://www.googleapis.com/oauth2/v3/certs";
let jwksCache = { keys: null, exp: 0 };
function b64urlToBytes(v) {
  const b = v.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(v.length / 4) * 4, "=");
  const bin = atob(b); const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}
function b64urlToJson(v) { return JSON.parse(new TextDecoder().decode(b64urlToBytes(v))); }
async function googleJwks() {
  if (jwksCache.keys && Date.now() < jwksCache.exp) return jwksCache.keys;
  const r = await fetch(GOOGLE_JWKS_URL);
  if (!r.ok) throw new Error("jwks_fetch_failed");
  const j = await r.json();
  const cc = r.headers.get("cache-control") || "";
  const m = cc.match(/max-age=(\d+)/);
  jwksCache = { keys: j.keys || [], exp: Date.now() + (m ? Number(m[1]) * 1000 : 3600000) };
  return jwksCache.keys;
}
async function verifyGoogleIdToken(idToken, expectedAud) {
  const parts = String(idToken || "").split(".");
  if (parts.length !== 3) throw new Error("token_format");
  const header = b64urlToJson(parts[0]);
  const payload = b64urlToJson(parts[1]);
  if (header.alg !== "RS256" || !header.kid) throw new Error("token_alg");
  const keys = await googleJwks();
  const jwk = keys.find(k => k.kid === header.kid);
  if (!jwk) throw new Error("token_kid_unknown");
  const key = await crypto.subtle.importKey("jwk", jwk, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]);
  const ok = await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, b64urlToBytes(parts[2]), new TextEncoder().encode(parts[0] + "." + parts[1]));
  if (!ok) throw new Error("token_signature");
  const now = Math.floor(Date.now() / 1000);
  if (payload.aud !== expectedAud) throw new Error("token_audience");
  if (payload.iss !== "https://accounts.google.com" && payload.iss !== "accounts.google.com") throw new Error("token_issuer");
  if (!payload.exp || payload.exp <= now) throw new Error("token_expired");
  if (payload.email_verified !== true && payload.email_verified !== "true") throw new Error("email_not_verified");
  if (!payload.sub) throw new Error("token_subject");
  return payload;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: JSON_HEADERS });
    try {
      if (request.method === "GET" && url.pathname === "/health") {
        return response({ success: true, service: "VERXION Premium Backend", status: "online", version: VERSION });
      }
      if (request.method === "GET" && url.pathname === "/api/v1/capabilities") {
        return response({ success: true, version: VERSION, features: { directFiles: true, permittedMediaSources: true, urlValidation: true, downloadQueue: false, cloudStorage: false, downloadProxy: true, googleLogin: !!env.GOOGLE_WEB_CLIENT_ID }, note: "Download proxy enabled for approved sources." });
      }
      if (request.method === "POST" && url.pathname === "/api/v1/validate-url") {
        const contentLength = Number(request.headers.get("content-length") || 0);
        if (contentLength > 8192) return response({ success: false, error: "Request body too large" }, 413);
        const body = await request.json().catch(() => null);
        if (!body || typeof body.url !== "string") return response({ success: false, error: "A valid URL field is required" }, 400);
        let target;
        try { target = new URL(body.url); } catch { return response({ success: false, error: "Invalid URL" }, 400); }
        if (target.protocol !== "https:") return response({ success: false, error: "Only HTTPS URLs are accepted" }, 400);
        if (target.username || target.password || !isValidHost(target.hostname)) return response({ success: false, error: "URL host or credentials are not allowed" }, 400);
        const allowed = isAllowedHost(target.hostname, env);
        if (!allowed) return response({ success: false, status: "review_required", error: "Source domain is not on the approved list" }, 403);
        return response({ success: true, status: "validated", hostname: target.hostname, message: "URL passed basic source validation" });
      }
      if (request.method === "GET" && url.pathname === "/api/v1/download") {
        const targetParam = url.searchParams.get("url");
        if (!targetParam) return response({ success: false, error: "A valid URL field is required" }, 400);
        let target;
        try { target = new URL(targetParam); } catch { return response({ success: false, error: "Invalid URL" }, 400); }
        if (target.protocol !== "https:") return response({ success: false, error: "Only HTTPS URLs are accepted" }, 400);
        if (target.username || target.password || !isValidHost(target.hostname)) return response({ success: false, error: "URL host or credentials are not allowed" }, 400);
        if (!isAllowedHost(target.hostname, env)) return response({ success: false, status: "review_required", error: "Source domain is not on the approved list" }, 403);
        const upstream = await fetch(target.toString(), { redirect: "follow", headers: { "User-Agent": "VERXION-Premium-Backend/1.0 (https://verxio-backend-2.verxion47.workers.dev)" } });
        if (!upstream.ok || !upstream.body) return response({ success: false, error: "Source fetch failed", status: upstream.status }, 502);
        const type = upstream.headers.get("content-type") || "";
        if (type.includes("text/html")) return response({ success: false, error: "Source is a web page, not a direct file" }, 415);
        const length = Number(upstream.headers.get("content-length") || 0);
        if (length > 524288000) return response({ success: false, error: "File exceeds 500 MB proxy limit" }, 413);
        const name = (target.pathname.split("/").filter(Boolean).pop() || "verxion-download.bin").replace(/[^A-Za-z0-9._-]/g, "_");
        const headers = new Headers(JSON_HEADERS);
        headers.set("Content-Type", type || "application/octet-stream");
        headers.set("Content-Disposition", 'attachment; filename="' + name + '"');
        if (length) headers.set("Content-Length", String(length));
        return new Response(upstream.body, { status: 200, headers });
      }

      if (request.method === "POST" && url.pathname === "/api/v1/auth/google") {
        if (!env.GOOGLE_WEB_CLIENT_ID) return response({ success: false, status: "not_configured", error: "Google login belum dikonfigurasi (GOOGLE_WEB_CLIENT_ID kosong)" }, 503);
        const contentLength = Number(request.headers.get("content-length") || 0);
        if (contentLength > 16384) return response({ success: false, error: "Request body too large" }, 413);
        const body = await request.json().catch(() => null);
        if (!body || typeof body.idToken !== "string") return response({ success: false, error: "idToken wajib ada" }, 400);
        try {
          const p = await verifyGoogleIdToken(body.idToken, env.GOOGLE_WEB_CLIENT_ID);
          return response({ success: true, status: "verified", user: { sub: p.sub, email: p.email || null, name: p.name || null, picture: p.picture || null } });
        } catch (e) {
          return response({ success: false, status: "invalid_token", error: String(e && e.message || "invalid_token") }, 401);
        }
      }
      return response({ success: false, error: "Endpoint not found" }, 404);
    } catch {
      return response({ success: false, error: "Internal server error" }, 500);
    }
  }
};

// VERXION backend build trigger
