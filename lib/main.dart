import 'package:imoyu/widgets/common/style.dart';
import 'package:imoyu/widgets/home/home.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(
  MaterialApp(
    title: '摸鱼鱼',
    debugShowCheckedModeBanner: false,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    theme: moyuTheme(),
    home: const Home(),
  ),
);
