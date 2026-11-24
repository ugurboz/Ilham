// Panel tarafı denetim: kullanıcıya kaydetmeden önce açık Türkçe hata göstermek için. Asıl kural veritabanında
// (CHECK kısıtları + messages_guard); buradaki sınırlar onlarla ve uygulamanın PinnedFeed doğrulamasıyla aynıdır.
import { isQuietHour } from "./time";
import type { MessageDraft } from "./types";

export const LIMITS = { title: 80, body: 600, arabic: 1000, reference: 120, attribution: 120 } as const;

export function validate(draft: MessageDraft): string[] {
  const errors: string[] = [];
  const length = (value: string | null) => value?.length ?? 0;
  if (draft.body.trim().length === 0) errors.push("Metin boş olamaz.");
  if (draft.body.length > LIMITS.body) errors.push(`Metin en fazla ${LIMITS.body} karakter.`);
  if (length(draft.title) > LIMITS.title) errors.push(`Başlık en fazla ${LIMITS.title} karakter.`);
  if (length(draft.arabic) > LIMITS.arabic) errors.push(`Arapça metin en fazla ${LIMITS.arabic} karakter.`);
  if (length(draft.reference) > LIMITS.reference) errors.push(`Kaynak en fazla ${LIMITS.reference} karakter.`);
  if (length(draft.attribution) > LIMITS.attribution) errors.push(`Atıf en fazla ${LIMITS.attribution} karakter.`);

  const start = new Date(draft.starts_at).getTime();
  const end = new Date(draft.ends_at).getTime();
  if (!(end > start)) errors.push("Bitiş, başlangıçtan sonra olmalı.");
  if (end - start > 31 * 86_400_000) errors.push("Yayın en fazla 31 gün sürebilir.");
  if (draft.widget_mode === "until") {
    if (!draft.widget_until || new Date(draft.widget_until).getTime() <= start) {
      errors.push("Widget'tan kalkış saati başlangıçtan sonra olmalı.");
    }
  }
  if (!draft.show_app && draft.widget_mode === "none" && !draft.show_watch && !draft.push) {
    errors.push("En az bir yerde gösterilmeli (uygulama, widget, saat ya da bildirim).");
  }
  if (draft.push) {
    if (!draft.push_at) {
      errors.push("Bildirim saati seçilmeli.");
    } else {
      const pushAt = new Date(draft.push_at);
      if (pushAt.getTime() < start || pushAt.getTime() >= end) errors.push("Bildirim saati yayın aralığında olmalı.");
      if (isQuietHour(pushAt) && !draft.urgent) errors.push("23:00–07:00 arası bildirim gönderilmez (acil değilse).");
    }
  }
  return errors;
}

/** Bu mesaj ikinci yöneticinin onayını gerektirir mi (veritabanındaki private.requires_approval ile aynı). */
export function requiresApproval(draft: Pick<MessageDraft, "kind" | "push" | "content_ref">): boolean {
  return draft.kind === "message" || draft.push || draft.content_ref === null;
}
