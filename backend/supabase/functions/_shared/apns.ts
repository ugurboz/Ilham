// APNs (HTTP/2, token kimlik doğrulama). Firebase yok: jetonlar doğrudan Apple'a gider.

export const APNS_TOPIC = "com.ugurboz.ilhamapp";

export interface PushMessage {
  id: string;
  revision: number;
  title: string | null;
  body: string;
}

/** Bildirim gövdesi: görünür uyarı + content-available (uygulama feed'i hemen yeniler, widget'lar güncellenir). */
export function apnsPayload(message: PushMessage): Record<string, unknown> {
  return {
    aps: {
      alert: { title: message.title ?? "İlham", body: truncate(message.body, 178) },
      sound: "default",
      "thread-id": "ilham.pinned",
      category: "ilham.pinned",
      "content-available": 1,
    },
    pinnedId: message.id,
    revision: message.revision,
  };
}

export function apnsHeaders(jwt: string, message: PushMessage): Record<string, string> {
  return {
    authorization: `bearer ${jwt}`,
    "apns-topic": APNS_TOPIC,
    "apns-push-type": "alert",
    "apns-priority": "10",
    // Aynı mesajın yeniden gönderimi bildirim merkezinde üst üste binmesin.
    "apns-collapse-id": message.id.slice(0, 64),
    "apns-expiration": String(Math.floor(Date.now() / 1000) + 6 * 3600),
  };
}

export type DeliveryResult = "sent" | "invalidToken" | "retryLater" | "failed";

/** 410 ve geçersiz jeton: cihaz bir daha denenmez. 429/5xx: sonra. */
export function classify(status: number, reason: string | undefined): DeliveryResult {
  if (status === 200) return "sent";
  if (status === 410) return "invalidToken";
  if (status === 400 && (reason === "BadDeviceToken" || reason === "DeviceTokenNotForTopic")) return "invalidToken";
  if (status === 429 || status >= 500) return "retryLater";
  return "failed";
}

export function isValidDeviceToken(token: unknown): token is string {
  return typeof token === "string" && /^[0-9a-f]{64,200}$/.test(token);
}

function truncate(text: string, max: number): string {
  return text.length <= max ? text : `${text.slice(0, max - 1).trimEnd()}…`;
}

/** ES256 imzalı sağlayıcı jetonu (Apple 20–60 dk yeniden kullanılmasını ister; her çağrıda bir kez üretilir). */
export async function providerToken(p8: string, keyId: string, teamId: string, now = new Date()): Promise<string> {
  const pem = p8.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const header = base64url(JSON.stringify({ alg: "ES256", kid: keyId }));
  const claims = base64url(JSON.stringify({ iss: teamId, iat: Math.floor(now.getTime() / 1000) }));
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(`${header}.${claims}`));
  return `${header}.${claims}.${base64url(new Uint8Array(signature))}`;
}

function base64url(input: string | Uint8Array): string {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : input;
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}
