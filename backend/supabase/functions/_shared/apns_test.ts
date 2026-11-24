import { assert, assertEquals } from "jsr:@std/assert@1.0.8";
import { apnsHeaders, apnsPayload, classify, isValidDeviceToken, providerToken } from "./apns.ts";

const message = { id: "6f1c0000-0000-0000-0000-000000000001", revision: 2, title: null, body: "x".repeat(300) };

Deno.test("gövde: başlık varsayılanı, kısaltma, sessiz yenileme bayrağı", () => {
  const payload = apnsPayload(message) as { aps: { alert: { title: string; body: string }; "content-available": number } };
  assertEquals(payload.aps.alert.title, "İlham");
  assertEquals(payload.aps.alert.body.length, 178);
  assert(payload.aps.alert.body.endsWith("…"));
  assertEquals(payload.aps["content-available"], 1);
});

Deno.test("başlıklar: konu, öncelik, üst üste binmeyi önleyen collapse-id", () => {
  const headers = apnsHeaders("jwt", message);
  assertEquals(headers["apns-topic"], "com.ugurboz.ilhamapp");
  assertEquals(headers["apns-push-type"], "alert");
  assertEquals(headers["apns-collapse-id"], message.id);
});

Deno.test("yanıt sınıflandırma", () => {
  assertEquals(classify(200, undefined), "sent");
  assertEquals(classify(410, "Unregistered"), "invalidToken");
  assertEquals(classify(400, "BadDeviceToken"), "invalidToken");
  assertEquals(classify(400, "PayloadTooLarge"), "failed");
  assertEquals(classify(429, "TooManyRequests"), "retryLater");
  assertEquals(classify(503, undefined), "retryLater");
});

Deno.test("jeton biçimi", () => {
  assert(isValidDeviceToken("a".repeat(64)));
  assert(!isValidDeviceToken("A".repeat(64)));
  assert(!isValidDeviceToken("a".repeat(63)));
  assert(!isValidDeviceToken("'; drop table x; --" + "a".repeat(60)));
  assert(!isValidDeviceToken(42));
});

Deno.test("sağlayıcı jetonu: ES256, doğrulanabilir imza", async () => {
  const pair = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, ["sign", "verify"]);
  const pkcs8 = new Uint8Array(await crypto.subtle.exportKey("pkcs8", pair.privateKey));
  const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(String.fromCharCode(...pkcs8))}\n-----END PRIVATE KEY-----`;
  const jwt = await providerToken(pem, "KEY123", "JZDSNA36C9", new Date("2026-12-01T09:00:00Z"));
  const [header, claims, signature] = jwt.split(".");
  const decode = (part: string) => JSON.parse(atob(part.replace(/-/g, "+").replace(/_/g, "/")));
  assertEquals(decode(header), { alg: "ES256", kid: "KEY123" });
  assertEquals(decode(claims), { iss: "JZDSNA36C9", iat: 1_796_115_600 });
  const sig = Uint8Array.from(atob(signature.replace(/-/g, "+").replace(/_/g, "/") + "=="), (c) => c.charCodeAt(0));
  const valid = await crypto.subtle.verify({ name: "ECDSA", hash: "SHA-256" }, pair.publicKey, sig,
    new TextEncoder().encode(`${header}.${claims}`));
  assert(valid);
});
