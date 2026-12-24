"""One-time, exact migration of the supplied JSON dictionaries. Never reads credentials."""
import argparse
import json
from pathlib import Path


def flatten(value, prefix=""):
    result = {}
    for key, item in value.items():
        name = f"{prefix}.{key}" if prefix else key
        if isinstance(item, dict):
            result.update(flatten(item, name))
        else:
            result[name] = item
    return result


def migrate(source, target):
    catalogs = {lang: flatten(json.loads((source / f"{lang}.json").read_text())) for lang in ("en", "ru")}
    assert catalogs["en"].keys() == catalogs["ru"].keys()
    existing = json.loads(target.read_text()) if target.exists() else {"sourceLanguage": "en", "strings": {}, "version": "1.0"}
    for key in catalogs["en"]:
        existing["strings"][key] = {
            "extractionState": "manual",
            "localizations": {lang: {"stringUnit": {"state": "translated", "value": catalogs[lang][key]}} for lang in catalogs},
        }
    target.write_text(json.dumps(existing, ensure_ascii=False, indent=2) + "\n")
    return sorted(catalogs["en"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("target", type=Path)
    args = parser.parse_args()
    print(f"Migrated {len(migrate(args.source, args.target))} exact keys (en + ru)")
