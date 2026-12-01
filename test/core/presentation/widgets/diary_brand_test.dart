import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opennutritracker/core/presentation/splash_screen.dart';
import 'package:opennutritracker/core/presentation/widgets/home_appbar.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/app_theme.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/generated/l10n.dart';

Widget _app(Widget home, {bool dark = false, double scale = 1}) => MaterialApp(
  locale: const Locale('zh'),
  localizationsDelegates: const [
    S.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: S.supportedLocales,
  theme: buildAppTheme(dark ? AppPalette.dark : AppPalette.light),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  routes: {NavigationOptions.mainRoute: (_) => const Text('Ready')},
  home: home,
);

class _HomeBloc extends Fake implements HomeBloc {
  @override
  DateTime get currentDay => DateTime(2026, 11, 29);

  @override
  HomeState get state => HomeInitial();

  @override
  Stream<HomeState> get stream => const Stream.empty();
}

void main() {
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'home date and brand fit small header dark=$dark scale=$scale',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(360, 640);
          addTearDown(tester.view.reset);
          final homeBloc = _HomeBloc();
          locator.registerSingleton<HomeBloc>(homeBloc);
          addTearDown(() => locator.unregister<HomeBloc>());
          var scanTaps = 0;
          await tester.pumpWidget(
            _app(
              Scaffold(appBar: HomeAppbar(onScan: () => scanTaps++)),
              dark: dark,
              scale: scale,
            ),
          );
          await tester.pumpAndSettle();
          final dates = MaterialLocalizations.of(
            tester.element(find.byType(HomeAppbar)),
          );
          expect(find.text(dates.currentDateLabel), findsOneWidget);
          expect(
            find.text(dates.formatMediumDate(homeBloc.currentDay)),
            findsOneWidget,
          );
          final scanButton = find.bySemanticsIdentifier('home-scan-label');
          await tester.tap(scanButton);
          expect(scanTaps, 1);
          final image = tester.widget<SvgPicture>(find.byType(SvgPicture));
          expect(image.semanticsLabel, '饮食日记');
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('new splash mark still routes to the app', (tester) async {
    await tester.pumpWidget(_app(const SplashScreen(userInitialized: true)));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
