import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_localizations.dart';

class IntroSliderScreen extends StatefulWidget {
  const IntroSliderScreen({super.key, required this.onFinish});

  final Future<void> Function() onFinish;

  @override
  State<IntroSliderScreen> createState() => _IntroSliderScreenState();
}

class _IntroSliderScreenState extends State<IntroSliderScreen> {
  final PageController _controller = PageController();
  static const _totalSlides = 3;
  int _index = 0;
  bool _finishing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleNext() async {
    if (_finishing) return;
    final isLast = _index == _totalSlides - 1;
    if (!isLast) {
      await _controller.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
      return;
    }

    setState(() => _finishing = true);
    await widget.onFinish();
    if (!mounted) return;
    setState(() => _finishing = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final slides = <_IntroSlideData>[
      _IntroSlideData(
        title: l10n.t('intro.slide1Title'),
        subtitle: l10n.t('intro.slide1Subtitle'),
      ),
      _IntroSlideData(
        title: l10n.t('intro.slide2Title'),
        subtitle: l10n.t('intro.slide2Subtitle'),
      ),
      _IntroSlideData(
        title: l10n.t('intro.slide3Title'),
        subtitle: l10n.t('intro.slide3Subtitle'),
      ),
    ];

    return Scaffold(
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: slides.length,
            onPageChanged: (value) => setState(() => _index = value),
            itemBuilder: (context, index) {
              final slide = slides[index];
              final imageUrl = index < AppConstants.introImageUrls.length
                  ? AppConstants.introImageUrls[index]
                  : '';

              return _IntroSlide(
                imageUrl: imageUrl,
                title: slide.title,
                subtitle: slide.subtitle,
              );
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _finishing
                          ? null
                          : () async {
                              setState(() => _finishing = true);
                              await widget.onFinish();
                              if (!mounted) return;
                              setState(() => _finishing = false);
                            },
                      child: Text(l10n.t('intro.skip')),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List<Widget>.generate(slides.length, (i) {
                      final active = i == _index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _finishing ? null : _handleNext,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: colorScheme.primary,
                      ),
                      child: Text(
                        _finishing
                            ? l10n.t('common.loading')
                            : (_index == slides.length - 1
                                ? l10n.t('intro.getStarted')
                                : l10n.t('intro.next')),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroSlide extends StatelessWidget {
  const _IntroSlide({
    required this.imageUrl,
    required this.title,
    required this.subtitle,
  });

  final String imageUrl;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (imageUrl.isNotEmpty)
          Image.network(
            imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                _fallbackBackground(),
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return _fallbackBackground();
            },
          )
        else
          _fallbackBackground(),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.25),
                Colors.black.withValues(alpha: 0.45),
                Colors.black.withValues(alpha: 0.75),
              ],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 80, 24, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 400),
                  style: textTheme.headlineMedium!.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                  child: Text(title),
                ),
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  style: textTheme.bodyLarge?.copyWith(
                    color: Colors.white.withValues(alpha: 0.90),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _fallbackBackground() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF48324F),
            Color(0xFF1E1A2F),
            Color(0xFF0F1221),
          ],
        ),
      ),
    );
  }
}

class _IntroSlideData {
  const _IntroSlideData({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}
