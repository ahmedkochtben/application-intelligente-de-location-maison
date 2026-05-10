import 'package:flutter/material.dart';
import 'package:walletconnect_flutter_v2/walletconnect_flutter_v2.dart';
import '../utils/url_utils.dart';
class WalletProvider with ChangeNotifier {
  Web3App? _wcClient;
  String? _address;
  Uri? _lastUri;

  String? get address => _address;
  bool get isConnected => _address != null;
  Web3App? get web3App => _wcClient;
  Uri? get lastUri => _lastUri;

  /// Initialisation du client WalletConnect
  Future<void> init() async {
    if (_wcClient != null) return;

    _wcClient = await Web3App.createInstance(
      projectId: '94f0513bd45f551286449de67acccc17',
      relayUrl: 'wss://relay.walletconnect.com',
      metadata: const PairingMetadata(
        name: 'HouseRentalApp',
        description: 'Location de maisons avec paiement Web3',
        url: 'https://example.com',
        icons: ['https://example.com/icon.png'],
      ),
    );

    // Logs des sessions au démarrage
    final existing = _wcClient!.sessions.getAll();
    debugPrint('WalletProvider init, sessions: ${existing.length}');

    // Abonnement global aux events de session
    _wcClient!.onSessionConnect.subscribe((SessionConnect? event) {
      debugPrint('=== onSessionConnect (global) event: $event');
      if (event == null) return;

      final ns = event.session.namespaces['eip155'];
      if (ns != null && ns.accounts.isNotEmpty) {
        final parts = ns.accounts.first.split(':'); // eip155:1:0x...
        if (parts.length == 3) {
          _address = parts[2];
          debugPrint('Wallet connecté: $_address');
          debugPrint(
            'SESSIONS COUNT: ${_wcClient!.sessions.getAll().length}',
          );
          notifyListeners();
        }
      }
    });

    _wcClient!.onSessionDelete.subscribe((SessionDelete? event) {
      debugPrint('=== onSessionDelete event: $event');
      _address = null;
      _lastUri = null;
      notifyListeners();
    });
  }

  /// Demander une connexion de wallet et retourner l’URI pour le QR code
  Future<Uri?> connectWallet() async {
    if (_wcClient == null) {
      await init();
    }
    final wc = _wcClient!;

    try {
      debugPrint(
        '=== connectWallet called, current sessions: ${wc.sessions.getAll().length}',
      );

      final connectResponse = await wc.connect(
        requiredNamespaces: {
          'eip155': const RequiredNamespace(
            // Pour test Sepolia, mets: ['eip155:11155111']
            chains: ['eip155:1'], // Ethereum mainnet (change plus tard si besoin)
            methods: ['eth_sendTransaction', 'personal_sign'],
            events: ['accountsChanged', 'chainChanged'],
          ),
        },
      );

      _lastUri = connectResponse.uri;
      debugPrint('WalletConnect URI: $_lastUri');
      notifyListeners();

      return _lastUri;
    } catch (e) {
      debugPrint('Erreur connectWallet: $e');
      return null;
    }
  }

  /// Vrai/faux : y a‑t‑il au moins une session active ?
  bool get hasActiveSession {
    if (_wcClient == null) return false;
    return _wcClient!.sessions.getAll().isNotEmpty;
  }

  /// Récupérer la session WalletConnect active (pratique pour eth_sendTransaction)
  SessionData? get activeSession {
    if (_wcClient == null) return null;
    final sessions = _wcClient!.sessions.getAll();
    if (sessions.isEmpty) return null;
    return sessions.first;
  }

  /// Envoyer une transaction ETH simple via WalletConnect (MetaMask)
  /// - toAddress : adresse de destination (contrat ou wallet)
  /// - amountWei : montant en wei (BigInt)
  /// - chainId   : ex 'eip155:1' (mainnet) ou 'eip155:11155111' (Sepolia)
  Future<String?> sendEthTransaction({
    required String toAddress,
    required BigInt amountWei,
    String chainId = 'eip155:1',
  }) async {
    if (_wcClient == null || !hasActiveSession || _address == null) {
      debugPrint('sendEthTransaction -> pas de session ou pas d\'adresse');
      return null;
    }

    final wc = _wcClient!;
    final session = activeSession!;
    final from = _address!;

    final tx = {
      'from': from,
      'to': toAddress,
      'value': '0x${amountWei.toRadixString(16)}',
    };

    debugPrint(
      'WC TX from=$from to=$toAddress value=0x${amountWei.toRadixString(16)}',
    );

    try {
      final result = await wc.request(
        topic: session.topic,
        chainId: chainId,
        request: SessionRequestParams(
          method: 'eth_sendTransaction',
          params: [tx],
        ),
      );

      debugPrint('sendEthTransaction -> result raw: $result');

      final txHash = result as String?;
      debugPrint('sendEthTransaction -> txHash: $txHash');
      return txHash;
    } catch (e, st) {
      debugPrint('Erreur sendEthTransaction: $e');
      debugPrint('Stack: $st');
      return null;
    }
  }

  /// Déconnexion de toutes les sessions WalletConnect
  Future<void> disconnect() async {
    if (_wcClient != null) {
      final sessions = _wcClient!.sessions.getAll();
      for (final s in sessions) {
        await _wcClient!.disconnectSession(
          topic: s.topic,
          reason: Errors.getSdkError(Errors.USER_DISCONNECTED),
        );
      }
      _address = null;
      _lastUri = null;
      notifyListeners();
    }
  }
}