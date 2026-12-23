import 'package:flutter/material.dart';

import '../../core/icons/app_icons.dart';
import '../../core/theme/app_colors.dart';

import '../../app/theme.dart';
import 'press_feedback.dart';

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    required this.currentIndex,
    required this.onSelected,
    this.position,
    this.messagesUnread = 0,
    super.key,
  });

  /// Unread chat messages, shown as a red count on the Messages tab.
  final int messagesUnread;

  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// Where the purple dot is, between tabs while the screens slide (e.g.
  /// 1.4 is part way from Services to Messages). The current tab by default.
  final double? position;

  static const _items = [
    _NavigationItem(
      label: 'Home',
      icon: AppIcons.homeOutline,
      selectedIcon: AppIcons.home,
    ),
    _NavigationItem(
      label: 'Services',
      icon: AppIcons.servicesOutline,
      selectedIcon: AppIcons.services,
    ),
    _NavigationItem(
      label: 'Messages',
      icon: AppIcons.messagesOutline,
      selectedIcon: AppIcons.messages,
    ),
    _NavigationItem(
      label: 'Profile',
      icon: AppIcons.profileOutline,
      selectedIcon: AppIcons.profile,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        height: 78,
        decoration: BoxDecoration(
          color: context.colors.surface,
          border: context.colors.isDark
              ? Border(top: BorderSide(color: context.colors.edge))
              : null,
          boxShadow: const [
            BoxShadow(
              color: Color(0x140F0B1D),
              blurRadius: 16,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final slot = box.maxWidth / _items.length;
            final at = position ?? currentIndex.toDouble();
            // The dot stretches while it travels, like a drop of ink.
            final travel = (at - at.roundToDouble()).abs() * 2;
            final width = 5 + 22 * travel;
            return Stack(
              children: [
                Row(
                  children: [
                    for (var index = 0; index < _items.length; index++)
                      Expanded(
                        child: _NavigationButton(
                          key: ValueKey(
                            'nav-${_items[index].label.toLowerCase()}',
                          ),
                          item: _items[index],
                          badge: _items[index].label == 'Messages'
                              ? messagesUnread
                              : 0,
                          selected: currentIndex == index,
                          onPressed: () {
                            selectHaptic();
                            onSelected(index);
                          },
                        ),
                      ),
                  ],
                ),
                AnimatedPositioned(
                  duration: position == null
                      ? const Duration(milliseconds: 320)
                      : Duration.zero,
                  curve: Curves.easeOutCubic,
                  left: slot * (at + 0.5) - width / 2,
                  bottom: 8,
                  child: IgnorePointer(
                    child: Container(
                      key: const ValueKey('nav-dot'),
                      width: width,
                      height: 5,
                      decoration: BoxDecoration(
                        color: ClicksoneColors.purple,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavigationItem {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _NavigationButton extends StatelessWidget {
  const _NavigationButton({
    required this.item,
    required this.selected,
    required this.onPressed,
    this.badge = 0,
    super.key,
  });

  final _NavigationItem item;
  final int badge;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? context.colors.accentText
        : context.colors.mutedText;
    return Semantics(
      button: true,
      selected: selected,
      label: badge > 0 ? '${item.label}, $badge unread' : item.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.only(top: 7, bottom: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // The chosen tab's icon pops up a little.
                AnimatedScale(
                  scale: selected ? 1.12 : 1,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  child: Badge(
                    key: ValueKey('nav-badge-${item.label.toLowerCase()}'),
                    isLabelVisible: badge > 0,
                    backgroundColor: const Color(0xFFE5484D),
                    label: Text(badge > 9 ? '9+' : '$badge'),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: Icon(
                        selected ? item.selectedIcon : item.icon,
                        key: ValueKey(selected),
                        color: color,
                        size: 23,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                // Room for the sliding dot drawn by AppBottomNavigation.
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
