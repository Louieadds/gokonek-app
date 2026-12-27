import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import 'api.dart';

/// The look of gokonek.com: blue, white cards on light blue, Poppins.
class Look {
  static const blue = AppConfig.brand, sky = Color(0xFF3B82F6), ink = Color(0xFF1B2547), night = Color(0xFF16181C);
  static const price = Color(0xFF15803D);
  static const fade = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [blue, sky]);

  /// The site's own logo (light pages); a test may put another address here.
  static String logo = 'https://gokonek-media.b-cdn.net/uploads/photos/2026/10/sngine_58b3f1e1d75b2624ce4597c55e045d9a.png';

  static Color priceOn(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? const Color(0xFF4ADE80) : price;

  /// A colour that stays readable on a dark screen.
  static Color on(BuildContext c, Color x) => Theme.of(c).brightness == Brightness.dark ? Color.lerp(x, Colors.white, .45)! : x;

  static BoxDecoration card(BuildContext c, {double r = 14}) {
    final dark = Theme.of(c).brightness == Brightness.dark;
    return BoxDecoration(
      color: Theme.of(c).colorScheme.surface,
      borderRadius: BorderRadius.circular(r),
      border: dark ? Border.all(color: Theme.of(c).colorScheme.outlineVariant) : null,
      boxShadow: dark ? null : const [BoxShadow(color: Color(0x121B2547), blurRadius: 10, offset: Offset(0, 2))],
    );
  }
}

ThemeData gkTheme(bool dark, {List<String>? fallback}) {
  final seed = ColorScheme.fromSeed(seedColor: Look.blue, brightness: dark ? Brightness.dark : Brightness.light);
  final c = dark
      ? seed.copyWith(primary: const Color(0xFF7AA7FF), onPrimary: const Color(0xFF06193F), surface: const Color(0xFF1D2026), onSurface: const Color(0xFFE9ECF4), onSurfaceVariant: const Color(0xFFA9B1C4), surfaceContainerHighest: const Color(0xFF2C313B), surfaceContainerHigh: const Color(0xFF272B34), surfaceContainer: const Color(0xFF23272F), surfaceContainerLow: const Color(0xFF20242B), outlineVariant: const Color(0xFF343A46), secondaryContainer: const Color(0xFF243656), onSecondaryContainer: const Color(0xFFD3E2FF), surfaceTint: Colors.transparent)
      : seed.copyWith(primary: Look.blue, onPrimary: Colors.white, surface: Colors.white, onSurface: Look.ink, onSurfaceVariant: const Color(0xFF5A6684), surfaceContainerHighest: const Color(0xFFEAF0FA), surfaceContainerHigh: Colors.white, surfaceContainer: Colors.white, surfaceContainerLow: Colors.white, outlineVariant: const Color(0xFFDFE6F2), secondaryContainer: const Color(0xFFE3ECFF), onSecondaryContainer: const Color(0xFF1D4FC4), surfaceTint: Colors.transparent);
  final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  const label = TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600, fontSize: 14);
  final button = ButtonStyle(shape: WidgetStatePropertyAll(round), textStyle: WidgetStatePropertyAll(label.copyWith(fontFamilyFallback: fallback)));
  return ThemeData(
    useMaterial3: true,
    colorScheme: c,
    fontFamily: 'Poppins',
    fontFamilyFallback: fallback,
    scaffoldBackgroundColor: c.surface,
    appBarTheme: AppBarTheme(backgroundColor: c.surface, foregroundColor: c.onSurface, elevation: 0, scrolledUnderElevation: 0, titleSpacing: 4, shape: Border(bottom: BorderSide(color: c.outlineVariant)), titleTextStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: fallback, fontSize: 18, fontWeight: FontWeight.w700, color: c.onSurface)),
    filledButtonTheme: FilledButtonThemeData(style: button),
    outlinedButtonTheme: OutlinedButtonThemeData(style: button.copyWith(side: WidgetStatePropertyAll(BorderSide(color: c.outlineVariant)))),
    textButtonTheme: TextButtonThemeData(style: button),
    chipTheme: ChipThemeData(shape: const StadiumBorder(), side: BorderSide(color: c.outlineVariant), showCheckmark: false, selectedColor: c.primary, backgroundColor: c.surface, labelStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: fallback, fontSize: 13, fontWeight: FontWeight.w600, color: c.onSurface), secondaryLabelStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: fallback, fontSize: 13, fontWeight: FontWeight.w600, color: c.onPrimary)),
    inputDecorationTheme: InputDecorationTheme(fillColor: c.surfaceContainerHighest.withValues(alpha: .6), hintStyle: TextStyle(color: c.onSurfaceVariant), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.outlineVariant))),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.surface, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20)))),
    dialogTheme: DialogThemeData(backgroundColor: c.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
    tabBarTheme: TabBarThemeData(dividerColor: c.outlineVariant, labelStyle: label.copyWith(fontFamilyFallback: fallback), unselectedLabelStyle: label.copyWith(fontFamilyFallback: fallback, fontWeight: FontWeight.w500)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: Look.blue, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    navigationBarTheme: NavigationBarThemeData(labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontFamily: 'Poppins', fontFamilyFallback: fallback, fontSize: 11.5, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, color: s.contains(WidgetState.selected) ? c.primary : c.onSurface))),
  );
}

class Logo extends StatelessWidget {
  const Logo({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final words = Text.rich(TextSpan(children: [const TextSpan(text: 'gokonek', style: TextStyle(color: Look.blue)), TextSpan(text: '.com', style: TextStyle(color: c.onSurface))]), maxLines: 1, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800));
    if (Theme.of(context).brightness == Brightness.dark || !Look.logo.startsWith('http')) return words;
    return CachedNetworkImage(imageUrl: Look.logo, width: 160, height: 34, fit: BoxFit.cover, // the picture has wide empty sides
         placeholder: (_, __) => words, errorWidget: (_, __, ___) => words);
  }
}

