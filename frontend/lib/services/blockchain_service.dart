import 'package:http/http.dart';
import 'package:web3dart/web3dart.dart';

class BlockchainService {
  final String rpcUrl;
  final String privateKey; // clé privée de test

  late final Web3Client _client;
  late final EthPrivateKey _credentials;
  late final EthereumAddress _sender;

  BlockchainService({
    required this.rpcUrl,
    required this.privateKey,
  }) {
    _client = Web3Client(rpcUrl, Client());
    _credentials = EthPrivateKey.fromHex(privateKey);
    _sender = _credentials.address;
    print('BlockchainService INIT, sender: $_sender'); // debug
  }

  Future<String> sendHalfPayment({
    required String toAddressHex,
    required BigInt totalAmountWei,
  }) async {
    final halfAmountWei = totalAmountWei ~/ BigInt.from(2);
    final to = EthereumAddress.fromHex(toAddressHex);

    print('sendHalfPayment -> from: $_sender');           // debug
    print('sendHalfPayment -> to: $to');                  // debug
    print('sendHalfPayment -> total: $totalAmountWei');   // debug
    print('sendHalfPayment -> half:  $halfAmountWei');    // debug

    final txHash = await _client.sendTransaction(
      _credentials,
      Transaction(
        to: to,
        value: EtherAmount.inWei(halfAmountWei),
      ),
      chainId: 11155111, // Sepolia
    );

    print('sendHalfPayment -> txHash: $txHash');          // debug
    return txHash;
  }

  Future<void> dispose() async {
    await _client.dispose();
    print('BlockchainService DISPOSE'); // debug
  }
}
