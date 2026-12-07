import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../engine/search/global_search_service.dart';

/// Spotlight-style fast global search dialog shared by Home and Editor.
class GlobalSearchPalette extends StatefulWidget {
  final GlobalSearchController controller;
  final SearchScope initialScope;
  final ValueChanged<GlobalSearchHit> onSelected;
  final bool inEditor;

  const GlobalSearchPalette({
    super.key,
    required this.controller,
    required this.onSelected,
    this.initialScope = SearchScope.all,
    this.inEditor = false,
  });

  static Future<void> show(
    BuildContext context, {
    required GlobalSearchController controller,
    required ValueChanged<GlobalSearchHit> onSelected,
    SearchScope initialScope = SearchScope.all,
    bool inEditor = false,
  }) {
    controller.setScope(initialScope);
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => GlobalSearchPalette(
        controller: controller,
        onSelected: onSelected,
        initialScope: initialScope,
        inEditor: inEditor,
      ),
    );
  }

  @override
  State<GlobalSearchPalette> createState() => _GlobalSearchPaletteState();
}

class _GlobalSearchPaletteState extends State<GlobalSearchPalette> {
  final TextEditingController _queryController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onResultsChanged);
    if (widget.controller.query.isNotEmpty) {
      _queryController.text = widget.controller.query;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onResultsChanged);
    _queryController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onResultsChanged() {
    if (!mounted) return;
    setState(() {
      if (_activeIndex >= widget.controller.results.length) {
        _activeIndex = 0;
      }
    });
  }

  KeyEventResult _handleSearchKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final results = widget.controller.results;
    if (event.logicalKey == LogicalKeyboardKey.arrowDown && results.isNotEmpty) {
      setState(() => _activeIndex = (_activeIndex + 1) % results.length);
      _scrollToActive();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp && results.isNotEmpty) {
      setState(
        () => _activeIndex =
            (_activeIndex - 1 + results.length) % results.length,
      );
      _scrollToActive();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (results.isNotEmpty && _activeIndex < results.length) {
        _select(results[_activeIndex]);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _scrollToActive() {
    if (!_scrollController.hasClients) return;
    const itemExtent = 68.0;
    final target = (_activeIndex * itemExtent)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
    );
  }

  void _select(GlobalSearchHit hit) {
    Navigator.of(context).pop();
    widget.onSelected(hit);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final size = MediaQuery.sizeOf(context);
    final results = widget.controller.results;
    final hasQuery = widget.controller.query.trim().isNotEmpty;
    final scopes = SearchScope.values
        .where((s) => widget.inEditor || s != SearchScope.elements)
        .toList();

    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: EdgeInsets.only(
        top: size.height * 0.09,
        left: 16,
        right: 16,
        bottom: 16,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: size.height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Focus(
                onKeyEvent: _handleSearchKey,
                child: TextField(
                  key: const ValueKey('global-search-input'),
                  controller: _queryController,
                  autofocus: true,
                  onChanged: (v) {
                    _activeIndex = 0;
                    widget.controller.setQuery(v);
                  },
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    prefixIcon: Icon(Icons.search, color: colors.primary),
                    hintText: widget.initialScope == SearchScope.elements
                        ? 'ابحث في نصوص وعناصر الكتاب الحالي… (Ctrl+F)'
                        : 'ابحث في المشاريع، النماذج، العبارات، المرفقات… (Ctrl+K)',
                    suffixIcon: hasQuery
                        ? IconButton(
                            tooltip: 'مسح',
                            icon: const Icon(Icons.clear, size: 19),
                            onPressed: () {
                              _queryController.clear();
                              _activeIndex = 0;
                              widget.controller.setQuery('', immediate: true);
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: scopes.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  final scope = scopes[i];
                  return ChoiceChip(
                    label: Text(
                      scope.labelAr,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    selected: widget.controller.scope == scope,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      _activeIndex = 0;
                      widget.controller.setScope(scope);
                    },
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: !hasQuery
                  ? _buildIdleState(colors)
                  : results.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Text(
                              'لا توجد نتائج مطابقة لـ "${widget.controller.query}"',
                              style: TextStyle(color: colors.secondaryText),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.builder(
                          key: const ValueKey('global-search-results'),
                          controller: _scrollController,
                          itemCount: results.length,
                          itemExtent: 68,
                          itemBuilder: (context, index) {
                            final hit = results[index];
                            return _ResultTile(
                              hit: hit,
                              selected: index == _activeIndex,
                              onTap: () => _select(hit),
                            );
                          },
                        ),
            ),
            Container(
              width: double.infinity,
              color: colors.subtleFill,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              child: Text(
                hasQuery
                    ? '${results.length} نتيجة • ↑↓ للتنقل • Enter للفتح • Esc للإغلاق'
                    : 'يدعم البحث العربي دون تشكيل أو همزات (أ/إ/آ) • يعمل دون إنترنت',
                style: TextStyle(fontSize: 11, color: colors.secondaryText),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIdleState(AppThemeColors colors) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.manage_search_outlined, size: 44, color: colors.primary),
          const SizedBox(height: 10),
          const Text(
            'اكتب كلمة أو رقم كتاب أو اسم جهة أو جزءاً من المتن',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'فهرس فوري في الذاكرة يغطي ${widget.controller.index.entryCount} عنصراً قابلاً للبحث',
            style: TextStyle(fontSize: 11.5, color: colors.secondaryText),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final GlobalSearchHit hit;
  final bool selected;
  final VoidCallback onTap;

  const _ResultTile({
    required this.hit,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (icon, color) = switch (hit.kind) {
      SearchResultKind.project => (Icons.folder_outlined, colors.primary),
      SearchResultKind.element =>
        (Icons.text_snippet_outlined, Colors.teal.shade700),
      SearchResultKind.template =>
        (Icons.auto_awesome_mosaic_outlined, Colors.indigo.shade600),
      SearchResultKind.phrase =>
        (Icons.format_quote_outlined, Colors.amber.shade800),
      SearchResultKind.attachment =>
        (Icons.attach_file, Colors.deepOrange.shade700),
    };

    return Material(
      color: selected ? colors.primary.withValues(alpha: 0.10) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      hit.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (hit.snippet != null)
                      _buildSnippet(context, hit.snippet!, colors)
                    else
                      Text(
                        hit.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.secondaryText,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(
                  hit.snippet != null
                      ? hit.subtitle
                      : switch (hit.kind) {
                          SearchResultKind.project => 'مشروع',
                          SearchResultKind.element => 'عنصر نصي',
                          SearchResultKind.template => 'نموذج رسمي',
                          SearchResultKind.phrase => 'عبارة جاهزة',
                          SearchResultKind.attachment => 'مرفق',
                        },
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: colors.secondaryText),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSnippet(
    BuildContext context,
    SearchSnippet snippet,
    AppThemeColors colors,
  ) {
    final base = TextStyle(fontSize: 11.5, color: colors.secondaryText);
    if (snippet.highlightEnd <= snippet.highlightStart) {
      return Text(
        snippet.text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: base,
      );
    }
    final start = snippet.highlightStart.clamp(0, snippet.text.length);
    final end = snippet.highlightEnd.clamp(start, snippet.text.length);
    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: base,
        children: [
          TextSpan(text: snippet.text.substring(0, start)),
          TextSpan(
            text: snippet.text.substring(start, end),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: colors.primary,
              backgroundColor: colors.accent.withValues(alpha: 0.22),
            ),
          ),
          TextSpan(text: snippet.text.substring(end)),
        ],
      ),
    );
  }
}
