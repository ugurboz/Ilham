// public.messages satırı (backend/supabase/migrations). Alan adları veritabanıyla aynı.

export type MessageKind = "verse" | "hadith" | "message";
export type WidgetMode = "none" | "window" | "until";
export type MessageStatus = "draft" | "pending_approval" | "approved" | "retracted";

export interface MessageDraft {
  kind: MessageKind;
  title: string | null;
  body: string;
  arabic: string | null;
  reference: string | null;
  attribution: string | null;
  content_ref: string | null;
  starts_at: string;
  ends_at: string;
  priority: number;
  show_app: boolean;
  widget_mode: WidgetMode;
  widget_until: string | null;
  show_watch: boolean;
  push: boolean;
  push_at: string | null;
  urgent: boolean;
}

export interface Message extends MessageDraft {
  id: string;
  status: MessageStatus;
  revision: number;
  created_by: string;
  approved_by: string | null;
  approved_at: string | null;
  retracted_at: string | null;
  created_at: string;
  updated_at: string;
}

export interface MessageEvent {
  id: number;
  message_id: string;
  actor: string | null;
  action: "created" | "updated" | "submitted" | "approved" | "unpublished" | "retracted";
  revision: number;
  at: string;
}

export interface Admin {
  user_id: string;
  display_name: string;
}

export interface PushJob {
  message_id: string;
  state: "queued" | "sending" | "done" | "cancelled" | "failed";
  scheduled_at: string;
  sent: number;
  failed: number;
}
