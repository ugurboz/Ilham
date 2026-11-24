import { describe, expect, it } from "vitest";
import { normalize, search, type LibraryItem } from "./library";
import { formatIstanbul, fromIstanbulInput, isQuietHour, presetWindow, toIstanbulInput } from "./time";
import type { MessageDraft } from "./types";
import { requiresApproval, validate } from "./validation";

describe("İstanbul saati", () => {
  it("giriş değeri UTC'ye çevrilir ve geri döner", () => {
    const date = fromIstanbulInput("2026-12-01T14:30");
    expect(date.toISOString()).toBe("2026-12-01T11:30:00.000Z");
    expect(toIstanbulInput(date)).toBe("2026-12-01T14:30");
  });

  it("gece yarısını geçen dönüşüm", () => {
    expect(toIstanbulInput(new Date("2026-12-31T22:30:00Z"))).toBe("2027-01-01T01:30");
  });

  it("bozuk giriş reddedilir", () => {
    expect(() => fromIstanbulInput("2026-12-01 14:30")).toThrow();
  });

  it("sessiz saat 23:00–07:00 İstanbul", () => {
    expect(isQuietHour(fromIstanbulInput("2026-12-01T23:00"))).toBe(true);
    expect(isQuietHour(fromIstanbulInput("2026-12-02T06:59"))).toBe(true);
    expect(isQuietHour(fromIstanbulInput("2026-12-02T07:00"))).toBe(false);
  });

  it("okunur biçim Türkçe", () => {
    expect(formatIstanbul(fromIstanbulInput("2026-12-04T13:05"))).toContain("Aralık");
  });
});

describe("ön ayarlar", () => {
  const now = fromIstanbulInput("2026-12-01T10:00"); // salı

  it("bugün gün boyu: şimdiden gece yarısına", () => {
    const w = presetWindow("todayAllDay", now);
    expect(w.startsAt).toEqual(now);
    expect(toIstanbulInput(w.endsAt)).toBe("2026-12-02T00:00");
  });

  it("cuma: önümüzdeki cuma günü boyu", () => {
    const w = presetWindow("friday", now);
    expect(toIstanbulInput(w.startsAt)).toBe("2026-12-04T00:00");
    expect(toIstanbulInput(w.endsAt)).toBe("2026-12-05T00:00");
  });

  it("cuma günü seçilirse bugünden başlar", () => {
    const friday = fromIstanbulInput("2026-12-04T09:00");
    const w = presetWindow("friday", friday);
    expect(w.startsAt).toEqual(friday);
    expect(toIstanbulInput(w.endsAt)).toBe("2026-12-05T00:00");
  });
});

function draft(overrides: Partial<MessageDraft> = {}): MessageDraft {
  return {
    kind: "message", title: null, body: "Metin", arabic: null, reference: null, attribution: null, content_ref: null,
    starts_at: "2026-12-01T09:00:00Z", ends_at: "2026-12-02T09:00:00Z", priority: 0, show_app: true,
    widget_mode: "none", widget_until: null, show_watch: false, push: false, push_at: null, urgent: false, ...overrides,
  };
}

describe("doğrulama", () => {
  it("geçerli taslak", () => expect(validate(draft())).toEqual([]));

  it("boş ve uzun metin, ters aralık, görünmeyen mesaj", () => {
    expect(validate(draft({ body: "  " }))).toContain("Metin boş olamaz.");
    expect(validate(draft({ body: "x".repeat(601) }))).toContain("Metin en fazla 600 karakter.");
    expect(validate(draft({ ends_at: "2026-12-01T08:00:00Z" }))).toContain("Bitiş, başlangıçtan sonra olmalı.");
    expect(validate(draft({ show_app: false }))).toContain(
      "En az bir yerde gösterilmeli (uygulama, widget, saat ya da bildirim).");
  });

  it("widget 'until' modu kalkış saati ister", () => {
    expect(validate(draft({ widget_mode: "until" }))).toContain("Widget'tan kalkış saati başlangıçtan sonra olmalı.");
    expect(validate(draft({ widget_mode: "until", widget_until: "2026-12-01T18:00:00Z" }))).toEqual([]);
  });

  it("bildirim: aralık içinde, sessiz saatte değil (acil hariç)", () => {
    expect(validate(draft({ push: true }))).toContain("Bildirim saati seçilmeli.");
    const night = "2026-12-01T21:00:00Z"; // İstanbul 00:00
    expect(validate(draft({ push: true, push_at: night }))).toContain(
      "23:00–07:00 arası bildirim gönderilmez (acil değilse).");
    expect(validate(draft({ push: true, push_at: night, urgent: true }))).toEqual([]);
    expect(validate(draft({ push: true, push_at: "2026-12-03T09:00:00Z" }))).toContain(
      "Bildirim saati yayın aralığında olmalı.");
  });

  it("onay kuralı veritabanıyla aynı", () => {
    expect(requiresApproval({ kind: "message", push: false, content_ref: "v-1" })).toBe(true);
    expect(requiresApproval({ kind: "verse", push: true, content_ref: "v-1" })).toBe(true);
    expect(requiresApproval({ kind: "verse", push: false, content_ref: null })).toBe(true);
    expect(requiresApproval({ kind: "verse", push: false, content_ref: "v-1" })).toBe(false);
  });
});

describe("kütüphane araması", () => {
  const items: LibraryItem[] = [
    { id: "v-2-155", kind: "verse", arabic: "…", turkish: "Andolsun sizi biraz korku ve açlıkla deneriz.",
      reference: "Bakara 2:155", attribution: "Diyanet" },
    { id: "h-1", kind: "hadith", arabic: null, turkish: "Şehitler beş kısımdır…", reference: "Buhârî, Cihâd 30",
      attribution: "Sofuoğlu" },
  ];

  it("Türkçe harf ve şapka duyarsız", () => {
    expect(normalize("ŞEHİTLER Buhârî")).toBe("sehitler buhari");
    expect(search(items, "sehit buhari").map((i) => i.id)).toEqual(["h-1"]);
    expect(search(items, "bakara 155").map((i) => i.id)).toEqual(["v-2-155"]);
    expect(search(items, "  ")).toEqual([]);
  });

  it("gerçek kütüphane yüklenir", async () => {
    const { loadLibrary } = await import("./library");
    const all = await loadLibrary();
    expect(all.length).toBeGreaterThan(800);
    expect(all.every((i) => i.id && i.turkish && i.reference)).toBe(true);
  });
});
