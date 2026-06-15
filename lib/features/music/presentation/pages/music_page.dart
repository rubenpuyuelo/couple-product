import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_icon_assets.dart';
import '../../../shared/presentation/widgets/app_asset_icon.dart';
import '../../../shared/presentation/widgets/shared_loading_state.dart';
import '../../domain/entities/lastfm_settings.dart';
import '../../domain/entities/music_insights.dart';
import '../../domain/entities/track.dart';
import '../../domain/entities/weekly_compatibility.dart';
import '../providers/music_provider.dart';

class MusicPage extends ConsumerWidget {
  const MusicPage({super.key});

  Future<void> _openLastFmSettings(
    BuildContext context,
    WidgetRef ref,
  ) async {
    LastFmSettings initialSettings;
    try {
      initialSettings = await ref.read(lastFmSettingsProvider.future);
    } catch (_) {
      initialSettings = LastFmSettings.empty;
    }

    if (!context.mounted) {
      return;
    }

    final result = await showModalBottomSheet<LastFmSettings>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _LastFmSettingsSheet(initialSettings: initialSettings);
      },
    );

    if (result == null) {
      return;
    }

    try {
      await ref.read(lastFmSettingsProvider.notifier).save(result);
      ref
        ..invalidate(musicProvider)
        ..invalidate(coupleNowListeningProvider)
        ..invalidate(weeklyMusicDigestProvider);

      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Last.fm guardado.')),
      );
    } catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo guardar Last.fm: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trackState = ref.watch(musicProvider);
    final coupleNowState = ref.watch(coupleNowListeningProvider);
    final weeklyDigestState = ref.watch(weeklyMusicDigestProvider);

    final trackNotifier = ref.read(musicProvider.notifier);
    final coupleNowNotifier = ref.read(coupleNowListeningProvider.notifier);
    final weeklyDigestNotifier = ref.read(weeklyMusicDigestProvider.notifier);

    Future<void> refreshAll() async {
      await Future.wait<void>(<Future<void>>[
        trackNotifier.fetchCurrentTrack(),
        coupleNowNotifier.fetchCoupleNowListening(),
        weeklyDigestNotifier.fetchWeeklyMusicDigest(),
      ]);
    }

    return Stack(
      children: <Widget>[
        const _MusicScreenBackground(),
        ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
          children: <Widget>[
            _MusicHeader(
              onRefresh: refreshAll,
              onOpenLastFmSettings: () => _openLastFmSettings(context, ref),
            ),
            const SizedBox(height: 18),
            _CopperPanel(
              padding: const EdgeInsets.all(14),
              child: trackState.when(
                loading: () => const _InlineLoadingBlock(
                  title: 'Cargando musica...',
                ),
                error: (error, _) => _ErrorBlock(
                  message: '$error',
                  onRetry: refreshAll,
                ),
                data: (track) {
                  if (track == null) {
                    return const _EmptyBlock(
                      message:
                          'No hay reproduccion reciente para este usuario.',
                    );
                  }
                  return _TrackCard(track: track);
                },
              ),
            ),
            const SizedBox(height: 18),
            _CopperPanel(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
              child: _CoupleNowSection(
                state: coupleNowState,
                onRetry: refreshAll,
              ),
            ),
            const SizedBox(height: 18),
            _CopperPanel(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
              child: _CompatibilitySection(
                state: weeklyDigestState,
                onRetry: refreshAll,
              ),
            ),
            const SizedBox(height: 18),
            _CopperPanel(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
              child: _MusicalCrossingsSection(
                state: weeklyDigestState,
                onRetry: refreshAll,
              ),
            ),
            const SizedBox(height: 18),
            _CopperPanel(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
              child: _WeeklyRecapSection(
                state: weeklyDigestState,
                onRetry: refreshAll,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MusicStyle {
  const _MusicStyle._();

  static const paper = Color(0xFFFFF8EA);
  static const paperSoft = Color(0xFFFFFCF4);
  static const cream = paper;
  static const border = Color(0xFFE5D4B8);
  static const ink = Color(0xFF2E211B);
  static const leatherDark = Color(0xFF3A2118);
  static const leather = Color(0xFF5A3425);
  static const caramel = Color(0xFFA96E52);
  static const gold = Color(0xFFC9A45C);
  static const copper = caramel;
  static const copperDark = leatherDark;
  static const copperLight = gold;
  static const brick = Color(0xFFA85C45);
  static const greenLight = Color(0xFF3A733E);
  static const greenInk = Color(0xFF103414);

  static TextStyle serifTitle(
    BuildContext context, {
    double? size,
    double? height,
  }) {
    return GoogleFonts.cormorantGaramond(
      color: ink,
      fontSize: size,
      height: height,
      fontWeight: FontWeight.w700,
      letterSpacing: 0,
    );
  }

  static TextStyle serifBody(
    BuildContext context, {
    double? size,
    Color color = ink,
    FontWeight weight = FontWeight.w400,
  }) {
    return GoogleFonts.cormorantGaramond(
      color: color,
      fontSize: size,
      fontWeight: weight,
      letterSpacing: 0,
    );
  }
}

class _CopperPanel extends StatelessWidget {
  const _CopperPanel({
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            _MusicStyle.leather,
            _MusicStyle.leatherDark,
            Color(0xFF2B1710),
          ],
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .7,
        ),
        border: Border.all(
          color: _MusicStyle.gold.withValues(alpha: .48),
          width: 1.2,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x385A3425),
            offset: Offset(0, 8),
            blurRadius: 16,
          ),
          BoxShadow(
            color: Color(0x80FFFFFF),
            offset: Offset(-1, -1),
            blurRadius: 2,
          ),
        ],
      ),
      child: Container(
        margin: const EdgeInsets.all(4),
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              _MusicStyle.paperSoft,
              _MusicStyle.paper,
            ],
          ),
          image: const DecorationImage(
            image: AssetImage('assets/images/PaperTexture.png'),
            fit: BoxFit.cover,
            opacity: .42,
          ),
          border: Border.all(color: Color(0x99FFFFFF)),
        ),
        child: child,
      ),
    );
  }
}