/// The header pictures and words of the website (gkapp/heads.php). They follow the website, so a new cover needs no app update.
class Heads {
  static final now = ValueNotifier<Json>({});
  static Future<void> load() async {
    if (now.value.isEmpty) { final j = await Saved.read('heads'); if (j != null) now.value = j; }
    try {
      final h = (await GkApi.get('heads'))['heads'];
      if (h is Map) { now.value = Map<String, dynamic>.from(h); Saved.write('heads', now.value); }
    } catch (_) {/* the headers of the last time stay */}
  }
}

/// The top of a module or a big page, with its search box. [id] finds the picture and words the website has for it.
class Hero2 extends StatelessWidget {
  final String id, title, text, hint;
  final Color color;
  final TextEditingController? search;
  final VoidCallback? go;
  final List<Widget> below;
  const Hero2({super.key, this.id = '', required this.title, required this.text, required this.color, this.hint = 'Search', this.search, this.go, this.below = const []});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Json>(valueListenable: Heads.now, builder: (context, all, _) {
        final h = all[id] is Map ? all[id] as Map : const {};
        String of(String k, [String or = '']) => '${h[k] ?? ''}'.isEmpty ? or : '${h[k]}';
        final photo = of('photo'), art = of('art'), shelf = [for (final x in (h['shelf'] as List? ?? const [])) if (x is Map) x], dark = Color.lerp(color, Colors.black, .62)!;
        Widget pic(String u, BoxFit fit, {Key? key, double? height}) => CachedNetworkImage(key: key, imageUrl: u, width: double.infinity, height: height, fit: fit, memCacheWidth: fit == BoxFit.cover ? 1080 : 420, fadeInDuration: const Duration(milliseconds: 150), placeholder: (_, __) => SizedBox(height: height), errorWidget: (_, __, ___) => SizedBox(height: height));
        final words = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(of('title', title), style: const TextStyle(color: Colors.white, fontSize: 22, height: 1.2, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(of('text', text), style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4)),
        ]);
        return Container(
          margin: const EdgeInsets.fromLTRB(10, 10, 10, 6),
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(color, Colors.black, .38)!, color])),
          child: Stack(children: [
            if (photo.startsWith('http')) ...[
              Positioned.fill(child: pic(photo, BoxFit.cover, key: const ValueKey('head photo'))),
              // dark enough that white words stay readable on any picture
              Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [dark.withValues(alpha: .88), dark.withValues(alpha: .55)])))),
            ],
            Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (art.startsWith('http')) Row(children: [Expanded(flex: 6, child: words), const SizedBox(width: 8), Expanded(flex: 4, child: pic(art, BoxFit.contain, key: const ValueKey('head art'), height: 108))]) else words,
              if (search != null) ...[
                const SizedBox(height: 14),
                SearchBox(search: search!, go: go, color: color, hint: hint),
              ],
              ...below,
              if (shelf.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                for (final x in shelf) InkWell(onTap: () => Native.open('${x['url']}'), child: SizedBox(width: 82, child: Column(children: [
                  SizedBox(width: 62, height: 62, child: '${x['image']}'.startsWith('http') ? pic('${x['image']}', BoxFit.contain, height: 62) : null),
                  const SizedBox(height: 4),
                  Text('${x['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ]))),
              ]))),
            ])),
          ]),
        );
      });
}

/// The white search box with its arrow. [inside]: small icons at the end of the white box; the x of a typed word is left of them.
class SearchBox extends StatelessWidget {
  final TextEditingController search;
  final VoidCallback? go;
  final Color color;
  final String hint;
  final List<Widget> inside;
  const SearchBox({super.key, required this.search, required this.go, required this.color, this.hint = 'Search', this.inside = const []});
  static const _grey = Color(0xFF5A6684);
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => go?.call(),
            style: const TextStyle(color: Look.ink),
            decoration: InputDecoration(
              isDense: true, filled: true, fillColor: Colors.white, hintText: hint, hintMaxLines: 1, hintStyle: const TextStyle(color: _grey),
              prefixIcon: const Icon(Icons.search, color: _grey),
              prefixIconConstraints: inside.isEmpty ? null : const BoxConstraints(minWidth: 40, minHeight: 48),
              suffixIconConstraints: inside.isEmpty ? null : const BoxConstraints(minHeight: 48),
              suffixIcon: ListenableBuilder(listenable: search, builder: (_, __) {
                final x = search.text.isEmpty ? const SizedBox() : IconButton(tooltip: 'Clear search', padding: inside.isEmpty ? null : EdgeInsets.zero, constraints: inside.isEmpty ? null : const BoxConstraints.tightFor(width: 32, height: 44), icon: const Icon(Icons.close, size: 18, color: _grey), onPressed: () { search.clear(); go?.call(); });
                return inside.isEmpty ? x : Row(mainAxisSize: MainAxisSize.min, children: [x, ...inside, const SizedBox(width: 4)]);
              }),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(tooltip: 'Search now', onPressed: go, style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: color, minimumSize: const Size(48, 48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), icon: const Icon(Icons.arrow_forward)),
      ]);
}

/// A row of small round buttons that scrolls sideways.
class Pills extends StatelessWidget {
  final List<(String, bool, VoidCallback)> l;
  const Pills(this.l, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 6), children: [for (final x in l) Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Center(child: ChoiceChip(label: Text(x.$1), selected: x.$2, onSelected: (_) => x.$3())))]),
      );
}

class Badge2 extends StatelessWidget {
  final String text;
  final Color color;
  const Badge2(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)), child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)));
}
