# Cloudflare queries

Run this through the Cloudflare MCP `execute` tool. Find the zone ID with `GET /zones?name=<zone>`. Batch several `g()` calls into one execution.

```js
async () => {
  const zone = "<zone id>", S = "<start>", E = "<end>", out = {};
  const g = async (name, dims, extra = "", lim = 20, s = S, e = E) => {
    const query = `{viewer{zones(filter:{zoneTag:"${zone}"}){r:httpRequestsAdaptiveGroups(limit:${lim},filter:{datetime_geq:"${s}",datetime_lt:"${e}",requestSource:"eyeball"${extra}},orderBy:[count_DESC]){count dimensions{${dims}}}}}}`;
    const r = await cloudflare.request({ method: "POST", path: "/graphql", body: { query } });
    out[name] = r.errors?.length
      ? { err: r.errors.map(x => x.message) }
      : r.data.viewer.zones[0].r.map(x => [x.count, ...Object.values(x.dimensions).map(v => String(v).slice(0, 140))].join(" | "));
  };
  await g("hourly5xx", "datetimeHour edgeResponseStatus", ",edgeResponseStatus_geq:500", 60);
  await g("networks", "clientAsn clientASNDescription");
  await g("probes", "clientRequestPath edgeResponseStatus", ',clientRequestPath_like:"%/.env%"');
  return out;
}
```

- Always keep `requestSource:"eyeball"`. Without it, Worker subrequests inflate the counts.
- Dimension values come back in alphabetical order by field name, not in the order requested.
- Counts are estimates from sampled data, so treat small ones as approximate.
- Query at most 24 hours at a time, and loop over days for a trend.
- Useful dimensions: `clientIP`, `clientAsn`, `clientASNDescription`, `clientCountryName`, `ja4`, `userAgent`, `clientRequestHTTPHost`, `clientRequestPath`, `clientRequestHTTPMethodName`, `edgeResponseStatus`, `originResponseStatus`, `cacheStatus`, `botScore`, `botManagementDecision`, `securityAction`, `datetimeHour`.
- Real browsers share JA4 fingerprints with bots that imitate them. Never propose blocking on JA4 alone without checking who else uses it.
