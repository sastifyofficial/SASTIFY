/**
 * SASTIFY global branding and PWA icon.
 * The uploaded Browser / Google Favicon Logo is the source of truth for
 * browser tabs and Android home-screen installation.
 */
const SUPABASE_URL = "https://eepluqdmtvsvhqxcvtll.supabase.co";
const SUPABASE_ANON_KEY = "sb_publishable_IyNT7oX8fjD0ejmXsWN9yA_09hBFkbM";
const ICON_PATH = "/sastify-home-icon";

async function getPublishedLogo() {
  try {
    const response = await fetch(SUPABASE_URL + "/rest/v1/rpc/get_published_welcome", {
      method: "POST",
      headers: { apikey: SUPABASE_ANON_KEY, "Content-Type": "application/json" },
      body: "{}"
    });
    if (!response.ok) return null;
    const data = await response.json();
    const published = data && (data.published || data);
    const logo = published && (
      published["favicon-logo"] || published.favicon_logo ||
      published["site-logo"] || published.site_logo
    );
    return typeof logo === "string" && /^https:\/\//i.test(logo) ? logo : null;
  } catch (_) {
    return null;
  }
}

export async function onRequest({ request, next }) {
  const url = new URL(request.url);

  // Serve the owner's uploaded square logo from the SASTIFY origin.
  // This avoids Chrome treating a remote or generic SVG as the install icon.
  if (url.pathname === ICON_PATH) {
    const logo = await getPublishedLogo();
    if (!logo) return new Response("SASTIFY app icon is not configured", { status: 404 });
    try {
      const image = await fetch(logo, { redirect: "follow" });
      if (!image.ok) return new Response("SASTIFY app icon is unavailable", { status: 502 });
      const headers = new Headers(image.headers);
      headers.set("Cache-Control", "public, max-age=300, stale-while-revalidate=86400");
      headers.set("X-Content-Type-Options", "nosniff");
      headers.delete("content-encoding");
      headers.delete("content-length");
      return new Response(image.body, { status: 200, headers });
    } catch (_) {
      return new Response("SASTIFY app icon is unavailable", { status: 502 });
    }
  }

  const response = await next();
  const contentType = response.headers.get("content-type") || "";

  if (url.pathname === "/manifest.webmanifest" && contentType.toLowerCase().includes("json")) {
    let manifest;
    try { manifest = await response.clone().json(); }
    catch (_) { return response; }

    manifest.icons = [{
      src: ICON_PATH + "?v=uploaded-logo-4",
      sizes: "any",
      purpose: "any maskable"
    }];
    return new Response(JSON.stringify(manifest), {
      status: response.status,
      headers: {
        "Content-Type": "application/manifest+json; charset=utf-8",
        "Cache-Control": "no-store, no-cache, must-revalidate"
      }
    });
  }

  if (!contentType.toLowerCase().includes("text/html")) return response;

  return new HTMLRewriter()
    .on("head", {
      element(head) {
        head.append(
          '<link rel="icon" href="' + ICON_PATH + '?v=uploaded-logo-4">' +
          '<link rel="shortcut icon" href="' + ICON_PATH + '?v=uploaded-logo-4">' +
          '<link rel="apple-touch-icon" href="' + ICON_PATH + '?v=uploaded-logo-4">' +
          '<script src="/assets/sastify-global-favicon.js?v=uploaded-logo-4" defer></script>',
          { html: true }
        );
      }
    })
    .transform(response);
}
