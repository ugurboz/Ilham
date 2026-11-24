// Onaylı mesajlardan feed/v1/pinned.json üretir ve herkese açık Storage kovasına yükler.
// Tetikleme: pg_cron 5 dakikada bir + panelde onay/geri çekme sonrası. İçerik değişmediyse yükleme yapılmaz.
import { createClient } from "npm:@supabase/supabase-js@2.45.4";
import { contentHash, type FeedRow, renderFeed } from "../_shared/feed.ts";
import { database, isAuthorizedCron, json, requireEnv } from "../_shared/runtime.ts";

const BUCKET = "feed";
const PATH = "v1/pinned.json";

Deno.serve(async (request) => {
  if (!isAuthorizedCron(request)) return json({ error: "yetkisiz" }, 401);
  const sql = database();
  try {
    const rows = await sql<FeedRow[]>`select * from private.feed_items`;
    const doc = renderFeed(rows, new Date());
    const hash = await contentHash(doc);
    const [{ last } = { last: null }] = await sql<{ last: string | null }[]>`
      select value as last from private.feed_state where key = 'pinned_hash'`;
    if (last === hash) return json({ published: false, items: doc.items.length });

    const storage = createClient(requireEnv("SUPABASE_URL"), requireEnv("SUPABASE_SERVICE_ROLE_KEY")).storage;
    const { error } = await storage.from(BUCKET).upload(PATH, JSON.stringify(doc), {
      contentType: "application/json",
      cacheControl: "60", // CDN en fazla 1 dk eski kopya verir; uygulama ETag ile koşullu ister
      upsert: true,
    });
    if (error) throw error;
    await sql`insert into private.feed_state (key, value) values ('pinned_hash', ${hash})
              on conflict (key) do update set value = excluded.value, updated_at = now()`;
    return json({ published: true, items: doc.items.length });
  } catch (error) {
    console.error("publish-feed", error);
    return json({ error: String(error) }, 500);
  } finally {
    await sql.end();
  }
});
