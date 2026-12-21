import 'package:flutter/material.dart';

import '../../core/icons/app_icons.dart';
import '../../core/theme/app_colors.dart';

import '../../app/theme.dart';
import 'press_feedback.dart';

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    required this.currentIndex,
    required this.onSelected,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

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
          boxShadow: const [
            BoxShadow(
              color: Color(0x140F0B1D),
              blurRadius: 16,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: Row(
          children: [
            for (var index = 0; index < _items.length; index++)
              Expanded(
                child: _NavigationButton(
                  key: ValueKey('nav-${_items[index].label.toLowerCase()}'),
                  item: _items[index],
                  selected: currentIndex == index,
                  onPressed: () {
                    selectHaptic();
                    onSelected(index);
                  },
                ),
              ),
          ],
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
    super.key,
  });

  final _NavigationItem item;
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
      label: item.label,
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
                const SizedBox(height: 3),
                Text(
                  item.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: selected ? 5 : 0,
                  height: selected ? 5 : 0,
                  decoration: const BoxDecoration(
                    color: ClicksoneColors.purple,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
