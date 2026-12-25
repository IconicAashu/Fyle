import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/storage_repository.dart';
import '../../../data/services/native_platform_service.dart';
import '../../../domain/models/browse_options.dart';
import '../../../domain/models/file_entry.dart';
import '../../../domain/models/vault_models.dart';
import '../../../state/app_controller.dart';
import '../../../state/vault_controller.dart';
import '../../core/motion/fyle_physics.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/file_thumbnail.dart';
import '../browse/widgets/file_dialogs.dart';
import '../viewers/media_viewer_launcher.dart';

class PrivateVaultScreen extends StatefulWidget {
  const PrivateVaultScreen({
    super.key,
    required this.appController,
    required this.controller,
    required this.storageRepository,
    required this.nativeService,
  });

  final AppController appController;
  final VaultController controller;
  final StorageRepository storageRepository;
  final NativePlatformService nativeService;

  @override
  State<PrivateVaultScreen> createState() => _PrivateVaultScreenState();
}

class _PrivateVaultScreenState extends State<PrivateVaultScreen> {
  String _pinInput = '';
  String _firstSetupPin = '';
  bool _confirmingSetup = false;
  String? _pinError;
  bool _autoBioAttempted = false;

  @override
  void initState() {
    super.initState();
    widget.controller.refreshConfig().then((_) {
      if (!mounted || _autoBioAttempted) return;
      final c = widget.controller;
      if (c.isSetup && !c.isUnlocked && c.config.biometricEnabled && c.canUseBiometric) {
        _autoBioAttempted = true;
        c.unlockWithBiometric();
      }
    });
  }

