import { assertEquals, assertMatch, assertNotEquals } from "jsr:@std/assert@1.0.8";
import { contentHash, type FeedRow, isoSeconds, renderFeed } from "./feed.ts";

const now = new Date("2026-12-01T09:00:00.000Z");
const hours = (h: number) => new Date(now.getTime() + h * 3_600_000);

function row(id: string, overrides: Partial<FeedRow> = {}): FeedRow {
  return {
    id, revision: 1, kind: "message", title: null, body: "Metin", arabic: null, reference: null, attribution: null,
    starts_at: hours(0), ends_at: hours(24), priority: 0, show_app: true, widget_mode: "none", widget_until: null,
    show_watch: false, push: false, ...overrides,
  };
}

Deno.test("belge sözleşmeye uyar (alan adları, saniye hassasiyetli UTC)", () => {
  const doc = renderFeed([row("a", { widget_mode: "until", widget_until: hours(6), show_watch: true })], now);
  assertEquals(doc.schemaVersion, 1);
  assertEquals(doc.generatedAt, "2026-12-01T09:00:00Z");
  assertEquals(doc.items[0], {
    id: "a", revision: 1, kind: "message", title: null, body: "Metin", arabic: null, reference: null,
    attribution: null, startsAt: "2026-12-01T09:00:00Z", endsAt: "2026-12-02T09:00:00Z", priority: 0,
    surfaces: { app: true, widget: "until", widgetUntil: "2026-12-01T15:00:00Z", watch: true, push: false },
  });
});

Deno.test("biten mesaj atılır, sıralı ve en fazla 10", () => {
  const rows = [row("old", { starts_at: hours(-48), ends_at: hours(-1) })];
  for (let i = 0; i < 12; i++) rows.push(row(`m${String(i).padStart(2, "0")}`, { starts_at: hours(12 - i) }));
  const doc = renderFeed(rows, now);
  assertEquals(doc.items.length, 10);
  assertEquals(doc.items.some((item) => item.id === "old"), false);
  assertEquals(doc.items[0].id, "m11"); // en erken başlayan
});

Deno.test("Swift .iso8601 kesirli saniye okumaz", () => {
  assertMatch(isoSeconds(new Date("2026-12-01T09:00:00.123Z")), /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/);
});

Deno.test("içerik özeti yalnızca içerikle değişir", async () => {
  const a = renderFeed([row("a")], now);
  const later = renderFeed([row("a")], hours(1));
  assertEquals(await contentHash(a), await contentHash(later));
  assertNotEquals(await contentHash(a), await contentHash(renderFeed([row("a", { revision: 2 })], now)));
});
