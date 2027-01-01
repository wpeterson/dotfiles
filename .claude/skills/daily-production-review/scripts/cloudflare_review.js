async () => {
  // Set only this line. Modes: sweep, impact (needs filter), audit. Times are UTC.
  const args = { mode: "sweep", zones: ["example.com"], start: "2026-01-02T00:00:00Z", end: "2026-01-03T00:00:00Z", paths: [], filter: "" };
  const DAY = 864e5, WEEK = 7 * DAY, start = Date.parse(args.start), end = Date.parse(args.end);
  if (!(start < end)) throw new Error("start must be before end");
  const iso = t => new Date(t).toISOString().slice(0, 19) + "Z";
  const sum = (rows, test = () => true) => rows.filter(r => test(r.d)).reduce((a, r) => a + r.n, 0);
  const label = (d, dims) => dims.split(" ").map(k => String(d[k]).slice(0, 120)).join(" | ");
  const like = paths => `OR:[${paths.map(p => `{clientRequestPath_like:${JSON.stringify(p)}}`).join(",")}]`;

  let active = 0;
  const waiting = [];
  const limited = async fn => {
    if (active >= 8) await new Promise(resolve => waiting.push(resolve));
    else active++;
    try { return await fn(); } finally { waiting.length ? waiting.shift()() : active--; }
  };

  // Queries each 24 hours separately, because longer ranges are sampled more coarsely.
  const query = async (zone, dims, filter = "", limit = 1000, shift = 0) => {
    const totals = new Map(), chunks = [];
    let full = false;
    for (let t = start; t < end; t += DAY) chunks.push(t);
    await Promise.all(chunks.map(t => limited(async () => {
      const q = `{viewer{zones(filter:{zoneTag:"${zone}"}){r:httpRequestsAdaptiveGroups(limit:${limit},filter:{datetime_geq:"${iso(t - shift)}",datetime_lt:"${iso(Math.min(t + DAY, end) - shift)}",requestSource:"eyeball"${filter && `,AND:[{${filter}}]`}},orderBy:[count_DESC]){count dimensions{${dims}}}}}}`;
      const res = await cloudflare.request({ method: "POST", path: "/graphql", body: { query: q } });
      if (res.errors?.length) throw new Error(res.errors[0].message);
      const rows = res.data.viewer.zones[0]?.r;
      if (!rows) throw new Error("no data for this zone");
      full ||= rows.length === limit;
      for (const { count, dimensions: d } of rows) {
        const key = label(d, dims);
        totals.set(key, { d, key, n: (totals.get(key)?.n ?? 0) + count });
      }
    })));
    return { full, rows: [...totals.values()].sort((a, b) => b.n - a.n) };
  };
  const guard = promise => promise.catch(e => `FAILED: ${String(e.message ?? e).slice(0, 200)}`);
  const list = ({ rows, full }, max = 10) => rows.length
    ? [...rows.slice(0, max).map(r => `${r.n} | ${r.key}`), ...(rows.length > max ? [`(${rows.length - max}${full ? "+" : ""} more)`] : [])]
    : "none";

  // Ranks rows by how far they outgrew the zone's overall traffic, so normal growth doesn't fill the list.
  // "<n" means the row was below the smallest one the baseline returned.
  const increases = async (zone, growth, dims, filter, limit = 5000) => {
    const [now, base] = await Promise.all([query(zone, dims, filter, limit), query(zone, dims, filter, limit, WEEK)]);
    const was = new Map(base.rows.map(r => [r.key, r.n])), floor = base.full ? base.rows.at(-1).n : 0;
    const up = now.rows.map(r => ({ ...r, up: r.n - growth * (was.get(r.key) ?? floor) })).filter(r => r.up > 0);
    return up.length ? up.sort((a, b) => b.up - a.up).slice(0, 8)
      .map(r => `${r.n} | ${was.get(r.key) ?? (floor ? `<${floor}` : 0)} | ${r.key}`) : "none";
  };

  const hourly = async zone => {
    const dims = "datetimeHour edgeResponseStatus securityAction";
    const [now, base] = await Promise.all([query(zone, dims, "", 10000), query(zone, dims, "", 10000, WEEK)]);
    const mitigations = ["block", "challenge", "jschallenge", "managed_challenge", "connection_close"];
    const metrics = {
      all: () => true, "4xx": d => d.edgeResponseStatus >= 400 && d.edgeResponseStatus < 500,
      "5xx": d => d.edgeResponseStatus >= 500, "429": d => d.edgeResponseStatus === 429,
      mitigated: d => mitigations.includes(d.securityAction),
    };
    const byHour = (rows, test, shift) => rows.filter(r => test(r.d)).reduce((m, r) => {
      const h = iso(Date.parse(r.d.datetimeHour) + shift);
      return m.set(h, (m.get(h) ?? 0) + r.n);
    }, new Map());
    const growth = Math.max(1, sum(now.rows) / (sum(base.rows) || Infinity));
    const totals = Object.entries(metrics).map(([name, test]) => {
      const was = byHour(base.rows, test, WEEK);
      const rose = [...byHour(now.rows, test, 0)].map(([h, n]) => ({ h, n, was: was.get(h) ?? 0 }))
        .filter(r => r.n >= 1.5 * growth * r.was && r.n - growth * r.was >= 100)
        .sort((a, b) => b.n - growth * b.was - (a.n - growth * a.was));
      const hours = rose.slice(0, 5).map(r => `${r.h.slice(5, 13)}h ${r.n} (${r.was})`).join(", ");
      return `${name}: ${sum(now.rows, test)} | ${sum(base.rows, test)}${rose.length ? ` | ${rose.length} hours rose, most: ${hours}` : ""}`;
    });
    return { growth, totals, empty: !now.rows.length && !base.rows.length };
  };

  const sweep = async zone => {
    const ok = "edgeResponseStatus_geq:200,edgeResponseStatus_lt:300";
    const probes = like(["%/.env%", "%/.git/%", "%/.aws/%", "%/etc/passwd%", "%/wp-config%", "%/phpunit/%", "%/cgi-bin/%", "%..%2f%"]);
    const login = args.paths.length && like(args.paths);
    const { growth, totals, empty } = await hourly(zone);
    if (empty) return { totals: "NO DATA in either window: report this zone as a coverage gap" };
    const up = (dims, filter) => increases(zone, growth, dims, filter);
    return {
      trafficGrowth: growth.toFixed(2), totals,
      networks: up("clientAsn clientASNDescription"),
      ips: up("clientIP clientAsn"),
      ja4s: up("ja4"),
      userAgents: up("userAgent"),
      hosts: up("clientRequestHTTPHost"),
      paths: up("clientRequestPath"),
      likelyBotsServed2xx: up("clientAsn clientASNDescription ja4", `botScore_geq:1,botScore_lt:30,verifiedBotCategory:"",${ok}`),
      login: login ? up("clientRequestPath edgeResponseStatus", login) : "NOT CHECKED: no paths given",
      loginNetworks: login ? up("clientAsn clientASNDescription", login) : "NOT CHECKED: no paths given",
      probesByStatus: query(zone, "edgeResponseStatus", probes).then(r => list(r)),
      probesServed2xx: query(zone, "edgeResponseStatus clientRequestHTTPHost clientRequestPath", `${probes},${ok}`).then(r => list(r, 15)),
    };
  };

  const impact = async zone => {
    const f = args.filter, q = (dims, limit) => query(zone, dims, f, limit);
    const customer = like(["%/login%", "%/auth/%", "%/user_session%", "%/cart%", "%/checkout%", ...args.paths]);
    const [status, bot, method, agent, network, ip, ja4, paths] = await Promise.all([
      q("date edgeResponseStatus securityAction"), q("botScore verifiedBotCategory"),
      q("clientRequestHTTPMethodName clientRequestHTTPHost"), q("userAgent"), q("clientAsn clientASNDescription"),
      q("clientIP", 10000), q("ja4"), query(zone, "clientRequestPath edgeResponseStatus", `AND:[{${f}},{${customer}}]`),
    ]);
    const signs = {
      botScore30OrMore: sum(bot.rows, d => d.botScore >= 30),
      verifiedBots: sum(bot.rows, d => d.verifiedBotCategory !== ""),
      notGetOrHead: sum(method.rows, d => !["GET", "HEAD"].includes(d.clientRequestHTTPMethodName)),
      customerPaths: sum(paths.rows),
    };
    const total = sum(status.rows), top = ja4.rows.slice(0, 5).map(r => r.d.ja4).filter(Boolean);
    const size = r => `${r.rows.length}${r.full ? "+" : ""}`;
    return {
      verdict: !total ? "NO MATCHES: check the filter before trusting this"
        : Object.values(signs).some(Boolean) ? "REVIEW: some matching requests may be real users or wanted bots"
        : "No sign of real users in the matching requests",
      total, signs, noBotScore: sum(bot.rows, d => d.botScore === 0), userAgentCount: size(agent), ipCount: size(ip),
      byDay: list({ ...status, rows: [...status.rows].sort((a, b) => a.key.localeCompare(b.key)) }, 60),
      networks: list(network), methods: list(method), userAgents: list(agent, 5), customerPaths: list(paths), ja4s: list(ja4, 5),
      sameJa4AcrossZone: top.length
        ? await guard(query(zone, "ja4 clientAsn clientASNDescription", `ja4_in:${JSON.stringify(top)}`, 5000).then(r => list(r, 15))) : "none",
    };
  };

  const audit = async (zone, account) => {
    const { result } = await cloudflare.request({ method: "GET", path: `/accounts/${account}/audit_logs`, query: { since: args.start, before: args.end, per_page: 1000 } });
    const groups = new Map();
    for (const { when, actor, action, resource } of result) {
      const key = [actor?.email || actor?.type, action?.type, resource?.type].join(" | "), g = groups.get(key) ?? { n: 0, when: "" };
      groups.set(key, { n: g.n + 1, when: when > g.when ? when : g.when });
    }
    const rows = [...groups].sort((a, b) => b[1].when.localeCompare(a[1].when)).map(([k, g]) => `${g.n} | ${g.when.slice(0, 19)}Z | ${k}`);
    if (rows.length > 40) rows.splice(40, Infinity, `(${rows.length - 40} more groups)`);
    if (result.length === 1000) rows.push("(only the latest 1000 entries were read)");
    return rows.length ? rows : "none";
  };

  const run = { sweep, impact, audit }[args.mode];
  if (!run) throw new Error("mode must be sweep, impact or audit");
  if (args.mode === "impact" && !args.filter) throw new Error("impact needs a filter");
  const out = {};
  for (const name of args.zones) {
    out[name] = await guard((async () => {
      const { result } = await cloudflare.request({ method: "GET", path: "/zones", query: { name } });
      if (!result?.[0]) throw new Error("zone not found");
      const found = await run(result[0].id, result[0].account.id);
      if (args.mode !== "sweep") return found;
      return Object.fromEntries(await Promise.all(Object.entries(found).map(async ([k, v]) => [k, await guard(Promise.resolve(v))])));
    })());
  }
  return out;
}
