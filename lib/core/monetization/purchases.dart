import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

const packageName = 'com.englishbd.workhourstracker';
const productId = 'work_hours_tracker_pro_lifetime';
const verificationUrl = String.fromEnvironment('WHT_VERIFY_URL');
const verificationKey = String.fromEnvironment('WHT_GRANT_PUBLIC_KEY');

class Purchases extends ChangeNotifier {
  final _storage = const FlutterSecureStorage();
  final _client = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _stream;
  Future<void> _queue = Future.value();
  Future<String>? _binding;
  DateTime? _lastReconciliation;
  bool initializing = enabled;
  DateTime? _expires;
  Timer? _expiryTimer;
  ProductDetails? product;
  bool busy = false;
  bool loading = false;
  String? message;

  static bool get enabled {
    final endpoint = Uri.tryParse(verificationUrl);
    return !const bool.fromEnvironment('WHT_INTERNAL_TESTING') &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        endpoint != null &&
        endpoint.scheme == 'https' &&
        endpoint.host.isNotEmpty &&
        verificationKey.isNotEmpty;
  }

  bool get premium => _expires?.isAfter(DateTime.now()) ?? false;

  Future<void> start() async {
    if (!enabled || _stream != null) return;
    _stream = _client.purchaseStream.listen(
      (events) {
        _queue = _queue
            .then((_) async {
              for (final purchase in events) {
                if (purchase.productID == productId) await _process(purchase);
              }
            })
            .catchError(
              (Object _) =>
                  _status('Purchase verification is currently unavailable.'),
            );
      },
      onError: (Object _) =>
          _status('Google Play purchase events are unavailable.'),
    );
    try {
      final cache = await _storage.read(key: 'verified_purchase');
      if (cache != null) {
        final data = jsonDecode(cache) as Map<String, dynamic>;
        final token = data['token'] as String;
        await _accept(
          token,
          data['payload'] as String,
          data['signature'] as String,
        );
        unawaited(_refresh(token));
      } else {
        final submitted = await _storage.read(key: 'submitted_purchase');
        if (submitted != null) unawaited(_refresh(submitted));
      }
    } catch (_) {
      _status('Premium could not be checked.');
    } finally {
      initializing = false;
      notifyListeners();
    }
  }

  Future<void> reconcile() async {
    if (!enabled || initializing) return;
    final now = DateTime.now();
    final last = _lastReconciliation;
    if (last != null && now.difference(last) < const Duration(minutes: 15)) {
      return;
    }
    _lastReconciliation = now;
    try {
      final cache = await _storage.read(key: 'verified_purchase');
      final saved = cache == null
          ? null
          : (jsonDecode(cache) as Map)['token'] as String;
      final token = await _storage.read(key: 'submitted_purchase') ?? saved;
      if (token != null) await _refresh(token);
    } catch (_) {
      // Temporary outages preserve an unexpired verified grant.
    }
  }

  Future<String> _deviceBinding() async {
    try {
      return await (_binding ??= _loadBinding());
    } catch (_) {
      _binding = null;
      rethrow;
    }
  }

  Future<String> _loadBinding() async {
    final stored = await _storage.read(key: 'purchase_binding');
    if (stored != null) return stored;
    final random = Random.secure();
    final fresh = base64UrlEncode(
      List.generate(32, (_) => random.nextInt(256)),
    ).replaceAll('=', '');
    await _storage.write(key: 'purchase_binding', value: fresh);
    return fresh;
  }

  Future<bool> _accept(String token, String payload, String signature) async {
    final key = SimplePublicKey(
      base64Url.decode(base64Url.normalize(verificationKey)),
      type: KeyPairType.ed25519,
    );
    final valid = await Ed25519().verify(
      utf8.encode(payload),
      signature: Signature(
        base64Url.decode(base64Url.normalize(signature)),
        publicKey: key,
      ),
    );
    if (!valid) return false;
    final data = jsonDecode(payload) as Map<String, dynamic>;
    final now = DateTime.now();
    final issued = DateTime.fromMillisecondsSinceEpoch(data['issued'] as int);
    final expiry = DateTime.fromMillisecondsSinceEpoch(data['expires'] as int);
    if (data['aud'] != packageName ||
        data['product'] != productId ||
        data['binding'] != await _deviceBinding() ||
        data['tokenDigest'] != sha256.convert(utf8.encode(token)).toString() ||
        issued.isAfter(now.add(const Duration(minutes: 5))) ||
        !expiry.isAfter(now) ||
        expiry.difference(issued) > const Duration(days: 30)) {
      return false;
    }
    _expires = expiry;
    _expiryTimer?.cancel();
    _expiryTimer = Timer(expiry.difference(now), notifyListeners);
    notifyListeners();
    return true;
  }

