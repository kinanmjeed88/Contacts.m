import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../model/document.dart';
import '../model/references.dart';
import '../render/page_renderer.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  LetterDocument doc = LetterDocument();
  int pageIndex = 0;
  String? selected;
  ui.Image? background;
  int loadGeneration = 0;
  final transform = TransformationController();
  final List<String> undo = [], redo = [];
  LetterPage get page => doc.pages[pageIndex];
  LetterElement? get element {
    for (final e in page.elements) {
      if (e.id == selected) return e;
    }
    return null;
  }

  void snapshot() {
    undo.add(doc.encode());
    if (undo.length > 100) undo.removeAt(0);
    redo.clear();
  }

  void change(VoidCallback fn) {
    snapshot();
    setState(fn);
  }

  Future<void> loadBackground() async {
    final generation = ++loadGeneration;
    final path = page.background;
    if (path == null) {
      setState(() {
        background?.dispose();
        background = null;
      });
      return;
    }
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted || generation != loadGeneration) {
        frame.image.dispose();
        return;
      }
      setState(() {
        background?.dispose();
        background = frame.image;
      });
    } catch (e) {
      if (mounted) message('تعذر تحميل المرجع: $e');
    }
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<String?> pathDialog(String title, String hint) async {
    final c = TextEditingController();
    final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(title),
                content: TextField(
                    controller: c,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(hintText: hint)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('إلغاء')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, c.text.trim()),
                      child: const Text('متابعة'))
                ]));
    c.dispose();
    return result == null || result.isEmpty ? null : result;
  }

  Future<void> save() async {
    final path =
        await pathDialog('حفظ المشروع كملف JSON', 'C:\\Documents\\letter.json');
    if (path == null) return;
    try {
      final file = File(path);
      final temp = File('$path.tmp');
      await temp.writeAsString(doc.encode(), flush: true);
      await temp.rename(file.path);
      if (mounted) message('تم حفظ المشروع');
    } catch (e) {
      if (mounted) message('تعذر الحفظ: $e');
    }
  }

  Future<void> open() async {
    final path =
        await pathDialog('فتح مشروع JSON', 'C:\\Documents\\letter.json');
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.length() > 10000000)
        throw const FormatException('الملف كبير جداً');
      final loaded = LetterDocument.decode(await file.readAsString());
      snapshot();
      setState(() {
        doc = loaded;
        pageIndex = 0;
        selected = null;
      });
      await loadBackground();
    } catch (e) {
      if (mounted) message('تعذر فتح المشروع: $e');
    }
  }

  Future<void> export() async {
    final path = await pathDialog(
        'تصدير الصفحة الحالية PNG (دقة 3×)', 'C:\\Documents\\letter.png');
    if (path == null) return;
    try {
      final image = await PageRenderer.render(page, background, 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('تعذر ترميز الصورة');
      await File(path).writeAsBytes(data.buffer.asUint8List(), flush: true);
      if (mounted) message('تم تصدير الصفحة');
    } catch (e) {
      if (mounted) message('تعذر التصدير: $e');
    }
  }

  void history(bool back) {
    final from = back ? undo : redo, to = back ? redo : undo;
    if (from.isEmpty) return;
    to.add(doc.encode());
    setState(() {
      doc = LetterDocument.decode(from.removeLast());
      pageIndex = pageIndex.clamp(0, doc.pages.length - 1);
      selected = null;
    });
    loadBackground();
  }

  Future<void> chooseReference() async {
    final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
            title: const Text('الصور الأصلية'),
            content: SizedBox(
                width: 700,
                child: GridView.builder(
                    shrinkWrap: true,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 160, childAspectRatio: .65),
                    itemCount: references.length,
                    itemBuilder: (context, i) => InkWell(
                        onTap: () => Navigator.pop(context, references[i]),
                        child: Column(children: [
                          Expanded(
                              child: Image.asset(references[i],
                                  fit: BoxFit.contain)),
                          Text(references[i].substring(13),
                              style: const TextStyle(fontSize: 10))
                        ]))))));
    if (choice == null) return;
    final data = await rootBundle.load(choice);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    final ratio = frame.image.height / frame.image.width;
    frame.image.dispose();
    change(() {
      page.background = choice;
      page.height = page.width * ratio;
    });
    await loadBackground();
    if (mounted) message('الصورة مرجع مسطح؛ نصها الأصلي غير قابل للتحرير.');
  }

  @override
  void dispose() {
    loadGeneration++;
    background?.dispose();
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = element;
    return Scaffold(
        appBar: AppBar(title: const Text('محرر الكتب الرسمية'), actions: [
          IconButton(
              tooltip: 'فتح مشروع',
              onPressed: open,
              icon: const Icon(Icons.folder_open)),
          IconButton(
              tooltip: 'حفظ مشروع',
              onPressed: save,
              icon: const Icon(Icons.save_outlined)),
          IconButton(
              tooltip: 'تصدير PNG',
              onPressed: export,
              icon: const Icon(Icons.download)),
          IconButton(
              tooltip: 'تراجع',
              onPressed: undo.isEmpty ? null : () => history(true),
              icon: const Icon(Icons.undo)),
          IconButton(
              tooltip: 'إعادة',
              onPressed: redo.isEmpty ? null : () => history(false),
              icon: const Icon(Icons.redo)),
        ]),
        body: Column(children: [
          Material(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    TextButton.icon(
                        onPressed: () => change(() {
                              final n = DateTime.now()
                                  .microsecondsSinceEpoch
                                  .toString();
                              page.elements.add(LetterElement(id: n));
                              selected = n;
                            }),
                        icon: const Icon(Icons.text_fields),
                        label: const Text('إضافة نص')),
                    TextButton.icon(
                        onPressed: chooseReference,
                        icon: const Icon(Icons.image_outlined),
                        label: const Text('مرجع أصلي')),
                    TextButton.icon(
                        onPressed: () {
                          change(() {
                            doc.pages.add(LetterPage());
                            pageIndex = doc.pages.length - 1;
                            selected = null;
                          });
                          loadBackground();
                        },
                        icon: const Icon(Icons.note_add_outlined),
                        label: const Text('صفحة جديدة')),
                    IconButton(
                        tooltip: 'الصفحة السابقة',
                        onPressed: pageIndex > 0
                            ? () {
                                setState(() {
                                  pageIndex--;
                                  selected = null;
                                });
                                loadBackground();
                              }
                            : null,
                        icon: const Icon(Icons.chevron_right)),
                    Text('${pageIndex + 1} / ${doc.pages.length}'),
                    IconButton(
                        tooltip: 'الصفحة التالية',
                        onPressed: pageIndex + 1 < doc.pages.length
                            ? () {
                                setState(() {
                                  pageIndex++;
                                  selected = null;
                                });
                                loadBackground();
                              }
                            : null,
                        icon: const Icon(Icons.chevron_left)),
                    IconButton(
                        tooltip: 'تكبير',
                        onPressed: () {
                          transform.value = Matrix4.copy(transform.value)
                            ..scale(1.2);
                        },
                        icon: const Icon(Icons.zoom_in)),
                    IconButton(
                        tooltip: 'تصغير',
                        onPressed: () {
                          transform.value = Matrix4.copy(transform.value)
                            ..scale(1 / 1.2);
                        },
                        icon: const Icon(Icons.zoom_out)),
                    IconButton(
                        tooltip: 'الحجم الأصلي',
                        onPressed: () => transform.value = Matrix4.identity(),
                        icon: const Icon(Icons.center_focus_strong)),
                  ]))),
          if (e != null)
            Material(
                color: Colors.white,
                child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('العنصر المحدد')),
                      IconButton(
                          tooltip: 'حذف',
                          onPressed: () => change(() {
                                page.elements.remove(e);
                                selected = null;
                              }),
                          icon: const Icon(Icons.delete_outline)),
                      IconButton(
                          tooltip: 'نسخ العنصر',
                          onPressed: () => change(() {
                                final copy = LetterElement.fromJson(e.toJson());
                                copy.id = DateTime.now()
                                    .microsecondsSinceEpoch
                                    .toString();
                                copy.x += 15;
                                copy.y += 15;
                                page.elements.add(copy);
                                selected = copy.id;
                              }),
                          icon: const Icon(Icons.copy)),
                      IconButton(
                          tooltip: 'خط عريض',
                          onPressed: () => change(() => e.bold = !e.bold),
                          icon: Icon(Icons.format_bold,
                              color: e.bold ? Colors.teal : null)),
                      IconButton(
                          tooltip: 'تكبير الخط',
                          onPressed: () => change(() =>
                              e.fontSize = (e.fontSize + 2).clamp(6, 100)),
                          icon: const Icon(Icons.text_increase)),
                      IconButton(
                          tooltip: 'تصغير الخط',
                          onPressed: () => change(() =>
                              e.fontSize = (e.fontSize - 2).clamp(6, 100)),
                          icon: const Icon(Icons.text_decrease)),
                      IconButton(
                          tooltip: 'زيادة العرض',
                          onPressed: () => change(() => e.width =
                              (e.width + 20).clamp(30, page.width - e.x)),
                          icon: const Icon(Icons.width_wide)),
                      IconButton(
                          tooltip: 'زيادة الارتفاع',
                          onPressed: () => change(() => e.height =
                              (e.height + 20).clamp(30, page.height - e.y)),
                          icon: const Icon(Icons.height)),
                    ]))),
          Expanded(
              child: Container(
                  color: const Color(0xffe4e9e7),
                  child: Center(
                      child: InteractiveViewer(
                          transformationController: transform,
                          constrained: false,
                          minScale: .2,
                          maxScale: 4,
                          boundaryMargin: const EdgeInsets.all(500),
                          child: SizedBox(
                              width: page.width,
                              height: page.height,
                              child: Stack(clipBehavior: Clip.none, children: [
                                Positioned.fill(
                                    child: CustomPaint(
                                        painter:
                                            DocumentPainter(page, background))),
                                for (final item in page.elements)
                                  Positioned(
                                      left: item.x,
                                      top: item.y,
                                      width: item.width,
                                      height: item.height,
                                      child: GestureDetector(
                                          onTap: () => setState(
                                              () => selected = item.id),
                                          onPanStart: (_) {
                                            snapshot();
                                            setState(() => selected = item.id);
                                          },
                                          onPanUpdate: (d) => setState(() {
                                                item.x = (item.x + d.delta.dx)
                                                    .clamp(
                                                        0,
                                                        page.width -
                                                            item.width);
                                                item.y = (item.y + d.delta.dy)
                                                    .clamp(
                                                        0,
                                                        page.height -
                                                            item.height);
                                              }),
                                          child: Container(
                                              decoration: BoxDecoration(
                                                  border: Border.all(
                                                      color: selected == item.id
                                                          ? Colors.teal
                                                          : Colors.transparent,
                                                      width: 1)),
                                              child: selected == item.id
                                                  ? _InlineEditor(
                                                      key: ValueKey(item.id),
                                                      element: item,
                                                      onStart: snapshot,
                                                      onChanged: () =>
                                                          setState(() {}))
                                                  : null))),
                              ])))))),
          Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                  '${page.width.round()} × ${page.height.round()} وحدة  •  اسحب العنصر لتحريكه واضغط لتحريره')),
        ]));
  }
}

class _InlineEditor extends StatefulWidget {
  final LetterElement element;
  final VoidCallback onStart, onChanged;
  const _InlineEditor(
      {super.key,
      required this.element,
      required this.onStart,
      required this.onChanged});
  @override
  State<_InlineEditor> createState() => _InlineEditorState();
}

class _InlineEditorState extends State<_InlineEditor> {
  late final TextEditingController controller;
  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.element.text);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
      controller: controller,
      maxLines: null,
      expands: true,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      textAlignVertical: TextAlignVertical.top,
      style: TextStyle(
          color: Colors.transparent,
          fontSize: widget.element.fontSize,
          height: 1.3),
      cursorColor: Colors.teal,
      decoration: const InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero),
      onChanged: (value) {
        widget.onStart();
        widget.element.text = value;
        widget.onChanged();
      });
}
