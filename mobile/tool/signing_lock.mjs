// One signing job at a time across Bluemoon (ios.yml) and 轻伴 (ios-cn.yml), and every branch: each signing job removes
// the "Created via API" development certificates before and after it archives (asc_dev_certs.mjs), so two at once take
// each other's certificate ("Your team has no current certificates", run 37).
//
// This used to be a job concurrency group ("ios-signing"). GitHub keeps only ONE pending job per group and silently
// cancels the older pending one when a newer one arrives, even with cancel-in-progress: false. So a 轻伴 pull request's
// upload knocked a merged Bluemoon build out of the queue (runs 268 and 273, 2026-12-10, PRs 420 and 435), and nothing
// reached TestFlight. This lock waits instead of dropping: a signing job that is running goes on only once no signing
// job that started before it (earlier start, then lower job id) is still running. First come, first served, and nobody
// is cancelled. Queued jobs that have not started yet do not count, so it cannot deadlock.
//
// Usage (a step right after checkout): node tool/signing_lock.mjs
// Needs GH_TOKEN (the job's github.token with actions: read), GITHUB_REPOSITORY, GITHUB_RUN_ID and GITHUB_JOB.
// Optional: SIGNING_LOCK_MAX_MIN (default 70): after that long it goes ahead with a warning rather than fail the upload.

const token = process.env.GH_TOKEN, repo = process.env.GITHUB_REPOSITORY;
const runId = Number(process.env.GITHUB_RUN_ID), jobKey = process.env.GITHUB_JOB || 'testflight';
const maxMin = Number(process.env.SIGNING_LOCK_MAX_MIN || 70);
const WORKFLOWS = ['ios.yml', 'ios-cn.yml'];
const SIGNING = new Set(['testflight']); // the signing job's name in both workflows
const EVERY = 45 * 1000; // ~4 API calls a poll: well inside GITHUB_TOKEN's 1,000 an hour

if (!token || !repo || !runId) {
  console.log('::warning::signing lock: no token or run id, going ahead without waiting');
  process.exit(0);
}

async function gh(path) {
  for (let i = 0; i < 4; i++) {
    const r = await fetch(`https://api.github.com/repos/${repo}${path}`, {
      headers: { Authorization: `Bearer ${token}`, Accept: 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28' },
    });
    if (r.ok) return r.json();
    if (r.status < 500 && r.status !== 429) throw new Error(`${path}: HTTP ${r.status} ${await r.text()}`);
    await new Promise((s) => setTimeout(s, 3000 * (i + 1)));
  }
  throw new Error(`${path}: GitHub kept failing`);
}

const signing = (jobs) => jobs.filter((j) => SIGNING.has(j.name) && j.status === 'in_progress' && j.started_at);
const before = (a, b) => (a.started_at < b.started_at) || (a.started_at === b.started_at && a.id < b.id);

/** This job (its start and id) among its own run's jobs. */
async function me() {
  const { jobs } = await gh(`/actions/runs/${runId}/jobs?per_page=100`);
  const mine = signing(jobs).filter((j) => j.name === jobKey);
  return mine.sort((a, b) => (before(b, a) ? 1 : -1)).pop() || null;
}

/** Signing jobs of other runs that are running and started before [m]. */
async function ahead(m) {
  const out = [];
  for (const wf of WORKFLOWS) {
    const { workflow_runs: runs } = await gh(`/actions/workflows/${wf}/runs?status=in_progress&per_page=30`);
    for (const run of runs || []) {
      if (run.id === runId) continue;
      const { jobs } = await gh(`/actions/runs/${run.id}/jobs?per_page=100`);
      for (const j of signing(jobs)) if (before(j, m)) out.push({ ...j, wf, branch: run.head_branch });
    }
  }
  return out;
}

async function main() {
  const m = await me();
  if (!m) {
    console.log('::warning::signing lock: could not find this job in its run, going ahead');
    return;
  }
  const t0 = Date.now();
  let said = '';
  for (;;) {
    let first;
    try {
      first = await ahead(m);
    } catch (e) {
      console.log(`::warning::signing lock: ${e.message}; trying again`);
      first = null;
    }
    if (first && first.length === 0) {
      console.log(`Signing lock: our turn (waited ${Math.round((Date.now() - t0) / 60000)} min).`);
      return;
    }
    if (first) {
      const now = first.map((j) => `${j.wf} on ${j.branch} (job ${j.id})`).join(', ');
      if (now !== said) console.log(`Signing lock: waiting for ${now}`);
      said = now;
    }
    if (Date.now() - t0 > maxMin * 60000) {
      console.log(`::warning::signing lock: still waiting after ${maxMin} min, going ahead (a certificate clash may follow)`);
      return;
    }
    await new Promise((s) => setTimeout(s, EVERY));
  }
}

main().catch((e) => {
  console.log(`::warning::signing lock: ${e.message}; going ahead without waiting`);
});
