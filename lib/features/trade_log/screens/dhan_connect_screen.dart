import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:tradebuddy/core/theme/app_theme.dart';
import 'package:tradebuddy/data/services/dhan_auth_service.dart';

// ── JavaScript injected on EVERY page start ───────────────────────────────────
// Hooks fetch + XHR before Dhan's React app runs so we capture the access-token
// header the moment their SPA makes any authenticated API call after login.
// When captured, calls DhanBridge.postMessage() to notify Flutter immediately.
const _interceptorJs = r"""
(function() {
  if (window._dhanInterceptorInstalled) return;
  window._dhanInterceptorInstalled = true;
  window._dhanToken = null;
  window._dhanClientId = null;

  function _capture(token, clientId) {
    if (window._dhanToken || !token || token.length < 20 || token === 'undefined') return;
    token = token.replace(/^Bearer\s+/i, '').trim();
    if (token.length < 20) return;
    window._dhanToken = token;
    window._dhanClientId = clientId || null;
    try {
      DhanBridge.postMessage(JSON.stringify({ token: token, clientId: clientId || null }));
    } catch(_) {}
  }

  function _readHeaders(headers) {
    if (!headers) return;
    let token = null, clientId = null;
    if (typeof headers.get === 'function') {
      token    = headers.get('access-token') || headers.get('authorization');
      clientId = headers.get('client-id')    || headers.get('dhan-client-id');
    } else if (typeof headers === 'object') {
      const lower = {};
      Object.keys(headers).forEach(k => { lower[k.toLowerCase()] = headers[k]; });
      token    = lower['access-token'] || lower['authorization'];
      clientId = lower['client-id']    || lower['dhan-client-id'] || lower['dhanclientid'];
    }
    if (token) _capture(token, clientId);
  }

  // ── Hook fetch ──────────────────────────────────────────────────────────────
  const _origFetch = window.fetch;
  window.fetch = function(resource, init) {
    try { if (init) _readHeaders(init.headers); } catch(_) {}
    return _origFetch.apply(this, arguments);
  };

  // ── Hook XMLHttpRequest ─────────────────────────────────────────────────────
  const _origSetReqHeader = XMLHttpRequest.prototype.setRequestHeader;
  const _xhrState = new WeakMap();
  XMLHttpRequest.prototype.setRequestHeader = function(name, value) {
    try {
      if (!_xhrState.has(this)) _xhrState.set(this, {});
      const s = _xhrState.get(this);
      const n = (name || '').toLowerCase();
      if (n === 'access-token')                          s.token    = value;
      if (n === 'client-id' || n === 'dhan-client-id')  s.clientId = value;
      if (s.token) _capture(s.token, s.clientId || null);
    } catch(_) {}
    return _origSetReqHeader.apply(this, arguments);
  };
})();
""";

// Quick JS to read whatever the interceptor captured so far (polling fallback)
const _readCapturedJs = r"""
JSON.stringify({ token: window._dhanToken || null, clientId: window._dhanClientId || null })
""";

// ─────────────────────────────────────────────────────────────────────────────

enum _Step { landing, webview, success }

class DhanConnectScreen extends StatefulWidget {
  const DhanConnectScreen({super.key});

  @override
  State<DhanConnectScreen> createState() => _DhanConnectScreenState();
}

class _DhanConnectScreenState extends State<DhanConnectScreen> {
  _Step _step = _Step.landing;
  WebViewController? _webCtrl;
  bool _connecting = false;
  String? _error;
  bool _tokenSaved = false;

  // ── Start login ─────────────────────────────────────────────────────────────

