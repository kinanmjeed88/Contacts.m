import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../engine/document/document_controller.dart';
import 'layers_panel.dart';
import 'properties_panel.dart';

/// Self-contained reactive Inspector Panel (Properties + Layers).
/// Works both docked on Desktop and inside ModalBottomSheet on Mobile
/// because it owns its tab state and listens directly to DocumentController.
class InspectorPanel extends StatefulWidget {
  final DocumentController controller;
  final int initialTab;

  const InspectorPanel({
    super.key,
    required this.controller,
    this.initialTab = 0,
  });

  @override
  State<InspectorPanel> createState() => _InspectorPanelState();
}

class _InspectorPanelState extends State<InspectorPanel> {
  late int _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final colors = context.appColors;
        return Material(
          color: colors.surface,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeTab = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _activeTab == 0
                                  ? colors.primary
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.tune,
                              size: 16,
                              color: _activeTab == 0
                                  ? colors.primary
                                  : colors.secondaryText,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'الخصائص',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: _activeTab == 0
                                    ? colors.primary
                                    : colors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _activeTab = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: _activeTab == 1
                                  ? colors.primary
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.layers_outlined,
                              size: 16,
                              color: _activeTab == 1
                                  ? colors.primary
                                  : colors.secondaryText,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'الطبقات',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: _activeTab == 1
                                    ? colors.primary
                                    : colors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 1),
              Expanded(
                child: _activeTab == 0
                    ? PropertiesPanel(controller: widget.controller)
                    : LayersPanel(controller: widget.controller),
              ),
            ],
          ),
        );
      },
    );
  }
}
