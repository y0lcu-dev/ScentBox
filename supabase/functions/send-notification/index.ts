// Supabase Edge Function — send FCM push when a new row is inserted
// into the `notifications` table.
//
// Wire-up: in Supabase dashboard → Database → Webhooks, create a webhook on
// `INSERT` to `public.notifications` that POSTs the payload to this function.
//
// Required secrets (Supabase → Project Settings → Edge Functions → Secrets):
//   FCM_PROJECT_ID         — Firebase project ID (e.g. "scentbox-prod")
//   FCM_SERVICE_ACCOUNT_JSON — full service account JSON, single line
//   SUPABASE_URL           — auto-provided
//   SUPABASE_SERVICE_ROLE_KEY — auto-provided
//
// Deploy:
//   supabase functions deploy send-notification --no-verify-jwt

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface NotificationRow {
  id: string;
  recipient_id: string;
  actor_id: string;
  type: "follow" | "like_review" | "review_on_log" | "list_like";
  review_id: string | null;
  list_id: string | null;
  perfume_id: string | null;
}

interface WebhookPayload {
  type: "INSERT" | "UPDATE" | "DELETE";
  table: string;
  record: NotificationRow;
}

// ── OAuth2 token cache ───────────────────────────────────────────────────────
let cachedToken: { token: string; expiresAt: number } | null = null;

async function getAccessToken(serviceAccount: any): Promise<string> {
  if (cachedToken && cachedToken.expiresAt > Date.now() + 60_000) {
    return cachedToken.token;
  }

  const now = Math.floor(Date.now() / 1000);
  const header = { alg: "RS256", typ: "JWT" };
  const claim = {
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  };

  const encoder = new TextEncoder();
  const b64 = (b: ArrayBuffer | Uint8Array) =>
    btoa(String.fromCharCode(...new Uint8Array(b)))
      .replace(/=+$/, "")
      .replace(/\+/g, "-")
      .replace(/\//g, "_");

  const headerB64 = b64(encoder.encode(JSON.stringify(header)));
  const claimB64 = b64(encoder.encode(JSON.stringify(claim)));
  const signingInput = `${headerB64}.${claimB64}`;

  const pem = serviceAccount.private_key
    .replace(/-----BEGIN PRIVATE KEY-----/, "")
    .replace(/-----END PRIVATE KEY-----/, "")
    .replace(/\s/g, "");
  const keyBytes = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));

  const key = await crypto.subtle.importKey(
    "pkcs8",
    keyBytes,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    encoder.encode(signingInput),
  );
  const jwt = `${signingInput}.${b64(signature)}`;

  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  const body = await r.json();
  if (!r.ok) throw new Error(`token: ${JSON.stringify(body)}`);

  cachedToken = {
    token: body.access_token,
    expiresAt: Date.now() + body.expires_in * 1000,
  };
  return cachedToken.token;
}

// ── Build human-readable notification text ───────────────────────────────────
function buildMessage(
  type: NotificationRow["type"],
  actorName: string,
): { title: string; body: string } {
  switch (type) {
    case "follow":
      return { title: "Yeni takipçi", body: `${actorName} seni takip etmeye başladı` };
    case "like_review":
      return { title: "Yorumun beğenildi", body: `${actorName} yorumunu beğendi` };
    case "review_on_log":
      return {
        title: "Yeni yorum",
        body: `${actorName} logladığın bir parfüm hakkında yorum yazdı`,
      };
    case "list_like":
      return { title: "Listen beğenildi", body: `${actorName} listeni beğendi` };
  }
}

// ── Main handler ─────────────────────────────────────────────────────────────
Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response("method not allowed", { status: 405 });
  }

  const payload: WebhookPayload = await req.json();
  if (payload.type !== "INSERT" || payload.table !== "notifications") {
    return new Response("ignored", { status: 200 });
  }

  const row = payload.record;
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  // Fetch actor display name + recipient FCM tokens in parallel
  const [actorResp, devicesResp] = await Promise.all([
    supabase
      .from("profiles")
      .select("display_name, username")
      .eq("id", row.actor_id)
      .maybeSingle(),
    supabase
      .from("user_devices")
      .select("fcm_token, platform")
      .eq("user_id", row.recipient_id),
  ]);

  const actor = actorResp.data;
  const devices = devicesResp.data ?? [];
  if (devices.length === 0) {
    return new Response("no devices", { status: 200 });
  }

  const actorName =
    actor?.display_name?.trim() || actor?.username || "Birisi";
  const { title, body } = buildMessage(row.type, actorName);

  const projectId = Deno.env.get("FCM_PROJECT_ID")!;
  const serviceAccount = JSON.parse(
    Deno.env.get("FCM_SERVICE_ACCOUNT_JSON")!,
  );
  const accessToken = await getAccessToken(serviceAccount);

  const endpoint =
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;

  // Send to each device. Could parallelize; sequential is fine for low volume.
  const results: Array<{ token: string; ok: boolean; error?: string }> = [];
  for (const d of devices) {
    const msg = {
      message: {
        token: d.fcm_token,
        notification: { title, body },
        data: {
          notification_id: row.id,
          type: row.type,
          actor_id: row.actor_id,
          ...(row.perfume_id && { perfume_id: row.perfume_id }),
          ...(row.review_id && { review_id: row.review_id }),
          ...(row.list_id && { list_id: row.list_id }),
        },
      },
    };
    const r = await fetch(endpoint, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(msg),
    });
    if (r.ok) {
      results.push({ token: d.fcm_token, ok: true });
    } else {
      const err = await r.text();
      results.push({ token: d.fcm_token, ok: false, error: err });
      // 404 / UNREGISTERED → token is dead, clean it up
      if (r.status === 404) {
        await supabase
          .from("user_devices")
          .delete()
          .eq("fcm_token", d.fcm_token);
      }
    }
  }

  return Response.json({ sent: results.length, results });
});