class _MusicHeader extends StatelessWidget {
  const _MusicHeader({
    required this.onRefresh,
    required this.onOpenLastFmSettings,
  });

  final VoidCallback onRefresh;
  final VoidCallback onOpenLastFmSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Musica',
                style: _MusicStyle.serifTitle(
                  context,
                  size: 42,
                  height: .92,
                ),
              ),
              const SizedBox(height: 8),
              const _MusicTitleDivider(),
            ],
          ),
        ),
        _CopperCoinAvatar(onTap: onOpenLastFmSettings),
        const SizedBox(width: 8),
        _LeatherIconButton(
          tooltip: 'Actualizar',
          icon: Icons.refresh_rounded,
          assetIcon: AppIconAssets.reintentar,
          onPressed: onRefresh,
        ),
      ],
    );
  }
}

class _MusicScreenBackground extends StatelessWidget {
  const _MusicScreenBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Image.asset(
            'assets/images/PaperTexture.png',
            fit: BoxFit.cover,
            opacity: const AlwaysStoppedAnimation<double>(.68),
            errorBuilder: (_, __, ___) => const DecoratedBox(
              decoration: BoxDecoration(color: _MusicStyle.paper),
            ),
          ),
        ),
        const CustomPaint(
          painter: _MusicPaperTexturePainter(),
          child: SizedBox.expand(),
        ),
      ],
    );
  }
}

class _MusicPaperTexturePainter extends CustomPainter {
  const _MusicPaperTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    final speckPaint = Paint()..color = const Color(0x10A96E52);
    final linePaint = Paint()
      ..color = const Color(0x0EC9A45C)
      ..strokeWidth = .7;

    for (var i = 0; i < 84; i++) {
      final dx = (i * 41.0) % size.width;
      final dy = (i * 83.0) % size.height;
      canvas.drawCircle(Offset(dx, dy), i.isEven ? .62 : .36, speckPaint);
    }

