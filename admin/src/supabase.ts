import { createClient, type SupabaseClient } from "@supabase/supabase-js";

const url = import.meta.env.VITE_SUPABASE_URL as string | undefined;
const anonKey = import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined;

/** Yapılandırma eksikse panel açık bir hata gösterir (sessizce boş liste göstermez). */
export const configError: string | null =
  !url || !anonKey ? "VITE_SUPABASE_URL ve VITE_SUPABASE_ANON_KEY tanımlı değil (.env.local)." : null;

export const supabase: SupabaseClient | null = configError
  ? null
  : createClient(url as string, anonKey as string, { auth: { persistSession: true, autoRefreshToken: true } });
