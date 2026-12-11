import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdService {
  AdService._();
  static final AdService instance = AdService._();

  // ID de teste oficial do Google (Android Rewarded) vs seu bloco real
  static const String _testRewardedId = 'ca-app-pub-3940256099942544/5224354917';
  static const String _prodRewardedId = 'ca-app-pub-4236704210823423/1612738527';

  // Permite desativar anúncios no build se quiser: --dart-define=ADS_ENABLED=false
  static const bool adsEnabled =
      bool.fromEnvironment('ADS_ENABLED', defaultValue: true);

  String get _adUnitId => kDebugMode ? _testRewardedId : _prodRewardedId;

  RewardedAd? _rewardedAd;
  bool _carregando = false;

  void carregarAnuncioPremiado() {
    if (!adsEnabled || _carregando || _rewardedAd != null) return;
    _carregando = true;

    RewardedAd.load(
      adUnitId: _adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedAd = ad;
          _carregando = false;
        },
        onAdFailedToLoad: (error) {
          _rewardedAd = null;
          _carregando = false;
        },
      ),
    );
  }

  /// Exibe o anúncio premiado mediante escolha do usuário e executa [onLiberado].
  /// Se o anúncio ainda não estiver carregado (ex.: offline), libera o acesso para não travar o app.
  Future<void> solicitarAcessoComAnuncio(
    BuildContext context, {
    required String tituloRecurso,
    required VoidCallback onLiberado,
  }) async {
    if (!adsEnabled) {
      onLiberado();
      return;
    }

    if (_rewardedAd == null) {
      carregarAnuncioPremiado();
      onLiberado();
      return;
    }

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Acessar $tituloRecurso'),
        content: const Text(
          'Assista a um rápido anúncio para liberar este recurso.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Assistir anúncio'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    final ad = _rewardedAd;
    _rewardedAd = null;

    if (ad == null) {
      onLiberado();
      carregarAnuncioPremiado();
      return;
    }

    bool recompensaGanha = false;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        carregarAnuncioPremiado();
        if (recompensaGanha) {
          onLiberado();
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        carregarAnuncioPremiado();
        onLiberado();
      },
    );

    ad.show(
      onUserEarnedReward: (ad, reward) {
        recompensaGanha = true;
      },
    );
  }

  /// Incrementa o contador de lançamentos; a cada 5 lançamentos oferece o anúncio premiado.
  Future<void> registrarLancamentoEVerificarAnuncio(BuildContext context) async {
    if (!adsEnabled) return;

    final prefs = await SharedPreferences.getInstance();
    final atual = (prefs.getInt('contador_lancamentos_ad') ?? 0) + 1;

    if (atual >= 5) {
      await prefs.setInt('contador_lancamentos_ad', 0);
      if (!context.mounted) return;
      await solicitarAcessoComAnuncio(
        context,
        tituloRecurso: 'continuar lançando',
        onLiberado: () {},
      );
    } else {
      await prefs.setInt('contador_lancamentos_ad', atual);
    }
  }
}