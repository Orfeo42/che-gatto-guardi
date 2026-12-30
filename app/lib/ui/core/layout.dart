import 'package:material_ui/material_ui.dart';

const double contentMaxWidth = 720;
const double wideDetailBreakpoint = 960;
const double pagePadding = 16;
const double gap = 8;
const double sectionGap = 24;
const double thumbnailSize = 48;
const double photoSize = 240;
const double dialogFieldGap = 12;
const int notesMaxLines = 4;
const double fabClearance = 80;
const double pickerHeight = 420;
const double largeTextScale = 1.3;
const double textScaleSample = 14;

bool usesLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(textScaleSample) >
    textScaleSample * largeTextScale;
