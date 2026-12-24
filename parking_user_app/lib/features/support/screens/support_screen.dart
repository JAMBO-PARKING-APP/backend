import 'package:flutter/material.dart';
import 'package:parking_user_app/core/api_client.dart';
import 'package:parking_user_app/core/localizations.dart';

class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final ApiClient _api = ApiClient();
  List<Map<String, dynamic>> _articles = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _api.get('user/help/');
      final dynamic payload = response.data;
      final List<dynamic> list;
      if (payload is List) {
        list = payload;
      } else if (payload is Map && payload['items'] is List) {
        list = payload['items'] as List<dynamic>;
      } else {
        throw const FormatException('The help response was invalid.');
      }
      if (!mounted) return;
      setState(() {
        _articles = list
            .whereType<Map>()
            .map((article) => article.cast<String, dynamic>())
            .toList(growable: false);
      });
    } catch (error) {
      debugPrint('Could not load help articles: $error');
      if (mounted) {
        setState(() => _error = AppLocalizations.of(context).helpLoadFailed);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.helpAndSupport)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!),
                  TextButton(onPressed: _load, child: Text(l10n.retry)),
                ],
              ),
            )
          : _articles.isEmpty
          ? Center(child: Text(l10n.noHelpArticles))
          : ListView.builder(
              itemCount: _articles.length,
              itemBuilder: (context, index) {
                final article = _articles[index];
                return ExpansionTile(
                  title: Text(
                    (article['question'] ??
                            article['title'] ??
                            l10n.helpArticleFallback)
                        .toString(),
                  ),
                  childrenPadding: const EdgeInsets.all(16),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        (article['answer'] ??
                                article['content'] ??
                                article['description'] ??
                                '')
                            .toString(),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
