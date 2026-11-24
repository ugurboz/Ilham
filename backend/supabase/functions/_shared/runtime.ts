// Fonksiyonların ortak çalışma ortamı: veritabanı bağlantısı ve zamanlayıcı (pg_cron) kimlik doğrulaması.
import postgres from "npm:postgres@3.4.5";

export function requireEnv(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`Eksik ortam değişkeni: ${name}`);
  return value;
}

/** Edge Function ortamında SUPABASE_DB_URL hazır gelir; havuz (pooler) bağlantısı kısa ömürlü kullanılır. */
export function database() {
  return postgres(requireEnv("SUPABASE_DB_URL"), { max: 2, prepare: false, idle_timeout: 5 });
}

/** Yalnızca zamanlayıcı ve paneldeki "şimdi yayınla" çağırabilir (paylaşılan gizli anahtar, sabit zamanlı karşılaştırma). */
export function isAuthorizedCron(request: Request): boolean {
  const expected = Deno.env.get("CRON_SECRET") ?? "";
  const given = request.headers.get("x-cron-secret") ?? "";
  if (expected.length < 32 || given.length !== expected.length) return false;
  let diff = 0;
  for (let i = 0; i < expected.length; i++) diff |= expected.charCodeAt(i) ^ given.charCodeAt(i);
  return diff === 0;
}

export function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}