  void _startLogin() {
    _tokenSaved = false;

    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      // Desktop UA → Dhan serves the full web app instead of "download the app" page
      ..setUserAgent(
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
        'AppleWebKit/537.36 (KHTML, like Gecko) '
        'Chrome/124.0.0.0 Safari/537.36',
      )
      // Channel Dhan's own app will unknowingly call when it makes API requests
      ..addJavaScriptChannel('DhanBridge', onMessageReceived: _onBridgeMessage)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) => _inject(), // inject as early as possible
        onPageFinished: (url) => _onPageFinished(url),
        onWebResourceError: (err) {
          if ((err.isForMainFrame ?? false) && mounted &&
              _step == _Step.webview && !_connecting) {
            setState(() => _error = 'Could not reach Dhan. Check your internet connection.');
          }
        },
      ))
      ..loadRequest(Uri.parse('https://login.dhan.co'));

    setState(() {
      _webCtrl = ctrl;
      _step = _Step.webview;
      _error = null;
      _connecting = false;
    });
  }

  // ── JS injection ────────────────────────────────────────────────────────────

  Future<void> _inject() async {
    try {
      await _webCtrl?.runJavaScript(_interceptorJs);
    } catch (_) {}
  }

  // ── Bridge message — fired when Dhan's app makes its first authenticated call

  void _onBridgeMessage(JavaScriptMessage msg) {
    if (_tokenSaved || !mounted || _step != _Step.webview) return;
    try {
      final payload = json.decode(msg.message) as Map<String, dynamic>;
      final token = payload['token']?.toString();
      if (token != null && token.isNotEmpty && token != 'null') {
        _saveAndAdvance(token, payload['clientId']?.toString());
      }
    } catch (_) {}
  }

  // ── Page finished — re-inject + poll as fallback ────────────────────────────

  Future<void> _onPageFinished(String url) async {
    if (!mounted || _step != _Step.webview || _tokenSaved) return;

    // Re-inject interceptor after each navigation (covers multi-step login flows)
    await _inject();

    // Only poll once the user has moved past the login page
    final host = Uri.tryParse(url)?.host ?? '';
    final postLogin = host.contains('web.dhan.co') ||
        (host.contains('dhan.co') &&
            !url.contains('login') &&
            !url.contains('auth') &&
            !url.contains('signup') &&
            !url.contains('register'));

    if (!postLogin) return;

    // SPA needs a moment to boot and make its first authenticated API call.
    // The bridge listener handles the instant case; poll covers slower devices.
    for (int attempt = 0; attempt < 6; attempt++) {
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted || _step != _Step.webview || _tokenSaved) return;

      try {
        final raw = await _webCtrl!.runJavaScriptReturningResult(_readCapturedJs);
        final payload = json.decode(_unwrap(raw)) as Map<String, dynamic>;
        final token = payload['token']?.toString();
        if (token != null && token.isNotEmpty && token != 'null') {
          _saveAndAdvance(token, payload['clientId']?.toString());
          return;
        }
      } catch (_) {}
    }

    // 12 seconds passed after reaching the dashboard with no token — show help
    if (mounted && _step == _Step.webview && !_tokenSaved && !_connecting) {
      setState(() => _error =
          'Couldn\'t read your session automatically after login. '
          'Please scroll or tap anything on the Dhan page, then wait a moment.');
    }
  }

  // ── Save session + advance ──────────────────────────────────────────────────

  Future<void> _saveAndAdvance(String token, String? rawClientId) async {
    if (_tokenSaved) return;
    _tokenSaved = true;

    if (!mounted) return;
    setState(() => _connecting = true);

    final parsed = DhanAuthService.parseJsPayload({
      'token': token,
      'clientId': rawClientId,
    });

    await DhanAuthService.saveSession(
      accessToken: parsed['token'] ?? token,
      clientId: parsed['clientId'],
      userName: parsed['userName'],
    );

    if (mounted) {
      setState(() {
        _step = _Step.success;
        _connecting = false;
        _webCtrl = null;
      });
    }
  }

  String _unwrap(Object raw) {
    String s = raw.toString();
    if (s.startsWith('"') && s.endsWith('"')) {
      try {
        final inner = json.decode(s);
        if (inner is String) return inner;
      } catch (_) {}
    }
    return s;
  }

  // ── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_step) {
          _Step.landing => 'Connect Dhan',
          _Step.webview => _connecting ? 'Connecting…' : 'Dhan Login',
          _Step.success => 'Connected',
        }),
        leading: switch (_step) {
          _Step.webview => IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => setState(() {
                _webCtrl = null;
                _step = _Step.landing;
                _error = null;
                _tokenSaved = false;
              }),
            ),
          _ => IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => context.pop(),
            ),
        },
      ),
      body: switch (_step) {
        _Step.landing => _LandingView(error: _error, onConnect: _startLogin),
        _Step.webview => _WebViewStage(
            webCtrl: _webCtrl!,
            connecting: _connecting,
            error: _error,
            onRetry: _startLogin,
          ),
        _Step.success => _SuccessView(
            onImport: () => context.pushReplacement('/dhan-import'),
          ),
      },
    );
  }
}

