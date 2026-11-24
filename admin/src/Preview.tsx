import type { MessageDraft } from "./types";

const kindLabel = { verse: "Günün Ayeti", hadith: "Günün Hadisi", message: "Günün Mesajı" } as const;

/** Uygulamadaki görünüşlerin yaklaşık önizlemesi: Bugün kartı, widget ve bildirim. */
export function Preview({ draft }: { draft: MessageDraft }) {
  const label = draft.title?.trim() || kindLabel[draft.kind];
  return (
    <div className="previews">
      {draft.show_app && (
        <figure>
          <figcaption>Bugün ekranı</figcaption>
          <div className="phone-card">
            <div className="overline">📌 {label}</div>
            {draft.arabic && <p className="arabic" dir="rtl">{draft.arabic}</p>}
            <p className="serif">{draft.body || "…"}</p>
            {draft.reference && <p className="ref">{draft.reference}</p>}
          </div>
        </figure>
      )}
      {draft.widget_mode !== "none" && (
        <figure>
          <figcaption>Widget (orta)</figcaption>
          <div className="widget">
            <div className="overline small">📌 {label}</div>
            <p className="serif clamp">{draft.body || "…"}</p>
            <p className="ref small">{draft.reference}</p>
          </div>
        </figure>
      )}
      {draft.push && (
        <figure>
          <figcaption>Bildirim</figcaption>
          <div className="banner">
            <strong>{draft.title?.trim() || "İlham"}</strong>
            <p className="clamp2">{draft.body}</p>
          </div>
        </figure>
      )}
    </div>
  );
}