    for (var i = 0; i < 11; i++) {
      final y = (size.height / 11) * i;
      canvas.drawLine(
        Offset(0, y + (i.isEven ? 2 : -1)),
        Offset(size.width, y + (i.isEven ? -1 : 2)),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MusicTitleDivider extends StatelessWidget {
  const _MusicTitleDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const _MusicDividerLine(),
        Container(
          width: 5,
          height: 5,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: _MusicStyle.gold.withValues(alpha: .72),
            shape: BoxShape.circle,
          ),
        ),
        const _MusicDividerLine(reversed: true),
      ],
    );
  }
}

class _MusicDividerLine extends StatelessWidget {
  const _MusicDividerLine({this.reversed = false});

  final bool reversed;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 92),
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: reversed
                ? <Color>[
                    _MusicStyle.gold.withValues(alpha: .48),
                    _MusicStyle.gold.withValues(alpha: 0),
                  ]
                : <Color>[
                    _MusicStyle.gold.withValues(alpha: 0),
                    _MusicStyle.gold.withValues(alpha: .48),
                  ],
          ),
        ),
      ),
    );
  }
}

class _LeatherIconButton extends StatelessWidget {
  const _LeatherIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.assetIcon,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final String? assetIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: _MusicStyle.leatherDark,
        shape: BoxShape.circle,
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .72,
        ),
        border: Border.all(color: _MusicStyle.gold.withValues(alpha: .42)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x285A3425),
            blurRadius: 8,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        color: _MusicStyle.paperSoft,
        disabledColor: _MusicStyle.paperSoft.withValues(alpha: .42),
        icon: assetIcon == null
            ? Icon(icon, size: 22)
            : AppAssetIcon(
                assetIcon!,
                size: 24,
                opacity: onPressed == null ? .42 : 1,
                fallback: Icon(icon, size: 22),
              ),
      ),
    );
  }
}

class _HeaderAssetIcon extends StatelessWidget {
  const _HeaderAssetIcon({
    required this.assetPath,
    required this.fallbackIcon,
    required this.size,
  });

  final String assetPath;
  final IconData fallbackIcon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => _ShadowedIcon(
          icon: fallbackIcon,
          size: size * 0.72,
        ),
      ),
    );
  }
}

