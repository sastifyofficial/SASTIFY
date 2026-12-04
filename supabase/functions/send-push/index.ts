import { createClient } from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";

const cors = {
  "Access-Control-Allow-Origin": "https://sastify.pages.dev",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const clean = (value: unknown, max = 180) =>
  String(value ?? "").replace(/[\\u0000-\\u001f\\u007f]/g, " ").trim().slice(0, max);

function buildNotification(body: Record<string, unknown>) {
  const type = clean(body.type || "general", 40).toLowerCase();
  const actor = clean(body.actor_name || body.sender_name, 80);
  const shop = clean(body.shop_name, 80);
  const message = clean(body.message || body.body, 240);
  const privatePreview = body.hide_message === true;
  const urlValue = clean(body.url || "/", 500);
  const target = urlValue.startsWith("/") && !urlValue.startsWith("//") ? urlValue : "/";

  const configs: Record<string, { brand: string; fallbackTitle: string; fallbackBody: string }> = {
    message: { brand: "SASTIFY Messenger", fallbackTitle: "New Message", fallbackBody: "You have received a new message." },
    friend_request: { brand: "SASTIFY Social", fallbackTitle: "Friend Request", fallbackBody: "Someone sent you a friend request." },
    friend_accepted: { brand: "SASTIFY Social", fallbackTitle: "Friend Request Accepted", fallbackBody: "Your friend request was accepted." },
    follow: { brand: "SASTIFY Social", fallbackTitle: "New Follower", fallbackBody: "Someone started following you." },
    like: { brand: "SASTIFY Social", fallbackTitle: "New Like", fallbackBody: "Someone liked your post." },
    comment: { brand: "SASTIFY Social", fallbackTitle: "New Comment", fallbackBody: "Someone commented on your post." },
    reply: { brand: "SASTIFY Social", fallbackTitle: "New Reply", fallbackBody: "Someone replied to your comment." },
    mention: { brand: "SASTIFY Social", fallbackTitle: "You Were Mentioned", fallbackBody: "Someone mentioned you." },
    new_order: { brand: "SASTIFY Shop", fallbackTitle: "New Order", fallbackBody: "You have received a new order." },
    order_update: { brand: "SASTIFY Shop", fallbackTitle: "Order Update", fallbackBody: "Your order status has been updated." },
    payment: { brand: "SASTIFY Shop", fallbackTitle: "Payment Update", fallbackBody: "Your payment status has been updated." },
    low_stock: { brand: "SASTIFY Shop", fallbackTitle: "Low Stock Alert", fallbackBody: "A product is running low on stock." },
    general: { brand: "SASTIFY", fallbackTitle: "SASTIFY", fallbackBody: "You have a new notification." },
  };
  const config = configs[type] || configs.general;
  const source = type === "new_order" || type === "order_update" || type === "payment" || type === "low_stock" ? shop : actor;
  const title = clean(body.title || (source ? source + " · " + config.brand : config.fallbackTitle + " · " + config.brand), 100);
  let fallback = config.fallbackBody;
  if (type === "friend_request" && actor) fallback = actor + " sent you a friend request.";
  if (type === "friend_accepted" && actor) fallback = actor + " accepted your friend request.";
  if (type === "follow" && actor) fallback = actor + " started following you.";
  if (type === "like" && actor) fallback = actor + " liked your post.";
  if (type === "comment" && actor) fallback = actor + " commented on your post.";
  if (type === "reply" && actor) fallback = actor + " replied to your comment.";
  if (type === "mention" && actor) fallback = actor + " mentioned you.";
  if (type === "new_order" && shop) fallback = "New order received by " + shop + ".";
  if (type === "order_update" && shop) fallback = shop + " updated your order.";
  const preview = privatePreview ? "You have a new message." : (message || fallback);
  return {
    title,
    body: clean(body.body && body.message ? body.body : preview, 240),
    url: target,
    icon: "/app-icon.svg",
    badge: "/app-icon.svg",
    tag: clean(body.tag || (type + "-" + (source || "sastify")), 100),
    renotify: Boolean(body.renotify),
    timestamp: Date.now(),
  };
}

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

    // Keep this endpoint owner/admin-only until event-triggered delivery is moved
    // behind trusted database/webhook code. Never allow a client to push to others.
    const adminClient = createClient(url, service);
    const { data: profile } = await adminClient.from("profiles").select("role").eq("id", user.id).maybeSingle();
    if (profile?.role !== "admin") return new Response(JSON.stringify({ error: "Admin access required" }), { status: 403, headers });

    const body = await req.json();
    const recipientId = clean(body.user_id, 80);
    if (!recipientId) return new Response(JSON.stringify({ error: "user_id is required" }), { status: 400, headers });

    const payload = buildNotification(body);
    const { data: subscriptions, error } = await adminClient.from("push_subscriptions").select("id,endpoint,p256dh,auth").eq("user_id", recipientId);
    if (error) throw error;
    webpush.setVapidDetails("mailto:support@sastify.pages.dev", pub, priv);
    const encoded = JSON.stringify(payload);
    const results = await Promise.all((subscriptions || []).map(async (sub) => {
      try {
        await webpush.sendNotification({ endpoint: sub.endpoint, keys: { p256dh: sub.p256dh, auth: sub.auth } }, encoded);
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
