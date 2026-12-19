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
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: JSON_HEADERS });
    try {
      if (request.method === "GET" && url.pathname === "/health") {
        return response({ success: true, service: "VERXION Premium Backend", status: "online", version: VERSION });
      }
      if (request.method === "GET" && url.pathname === "/api/v1/capabilities") {
        return response({ success: true, version: VERSION, features: { directFiles: true, permittedMediaSources: true, urlValidation: true, downloadQueue: false, cloudStorage: false }, note: "Download engine is not enabled yet." });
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
      return response({ success: false, error: "Endpoint not found" }, 404);
    } catch {
      return response({ success: false, error: "Internal server error" }, 500);
    }
  }
};

// VERXION backend build trigger
