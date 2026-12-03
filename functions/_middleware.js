/**
 * SASTIFY global branding:
 * - Adds browser favicon tags to every HTML page.
 * - Serves the user's published logo as the installed PWA/home-screen icon.
 */
const SUPABASE_URL = "https://eepluqdmtvsvhqxcvtll.supabase.co";
const SUPABASE_ANON_KEY = "sb_publishable_IyNT7oX8fjD0ejmXsWN9yA_09hBFkbM";

async function getPublishedLogo() {
  try {
    const response = await fetch(SUPABASE_URL + "/rest/v1/rpc/get_published_welcome", {
      method: "POST",
      headers: {
        apikey: SUPABASE_ANON_KEY,
        "Content-Type": "application/json"
      },
      body: "{}"
    });
    if (!response.ok) return null;
    const data = await response.json();
    const published = data && (data.published || data);
    const logo = published && (published["site-logo"] || published.site_logo || published["favicon-logo"] || published.favicon_logo);
    return typeof logo === "string" && /^https:\/\//i.test(logo) ? logo : null;
  } catch (_) {
    return null;
  }
}

export async function onRequest({ request, next }) {
  const url = new URL(request.url);
  const response = await next();
  const contentType = response.headers.get("content-type") || "";

  if (url.pathname === "/manifest.webmanifest" && contentType.toLowerCase().includes("json")) {
    let manifest;
    try {
      manifest = await response.clone().json();
    } catch (_) {
      return response;
    }
    const logo = await getPublishedLogo();
    if (logo) {
      // Use only the owner's uploaded logo; don't leave the generic S monogram
      // as an alternative icon that Chrome might choose instead.
      manifest.icons = [
        { src: logo, sizes: "192x192", purpose: "any" },
        { src: logo, sizes: "512x512", purpose: "any maskable" }
      ];
    }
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
          '<link rel="icon" type="image/svg+xml" href="/app-icon.svg?v=global-1">' +
          '<link rel="shortcut icon" href="/app-icon.svg?v=global-1">' +
          '<link rel="apple-touch-icon" href="/app-icon.svg?v=global-1">' +
          '<script src="/assets/sastify-global-favicon.js?v=global-1" defer></script>',
          { html: true }
        );
      }
    })
    .transform(response);
}
