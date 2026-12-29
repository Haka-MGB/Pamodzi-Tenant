const landlordApi = 'https://pamodzi-pms.vercel.app';

module.exports = async function tenantApiProxy(req, res) {
  const path = Array.isArray(req.query.path) ? req.query.path.join('/') : req.query.path;
  if (!path) {
    res.status(400).json({ error: 'Missing API path.' });
    return;
  }

  const targetUrl = new URL(`/api/tenant/${path}`, landlordApi);
  for (const [key, value] of Object.entries(req.query)) {
    if (key !== 'path' && value !== undefined) {
      if (Array.isArray(value)) {
        for (const item of value) targetUrl.searchParams.append(key, item);
      } else {
        targetUrl.searchParams.append(key, value);
      }
    }
  }

  try {
    const headers = new Headers();
    for (const name of ['authorization', 'content-type', 'accept']) {
      const value = req.headers[name];
      if (value) headers.set(name, Array.isArray(value) ? value.join(', ') : value);
    }

    let body;
    if (!['GET', 'HEAD'].includes(req.method)) {
      const chunks = [];
      for await (const chunk of req) chunks.push(chunk);
      body = Buffer.concat(chunks);
    }

    const response = await fetch(targetUrl, {
      method: req.method,
      headers,
      body,
      redirect: 'manual',
    });

    res.status(response.status);
    for (const [name, value] of response.headers.entries()) {
      if (!['content-length', 'transfer-encoding', 'connection'].includes(name.toLowerCase())) {
        res.setHeader(name, value);
      }
    }
    res.send(Buffer.from(await response.arrayBuffer()));
  } catch (_) {
    res.status(502).json({ error: 'The landlord server could not be reached.' });
  }
};
