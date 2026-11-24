// Zamanı gelen push işlerini gönderir (pg_cron dakikada bir). İş, kilitlenerek alınır: iki çağrı aynı işi göndermez.
import { apnsHeaders, apnsPayload, classify, type PushMessage, providerToken } from "../_shared/apns.ts";
import { database, isAuthorizedCron, json, requireEnv } from "../_shared/runtime.ts";

const CONCURRENCY = 50;
const HOSTS = { production: "https://api.push.apple.com", sandbox: "https://api.sandbox.push.apple.com" } as const;

interface Job extends PushMessage {
  job_id: string;
  status: string;
  ends_at: Date;
}

Deno.serve(async (request) => {
  if (!isAuthorizedCron(request)) return json({ error: "yetkisiz" }, 401);
  const sql = database();
  let jobId: string | undefined;
  try {
    const jobs = await sql<Job[]>`
      update public.push_jobs j set state = 'sending', started_at = now()
      from public.messages m
      where j.id = (
        select id from public.push_jobs
        where state = 'queued' and scheduled_at <= now()
        order by scheduled_at limit 1 for update skip locked
      ) and m.id = j.message_id
      returning j.id as job_id, m.id, j.revision, m.title, m.body, m.status, m.ends_at`;
    const job = jobs[0];
    if (!job) return json({ sent: 0 });
    jobId = job.job_id;
    // Kuyruktayken geri çekildiyse ya da süresi geçtiyse gönderilmez.
    if (job.status !== "approved" || new Date(job.ends_at).getTime() <= Date.now()) {
      await sql`update public.push_jobs set state = 'cancelled', finished_at = now() where id = ${job.job_id}`;
      return json({ sent: 0, cancelled: true });
    }

    const jwt = await providerToken(requireEnv("APNS_KEY_P8"), requireEnv("APNS_KEY_ID"), requireEnv("APNS_TEAM_ID"));
    const devices = await sql<{ token: string; environment: "sandbox" | "production" }[]>`
      select token, environment from public.push_devices where invalid_at is null`;
    let sent = 0;
    let failed = 0;
    const invalid: string[] = [];
    for (let i = 0; i < devices.length; i += CONCURRENCY) {
      const batch = devices.slice(i, i + CONCURRENCY);
      const results = await Promise.all(batch.map(async (device) => {
        try {
          const response = await fetch(`${HOSTS[device.environment]}/3/device/${device.token}`, {
            method: "POST",
            headers: apnsHeaders(jwt, job),
            body: JSON.stringify(apnsPayload(job)),
          });
          const reason = response.status === 200 ? undefined : (await response.json().catch(() => ({}))).reason;
          return { token: device.token, result: classify(response.status, reason) };
        } catch {
          return { token: device.token, result: "retryLater" as const };
        }
      }));
      for (const { token, result } of results) {
        if (result === "sent") sent++;
        else failed++;
        if (result === "invalidToken") invalid.push(token);
      }
    }
    if (invalid.length > 0) {
      await sql`update public.push_devices set invalid_at = now() where token = any(${invalid})`;
    }
    await sql`update public.push_jobs set state = 'done', sent = ${sent}, failed = ${failed}, finished_at = now()
              where id = ${job.job_id}`;
    return json({ sent, failed, invalid: invalid.length });
  } catch (error) {
    console.error("send-push", error);
    if (jobId) {
      // Yarıda kalan iş "failed" olur: aynı mesaj kendiliğinden ikinci kez gönderilmez (panelden yeniden kuyruğa alınır).
      try {
        await sql`update public.push_jobs set state = 'failed', error = ${String(error).slice(0, 500)},
                  finished_at = now() where id = ${jobId}`;
      } catch (updateError) {
        console.error("send-push: iş durumu yazılamadı", updateError);
      }
    }
    return json({ error: String(error) }, 500);
  } finally {
    await sql.end();
  }
});
