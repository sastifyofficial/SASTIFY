import { createClient } from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";

const cors = {
  "Access-Control-Allow-Origin": "https://sastify.pages.dev",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const headers = { ...cors, "Content-Type": "application/json" };
  try {
    if (req.method !== "POST") return new Response(JSON.stringify({ error: "Method not allowed" }), { status: 405, headers });
    const url = Deno.env.get("SUPABASE_URL")!;
    const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
    const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const pub = Deno.env.get("VAPID_PUBLIC_KEY")!;
    const priv = Deno.env.get("VAPID_PRIVATE_KEY")!;
    if (!pub || !priv) throw new Error("VAPID secrets are not configured.");

    const authHeader = req.headers.get("Authorization") || "";
    const userClient = createClient(url, anon, { global: { headers: { Authorization: authHeader } } });
    const { data: { user }, error: authError } = await userClient.auth.getUser();
    if (authError || !user) return new Response(JSON.stringify({ error: "Unauthorized" }), { status: 401, headers });

    const adminClient = createClient(url, service);
    const { data: profile } = await adminClient.from("profiles").select("role").eq("id", user.id).maybeSingle();
    if (profile?.role !== "admin") return new Response(JSON.stringify({ error: "Admin access required" }), { status: 403, headers });

    const body = await req.json();
    const recipientId = String(body.user_id || "");
    const title = String(body.title || "SASTIFY").slice(0, 80);
    const message = String(body.body || "You have a new notification.").slice(0, 240);
    const target = String(body.url || "/").startsWith("/") && !String(body.url || "/").startsWith("//") ? String(body.url || "/") : "/";
    if (!recipientId) return new Response(JSON.stringify({ error: "user_id is required" }), { status: 400, headers });

    const { data: subscriptions, error } = await adminClient.from("push_subscriptions").select("id,endpoint,p256dh,auth").eq("user_id", recipientId);
    if (error) throw error;
    webpush.setVapidDetails("mailto:support@sastify.pages.dev", pub, priv);
    const payload = JSON.stringify({ title, body: message, url: target, icon: "/app-icon.svg", badge: "/app-icon.svg" });
    const results = await Promise.all((subscriptions || []).map(async (sub) => {
      try {
        await webpush.sendNotification({ endpoint: sub.endpoint, keys: { p256dh: sub.p256dh, auth: sub.auth } }, payload);
        return { id: sub.id, ok: true };
      } catch (e) {
        if (e?.statusCode === 404 || e?.statusCode === 410) {
          await adminClient.from("push_subscriptions").delete().eq("id", sub.id);
        }
        return { id: sub.id, ok: false, status: e?.statusCode || 0 };
      }
    }));
    return new Response(JSON.stringify({ sent: results.filter(x => x.ok).length, total: results.length }), { status: 200, headers });
  } catch (e) {
    return new Response(JSON.stringify({ error: e?.message || "Internal error" }), { status: 500, headers });
  }
});
