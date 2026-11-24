// Yerel Supabase'e karşı uçtan uca: giriş → TOTP → mesaj → dört göz onayı → denetim kaydı.
// Yalnızca ILHAM_SUPABASE_URL tanımlıyken çalışır (backend/ içinde `supabase start`).
import { createHmac } from "node:crypto";
import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import { beforeAll, describe, expect, it } from "vitest";
import { createApi } from "./api";
import { emptyDraft } from "./Composer";

const url = process.env.ILHAM_SUPABASE_URL;
const anon = process.env.ILHAM_SUPABASE_ANON_KEY ?? "";
const service = process.env.ILHAM_SUPABASE_SERVICE_KEY ?? "";

function totp(secret: string, at = Date.now()): string {
  const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
  let bits = "";
  for (const char of secret.replace(/=+$/, "").toUpperCase()) bits += alphabet.indexOf(char).toString(2).padStart(5, "0");
  const key = Buffer.from(bits.match(/.{8}/g)?.map((b) => parseInt(b, 2)) ?? []);
  const counter = Buffer.alloc(8);
  counter.writeBigUInt64BE(BigInt(Math.floor(at / 30_000)));
  const hmac = createHmac("sha1", key).update(counter).digest();
  const offset = (hmac[hmac.length - 1] ?? 0) & 0xf;
  const code = (hmac.readUInt32BE(offset) & 0x7fffffff) % 1_000_000;
  return code.toString().padStart(6, "0");
}

async function signInWithMfa(email: string): Promise<SupabaseClient> {
  const client = createClient(url as string, anon, { auth: { persistSession: false } });
  const { error } = await client.auth.signInWithPassword({ email, password: "test-password-123" });
  if (error) throw error;
  const { data, error: enrollError } = await client.auth.mfa.enroll({ factorType: "totp", friendlyName: `t-${Date.now()}` });
  if (enrollError || data.type !== "totp") throw enrollError ?? new Error("totp yok");
  const { error: verifyError } = await client.auth.mfa.challengeAndVerify({ factorId: data.id, code: totp(data.totp.secret) });
  if (verifyError) throw verifyError;
  return client;
}

describe.skipIf(!url)("panel ↔ Supabase (yerel)", () => {
  const stamp = Date.now();
  const emails = { a: `a${stamp}@test.invalid`, b: `b${stamp}@test.invalid` };

  beforeAll(async () => {
    const admin = createClient(url as string, service, { auth: { persistSession: false } });
    for (const [key, email] of Object.entries(emails)) {
      const { data, error } = await admin.auth.admin.createUser({ email, password: "test-password-123", email_confirm: true });
      if (error) throw error;
      const insert = await admin.from("admins").insert({ user_id: data.user.id, display_name: key.toUpperCase() });
      if (insert.error) throw insert.error;
    }
  });

  it("MFA olmadan hiçbir şey görünmez", async () => {
    const client = createClient(url as string, anon, { auth: { persistSession: false } });
    await client.auth.signInWithPassword({ email: emails.a, password: "test-password-123" });
    const { data } = await client.from("messages").select("id");
    expect(data).toEqual([]);
  });

  it("dört göz akışı", async () => {
    const a = createApi(await signInWithMfa(emails.a));
    const b = createApi(await signInWithMfa(emails.b));
    const draft = { ...emptyDraft(), title: "Başımız sağ olsun", body: "Taziye metni" };
    const created = await a.create(draft, true);
    expect(created.status).toBe("pending_approval");
    await expect(a.setStatus(created.id, "approved")).rejects.toThrow(/Dört göz/);
    const approved = await b.setStatus(created.id, "approved");
    expect(approved.status).toBe("approved");
    const events = await a.events(created.id);
    expect(events.map((e) => e.action)).toEqual(["created", "approved"]);
    expect((await b.messages()).some((m) => m.id === created.id)).toBe(true);
  });
});
