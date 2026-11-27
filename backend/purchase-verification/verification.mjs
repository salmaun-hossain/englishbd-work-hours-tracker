import { createHash } from 'node:crypto';

export const packageName = 'com.englishbd.workhourstracker';
export const productId = 'work_hours_tracker_pro_lifetime';

export function classifyPurchase(purchase) {
  const item = purchase.productLineItem?.find((line) => line.productId === productId);
  if (!item) return 'revoked';
  switch (purchase.purchaseStateContext?.purchaseState) {
    case 'PURCHASED': return 'purchased';
    case 'PENDING': return 'pending';
    case 'CANCELLED': return 'revoked';
    default: return 'unavailable';
  }
}

export function createGrant(binding, token, now = Date.now()) {
  return JSON.stringify({
    aud: packageName,
    product: productId,
    binding,
    tokenDigest: createHash('sha256').update(token).digest('hex'),
    issued: now,
    expires: now + 30 * 86400000,
  });
}