class _ShadowedIcon extends StatelessWidget {
  const _ShadowedIcon({
    required this.icon,
    required this.size,
  });

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Positioned(
            left: size * 0.08,
            top: size * 0.08,
            child: Icon(
              icon,
              color: const Color(0x558D462E),
              size: size,
            ),
          ),
          Icon(
            icon,
            color: _MusicStyle.copper,
            size: size,
            shadows: const <Shadow>[
              Shadow(
                color: Color(0x66FFFFFF),
                offset: Offset(-1, -1),
                blurRadius: 1,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CopperCoinAvatar extends StatelessWidget {
  const _CopperCoinAvatar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Last.fm',
      child: Semantics(
        button: true,
        label: 'Last.fm',
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Container(
              width: 52,
              height: 52,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    _MusicStyle.leather,
                    _MusicStyle.leatherDark,
                  ],
                ),
                image: const DecorationImage(
                  image: AssetImage('assets/images/LeatherBackground.png'),
                  fit: BoxFit.cover,
                  opacity: .72,
                ),
                border: Border.all(
                  color: _MusicStyle.gold.withValues(alpha: .42),
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x33000000),
                    offset: Offset(0, 2),
                    blurRadius: 5,
                  ),
                ],
              ),
              child: const Icon(
                Icons.settings_rounded,
                color: _MusicStyle.paperSoft,
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LastFmSettingsSheet extends StatefulWidget {
  const _LastFmSettingsSheet({required this.initialSettings});

  final LastFmSettings initialSettings;

  @override
  State<_LastFmSettingsSheet> createState() => _LastFmSettingsSheetState();
}

class _LastFmSettingsSheetState extends State<_LastFmSettingsSheet> {
  late final TextEditingController _listeningController;
  late final TextEditingController _selfController;

  @override
  void initState() {
    super.initState();
    final settings = widget.initialSettings.normalized();
    _listeningController = TextEditingController(
      text: settings.listeningUsername,
    );
    _selfController = TextEditingController(text: settings.selfUsername);
  }

  @override
  void dispose() {
    _listeningController.dispose();
    _selfController.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(
      LastFmSettings(
        listeningUsername: _listeningController.text,
        selfUsername: _selfController.text,
      ).normalized(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.viewInsets.bottom;
    final availableHeight =
        mediaQuery.size.height - bottomInset - mediaQuery.padding.top - 24;
    final maxHeight = math.max(
      160.0,
      math.min(availableHeight, mediaQuery.size.height * .9),
    );

    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 16),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 520,
              maxHeight: maxHeight,
            ),
            child: SingleChildScrollView(
              child: _CopperPanel(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: AutofillGroup(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          SizedBox.square(
                            dimension: 42,
                            child: const Icon(
                              Icons.settings_rounded,
                              color: _MusicStyle.copper,
                              size: 32,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  'Last.fm',
                                  style: _MusicStyle.serifTitle(
                                    context,
                                    size: 34,
                                    height: .92,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                const _MusicTitleDivider(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          _LeatherIconButton(
                            tooltip: 'Cerrar',
                            icon: Icons.close_rounded,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _LastFmUserField(
                        controller: _listeningController,
                        label: 'Sonando ahora',
                        icon: Icons.graphic_eq_rounded,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 11),
                      _LastFmUserField(
                        controller: _selfController,
                        label: 'Tu usuario',
                        icon: Icons.favorite_rounded,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _save(),
                      ),
                      const SizedBox(height: 15),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _LastFmSaveButton(onPressed: _save),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LastFmUserField extends StatelessWidget {
  const _LastFmUserField({
    required this.controller,
    required this.label,
    required this.icon,
    required this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: const <String>[AutofillHints.username],
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: _MusicStyle.ink,
            fontWeight: FontWeight.w800,
          ),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: _MusicStyle.caramel),
        filled: true,
        fillColor: _MusicStyle.paperSoft.withValues(alpha: .88),
        labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _MusicStyle.ink.withValues(alpha: .62),
              fontWeight: FontWeight.w800,
            ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: _MusicStyle.border.withValues(alpha: .92),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: _MusicStyle.gold,
            width: 1.4,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
      ),
    );
  }
}

class _LastFmSaveButton extends StatelessWidget {
  const _LastFmSaveButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.save_rounded, size: 19),
      label: const Text('Guardar'),
      style: FilledButton.styleFrom(
        backgroundColor: _MusicStyle.leatherDark,
        foregroundColor: _MusicStyle.paperSoft,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: _MusicStyle.gold.withValues(alpha: .42)),
        ),
      ),
    );
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _AlbumArtFrame(track: track),
        const SizedBox(height: 16),
        Text(
          track.name,
          style: _MusicStyle.serifTitle(context, size: 23, height: 1.05),
        ),
        const SizedBox(height: 7),
        Text(
          track.artist,
          style: _MusicStyle.serifBody(context, size: 18),
        ),
        const SizedBox(height: 13),
        Row(
          children: <Widget>[
            if (track.nowPlaying) const _PulsingDot() else const _StaticDot(),
            const SizedBox(width: 8),
            Text(
              track.nowPlaying ? 'Sonando ahora' : 'Ultimo scrobble',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: track.nowPlaying
                        ? _MusicStyle.greenInk
                        : _MusicStyle.ink,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CoupleNowSection extends StatelessWidget {
  const _CoupleNowSection({
    required this.state,
    required this.onRetry,
  });

  final AsyncValue<CoupleNowListening?> state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _SectionHeader(
          title: 'Ahora los dos',
          assetPath: 'assets/images/music_note_3d.png',
          fallbackIcon: Icons.graphic_eq_rounded,
        ),
        const SizedBox(height: 13),
        state.when(
          loading: () => const _InlineLoadingBlock(
            title: 'Mirando vuestras escuchas...',
          ),
          error: (error, _) => _ErrorBlock(
            message: '$error',
            onRetry: onRetry,
          ),
          data: (now) {
            if (now == null || !now.hasAnyTrack) {
              return const _EmptyBlock(
                message: 'No hay escuchas recientes para comparar ahora.',
              );
            }
            return _CoupleNowCard(now: now);
          },
        ),
      ],
    );
  }
}

class _CoupleNowCard extends StatelessWidget {
  const _CoupleNowCard({required this.now});

  final CoupleNowListening now;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                children: <Widget>[
                  _NowListeningTile(
                    label: 'Tu',
                    username: now.selfUser,
                    track: now.selfTrack,
                  ),
                  const SizedBox(height: 9),
                  _NowListeningTile(
                    label: 'Pareja',
                    username: now.partnerUser,
                    track: now.partnerTrack,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _CompatibilityCatCoin(
              score: now.vibeScore,
              ratio: now.vibeScore / 100,
              label: 'Vibe ahora',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          now.summary,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
        ),
        if (now.sharedSignals.isNotEmpty) ...<Widget>[
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: now.sharedSignals
                .map((signal) => _CopperTagChip(label: signal))
                .toList(),
          ),
        ],
      ],
    );
  }
}

class _NowListeningTile extends StatelessWidget {
  const _NowListeningTile({
    required this.label,
    required this.username,
    required this.track,
  });

  final String label;
  final String username;
  final Track? track;

  @override
  Widget build(BuildContext context) {
    final title = track?.name ?? 'Sin scrobble reciente';
    final subtitle = track == null
        ? (username.isEmpty ? 'Usuario sin definir' : username)
        : '${track!.artist} - ${track!.nowPlaying ? 'sonando' : 'ultimo'}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          _SmallTrackCover(track: track),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: _MusicStyle.caramel,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _MusicStyle.ink,
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallTrackCover extends StatelessWidget {
  const _SmallTrackCover({required this.track});

  final Track? track;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox.square(
        dimension: 52,
        child: track?.coverUrl == null
            ? const _AlbumPlaceholder()
            : Image.network(
                track!.coverUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const _AlbumPlaceholder(),
              ),
      ),
    );
  }
}

class _AlbumArtFrame extends StatelessWidget {
  const _AlbumArtFrame({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _MusicStyle.gold.withValues(alpha: .42)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            _MusicStyle.leather,
            _MusicStyle.leatherDark,
          ],
        ),
        image: const DecorationImage(
          image: AssetImage('assets/images/LeatherBackground.png'),
          fit: BoxFit.cover,
          opacity: .68,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x22000000),
            offset: Offset(0, 2),
            blurRadius: 5,
          ),
          BoxShadow(
            color: Color(0x99FFFFFF),
            offset: Offset(-1, -1),
            blurRadius: 2,
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _MusicStyle.paperSoft,
          borderRadius: BorderRadius.circular(6),
          image: const DecorationImage(
            image: AssetImage('assets/images/PaperTexture.png'),
            fit: BoxFit.cover,
            opacity: .3,
          ),
          border: Border.all(color: _MusicStyle.border, width: 1.2),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: AspectRatio(
            aspectRatio: 1,
            child: _DynamicTrackImage(track: track),
          ),
        ),
      ),
    );
  }
}

class _DynamicTrackImage extends StatelessWidget {
  const _DynamicTrackImage({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    if (track.coverUrl != null) {
      return Image.network(
        track.coverUrl!,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const _AlbumPlaceholder(),
      );
    }

    return const _AlbumPlaceholder();
  }
}

class _AlbumPlaceholder extends StatelessWidget {
  const _AlbumPlaceholder();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFE8E1D8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Center(
        child: Icon(
          Icons.album_outlined,
          size: 52,
          color: _MusicStyle.copper,
        ),
      ),
    );
  }
}

