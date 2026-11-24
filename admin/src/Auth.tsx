import type { Session, SupabaseClient } from "@supabase/supabase-js";
import { type FormEvent, type ReactNode, useCallback, useEffect, useState } from "react";

type Stage = "loading" | "signedOut" | "enroll" | "verify" | "ready";

/** Giriş + zorunlu TOTP. Yönetici kuralları yalnızca aal2 oturumda geçerli olduğundan MFA atlanamaz. */
export function AuthGate({ client, children }: { client: SupabaseClient; children: (session: Session) => ReactNode }) {
  const [stage, setStage] = useState<Stage>("loading");
  const [session, setSession] = useState<Session | null>(null);

  const evaluate = useCallback(async () => {
    const { data } = await client.auth.getSession();
    setSession(data.session);
    if (!data.session) return setStage("signedOut");
    const { data: aal, error } = await client.auth.mfa.getAuthenticatorAssuranceLevel();
    if (error) return setStage("signedOut");
    if (aal.currentLevel === "aal2") return setStage("ready");
    setStage(aal.nextLevel === "aal2" ? "verify" : "enroll");
  }, [client]);

  useEffect(() => {
    void evaluate();
    const { data } = client.auth.onAuthStateChange(() => void evaluate());
    return () => data.subscription.unsubscribe();
  }, [client, evaluate]);

  switch (stage) {
    case "loading": return <p className="center muted">Yükleniyor…</p>;
    case "signedOut": return <SignIn client={client} />;
    case "enroll": return <EnrollTotp client={client} onDone={evaluate} />;
    case "verify": return <VerifyTotp client={client} onDone={evaluate} />;
    case "ready": return session ? <>{children(session)}</> : null;
  }
}

function SignIn({ client }: { client: SupabaseClient }) {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function submit(event: FormEvent) {
    event.preventDefault();
    setBusy(true);
    setError(null);
    const { error: signInError } = await client.auth.signInWithPassword({ email, password });
    if (signInError) setError("E-posta ya da şifre hatalı.");
    setBusy(false);
  }

  return (
    <form className="card narrow" onSubmit={submit}>
      <h1>İlham Yönetim</h1>
      <label>E-posta<input type="email" autoComplete="username" required value={email}
        onChange={(e) => setEmail(e.target.value)} /></label>
      <label>Şifre<input type="password" autoComplete="current-password" required value={password}
        onChange={(e) => setPassword(e.target.value)} /></label>
      {error && <p className="error">{error}</p>}
      <button className="primary" disabled={busy}>Giriş yap</button>
    </form>
  );
}

function EnrollTotp({ client, onDone }: { client: SupabaseClient; onDone: () => Promise<void> }) {
  const [factor, setFactor] = useState<{ id: string; qr: string; secret: string } | null>(null);
  const [code, setCode] = useState("");
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    void (async () => {
      const { data, error: enrollError } = await client.auth.mfa.enroll({ factorType: "totp", friendlyName: "İlham" });
      if (enrollError) return setError(enrollError.message);
      if (data.type !== "totp") return setError("Beklenmeyen doğrulama türü.");
      setFactor({ id: data.id, qr: data.totp.qr_code, secret: data.totp.secret });
    })();
  }, [client]);

  async function verify(event: FormEvent) {
    event.preventDefault();
    if (!factor) return;
    const { error: verifyError } = await client.auth.mfa.challengeAndVerify({ factorId: factor.id, code });
    if (verifyError) return setError("Kod doğrulanamadı; saatin doğru olduğundan emin olun.");
    await onDone();
  }

  return (
    <form className="card narrow" onSubmit={verify}>
      <h1>İki adımlı doğrulama</h1>
      <p className="muted">Yönetim paneli için zorunlu. Doğrulama uygulamasıyla (ör. Google Authenticator) okutun.</p>
      {factor && <img className="qr" src={factor.qr} alt="TOTP QR kodu" />}
      {factor && <p className="muted small">Elle giriş: <code>{factor.secret}</code></p>}
      <label>6 haneli kod<input inputMode="numeric" pattern="\d{6}" required value={code}
        onChange={(e) => setCode(e.target.value)} /></label>
      {error && <p className="error">{error}</p>}
      <button className="primary" disabled={!factor}>Doğrula</button>
    </form>
  );
}

function VerifyTotp({ client, onDone }: { client: SupabaseClient; onDone: () => Promise<void> }) {
  const [code, setCode] = useState("");
  const [error, setError] = useState<string | null>(null);

  async function verify(event: FormEvent) {
    event.preventDefault();
    const { data: factors, error: listError } = await client.auth.mfa.listFactors();
    const totp = factors?.totp[0];
    if (listError || !totp) return setError("Doğrulama yöntemi bulunamadı.");
    const { error: verifyError } = await client.auth.mfa.challengeAndVerify({ factorId: totp.id, code });
    if (verifyError) return setError("Kod hatalı.");
    await onDone();
  }

  return (
    <form className="card narrow" onSubmit={verify}>
      <h1>Doğrulama kodu</h1>
      <label>6 haneli kod<input inputMode="numeric" pattern="\d{6}" autoFocus required value={code}
        onChange={(e) => setCode(e.target.value)} /></label>
      {error && <p className="error">{error}</p>}
      <button className="primary">Devam</button>
      <button type="button" className="link" onClick={() => void client.auth.signOut()}>Çıkış yap</button>
    </form>
  );
}
