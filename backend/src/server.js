import http from 'node:http';

const MAX_BODY = 256 * 1024;

export function startServer(app, { port = 3000, corsOrigin = '*', host = '0.0.0.0' } = {}) {
  const server = http.createServer(async (req, res) => {
    const origin = req.headers.origin;
    const headers = {
      'content-type': 'application/json; charset=utf-8', 'x-content-type-options': 'nosniff',
      'referrer-policy': 'no-referrer', 'cache-control': 'no-store',
    };
    if (corsOrigin === '*' || (origin && origin === corsOrigin)) {
      headers['access-control-allow-origin'] = corsOrigin === '*' ? '*' : origin;
      headers['access-control-allow-headers'] = 'authorization, content-type';
      headers['access-control-allow-methods'] = 'GET, POST, DELETE, OPTIONS';
      headers.vary = 'Origin';
    }
    const send = (status, body) => { res.writeHead(status, headers); res.end(status === 204 ? undefined : JSON.stringify(body)); };
    if (req.method === 'OPTIONS') return send(204);

    let size = 0; let tooBig = false; const chunks = [];
    req.on('data', (c) => { size += c.length; if (size > MAX_BODY) tooBig = true; else chunks.push(c); });
    req.on('error', () => send(400, { ok: false, error: 'Bad request' }));
    req.on('end', async () => {
      if (tooBig) return send(413, { ok: false, error: 'Request is too large' });
      let body;
      if (chunks.length) {
        try { body = JSON.parse(Buffer.concat(chunks).toString('utf8')); }
        catch { return send(400, { ok: false, error: 'Request body is not valid JSON' }); }
      }
      const url = new URL(req.url, 'http://x');
      const ip = (req.headers['x-forwarded-for'] || '').split(',')[0].trim() || req.socket.remoteAddress;
      const out = await app.handle({ method: req.method, path: url.pathname, query: Object.fromEntries(url.searchParams), headers: req.headers, body, ip });
      send(out.status, out.body);
    });
  });
  return new Promise((resolve, reject) => { server.once('error', reject); server.listen(port, host, () => resolve(server)); });
}