class _CompatibilitySection extends StatelessWidget {
  const _CompatibilitySection({
    required this.state,
    required this.onRetry,
  });

  final AsyncValue<WeeklyMusicDigest?> state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _SectionHeader(
          title: 'Compatibilidad semanal',
          assetPath: 'assets/images/heart_3d.png',
          fallbackIcon: Icons.favorite_rounded,
        ),
        const SizedBox(height: 13),
        state.when(
          loading: () => const _InlineLoadingBlock(
            title: 'Calculando afinidad musical...',
          ),
          error: (error, _) => _ErrorBlock(
            message: '$error',
            onRetry: onRetry,
          ),
          data: (compatibility) {
            if (compatibility == null) {
              return const _EmptyBlock(
                message: 'Abre ajustes para definir los usuarios de Last.fm.',
              );
            }
            return _CompatibilityCard(
              compatibility: compatibility.compatibility,
            );
          },
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.fallbackIcon,
    this.assetPath,
  });

  final String title;
  final String? assetPath;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        if (assetPath == null)
          _ShadowedIcon(
            icon: fallbackIcon,
            size: 24,
          )
        else
          _HeaderAssetIcon(
            assetPath: assetPath!,
            fallbackIcon: fallbackIcon,
            size: 33,
          ),
        const SizedBox(width: 9),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              title,
              maxLines: 1,
              style: _MusicStyle.serifTitle(context, size: 23),
            ),
          ),
        ),
      ],
    );
  }
}

