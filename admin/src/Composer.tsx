import { useEffect, useMemo, useState } from "react";
import { type LibraryItem, loadLibrary, search } from "./library";
import { Preview } from "./Preview";
import { fromIstanbulInput, type Preset, presetWindow, toIstanbulInput } from "./time";
import type { MessageDraft, WidgetMode } from "./types";
import { LIMITS, requiresApproval, validate } from "./validation";

export function emptyDraft(now = new Date()): MessageDraft {
  const window = presetWindow("todayAllDay", now);
  return {
    kind: "message", title: null, body: "", arabic: null, reference: null, attribution: null, content_ref: null,
    starts_at: window.startsAt.toISOString(), ends_at: window.endsAt.toISOString(), priority: 0, show_app: true,
    widget_mode: "window", widget_until: null, show_watch: true, push: false, push_at: null, urgent: false,
  };
}

interface Props {
  initial: MessageDraft;
  busy: boolean;
  onSave: (draft: MessageDraft, submit: boolean) => void;
}

/** Mesaj oluşturma/düzenleme: kütüphaneden seçim ya da serbest metin, zamanlama, yüzeyler, önizleme. */
export function Composer({ initial, busy, onSave }: Props) {
  const [draft, setDraft] = useState<MessageDraft>(initial);
  const errors = useMemo(() => validate(draft), [draft]);
  const needsApproval = requiresApproval(draft);
  const set = <K extends keyof MessageDraft>(key: K, value: MessageDraft[K]) => setDraft((d) => ({ ...d, [key]: value }));
  const text = (value: string) => (value.trim() === "" ? null : value);

  function applyPreset(preset: Preset) {
    const w = presetWindow(preset, new Date());
    setDraft((d) => ({ ...d, starts_at: w.startsAt.toISOString(), ends_at: w.endsAt.toISOString() }));
  }

  function pick(item: LibraryItem) {
    setDraft((d) => ({
      ...d, kind: item.kind, body: item.turkish.slice(0, LIMITS.body), reference: item.reference,
      attribution: item.attribution, content_ref: item.id,
      arabic: item.kind === "verse" && item.arabic && item.arabic.length <= LIMITS.arabic ? item.arabic : null,
    }));
  }

  return (
    <div className="composer">
      <section className="card">
        <h2>İçerik</h2>
        <LibraryPicker onPick={pick} />
        <div className="row">
          <label>Tür
            <select value={draft.kind} onChange={(e) => set("kind", e.target.value as MessageDraft["kind"])}>
              <option value="message">Mesaj</option><option value="verse">Ayet</option><option value="hadith">Hadis</option>
            </select>
          </label>
          <label className="grow">Başlık <Counter value={draft.title} max={LIMITS.title} />
            <input value={draft.title ?? ""} placeholder="ör. Başımız sağ olsun"
              onChange={(e) => set("title", text(e.target.value))} />
          </label>
        </div>
        <label>Metin <Counter value={draft.body} max={LIMITS.body} />
          <textarea rows={5} value={draft.body} onChange={(e) => { set("body", e.target.value); set("content_ref", null); }} />
        </label>
        <label>Arapça (isteğe bağlı) <Counter value={draft.arabic} max={LIMITS.arabic} />
          <textarea dir="rtl" rows={2} value={draft.arabic ?? ""} onChange={(e) => set("arabic", text(e.target.value))} />
        </label>
        <div className="row">
          <label className="grow">Kaynak
            <input value={draft.reference ?? ""} placeholder="ör. Bakara 2:155-156"
              onChange={(e) => set("reference", text(e.target.value))} />
          </label>
          <label className="grow">Atıf
            <input value={draft.attribution ?? ""} placeholder="ör. Diyanet İşleri Başkanlığı Kur'an Meali"
              onChange={(e) => set("attribution", text(e.target.value))} />
          </label>
        </div>
        {draft.content_ref && <p className="muted small">Kütüphaneden: {draft.content_ref}</p>}
      </section>

      <section className="card">
        <h2>Zaman (İstanbul)</h2>
        <div className="chips">
          <button type="button" onClick={() => applyPreset("todayAllDay")}>Bugün gün boyu</button>
          <button type="button" onClick={() => applyPreset("next24h")}>Şu andan 24 saat</button>
          <button type="button" onClick={() => applyPreset("friday")}>Cuma günü</button>
        </div>
        <div className="row">
          <DateField label="Başlangıç" value={draft.starts_at} onChange={(v) => set("starts_at", v)} />
          <DateField label="Bitiş" value={draft.ends_at} onChange={(v) => set("ends_at", v)} />
        </div>
      </section>

      <section className="card">
        <h2>Nerede görünsün</h2>
        <label className="check"><input type="checkbox" checked={draft.show_app}
          onChange={(e) => set("show_app", e.target.checked)} /> Uygulama (Bugün ekranı)</label>
        <label>Widget
          <select value={draft.widget_mode} onChange={(e) => {
            const mode = e.target.value as WidgetMode;
            setDraft((d) => ({ ...d, widget_mode: mode, widget_until: mode === "until" ? d.widget_until ?? d.ends_at : null }));
          }}>
            <option value="window">Yayın boyunca</option>
            <option value="until">Belirli saate kadar</option>
            <option value="none">Widget'ta gösterme</option>
          </select>
        </label>
        {draft.widget_mode === "until" && draft.widget_until && (
          <DateField label="Widget'tan kalkış" value={draft.widget_until} onChange={(v) => set("widget_until", v)} />
        )}
        <label className="check"><input type="checkbox" checked={draft.show_watch}
          onChange={(e) => set("show_watch", e.target.checked)} /> Apple Watch</label>
        <label className="check"><input type="checkbox" checked={draft.push} onChange={(e) => {
          const on = e.target.checked;
          setDraft((d) => ({ ...d, push: on, push_at: on ? d.push_at ?? d.starts_at : null }));
        }} /> Bildirim gönder (tüm kullanıcılara)</label>
        {draft.push && draft.push_at && (
          <>
            <DateField label="Bildirim saati" value={draft.push_at} onChange={(v) => set("push_at", v)} />
            <label className="check"><input type="checkbox" checked={draft.urgent}
              onChange={(e) => set("urgent", e.target.checked)} /> Acil (sessiz saat ve günlük sınır aşılabilir)</label>
            <p className="warn small">Bildirim geri alınamaz. Diğer yöneticinin onayından sonra gönderilir.</p>
          </>
        )}
      </section>

      <section className="card">
        <h2>Önizleme</h2>
        <Preview draft={draft} />
      </section>

      {errors.length > 0 && <ul className="error">{errors.map((e) => <li key={e}>{e}</li>)}</ul>}
      <div className="actions">
        <button disabled={busy} onClick={() => onSave(draft, false)}>Taslak kaydet</button>
        <button className="primary" disabled={busy || errors.length > 0} onClick={() => onSave(draft, true)}>
          {needsApproval ? "Onaya gönder" : "Kaydet ve onaya gönder"}
        </button>
      </div>
      {needsApproval && <p className="muted small">Bu mesajı diğer yönetici onaylamadan yayınlanmaz (dört göz).</p>}
    </div>
  );
}

