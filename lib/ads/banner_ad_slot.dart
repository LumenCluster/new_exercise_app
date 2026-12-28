import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_free_session.dart';
import 'ad_ids.dart';
import 'ad_logger.dart';
import 'ads_bootstrap.dart';

class BannerAdSlot extends StatefulWidget {
  final EdgeInsets margin;
  const BannerAdSlot({super.key, this.margin = EdgeInsets.zero});

  @override
  State<BannerAdSlot> createState() => _BannerAdSlotState();
}

class _BannerAdSlotState extends State<BannerAdSlot>
    with WidgetsBindingObserver {
  BannerAd? _banner;
  bool _loading = false;
  int _retry = 0;
  Timer? _retryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _banner?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _banner != null) {
      AdLog.skipped('banner', 'backgrounded');
      _banner?.dispose();
      _banner = null;
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed) {
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted || _loading || _banner != null) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed &&
        WidgetsBinding.instance.lifecycleState != null) {
      AdLog.skipped('banner', 'backgrounded');
      return;
    }
    if (AdFreeSession.instance.isActive) {
      AdLog.skipped('banner', 'ad-free-session');
      return;
    }
    if (AdIds.banner.isEmpty) {
      AdLog.skipped('banner', 'no-unit-configured');
      return;
    }
    _loading = true;
    await AdsBootstrap.ensureInitialized();
    if (!mounted) {
      _loading = false;
      return;
    }
    final width = (MediaQuery.sizeOf(context).width -
            widget.margin.horizontal)
        .truncate();
    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
      width,
    );
    if (!mounted || size == null) {
      _loading = false;
      return;
    }
    AdLog.requested('banner', AdIds.banner);
    _banner = BannerAd(
      adUnitId: AdIds.banner,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          _retry = 0;
          AdLog.loaded('banner');
          if (mounted) setState(() {});
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          _banner = null;
          AdLog.failed('banner', error);
          if (!mounted || _retry >= 3) return;
          final delay = Duration(seconds: 2 * (1 << _retry));
          _retry++;
          _retryTimer = Timer(delay, _load);
          setState(() {});
        },
        onAdOpened: (_) => AdLog.showed('banner'),
      ),
    );
    await _banner!.load();
    _loading = false;
  }

  @override
  Widget build(BuildContext context) {
    if (_banner == null) return const SizedBox.shrink();
    return Padding(
      padding: widget.margin,
      child: SizedBox(
        width: _banner!.size.width.toDouble(),
        height: _banner!.size.height.toDouble(),
        child: AdWidget(ad: _banner!),
      ),
    );
  }
}
