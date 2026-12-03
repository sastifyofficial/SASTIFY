/**
 * Global SASTIFY browser favicon.
 * Cloudflare Pages middleware injects these tags into every HTML response,
 * including pages added in the future, without editing individual pages.
 */
export async function onRequest({ next }) {
  const response = await next();
  const contentType = response.headers.get("content-type") || "";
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
