#!/usr/bin/env python3
"""Check the selected header template and theme resources before building."""
import argparse
from pathlib import Path
import xml.etree.ElementTree as ET


KEY = "{http://schemas.microsoft.com/winfx/2006/xaml}Key"


def expect(actual, expected, label):
    if actual != expected:
        raise SystemExit(f"{label}: expected {expected!r}, got {actual!r}")


def resource(root, kind, key):
    matches = root.findall(f".//{{*}}{kind}[@{KEY}='{key}']")
    expect(len(matches), 1, key)
    return matches[0]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    args = parser.parse_args()
    app = ET.parse(args.source / "src/cascadia/TerminalApp/App.xaml")
    template = resource(app, "DataTemplate", "LFSelectedTabOutline")
    outer, inner = template.findall(".//{*}Border")
    expect(outer.find("{*}Border"), inner, "nested strokes")
    expect(outer.get("IsHitTestVisible"), "False", "input passthrough")
    for border, side in ((outer, "Outer"), (inner, "Inner")):
        expect(border.get("Opacity", "1"), "1", side)
        expect(border.get("BorderBrush"), "{ThemeResource LFSelectedTab" + side + "Brush}", side)
    expect(outer.get("BorderThickness"), "{ThemeResource LFSelectedTabOuterThickness}", "outer width")
    expect(outer.get("CornerRadius"), "8,8,0,0", "outer radius")
    expect(inner.get("BorderThickness"), "1,1,1,0", "inner width")
    expect(inner.get("CornerRadius"), "{ThemeResource LFSelectedTabInnerRadius}", "inner radius")
    for theme in ("Dark", "Light", "HighContrast"):
        dictionary = resource(app, "ResourceDictionary", theme)
        hc = theme == "HighContrast"
        outer_color = "{StaticResource SystemColorWindowTextColor}" if hc else "#990B0D12"
        inner_color = "{StaticResource SystemColorWindowColor}" if hc else "#00000000"
        for side, color in (("Outer", outer_color), ("Inner", inner_color)):
            brush = resource(dictionary, "SolidColorBrush", f"LFSelectedTab{side}Brush")
            expect(brush.get("Color"), color, f"{theme} {side}")
            expect(brush.get("Opacity", "1"), "1", f"{theme} {side} opacity")
        thickness = resource(dictionary, "Thickness", "LFSelectedTabOuterThickness")
        radius = resource(dictionary, "CornerRadius", "LFSelectedTabInnerRadius")
        expect(thickness.text, "2,2,2,0" if hc else "1,1,1,0", theme)
        expect(radius.text, "6,6,0,0" if hc else "7,7,0,0", theme)
        print(f"PASS  {theme} selected tab outline")


if __name__ == "__main__":
    main()
