// Uygulamanın APNs jetonunu kaydeder. Kullanıcı kimliği ve konum yok; yalnızca jeton, ortam ve sürüm.
// İstek: POST { token, environment: "sandbox" | "production", appVersion?, enabled? }  (enabled=false → kaydı siler)
import { isValidDeviceToken } from "../_shared/apns.ts";
import { database, json } from "../_shared/runtime.ts";

Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "yalnızca POST" }, 405);
  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return json({ error: "geçersiz JSON" }, 400);
  }
  const token = typeof body.token === "string" ? body.token.toLowerCase() : body.token;
  const environment = body.environment;
  const appVersion = typeof body.appVersion === "string" ? body.appVersion.slice(0, 20) : null;
  if (!isValidDeviceToken(token) || (environment !== "sandbox" && environment !== "production")) {
    return json({ error: "geçersiz jeton ya da ortam" }, 400);
  }
  const sql = database();
  try {
    if (body.enabled === false) {
      // Kullanıcı "Duyurular" bildirimini kapattı: jeton tamamen silinir.
      await sql`delete from public.push_devices where token = ${token}`;
      return json({ registered: false });
    }
    await sql`
      insert into public.push_devices (token, environment, app_version)
      values (${token}, ${environment}, ${appVersion})
      on conflict (token) do update
        set environment = excluded.environment, app_version = excluded.app_version,
            last_seen_at = now(), invalid_at = null`;
    return json({ registered: true });
  } catch (error) {
    console.error("register-device", error);
    return json({ error: "kaydedilemedi" }, 500);
  } finally {
    await sql.end();
  }
});
