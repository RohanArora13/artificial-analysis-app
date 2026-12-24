import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../config.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../theme.dart';
import 'svg_styles.dart';

const _markPath =
    '<path d="M46.22 52.82H52.82V39.61H39.61V52.82Z"/>'
    '<path d="M26.41 0L13.2 13.2H0V26.41H19.81L33.01 13.2H39.61V0Z"/>'
    '<path d="M26.41 26.41L13.2 39.61H0V52.82H19.81L33.01 39.61H39.61V26.41Z"/>'
    '<path d="M52.82 26.41V13.2H39.61V26.41Z"/>';

/// The Artificial Analysis mark, without a background.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 16, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 52.82 52.82">$_markPath</svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}

/// The mark in the black pill from the site's header.
class BrandPill extends StatelessWidget {
  const BrandPill({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Artificial Analysis',
    child: Container(
      width: 40,
      height: 36,
      alignment: Alignment.center,
      decoration: ShapeDecoration(color: context.colors.selected, shape: StadiumBorder()),
      child: BrandMark(color: context.colors.onSelected),
    ),
  );
}

/// The logo line that the data terms require on every chart.
class Attribution extends StatelessWidget {
  const Attribution({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Source: Artificial Analysis',
    excludeSemantics: true,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        BrandMark(size: 11, color: context.colors.accent),
        const SizedBox(width: 5),
        Flexible(
          child: Text('Artificial Analysis', style: serif(14, color: context.colors.muted)),
        ),
      ],
    ),
  );
}

/// Logo files on artificialanalysis.ai, keyed by creator name in lower case with
/// everything but letters and digits removed.
const _logoFiles = {
  'acestudio': 'ace-studio.svg',
  'ai2': 'ai2.svg',
  'ai21labs': 'ai21.svg',
  'airy': 'airy.svg',
  'alibaba': 'alibaba.svg',
  'alibabaath': 'alibaba.svg',
  'allenai': 'ai2.svg',
  'alleninstituteforai': 'ai2.svg',
  'amazon': 'amazon.svg',
  'anthropic': 'anthropic.svg',
  'apodex': 'apodex.svg',
  'apple': 'apple.svg',
  'assemblyai': 'assemblyai.png',
  'async': 'async.jpg',
  'baidu': 'baidu.svg',
  'blackforestlabs': 'blackforestlabs.svg',
  'blandai': 'bland.png',
  'breezeblue': 'breezeblue.jpg',
  'bria': 'bria.svg',
  'bytedanceseed': 'bytedance.svg',
  'canva': 'canva.svg',
  'cartesia': 'cartesia.svg',
  'celeris': 'celeris.svg',
  'cofeai': 'cofe-ai.jpg',
  'cohere': 'cohere.svg',
  'coqui': 'coqui.png',
  'creatify': 'creatify.svg',
  'deepgram': 'deepgram.svg',
  'deepseek': 'deepseek.svg',
  'deepslate': 'deepslate.png',
  'elevenlabs': 'elevenlabs.svg',
  'fal': 'fal.svg',
  'fishaudio': 'fishaudio.svg',
  'gladia': 'gladia.svg',
  'google': 'google.svg',
  'googledeepmind': 'google.svg',
  'gradium': 'gradium.svg',
  'heygen': 'heygen.svg',
  'hidream': 'hidream.png',
  'hithink': 'hithink.svg',
  'huggingface': 'huggingface.svg',
  'humeai': 'humeai.svg',
  'ibm': 'ibm.svg',
  'ideogram': 'ideogram.svg',
  'inception': 'inceptionlabs.svg',
  'inceptionlabs': 'inceptionlabs.svg',
  'inclusionai': 'inclusionai.jpg',
  'inworld': 'inworld.svg',
  'kimi': 'kimi.jpg',
  'klingai': 'klingai.svg',
  'kokoro': 'kokoro.jpg',
  'krafton': 'krafton.svg',
  'krea': 'krea.svg',
  'kugelaudio': 'kugelaudio.svg',
  'kyutai': 'kyutai.svg',
  'lightricks': 'lightricks.svg',
  'lingxintelligence': 'lingx.svg',
  'liquidai': 'liquidai.svg',
  'lokutor': 'lokutor.svg',
  'longcat': 'longcat.svg',
  'lumalabs': 'lumalabs.svg',
  'mayaresearch': 'maya.jpg',
  'meta': 'meta.svg',
  'metavoice': 'metavoice.png',
  'microsoft': 'microsoft.svg',
  'microsoftai': 'microsoft-ai.svg',
  'microsoftazure': 'microsoft.svg',
  'migu': 'migu.svg',
  'minimax': 'minimax.svg',
  'mistral': 'mistral.svg',
  'mistralai': 'mistral.svg',
  'modulate': 'modulate.svg',
  'moonshotai': 'kimi.jpg',
  'multiversecomputing': 'multiversecomputing.svg',
  'mureka': 'mureka.svg',
  'murfai': 'murfai.svg',
  'naceai': 'nace.svg',
  'neuphonic': 'neuphonic.svg',
  'nlpearl': 'nlpearl.svg',
  'noiz': 'noiz.svg',
  'nousresearch': 'nousresearch.jpg',
  'nvidia': 'nvidia.svg',
  'openai': 'openai.svg',
  'openbmb': 'openbmb.svg',
  'openvoice': 'openvoice.svg',
  'perplexity': 'perplexity.svg',
  'phonic': 'phonic.svg',
  'pixverse': 'pixverse.svg',
  'prunaai': 'pruna.svg',
  'reflection': 'reflection.svg',
  'reflectionai': 'reflection.svg',
  'rekaai': 'reka.svg',
  'resembleai': 'resembleai.jpg',
  'reson8': 'reson8.svg',
  'revai': 'revai.png',
  'rime': 'rime.svg',
  'runway': 'runway.svg',
  'salesforce': 'salesforce.svg',
  'sandai': 'sandai.svg',
  'sapiensai': 'sapiens.svg',
  'sarvam': 'sarvam.svg',
  'servicenow': 'servicenow.svg',
  'silmaai': 'silma.svg',
  'skyworkai': 'skywork.svg',
  'smallestai': 'smallestai.svg',
  'sonauto': 'sonauto.png',
  'soniox': 'soniox.svg',
  'spacexai': 'spacexai.svg',
  'speechifyai': 'speechifyai.svg',
  'speechmatics': 'speechmatics.png',
  'stabilityai': 'stabilityai.png',
  'stepfun': 'stepfun.svg',
  'styletts': 'styletts.png',
  'subquadratic': 'subquadratic.svg',
  'suno': 'suno.png',
  'tencent': 'tencent-hy.svg',
  'thinkingmachines': 'thinking-machines.svg',
  'thinkingmachineslab': 'thinking-machines.svg',
  'upstage': 'upstage.svg',
  'utopaistudios': 'utopai.svg',
  'videorebirth': 'video-rebirth.jpg',
  'vidu': 'vidu.svg',
  'vitamllm': 'vita-mllm.jpg',
  'vuilabs': 'vuilabs.jpg',
  'xai': 'spacexai.svg',
  'xiaomi': 'xiaomi.svg',
  'yoob': 'yoob.svg',
  'zai': 'zai.svg',
  'zoom': 'zoom.svg',
  'zyphra': 'zyphra.svg',
};