// ── Landing ───────────────────────────────────────────────────────────────────

class _LandingView extends StatelessWidget {
  final String? error;
  final VoidCallback onConnect;

  const _LandingView({this.error, required this.onConnect});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primary.withValues(alpha: 0.12),
                  AppTheme.primary.withValues(alpha: 0.04),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(Ds.rXl),
              border: Border.all(color: AppTheme.primary.withValues(alpha: 0.2)),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.account_balance_rounded,
                      color: AppTheme.primary, size: 32),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Connect your Dhan account',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 20,
                      letterSpacing: -0.5),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Login with your Dhan credentials once — we\'ll fetch '
                  'your closed trades automatically every day.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppTheme.textSecondary, fontSize: 13, height: 1.5),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),
          const Text('How it works',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 14),
          _FeatureRow(
            icon: Icons.lock_rounded,
            title: 'Secure login',
            subtitle:
                'You log into Dhan directly — we never see your password.',
          ),
          _FeatureRow(
            icon: Icons.sync_rounded,
            title: 'Auto-import',
            subtitle:
                'Closed trades appear instantly — no CSV, no copy-paste.',
          ),
          _FeatureRow(
            icon: Icons.shield_rounded,
            title: 'Private by design',
            subtitle: 'Session stored in your phone\'s secure enclave.',
          ),

          if (error != null) ...[
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.loss.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(Ds.rMd),
                border:
                    Border.all(color: AppTheme.loss.withValues(alpha: 0.25)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.error_outline, color: AppTheme.loss, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(error!,
                        style: const TextStyle(
                            color: AppTheme.loss, fontSize: 13, height: 1.4)),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 28),
          ElevatedButton.icon(
            onPressed: onConnect,
            icon: const Icon(Icons.open_in_browser_rounded, size: 20),
            label: const Text('Login with Dhan'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              'Opens Dhan\'s official login page',
              style: TextStyle(
                  color: AppTheme.textSecondary.withValues(alpha: 0.6),
                  fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _FeatureRow(
      {required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(Ds.rMd),
            ),
            child: Icon(icon, color: AppTheme.primary, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                        height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── WebView stage ─────────────────────────────────────────────────────────────

class _WebViewStage extends StatelessWidget {
  final WebViewController webCtrl;
  final bool connecting;
  final String? error;
  final VoidCallback onRetry;

  const _WebViewStage({
    required this.webCtrl,
    required this.connecting,
    this.error,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        WebViewWidget(controller: webCtrl),

        // Full overlay during automatic connection (token found, saving)
        if (connecting)
          Container(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  Text('Connecting your account…',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 16)),
                  SizedBox(height: 6),
                  Text('Reading session securely',
                      style: TextStyle(
                          color: AppTheme.textSecondary, fontSize: 13)),
                ],
              ),
            ),
          ),

        // Non-blocking error banner at bottom — WebView stays visible so
        // user can interact with the page (scroll, tap) to trigger API calls
        if (!connecting && error != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(Ds.rLg),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Colors.white70, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      error!,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 12, height: 1.4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: onRetry,
                    child: const Text('Retry',
                        style: TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── Success ───────────────────────────────────────────────────────────────────

class _SuccessView extends StatelessWidget {
  final VoidCallback onImport;
  const _SuccessView({required this.onImport});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.profit.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_rounded,
                  color: AppTheme.profit, size: 56),
            ),
            const SizedBox(height: 24),
            const Text(
              'Dhan connected!',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  letterSpacing: -0.5),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your account is linked. Import today\'s trades now.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: onImport,
              icon: const Icon(Icons.download_rounded, size: 20),
              label: const Text('Import Today\'s Trades'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.pop(),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
              ),
              child: const Text('Do this later'),
            ),
          ],
        ),
      ),
    );
  }
}
