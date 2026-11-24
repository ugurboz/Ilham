import { StrictMode, useMemo } from "react";
import { createRoot } from "react-dom/client";
import { createApi } from "./api";
import { AuthGate } from "./Auth";
import { Composer, emptyDraft } from "./Composer";
import { Messages } from "./Messages";
import { configError, supabase } from "./supabase";
import "./styles.css";

/** Yalnızca geliştirmede: `?onizleme` ile oturum açmadan mesaj formu (görsel kontrol). Üretimde derlenmez. */
function DevPreview() {
  const draft = { ...emptyDraft(), title: "Başımız sağ olsun", reference: "Bakara 2:155-156", push: true,
    body: "Depremde hayatını kaybeden kardeşlerimize Allah'tan rahmet, yaralılara acil şifalar diliyoruz." };
  return <main><Composer initial={{ ...draft, push_at: draft.starts_at }} busy={false} onSave={() => undefined} /></main>;
}

function App() {
  if (import.meta.env.DEV && new URLSearchParams(location.search).has("onizleme")) return <DevPreview />;
  const api = useMemo(() => (supabase ? createApi(supabase) : null), []);
  if (!supabase || !api) return <p className="error center">{configError}</p>;
  return (
    <AuthGate client={supabase}>
      {(session) => (
        <>
          <Messages api={api} userId={session.user.id} />
          <footer className="center">
            <button className="link" onClick={() => void supabase?.auth.signOut()}>Çıkış yap ({session.user.email})</button>
          </footer>
        </>
      )}
    </AuthGate>
  );
}

const root = document.getElementById("root");
if (!root) throw new Error("#root bulunamadı");
createRoot(root).render(<StrictMode><App /></StrictMode>);