Uri? logoUri(String creatorName) {
  final file = _logoFiles[creatorName.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '')];
  return file == null ? null : Uri.parse('$siteUrl/img/logos/$file');
}

class _LogoLoader extends SvgNetworkLoader {
  const _LogoLoader(super.url);

  @override
  String provideSvg(Uint8List? message) => inlineSvgStyles(super.provideSvg(message));
}

/// A creator's logo from the site, or its initial in its brand color.
class CreatorLogo extends StatelessWidget {
  const CreatorLogo(this.creator, {super.key, this.size = 20});

  final Creator creator;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = colorFor(context, creator);
    final initial = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size / 5)),
      child: Text(
        creator.name.characters.firstOrNull?.toUpperCase() ?? '?',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: context.colors.textOn(color),
          fontSize: size * 0.55,
          height: 1,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final uri = logoUri(creator.name)?.toString();
    if (uri == null) return ExcludeSemantics(child: initial);
    final tile = context.colors.logoTile;
    // Covers the tile while there is no logo to show.
    final fallback = OverflowBox(maxWidth: size, maxHeight: size, child: initial);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: tile == null ? null : EdgeInsets.all(size * 0.1),
        decoration: tile == null
            ? null
            : BoxDecoration(color: tile, borderRadius: BorderRadius.circular(size / 5)),
        child: uri.endsWith('.svg')
            ? SvgPicture(
                _LogoLoader(uri),
                placeholderBuilder: (_) => fallback,
                errorBuilder: (_, _, _) => fallback,
              )
            : Image.network(uri, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

/// The color the site uses for this creator, or the theme's accent if there is none.
Color colorFor(BuildContext context, Creator creator) =>
    switch (RepositoryScope.of(context).colorOf(creator)) {
      final color? => context.colors.readable(color),
      null => context.colors.accent,
    };
