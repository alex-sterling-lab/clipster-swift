"""Linux checks only. This does NOT compile Swift or execute XCTest."""
import argparse
import json
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / ".tools"))


def flatten(value, prefix=""):
    result = {}
    for key, item in value.items():
        name = f"{prefix}.{key}" if prefix else key
        result.update(flatten(item, name) if isinstance(item, dict) else {name: item})
    return result


def check(reference=None, parse_swift=False):
    import yaml
    catalog = json.loads((ROOT / "Clipster/Resources/Localizable.xcstrings").read_text())["strings"]
    for key, item in catalog.items():
        values = [item["localizations"][language]["stringUnit"]["value"] for language in ("en", "ru")]
        assert all(values), f"Empty translation: {key}"
        assert set(re.findall(r"\{\w+\}", values[0])) == set(re.findall(r"\{\w+\}", values[1])), key
    keys = json.loads((ROOT / "ClipsterTests/LocalizationKeys.json").read_text())
    assert sorted(catalog) == sorted(keys), "Localization test inventory is out of date"
    imported = None
    if reference:
        for language in ("en", "ru"):
            original = flatten(json.loads((reference / f"{language}.json").read_text()))
            for key, value in original.items():
                assert catalog[key]["localizations"][language]["stringUnit"]["value"] == value, f"Changed source text: {language}/{key}"
            imported = len(original)
    swift_files = sorted((ROOT / "Clipster").rglob("*.swift")) + sorted((ROOT / "ClipsterTests").rglob("*.swift"))
    for path in swift_files:
        for key in re.findall(r'L10n\.text\("([^"\n]+)"', path.read_text()):
            if "\\(" not in key:
                assert key in catalog, f"Missing localization: {path.name}: {key}"
    api_error = (ROOT / "Clipster/Core/Services/APIError.swift").read_text()
    code_block = api_error.split("static let knownCodes", 1)[1].split("]", 1)[0]
    error_codes = re.findall(r'"([A-Za-z_]+)"', code_block)
    for code in error_codes:
        assert f"errorCode.{code}" in catalog, f"Missing API error translation: {code}"
    info = plistlib.loads((ROOT / "Clipster/App/Info.plist").read_bytes())
    assert info["CFBundleDisplayName"] == "Clipster"
    localized_info = json.loads((ROOT / "Clipster/Resources/InfoPlist.xcstrings").read_text())["strings"]
    assert localized_info["CFBundleDisplayName"]["localizations"]["ru"]["stringUnit"]["value"] == "Синичка"
    project = yaml.load((ROOT / "project.yml").read_text(), Loader=yaml.BaseLoader)
    assert project["settings"]["base"]["SWIFT_VERSION"] == "6.0"
    assert project["options"]["deploymentTarget"]["iOS"] == "17.0"
    app_settings = project["targets"]["Clipster"]["settings"]["base"]
    assert app_settings["PRODUCT_BUNDLE_IDENTIFIER"] == "company.sterling.automontage"
    assert app_settings["MARKETING_VERSION"] == "1.1.0"
    for target in project["targets"].values():
        for source in target["sources"]:
            assert (ROOT / source["path"]).exists(), source
    workflow = yaml.load((ROOT / ".github/workflows/build.yml").read_text(), Loader=yaml.BaseLoader)
    assert workflow["jobs"]["simulator"]["runs-on"] == "macos-26"
    commands = "\n".join(step.get("run", "") for step in workflow["jobs"]["simulator"]["steps"])
    for word in ("archive", "exportArchive", "testflight", "app-store", "altool", "notarytool"):
        assert word.lower() not in commands.lower(), word
    assert "build-for-testing" in commands and "test-without-building" in commands
    assert "CODE_SIGNING_ALLOWED=NO" in commands
    parse_result = "not requested"
    if parse_swift:
        from tree_sitter import Language, Parser
        import tree_sitter_swift
        parser = Parser(Language(tree_sitter_swift.language()))
        failures = []
        for path in swift_files:
            data = path.read_bytes()
            root = parser.parse(data).root_node
            stack = [root]
            while stack:
                node = stack.pop()
                if node.type == "ERROR" or node.is_missing:
                    failures.append(f"{path.relative_to(ROOT)}:{node.start_point.row + 1}: {node.type}")
                stack.extend(node.children)
        assert not failures, "\n".join(failures)
        parse_result = "passed (syntax only, no type checking)"
    print(json.dumps({"swift_files": len(swift_files), "localization_keys": len(catalog), "exact_imported_keys": imported,
                      "localized_error_codes": len(error_codes), "json_yaml_plist": "passed", "swift_parse": parse_result,
                      "swift_compilation": "NOT RUN", "xctest": "NOT RUN", "network": "NOT USED"}, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    args = argparse.ArgumentParser()
    args.add_argument("--reference-i18n", type=Path)
    args.add_argument("--parse-swift", action="store_true")
    options = args.parse_args()
    check(options.reference_i18n, options.parse_swift)
