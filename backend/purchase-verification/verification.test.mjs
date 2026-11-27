import { test } from 'node:test';
import { strict as assert } from 'node:assert';
import { createHash, generateKeyPairSync, sign, verify } from 'node:crypto';
import { classifyPurchase, createGrant, packageName, productId } from './verification.mjs';

for (const [state, result] of [
  ['PURCHASED', 'purchased'], ['PENDING', 'pending'], ['CANCELLED', 'revoked'], ['UNKNOWN', 'unavailable'],
]) {
  test(`classifies Play state ${state}`, () => {
    assert.equal(classifyPurchase({
      productLineItem: [{ productId }],
      purchaseStateContext: { purchaseState: state },
    }), result);
  });
}

test('rejects unrelated products even when purchased', () => {
  assert.equal(classifyPurchase({
    productLineItem: [{ productId: 'unrelated' }],
    purchaseStateContext: { purchaseState: 'PURCHASED' },
  }), 'revoked');
});

test('grant is signed and binds product, package, device, token digest and expiry', () => {
  const { privateKey, publicKey } = generateKeyPairSync('ed25519');
  const payload = createGrant('test-binding', 'test-token', 1000);
  const value = JSON.parse(payload);
  assert.equal(value.aud, packageName);
  assert.equal(value.product, productId);
  assert.equal(value.binding, 'test-binding');
  assert.equal(value.tokenDigest, createHash('sha256').update('test-token').digest('hex'));
  assert.equal(value.expires - value.issued, 30 * 86400000);
  const signature = sign(null, Buffer.from(payload), privateKey);
  assert.ok(verify(null, Buffer.from(payload), publicKey, signature));
  assert.equal(verify(null, Buffer.from(payload.replace('test-binding', 'other-binding')), publicKey, signature), false);
});
