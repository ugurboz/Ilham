// Feed belgesi üretimi. Sözleşme: docs/pinned-feed.md (uygulama tarafı: ContentKit/PinnedFeed.swift).

export const FEED_SCHEMA_VERSION = 1;
export const FEED_MAX_ITEMS = 10;

export type MessageKind = "verse" | "hadith" | "message";
export type WidgetMode = "none" | "window" | "until";

/** private.feed_items satırı. */
export interface FeedRow {
  id: string;
  revision: number;
  kind: MessageKind;
  title: string | null;
  body: string;
  arabic: string | null;
  reference: string | null;
  attribution: string | null;
  starts_at: Date;
  ends_at: Date;
  priority: number;
  show_app: boolean;
  widget_mode: WidgetMode;
  widget_until: Date | null;
  show_watch: boolean;
  push: boolean;
}

export interface FeedItem {
  id: string;
  revision: number;
  kind: MessageKind;
  title: string | null;
  body: string;
  arabic: string | null;
  reference: string | null;
  attribution: string | null;
  startsAt: string;
  endsAt: string;
  priority: number;
  surfaces: { app: boolean; widget: WidgetMode; widgetUntil: string | null; watch: boolean; push: boolean };
}

export interface FeedDocument {
  schemaVersion: number;
  generatedAt: string;
  items: FeedItem[];
}

/** Saniye hassasiyetinde UTC ISO 8601 ("2026-12-01T09:00:00Z"): Swift .iso8601 kesirli saniyeyi okumaz. */
export function isoSeconds(date: Date): string {
  return date.toISOString().replace(/\.\d{3}Z$/, "Z");
}

export function renderFeed(rows: FeedRow[], now: Date): FeedDocument {
  const items = rows
    .filter((row) => row.ends_at.getTime() > now.getTime())
    .sort((a, b) => a.starts_at.getTime() - b.starts_at.getTime() || a.id.localeCompare(b.id))
    .slice(0, FEED_MAX_ITEMS)
    .map((row): FeedItem => ({
      id: row.id,
      revision: row.revision,
      kind: row.kind,
      title: row.title,
      body: row.body,
      arabic: row.arabic,
      reference: row.reference,
      attribution: row.attribution,
      startsAt: isoSeconds(row.starts_at),
      endsAt: isoSeconds(row.ends_at),
      priority: row.priority,
      surfaces: {
        app: row.show_app,
        widget: row.widget_mode,
        widgetUntil: row.widget_until ? isoSeconds(row.widget_until) : null,
        watch: row.show_watch,
        push: row.push,
      },
    }));
  return { schemaVersion: FEED_SCHEMA_VERSION, generatedAt: isoSeconds(now), items };
}

/** İçerik değişmediyse dosyayı yeniden yüklememek için: generatedAt hariç SHA-256. */
export async function contentHash(doc: FeedDocument): Promise<string> {
  const bytes = new TextEncoder().encode(JSON.stringify(doc.items));
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}