class _CompatibilityCard extends StatelessWidget {
  const _CompatibilityCard({required this.compatibility});

  final WeeklyCompatibility compatibility;

  @override
  Widget build(BuildContext context) {
    final score = compatibility.score.clamp(0, 100);
    final ratio = score / 100;

    String label;
    if (score >= 75) {
      label = 'Conexion altisima';
    } else if (score >= 45) {
      label = 'Buena compatibilidad';
    } else {
      label = 'Diferentes vibes';
    }

    final comparedArtists =
        '${compatibility.selfArtistCount} + ${compatibility.partnerArtistCount}';
    final comparedTracks =
        '${compatibility.selfTrackCount} + ${compatibility.partnerTrackCount}';
    final comparedAlbums =
        '${compatibility.selfAlbumCount} + ${compatibility.partnerAlbumCount}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _CompatibilityFact(
                          value: compatibility.sharedArtistCount.toString(),
                          label: 'artistas coincidentes',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CompatibilityFact(
                          value: compatibility.sharedTrackCount.toString(),
                          label: 'canciones coincidentes',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _CompatibilityFact(
                          value: comparedArtists,
                          label: 'artistas comparados',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CompatibilityFact(
                          value: comparedTracks,
                          label: 'canciones comparadas',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _CompatibilityFact(
                          value: compatibility.sharedAlbumCount.toString(),
                          label: 'albumes compartidos',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _CompatibilityFact(
                          value: comparedAlbums,
                          label: 'albumes comparados',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            _CompatibilityCatCoin(score: score, ratio: ratio, label: label),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          compatibility.summary,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 11),
        Column(
          children: compatibility.factors
              .map((factor) => _CompatibilityFactorMeter(factor: factor))
              .toList(),
        ),
        const SizedBox(height: 13),
        if (compatibility.sharedArtists.isEmpty &&
            compatibility.sharedTracks.isEmpty &&
            compatibility.sharedAlbums.isEmpty &&
            compatibility.sharedTags.isEmpty)
          Text(
            'Aun no hay coincidencias claras esta semana.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          )
        else ...<Widget>[
          if (compatibility.sharedArtists.isNotEmpty)
            Text(
              'Artistas compartidos',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          if (compatibility.sharedArtists.isNotEmpty) const SizedBox(height: 7),
          if (compatibility.sharedArtists.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: compatibility.sharedArtists
                  .map((artist) => _CopperTagChip(label: artist))
                  .toList(),
            ),
          if (compatibility.sharedTracks.isNotEmpty) const SizedBox(height: 12),
          if (compatibility.sharedTracks.isNotEmpty)
            Text(
              'Canciones compartidas',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          if (compatibility.sharedTracks.isNotEmpty) const SizedBox(height: 7),
          if (compatibility.sharedTracks.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: compatibility.sharedTracks
                  .map((track) => _CopperTagChip(label: track))
                  .toList(),
            ),
          if (compatibility.sharedAlbums.isNotEmpty) const SizedBox(height: 12),
          if (compatibility.sharedAlbums.isNotEmpty)
            Text(
              'Albumes compartidos',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          if (compatibility.sharedAlbums.isNotEmpty) const SizedBox(height: 7),
          if (compatibility.sharedAlbums.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: compatibility.sharedAlbums
                  .map((album) => _CopperTagChip(label: album))
                  .toList(),
            ),
        ],
      ],
    );
  }
}

class _CompatibilityFactorMeter extends StatelessWidget {
  const _CompatibilityFactorMeter({required this.factor});

  final CompatibilityFactor factor;

  @override
  Widget build(BuildContext context) {
    final ratio = factor.score.clamp(0, 100) / 100;
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 74,
            child: Text(
              factor.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: _MusicStyle.ink,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 7,
                backgroundColor: _MusicStyle.border.withValues(alpha: .72),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  _MusicStyle.copper,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 34,
            child: Text(
              '${factor.score}%',
              textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w900,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MusicalCrossingsSection extends StatelessWidget {
  const _MusicalCrossingsSection({
    required this.state,
    required this.onRetry,
  });

  final AsyncValue<WeeklyMusicDigest?> state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _SectionHeader(
          title: 'Cruces musicales',
          assetPath: 'assets/images/heart_3d.png',
          fallbackIcon: Icons.hub_rounded,
        ),
        const SizedBox(height: 13),
        state.when(
          loading: () => const _InlineLoadingBlock(
            title: 'Buscando cruces...',
          ),
          error: (error, _) => _ErrorBlock(
            message: '$error',
            onRetry: onRetry,
          ),
          data: (digest) {
            if (digest == null) {
              return const _EmptyBlock(
                message: 'Abre ajustes para definir los usuarios de Last.fm.',
              );
            }
            if (digest.crossings.isEmpty) {
              return const _EmptyBlock(
                message: 'Esta semana no hay cruces claros todavia.',
              );
            }
            return Column(
              children: digest.crossings
                  .map((crossing) => _MusicalCrossingTile(crossing: crossing))
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _MusicalCrossingTile extends StatelessWidget {
  const _MusicalCrossingTile({required this.crossing});

  final MusicalCrossing crossing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                Icons.compare_arrows_rounded,
                color: _MusicStyle.caramel,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      crossing.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: _MusicStyle.ink,
                            fontWeight: FontWeight.w900,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      crossing.detail,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (crossing.items.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 28),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: crossing.items
                    .map((item) => _CopperTagChip(label: item))
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeeklyRecapSection extends StatelessWidget {
  const _WeeklyRecapSection({
    required this.state,
    required this.onRetry,
  });

  final AsyncValue<WeeklyMusicDigest?> state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _SectionHeader(
          title: 'Recap semanal',
          fallbackIcon: Icons.auto_awesome_rounded,
        ),
        const SizedBox(height: 13),
        state.when(
          loading: () => const _InlineLoadingBlock(
            title: 'Preparando recap...',
          ),
          error: (error, _) => _ErrorBlock(
            message: '$error',
            onRetry: onRetry,
          ),
          data: (digest) {
            if (digest == null) {
              return const _EmptyBlock(
                message: 'Abre ajustes para definir los usuarios de Last.fm.',
              );
            }
            return _WeeklyRecapCard(recap: digest.recap);
          },
        ),
      ],
    );
  }
}

class _WeeklyRecapCard extends StatelessWidget {
  const _WeeklyRecapCard({required this.recap});

  final WeeklyMusicRecap recap;

  @override
  Widget build(BuildContext context) {
    final facts = <_RecapFactData>[
      _RecapFactData(
        value: recap.selfTopArtist ?? '-',
        label: 'tu artista',
      ),
      _RecapFactData(
        value: recap.partnerTopArtist ?? '-',
        label: 'su artista',
      ),
      _RecapFactData(
        value: recap.sharedMood ?? '-',
        label: 'vibe comun',
      ),
      _RecapFactData(
        value: '${recap.selfScrobbles} + ${recap.partnerScrobbles}',
        label: 'scrobbles top',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          recap.summary,
          style: _MusicStyle.serifBody(
            context,
            size: 19,
            weight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: facts.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            mainAxisExtent: 62,
          ),
          itemBuilder: (context, index) {
            final fact = facts[index];
            return _RecapFact(fact: fact);
          },
        ),
        if (recap.sharedHighlight != null ||
            recap.discoveryForSelf != null ||
            recap.discoveryForPartner != null) ...<Widget>[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (recap.sharedHighlight != null)
                _CopperTagChip(label: 'Comun: ${recap.sharedHighlight!}'),
              if (recap.discoveryForSelf != null)
                _CopperTagChip(label: 'Para ti: ${recap.discoveryForSelf!}'),
              if (recap.discoveryForPartner != null)
                _CopperTagChip(
                  label: 'Para pareja: ${recap.discoveryForPartner!}',
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _RecapFact extends StatelessWidget {
  const _RecapFact({required this.fact});

  final _RecapFactData fact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            fact.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: _MusicStyle.ink,
                  fontWeight: FontWeight.w900,
                ),
          ),
          const SizedBox(height: 3),
          Text(
            fact.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}

class _RecapFactData {
  const _RecapFactData({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;
}

class _CompatibilityCatCoin extends StatelessWidget {
  const _CompatibilityCatCoin({
    required this.score,
    required this.ratio,
    required this.label,
  });

  final int score;
  final double ratio;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 94,
      child: Column(
        children: <Widget>[
          SizedBox.square(
            dimension: 82,
            child: CustomPaint(
              painter: _CompatibilityRingPainter(ratio: ratio),
              child: const Center(
                child: Icon(
                  Icons.favorite_rounded,
                  color: _MusicStyle.copper,
                  size: 44,
                ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '$score%',
            style: _MusicStyle.serifTitle(context, size: 24, height: .9),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: _MusicStyle.ink.withValues(alpha: .72),
                  fontWeight: FontWeight.w900,
                  height: 1,
                ),
          ),
        ],
      ),
    );
  }
}

class _CompatibilityRingPainter extends CustomPainter {
  const _CompatibilityRingPainter({required this.ratio});

  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 4;
    final basePaint = Paint()
      ..color = _MusicStyle.border.withValues(alpha: .9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final progressPaint = Paint()
      ..shader = const SweepGradient(
        colors: <Color>[
          _MusicStyle.copper,
          _MusicStyle.gold,
          _MusicStyle.greenLight,
          _MusicStyle.copper,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, basePaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * ratio.clamp(0.0, 1.0),
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CompatibilityRingPainter oldDelegate) {
    return oldDelegate.ratio != ratio;
  }
}

class _CompatibilityFact extends StatelessWidget {
  const _CompatibilityFact({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _MusicStyle.serifTitle(context, size: 24, height: 1),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w800,
                height: 1.05,
              ),
        ),
      ],
    );
  }
}

class _CopperTagChip extends StatelessWidget {
  const _CopperTagChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            _MusicStyle.copperLight,
            _MusicStyle.copperDark,
            _MusicStyle.copper,
          ],
        ),
        border: Border.all(color: _MusicStyle.copperDark, width: 1),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x22000000),
            offset: Offset(0, 2),
            blurRadius: 3,
          ),
        ],
      ),
      child: Container(
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: _MusicStyle.cream,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xBBFFFFFF)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 145),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _MusicStyle.ink,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      ),
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _scaleAnimation = Tween<double>(begin: 0.85, end: 1.2).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: const _Dot(color: _MusicStyle.greenLight),
    );
  }
}

class _StaticDot extends StatelessWidget {
  const _StaticDot();

  @override
  Widget build(BuildContext context) {
    return const _Dot(color: _MusicStyle.brick);
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _InlineLoadingBlock extends StatelessWidget {
  const _InlineLoadingBlock({
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 210,
      child: SharedLoadingState(
        title: title,
        message: 'Revisando los datos de Last.fm...',
        icon: Icons.music_note_rounded,
        accentColor: _MusicStyle.copper,
      ),
    );
  }
}

class _EmptyBlock extends StatelessWidget {
  const _EmptyBlock({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _MusicStyle.ink,
            ),
      ),
    );
  }
}

class _ErrorBlock extends StatelessWidget {
  const _ErrorBlock({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Icon(
              Icons.warning_amber_rounded,
              color: _MusicStyle.brick,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'No se pudo cargar la musica.',
                style: _MusicStyle.serifTitle(context, size: 20),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          message,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _MusicStyle.ink,
              ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: _MusicStyle.copperDark,
            side: const BorderSide(color: _MusicStyle.copper),
          ),
          onPressed: onRetry,
          icon: const AppAssetIcon(
            AppIconAssets.reintentar,
            size: 19,
            fallback: Icon(Icons.refresh_rounded),
          ),
          label: const Text('Reintentar'),
        ),
      ],
    );
  }
}
