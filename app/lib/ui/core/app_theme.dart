import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

const themeScheme = FlexScheme.jungle;
const themeFont = 'Nunito';

const _lightBlendLevel = 7;
const _darkBlendLevel = 13;

const _subThemes = FlexSubThemesData(
  interactionEffects: true,
  tintedDisabledControls: true,
  useM2StyleDividerInM3: true,
  inputDecoratorIsFilled: false,
  inputDecoratorBorderType: FlexInputBorderType.outline,
  alignedDropdown: true,
  navigationRailUseIndicator: true,
);

TextTheme _textTheme(Brightness brightness) => GoogleFonts.getTextTheme(
  themeFont,
  ThemeData(brightness: brightness).textTheme,
);

ThemeData buildLightTheme() => FlexThemeData.light(
  scheme: themeScheme,
  useMaterial3: true,
  surfaceMode: FlexSurfaceMode.highScaffoldLowSurface,
  blendLevel: _lightBlendLevel,
  subThemesData: _subThemes,
  visualDensity: FlexColorScheme.comfortablePlatformDensity,
  textTheme: _textTheme(Brightness.light),
);

ThemeData buildDarkTheme() => FlexThemeData.dark(
  scheme: themeScheme,
  useMaterial3: true,
  surfaceMode: FlexSurfaceMode.highScaffoldLowSurface,
  blendLevel: _darkBlendLevel,
  subThemesData: _subThemes,
  visualDensity: FlexColorScheme.comfortablePlatformDensity,
  textTheme: _textTheme(Brightness.dark),
);