function Counter({ value, max }: { value: string | null; max: number }) {
  const count = value?.length ?? 0;
  return <span className={count > max ? "counter over" : "counter"}>{count}/{max}</span>;
}

function DateField({ label, value, onChange }: { label: string; value: string; onChange: (iso: string) => void }) {
  return (
    <label className="grow">{label}
      <input type="datetime-local" value={toIstanbulInput(new Date(value))}
        onChange={(e) => { if (e.target.value) onChange(fromIstanbulInput(e.target.value).toISOString()); }} />
    </label>
  );
}

function LibraryPicker({ onPick }: { onPick: (item: LibraryItem) => void }) {
  const [query, setQuery] = useState("");
  const [items, setItems] = useState<LibraryItem[] | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (query.trim().length < 2 || items) return;
    loadLibrary().then(setItems).catch((e: unknown) => setError(String(e)));
  }, [query, items]);

  const results = items ? search(items, query, 15) : [];
  return (
    <div className="library">
      <input type="search" placeholder="Kütüphanede ara: ayet, hadis, sure adı…" value={query}
        onChange={(e) => setQuery(e.target.value)} />
      {error && <p className="error">{error}</p>}
      {results.length > 0 && (
        <ul>
          {results.map((item) => (
            <li key={item.id}>
              <button type="button" onClick={() => { onPick(item); setQuery(""); }}>
                <strong>{item.reference}</strong> <span className="muted">{item.turkish.slice(0, 110)}…</span>
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
