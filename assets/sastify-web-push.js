/* SASTIFY Web Push subscription manager.
 * The public VAPID key is safe to publish. Never put the private key here.
 */
(() => {
  const SUPABASE_URL = 'https://eepluqdmtvsvhqxcvtll.supabase.co';
  const SUPABASE_ANON_KEY = String.fromCharCode(115,98,95,112,117,98,108,105,115,104,97,98,108,101,95,73,121,78,84,55,111,88,56,102,106,68,48,101,106,109,88,115,87,78,57,121,65,95,48,57,104,66,70,107,98,77);
  const VAPID_PUBLIC_KEY = 'BI7fijQK0WuI2JLXgebUD7gCLxVMWW_q1jGGyyDXljlGl8WwhKgb_dfV528oUL9Xe-rwkiN07jT67Nt8blPTiPQ';

  function decodeKey(value) {
    const pad = '='.repeat((4 - value.length % 4) % 4);
    const raw = atob((value + pad).replace(/-/g, '+').replace(/_/g, '/'));
    return Uint8Array.from(raw, c => c.charCodeAt(0));
  }
  async function auth() {
    const session = await window.SASTIFY_AUTH?.getSession();
    if (!session?.access_token || !session?.user?.id) throw new Error('Please log in again.');
    return session;
  }
  async function request(path, options, token) {
    const response = await fetch(SUPABASE_URL + '/rest/v1/' + path, {
      ...options,
      headers: {
        apikey: SUPABASE_ANON_KEY,
        Authorization: 'Bearer ' + token,
        'Content-Type': 'application/json',
        ...(options?.headers || {})
      }
    });
    if (!response.ok) {
      const body = await response.text();
      throw new Error(body || 'Could not save notification settings.');
    }
    return response;
  }
  async function enable() {
    if (!('serviceWorker' in navigator) || !('PushManager' in window)) {
      throw new Error('This browser does not support web push. Try Chrome on Android.');
    }
    if (!window.isSecureContext) throw new Error('Notifications require a secure HTTPS connection.');
    const session = await auth();
    const permission = await Notification.requestPermission();
    if (permission !== 'granted') throw new Error('Notification permission was not granted.');
    const registration = await navigator.serviceWorker.ready;
    let subscription = await registration.pushManager.getSubscription();
    if (!subscription) {
      subscription = await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: decodeKey(VAPID_PUBLIC_KEY)
      });
    }
    const json = subscription.toJSON();
    if (!json.endpoint || !json.keys?.p256dh || !json.keys?.auth) {
      throw new Error('The browser returned an incomplete push subscription.');
    }
    await request('push_subscriptions?on_conflict=endpoint', {
      method: 'POST',
      headers: {'Prefer':'resolution=merge-duplicates,return=minimal'},
      body: JSON.stringify({
        user_id: session.user.id,
        endpoint: json.endpoint,
        p256dh: json.keys.p256dh,
        auth: json.keys.auth,
        user_agent: navigator.userAgent
      })
    }, session.access_token);
    return 'Notifications are enabled on this device.';
  }
  async function disable() {
    const session = await auth();
    const registration = await navigator.serviceWorker.ready;
    const subscription = await registration.pushManager.getSubscription();
    if (subscription) {
      const endpoint = subscription.endpoint;
      await request('push_subscriptions?endpoint=eq.' + encodeURIComponent(endpoint), {
        method: 'DELETE',
        headers: {'Prefer':'return=minimal'}
      }, session.access_token);
      await subscription.unsubscribe();
    }
    return 'Notifications are turned off on this device.';
  }
  async function status() {
    const registration = await navigator.serviceWorker.ready;
    const subscription = await registration.pushManager.getSubscription();
    return Boolean(subscription);
  }
  window.SASTIFY_PUSH = { enable, disable, status };
})();