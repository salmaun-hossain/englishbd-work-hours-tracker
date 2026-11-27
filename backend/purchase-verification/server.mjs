import { createServer } from 'node:http';
import { createPrivateKey, sign } from 'node:crypto';
import { GoogleAuth } from 'google-auth-library';
import { classifyPurchase, createGrant, packageName, productId } from './verification.mjs';

const signingKey = createPrivateKey(Buffer.from(process.env.WHT_SIGNING_PKCS8_BASE64 ?? '', 'base64').toString('utf8'));
if (signingKey.asymmetricKeyType !== 'ed25519') throw new Error('Expected an Ed25519 grant signing key');
const auth = new GoogleAuth({ scopes: ['https://www.googleapis.com/auth/androidpublisher'] });

function reply(response, code, body) {
  response.writeHead(code, {'content-type': 'application/json', 'cache-control': 'no-store'});
  response.end(JSON.stringify(body));
}

async function readBody(request) {
  const parts = [];
  let bytes = 0;
  for await (const part of request) {
    bytes += part.length;
    if (bytes > 8192) return null;
    parts.push(part);
  }
  try {
    return JSON.parse(Buffer.concat(parts).toString('utf8'));
  } catch {
    return null;
  }
}

createServer({ requestTimeout: 15000, headersTimeout: 10000 }, async (request, response) => {
  if (request.method !== 'POST' || request.url !== '/v1/verify') return reply(response, 404, {});
  const body = await readBody(request);
  if (!body || typeof body.token !== 'string' || !/^[\w.~-]{8,4096}$/.test(body.token) ||
      typeof body.binding !== 'string' || !/^[A-Za-z0-9_-]{43}$/.test(body.binding) ||
      body.packageName !== packageName || body.productId !== productId) {
    return reply(response, 400, {status: 'invalid'});
  }

  try {
    const client = await auth.getClient();
    const root = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${packageName}/purchases`;
    const token = encodeURIComponent(body.token);
    const lookup = await client.request({
      url: `${root}/productsv2/tokens/${token}`, timeout: 10000, retry: false,
      validateStatus: () => true,
    });
    if ([404, 410].includes(lookup.status)) return reply(response, 200, {status: 'revoked'});
    if (lookup.status !== 200) return reply(response, 503, {status: 'unavailable'});
    const state = classifyPurchase(lookup.data);
    if (state !== 'purchased') return reply(response, 200, {status: state});
    if (lookup.data.acknowledgementState !== 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED') {
      const acknowledgement = await client.request({
        url: `${root}/products/${productId}/tokens/${token}:acknowledge`,
        method: 'POST', data: {}, timeout: 10000, retry: false, validateStatus: () => true,
      });
      if (acknowledgement.status !== 204 && acknowledgement.status !== 200) {
        return reply(response, 503, {status: 'unavailable'});
      }
    }
    const payload = createGrant(body.binding, body.token);
    const signature = sign(null, Buffer.from(payload), signingKey).toString('base64url');
    return reply(response, 200, {status: 'purchased', payload, signature});
  } catch {
    return reply(response, 503, {status: 'unavailable'});
  }
}).listen(Number(process.env.PORT ?? 8080));