  Future<bool> _verify(String token) async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await http
          .postUrl(Uri.parse(verificationUrl))
          .timeout(const Duration(seconds: 12));
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      request.write(
        jsonEncode({
          'token': token,
          'binding': await _deviceBinding(),
          'packageName': packageName,
          'productId': productId,
        }),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      if (response.statusCode != 200) return false;
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 12))) {
        if (bytes.length + chunk.length > 8192) return false;
        bytes.addAll(chunk);
      }
      final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (data['status'] == 'revoked') {
        final previous = await _storage.read(key: 'verified_purchase');
        if (previous != null &&
            (jsonDecode(previous) as Map)['token'] == token) {
          _expires = null;
          _expiryTimer?.cancel();
          await _storage.delete(key: 'verified_purchase');
          notifyListeners();
        }
        if (await _storage.read(key: 'submitted_purchase') == token) {
          await _storage.delete(key: 'submitted_purchase');
        }
        return false;
      }
      if (data['status'] != 'purchased') return false;
      final accepted = await _accept(
        token,
        data['payload'] as String,
        data['signature'] as String,
      );
      if (accepted) {
        await _storage.write(
          key: 'verified_purchase',
          value: jsonEncode({...data, 'token': token}),
        );
        await _storage.delete(key: 'submitted_purchase');
      }
      return accepted;
    } finally {
      http.close(force: true);
    }
  }

  Future<void> _refresh(String token) {
    _queue = _queue
        .then((_) async {
          await _verify(token);
        })
        .catchError((Object _) {});
    return _queue;
  }

  Future<void> _process(PurchaseDetails details) async {
    switch (details.status) {
      case PurchaseStatus.pending:
        _status('Payment is pending.');
      case PurchaseStatus.canceled:
        _status('Purchase cancelled.');
      case PurchaseStatus.error:
        _status(
          'Google Play could not complete the purchase. If you already own Pro, restore purchases.',
        );
      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        final token = details.verificationData.serverVerificationData;
        await _storage.write(key: 'submitted_purchase', value: token);
        if (await _verify(token)) {
          _status('Work Hours Tracker Pro is active.');
        } else {
          _status(
            'Purchase could not be verified. Restore purchases to retry.',
          );
        }
    }
  }

  Future<void> load() async {
    if (!enabled || loading) return;
    loading = true;
    notifyListeners();
    try {
      if (!await _client.isAvailable()) {
        message = 'Google Play is unavailable.';
        return;
      }
      final response = await _client.queryProductDetails({productId});
      product = response.productDetails.firstOrNull;
      if (product == null) {
        message = 'Pro is currently unavailable on Google Play.';
      }
    } catch (_) {
      message = 'Google Play pricing could not be loaded.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> buy() async {
    final item = product;
    if (item == null || busy || premium) return;
    busy = true;
    message = null;
    notifyListeners();
    try {
      if (!await _client.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: item),
      )) {
        _status('Google Play could not start the purchase.');
      }
    } catch (_) {
      _status('Google Play could not start the purchase.');
    }
  }

  Future<void> restore() async {
    if (!enabled || busy) return;
    busy = true;
    message = null;
    notifyListeners();
    try {
      await _client.restorePurchases().timeout(const Duration(seconds: 20));
      await _queue;
      if (busy) {
        _status(
          premium
              ? 'Work Hours Tracker Pro is active.'
              : 'Google Play has no verified Pro purchase on this account.',
        );
      }
    } catch (_) {
      _status('Purchases could not be restored.');
    }
  }

  void _status(String value) {
    busy = false;
    message = value;
    notifyListeners();
  }
}

final purchases = Purchases();
