import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:parking_user_app/core/app_theme.dart';
import 'package:parking_user_app/core/localizations.dart';
import 'package:parking_user_app/features/payments/models/transaction_model.dart';
import 'package:parking_user_app/features/payments/providers/wallet_provider.dart';
import 'package:parking_user_app/features/payments/services/payments_service.dart';
import 'package:provider/provider.dart';
import 'package:parking_user_app/features/payments/screens/payment_webview_screen.dart';
import 'package:parking_user_app/core/dialog_helper.dart';
import 'package:share_plus/share_plus.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final PaymentsService _paymentsService = PaymentsService();
  PaymentSummaryModel? _summary;
  List<TransactionModel> _transactions = const [];
  List<InvoiceModel> _invoices = const [];
  List<PaymentMethodModel> _methods = const [];
  bool _loadingExtras = false;
  String? _extrasError;
  final Set<String> _downloadingInvoices = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (mounted) {
      setState(() {
        _loadingExtras = true;
        _extrasError = null;
      });
    }
    try {
      await context.read<WalletProvider>().loadWallet();
      if (!mounted) return;
      final results = await Future.wait<dynamic>([
        _paymentsService.getSummary(),
        _paymentsService.getTransactions(),
        _paymentsService.getInvoices(),
        _paymentsService.getMethods(),
      ]);
      setState(() {
        _summary = results[0] as PaymentSummaryModel;
        _transactions = results[1] as List<TransactionModel>;
        _invoices = results[2] as List<InvoiceModel>;
        _methods = results[3] as List<PaymentMethodModel>;
      });
    } catch (error) {
      if (mounted) {
        debugPrint('Unable to load payment details: $error');
        setState(
          () => _extrasError = AppLocalizations.of(
            context,
          ).paymentDetailsLoadFailed,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loadingExtras = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletProvider>();
    final l10n = AppLocalizations.of(context);
    final currencyFormat = NumberFormat.currency(
      locale: Localizations.localeOf(context).toLanguageTag(),
      name: wallet.currency,
      symbol: wallet.currencySymbol,
      decimalDigits: wallet.currency == 'UGX' ? 0 : 2,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.walletPayments)),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_extrasError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  _extrasError!,
                  style: const TextStyle(color: AppTheme.errorColor),
                ),
              ),
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppTheme.primaryDark,
                    AppTheme.primaryColor,
                    AppTheme.primarySoft,
                  ],
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.availableBalanceLabel,
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    currencyFormat.format(wallet.balance ?? 0),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _topUpWallet,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.accentColor,
                            foregroundColor: AppTheme.primaryDark,
                          ),
                          child: Text(l10n.topUpWallet),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _refresh,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white38),
                          ),
                          child: Text(l10n.refresh),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: _WalletMetric(
                    label: l10n.paidLabel,
                    value: currencyFormat.format(_summary?.totalPaid ?? 0),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _WalletMetric(
                    label: l10n.pendingLabel,
                    value: currencyFormat.format(_summary?.pendingAmount ?? 0),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _WalletMetric(
                    label: l10n.violationsDue,
                    value: currencyFormat.format(
                      _summary?.unpaidViolations ?? 0,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _WalletMetric(
                    label: l10n.transactions,
                    value: '${_summary?.transactionCount ?? 0}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _WalletSection(
              title: l10n.savedPaymentMethods,
              loading: _loadingExtras,
              child: _methods.isEmpty
                  ? Text(l10n.noSavedPaymentMethods)
                  : Column(
                      children: _methods
                          .map(
                            (method) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.credit_card_rounded),
                              title: Text(method.label),
                              onTap: method.isDefault
                                  ? null
                                  : () => _setDefaultMethod(method),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (method.isDefault)
                                    Chip(label: Text(l10n.defaultLabel))
                                  else
                                    TextButton(
                                      onPressed: () =>
                                          _setDefaultMethod(method),
                                      child: Text(l10n.setAsDefault),
                                    ),
                                  PopupMenuButton<String>(
                                    tooltip: l10n.removePaymentMethod,
                                    onSelected: (action) {
                                      if (action == 'remove') {
                                        _removeMethod(method);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      PopupMenuItem(
                                        value: 'remove',
                                        child: Text(l10n.removePaymentMethod),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
            ),
            const SizedBox(height: 18),
            _WalletSection(
              title: l10n.recentTransactions,
              loading: _loadingExtras,
              child: _transactions.isEmpty
                  ? Text(l10n.noTransactions)
                  : Column(
                      children: _transactions.take(5).map((transaction) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.receipt_long_rounded),
                          title: Text(l10n.statusLabel(transaction.status)),
                          subtitle: Text(
                            DateFormat(
                              'd MMM, HH:mm',
                              Localizations.localeOf(context).toLanguageTag(),
                            ).format(transaction.createdAt),
                          ),
                          trailing: Text(transaction.amount.toString()),
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 18),
            _WalletSection(
              title: l10n.invoices,
              loading: _loadingExtras,
              child: _invoices.isEmpty
                  ? Text(l10n.noInvoices)
                  : Column(
                      children: _invoices.take(4).map((invoice) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.file_copy_outlined),
                          title: Text(invoice.invoiceNumber),
                          subtitle: Text(
                            DateFormat(
                              'd MMM y',
                              Localizations.localeOf(context).toLanguageTag(),
                            ).format(invoice.createdAt),
                          ),
                          onTap:
                              _downloadingInvoices.contains(
                                invoice.transactionId,
                              )
                              ? null
                              : () => _downloadInvoice(invoice),
                          trailing: IconButton(
                            tooltip: l10n.downloadInvoice,
                            onPressed:
                                _downloadingInvoices.contains(
                                  invoice.transactionId,
                                )
                                ? null
                                : () => _downloadInvoice(invoice),
                            icon:
                                _downloadingInvoices.contains(
                                  invoice.transactionId,
                                )
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.download_rounded),
                          ),
                        );
                      }).toList(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setDefaultMethod(PaymentMethodModel method) async {
    final l10n = AppLocalizations.of(context);
    try {
      await _paymentsService.setDefaultMethod(method.id);
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.defaultPaymentUpdated)));
    } catch (error) {
      debugPrint('Failed to update the default payment method: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.paymentMethodUpdateFailed)));
    }
  }

  Future<void> _removeMethod(PaymentMethodModel method) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.removePaymentMethod),
        content: Text(l10n.removePaymentMethodPrompt(method.label)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.removePaymentMethod),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _paymentsService.removeMethod(method.id);
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.paymentMethodRemoved)));
    } catch (error) {
      debugPrint('Failed to remove payment method: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.paymentMethodRemoveFailed)));
    }
  }

  Future<void> _downloadInvoice(InvoiceModel invoice) async {
    final l10n = AppLocalizations.of(context);
    final originObject = context.findRenderObject();
    final shareOrigin = originObject is RenderBox
        ? originObject.localToGlobal(Offset.zero) & originObject.size
        : null;
    if (invoice.transactionId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.invoiceMissingDownloadReference)),
      );
      return;
    }
    setState(() => _downloadingInvoices.add(invoice.transactionId));
    try {
      final downloaded = await _paymentsService.downloadInvoice(
        invoice.transactionId,
      );
      if (!mounted) return;
      await Share.shareXFiles(
        [
          XFile.fromData(
            Uint8List.fromList(downloaded.bytes),
            mimeType: downloaded.mimeType,
            name: downloaded.filename,
          ),
        ],
        subject: invoice.invoiceNumber,
        text: l10n.saveInvoiceHint,
        sharePositionOrigin: shareOrigin,
      );
    } catch (error) {
      debugPrint('Failed to download invoice: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.invoiceDownloadFailed)));
    } finally {
      if (mounted) {
        setState(() => _downloadingInvoices.remove(invoice.transactionId));
      }
    }
  }

  Future<void> _topUpWallet() async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController();
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(l10n.topUpWallet),
            content: TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.amount,
                hintText: l10n.enterAmount,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () async {
                  final amount = double.tryParse(controller.text.trim());
                  if (amount == null || amount <= 0) return;
                  final response = await _paymentsService.topUpWallet(amount);
                  if (!mounted) return;
                  Navigator.of(context).pop();
                  if (response.redirectUrl != null) {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PaymentWebviewScreen(url: response.redirectUrl!),
                      ),
                    );
                    if (!mounted) return;
                    await _refresh();
                    if (!mounted) return;
                  }
                  if (response.success) {
                    DialogHelper.showSuccess(
                      context,
                      l10n.paymentInitiated,
                      l10n.topUpInitiated,
                    );
                  } else {
                    DialogHelper.showError(
                      context,
                      l10n.paymentFailed,
                      l10n.topUpFailed,
                    );
                  }
                },
                child: Text(l10n.continueLabel),
              ),
            ],
          );
        },
      );
    } finally {
      controller.dispose();
    }
  }
}

class _WalletMetric extends StatelessWidget {
  const _WalletMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _WalletSection extends StatelessWidget {
  const _WalletSection({
    required this.title,
    required this.loading,
    required this.child,
  });

  final String title;
  final bool loading;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else
            child,
        ],
      ),
    );
  }
}