  void _onDigit(String digit) {
    if (_pinInput.length >= 6) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pinError = null;
      _pinInput += digit;
    });
  }

  void _onBackspace() {
    if (_pinInput.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pinError = null;
      _pinInput = _pinInput.substring(0, _pinInput.length - 1);
    });
  }

  Future<void> _onSubmitPin() async {
    final c = widget.controller;
    if (_pinInput.length < 4) {
      setState(() => _pinError = 'Enter 4 to 6 digits');
      return;
    }

    if (!c.isSetup) {
      if (!_confirmingSetup) {
        setState(() {
          _firstSetupPin = _pinInput;
          _pinInput = '';
          _confirmingSetup = true;
        });
        return;
      }
      if (_pinInput != _firstSetupPin) {
        HapticFeedback.heavyImpact();
        setState(() {
          _pinError = 'PINs do not match — try again';
          _pinInput = '';
          _firstSetupPin = '';
          _confirmingSetup = false;
        });
        return;
      }
      await c.setupPin(_pinInput);
      HapticFeedback.lightImpact();
      if (!mounted) return;
      setState(() {
        _pinInput = '';
        _firstSetupPin = '';
        _confirmingSetup = false;
      });
      return;
    }

    final ok = await c.unlockWithPin(_pinInput);
    if (!mounted) return;
    if (ok) {
      HapticFeedback.lightImpact();
      setState(() {
        _pinInput = '';
        _pinError = null;
      });
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _pinInput = '';
        _pinError = 'Incorrect PIN';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final c = widget.controller;

    return Scaffold(
      backgroundColor: p.background,
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          if (!c.isSetup || !c.isUnlocked) {
            return _buildAuthView(context, topPad, bottomPad);
          }
          return _buildUnlockedView(context, topPad, bottomPad);
        },
      ),
    );
  }

  Widget _buildAuthView(BuildContext context, double topPad, double bottomPad) {
    final p = context.fyle;
    final c = widget.controller;
    final isSetup = c.isSetup;
    final title = !isSetup
        ? (_confirmingSetup ? 'Confirm your PIN' : 'Create Vault PIN')
        : 'Private Vault';
    final subtitle = !isSetup
        ? (_confirmingSetup
            ? 'Re-enter your 4 to 6 digit PIN to lock it in.'
            : 'Choose a 4 to 6 digit PIN. Stored only as a salted SHA-256 hash.')
        : 'Enter your PIN to view locked files.';

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(14, topPad + 10, 16, 0),
          child: Row(
            children: [
              PressableScale(
                hapticOnTap: true,
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.surfaceElevated,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 20,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(28, 12, 28, bottomPad + 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    color: (p.isDark
                            ? const Color(0xFF34D399)
                            : const Color(0xFF059669))
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(
                    Icons.lock_rounded,
                    size: 32,
                    color: p.isDark
                        ? const Color(0xFF34D399)
                        : const Color(0xFF059669),
                  ),
                ),
                const SizedBox(height: 18),
                Text(title, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 28),
                // PIN dots indicator (up to 6 digits)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(6, (idx) {
                    final filled = idx < _pinInput.length;
                    return AnimatedContainer(
                      duration: FylePhysics.fastDuration,
                      width: filled ? 15 : 13,
                      height: filled ? 15 : 13,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled ? p.textPrimary : Colors.transparent,
                        border: Border.all(
                          color: _pinError != null
                              ? FyleColors.danger
                              : (filled ? p.textPrimary : p.textTertiary),
                          width: 1.5,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 20,
                  child: Text(
                    _pinError ?? '',
                    style: const TextStyle(
                      color: FyleColors.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _PinKeypad(
                  onDigit: _onDigit,
                  onBackspace: _onBackspace,
                  onSubmit: _onSubmitPin,
                  showBiometric: isSetup &&
                      c.config.biometricEnabled &&
                      c.canUseBiometric,
                  onBiometric: () => c.unlockWithBiometric(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUnlockedView(
    BuildContext context,
    double topPad,
    double bottomPad,
  ) {
    final p = context.fyle;
    final c = widget.controller;
    final items = c.items;

    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(14, topPad + 10, 14, 10),
              child: Row(
                children: [
                  PressableScale(
                    hapticOnTap: true,
                    onTap: () {
                      c.lockNow();
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Private Vault',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          FyleFormatters.formatCount(items.length, 'locked item'),
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: p.textSecondary,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                        ),
                      ],
                    ),
                  ),
                  PressableScale(
                    hapticOnTap: true,
                    onTap: c.toggleViewMode,
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: p.border, width: 0.7),
                      ),
                      child: Icon(
                        c.isGridView
                            ? Icons.view_list_rounded
                            : Icons.grid_view_rounded,
                        size: 19,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert_rounded, color: p.textPrimary),
                    color: p.surfaceElevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: p.border),
                    ),
                    onSelected: (value) async {
                      if (value == 'bio') {
                        await c.setBiometricEnabled(!c.config.biometricEnabled);
                      } else if (value == 'lock') {
                        c.lockNow();
                      } else if (value == 'pin') {
                        final next = await showTextInputDialog(
                          context,
                          title: 'Change PIN (4-6 digits)',
                          hint: 'New PIN',
                          confirmLabel: 'Save',
                        );
                        if (next != null && RegExp(r'^\d{4,6}$').hasMatch(next)) {
                          await c.changePin(next);
                          if (context.mounted) _showSnack('Vault PIN updated');
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      if (c.canUseBiometric)
                        PopupMenuItem(
                          value: 'bio',
                          child: Row(
                            children: [
                              Icon(
                                Icons.fingerprint_rounded,
                                size: 18,
                                color: c.config.biometricEnabled
                                    ? p.accent
                                    : p.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                c.config.biometricEnabled
                                    ? 'Disable Biometrics'
                                    : 'Enable Biometrics',
                              ),
                            ],
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'pin',
                        child: Row(
                          children: [
                            Icon(Icons.pin_rounded, size: 18),
                            SizedBox(width: 10),
                            Text('Change PIN'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'lock',
                        child: Row(
                          children: [
                            Icon(Icons.lock_rounded, size: 18),
                            SizedBox(width: 10),
                            Text('Lock Now'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? const EmptyState(
                      icon: Icons.verified_user_rounded,
                      title: 'Your Vault is empty',
                      message:
                          'Files locked here are hidden from Gallery and other apps.',
                    )
                  : c.isGridView
                      ? GridView.builder(
                          physics: FylePhysics.scrollPhysics,
                          padding: EdgeInsets.fromLTRB(16, 4, 16, bottomPad + 96),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 0.82,
                          ),
                          itemCount: items.length,
                          itemBuilder: (context, idx) => _VaultGridCard(
                            item: items[idx],
                            onTap: () => _openVaultItem(items[idx]),
                            onLongPress: () => _showItemMenu(items[idx]),
                          ),
                        )
                      : ListView.builder(
                          physics: FylePhysics.scrollPhysics,
                          padding: EdgeInsets.only(bottom: bottomPad + 96),
                          itemCount: items.length,
                          itemBuilder: (context, idx) => _VaultListTile(
                            item: items[idx],
                            onTap: () => _openVaultItem(items[idx]),
                            onMore: () => _showItemMenu(items[idx]),
                          ),
                        ),
            ),
          ],
        ),
        // Floating "+ Add Files" pill button
        Positioned(
          right: 18,
          bottom: bottomPad + 20,
          child: PressableScale(
            hapticOnTap: true,
            pressedScale: 0.94,
            onTap: _openAddFilesPicker,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: p.textPrimary,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: p.isDark ? 0.5 : 0.14),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, color: p.background, size: 20),
                  const SizedBox(width: 6),
                  Text(
                    'Add Files',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: p.background,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openVaultItem(VaultItem item) async {
    final tempPath = await widget.controller.prepareTempPreview(item);
    if (tempPath == null || !mounted) return;
    final previewEntry = FileEntry(
      path: tempPath,
      name: item.originalName,
      sizeBytes: item.sizeBytes,
      modifiedAt: item.lockedAt,
      isDirectory: false,
      mimeType: item.mimeType,
    );
    if (isBuiltInMedia(previewEntry)) {
      await openEntryInFyleViewer(
        context,
        entry: previewEntry,
        siblings: [previewEntry],
        nativeService: widget.nativeService,
        allowDelete: false,
      );
      return;
    }
    await widget.controller.openItemExternal(item);
  }

  void _showItemMenu(VaultItem item) {
    HapticFeedback.mediumImpact();
    final p = context.fyle;
    final c = widget.controller;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.surfaceHighlight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  item.originalName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.play_circle_outline_rounded),
                title: const Text('Preview safely'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openVaultItem(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: const Text('Open With'),
                onTap: () {
                  Navigator.pop(ctx);
                  c.openItemExternal(item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.restore_rounded),
                title: const Text('Restore to original folder'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final restored = await c.restoreItem(item);
                  if (mounted && restored != null) {
                    _showSnack('Restored ${item.originalName}');
                  }
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_forever_rounded,
                  color: FyleColors.danger,
                ),
                title: const Text(
                  'Delete permanently',
                  style: TextStyle(color: FyleColors.danger),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await showDeleteConfirmDialog(
                    context,
                    count: 1,
                    singleName: item.originalName,
                  );
                  if (ok) {
                    await c.deleteItemPermanently(item);
                    if (mounted) _showSnack('Deleted permanently');
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddFilesPicker() async {
    final p = context.fyle;
    final picked = await showModalBottomSheet<List<FileEntry>>(
      context: context,
      backgroundColor: p.surface,
      isScrollControlled: true,
      builder: (_) => _AddFilesPickerSheet(
        rootPath: widget.appController.rootPath,
        repository: widget.storageRepository,
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    final count = await widget.controller.moveEntriesToVault(picked);
    if (mounted) {
      HapticFeedback.lightImpact();
      _showSnack('Locked $count file${count == 1 ? '' : 's'} into Vault');
    }
  }

  void _showSnack(String msg) {
    final p = context.fyle;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: p.surfaceHighlight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: Text(msg, style: TextStyle(color: p.textPrimary)),
        ),
      );
  }
}

class _PinKeypad extends StatelessWidget {
  const _PinKeypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
    required this.showBiometric,
    required this.onBiometric,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;
  final bool showBiometric;
  final VoidCallback onBiometric;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final d in row)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _KeyButton(
                      label: d,
                      onTap: () => onDigit(d),
                    ),
                  ),
              ],
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: showBiometric
                  ? _IconKeyButton(
                      icon: Icons.fingerprint_rounded,
                      onTap: onBiometric,
                    )
                  : _IconKeyButton(
                      icon: Icons.backspace_outlined,
                      onTap: onBackspace,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _KeyButton(label: '0', onTap: () => onDigit('0')),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _IconKeyButton(
                icon: Icons.check_rounded,
                primary: true,
                onTap: onSubmit,
              ),
            ),
          ],
        ),
        if (showBiometric) ...[
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: onBackspace,
            icon: const Icon(Icons.backspace_outlined, size: 17),
            label: const Text('Clear digit'),
          ),
        ],
      ],
    );
  }
}

class _KeyButton extends StatelessWidget {
  const _KeyButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return PressableScale(
      pressedScale: 0.90,
      onTap: onTap,
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: p.surface,
          shape: BoxShape.circle,
          border: Border.all(color: p.border, width: 0.8),
        ),
        child: Center(
          child: Text(
            label,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ),
      ),
    );
  }
}

class _IconKeyButton extends StatelessWidget {
  const _IconKeyButton({
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    return PressableScale(
      pressedScale: 0.90,
      onTap: onTap,
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: primary ? p.accent : p.surfaceElevated,
          shape: BoxShape.circle,
          border: primary ? null : Border.all(color: p.border, width: 0.7),
        ),
        child: Icon(
          icon,
          size: 26,
          color: primary ? Colors.white : p.textPrimary,
        ),
      ),
    );
  }
}

class _VaultListTile extends StatelessWidget {
  const _VaultListTile({
    required this.item,
    required this.onTap,
    required this.onMore,
  });

  final VaultItem item;
  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final cat = item.category;
    final color = cat != null
        ? FyleColors.categoryColor(cat, isDark: p.isDark)
        : p.textSecondary;

    return PressableScale(
      onTap: onTap,
      onLongPress: onMore,
      pressedScale: 0.982,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border, width: 0.7),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                cat != null ? categoryIcon(cat) : Icons.insert_drive_file_rounded,
                color: color,
                size: 22,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.originalName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${FyleFormatters.formatBytes(item.sizeBytes)} · Locked ${FyleFormatters.formatRelativeDate(item.lockedAt)}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.more_horiz_rounded, color: p.textTertiary),
              onPressed: onMore,
            ),
          ],
        ),
      ),
    );
  }
}

class _VaultGridCard extends StatelessWidget {
  const _VaultGridCard({
    required this.item,
    required this.onTap,
    required this.onLongPress,
  });

  final VaultItem item;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final cat = item.category;
    final color = cat != null
        ? FyleColors.categoryColor(cat, isDark: p.isDark)
        : p.textSecondary;

    return PressableScale(
      onTap: onTap,
      onLongPress: onLongPress,
      pressedScale: 0.955,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border, width: 0.7),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  cat != null ? categoryIcon(cat) : Icons.lock_rounded,
                  color: color,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              item.originalName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 12.5),
            ),
            Text(
              FyleFormatters.formatBytes(item.sizeBytes),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _AddFilesPickerSheet extends StatefulWidget {
  const _AddFilesPickerSheet({
    required this.rootPath,
    required this.repository,
  });

  final String rootPath;
  final StorageRepository repository;

  @override
  State<_AddFilesPickerSheet> createState() => _AddFilesPickerSheetState();
}

class _AddFilesPickerSheetState extends State<_AddFilesPickerSheet> {
  late String _currentPath;
  List<FileEntry> _entries = const [];
  final Set<String> _pickedPaths = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _currentPath = widget.rootPath;
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final list = await widget.repository.listDirectory(
      _currentPath,
      showHidden: false,
      sortField: SortField.name,
      sortDirection: SortDirection.ascending,
    );
    if (!mounted) return;
    setState(() {
      _entries = list;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final maxH = MediaQuery.sizeOf(context).height * 0.78;
    final canUp = _currentPath != widget.rootPath;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: p.surfaceHighlight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(
                children: [
                  if (canUp)
                    IconButton(
                      icon: const Icon(Icons.arrow_upward_rounded, size: 20),
                      onPressed: () {
                        final idx = _currentPath.lastIndexOf('/');
                        if (idx > 0) {
                          _currentPath = _currentPath.substring(0, idx);
                          _load();
                        }
                      },
                    ),
                  Expanded(
                    child: Text(
                      'Select files to lock',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _pickedPaths.isEmpty
                        ? null
                        : () {
                            final chosen = _entries
                                .where((e) => _pickedPaths.contains(e.path))
                                .toList();
                            Navigator.of(context).pop(chosen);
                          },
                    child: Text('Lock (${_pickedPaths.length})'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : ListView.builder(
                      physics: FylePhysics.scrollPhysics,
                      itemCount: _entries.length,
                      itemBuilder: (context, idx) {
                        final entry = _entries[idx];
                        final selected = _pickedPaths.contains(entry.path);
                        return ListTile(
                          leading: Icon(
                            entry.isDirectory
                                ? Icons.folder_rounded
                                : Icons.insert_drive_file_rounded,
                            color: entry.isDirectory ? p.accent : p.textSecondary,
                          ),
                          title: Text(
                            entry.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: entry.isDirectory
                              ? null
                              : Text(FyleFormatters.formatBytes(entry.sizeBytes)),
                          trailing: entry.isDirectory
                              ? const Icon(Icons.chevron_right_rounded)
                              : Icon(
                                  selected
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  color: selected ? p.accent : p.textTertiary,
                                ),
                          onTap: () {
                            if (entry.isDirectory) {
                              _currentPath = entry.path;
                              _load();
                            } else {
                              setState(() {
                                if (selected) {
                                  _pickedPaths.remove(entry.path);
                                } else {
                                  _pickedPaths.add(entry.path);
                                }
                              });
                            }
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
