import { useCallback, useEffect, useState } from "react";
import { type Api, readableError } from "./api";
import { Composer, emptyDraft } from "./Composer";
import { formatIstanbul } from "./time";
import type { Admin, Message, MessageDraft, MessageEvent, MessageStatus, PushJob } from "./types";

const statusLabel: Record<MessageStatus, string> = {
  draft: "Taslak", pending_approval: "Onay bekliyor", approved: "Onaylı", retracted: "Geri çekildi",
};
const actionLabel: Record<MessageEvent["action"], string> = {
  created: "oluşturdu", updated: "düzenledi", submitted: "onaya gönderdi", approved: "onayladı",
  unpublished: "taslağa aldı", retracted: "geri çekti",
};

function liveState(message: Message, now: Date): string {
  if (message.status !== "approved") return statusLabel[message.status];
  const start = new Date(message.starts_at), end = new Date(message.ends_at);
  if (now >= end) return "Süresi doldu";
  return now >= start ? "Yayında" : "Zamanlandı";
}

function toDraft(m: Message): MessageDraft {
  const { kind, title, body, arabic, reference, attribution, content_ref, starts_at, ends_at, priority, show_app,
    widget_mode, widget_until, show_watch, push, push_at, urgent } = m;
  return { kind, title, body, arabic, reference, attribution, content_ref, starts_at, ends_at, priority, show_app,
    widget_mode, widget_until, show_watch, push, push_at, urgent };
}

export function Messages({ api, userId }: { api: Api; userId: string }) {
  const [messages, setMessages] = useState<Message[]>([]);
  const [admins, setAdmins] = useState<Admin[]>([]);
  const [selected, setSelected] = useState<Message | "new" | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const reload = useCallback(async () => {
    try {
      const [list, people] = await Promise.all([api.messages(), api.admins()]);
      setMessages(list);
      setAdmins(people);
      setError(null);
    } catch (e) {
      setError(readableError(e));
    }
  }, [api]);

  useEffect(() => { void reload(); }, [reload]);

  async function run(action: () => Promise<Message>) {
    setBusy(true);
    try {
      const updated = await action();
      setSelected(updated);
      await reload();
    } catch (e) {
      setError(readableError(e));
    } finally {
      setBusy(false);
    }
  }

  const name = (id: string | null) => admins.find((a) => a.user_id === id)?.display_name ?? "—";
  const now = new Date();

  if (selected === "new") {
    return (
      <Screen title="Yeni mesaj" onBack={() => setSelected(null)} error={error}>
        <Composer initial={emptyDraft()} busy={busy} onSave={(draft, submit) => void run(() => api.create(draft, submit))} />
      </Screen>
    );
  }

  if (selected) {
    const message = messages.find((m) => m.id === selected.id) ?? selected;
    const editable = message.status === "draft" || message.status === "pending_approval";
    const canApprove = message.status === "pending_approval" && message.created_by !== userId;
    return (
      <Screen title={message.title || statusLabel[message.status]} onBack={() => setSelected(null)} error={error}>
        <div className="card">
          <p><span className={`chip ${message.status}`}>{liveState(message, now)}</span> rev. {message.revision}</p>
          <p className="muted small">
            {formatIstanbul(new Date(message.starts_at))} → {formatIstanbul(new Date(message.ends_at))} ·
            yazan {name(message.created_by)}{message.approved_by ? ` · onaylayan ${name(message.approved_by)}` : ""}
          </p>
          <div className="actions">
            {message.status === "draft" && (
              <button disabled={busy} onClick={() => void run(() => api.setStatus(message.id, "pending_approval"))}>Onaya gönder</button>
            )}
            {canApprove && (
              <button className="primary" disabled={busy}
                onClick={() => { if (confirm("Mesaj yayınlansın mı?")) void run(() => api.setStatus(message.id, "approved")); }}>
                Onayla ve yayınla
              </button>
            )}
            {message.status === "pending_approval" && message.created_by === userId && (
              <span className="muted small">Diğer yöneticinin onayı bekleniyor.</span>
            )}
            {message.status === "approved" && (
              <button disabled={busy} onClick={() => void run(() => api.setStatus(message.id, "draft"))}>Düzenlemek için taslağa al</button>
            )}
            {message.status !== "retracted" && (
              <button className="danger" disabled={busy}
                onClick={() => { if (confirm("Geri çekilsin mi? Bu geri alınamaz.")) void run(() => api.setStatus(message.id, "retracted")); }}>
                Geri çek
              </button>
            )}
          </div>
        </div>
        {editable && (
          <Composer key={`${message.id}-${message.revision}`} initial={toDraft(message)} busy={busy}
            onSave={(draft, submit) => void run(async () => {
              const saved = await api.update(message.id, draft);
              return submit && saved.status === "draft" ? api.setStatus(message.id, "pending_approval") : saved;
            })} />
        )}
        <History api={api} message={message} name={name} />
      </Screen>
    );
  }

  return (
    <Screen title="Mesajlar" error={error} action={<button className="primary" onClick={() => setSelected("new")}>Yeni mesaj</button>}>
      {messages.length === 0 && <p className="muted center">Henüz mesaj yok.</p>}
      <ul className="list">
        {messages.map((m) => (
          <li key={m.id}>
            <button onClick={() => setSelected(m)}>
              <span className={`chip ${m.status}`}>{liveState(m, now)}</span>
              <strong>{m.title || m.body.slice(0, 60)}</strong>
              <span className="muted small">{formatIstanbul(new Date(m.starts_at))}{m.push ? " · 🔔" : ""}</span>
            </button>
          </li>
        ))}
      </ul>
    </Screen>
  );
}

function History({ api, message, name }: { api: Api; message: Message; name: (id: string | null) => string }) {
  const [events, setEvents] = useState<MessageEvent[]>([]);
  const [job, setJob] = useState<PushJob | null>(null);
  useEffect(() => {
    api.events(message.id).then(setEvents).catch((e: unknown) => console.error("Geçmiş yüklenemedi", e));
    if (message.push) api.pushJob(message.id).then(setJob).catch((e: unknown) => console.error("Bildirim durumu", e));
  }, [api, message.id, message.revision, message.status, message.push]);
  return (
    <section className="card">
      <h2>Geçmiş</h2>
      {job && <p className="small">Bildirim: {job.state} · gönderilen {job.sent} · başarısız {job.failed}</p>}
      <ul className="history">
        {events.map((e) => (
          <li key={e.id}>{formatIstanbul(new Date(e.at))} · {name(e.actor)} {actionLabel[e.action]} (rev. {e.revision})</li>
        ))}
      </ul>
    </section>
  );
}

function Screen({ title, onBack, error, action, children }: {
  title: string; onBack?: () => void; error: string | null; action?: React.ReactNode; children: React.ReactNode;
}) {
  return (
    <main>
      <header className="bar">
        {onBack && <button className="link" onClick={onBack}>‹ Geri</button>}
        <h1>{title}</h1>
        {action}
      </header>
      {error && <p className="error">{error}</p>}
      {children}
    </main>
  );
}
