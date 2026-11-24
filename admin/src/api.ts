// Veri katmanı: yalnızca Supabase çağrıları; arayüz bileşenleri doğrudan sorgu yazmaz.
// Yetki ve kurallar veritabanında (RLS + messages_guard); buradaki hata mesajları kullanıcıya iletilir.
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Admin, Message, MessageDraft, MessageEvent, MessageStatus, PushJob } from "./types";

export class ApiError extends Error {}

function unwrap<T>(result: { data: T | null; error: { message: string } | null }): T {
  if (result.error) throw new ApiError(result.error.message);
  if (result.data === null) throw new ApiError("Boş yanıt");
  return result.data;
}

export function createApi(client: SupabaseClient) {
  return {
    async admins(): Promise<Admin[]> {
      return unwrap(await client.from("admins").select("user_id, display_name"));
    },

    async messages(): Promise<Message[]> {
      return unwrap(await client.from("messages").select("*").order("starts_at", { ascending: false }).limit(100));
    },

    async events(messageId: string): Promise<MessageEvent[]> {
      return unwrap(await client.from("message_events").select("id, message_id, actor, action, revision, at")
        .eq("message_id", messageId).order("id", { ascending: true }));
    },

    async pushJob(messageId: string): Promise<PushJob | null> {
      const result = await client.from("push_jobs").select("message_id, state, scheduled_at, sent, failed")
        .eq("message_id", messageId).maybeSingle();
      if (result.error) throw new ApiError(result.error.message);
      return result.data;
    },

    async create(draft: MessageDraft, submit: boolean): Promise<Message> {
      const status: MessageStatus = submit ? "pending_approval" : "draft";
      return unwrap(await client.from("messages").insert({ ...draft, status }).select("*").single());
    },

    async update(id: string, draft: MessageDraft): Promise<Message> {
      return unwrap(await client.from("messages").update(draft).eq("id", id).select("*").single());
    },

    async setStatus(id: string, status: MessageStatus): Promise<Message> {
      return unwrap(await client.from("messages").update({ status }).eq("id", id).select("*").single());
    },
  };
}

export type Api = ReturnType<typeof createApi>;

/** Veritabanının Türkçe hata metinlerini (RAISE) olduğu gibi, Postgres önekleri olmadan göster. */
export function readableError(error: unknown): string {
  const message = error instanceof Error ? error.message : String(error);
  if (/row-level security|permission denied/i.test(message)) return "Bu işlem için yetkiniz yok (MFA ile girildi mi?).";
  return message;
}
