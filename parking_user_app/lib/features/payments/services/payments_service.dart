import 'package:parking_user_app/core/api_client.dart';
import 'package:parking_user_app/features/payments/models/transaction_model.dart';
import 'package:dio/dio.dart';

class PaymentsService {
  final ApiClient _api = ApiClient();

  Future<PaymentSummaryModel> getSummary() async {
    final response = await _api.get('user/payments/summary/');
    return PaymentSummaryModel.fromJson(
      (response.data as Map).cast<String, dynamic>(),
    );
  }

  Future<List<TransactionModel>> getTransactions() async {
    final response = await _api.get('user/transactions/');
    return _parseList(
      response.data,
    ).map(TransactionModel.fromJson).toList(growable: false);
  }

  Future<List<InvoiceModel>> getInvoices() async {
    final response = await _api.get('user/invoices/');
    return _parseList(
      response.data,
    ).map(InvoiceModel.fromJson).toList(growable: false);
  }

  Future<List<PaymentMethodModel>> getMethods() async {
    final response = await _api.get('user/payments/methods/');
    return _parseList(
      response.data,
    ).map(PaymentMethodModel.fromJson).toList(growable: false);
  }

  Future<void> setDefaultMethod(String methodId) async {
    await _api.post('user/payments/methods/$methodId/set-default/', data: {});
  }

  Future<void> removeMethod(String methodId) async {
    await _api.delete('user/payments/methods/$methodId/');
  }

  Future<DownloadedInvoice> downloadInvoice(String transactionId) async {
    final response = await _api.getBytes(
      'payments/invoices/$transactionId/download/',
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('The invoice download was empty.');
    }

    final disposition = response.headers.value('content-disposition');
    final filename =
        RegExp(
          r'filename="?([^";]+)"?',
        ).firstMatch(disposition ?? '')?.group(1) ??
        'parking-invoice-$transactionId.html';
    return DownloadedInvoice(
      bytes: bytes,
      filename: filename,
      mimeType:
          response.headers.value(Headers.contentTypeHeader) ??
          'application/octet-stream',
    );
  }

  Future<WalletTopUpResult> topUpWallet(double amount) async {
    final response = await _api.post(
      'user/wallet/topup/',
      data: {'amount': amount, 'description': 'Mobile app wallet top-up'},
    );
    final body = (response.data as Map).cast<String, dynamic>();
    return WalletTopUpResult(
      success: body['success'] == true,
      redirectUrl: body['redirect_url']?.toString(),
      message: (body['message'] ?? body['error'])?.toString(),
    );
  }

  List<Map<String, dynamic>> _parseList(dynamic payload) {
    final dynamic list;
    if (payload is List) {
      list = payload;
    } else if (payload is Map && payload['results'] is List) {
      list = payload['results'];
    } else {
      throw const FormatException(
        'The payment service returned an invalid list.',
      );
    }
    return (list as List)
        .whereType<Map>()
        .map((item) => item.cast<String, dynamic>())
        .toList(growable: false);
  }
}

class PaymentSummaryModel {
  final double totalPaid;
  final double pendingAmount;
  final double unpaidViolations;
  final int transactionCount;

  const PaymentSummaryModel({
    required this.totalPaid,
    required this.pendingAmount,
    required this.unpaidViolations,
    required this.transactionCount,
  });

  factory PaymentSummaryModel.fromJson(Map<String, dynamic> json) =>
      PaymentSummaryModel(
        totalPaid: _number(json['total_paid']),
        pendingAmount: _number(json['pending_amount']),
        unpaidViolations: _number(json['unpaid_violations']),
        transactionCount: _number(json['transaction_count']).toInt(),
      );
}

class InvoiceModel {
  final String invoiceNumber;
  final DateTime createdAt;
  final String transactionId;
  final String transactionStatus;

  const InvoiceModel({
    required this.invoiceNumber,
    required this.createdAt,
    required this.transactionId,
    required this.transactionStatus,
  });

  factory InvoiceModel.fromJson(Map<String, dynamic> json) => InvoiceModel(
    invoiceNumber: (json['invoice_number'] ?? json['id'] ?? '').toString(),
    createdAt:
        DateTime.tryParse(json['created_at']?.toString() ?? '') ??
        DateTime.now(),
    transactionId: json['transaction_id']?.toString() ?? '',
    transactionStatus: json['transaction_status']?.toString() ?? '',
  );
}

class PaymentMethodModel {
  final String id;
  final String label;
  final bool isDefault;
  final String gateway;

  const PaymentMethodModel({
    required this.id,
    required this.label,
    required this.isDefault,
    required this.gateway,
  });

  factory PaymentMethodModel.fromJson(Map<String, dynamic> json) {
    final brand = json['card_brand']?.toString();
    final lastFour = json['card_last_four']?.toString();
    final label =
        json['display_name'] ??
        json['name'] ??
        json['payment_method'] ??
        (brand == null
            ? 'Payment method'
            : '$brand${lastFour == null ? '' : ' **** $lastFour'}');
    return PaymentMethodModel(
      id: json['id']?.toString() ?? '',
      label: label.toString(),
      isDefault: json['is_default'] == true,
      gateway: json['gateway']?.toString() ?? '',
    );
  }
}

class DownloadedInvoice {
  final List<int> bytes;
  final String filename;
  final String mimeType;

  const DownloadedInvoice({
    required this.bytes,
    required this.filename,
    required this.mimeType,
  });
}

class WalletTopUpResult {
  final bool success;
  final String? redirectUrl;
  final String? message;

  const WalletTopUpResult({
    required this.success,
    this.redirectUrl,
    this.message,
  });
}

double _number(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}
